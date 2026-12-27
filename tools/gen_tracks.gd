extends SceneTree
## gen_tracks.gd: regenerates data/tracks.json from the turtle programs below
## and validates every track against the design rules (port of
## web/tools/generateTracks.mjs; the overview SVG of the web version is not
## made here).
##
##   godot --headless --path . --script res://tools/gen_tracks.gd                validate, then write data/tracks.json
##   godot --headless --path . --script res://tools/gen_tracks.gd -- --check     validate and compare with data/tracks.json, write nothing
##   ... -- --out=/abs/path.json                                                  write somewhere else
##
## Any rule violation is printed and the tool exits with code 1 without
## writing. The output has the same fields as web/src/tracks/trackData.js
## (a JSON array of definitions in menu order, points in the same compact
## form), and for the built-in tracks it is the same data, number for number.
##
## Design rules (RULES below):
##   - no part of the track comes within hwA + hwB + 6 m of another part
##     (no crossings or bridges: physics is 2.5D)
##   - centre-line radius >= half width + 4 m everywhere (walls never fold)
##   - grades <= 12 %; only kicker ramps may be steeper (<= 25 %), and every
##     kicker lip is followed by >= 120 m of straight landing zone whose
##     downslope is <= 15 %
##   - crests (outside kickers) have a vertical radius >= 300 m
##   - heights between 0 and 18 m, banking <= 30°, width changes <= 1:10
##   - checkpoints every 250-500 m and never on a jump
##   - the start is on a straight with >= 80 m to the first corner; circuits
##     close within 1 m with the start/finish line on a straight; sprints
##     finish on a straight
##   - sprints have 36 m of straight road before the cars' start position and
##     250 m of flat, straight run-off after the FINISH line
##   - surfaces (v6.3): known ids (sim/surfaces.gd), every stretch other than
##     asphalt at least 60 m long, and the start grid on asphalt; v6.23: at most
##     two surfaces besides asphalt on one track

const OUT_PATH: String = "res://data/tracks.json"

const RULES: Dictionary = {
	clearance = 6.0, # m between the road edges of two separate parts of the track
	radiusMargin = 4.0, # centre-line radius >= hw + 4 m
	maxGrade = TrackBuilder.KICKER_GRADE, # 12 %
	maxKickerGrade = 0.25,
	maxLandingGrade = 0.15,
	landingZone = 120.0, # m of straight road after a kicker lip
	minCrestRadius = 300.0, # m, vertical radius of crests outside kickers
	minHeight = 0.0,
	maxHeight = 18.0,
	maxBank = 30.0, # degrees
	maxTaper = 0.1, # |d(half width)/ds|: walls angle in at most 1:10
	cpGap = [250.0, 500.0], # m between consecutive gates (start, checkpoints, finish)
	startStraight = 80.0, # m of straight after the start
	finishStraight = 40.0, # m of straight before a sprint finish / around a start line
	closure = 1.0, # m
	straightTol = 1.0, # degrees of heading change still counted as "straight"
	sprintRunIn = 36.0, # m of road before a sprint's start position
	sprintRunOff = 250.0, # m of straight, flat road after a sprint's finish line
	surfaceMin = 60.0, # m, shortest stretch of a surface other than asphalt
	startAsphalt = 24.0, # m of asphalt before the start line and after the cars' start position
}
const RUN_IN: float = 36.0
const RUN_OFF: float = 250.0
const THEMES: Array[String] = ["meadow", "desert", "alpine", "canyon", "dusk", "night", "seaside", "autumn", "arctic", "highland",
	"pinewood", "dunes", "frozen", "jungle", "riviera", "parkland", "styria", "sarthe"]
const DEGR: float = PI / 180.0

## The designs, in menu order: {kind, meta, make (Callable), close (closeLoop options), req}
var designs: Array[Dictionary] = []


func _initialize() -> void:
	_define()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var check_only: bool = args.has("--check")
	var out_path: String = OUT_PATH
	for a in args:
		if a.begins_with("--out="):
			out_path = a.substr(6)
	var t0: int = Time.get_ticks_msec()
	var failed: int = 0
	var results: Array[Dictionary] = []
	for d in designs:
		var e: Dictionary = _realise(d)
		if e.is_empty():
			print("%s ! could not be built" % String(d.meta.id).rpad(16))
			failed += 1
			continue
		var r: Dictionary = _validate(e)
		results.append(r)
		var s: Dictionary = r.stats
		var kick: Array = r.kick
		var kick_txt: String = ""
		if kick.size():
			var hs: PackedStringArray = []
			for k in kick:
				hs.append("%.1f" % k.height)
			kick_txt = " (%s m, ramp %.0f%%, land %.0f%%)" % ["/".join(hs), s.kickGrade * 100.0, s.landGrade * 100.0]
		var gmin: float = INF
		var gmax: float = -INF
		for g: float in r.gaps:
			gmin = minf(gmin, g)
			gmax = maxf(gmax, g)
		print("%s %.2f km %s  minR %.1f (R-hw %.1f)  h %.1f-%.1f m  grade %.1f%%  kick %d%s  cp %d (gaps %d-%d)  clear +%.1f  crestR %s  w %.0f-%.0f  bank %.0f°  hairpins %d  start %.0f m  %spts %d" % [
			String(e.def.id).rpad(16), s.race / 1000.0, "sprint " if e.def.type == "sprint" else "%d laps" % s.laps,
			s.minR, s.minMargin, s.minY, s.maxY, s.maxGrade * 100.0, kick.size(), kick_txt, s.cps, JsMath.roundi(gmin), JsMath.roundi(gmax),
			s.minClear, ("%.0f" % s.minCrest) if is_finite(s.minCrest) else "-", s.wMin, s.wMax, s.maxBank, s.hairpins, s.startRun,
			("closure %.3f m  " % s.closure) if e.def.type == "circuit" else "", s.points] + ("  surface: %s" % s.surfaces if s.surfaces != "" else ""))
		for msg: String in r.issues:
			print("   ! " + msg)
		if r.issues.size():
			failed += 1
	var longest: float = 0.0
	var ids: Dictionary = {}
	for r in results:
		if r.def.type == "sprint": # (v6.33: Le Mans's one lap is longer; the marathon stays the longest sprint)
			longest = maxf(longest, float(r.stats.race))
		ids[r.def.id] = true
	for r in results:
		if r.def.id == "grand-marathon" and float(r.stats.race) < longest:
			print("   ! grand-marathon must be the longest sprint")
			failed += 1
	if ids.size() != results.size():
		print("   ! duplicate track ids")
		failed += 1
	print("%.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if failed:
		print("\n%d track(s) break the design rules: tracks.json NOT written" % failed)
		quit(1)
		return
	var defs: Array = []
	for r in results:
		defs.append(r.def)
	var text: String = tracks_json(defs)
	if check_only:
		var old: String = FileAccess.get_file_as_string(out_path)
		var same: bool = old == text
		print("all %d tracks pass the design rules; %s %s" % [results.size(), out_path, "is up to date" if same else "is OUT OF DATE: run tools/gen_tracks.gd"])
		quit(0 if same else 1)
		return
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		print("cannot write %s" % out_path)
		quit(1)
		return
	f.store_string(text)
	f.close()
	print("wrote %s (%d tracks, all design rules pass)" % [out_path, results.size()])
	quit(0)


# =============================================================================
# The tracks. Lengths in metres, angles in degrees; L/R = left/right turn
# (deg, radius, {bank, y}); y = height at the end of a piece.
# =============================================================================

func _circuit(meta: Dictionary, make: Callable, close: Dictionary, req: Dictionary = {}) -> void:
	designs.append({kind = "circuit", meta = meta, make = make, close = close, req = req})


func _sprint(meta: Dictionary, make: Callable, req: Dictionary = {}) -> void:
	designs.append({kind = "sprint", meta = meta, make = make, close = {}, req = req})


## (v8.0) A real circuit's road, traced from map data: data/sites/<id>/road.json (points [x, z, y, bank, width]
## in the site's own frame: x = east, z = south, y = metres above the sea; world/site.gd). meta.cps:
## the checkpoints (m from the line); req.rules: design rules this road is excused from.
func _traced(meta: Dictionary, req: Dictionary = {}) -> void:
	designs.append({kind = "circuit", traced = true, meta = meta, make = Callable(), close = {}, req = req})


## A traced design's finish() result: its points, length and the control points nearest its checkpoints.
static func _trace(meta: Dictionary) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s/road.json" % meta.id))
	if not (d is Dictionary):
		return {}
	var pts: Array = d.points
	var at: Array[float] = [0.0]
	for i in range(1, pts.size() + 1):
		var a: Array = pts[i - 1]
		var b: Array = pts[i % pts.size()]
		at.append(at[i - 1] + JsMath.hypot2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])))
	var cps: Array = []
	for s: float in meta.cps:
		var best: int = 0
		for i in pts.size():
			if absf(at[i] - s) < absf(at[best] - s):
				best = i
		cps.append(best)
	return {points = pts, checkpoints = cps, surfaces = [], length = at[pts.size()], closure = 0.0}


func _define() -> void:
	# 1 - Rookie Oval: a wide, flowing beginner circuit with gentle slopes.
	_circuit({id = "rookie-oval", name = "Rookie Oval", difficulty = 1, width = 22, theme = "meadow",
		description = "A wide, flowing loop with gentle slopes: learn the car and carry speed through the sweepers."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 22, y = 2})
			.S(a, {y = 2}).width(20, 60)
			.L(110, 100, {bank = 6})
			.S(b, {y = 3})
			.L(70, 70, {bank = 6, y = 4})
			.S(160, {y = 5}).R(40, 150).L(40, 150).S(100, {y = 3.5})
			.L(90, 90, {bank = 6})
			.S(160).width(22, 60)
			.L(90, 120, {bank = 5, y = 2.5})
			.S(100, {y = 2})),
		{a0 = 300, b0 = 200, minA = 150, minB = 60},
		{minLength = 1600, width = [18, 22], maxGrade = 0.06, kickers = 0})

	# 2 - Hairpin Valley: switchbacks up one side of the valley, a ridge road, switchbacks down the other.
	# Packed snow (v6.3) from the third switchback over the ridge: the highest, coldest part.
	# v6.6: more forgiving corners. The switchbacks turn on a 22 m radius (was 16) and the hairpins
	# down on 24 m (17), all on a 15 m road (13); the snowy left off the ridge keeps its 40 m but is
	# 15 m wide (13) and banked 12° (flat): the medal autopilot slid into its outer wall on 99 % of
	# laps, and a 55 m version only let the cars arrive faster and slide further. The straights
	# between the turns are shorter by as much as the turns grew, so the legs, the ridge, the start
	# and the snow are where they were.
	_circuit({id = "hairpin-valley", name = "Hairpin Valley", difficulty = 2, width = 13, theme = "alpine",
		description = "Climb three switchbacks, cross the ridge and drop down two more: brake early, power out."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 13, y = 1, yaw = PI / 2})
			.S(a, {y = 1})
			.S(30).width(15, 30).S(30)
			# up: three switchbacks, each leg climbs 5 m at up to 7 %
			.L(90, 22).S(46.9).L(90, 22).width(13, 20).S(20).climb(110, 6).width(15, 20).S(20)
			.R(90, 22).S(46.9).R(90, 22).width(13, 20).S(20).climb(110, 11).width(15, 20).S(20)
			.surface("snow")
			.L(90, 22).S(46.9).L(90, 22).width(13, 20).S(20).climb(110, 16)
			# the ridge
			.S(49.9).hill(170, 1.5).width(15, 30).S(51.366)
			.L(90, 40, {bank = 12})
			.surface("asphalt").S(21.366)
			# down: two hairpins
			.climb(b, 12.5)
			.hairpin("R", 24).climb(b - 40, 8)
			.hairpin("L", 24).climb(b + 20, 3)
			.L(90, 40, {y = 1.5}).width(13, 30)
			.S(120, {y = 1})),
		{a0 = 100, b0 = 160, minA = 60, minB = 100},
		{minLength = 2200, hairpins = 5, minClimb = 10, kickers = 0})

	# 3 - Ramp Rally: four kicker jumps on long straights, chicanes and dunes in between.
	# Dirt (v6.3) from the first jump's run-out to the third jump's: the S-bend, the dune and the
	# banked left become a rally stage (made for the Drifter and the Dune), the big jump takes off from dirt.
	_circuit({id = "ramp-rally", name = "Ramp Rally", difficulty = 3, width = 15, theme = "desert",
		description = "Four kicker jumps from 4 to 7 m: hit each ramp straight and land on the long run-outs."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 15, y = 2})
			.S(a, {y = 2})
			.kicker({h = 4.2, ramp = 22, land = 32, run = 130, lead = 30})
			.surface("dirt")
			.L(90, 40, {bank = 6})
			.S(b).SL(30, 70, {}, 20)
			.kicker({h = 5.5, ramp = 28, land = 42, run = 130})
			.hill(180, 3)
			.L(90, 35, {bank = 8})
			.S(60).kicker({h = 7, ramp = 34, land = 55, run = 130})
			.surface("asphalt")
			.L(90, 45, {bank = 6})
			.S(60).hill(160, 2.5).SR(35, 60, {}, 30)
			.kicker({h = 5, ramp = 26, land = 45, run = 130, drop = 1.5}).y(0.5)
			.L(90, 40, {y = 2})
			.S(80, {y = 2})),
		{a0 = 120, b0 = 100, minA = 90, minB = 40},
		{minLength = 2000, kickers = 4, kickerHeight = [4, 7]})

	# 4 - Banked Speedway: huge banked bowls, banked esses and long straights.
	_circuit({id = "banked-speedway", name = "Banked Speedway", difficulty = 3, width = 18, theme = "dusk",
		description = "Steep banked bowls hold the car at full speed: trust the banking and stay flat out."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 18, y = 6})
			.S(a, {y = 6})
			.L(95, 170, {bank = 24})
			.S(b)
			.L(85, 160, {bank = 26})
			.S(20, {y = 6}).hill(320, 3)
			.L(45, 180, {bank = 12}).R(45, 180, {bank = 12})
			.S(120)
			.L(180, 150, {bank = 28})
			.S(120, {y = 6})),
		{a0 = 400, b0 = 120, minA = 200, minB = 60},
		{minLength = 2500, bank = [20, 30], kickers = 0})

	# 5 - Technical Trial: everything mixed, the road narrows and widens.
	# v6.6: the switchback climb's two hairpins turn on 24 m (was 15) on a 16 m road (14).
	_circuit({id = "technical-trial", name = "Technical Trial", difficulty = 4, width = 14, theme = "canyon",
		description = "Narrow chicanes, a jump, banked sweepers and a switchback climb: rhythm beats top speed."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 16, y = 3})
			.S(a, {y = 3}).width(12, 40)
			.L(90, 30, {bank = 5})
			.S(40).kicker({h = 5, ramp = 26, land = 40, run = 120, lead = 10})
			.width(10, 40).SL(55, 24, {}, 12).S(40).width(14, 40).hill(200, -2)
			.L(90, 30, {y = 4})
			.S(190).width(16, 30).S(30, {y = 9})
			.hairpin("R", 24, {y = 10}).S(170, {y = 12})
			.hairpin("L", 24, {y = 13}).width(14, 40).S(230, {y = 13})
			.L(90, 40, {bank = 8})
			.S(b)
			.R(40, 60, {bank = 12}).L(80, 60, {bank = 14}).R(40, 60, {bank = 12})
			.S(60, {y = 8}).width(10, 40)
			.L(35, 30).R(35, 30).S(40, {y = 4}).width(16, 60)
			.L(90, 45, {bank = 10, y = 3})
			.S(100, {y = 3})),
		{a0 = 150, b0 = 150, minA = 100, minB = 40},
		{minLength = 2500, width = [10, 16], widthSpread = 5.5})

	# 6 - Grand Marathon: the long point-to-point run with every element.
	# Four long rows joined by U-turns (a banked bowl, a switchback, a wide banked turn).
	_sprint({id = "grand-marathon", name = "Grand Marathon", difficulty = 5, width = 15, theme = "meadow",
		description = "Over 6 km point to point: jumps, switchbacks, banked bowls and narrow chicanes in one run."},
		func() -> Turtle: return (Turtle.new({width = 16, y = 2, yaw = PI / 2})
			.S(RUN_IN, {y = 2}) # road behind the start position
			# row 1 (east): start, fast sweepers, first jump
			.S(260, {y = 2}).width(15, 60)
			.L(30, 220, {bank = 6}).R(30, 220, {bank = 6})
			.S(60).kicker({h = 5, ramp = 26, land = 40, run = 140})
			.S(100).R(25, 180).L(25, 180).S(140, {y = 5})
			.R(30, 150, {bank = 6}).L(30, 150, {bank = 6}).S(100, {y = 5})
			# U-turn 1: banked bowl
			.L(180, 115, {bank = 24}).S(80, {y = 5})
			# row 2 (west): climb, switchback tongue, narrow chicanes
			# (v6.6: the tongue's turns are 24 m, were 20 and 16 at the hairpin, on a 17 m road, was 15;
			# the straight after it is shorter by as much as the tongue grew, so rows 3 and 4 stay put)
			.S(190).width(17, 30).S(30, {y = 9})
			.R(90, 24).S(110, {y = 12}).hairpin("L", 24, {y = 13}).S(110, {y = 15}).R(90, 24, {y = 15}).width(15, 30)
			.S(80).width(11, 40).S(60).SR(45, 28, {}, 12).S(60).width(15, 40)
			.S(232.2, {y = 12}).R(20, 200).L(20, 200)
			.S(120, {y = 11})
			# U-turn 2: a slow double-right
			.R(90, 35, {bank = 6}).S(170).R(90, 35, {bank = 6, y = 10})
			# row 3 (east): descent, banked esses, second jump
			.S(240, {y = 7})
			.L(50, 100, {bank = 15}).R(50, 100, {bank = 15})
			.S(120, {y = 6})
			.kicker({h = 6, ramp = 30, land = 50, run = 150, drop = 2})
			.S(120, {y = 4}).R(30, 120).L(30, 120)
			.S(160, {y = 4})
			# U-turn 3: wide banked turn
			.L(180, 110, {bank = 20})
			# row 4 (west): technical run home
			.S(180, {y = 3}).width(12, 40)
			.R(60, 35).L(120, 40, {bank = 8}).R(60, 35).width(16, 40)
			.S(300, {y = 2}).L(25, 250).R(25, 250)
			.S(250, {y = 2})
			.S(RUN_OFF, {y = 2})), # run-off after the finish line
		{minLength = 6000})

	# 7 - Coastal GP: a fast, flowing grand-prix circuit; wide main straight, narrower twisty sector.
	_circuit({id = "coastal-gp", name = "Coastal GP", difficulty = 3, width = 14, theme = "dusk",
		description = "A fast grand-prix circuit at sunset: big braking zones, quick esses and a narrow final sector."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 18, y = 2})
			.S(a, {y = 2}).width(14, 80)
			.R(90, 30, {bank = 4})
			.L(30, 60)
			.S(150, {y = 3})
			.R(60, 110, {bank = 8}).L(40, 150, {bank = 6})
			.S(b, {y = 4})
			.R(120, 70, {bank = 10})
			.S(330, {y = 8})
			.L(50, 60, {bank = 6}).R(50, 60, {bank = 6})
			.S(160, {y = 7})
			.R(90, 45, {bank = 6})
			.S(330, {y = 5}).width(12, 40)
			.L(35, 30).R(35, 30)
			.S(150, {y = 3}).width(18, 60)
			.R(70, 90, {bank = 8, y = 2})
			.S(120, {y = 2})),
		{a0 = 400, b0 = 200, minA = 250, minB = 100},
		{minLength = 2800, width = [12, 18], widthSpread = 5.5, kickers = 0})

	# 8 - Mountain Pass: a point-to-point climb over banked switchbacks to 18 m and down the other side.
	# Surfaces (v6.3): the fast valley sweepers are a dirt road, the summit is packed snow (asphalt
	# again 60 m before the first hairpin down, so the braking for it is on tarmac).
	_sprint({id = "mountain-pass", name = "Mountain Pass", difficulty = 4, width = 13, theme = "alpine",
		description = "A 4.5 km sprint over the pass: banked switchbacks up to the summit and a fast, twisting descent."},
		func() -> Turtle: return (Turtle.new({width = 14, y = 1, yaw = PI})
			.S(RUN_IN, {y = 1}) # road behind the start position
			# valley run north, then a steep pull up the first slope
			.S(240, {y = 1})
			.surface("dirt")
			.L(35, 160, {bank = 6}).R(35, 160, {bank = 6})
			.S(40).climb(150, 8).S(40).width(13, 40)
			.surface("asphalt")
			# the climb: three banked switchbacks
			# (v6.6: the six switchbacks turn on 24 m going up and 25 m coming down, were 18 and 19, on
			# a 15 m road, was 13; the two stacks grow by the same, so the finish is where it was)
			.L(90, 40, {bank = 8})
			.S(40).climb(150, 11.5).width(15, 30).S(30).hairpin("R", 24, {bank = 12}).width(13, 30)
			.S(40).climb(150, 14.5).width(15, 30).S(30).hairpin("L", 24, {bank = 12}).width(13, 30)
			.S(40).climb(150, 17).width(15, 30).S(30).hairpin("R", 24, {bank = 12}).width(13, 30)
			.surface("snow")
			.climb(240, 17.5)
			# summit ridge
			.S(60).L(30, 90, {bank = 10}).R(30, 90, {bank = 10})
			.S(60).hill(240, 0.5).S(140)
			.surface("asphalt")
			.S(30).width(15, 30).S(30)
			# the descent: three banked switchbacks, steep legs
			.hairpin("R", 25, {bank = 12}).width(13, 30)
			.S(30).climb(140, 12.5).width(15, 30).S(30).hairpin("L", 25, {bank = 12}).width(13, 30)
			.S(30).climb(140, 8).width(15, 30).S(30).hairpin("R", 25, {bank = 12}).width(13, 30)
			.S(30).climb(140, 4.5).S(30)
			# fast run to the finish
			.L(90, 60, {bank = 8})
			.climb(200, 3).L(30, 180, {bank = 6}).R(30, 180, {bank = 6})
			.S(320, {y = 3})
			.S(RUN_OFF, {y = 3})), # run-off after the finish line
		{minLength = 4300, minClimb = 14})

	# 9 - Canyon Run: out along one narrow canyon, back along the next; twisty, narrow and jumpy.
	# Dirt (v6.3) at the far end: the double-left turnaround between the two canyons is a gravel
	# track, a place to slide the car round instead of braking to a crawl.
	# v6.6: the hairpin tongue turns on 24 m (the hairpin was 13 m, its two rights 20 m) on a 13 m
	# road (10), the turnaround on 28 m (22) on 12 m (10); the straights next to them are shorter
	# by as much as the turns grew, so the canyons and the start are where they were.
	_circuit({id = "canyon-run", name = "Canyon Run", difficulty = 5, width = 11, theme = "canyon",
		description = "Out and back through narrow red-rock badlands with jumps, blind crests and tight S-bends: the hardest circuit."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 13, y = 4, yaw = PI / 2})
			# out along the south canyon
			.S(a, {y = 4}).width(11, 40)
			.SR(40, 40, {bank = 6}, 10)
			.S(40).kicker({h = 4.5, lead = 15})
			.SL(55, 26, {bank = 8}, 10).width(10, 40)
			.S(60, {y = 6}).hill(170, 2.5, {y = 7})
			.SR(65, 24, {bank = 8}, 12)
			.surface("dirt")
			.S(50).width(12, 30).S(30, {y = 9})
			# far end: a double-left onto the north canyon (v6.6: 28 m turns on a 12 m road, were 22 m on 10 m)
			.L(90, 28, {bank = 8}).S(122.9, {y = 10}).L(90, 28, {bank = 8})
			# back along the north canyon
			.S(80, {y = 11})
			.surface("asphalt")
			.hill(160, 2, {y = 11}).S(60)
			.SL(45, 30, {bank = 8}, 10)
			.kicker({h = 5, drop = 3})
			.SR(60, 26, {bank = 10}, 8).width(13, 40)
			.S(60, {y = 7})
			.R(90, 26, {bank = 6}).S(60, {y = 8}).hairpin("L", 24, {y = 8}).S(60, {y = 6}).R(90, 26, {bank = 6}).width(10, 30)
			.S(60.3, {y = 5}).SL(40, 40, {bank = 6}, 20).width(13, 40)
			# home: back down to the start straight
			.L(90, 30, {bank = 6}).S(b, {y = 4}).L(90, 30, {bank = 6})
			.S(80, {y = 4})),
		{a0 = 150, b0 = 60, minA = 100, minB = 20},
		{minLength = 2600, width = [10, 13], kickers = 2})

	# 10 - Night Highway: long straights joined by slow, heavy-braking corners; the fastest circuit, built for nitro.
	_circuit({id = "night-highway", name = "Night Highway", difficulty = 2, width = 18, theme = "night",
		description = "Kilometre-long straights under the lights: brake hard for the slow corners and fire the nitro out of them."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 18, y = 3})
			.S(a, {y = 3})
			.R(90, 28, {bank = 4}).S(70).R(90, 28, {bank = 4})
			.S(300, {y = 3}).hill(400, 3).L(12, 500).R(12, 500).S(200, {y = 4})
			.R(90, 30, {bank = 4})
			.S(b, {y = 4})
			.R(90, 120, {bank = 12})
			.S(250, {y = 3})
			.R(90, 45, {bank = 6})
			.S(60)
			.L(90, 30, {bank = 4})
			.S(100, {y = 3})),
		{a0 = 650, b0 = 160, minA = 450, minB = 100},
		{minLength = 2800, kickers = 0})

	# 11 - Lighthouse Bay: long, constant-radius sweepers round the bay; made for holding drifts.
	_circuit({id = "lighthouse-bay", name = "Lighthouse Bay", difficulty = 3, width = 17, theme = "seaside",
		description = "Long sweeping bends round the bay, past the lighthouse: throw the car sideways and hold the drift."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 18, y = 2})
			.S(a, {y = 2}).width(17, 60)
			.L(110, 104, {bank = 4})
			.S(70, {y = 3})
			.R(50, 80, {bank = 4})
			.S(92, {y = 4})
			.L(40, 92)
			.S(b, {y = 5})
			.L(140, 63, {bank = 5})
			.S(126, {y = 6})
			.L(80, 80, {bank = 4})
			.R(170, 109, {bank = 5, y = 5})
			.L(70, 75, {bank = 4, y = 4})
			.S(92, {y = 3})
			.L(140, 69, {bank = 5}).width(18, 60)
			.S(115, {y = 2})),
		{a0 = 185, b0 = 80, minA = 120, minB = 40},
		{minLength = 2200, kickers = 0})

	# 12 - Seaside Stunts: a point-to-point run down the coast over six kickers.
	_sprint({id = "seaside-stunts", name = "Seaside Stunts", difficulty = 4, width = 16, theme = "seaside",
		description = "Six kickers down the coast road, with step-downs and a 7.5 m launch: line up straight and fly far."},
		func() -> Turtle: return (Turtle.new({width = 16, y = 13, yaw = PI / 2})
			.S(RUN_IN, {y = 13})
			.S(100, {y = 13})
			.kicker({h = 4.5, drop = 2})
			.L(90, 55, {bank = 8}).S(30).cp().S(30)
			.kicker({h = 5.5, drop = 2})
			.R(100, 50, {bank = 8}).S(30).cp().S(30)
			.kicker({h = 7, drop = 1})
			.R(70, 70, {bank = 6}).S(30).cp().S(30)
			.kicker({h = 4, drop = 3})
			.L(110, 50, {bank = 8}).S(30).cp().S(30)
			.kicker({h = 6, drop = 2})
			.R(70, 80, {bank = 6}).S(30).cp().S(30)
			.kicker({h = 7.5, drop = 2})
			.R(60, 70, {bank = 6})
			.S(60, {y = 1}).cp().S(300)
			.S(RUN_OFF, {y = 1})),
		{minLength = 3000, kickers = 6})

	# 13 - Forest Rally (v6.4): a rally stage through an autumn forest, nearly all dirt; asphalt only
	# round the start and finish. Fast, flowing bends to slide through, crests and one jump.
	_circuit({id = "forest-rally", name = "Forest Rally", difficulty = 3, width = 14, theme = "autumn",
		description = "A dirt rally stage through the autumn woods: flowing bends to slide through, crests and a jump."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 14, y = 2})
			.S(a, {y = 2})
			.surface("dirt")
			.R(90, 50, {bank = 8})
			.climb(60, 4).hill(240, 3)
			.SL(35, 55, {bank = 6}, 10)
			.R(60, 60, {bank = 8})
			.S(30).kicker({h = 4, drop = 2})
			.L(30, 90, {bank = 4})
			.R(120, 45, {bank = 12})
			.S(20).kicker({h = 5.5})
			.L(50, 70, {bank = 6})
			.R(80, 50, {bank = 10})
			.S(b).hill(160, 2.5)
			.R(60, 70, {bank = 8})
			.L(30, 100, {bank = 4})
			.R(60, 60, {bank = 8})
			.S(60, {y = 2})
			.surface("asphalt")
			.S(60, {y = 2})),
		{a0 = 200, b0 = 60, minA = 120, minB = 20},
		{minLength = 2200, kickers = 2})

	# 14 - Northern Lights (v6.4): a night circuit on packed snow under the aurora. Steep banked
	# snow bowls carry the speed, the flat corners need patience; only the start straight and a
	# short cleared stretch are asphalt.
	_circuit({id = "northern-lights", name = "Northern Lights", difficulty = 4, width = 16, theme = "arctic",
		description = "Packed snow under the aurora: banked snow bowls, a jump and long slides. Smooth hands win here."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 16, y = 4, yaw = PI / 2})
			.S(a, {y = 4})
			.surface("snow")
			.R(20, 140, {bank = 4}).L(20, 140, {bank = 4})
			.S(60)
			.L(120, 70, {bank = 22})
			.S(30).kicker({h = 5})
			.SR(30, 100, {bank = 8}, 20)
			.S(20).climb(220, 10).S(40)
			.L(120, 60, {bank = 24})
			.S(80)
			.surface("asphalt")
			.R(40, 55, {bank = 5}).L(40, 55, {bank = 5})
			.S(40)
			.surface("snow")
			.S(b)
			.L(20, 160, {bank = 6, y = 8}).R(40, 160, {bank = 6, y = 6}).L(20, 160, {bank = 6, y = 4})
			.S(40)
			.L(120, 80, {bank = 20})
			.S(60, {y = 4})
			.surface("asphalt")
			.S(60, {y = 4})),
		{a0 = 200, b0 = 100, minA = 120, minB = 20},
		{minLength = 2400, kickers = 1})

	# 15 - Summit Rush (v6.4): the finale, a sprint over the mountain on every surface: fast asphalt
	# in the valley, a dirt forest road climbing through wide banked turns, packed snow over the
	# summit, an asphalt descent with a big jump and a gravel run home.
	_sprint({id = "summit-rush", name = "Summit Rush", difficulty = 5, width = 14, theme = "highland",
		description = "The finale over the mountain: asphalt, a dirt forest climb, snow on the summit and a flying descent."},
		func() -> Turtle: return (Turtle.new({width = 15, y = 1.5})
			.S(RUN_IN, {y = 1.5})
			# the valley: fast asphalt and a first jump
			.S(220, {y = 1.5})
			.L(30, 200, {bank = 4}).R(30, 200, {bank = 4})
			.S(40).kicker({h = 4.5})
			.R(70, 80, {bank = 10}).width(14, 60)
			# the forest climb: a dirt road through wide banked turns
			.surface("dirt")
			.S(40).climb(150, 5)
			.L(150, 40, {bank = 12})
			.climb(160, 9)
			.R(150, 40, {bank = 12})
			.climb(160, 13)
			.L(90, 50, {bank = 10})
			# the summit: packed snow
			.surface("snow")
			.climb(160, 17)
			.R(60, 70, {bank = 14})
			.S(60).L(30, 110, {bank = 8}).R(30, 110, {bank = 8})
			.S(40).hill(200, 0.8)
			.R(120, 45, {bank = 16})
			.S(60)
			# the descent: asphalt, fast sweepers and a big step-down jump
			.surface("asphalt")
			.climb(160, 13)
			.L(60, 90, {bank = 10})
			.S(30).kicker({h = 5, drop = 4})
			.R(80, 60, {bank = 10})
			.climb(160, 5)
			# the valley again: a gravel run
			.surface("dirt")
			.L(50, 70, {bank = 8}).R(50, 70, {bank = 8})
			.S(80, {y = 3}).L(70, 60, {bank = 8})
			.S(60, {y = 2})
			.surface("asphalt")
			.S(200, {y = 2})
			.S(RUN_OFF, {y = 2})), # run-off after the finish line
		{minLength = 4500, minClimb = 14, kickers = 2})

	# ---- v6.23: four rally stages, point to point on a narrow road, each on a surface of its own
	# (sim/surfaces.gd: gravel, sand, ice, mud). Asphalt only under the start and the finish.

	# 16 - Pine Ridge: a fast gravel stage through a northern pine forest. Flowing bends taken
	# sideways, blind crests and two jumps.
	_sprint({id = "pine-ridge", name = "Pine Ridge", difficulty = 3, width = 12, theme = "pinewood",
		description = "A fast gravel stage through the pine forest: flowing bends, blind crests and two jumps."},
		func() -> Turtle: return (Turtle.new({width = 13, y = 3})
			.S(RUN_IN, {y = 3})
			.S(120, {y = 3}).width(12, 40)
			.surface("gravel")
			.S(60)
			.R(40, 120, {bank = 4}).hill(200, 2.5)
			.L(70, 70, {bank = 6})
			.S(30).kicker({h = 3.5})
			.R(55, 90, {bank = 5})
			.L(50, 80, {bank = 5}).climb(160, 9)
			.R(100, 45, {bank = 8})
			.hill(220, 2).L(35, 140, {bank = 4})
			.S(20).kicker({h = 4.5, drop = 2})
			.L(90, 50, {bank = 8})
			.R(60, 60, {bank = 6}).climb(180, 4)
			.SL(40, 70, {bank = 5}, 20)
			.S(40).hill(200, 3)
			.R(80, 55, {bank = 8})
			.L(45, 110, {bank = 4})
			.S(60, {y = 3})
			.surface("asphalt")
			.S(140, {y = 3})
			.S(RUN_OFF, {y = 3})),
		{minLength = 3000, kickers = 2})

	# 17 - Dune Sea: soft sand over the dunes, long bends to hold a slide through, and a flat-out
	# run over the hard gravel of a dry lake bed in the middle.
	_sprint({id = "dune-sea", name = "Dune Sea", difficulty = 4, width = 13, theme = "dunes",
		description = "Soft sand over the dunes: long slides, a flat-out dry lake bed and a jump off a dune."},
		func() -> Turtle: return (Turtle.new({width = 14, y = 4, yaw = PI / 2})
			.S(RUN_IN, {y = 4})
			.S(110, {y = 4}).width(13, 40)
			.surface("sand")
			.S(50)
			.L(50, 110, {bank = 6}).hill(220, 4)
			.R(110, 70, {bank = 10})
			.climb(160, 10).L(60, 90, {bank = 8})
			.hill(240, 3).R(40, 150, {bank = 5})
			.climb(180, 4)
			# the dry lake bed: hard gravel, flat out
			.surface("gravel")
			.S(160).L(25, 220, {bank = 3}).R(25, 220, {bank = 3}).S(120)
			.S(20).kicker({h = 4})
			# (a straight in the sand after the landing: a car that lands crooked at 190 km/h gets
			# room to settle and brake before the right-hander; without it the Drifter spun there)
			.surface("sand")
			.S(80)
			.R(90, 60, {bank = 10})
			.climb(150, 11).L(140, 50, {bank = 12})
			.climb(160, 5).R(70, 80, {bank = 8})
			.hill(200, 3.5).L(50, 100, {bank = 6})
			.R(30, 160, {bank = 4})
			.S(60, {y = 4})
			.surface("asphalt")
			.S(150, {y = 4})
			.S(RUN_OFF, {y = 4})),
		{minLength = 3400, kickers = 1})

	# 18 - Frozen Lake: bare ice out on the lake, long flat bends where the car only just turns,
	# and packed snow along the shore with a jump off the bank.
	_sprint({id = "frozen-lake", name = "Frozen Lake", difficulty = 4, width = 14, theme = "frozen",
		description = "Bare ice out on the lake and packed snow along the shore: brake early and steer with the throttle."},
		func() -> Turtle: return (Turtle.new({width = 15, y = 2})
			.S(RUN_IN, {y = 2})
			.S(110, {y = 2}).width(14, 40)
			.surface("snow")
			.S(70).R(45, 90, {bank = 5})
			# out onto the lake
			.surface("ice")
			.S(90)
			.L(120, 85)
			.S(70)
			.R(150, 75)
			.S(70)
			.L(150, 75)
			.S(60)
			# up onto the shore
			.surface("snow")
			.R(75, 60, {bank = 8}).climb(140, 6)
			.L(60, 50, {bank = 8}).R(60, 50, {bank = 8})
			.S(20).kicker({h = 3.5, drop = 1.5})
			.climb(150, 2)
			# and back onto the ice
			.surface("ice")
			.R(100, 100)
			.S(80)
			.L(160, 70)
			.S(60)
			.R(60, 120)
			.S(80)
			.surface("snow")
			.S(60, {y = 2})
			.surface("asphalt")
			.S(140, {y = 2})
			.S(RUN_OFF, {y = 2})),
		{minLength = 3000, kickers = 1})

	# 19 - Monsoon Trail: the hardest stage. A narrow jungle track in the rains: deep mud in the
	# valley, two switchbacks up a firmer gravel climb, a drop off the ridge and more mud home.
	_sprint({id = "monsoon-trail", name = "Monsoon Trail", difficulty = 5, width = 11, theme = "jungle",
		description = "A narrow jungle track in the rains: deep mud, switchbacks up a gravel climb and a drop off the ridge."},
		func() -> Turtle: return (Turtle.new({width = 13, y = 2, yaw = -PI / 2})
			.S(RUN_IN, {y = 2})
			.S(100, {y = 2}).width(11, 40)
			.surface("mud")
			.S(50).R(60, 60, {bank = 6})
			.L(100, 40, {bank = 10})
			.hill(180, 2).R(70, 50, {bank = 8})
			.S(30).L(30, 90).climb(140, 6.5)
			# the climb: two switchbacks on firmer ground
			.surface("gravel")
			.S(30).width(13, 30).S(20).hairpin("L", 22, {bank = 12}).width(11, 30)
			.climb(140, 10.5).width(13, 30).S(20).hairpin("R", 22, {bank = 12}).width(11, 30)
			.climb(140, 13.5)
			.L(90, 40, {bank = 10})
			# along the ridge and off it
			.surface("mud")
			.hill(200, 1)
			.R(60, 60, {bank = 8})
			.S(20).kicker({h = 3.5, drop = 3})
			.climb(160, 7)
			.L(50, 70, {bank = 6})
			.R(130, 38, {bank = 12})
			.climb(150, 3)
			.L(80, 45, {bank = 8})
			.SR(40, 60, {bank = 5}, 15)
			.R(30, 100)
			.S(60, {y = 2})
			.surface("asphalt")
			.S(140, {y = 2})
			.S(RUN_OFF, {y = 2})),
		{minLength = 2800, kickers = 1})

	# v6.28 - three real grand-prix circuits (tracks 20-22). Their shapes are traced from the
	# centre lines of bacinger/f1-circuits (MIT licence, (c) Tomislav Bacinger; see the README):
	# each line was split into straights and turns, and the lengths and radii fitted to the real
	# one (within about 10 m on average). The start heading is the real one, so north is up on
	# the minimap. Heights are scaled down into the 0-18 m the physics allows; names are places.
	# Real lap lengths make long laps, so these three run two laps each (about 3-4.5 min).
	# 20 - Monaco (v8.0: the real road, see _traced()): the harbour streets, walls on both sides, 42 m up
	# to the Casino and down again, and the slowest hairpin of all.
	_traced({id = "monaco", name = "Monaco", difficulty = 5, width = 12, theme = "riviera",
		description = "The real harbour street circuit: walls on both sides, the Casino climb, the tightest hairpin, the quayside.",
		laps = 2, cps = [400.0, 790.0, 1100.0, 1400.0, 1780.0, 2150.0, 2560.0, 2960.0]},
		{minLength = 3200, kickers = 0, width = [9.4, 13.0],
		rules = {maxHeight = 50.0, clearance = 3.0, startStraight = 45.0, straightTol = 6.0, minCrestRadius = 250.0, finishStraight = 30.0}})

	# 21 - Silverstone: the old airfield, two long straights and the fast sweepers.
	_circuit({id = "silverstone", name = "Silverstone", difficulty = 3, width = 16, theme = "parkland",
		description = "The real airfield circuit: fast sweepers through Maggotts and Becketts, two long straights and the Loop.",
		laps = 2},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 16, y = 3, yaw = deg_to_rad(145.0)})
			.S(a, {y = 3})                           # the Hamilton Straight
			.R(54, 47, {bank = 3})                   # Abbey
			.R(10, 147).L(6, 388)
			.L(40, 80, {bank = 2, y = 3})            # Farm
			.S(187)
			.R(18, 50).R(88, 22, {bank = 2}).R(5, 366, {y = 2})  # Village
			.L(6, 70).L(130, 24, {bank = 3})         # the Loop
			.L(27, 150).L(50, 36, {y = 2})           # Aintree
			.S(b, {y = 5})                           # the Wellington Straight
			.L(120, 45, {bank = 3})                  # Brooklands
			.L(5, 297).R(193, 49, {bank = 4, y = 5}) # Luffield
			.R(8, 684).R(58, 165, {bank = 3, y = 4}) # Woodcote
			.S(342, {y = 4})                         # the National Straight
			.R(82, 132, {bank = 4})                  # Copse
			.R(13, 1456, {y = 6})
			.L(27, 135, {bank = 4})                  # Maggotts
			.R(49, 40, {bank = 4})                   # Becketts
			.S(68).L(56, 51, {bank = 3})
			.R(95, 95, {bank = 4})                   # Chapel
			.S(42).L(32, 53, {y = 6})
			.S(682, {y = 4})                         # the Hangar Straight
			.R(127, 88, {bank = 5})                  # Stowe
			.L(19, 276, {y = 3}).S(182)
			.L(88, 16)                               # Vale
			.R(82, 17).R(37, 146).R(47, 30, {bank = 2})  # Club
			.S(50, {y = 3})),
		{a0 = 368, b0 = 632, minA = 200, minB = 300},
		{minLength = 5000, kickers = 0})

	# 22 - Spielberg: a short, fast lap up and down a hillside in Styria.
	_circuit({id = "spielberg", name = "Spielberg", difficulty = 3, width = 15, theme = "styria",
		description = "The real Austrian circuit on a Styrian hillside: a long climb to a tight hairpin, then fast sweepers down.",
		laps = 2},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 15, y = 3, yaw = deg_to_rad(-75.0)})
			.S(a, {y = 3})                           # the start straight
			.R(77, 22, {bank = 3})                   # turn 1
			.L(8, 113, {y = 5})
			.S(57)
			.R(11, 1916, {y = 11})                   # the climb
			.L(20, 456, {y = 15})
			.S(b, {y = 18})
			.R(126, 16, {y = 18})                    # the hairpin at the top
			.R(20, 720, {y = 17})
			.L(8, 2776, {y = 15})
			.R(119, 29, {bank = 4, y = 14})          # down the hill
			.R(67, 163, {bank = 4, y = 11})
			.S(132, {y = 10})
			.L(125, 70, {bank = 5, y = 9})           # the two lefts
			.L(5, 1026)
			.L(104, 55, {bank = 5, y = 7})
			.L(6, 145)
			.R(50, 126, {bank = 4, y = 6})
			.S(440, {y = 4})
			.R(73, 51, {bank = 5})                   # the last two rights
			.R(5, 900)
			.R(75, 22, {bank = 3})
			.R(13, 320, {y = 3})
			.S(299, {y = 3})),
		{a0 = 298, b0 = 166, minA = 150, minB = 80},
		{minLength = 4000, kickers = 0})

	# v6.33 - 23 - Le Mans: the 24-hour circuit of the Sarthe, 13.6 km of closed public roads and
	# race track, run clockwise. No map data could be read when it was made (the map services were
	# out of reach), so it is laid out from the real circuit's corners in order, their directions and
	# the real distances between them: the pit straight up to the long right under the bridge, a
	# chicane, down through the esses to Tertre Rouge, the 6 km straight to Mulsanne with its two
	# chicanes and the kink, the road back through the fast kinks to Indianapolis and Arnage, the
	# esses through the woods and the two chicanes before the pits. The start heading puts the long
	# straight running south-south-east, as on the real map. Heights are scaled into 0-18 m: the
	# crest at the bridge is the highest point, Arnage the lowest. One lap a race (about 3.5 min).
	_circuit({id = "le-mans", name = "Le Mans", difficulty = 3, width = 14, theme = "sarthe",
		description = "The 24-hour circuit: a 6 km straight through the woods with two chicanes, Mulsanne and Arnage.",
		laps = 1},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 14, y = 12, yaw = deg_to_rad(210.0)})
			.S(a, {y = 16})                          # the pit straight, up towards the bridge
			.R(90, 220, {bank = 3, y = 17})          # the long right under the bridge
			.L(25, 50, {y = 18}).R(25, 50, {y = 18}) # the chicane at the top
			.S(280, {y = 11})                        # down the hill
			.L(50, 110, {bank = 2, y = 10}).S(60).R(50, 110, {bank = 2, y = 9})  # the esses
			.S(320, {y = 8})
			.R(100, 100, {bank = 3, y = 7})          # Tertre Rouge
			.S(1700, {y = 8})                        # the long straight through the woods
			.R(40, 30).L(80, 30).R(40, 30)           # its first chicane
			.S(1700, {y = 9.5})
			.L(40, 30).R(80, 30).L(40, 30)           # its second chicane
			.S(1000, {y = 8})
			.R(5, 1500)                              # the kink
			.S(500, {y = 6})
			.R(122, 28, {y = 5})                     # Mulsanne
			.S(b, {y = 3})                           # the road back
			.R(20, 400).S(300).L(25, 250)            # the fast kinks
			.R(46, 45, {bank = 6, y = 2})            # Indianapolis
			.S(420, {y = 1.5})
			.R(67, 25, {y = 1})                      # Arnage
			.S(300, {y = 3})
			.R(30, 160, {bank = 3}).S(80).L(70, 110, {bank = 4, y = 6}).S(120).R(50, 140, {bank = 3, y = 8})  # the esses in the woods
			.S(250, {y = 9})
			.L(45, 100, {bank = 3, y = 10})
			.S(420, {y = 11})
			.L(45, 30).R(50, 30).S(70).L(35, 25)     # the two chicanes before the pits
			.S(300, {y = 12})),
		{a0 = 996, b0 = 2033, minA = 500, minB = 1000},
		{minLength = 13000, kickers = 0})


## A design turned into its track definition: {def, f (finish() result), turtle, req}, or {} on an error.
func _realise(d: Dictionary) -> Dictionary:
	var meta: Dictionary = d.meta
	var req: Dictionary = d.req
	var t: Turtle = null
	if d.get("traced", false):
		pass
	elif d.kind == "circuit":
		var solved: Dictionary = Turtle.close_loop(d.make, d.close)
		if solved.is_empty():
			return {}
		t = solved.t
	else:
		t = (d.make as Callable).call()
	var fo: Dictionary = {closed = d.kind == "circuit", cpSpacing = float(req.get("cpSpacing", 400.0))}
	if d.kind == "sprint":
		fo.startAt = RUN_IN
		fo.runOff = RUN_OFF
	var f: Dictionary = t.finish(fo) if t != null else _trace(meta)
	if f.is_empty():
		return {}
	# the same keys, in the same order, as generateTracks.mjs writes them
	var def: Dictionary = {
		id = meta.id, name = meta.name, difficulty = meta.difficulty, width = meta.width, theme = meta.theme,
		description = meta.description, type = d.kind,
	}
	if d.kind == "circuit":
		def.laps = int(meta.get("laps", 3)) # (v6.28: the grand-prix circuits run 2)
	else:
		def.startAt = RUN_IN
		def.runOff = RUN_OFF
	if not (f.surfaces as Array).is_empty():
		def.surfaces = f.surfaces # (v6.3; all-asphalt tracks have no key, as before)
	if d.get("traced", false):
		def.site = meta.id # (v8.0: the real place around it, world/site.gd)
	def.checkpoints = f.checkpoints
	def.points = f.points
	return {def = def, f = f, turtle = t, req = req}


static func _ang_diff(a: float, b: float) -> float:
	return atan2(sin(a - b), cos(a - b))


# =============================================================================
# Validation (generateTracks.mjs validate())
# =============================================================================
func _validate(e: Dictionary) -> Dictionary:
	var def: Dictionary = e.def
	var f: Dictionary = e.f
	var req: Dictionary = e.req
	var RU: Dictionary = RULES.merged(req.get("rules", {}), true)
	var turtle: Turtle = e.turtle
	var tr: BuiltTrack = TrackBuilder.build_track(def)
	var issues: Array[String] = []
	var count: int = tr.count
	var N: int = tr.N
	var closed: bool = tr.closed
	var seg_len: float = tr.seg_len
	var px: PackedFloat32Array = tr.px
	var pz: PackedFloat32Array = tr.pz
	var py: PackedFloat32Array = tr.py
	var hw: PackedFloat32Array = tr.hw
	var bank: PackedFloat32Array = tr.bank
	var n: int = N if closed else count
	var L_: float = tr.length
	var heading := func(i: int) -> float: return tr.heading(tr.wrap(i))

	# curvature over +-2 samples
	var kappa: PackedFloat64Array = PackedFloat64Array()
	kappa.resize(count)
	for i in count:
		var a: int = i - 2 if closed else maxi(0, i - 2)
		var b: int = i + 2 if closed else mini(count - 1, i + 2)
		kappa[i] = _ang_diff(heading.call(b), heading.call(a)) / ((b - a) * seg_len)

	# meta
	if not THEMES.has(String(def.theme)):
		issues.append("unknown theme '%s'" % def.theme)
	if not (float(def.difficulty) >= 1 and float(def.difficulty) <= 5):
		issues.append("difficulty must be 1-5")
	if String(def.get("description", "")) == "" or String(def.description).length() > 110:
		issues.append("description missing or longer than 110 characters")

	# closure (turtle end vs start) and spline agreement
	var closure: float = float(f.closure) if closed else 0.0
	if closed and closure > RU.closure:
		issues.append("does not close: end is %.2f m from the start" % closure)
	var len_err: float = absf(L_ - float(f.length))
	if len_err > 0.002 * L_:
		issues.append("spline length %.1f m differs from the design %.1f m" % [L_, f.length])
	if req.has("minLength") and L_ < float(req.minLength):
		issues.append("too short: %.0f m < %s m" % [L_, req.minLength])
	if req.has("maxLength") and L_ > float(req.maxLength):
		issues.append("too long: %.0f m > %s m" % [L_, req.maxLength])

	# corner radius
	var min_r: float = INF
	var min_margin: float = INF
	var min_r_at: int = 0
	for i in count:
		if not closed and (i < 2 or i > count - 3):
			continue
		var r: float = 1.0 / maxf(1e-9, absf(kappa[i]))
		if r < min_r:
			min_r = r
		if r - hw[i] < min_margin:
			min_margin = r - hw[i]
			min_r_at = i
	if min_margin < RU.radiusMargin:
		issues.append("corner too tight at %.0f m: radius %.1f m < half width %.1f + %s m" % [min_r_at * seg_len, min_margin + hw[min_r_at], hw[min_r_at], RU.radiusMargin])

	# separation between different parts of the track
	var min_clear: float = INF
	var clear_at: Array = []
	var cell: float = 40.0
	var grid: Dictionary = {}
	for i in count:
		var key: int = int(floor(px[i] / cell)) * 100003 + int(floor(pz[i] / cell))
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		var lst: PackedInt32Array = grid[key]
		lst.append(i)
		grid[key] = lst
	for i in count:
		var cx: int = int(floor(px[i] / cell))
		var cz: int = int(floor(pz[i] / cell))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key: int = (cx + dx) * 100003 + (cz + dz)
				if not grid.has(key):
					continue
				for j: int in grid[key]:
					if j <= i:
						continue
					var d: int = j - i
					if closed:
						d = mini(d, N - d)
					var C: float = hw[i] + hw[j] + RU.clearance
					if d * seg_len < maxf(40.0, 1.6 * C):
						continue
					var dist: float = JsMath.hypot2(px[i] - px[j], pz[i] - pz[j])
					if dist - C < min_clear:
						min_clear = dist - C
						clear_at = [i, j, dist, C]
	if min_clear < 0.0:
		issues.append("parts of the track too close: %.0f m and %.0f m are %.1f m apart (need %.1f m)" % [int(clear_at[0]) * seg_len, int(clear_at[1]) * seg_len, clear_at[2], clear_at[3]])

	# grades, kickers, crests
	var grade := func(i: int) -> float:
		var den: float = (2.0 if closed else float(mini(count - 1, i + 1) - maxi(0, i - 1))) * seg_len
		return (py[tr.wrap(i + 1)] - py[tr.wrap(i - 1)]) / den
	var zone: PackedByteArray = PackedByteArray() # 1 = kicker ramp, 2 = landing slope
	zone.resize(count)
	var kick: Array[Dictionary] = []
	var span := func(a: int, b: int) -> PackedInt32Array:
		var out: PackedInt32Array = PackedInt32Array()
		var i: int = a
		while true:
			out.append(i)
			if i == b or out.size() > count:
				break
			i = tr.wrap(i + 1)
		return out
	for k in tr.kickers:
		var foot: int = k.foot
		var lip: int = k.lip
		var land: int = k.land
		var ramp_span: PackedInt32Array = span.call(foot, lip)
		var land_span: PackedInt32Array = span.call(lip, land)
		for i in ramp_span:
			zone[i] = 1
		for i in land_span:
			if i != lip:
				zone[i] = 2
		var ramp_max: float = -INF
		for i in ramp_span:
			ramp_max = maxf(ramp_max, grade.call(i))
		var land_min: float = INF
		for i in land_span:
			land_min = minf(land_min, grade.call(i))
		var land_len: float = land_span.size() * seg_len
		# straight landing zone: no heading change from the ramp foot to lip + 120 m
		var zone_end: int = lip + int(ceil(RU.landingZone / seg_len))
		var max_turn: float = 0.0
		for i in range(foot, zone_end + 1):
			max_turn = maxf(max_turn, absf(_ang_diff(heading.call(i), heading.call(lip))))
		if not closed and zone_end > count - 1:
			issues.append("kicker at %.0f m: the track ends inside the landing zone" % (lip * seg_len))
		var at: String = "kicker at %.0f m" % (lip * seg_len)
		if ramp_max > RU.maxKickerGrade + 1e-3:
			issues.append("%s: ramp grade %.1f %% > %s %%" % [at, ramp_max * 100.0, RU.maxKickerGrade * 100.0])
		if -land_min > RU.maxLandingGrade + 1e-3:
			issues.append("%s: landing slope %.1f %% > %s %%" % [at, -land_min * 100.0, RU.maxLandingGrade * 100.0])
		if land_len > RU.landingZone:
			issues.append("%s: landing slope (%.0f m) longer than the landing zone" % [at, land_len])
		if max_turn > RU.straightTol * DEGR:
			issues.append("%s: ramp/landing zone not straight (%.1f° heading change within %s m)" % [at, max_turn / DEGR, RU.landingZone])
		var hr: Array = req.get("kickerHeight", [2.0, 7.5])
		if float(k.height) < float(hr[0]) - 0.05 or float(k.height) > float(hr[1]) + 0.05:
			issues.append("%s: height %.1f m outside %s-%s m" % [at, k.height, hr[0], hr[1]])
		var kk: Dictionary = k.duplicate()
		kk.rampMax = ramp_max
		kk.landMin = land_min
		kk.s = lip * seg_len
		kick.append(kk)
	if req.has("kickers") and int(req.kickers) > 0 and kick.size() < int(req.kickers):
		issues.append("needs at least %d kickers, has %d" % [req.kickers, kick.size()])
	if req.has("kickers") and int(req.kickers) == 0 and kick.size():
		issues.append("should have no kickers")

	var max_grade: float = 0.0
	var max_grade_at: int = 0
	var min_crest: float = INF
	var crest_at: int = 0
	for i in n:
		if not closed and (i < 1 or i > count - 2):
			continue
		var g: float = grade.call(i)
		if zone[i] == 0 and absf(g) > max_grade:
			max_grade = absf(g)
			max_grade_at = i
		if zone[i] == 2 and g > RU.maxGrade + 1e-3:
			issues.append("climb of %.1f %% inside the landing at %.0f m" % [g * 100.0, i * seg_len])
		if not closed and (i < 4 or i > count - 5):
			continue
		var near: bool = false
		for k in kick:
			var a: int = int(k.foot) - 8
			var b: int = int(k.land) + 8
			if closed:
				if posmod(i - a, N) <= posmod(b - a, N):
					near = true
			elif i >= a and i <= b:
				near = true
		if near:
			continue
		var ypp: float = (py[tr.wrap(i + 4)] - 2.0 * py[i] + py[tr.wrap(i - 4)]) / pow(4.0 * seg_len, 2.0)
		if ypp < 0.0 and -1.0 / ypp < min_crest:
			min_crest = -1.0 / ypp
			crest_at = i
	var grade_limit: float = float(req.get("maxGrade", RU.maxGrade))
	if max_grade > grade_limit + 1e-3:
		issues.append("grade %.1f %% at %.0f m > %.0f %%" % [max_grade * 100.0, max_grade_at * seg_len, grade_limit * 100.0])
	if min_crest < RU.minCrestRadius:
		issues.append("crest at %.0f m too sharp: vertical radius %.0f m < %s m" % [crest_at * seg_len, min_crest, RU.minCrestRadius])

	# heights (and how well the spline reproduced the designed profile)
	var min_y: float = INF
	var max_y: float = -INF
	var prof: float = 0.0
	for i in count:
		min_y = minf(min_y, py[i])
		max_y = maxf(max_y, py[i])
		prof = maxf(prof, absf(py[i] - turtle.profile_at((i * seg_len * float(f.length)) / L_, closed)) if turtle != null else 0.0)
	if min_y < RU.minHeight - 0.01 or max_y > RU.maxHeight + 0.01:
		issues.append("heights %.1f-%.1f m outside %s-%s m" % [min_y, max_y, RU.minHeight, RU.maxHeight])
	if prof > 0.15:
		issues.append("built heights differ from the design by up to %.2f m (banking lift or too few points)" % prof)
	if req.has("minClimb") and max_y - min_y < float(req.minClimb):
		issues.append("elevation range %.1f m < %s m" % [max_y - min_y, req.minClimb])

	# width
	var w_min: float = INF
	var w_max: float = 0.0
	var taper: float = 0.0
	for i in count:
		w_min = minf(w_min, 2.0 * hw[i])
		w_max = maxf(w_max, 2.0 * hw[i])
		if closed or i < count - 1:
			taper = maxf(taper, absf(hw[tr.wrap(i + 1)] - hw[i]) / seg_len)
	if req.has("width") and (w_min < float(req.width[0]) - 0.05 or w_max > float(req.width[1]) + 0.05):
		issues.append("width %.1f-%.1f m outside %s-%s m" % [w_min, w_max, req.width[0], req.width[1]])
	if req.has("widthSpread") and w_max - w_min < float(req.widthSpread) - 0.05:
		issues.append("width should vary by >= %s m (is %.1f-%.1f m)" % [req.widthSpread, w_min, w_max])
	if taper > RU.maxTaper:
		issues.append("road width changes too abruptly (%.2f m per m)" % taper)

	# banking
	var max_bank: float = 0.0
	for i in count:
		max_bank = maxf(max_bank, absf(bank[i]) / DEGR)
	if max_bank > RU.maxBank + 0.5:
		issues.append("banking %.1f° > %s°" % [max_bank, RU.maxBank])
	if req.has("bank") and (max_bank < float(req.bank[0]) - 0.5 or max_bank > float(req.bank[1]) + 0.5):
		issues.append("max banking %.1f° outside %s-%s°" % [max_bank, req.bank[0], req.bank[1]])

	# hairpins: >= 150° of heading change within 150 m
	var hairpins: int = 0
	var W: int = JsMath.roundi(150.0 / seg_len)
	var i_h: int = 0
	while i_h < n - (0 if closed else W):
		var turn: float = 0.0
		for k in W:
			turn += _ang_diff(heading.call(i_h + k + 1), heading.call(i_h + k))
		if absf(turn) >= 150.0 * DEGR:
			hairpins += 1
			i_h += W
		i_h += 1
	if req.has("hairpins") and hairpins < int(req.hairpins):
		issues.append("needs >= %d hairpins, has %d" % [req.hairpins, hairpins])

	# checkpoints
	var cps: PackedInt32Array = tr.cp_samples
	var gates: Array[float] = []
	gates.append(0.0 if closed else tr.start_idx * seg_len)
	for c in cps:
		gates.append(c * seg_len)
	gates.append(L_ if closed else tr.finish_idx * seg_len)
	var gaps: Array[float] = []
	for k in range(1, gates.size()):
		var g: float = gates[k] - gates[k - 1]
		gaps.append(g)
		if g < float(RU.cpGap[0]) or g > float(RU.cpGap[1]):
			issues.append("gap %d between gates is %.0f m (allowed %s-%s m)" % [k, g, RU.cpGap[0], RU.cpGap[1]])
	for c in cps:
		for k in kick:
			var d: float = c - int(k.foot)
			if closed:
				d = fmod(fmod(d, N) + N + N / 2.0, N) - N / 2.0
			if d * seg_len >= -20.0 and d * seg_len <= posmod(int(k.lip) - int(k.foot), N) * seg_len + RU.landingZone:
				issues.append("checkpoint at %.0f m is on the jump at %.0f m" % [c * seg_len, k.s])

	# surfaces: known ids, no short patches, the start grid on asphalt
	var surf_txt: PackedStringArray = []
	for r: Variant in def.get("surfaces", []):
		if not (r is Array) or (r as Array).size() < 3 or not Surfaces.has(String(r[0])):
			issues.append("bad surface range %s (known: %s)" % [r, ", ".join(Surfaces.DEFS.map(func(d: Dictionary) -> String: return String(d.id)))])
	if tr.has_surfaces():
		var runs: Array = [] # [surface, first sample, samples]
		var i_r: int = 0
		while i_r < count:
			var j_r: int = i_r
			while j_r + 1 < count and tr.surface[j_r + 1] == tr.surface[i_r]:
				j_r += 1
			runs.append([int(tr.surface[i_r]), i_r, j_r - i_r + 1])
			i_r = j_r + 1
		if closed and runs.size() > 1 and int(runs[0][0]) == int(runs[runs.size() - 1][0]):
			runs[0][2] = int(runs[0][2]) + int(runs[runs.size() - 1][2]) # one stretch across the line
			runs.pop_back()
		var share: Dictionary = {}
		for r: Array in runs:
			share[r[0]] = int(share.get(r[0], 0)) + int(r[2])
			if int(r[0]) != Surfaces.ASPHALT and int(r[2]) * seg_len < RU.surfaceMin:
				issues.append("%s stretch at %.0f m is only %.0f m long (at least %s m)" % [Surfaces.id(r[0]), int(r[1]) * seg_len, int(r[2]) * seg_len, RU.surfaceMin])
		for k: int in share:
			if k != Surfaces.ASPHALT:
				surf_txt.append("%s %.0f%%" % [Surfaces.id(k), 100.0 * share[k] / count])
		if surf_txt.size() > 2:
			issues.append("%d surfaces besides asphalt: the road's look carries two (Surfaces.slots)" % surf_txt.size())
		var a_s: int = tr.start_line - JsMath.roundi(RU.startAsphalt / seg_len)
		var b_s: int = tr.start_idx + JsMath.roundi(RU.startAsphalt / seg_len)
		for i in range(a_s, b_s + 1):
			if tr.surface[tr.wrap(i)] != Surfaces.ASPHALT:
				issues.append("the start grid is not on asphalt (%s at %.0f m)" % [Surfaces.id(tr.surface[tr.wrap(i)]), tr.wrap(i) * seg_len])
				break

	# start / finish on straights
	var straight_run := func(from: int, dir: int, mx: float) -> float:
		var h0: float = heading.call(from)
		var m: float = 0.0
		var k: int = 1
		while k * seg_len <= mx:
			var i: int = from + dir * k
			if not closed and (i < 0 or i > count - 1):
				break
			if absf(_ang_diff(heading.call(i), h0)) > RU.straightTol * DEGR:
				break
			m = k * seg_len
			k += 1
		return m
	var start_run: float = straight_run.call(tr.start_idx, 1, 400.0)
	if start_run < RU.startStraight:
		issues.append("only %.0f m of straight after the start (need %s)" % [start_run, RU.startStraight])
	var start_flat: float = 0.0
	var i_s: int = tr.start_idx - 6
	while i_s <= tr.start_idx + RU.startStraight / seg_len:
		start_flat = maxf(start_flat, absf(grade.call(tr.wrap(i_s))))
		i_s += 1
	if start_flat > 0.04:
		issues.append("start area not flat (grade %.1f %%)" % (start_flat * 100.0))
	if closed:
		var back: float = straight_run.call(0, -1, RU.finishStraight)
		if back < RU.finishStraight - seg_len:
			issues.append("start/finish line not on a straight (%.0f m straight before it)" % back)
	else:
		var back: float = straight_run.call(tr.finish_idx, -1, RU.finishStraight)
		if back < RU.finishStraight - seg_len:
			issues.append("finish not on a straight (%.0f m straight before it)" % back)
		if float(def.startAt) != RUN_IN or float(def.runOff) != RUN_OFF:
			issues.append("sprint needs startAt %s and runOff %s (has %s / %s)" % [RUN_IN, RUN_OFF, def.startAt, def.runOff])
		var run_in: float = straight_run.call(tr.start_idx, -1, RUN_IN)
		if run_in < tr.start_idx * seg_len - seg_len:
			issues.append("road before the start is not straight (%.0f m)" % run_in)
		var run_out: float = straight_run.call(tr.finish_idx, 1, RUN_OFF)
		var run_flat: float = 0.0
		for i in range(tr.finish_idx, count - 1):
			run_flat = maxf(run_flat, absf(grade.call(i)))
		if (count - 1 - tr.finish_idx) * seg_len < RUN_OFF - seg_len:
			issues.append("only %.0f m of road after the finish (need %s)" % [(count - 1 - tr.finish_idx) * seg_len, RUN_OFF])
		if run_out < RUN_OFF - 2.0 * seg_len:
			issues.append("run-off after the finish not straight (%.0f m)" % run_out)
		if run_flat > 0.04:
			issues.append("run-off after the finish not flat (grade %.1f %%)" % (run_flat * 100.0))

	var kick_grade: float = 0.0
	var land_grade: float = 0.0
	for k in kick:
		kick_grade = maxf(kick_grade, k.rampMax)
		land_grade = maxf(land_grade, -float(k.landMin))
	return {
		def = def, tr = tr, issues = issues, kick = kick, gaps = gaps,
		stats = {
			length = L_, race = L_ if closed else (tr.finish_idx - tr.start_idx) * seg_len, laps = def.get("laps", 1) if closed else 1,
			minR = min_r, minMargin = min_margin, minY = min_y, maxY = max_y, maxGrade = max_grade, minClear = min_clear, closure = closure,
			wMin = w_min, wMax = w_max, maxBank = max_bank, hairpins = hairpins, cps = cps.size(), minCrest = min_crest, startRun = start_run,
			prof = prof, kickGrade = kick_grade, landGrade = land_grade, points = (def.points as Array).size(),
			surfaces = " ".join(surf_txt),
		},
	}


# =============================================================================
# Output: data/tracks.json (the same fields and point format as trackData.js)
# =============================================================================

## The definitions as JSON text: one definition per block, four points a line.
static func tracks_json(defs: Array) -> String:
	var out: String = "[\n"
	for di in defs.size():
		var def: Dictionary = defs[di]
		out += "  {\n"
		for k: String in def.keys():
			if k == "points":
				continue
			out += "    %s: %s,\n" % [JSON.stringify(k), _value(def[k])]
		out += "    \"points\": [\n"
		var pts: Array = def.points
		var w: float = float(def.width)
		var i: int = 0
		while i < pts.size():
			var line: PackedStringArray = []
			for p: Array in pts.slice(i, i + 4):
				line.append(_point(p, w))
			out += "      " + ", ".join(line) + ("," if i + 4 < pts.size() else "") + "\n"
			i += 4
		out += "    ]\n  }%s\n" % ("," if di < defs.size() - 1 else "")
	return out + "]\n"


## A point the way trackData.js writes it: [x, z, h], then bank if it isn't 0 or the width differs, then the width if it differs.
static func _point(p: Array, w: float) -> String:
	var v: PackedStringArray = [JsMath.num_to_js(p[0]), JsMath.num_to_js(p[1]), JsMath.num_to_js(p[2])]
	if float(p[3]) != 0.0 or float(p[4]) != w:
		v.append(JsMath.num_to_js(p[3]))
	if float(p[4]) != w:
		v.append(JsMath.num_to_js(p[4]))
	return "[" + ", ".join(v) + "]"


static func _value(v: Variant) -> String:
	if v is String:
		return JSON.stringify(v)
	if v is Array:
		var parts: PackedStringArray = []
		for x: Variant in v:
			parts.append(_value(x))
		return "[" + ",".join(parts) + "]"
	return JsMath.num_to_js(float(v))

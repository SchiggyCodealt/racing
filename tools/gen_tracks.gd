extends SceneTree
## gen_tracks.gd: regenerates data/tracks.json from the turtle programs below
## and validates every track against the design rules (port of
## web/tools/generateTracks.mjs; the overview SVG of the web version is not
## made here).
##
##   godot --headless --path . --script res://tools/gen_tracks.gd                validate, then write data/tracks.json
##   godot --headless --path . --script res://tools/gen_tracks.gd -- --check     validate and compare with data/tracks.json, write nothing
##   ... -- --out=/abs/path.json                                                  write somewhere else
##   ... -- --tracks=a,b --out=/abs/path.json                                     (v8.2) only these, written even when a
##                                                                                rule is broken: drafts for tools/land/sheet.py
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
##   - (v8.2) a track with land of its own (WILD; WILD_RULES) is laid out on a landscape, by the points of
##     the map its corners go through (Turtle.road / loop): it climbs as much as the place asks for (grades
##     up to 12 %, 14 % downhill), its loose stretches keep 70 m away from each other (edge to edge; open
##     land to drive on lies between), 25 m where asphalt with barriers is one of the two, crests are
##     rounder (450 m), and at least one stretch of asphalt is 150 m or longer (barriers stand along it)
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
## (v8.2) what is different for the tracks with land of their own
const WILD_RULES: Dictionary = {
	maxHeight = 260.0,
	clearance = 25.0,
	looseClearance = 70.0, # m between two loose stretches
	maxDrop = 0.14, # downhill (uphill 12 %: TrackBuilder takes more for a jump's ramp)
	minCrestRadius = 450.0,
	asphaltRun = 150.0, # m, the longest stretch of asphalt at least
}
## (v8.3) and for the walled tracks on real land: hills, but no loose ground
const WALLED_RULES: Dictionary = {
	maxHeight = 130.0,
	clearance = 14.0,
	minCrestRadius = 450.0,
}
const RUN_IN: float = 36.0
const RUN_OFF: float = 250.0
const THEMES: Array[String] = ["meadow", "desert", "alpine", "canyon", "dusk", "night", "seaside", "autumn", "arctic", "highland",
	"pinewood", "dunes", "frozen", "jungle", "riviera", "parkland", "styria", "sarthe", "pass",
	"farmland", "vineyards", "speedway", "quarry", "bay", "cliffs", "beach", "city"]
const DEGR: float = PI / 180.0
## (v8.2) tracks in land of their own (data/sites/<id>/, made by tools/land/; docs/3d-offroad.md)
const WILD: Array[String] = ["hairpin-valley", "ramp-rally", "mountain-pass", "canyon-run", "forest-rally", "northern-lights",
	"summit-rush", "pine-ridge", "dune-sea", "frozen-lake", "monsoon-trail"]
## (v8.3) the same for the tracks with walls all the way: the land is only for the eye (docs/3d-walled.md)
const WALLED: Array[String] = ["rookie-oval", "banked-speedway", "technical-trial", "grand-marathon", "coastal-gp", "night-highway",
	"lighthouse-bay", "seaside-stunts"]

## The designs, in menu order: {kind, meta, make (Callable), close (closeLoop options), req}
var designs: Array[Dictionary] = []


func _initialize() -> void:
	_define()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var check_only: bool = args.has("--check")
	var out_path: String = OUT_PATH
	var draft: bool = false
	for a in args:
		if a.begins_with("--out="):
			out_path = a.substr(6)
		if a.begins_with("--tracks="):
			var only: PackedStringArray = a.substr(9).split(",")
			draft = true
			designs = designs.filter(func(d: Dictionary) -> bool: return only.has(String(d.meta.id)))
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
	if failed and not draft:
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


## (v8.2) A circuit through points of the map (Turtle.loop): it closes by itself.
func _loop(meta: Dictionary, make: Callable, req: Dictionary = {}) -> void:
	designs.append({kind = "circuit", meta = meta, make = make, close = {}, req = req, by_points = true})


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
	# 1 - Rookie Oval (v8.3: over the farmland): a wide, flowing beginner circuit. Down to the stream, a
	# long climb through the meadows, an S over the top of the rise and a sweeping run back down.
	_loop({id = "rookie-oval", name = "Rookie Oval", difficulty = 1, width = 22, theme = "farmland",
		description = "A wide, flowing loop over gentle farmland hills: learn the car and carry speed through the sweepers."},
		func() -> Turtle: return Turtle.loop([
			[55, 455, 7, 100, {bank = 6}],                      # down at the stream
			[285, 445, 11, 80, {bank = 6}],
			[300, 270, 17, 150, {bank = 4}],                    # the S over the rise
			[400, 80, 21, 130, {bank = 5}],
			[385, -225, 15, 95, {bank = 6}],
			[5, -300, 10, 105, {bank = 6, then = [[10, "width", 22, 60]]}],
		], 400, {width = 22, y = 9, then = [[60, "width", 20, 60], [80, "y", 9]]}).ease(25),
		{minLength = 1600, width = [18, 22], maxGrade = 0.06, minClimb = 10, kickers = 0})

	# 2 - Hairpin Valley (v8.2: a real mountainside): from the village on the valley floor up three
	# switchbacks, 55 m to the ridge, along it over two crests with the whole valley below, and down
	# two more. Asphalt in the valley and on the lower legs; packed snow from half-way up, over the
	# ridge and into the descent, its switchbacks wide enough to slide through.
	_loop({id = "hairpin-valley", name = "Hairpin Valley", difficulty = 2, width = 14, theme = "alpine",
		description = "Climb three switchbacks into the snow, cross the ridge and drop down two more: brake early, power out."},
		func() -> Turtle: return Turtle.loop([
			[300, -5, 11, 34, {out = 34}],                      # out of the village, up the slope
			[285, -92, 18, 26],
			[165, -112, 25, 120],                               # round a spur
			[28, -145, 32, 25, {bank = 7, then = [[0, "surface", "snow"]]}],
			[165, -208, 45, 130],
			[290, -205, 54, 34],
			[290, -308, 61, 40, {out = 50}],
			[150, -347, 65, 110],                               # the ridge
			[10, -310, 64, 90],
			[-120, -358, 66, 80],
			[-255, -355, 62, 46, {into = 50}],                  # off the ridge
			[-275, -260, 55, 32],
			[-150, -222, 45, 120, {then = [[10, "surface", "asphalt"]]}],
			[-32, -178, 37, 25, {bank = 7}],
			[-170, -125, 26, 110],
			[-300, -95, 18, 44],
			[-335, 25, 12, 46],
			[-190, 78, 11, 130, {then = [[20, "y", 11]]}],      # the village
		], 330, {width = 14, y = 11, then = [[60, "y", 11], [160, "width", 15]]}).width(14, 40).ease(18),
		{minLength = 2200, hairpins = 3, minClimb = 40, kickers = 0})

	# 3 - Ramp Rally (v8.2: a desert plain under mesas): a jump off the start, up through a dry wash
	# onto the table, a long jump along its top, the big one off its edge, and a last one home.
	_loop({id = "ramp-rally", name = "Ramp Rally", difficulty = 3, width = 15, theme = "desert",
		description = "Four kicker jumps from 4 to 7 m: hit each ramp straight and land on the long run-outs."},
		func() -> Turtle: return Turtle.loop([
			[420, 10, 8, 60, {bank = 8}],
			[450, -140, 8.5, 100],                              # through the wash
			[570, -245, 14, 65, {bank = 7}],
			[520, -400, 21, 55, {bank = 8, then = [[60, "jump", {h = 5.5, ramp = 28, run = 40, y = 23}]]}],
			[60, -410, 23, 80, {bank = 6, then = [[5, "jump", {h = 7, ramp = 34, drop = 5, run = 40, y = 23}]]}],
			[-220, -180, 17, 60],
			[-350, -265, 19, 55],
			[-485, -140, 13, 70],
			[-430, 20, 9, 55, {then = [[0, "surface", "asphalt"], [10, "jump", {h = 5, ramp = 26, drop = 1.5, run = 40, y = 9}]]}],
		], 420, {width = 15, y = 7.5, then = [[95, "jump", {h = 4.2, ramp = 22, run = 40, y = 7.5}], [250, "surface", "dirt"]]}).ease(18),
		{minLength = 2000, kickers = 4, kickerHeight = [4, 7]})

	# 4 - Banked Speedway (v8.3): a superspeedway: a dogleg on the front stretch, a tall banked bowl, a
	# back stretch over the infield tunnel's rise, a second dogleg and two more bowls, all of it flat out.
	_circuit({id = "banked-speedway", name = "Banked Speedway", difficulty = 3, width = 18, theme = "speedway",
		description = "Tall banked bowls and two doglegs hold the car at full speed: trust the banking and stay flat out."},
		func(a: float, b: float) -> Turtle: return (Turtle.new({width = 18, y = 6})
			.S(a, {y = 6})
			.L(22, 330, {bank = 12})                 # the front stretch's dogleg
			.S(110, {y = 6})
			.L(158, 150, {bank = 27})                # the big bowl
			.S(60, {y = 7}).S(170, {y = 11.5}).S(170, {y = 7.5})  # over the infield tunnel
			.R(40, 210, {bank = 14})
			.S(110, {y = 8})
			.L(130, 135, {bank = 29})                # the tall bowl
			.S(b, {y = 11})
			.L(90, 165, {bank = 25})
			.S(130, {y = 6})),
		{a0 = 250, b0 = 120, minA = 200, minB = 50},
		{minLength = 2500, bank = [20, 30], minClimb = 5, kickers = 0})

	# 5 - Technical Trial (v8.3: down a quarry and up again): along the rim, a jump off its first bench, a
	# narrow chicane, down the haul road to the lake at the bottom, round it, and a switchback climb back up
	# through banked sweepers. The road narrows to 10 m and widens to 16.
	_loop({id = "technical-trial", name = "Technical Trial", difficulty = 4, width = 14, theme = "quarry",
		description = "Down the quarry's terraces and up again: a jump, narrow chicanes, banked sweepers and switchbacks."},
		func() -> Turtle: return Turtle.loop([
			[14, 262, 50, 30, {then = [[5, "jump", {h = 5, ramp = 26, drop = 4, run = 40, y = 50}], [205, "width", 10, 40]]}],
			[345, 266, 44, 26],                                 # the chicane between the blocks
			[395, 222, 41, 26, {then = [[10, "width", 14, 40]]}],
			[640, 205, 31, 45, {bank = 8}],
			[650, -60, 17, 55, {bank = 10}],                    # down the haul road
			[505, -45, 11, 60, {bank = 6}],
			[430, 78, 9, 70, {bank = 7}],                       # round the lake
			[262, 85, 11, 48, {bank = 7, then = [[10, "width", 16, 30]]}],
			[245, -75, 23, 26, {bank = 7}],
			[425, -118, 34, 24, {bank = 7, then = [[10, "width", 14, 40]]}],
			[270, -172, 42, 60, {bank = 12}],                   # the banked sweepers
			[150, -150, 47, 60, {bank = 14}],
			[20, -205, 51, 42, {bank = 9, then = [[0, "width", 16, 50]]}],
		], 270, {width = 16, y = 50, then = [[60, "width", 12, 40], [110, "y", 50]]}).ease(14),
		{minLength = 2500, width = [10, 16], widthSpread = 5.5, minClimb = 38, kickers = 1})

	# 6 - Grand Marathon (v8.3: through a wine country): the long point-to-point run with every element.
	# Vineyard slopes and a village, a banked bowl, switchbacks up into the forest, over the tops past the
	# castle, a narrow twisting descent, a second bowl down in the valley, the viaduct and a village home.
	_sprint({id = "grand-marathon", name = "Grand Marathon", difficulty = 5, width = 15, theme = "vineyards",
		description = "Over 6 km through the vineyards: jumps, switchbacks, banked bowls, a viaduct and narrow villages."},
		func() -> Turtle: return Turtle.new({width = 16, x = 0, z = 0, y = 22, then = [[150, "y", 22], [150, "width", 15]]}).road([
			[400, 0, 25, 240, {bank = 6}],
			[650, -120, 33, 220, {bank = 6, then = [[0, "jump", {h = 5, ramp = 26, drop = 1, run = 40, y = 34}]]}],
			[1080, -125, 28, 130, {bank = 6}],
			[1230, 20, 23, 110, {bank = 6, then = [[0, "width", 12, 40]]}],
			[1420, 32, 24, 45],                                 # the first village
			[1475, -50, 27, 45, {then = [[10, "width", 16, 40]]}],
			[1830, -95, 36, 105, {bank = 22}],                  # the banked bowl among the vines
			[1810, -330, 46, 105, {bank = 22, then = [[20, "width", 15, 40]]}],
			[1560, -350, 55, 140],
			[1420, -480, 64, 80, {bank = 7, then = [[0, "width", 17, 30]]}],
			[1190, -510, 78, 25, {bank = 8}],                   # the switchbacks
			[1395, -600, 92, 25, {bank = 8, then = [[20, "width", 15, 40]]}],
			[1130, -665, 107, 110],                             # the forest on the tops
			[930, -590, 112, 130],
			[800, -455, 104, 70, {bank = 7, then = [[0, "width", 11, 40]]}],
			[650, -470, 95, 42],
			[590, -560, 87, 42, {then = [[0, "width", 15, 40]]}],
			[380, -585, 73, 130, {then = [[10, "jump", {h = 6, ramp = 30, drop = 5, run = 40, y = 69}]]}],
			[-30, -490, 58, 100, {bank = 7}],
			[-235, -585, 43, 110, {bank = 20}],                 # the wide bowl in the valley
			[-210, -860, 32, 120, {bank = 18, then = [[10, "y", 31], [225, "y", 31]]}],
			[165, -930, 30, 160],
			[430, -900, 24, 120, {then = [[0, "width", 12, 40]]}],
			[560, -945, 22, 38, {bank = 5}],                    # the second village
			[640, -915, 21, 38, {bank = 5, then = [[0, "width", 16, 40]]}],
			[960, -985, 24, 250],
			[1240, -960, 22, 250, {then = [[-330, "y", 21], [-250, "y", 21]]}],
			[1900, -990, 21, 0],
		]).ease(20),
		{minLength = 6000, minClimb = 80, kickers = 2})

	# 7 - Coastal GP (v8.3: through a harbour town): along the harbour front, up through the town in fast
	# sweeps to the terraces 40 m above, down two hairpins to the sea and back through the long
	# covered stretch under the cliff; a wide main straight, a narrow final sector.
	_loop({id = "coastal-gp", name = "Coastal GP", difficulty = 3, width = 14, theme = "bay",
		description = "A harbour-town grand prix at sunset: up through the streets, hairpins down and a dash along the sea."},
		func() -> Turtle: return Turtle.loop([
			[-14, 350, 5, 30, {bank = 4}],                      # away from the quay
			[-130, 335, 9, 60],
			[-310, 390, 18, 95, {bank = 7}],
			[-465, 245, 29, 90, {bank = 7}],
			[-455, 75, 38, 80, {bank = 5}],                     # the square at the top
			[-575, -65, 43, 70, {bank = 6}],
			[-545, -215, 42, 50, {bank = 6}],
			[-290, -235, 32, 23, {bank = 6}],                   # the hairpins down
			[-500, -345, 21, 24, {bank = 6, then = [[10, "width", 13, 40]]}],
			[-210, -390, 9, 60, {bank = 6}],
			[-70, -500, 5.5, 60, {bank = 6}],                   # out on the point
			[25, -350, 5, 170, {bank = 6}],                     # along the sea, under the cliff
			[-3, -170, 5, 90, {bank = 2, then = [[0, "width", 18, 60]]}],
		], 420, {width = 18, y = 4.5, then = [[60, "y", 4.5], [110, "width", 14, 80]]}).ease(18),
		{minLength = 2700, width = [12, 18], minClimb = 35, hairpins = 1, kickers = 0})

	# 8 - Mountain Pass (v8.2: a real pass, 130 m up): a dirt road through the spruce woods of the
	# valley, three asphalt switchbacks up its headwall, packed snow past the lake and the pass house,
	# three switchbacks down the other side and a fast run out.
	_sprint({id = "mountain-pass", name = "Mountain Pass", difficulty = 4, width = 13, theme = "pass",
		description = "A sprint over the pass: a dirt valley, switchbacks up to the snowy summit and a fast, twisting descent."},
		func() -> Turtle: return Turtle.new({width = 14, x = 0, z = 80, y = 12, then = [[150, "surface", "dirt"], [150, "y", 13]]}).road([
			[0, -210, 15, 150],
			[-120, -400, 22, 120],
			[-60, -590, 30, 90],
			[-175, -735, 39, 75, {then = [[10, "surface", "asphalt"]]}],
			[-140, -860, 47, 42, {bank = 8}],
			[130, -895, 66, 24, {bank = 10}],
			[-125, -975, 84, 25, {bank = 10}],
			[130, -1060, 102, 26, {bank = 10, then = [[0, "surface", "snow"]]}],
			[-100, -1150, 119, 48],
			[-60, -1300, 129, 75],
			[-150, -1440, 136, 75],
			[-60, -1580, 140, 90],
			[60, -1700, 139, 68],
			[0, -1855, 131, 50, {into = 40, out = 25, then = [[0, "surface", "asphalt"]]}],
			[200, -1925, 114, 25, {bank = 10}],
			[-60, -2005, 95, 26, {bank = 10}],
			[200, -2090, 77, 27, {bank = 10}],
			[-30, -2180, 60, 60, {bank = 8, then = [[0, "surface", "dirt"]]}],
			[-40, -2360, 46, 140],
			[30, -2520, 38, 160, {then = [[10, "surface", "asphalt"], [-310, "y", 34], [-260, "y", 33.5]]}],
			[40, -2950, 33.5, 0],
		]).ease(20),
		{minLength = 4300, minClimb = 100})

	# 9 - Canyon Run (v8.2: two gorges and the badlands between them): out along the south canyon on
	# asphalt, the turnaround and the dry river bed of the north canyon on dirt, a hairpin up to the
	# mine and back, blind crests, two jumps and tight S-bends.
	_loop({id = "canyon-run", name = "Canyon Run", difficulty = 5, width = 12, theme = "canyon",
		description = "Out and back through narrow red-rock badlands with jumps, blind crests and tight S-bends: the hardest circuit."},
		func() -> Turtle: return Turtle.loop([
			[280, 0, 10, 50, {bank = 6}],
			[360, 62, 11, 50, {bank = 6, then = [[5, "jump", {h = 4.5, lead = 15, run = 40, y = 11}]]}],
			[650, 94, 13, 45, {bank = 8}],
			[730, -18, 17, 36, {bank = 8, then = [[10, "surface", "dirt"]]}],
			[880, -40, 21, 80],
			[1005, -125, 22, 45, {bank = 8}],
			[995, -268, 25, 42, {bank = 8}],
			[850, -322, 30, 90],                                # a blind crest
			[710, -268, 25, 50, {bank = 7}],
			[594, -328, 24, 50, {bank = 7, then = [[5, "jump", {h = 5, drop = 3, run = 40, y = 24}], [-15, "surface", "asphalt"]]}],
			[277, -340, 21, 29, {bank = 6}],
			[235, -470, 31, 24],                                # the mine's hairpin
			[193, -335, 21, 29, {bank = 6, then = [[10, "surface", "dirt"]]}],
			[55, -275, 17, 75],
			[-70, -335, 15, 50, {bank = 7}],
			[-200, -240, 12, 55, {bank = 7}],
			[-185, -95, 11.5, 80],
			[-130, 5, 10, 42, {bank = 6, then = [[0, "surface", "asphalt"]]}],
		], 300, {width = 13, y = 10, then = [[80, "width", 12]]}).width(13, 40).ease(15),
		{minLength = 2600, width = [12, 13], kickers = 2})

	# 10 - Night Highway (v8.3: a ring through the city): long straights joined by slow, heavy-braking
	# corners; over the river on two bridges, over a cross street, and down through a tunnel under the
	# blocks. The fastest circuit, built for nitro.
	_loop({id = "night-highway", name = "Night Highway", difficulty = 2, width = 18, theme = "city",
		description = "Kilometre-long straights, two bridges and a tunnel: brake hard for the slow corners, fire the nitro out."},
		func() -> Turtle: return Turtle.loop([
			[-8, 700, 11, 30, {bank = 4}],
			[-205, 735, 10, 32, {bank = 4, then = [[40, "y", 10], [200, "y", 15], [320, "y", 15], [480, "y", 10]]}],  # the big bridge
			[-262, 130, 10, 520, {bank = 3, then = [[10, "y", 10.5], [155, "y", 14], [300, "y", 10]]}],  # over the cross street
			[-292, -345, 10, 34, {bank = 4, then = [[5, "y", 9.7], [140, "y", 3.5], [-140, "y", 3.5], [-5, "y", 9.7]]}],  # the tunnel
			[232, -352, 10, 105, {bank = 12}],
			[238, -165, 10, 40, {bank = 6}],
			[14, -150, 10, 30, {bank = 4}],
		], 720, {width = 18, y = 10, then = [[90, "y", 10], [350, "y", 14], [470, "y", 14], [620, "y", 11]]}).ease(25),
		{minLength = 2800, minClimb = 10, kickers = 0})

	# 11 - Lighthouse Bay (v8.3: an Atlantic coast): long, constant-radius sweepers made for holding
	# drifts: along the cliff tops, down to the fishing harbour, up over the moor and round the lighthouse
	# on its headland.
	_loop({id = "lighthouse-bay", name = "Lighthouse Bay", difficulty = 3, width = 17, theme = "cliffs",
		description = "Long sweepers along the cliffs, down to the harbour and round the lighthouse: hold the drift."},
		func() -> Turtle: return Turtle.loop([
			[60, 20, 31, 120, {bank = 4}],
			[215, 145, 18, 95, {bank = 4}],
			[425, 125, 8, 85, {bank = 5}],                      # the harbour
			[470, -80, 11, 80, {bank = 5}],
			[270, -160, 23, 95, {bank = 4}],
			[95, -130, 32, 110, {bank = 4}],
			[-75, -245, 39, 105, {bank = 4}],                   # over the moor
			[-385, -240, 43, 85, {bank = 5}],
			[-430, -90, 41, 130, {bank = 4}],
			[-470, 70, 39, 66, {bank = 5, then = [[0, "width", 18, 60]]}],  # the headland
		], 330, {width = 18, y = 36, then = [[60, "width", 17, 60], [90, "y", 36]]}).ease(20),
		{minLength = 2200, minClimb = 30, kickers = 0})

	# 12 - Seaside Stunts (v8.3: along the front of a resort): a point-to-point run over six kickers:
	# off the cliff-top green, down to the promenade, inland over the dunes and back to the sea front.
	_sprint({id = "seaside-stunts", name = "Seaside Stunts", difficulty = 4, width = 16, theme = "beach",
		description = "Six kickers along the sea front, with step-downs and a 7.5 m launch: line up straight and fly far."},
		func() -> Turtle: return Turtle.new({width = 16, x = 0, z = 0, y = 22, then = [[105, "jump", {h = 4.5, drop = 3, run = 40, y = 22}]]}).road([
			[430, 0, 18, 55, {bank = 8, then = [[0, "jump", {h = 5.5, drop = 4, run = 40, y = 17}]]}],
			[640, 285, 11, 60, {bank = 8, then = [[0, "jump", {h = 7, drop = 2, run = 40, y = 9}]]}],
			[1015, 300, 6, 75, {bank = 7}],                     # the promenade
			[1130, 185, 8, 60, {bank = 6}],
			[1290, 70, 15, 60, {bank = 7, then = [[10, "jump", {h = 4.5, drop = 6, run = 40, y = 16}]]}],  # off the dune
			[1640, 95, 9, 55, {bank = 8}],
			[1720, 270, 6, 55, {bank = 8, then = [[0, "jump", {h = 6, drop = 1, run = 40, y = 6}]]}],  # by the pier
			[2085, 285, 6, 80, {bank = 7}],
			[2215, 170, 12, 70, {bank = 7, then = [[0, "jump", {h = 7.5, drop = 6, run = 40, y = 12}]]}],
			[2560, 190, 6, 120, {bank = 5, then = [[60, "y", 5], [-255, "y", 5]]}],
			[3080, 290, 5, 0],
		]).ease(12),
		{minLength = 3000, minClimb = 15, kickers = 6})

	# 13 - Forest Rally (v6.4; v8.2: rolling hills): a rally stage through an autumn forest, nearly all
	# dirt: over the hills, down to the mill at the stream, up again; asphalt through the village at
	# the start and finish. Fast, flowing bends to slide through, crests and two jumps.
	_loop({id = "forest-rally", name = "Forest Rally", difficulty = 3, width = 14, theme = "autumn",
		description = "A dirt rally stage through the autumn woods: flowing bends to slide through, crests and a jump."},
		func() -> Turtle: return Turtle.loop([
			[245, 0, 13, 65, {bank = 8}],
			[330, 135, 19, 110],
			[450, 225, 25, 65, {bank = 8, then = [[5, "jump", {h = 4, drop = 2, run = 40, y = 26}]]}],
			[440, 582, 22.5, 80, {bank = 8}],
			[290, 615, 16.5, 110],
			[150, 528, 10, 65, {bank = 7}],                     # down at the stream
			[30, 605, 15, 55, {bank = 9}],
			[-105, 550, 24, 60, {bank = 10, then = [[5, "jump", {h = 5.5, run = 40, y = 25}]]}],
			[-220, 205, 27, 65, {bank = 7}],
			[-80, 165, 25, 36, {bank = 7}],
			[-125, 75, 21, 32, {bank = 7}],
			[-295, 60, 14, 45],
			[-290, -40, 12, 40, {then = [[0, "surface", "asphalt"], [40, "y", 12]]}],
		], 240, {width = 14, y = 12, then = [[130, "surface", "dirt"]]}).ease(18),
		{minLength = 2200, kickers = 2})

	# 14 - Northern Lights (v6.4; v8.2: over a fell above the frozen river): a night circuit on packed
	# snow under the aurora. Steep banked snow bowls carry the speed, the flat corners need patience;
	# only the start straight and a short cleared stretch past the lodge are asphalt.
	_loop({id = "northern-lights", name = "Northern Lights", difficulty = 4, width = 16, theme = "arctic",
		description = "Packed snow under the aurora: banked snow bowls, a jump and long slides. Smooth hands win here."},
		func() -> Turtle: return Turtle.loop([
			[260, 10, 10, 160],
			[400, 50, 10, 150],
			[650, 0, 14, 75, {bank = 22, then = [[5, "jump", {h = 5, run = 40, y = 16}]]}],
			[450, -375, 17, 120],
			[475, -550, 28, 120],
			[360, -700, 38, 66, {bank = 24, then = [[10, "surface", "asphalt"]]}],
			[225, -530, 41, 75],
			[55, -570, 42, 75, {then = [[0, "surface", "snow"]]}],
			[-110, -450, 38, 180],
			[-245, -315, 27, 110],
			[-405, -235, 19, 75, {bank = 18}],
			[-385, -30, 12, 80, {bank = 20, then = [[60, "surface", "asphalt"]]}],
		], 260, {width = 16, y = 10, then = [[150, "surface", "snow"]]}).ease(20),
		{minLength = 2400, kickers = 1})

	# 15 - Summit Rush (v6.4; v8.2: a real mountain, 125 m up): the finale, on every surface: fast
	# asphalt in the glen, a dirt forest road climbing through wide banked turns, packed snow over the
	# summit, an asphalt descent with a big jump and a gravelly dirt run home.
	_sprint({id = "summit-rush", name = "Summit Rush", difficulty = 5, width = 14, theme = "highland",
		description = "The finale over the mountain: asphalt, a dirt forest climb, snow on the summit and a flying descent."},
		func() -> Turtle: return Turtle.new({width = 15, x = 0, z = 0, y = 8, then = [[180, "y", 8]]}).road([
			[280, -5, 9, 220],
			[490, -80, 11, 200, {then = [[0, "jump", {h = 4.5, run = 40, y = 11.5}]]}],
			[885, -115, 15, 85, {bank = 10, then = [[0, "surface", "dirt"], [0, "width", 14]]}],
			[905, -295, 27, 60, {bank = 12}],
			[640, -330, 47, 48, {bank = 12}],
			[640, -440, 55, 48, {bank = 12}],
			[905, -480, 76, 65, {bank = 10}],
			[890, -645, 89, 65, {bank = 10}],
			[700, -705, 103, 110, {then = [[0, "surface", "snow"]]}],
			[555, -835, 115, 90],
			[620, -1005, 126, 75, {bank = 12}],
			[780, -1070, 132, 130],                             # the summit
			[920, -1195, 131, 85, {bank = 9}],
			[865, -1370, 121, 60, {bank = 12, then = [[10, "surface", "asphalt"]]}],
			[950, -1520, 110.5, 100, {then = [[5, "jump", {h = 5, drop = 4, run = 40, y = 108.5}]]}],
			[1290, -1750, 97, 70, {bank = 10}],
			[1215, -1930, 83, 75],
			[1370, -2035, 68, 58, {then = [[0, "surface", "dirt"]]}],
			[1325, -2215, 56, 75],
			[1480, -2320, 47, 85, {then = [[-420, "surface", "asphalt"], [-300, "y", 43], [-250, "y", 43]]}],
			[2050, -2320, 43, 0],
		]).ease(20),
		{minLength = 4100, minClimb = 100, kickers = 2})

	# ---- v6.23: four rally stages, point to point on a narrow road, each on a surface of its own
	# (sim/surfaces.gd: gravel, sand, ice, mud). Asphalt only under the start and the finish.

	# 16 - Pine Ridge (v8.2: on the sandy ridges between the lakes): a fast gravel stage through a
	# northern pine forest. Flowing bends taken sideways, blind crests and two jumps.
	_sprint({id = "pine-ridge", name = "Pine Ridge", difficulty = 3, width = 12, theme = "pinewood",
		description = "A fast gravel stage through the pine forest: flowing bends, blind crests and two jumps."},
		func() -> Turtle: return Turtle.new({width = 13, x = 0, z = 0, y = 12, then = [[150, "y", 12], [160, "surface", "gravel"], [160, "width", 12]]}).road([
			[0, 300, 15, 130],
			[125, 440, 23, 90, {bank = 6, then = [[0, "jump", {h = 3.5, run = 40, y = 24}]]}],
			[55, 828, 24, 100],
			[195, 960, 33, 85, {bank = 6}],
			[150, 1150, 36, 60, {bank = 8}],
			[330, 1230, 34, 150, {then = [[0, "jump", {h = 4.5, drop = 2, run = 40, y = 33}]]}],
			[705, 1180, 27.5, 65, {bank = 8}],
			[750, 1370, 17, 75, {bank = 6}],
			[940, 1405, 13, 85],
			[970, 1600, 20, 95],
			[1130, 1730, 28, 65, {bank = 8}],
			[1095, 1930, 20, 130],
			[1175, 2110, 14, 140, {then = [[40, "surface", "asphalt"], [80, "y", 13]]}],
			[1190, 2550, 13, 0],
		]).ease(18),
		{minLength = 3000, kickers = 2})

	# 17 - Dune Sea (v8.2: real dunes): soft sand over the crests, long bends to hold a slide through,
	# a flat-out run over the hard gravel of a dry lake bed in the middle, back past the fort.
	_sprint({id = "dune-sea", name = "Dune Sea", difficulty = 4, width = 13, theme = "dunes",
		description = "Soft sand over the dunes: long slides, a flat-out dry lake bed and a jump off a dune."},
		func() -> Turtle: return Turtle.new({width = 14, x = 0, z = 0, y = 10, then = [[140, "y", 10], [160, "surface", "sand"], [100, "width", 13]]}).road([
			[320, 0, 14, 130, {bank = 6}],
			[490, -175, 26, 85, {bank = 10}],
			[655, -20, 13, 95, {bank = 8}],
			[875, -75, 22.5, 175, {bank = 8}],
			[1095, 30, 9, 150, {then = [[10, "surface", "gravel"], [60, "y", 6]]}],
			[1350, 275, 6, 230],
			[1375, 575, 6, 280, {then = [[10, "jump", {h = 4, run = 40, y = 6}], [-60, "surface", "sand"]]}],
			[1245, 955, 7, 75, {bank = 10}],
			[1035, 950, 21, 62, {bank = 10}],
			[985, 1135, 26, 60, {bank = 12}],
			[755, 1060, 13, 95, {bank = 8}],
			[585, 1190, 21, 110, {bank = 9}],
			[395, 1135, 12, 150, {bank = 7, then = [[30, "surface", "asphalt"], [80, "y", 10]]}],
			[-70, 1150, 10, 0],
		]).ease(18),
		{minLength = 3400, kickers = 1})

	# 18 - Frozen Lake (v8.2: a real lake): bare ice out on the lake, long flat bends where the car
	# only just turns, and packed snow over the wooded headland with a jump off the bank.
	_sprint({id = "frozen-lake", name = "Frozen Lake", difficulty = 4, width = 14, theme = "frozen",
		description = "Bare ice out on the lake and packed snow along the shore: brake early and steer with the throttle."},
		func() -> Turtle: return Turtle.new({width = 15, x = 0, z = 0, y = 9, then = [[140, "y", 9], [140, "surface", "snow"], [120, "width", 14]]}).road([
			[290, 0, 7.5, 100, {bank = 5, then = [[20, "y", 6], [30, "surface", "ice"]]}],
			[425, 310, 6, 90, {bank = 0}],
			[700, 110, 6, 85, {bank = 0}],
			[870, 430, 6, 80, {bank = 0}],
			[1100, 325, 6, 100, {bank = 0, then = [[10, "y", 6], [20, "surface", "snow"]]}],
			[1175, 130, 14, 70, {bank = 8}],
			[1345, 90, 23, 55, {bank = 8}],
			[1400, -65, 27, 60, {bank = 8, then = [[0, "jump", {h = 3.5, drop = 1.5, run = 60, y = 27}]]}],
			[1800, -135, 20, 85],
			[1890, 60, 7, 90, {then = [[10, "y", 6], [20, "surface", "ice"]]}],
			[1800, 290, 6, 105, {bank = 0}],
			[1975, 420, 6, 80, {bank = 0}],
			[2130, 310, 6, 110, {bank = 0, then = [[20, "y", 6], [30, "surface", "snow"], [110, "surface", "asphalt"], [120, "y", 9]]}],
			[2560, 285, 9, 0],
		]).ease(15),
		{minLength = 3000, kickers = 1})

	# 19 - Monsoon Trail (v8.2: a real hillside, 85 m up): the hardest stage. A narrow jungle track in
	# the rains: deep mud along the river, switchbacks up a firmer gravel climb between the terraces, a
	# drop off the ridge and more mud home.
	_sprint({id = "monsoon-trail", name = "Monsoon Trail", difficulty = 5, width = 11, theme = "jungle",
		description = "A narrow jungle track in the rains: deep mud, switchbacks up a gravel climb and a drop off the ridge."},
		func() -> Turtle: return Turtle.new({width = 13, x = 0, z = 0, y = 9, then = [[130, "y", 9], [136, "surface", "mud"], [90, "width", 11]]}).road([
			[-240, 0, 10, 70, {bank = 6}],
			[-325, -148, 14, 45, {bank = 9}],
			[-470, -112, 17, 60, {bank = 8}],
			[-600, -230, 21, 100],
			[-780, -235, 28, 40, {bank = 8, then = [[0, "surface", "gravel"], [0, "width", 12]]}],
			[-790, -337, 37, 36],
			[-575, -393, 55, 28],
			[-560, -483, 62, 28],
			[-770, -522, 79, 28],
			[-760, -612, 86, 30, {then = [[20, "surface", "mud"], [20, "width", 11]]}],
			[-560, -632, 95, 110],
			[-420, -722, 96, 70, {then = [[0, "jump", {h = 3.5, drop = 3, run = 40, y = 95}]]}],
			[-55, -697, 89, 75],
			[90, -768, 77.5, 54, {bank = 12}],
			[172, -622, 62, 40, {bank = 12}],
			[20, -502, 47, 50, {bank = 9}],
			[110, -385, 36, 52],
			[270, -365, 26, 70],
			[355, -225, 17, 80, {then = [[30, "surface", "asphalt"], [70, "y", 14]]}],
			[770, -165, 14, 0],
		]).ease(15),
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
	elif d.kind == "circuit" and not d.get("by_points", false):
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
	elif WILD.has(String(meta.id)) or WALLED.has(String(meta.id)):
		def.site = meta.id # (v8.2: its own land)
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
	var wild: bool = WILD.has(String(def.id))
	var RU: Dictionary = RULES.merged(WILD_RULES if wild else (WALLED_RULES if WALLED.has(String(def.id)) else {}), true).merged(req.get("rules", {}), true)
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
	var cell: float = 100.0 if wild else 40.0
	var loose_clear: float = INF # (v8.2) the same between two loose stretches
	var loose_at: Array = []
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
					if wild and tr.has_surfaces() and tr.surface[i] != Surfaces.ASPHALT and tr.surface[j] != Surfaces.ASPHALT:
						var C2: float = hw[i] + hw[j] + RU.looseClearance
						if d * seg_len >= 1.6 * C2 and dist - C2 < loose_clear:
							loose_clear = dist - C2
							loose_at = [i, j, dist, C2]
					if dist - C < min_clear:
						min_clear = dist - C
						clear_at = [i, j, dist, C]
	if min_clear < 0.0:
		issues.append("parts of the track too close: %.0f m and %.0f m are %.1f m apart (need %.1f m)" % [int(clear_at[0]) * seg_len, int(clear_at[1]) * seg_len, clear_at[2], clear_at[3]])

	if loose_clear < 0.0:
		issues.append("loose stretches too close: %.0f m and %.0f m are %.1f m apart (need %.1f m)" % [int(loose_at[0]) * seg_len, int(loose_at[1]) * seg_len, loose_at[2], loose_at[3]])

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

	var max_drop: float = 0.0
	var max_grade: float = 0.0
	var max_grade_at: int = 0
	var min_crest: float = INF
	var crest_at: int = 0
	for i in n:
		if not closed and (i < 1 or i > count - 2):
			continue
		var g: float = grade.call(i)
		if wild and zone[i] == 0 and g < 0.0:
			if -g > max_drop:
				max_drop = -g
			g = 0.0 if -g <= RU.maxDrop else g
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

	if wild:
		var run: int = 0
		var longest: int = 0
		for i in (count * 2 if closed else count):
			run = run + 1 if not tr.has_surfaces() or tr.surface[tr.wrap(i)] == Surfaces.ASPHALT else 0
			longest = maxi(longest, mini(run, count))
		if longest * seg_len < RU.asphaltRun:
			issues.append("no asphalt stretch of %s m (the longest is %.0f m)" % [RU.asphaltRun, longest * seg_len])
		max_grade = maxf(max_grade, max_drop)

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
		var run_in: float = straight_run.call(tr.start_idx, -1, RUN_IN + 0.5 * seg_len)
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

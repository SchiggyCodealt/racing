extends SceneTree
## photos.gd: the menu's pictures, taken in the game's own 3D world.
## ------------------------------------------------------------------
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 640x360 \
##       --script res://tools/photos.gd -- [tracks=a,b,..] [events=1] [cars=1] [out=res://assets/photos]
## One picture a track (assets/photos/<track id>.jpg: the track tiles, the cups' race cards) with a car
## that suits it on the road; events=1: instead one a kind of race (assets/photos/event-<id>.jpg);
## cars=1: instead one a car in its factory looks in the garage's studio (assets/photos/car-<id>.jpg).
## Run it again when a track's layout or theme, or a car's shape changes; SHOTS says where each camera
## stands.
##   try=8   instead: that many spots along each track, as <id>_<k>.png (to pick a new one from);
##   quality=low is quicker for those;
##   at=<f>,<back>,<side>,<h>[,<fov>]   instead: one picture from that spot, as <id>_at.png.

const CarScript := preload("res://sim/car.gd")
const Leave := preload("res://game/leave.gd")

## Where a track's picture is taken: `f` how far round (0..1) the car is, the camera `back` m behind it
## (negative: ahead of it, looking back), `side` m to the left of the road's middle, `h` m up; `car` in it.
const SHOTS := {
	"rookie-oval": {"f": 0.7875, "side": 9.0},
	"hairpin-valley": {"f": 0.3400, "side": -6.0},
	"ramp-rally": {"f": 0.3500, "side": 6.0},
	"banked-speedway": {"f": 0.0375, "back": 16.0, "side": 1.5, "h": 4.0},
	"technical-trial": {"f": 0.5375, "side": 9.0},
	"grand-marathon": {"f": 0.7875, "side": 9.0},
	"coastal-gp": {"f": 0.0375, "side": 9.0},
	"mountain-pass": {"f": 0.4600, "side": 6.0},
	"canyon-run": {"f": 0.2960, "side": -6.0},
	"night-highway": {"f": 0.5375, "side": 9.0},
	"lighthouse-bay": {"f": 0.7875, "side": 9.0},
	"seaside-stunts": {"f": 0.2875, "side": 9.0},
	"forest-rally": {"f": 0.1630, "side": 6.0},
	"northern-lights": {"f": 0.3070, "side": 5.0},
	"summit-rush": {"f": 0.1900, "side": -6.0},
	"pine-ridge": {"f": 0.2670, "side": 5.0},
	"dune-sea": {"f": 0.1150, "side": -6.0},
	"frozen-lake": {"f": 0.2400, "side": 6.0},
	"monsoon-trail": {"f": 0.5950, "side": 5.0},
	"monaco": {"f": 0.372, "back": 16.0, "side": 5.0, "h": 5.0, "fov": 62.0},
	"silverstone": {"f": 0.3833, "side": 7.0},
	"spielberg": {"f": 0.7167, "side": 7.0},
	"le-mans": {"f": 0.8833, "side": -7.0},
}
const EVENTS := {
	"trial": {"track": "coastal-gp", "f": 0.05, "cars": [[0, 0, "vortex"]], "cam": [11, 3.4, 1.5], "look": [0, 0.2, 0.7], "fov": 42.0},
	"duel": {"track": "canyon-run", "f": 0.86, "cars": [[0, 2.2, "racer"], [-3.5, -2.2, "thunder"]], "cam": [12, 0.5, 1.6], "look": [0, 0, 0.7], "fov": 42.0},
	"grid": {"track": "silverstone", "f": 0.02, "speed": 0.0, "cars": [[0, 2.4, "apex"], [-7, -2.4, "sarthe"], [-14, 2.4, "vortex"], [-21, -2.4, "thunder"], [-28, 2.4, "racer"], [-35, -2.4, "kestrel"]],
		"cam": [13, -3.6, 2.6], "look": [-7, 0.6, 0.6], "fov": 40.0},
	"watch": {"track": "night-highway", "f": 0.54, "cars": [[0, 0, "racer"]], "cam": [-11, 3.0, 5.2], "look": [6, 0, 0.6], "fov": 58.0},
}
const DEFAULT := {"f": 0.04, "back": 18.0, "side": 7.0, "h": 5.0, "fov": 48.0}
const CARS := {
	"meadow": "racer", "alpine": "drifter", "pass": "drifter", "desert": "dune", "dusk": "vortex", "canyon": "thunder", "night": "vortex",
	"seaside": "kestrel", "autumn": "quadra", "arctic": "quadra", "highland": "drifter", "pinewood": "quadra",
	"dunes": "dune", "frozen": "quadra", "jungle": "dune", "riviera": "racer", "parkland": "apex", "styria": "apex",
	"sarthe": "sarthe",
	"farmland": "racer", "vineyards": "kestrel", "speedway": "vortex", "quarry": "thunder", "bay": "vortex", "cliffs": "kestrel", "beach": "kestrel", "city": "vortex",
}

var opts := {}
var world: World
var cam: Camera3D
var models: Array = []
var out := ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		opts[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_main.call_deferred()


func _main() -> void:
	out = str(opts.get("out", "res://assets/photos"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	if opts.has("cars"):
		await car_photos()
		Leave.now(self)
		return
	var ids: Array = Tracks.ids()
	if opts.has("events"):
		ids = []
	if opts.has("tracks"):
		ids = Array(str(opts.tracks).split(",", false))
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 6000.0
	root.add_child(cam)
	for id: String in ids:
		var t: BuiltTrack = Tracks.build(id)
		if world == null:
			world = World.build(t, str(opts.get("quality", "high")))
			world.auto_quality = false
			root.add_child(world)
		else:
			world.show_track(t)
		cam.make_current()
		if opts.has("at"): # (at=<f>,<back>,<side>,<h>[,<fov>]: one picture from there, as <id>_at.png)
			var a := str(opts["at"]).split_floats(",")
			await track_photo(t, {"f": a[0], "back": a[1], "side": a[2], "h": a[3], "fov": a[4] if a.size() > 4 else 48.0}, id + "_at.png")
		elif opts.has("try"):
			var n := int(opts["try"])
			for k in n:
				var s := {"f": (k + 0.3) / n, "side": 9.0 if k % 2 == 0 else -9.0}
				await track_photo(t, s, "%s_%d.png" % [id, k])
		else:
			await track_photo(t, SHOTS.get(id, {}), id + ".jpg")
		print("photo ", id)
	if opts.has("events"):
		for kind: String in EVENTS:
			if str(opts.events) in ["1", kind]:
				await event_photo(kind)
				print("photo event-", kind)
	Leave.now(self)


## Show track `id` in the world.
func go_to(id: String) -> BuiltTrack:
	var t: BuiltTrack = Tracks.build(id)
	if world == null:
		world = World.build(t, str(opts.get("quality", "high")))
		world.auto_quality = false
		root.add_child(world)
	else:
		world.show_track(t)
	cam.make_current()
	clear_cars()
	return t


## A kind of race (EVENTS): its cars on the road [how far ahead of the spot (m), how far left (m), car id],
## the camera at `cam` (m ahead of the spot, left, up) looking at `look` (the same).
func event_photo(kind: String) -> void:
	var e: Dictionary = EVENTS[kind]
	var t := go_to(String(e.track))
	var i := t.wrap(int(float(e.f) * t.count))
	for c: Array in e.cars:
		put_car(t, i + int(roundf(float(c[0]) / t.seg_len)), String(c[2]), float(c[1]), float(e.get("speed", 40.0)))
	if kind == "watch":
		var c: Car = CarScript.new(t, i, Cars.spec(String(e.cars[0][2])))
		var rays := SensorRays.new()
		world.add_child(rays)
		models.append(rays)
		var d := PackedFloat32Array()
		for a: float in rays.angles:
			var yaw := c.yaw + deg_to_rad(a)
			d.append(Collision.raycast(t.grid, c.x + sin(c.yaw) * 1.5, c.z + cos(c.yaw) * 1.5, sin(yaw), cos(yaw), 100.0))
		rays.update(c, d, 100.0)
	cam.fov = float(e.get("fov", 40.0))
	var at := func(p: Array) -> Vector3: return road(t, i + int(roundf(float(p[0]) / t.seg_len)), float(p[1]), float(p[2]))
	cam.global_position = at.call(e.cam)
	cam.look_at(at.call(e.look))
	await save("event-%s.jpg" % kind)


func car_photos() -> void:
	for id: String in Cars.ids():
		var st := CarStand.new()
		st.spin = 0.0
		st.size = root.get_visible_rect().size
		root.add_child(st)
		st.show_car(id, Upgrades.stock(), {})
		await save("car-%s.jpg" % id)
		st.queue_free()
		await process_frame


func road(t: BuiltTrack, i: int, lat: float, h: float) -> Vector3:
	var k := t.wrap(i)
	return Vector3(t.px[k] + t.nx[k] * lat, t.py[k] + h, t.pz[k] + t.nz[k] * lat)


## A car standing (or driving at `speed` m/s for its looks) on the road at sample i, `lat` m to the left.
func put_car(t: BuiltTrack, i: int, id: String, lat: float = 0.0, speed: float = 40.0) -> CarModel:
	var c: Car = CarScript.new(t, t.wrap(i), Cars.spec(id))
	c.x += t.nx[t.wrap(i)] * lat
	c.z += t.nz[t.wrap(i)] * lat
	c.vx = sin(c.yaw) * speed
	c.vz = cos(c.yaw) * speed
	var m := CarModel.new(id)
	world.add_child(m)
	m.update(c, c, 1.0, 1.0 / 60.0, t)
	models.append(m)
	return m


func clear_cars() -> void:
	for m: Node in models:
		m.queue_free()
	models.clear()


func track_photo(t: BuiltTrack, shot: Dictionary, file: String) -> void:
	var s := DEFAULT.merged(shot, true)
	var i := t.wrap(int(float(s.f) * t.count))
	clear_cars()
	var id := str(s.get("car", CARS.get(t.theme, "racer")))
	put_car(t, i, id)
	var step := int(roundf(float(s.back) / t.seg_len))
	cam.fov = float(s.fov)
	cam.global_position = road(t, i - step, float(s.side), float(s.h))
	cam.look_at(road(t, i, 0.0, 1.2).lerp(road(t, i + int(18.0 / t.seg_len), 0.0, 2.0), 0.6))
	await save(file)


func save(file: String) -> void:
	for k in 4: # (the sky's light and the shadows settle)
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(out.path_join(file))
	if file.ends_with(".jpg"):
		img.save_jpg(path, 0.88)
	else:
		img.save_png(path)

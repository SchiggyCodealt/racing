extends Node3D
## menu_drive.gd (v7.0.0): what goes on behind the menu's track page: the picked car, in its own paint, is
## driven round the picked track, with a camera flying behind it.
## ------------------------------------------------------------------
## The driver is the AI the opponents of that track and car use (sim/opponents.gd), the physics are the
## race's own (a Car and a RaceState at 60 Hz), so it takes the road as in Watch the AI: the right line,
## the jumps, dust on loose ground. Nothing counts and nothing sounds. Without an AI for the track it
## follows the middle of the road at an easy pace. At the end of a run, or stuck, it starts over.
## The camera keeps the car at one place of the picture (`spot`), so the page's words stay clear of it.
##   show_car(track, car id)   drive there with that car (nothing happens when it does already)
##   update(dt)                every frame the world is seen

const AiLink := preload("res://game/ai_link.gd")
const PlayMode := preload("res://modes/play_mode.gd")
const STEP := 1.0 / 60.0
## The camera: metres behind the car, to its left and above it, and its field of view.
const BACK := 13.5
const SIDE := 4.2
const UP := 4.0
const FOV := 50.0
## The speed a run starts with (m/s).
const ROLLING := 24.0

## Where the car should be in the picture: -1..1 across (right is +) and up.
var spot := Vector2(0.27, 0.06)
var track: BuiltTrack = null
var car_id := ""
var car: Car = null
var race: RaceState = null
var model: CarModel = null
var camera: Camera3D
var _ai: Object = null
var _look := ""          # what the model shows (levels and looks)
var _prev := {}
var _watch := {}
var _acc := 0.0
var _heading := 0.0
var _turn := 0.0
var _y := 0.0
var _rise := 0.0
var _loc := Collision.Loc.new()
var _easy := Car.Controls.new()


func _init() -> void:
	name = "MenuDrive"
	camera = Camera3D.new()
	camera.name = "MenuCamera"
	camera.fov = FOV
	camera.near = 0.3
	camera.far = 6000.0
	add_child(camera)


## Drive car `id` on track `t` from now on.
func show_car(t: BuiltTrack, id: String) -> void:
	if t == null:
		return
	var lv := UiData.upgrade_levels(id)
	var looks := UiData.get_looks(id)
	var look := "%s|%s|%s" % [id, var_to_str(lv), var_to_str(looks)]
	if look != _look:
		_look = look
		if model != null:
			model.queue_free()
			remove_child(model)
		model = CarModel.new(id, {"levels": lv, "looks": looks})
		add_child(model)
	if t == track and id == car_id:
		return
	var from := car if t == track else null # (another car on the same track: it takes over on the spot)
	track = t
	car_id = id
	_ai = null
	if AiLink.ready():
		var opp := AiLink.opponent(t.id, id)
		if not opp.has("error"):
			_ai = AiLink.driver(AiLink.clone_net(opp.net), INF, t, Opponents.spec(id))
			_ai.set("refill", false)
	if from != null and race != null and not race.finished:
		var state: Dictionary = from.snapshot()
		car = Car.new(t, t.start_idx, Opponents.spec(id))
		car.place(t, from.idx, state)
		car.nitro = 0.0
		_after_jump(false)
	else:
		_start()


## A run from the start line, already rolling.
func _start() -> void:
	car = Car.new(track, track.start_idx, Opponents.spec(car_id))
	var i := track.start_idx
	car.place(track, i, {"x": track.px[i], "z": track.pz[i], "yaw": track.heading(i), "vx": track.tx[i] * ROLLING, "vz": track.tz[i] * ROLLING,
		"idx": i, "laps": 0})
	car.nitro = 0.0
	race = RaceState.new(track)
	_after_jump(true)


## The car is somewhere else at once: no drawing in between, the watchdog starts over, and (`cut`) the camera
## jumps too.
func _after_jump(cut: bool) -> void:
	_watch = PlayMode._new_watch(car, race.time)
	_prev = {}
	PlayMode._store_pose(_prev, car)
	if model != null:
		model.reset_effects()
	if cut:
		_heading = car.yaw
		_turn = 0.0
		_y = car.y
		_rise = 0.0


func update(dt: float) -> void:
	if car == null or model == null:
		return
	_acc = minf(_acc + dt, 6.0 * STEP)
	while _acc >= STEP:
		_acc -= STEP
		PlayMode._store_pose(_prev, car)
		car.step(track, _drive(), STEP)
		if car.put_back: # (v8.2)
			_after_jump(true)
		race.update(car, STEP)
		if race.finished or PlayMode.is_stuck(_watch, car, race):
			_start()
	model.update(car, _prev, _acc / STEP, dt, track)
	_fly(dt)


func _drive() -> Car.Controls:
	if _ai != null:
		return _ai.call("drive", track, car, race)
	# no AI here: along the middle of the road
	PlayMode.roll_out(car, track, _easy)
	_easy.throttle = clampf((26.0 - car.speed) * 0.2, -0.5, 0.7)
	return _easy


## The camera behind the car: its heading and height follow smoothly, and it turns until the car is at
## `spot` of the picture.
func _fly(dt: float) -> void:
	var c := model.pose
	var to := c.yaw
	if c.speed > 6.0:
		to += clampf(angle_difference(c.yaw, atan2(c.vx, c.vz)) * 0.5, -0.4, 0.4)
	var h := ChaseCamera.smooth_damp_angle(_heading, to, _turn, 0.55, 1.6, maxf(dt, 1e-4))
	_heading = h.x
	_turn = h.y
	var yy := ChaseCamera.smooth_damp(_y, c.y, _rise, 0.3, INF, maxf(dt, 1e-4))
	_y = yy.x
	_rise = yy.y
	var hx := sin(_heading)
	var hz := cos(_heading)
	var p := Vector3(c.x - hx * BACK + hz * SIDE, _y + UP, c.z - hz * BACK - hx * SIDE)
	# not further out than just over the edge of the road, and above it
	var loc := Collision.locate(track, p.x, p.z, c.idx, _loc)
	var lim := loc.hw + 1.0
	if absf(loc.lat) > lim:
		var push := (absf(loc.lat) - lim) * signf(loc.lat)
		p.x -= loc.nx * push
		p.z -= loc.nz * push
	p.y = maxf(p.y, loc.ground_y + 2.2)
	# look where the car is at its spot: a turn to the left moves it to the right
	var vp := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var tall := tan(deg_to_rad(camera.fov) * 0.5)
	var wide := tall * vp.x / maxf(1.0, vp.y)
	var d := Vector3(c.x, _y + 0.7, c.z) - p
	var yaw := atan2(d.x, d.z) + atan(spot.x * wide)
	var pitch := atan2(d.y, Vector2(d.x, d.z).length()) - atan(spot.y * tall)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	camera.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), p)

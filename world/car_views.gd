## car_views.gd
## ------------------------------------------------------------------
## The camera's places in a car: "bonnet" (a camera fixed over the bonnet) and "cockpit" (the driver's eyes); "chase"
## (behind the car) is ChaseCamera's own. ChaseCamera asks for a pose every frame while one of these is the view.
##
##   CarViews.ORDER                    # chase, bonnet, cockpit: what the V key steps through (step(view))
##   CarViews.eye_of(id, rig)          # the driver's eyes, in the car's frame: rig["eye"], or a guess from the head
##   CarViews.bonnet_of(id, rig)       # the bonnet camera's place: rig["bonnet"], or a guess from the car's side view
##   var seat := CarViews.new(id, rig, levels)
##   seat.reset()                                                  # after a jump (restart, respawn, another view)
##   cam.global_transform = seat.pose("cockpit", feel, dt, still)  # feel: Feel, what the car does now
##   cam.fov = CarViews.fov_of("cockpit", speed, kick)
##
## In the cockpit the eyes move with the body (pitch, roll, heave), but like a head on a neck: a kerb's short jolts reach
## the car around you, not the picture. They look a little into the corner, lean out of it and forward under braking.
## `still` (ChaseCamera.reduce_motion): none of that, only where the car goes.
## The car's frame: x = left, y = up, z = forward.
extends RefCounted

const CarBuild = preload("res://world/car_build.gd")
const CarParts = preload("res://world/car_parts.gd")

const ORDER: PackedStringArray = ["chase", "bonnet", "cockpit"]
const NAMES := {"chase": "behind the car", "bonnet": "bonnet", "cockpit": "cockpit"}
## The nearest thing drawn (m): the wheel and the hands are 0.3 m away, the bonnet 0.05 to 0.1.
const NEAR := {"bonnet": 0.04, "cockpit": 0.04}
## [the field of view standing (degrees), more at 70 m/s, more on nitro]
const FOV := {"bonnet": [68.0, 7.0, 3.0], "cockpit": [73.0, 4.0, 2.5]}
const EYE_FROM_HEAD := Vector3(0, 0.02, 0.085) # (as tools/real/car/rig.py's)
## The cockpit: how far down the eyes look on the flat (rad).
const EYE_DOWN := 0.055
## Into the corner: rad per rad of steering and of sliding, at most, and how fast (s).
const LOOK_STEER := 0.55
const LOOK_SLIDE := 0.45
const LOOK_MAX := 0.36
const LOOK_TIME := 0.22
## Leaning: m per m/s² (sideways, along), at most, and rad per m/s² (roll, nod).
const LEAN := Vector2(0.0024, 0.0020)
const LEAN_MAX := 0.045
const LEAN_ROLL := 0.0011
const LEAN_NOD := 0.0008
const LEAN_TIME := 0.16
## The neck: how fast the head follows the body (per s), and the most it stays behind (rad, m).
const NECK := 9.0
const NECK_ANGLE := 0.022
const NECK_HEIGHT := 0.022

## What the car does, for pose().
class Feel:
	var car := Transform3D.IDENTITY   # the car on the road
	var body := Transform3D.IDENTITY  # its body (squat, dive, roll, heave), in the world
	var steer := 0.0                  # the front wheels' angle (+ = left)
	var slide := 0.0                  # the angle from the nose to where the car goes (+ = left)
	var along := 0.0                  # what the driver feels, m/s²: + = speeding up
	var across := 0.0                 # + = turning left


## Follows a value without its short jolts, and without falling behind one that climbs steadily; never further from it than
## `most` (it gets there softly: a stop would be a jolt of its own).
class Neck:
	var at := 0.0
	var rate := 0.0
	var last := 0.0

	func reset(v: float) -> void:
		at = v
		last = v
		rate = 0.0

	func follow(v: float, dt: float, most: float) -> float:
		rate += ((v - last) / dt - rate) * (1.0 - exp(-dt * 6.0))
		last = v
		at += rate * dt
		at += (v - at) * (1.0 - exp(-dt * NECK))
		return v + most * tanh((at - v) / most)


var eye := Vector3.ZERO
var bonnet := Vector3.ZERO
## How far down the bonnet camera looks (rad), so that the bonnet's front edge is just in the picture.
var bonnet_down := 0.0

var _ready := false
var _pitch := Neck.new()
var _roll := Neck.new()
var _height := Neck.new()
var _look := 0.0
var _lean := Vector2.ZERO # (sideways, along: m/s², smoothed)


## levels: the car's upgrades (a blower on the bonnet moves the bonnet camera on to its front).
func _init(id := "racer", rig := {}, levels := PackedInt32Array()) -> void:
	var r: Dictionary = rig if not rig.is_empty() else CarBuild.rig(id)
	eye = eye_of(id, r)
	bonnet = bonnet_of(id, r)
	var blower := CarParts.blower_front(id, r, levels[CarParts.BLOWER]) if levels.size() > CarParts.BLOWER else -INF
	if blower > bonnet.z:
		bonnet = _before(id, blower + 0.05)
	bonnet_down = _down_to_nose(id, bonnet)


## The view after `view` (unknown: as "chase").
static func step(view: String) -> String:
	return ORDER[(maxi(0, ORDER.find(view)) + 1) % ORDER.size()]


## `view` if there is one, else "chase".
static func clean(view: Variant) -> String:
	return String(view) if view is String and ORDER.has(view) else "chase"


static func fov_of(view: String, speed: float, kick := 0.0) -> float:
	var f: Array = FOV[view]
	return float(f[0]) + float(f[1]) * clampf((speed - 10.0) / 60.0, 0.0, 1.0) + float(f[2]) * kick


static func eye_of(id: String, rig: Dictionary) -> Vector3:
	if rig.get("eye") is Vector3:
		return rig["eye"]
	var e: Vector3 = (rig["head"] as Vector3) + EYE_FROM_HEAD
	# over the steering wheel's rim, as far as the roof lets it
	var rim: Vector3 = (rig["wheel_c"] as Vector3) + (rig["wheel_basis"] as Basis).y * CarBuild.WHEEL_R
	e.y = maxf(e.y, rim.y + 0.05)
	if not bool(rig["open"]) and is_finite(float(rig["roof"])):
		e.y = minf(e.y, float(rig["roof"]) - 0.08)
	return e


static func bonnet_of(id: String, rig: Dictionary) -> Vector3:
	if rig.get("bonnet") is Vector3:
		return rig["bonnet"]
	# at the windscreen's foot (no glass: a hand's breadth before the steering wheel), over what lies ahead of it
	var box := CarBuild.body_box(id)
	var foot := -INF
	for part: Dictionary in CarBuild.profile(id)["parts"]:
		if String(part["mat"]) == "glass":
			for q: Vector2 in part["pts"]:
				foot = maxf(foot, q.x)
	var z := clampf(foot if is_finite(foot) else float((rig["wheel_c"] as Vector3).z) + 0.45, 0.0, box.y - 0.9)
	var top := -INF
	for q: Vector2 in _outline(id):
		if q.x > z - 0.15:
			top = maxf(top, q.y)
	return Vector3(0, minf(top, box.w) + 0.08, z)


## Over the bonnet at z, a hand's breadth above what lies ahead (the wings' tops may stand higher at its sides).
static func _before(id: String, z: float) -> Vector3:
	var top := -INF
	for q: Vector2 in _outline(id):
		if q.x > z - 0.05:
			top = maxf(top, q.y)
	return Vector3(0, top + 0.10, z)


## The painted parts' outline from the side: (z, y), a point every 5 cm or closer.
static func _outline(id: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for part: Dictionary in CarBuild.profile(id)["parts"]:
		if String(part["mat"]) != "paint":
			continue
		var pts: PackedVector2Array = part["pts"]
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var n := maxi(1, ceili(a.distance_to(b) / 0.05))
			for k in n:
				out.append(a.lerp(b, float(k) / n))
	return out


## How far down a camera at `from` looks so that the car's front edge is in the lower part of its picture.
static func _down_to_nose(id: String, from: Vector3) -> float:
	var rise := -INF
	for q: Vector2 in _outline(id):
		if q.x > from.z + 0.4:
			rise = maxf(rise, atan2(q.y - from.y, q.x - from.z))
	if not is_finite(rise):
		return 0.04
	# (the edge at three quarters of the way down, but the horizon stays about the middle)
	return clampf(-rise - atan(0.52 * tan(deg_to_rad(float(FOV["bonnet"][0])) * 0.5)), -0.03, 0.09)


## Forget the last frames.
func reset() -> void:
	_ready = false


## The camera's transform for `view` ("bonnet" or "cockpit").
func pose(view: String, f: Feel, dt: float, still := false) -> Transform3D:
	dt = clampf(dt, 1e-4, 0.1)
	var base := f.car if still else f.body
	if view == "bonnet":
		return base * _aim(bonnet, 0.0, bonnet_down, 0.0)
	var a := base.basis.orthonormalized().get_euler() # (x: nose down, y: heading, z: roll)
	var p := base * eye
	if not _ready:
		_ready = true
		_pitch.reset(a.x)
		_roll.reset(a.z)
		_height.reset(p.y)
		_look = 0.0
		_lean = Vector2.ZERO
	# (the heading is the car's own; angles near +-180 degrees don't come up in pitch and roll)
	var head := Basis.from_euler(Vector3(_pitch.follow(a.x, dt, NECK_ANGLE), a.y, _roll.follow(a.z, dt, NECK_ANGLE)))
	p.y = _height.follow(p.y, dt, NECK_HEIGHT)
	if still:
		_look = 0.0
		_lean = Vector2.ZERO
	else:
		var to := clampf(f.steer * LOOK_STEER + clampf(f.slide, -0.7, 0.7) * LOOK_SLIDE, -LOOK_MAX, LOOK_MAX)
		_look += (to - _look) * (1.0 - exp(-dt / LOOK_TIME))
		_lean += (Vector2(f.across, f.along) - _lean) * (1.0 - exp(-dt / LEAN_TIME))
	var lean := Vector3(clampf(-_lean.x * LEAN.x, -LEAN_MAX, LEAN_MAX), 0.0, clampf(-_lean.y * LEAN.y, -LEAN_MAX, LEAN_MAX))
	var at := _aim(lean, _look, EYE_DOWN - clampf(_lean.y * LEAN_NOD, -0.02, 0.01), clampf(_lean.x * LEAN_ROLL, -0.02, 0.02))
	return Transform3D(head, p) * at


## A camera (it looks along its -z) at `at` in the car's frame that looks ahead, `left`, `down` and tilted out of a left
## corner by `tilt` (rad).
static func _aim(at: Vector3, left: float, down: float, tilt: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI + left) * Basis(Vector3.RIGHT, -down) * Basis(Vector3.BACK, -tilt), at)

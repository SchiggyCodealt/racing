## plants_push.gd (v8.2): bushes, ferns, reeds and grass give way to the cars, and lose a few leaves.
## ------------------------------------------------------------------
## A small map of the ground round about (N x N, a metre a point, repeating every N m) says how far, and where to, what
## stands there is bent: xy springs back and swings (bushes), zw rises slowly (grass that was driven over). The shaders of
## the plants and the grass read it at the foot of each plant. TrackMesh.touch() calls touch() with every car, each step.
extends Node3D

const N := 64
const REACH := 2.3      # m from the car's middle
const SPRING := 2.6     # how fast a bush comes to rest (1/s)
const RISE := 0.30      # how fast grass stands up again (1/s)

var map: ImageTexture
var _view: Node3D
var _info: Dictionary
var _live := {}         # {point: [dx, dz, age]}
var _data := PackedFloat32Array()
var _image: Image
var _leaves: GPUParticles3D
var _seen := {}         # {plant: ms when it last lost leaves}


func setup(node: Node3D, view: Node3D, info: Dictionary) -> void:
	_view = view
	_info = info
	_data.resize(N * N * 4)
	_image = Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	map = ImageTexture.create_from_image(_image)
	node.touchers.append(touch)
	_leaves = _emitter()
	add_child(_leaves)
	set_process(false)


func touch(pos: Vector3, vel: Vector3) -> void:
	var v := Vector2(vel.x, vel.z)
	var speed := v.length()
	if speed < 0.8:
		return
	var f := v / speed
	var side := Vector2(f.y, -f.x)
	var push := clampf(0.45 + speed * 0.05, 0.0, 1.0)
	for i in range(floori(pos.x - REACH), ceili(pos.x + REACH) + 1):
		for k in range(floori(pos.z - REACH), ceili(pos.z + REACH) + 1):
			var to := Vector2(i + 0.5 - pos.x, k + 0.5 - pos.z)
			var a := to.dot(f)
			var b := to.dot(side)
			if absf(a) > 2.3 or absf(b) > 1.9:
				continue
			# aside, and along with the car
			var d := (side * signf(b) * smoothstep(0.0, 0.9, absf(b)) + f * 0.75).normalized() * push * (1.0 - smoothstep(1.0, 1.9, absf(b)) * 0.7)
			_live[posmod(k, N) * N + posmod(i, N)] = [d.x, d.y, 0.0]
	set_process(true)
	if speed > 3.0:
		_tear(pos, vel, speed)


func _process(dt: float) -> void:
	for p: int in _live.keys():
		var s: Array = _live[p]
		s[2] += dt
		var t: float = s[2]
		var a := exp(-t * SPRING) * cos(t * 9.0) if t > 0.05 else 1.0
		var g := exp(-t * RISE)
		var o := p * 4
		_data[o] = s[0] * a
		_data[o + 1] = s[1] * a
		_data[o + 2] = s[0] * g
		_data[o + 3] = s[1] * g
		if t > 12.0:
			_live.erase(p)
			for j in 4:
				_data[o + j] = 0.0
	_image.set_data(N, N, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	map.update(_image)
	if _live.is_empty():
		set_process(false)


## Leaves off the bushes the car brushes against.
func _tear(pos: Vector3, vel: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec()
	for what: String in ["bush", "low"]:
		var of: Dictionary = _view.around(what, pos.x, pos.z)
		for m: int in of:
			var look: Dictionary = _info.look.get(_info.models[m][2], {})
			if not look.has("leaf"):
				continue
			var b: PackedFloat32Array = of[m]
			for o in range(0, b.size(), 16):
				var dx := b[o + 3] - pos.x
				var dz := b[o + 11] - pos.z
				if dx * dx + dz * dz > 4.0 or absf(b[o + 7] - pos.y) > 2.5:
					continue
				var key := Vector2i(roundi(b[o + 3] * 4.0), roundi(b[o + 11] * 4.0))
				if now - int(_seen.get(key, -9999)) < 700:
					continue
				if _seen.size() > 400:
					_seen.clear()
				_seen[key] = now
				var c := Color(look.leaf[0], look.leaf[1], look.leaf[2])
				for j in clampi(int(speed * 0.5), 3, 12):
					var at := Vector3(b[o + 3] + randf_range(-0.7, 0.7), b[o + 7] + randf_range(0.3, 1.5) * b[o + 5], b[o + 11] + randf_range(-0.7, 0.7))
					var fly := vel * randf_range(0.10, 0.45) + Vector3(randf_range(-1.6, 1.6), randf_range(0.8, 3.0), randf_range(-1.6, 1.6))
					var size := randf_range(0.7, 1.3)
					_leaves.emit_particle(Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, 0.0)).scaled(Vector3.ONE * size), at), fly,
						c * randf_range(0.7, 1.2), Color(randf(), randf(), randf(), 1.0),
						GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR)


static func _emitter() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "leaves"
	p.amount = 160
	p.lifetime = 2.4
	p.emitting = false
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.gravity = Vector3(0.0, -2.6, 0.0)
	m.damping_min = 1.6
	m.damping_max = 3.0
	m.angular_velocity_min = -300.0
	m.angular_velocity_max = 300.0
	m.particle_flag_rotate_y = true
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.2
	m.turbulence_noise_scale = 3.0
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.08)
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.roughness = 0.8
	q.material = s
	p.draw_pass_1 = q
	return p

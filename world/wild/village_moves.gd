## village_moves.gd (v8.2): what turns and runs on the landmarks: mill wheels, a mine's pulley, wind pumps, the telescope, cable cars, the
## train on the viaduct, the lighthouse's beam, the mast's lamp. All in one small _process; goes on in the pause.
extends Node3D

const Kit = preload("res://world/wild/village_kit.gd")
const Ways = preload("res://world/wild/village_ways.gd")

var _turn := []       # [node, axis, speed, basis]
var _track := []      # [node, axis, basis]: the telescope follows a star
var _cars := []       # {node, line: PackedVector3Array, at, out}
var _trains := []     # {nodes, a, b, cars, long, at}
var _lamps := []      # [node, kind]
var _swing := []      # (v8.3) [node, axis, basis, how far (radians), speed, phase]: a digger, a flag, a kite
var _boats := []      # (v8.3) [MultiMesh, index, Transform3D, how much, phase]
var _t := 0.0


func parts(kit: RefCounted, id: String, at: Transform3D, moves: Dictionary, paint := Color.WHITE) -> void:
	for part: String in moves:
		var m: Mesh = Kit.mesh(id, "move_" + part)
		if m == null:
			continue
		var d: Dictionary = moves[part]
		var mi := MeshInstance3D.new()
		mi.mesh = m
		kit.dress(mi, m)
		mi.transform = at * Transform3D(Basis.IDENTITY, Vector3(d.at[0], d.at[1], d.at[2]))
		if d.kind == "swing":
			mi.set_instance_shader_parameter("own_paint", paint)
		add_child(mi)
		var axis := Vector3(d.axis[0], d.axis[1], d.axis[2]).normalized()
		if d.kind == "swing":
			_swing.append([mi, axis, mi.basis, float(d.by), float(d.speed), fposmod(at.origin.x * 0.7 + at.origin.z, TAU)])
			mi.visibility_range_end = 600.0
		elif d.kind == "track":
			_track.append([mi, axis, mi.basis])
		else:
			_turn.append([mi, axis, float(d.speed), mi.basis])


## (v8.3) Boats on the water: the MultiMeshes they are drawn with, where they lie, how lively they are.
func rock(nodes: Array, xforms: Array, much: float) -> void:
	for mi: MultiMeshInstance3D in nodes:
		var index: PackedInt32Array = mi.get_meta("index")
		for k in index.size():
			var x: Transform3D = xforms[index[k]]
			_boats.append([mi, k, x, much, fposmod(x.origin.x * 0.31 + x.origin.z * 0.17, TAU)])


func setup(site: Site, d: Dictionary, kit: RefCounted) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for c: Dictionary in d.get("cables", []):
		_cable(c, kit)
	for t: Dictionary in d.get("trains", []):
		_train(t, kit)


## A lighthouse: two beams that go round, and the lamp.
func lighthouse(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	for s: float in [0.0, PI]:
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.93, 0.78)
		l.light_energy = 14.0
		l.spot_range = 190.0
		l.spot_angle = 7.0
		l.rotation = Vector3(-0.10, s, 0.0)
		l.shadow_enabled = false
		n.add_child(l)
	add_child(n)
	_turn.append([n, Vector3.UP, 0.7, Basis.IDENTITY])
	_glow(at, Color(1.0, 0.92, 0.75) * 2.2, 0.55, "beam")


func beacon(at: Vector3) -> void:
	_glow(at, Color(1.0, 0.10, 0.05) * 6.0, 0.5, "beacon")


func _glow(at: Vector3, c: Color, r: float, what: String) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 10
	s.rings = 5
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_lamps.append([mi, what])


# ---- cable cars: two ropes side by side, cabins up one and down the other

func _cable(c: Dictionary, kit: RefCounted) -> void:
	var line: Array = c.line
	var side := Basis(Vector3.UP, float(c.yaw)).x * float(c.gap)
	var ropes := []
	var m := ShaderMaterial.new()
	m.shader = Ways.WIRE
	var cabin := Kit.mesh("cable_cabin")
	var way := [PackedVector3Array(), PackedVector3Array()]
	for s in 2:
		for i in line.size() - 1:
			var a := Vector3(line[i][0], line[i][1], line[i][2]) + side * (1.0 if s == 0 else -1.0)
			var b := Vector3(line[i + 1][0], line[i + 1][1], line[i + 1][2]) + side * (1.0 if s == 0 else -1.0)
			ropes.append([a, b, float(c.sag)])
			ropes.append([a - Vector3(0.0, 0.5, 0.0), b - Vector3(0.0, 0.5, 0.0), float(c.sag) * 1.25])
			var sag := float(c.sag) * a.distance_to(b)
			for k in 12:
				var f := k / 12.0
				way[s].append(a.lerp(b, f) - Vector3(0.0, 4.0 * sag * f * (1.0 - f), 0.0))
			if i == line.size() - 2:
				way[s].append(b)
	add_child(Ways.strands(ropes, m, 0.028, 14))
	if cabin == null:
		return
	var n := int(c.cabins)
	for k in n * 2:
		var mi := MeshInstance3D.new()
		mi.mesh = cabin
		kit.dress(mi, cabin)
		add_child(mi)
		var w: PackedVector3Array = way[k % 2]
		var at := PackedFloat32Array([0.0])
		for i in w.size() - 1:
			at.append(at[i] + w[i].distance_to(w[i + 1]))
		_cars.append({"node": mi, "way": w, "at": at, "long": at[-1], "s": at[-1] * (floorf(k * 0.5) + 0.5 * (k % 2)) / n, "v": float(c.speed) * (1.0 if k % 2 == 0 else -1.0)})


static func _on(way: PackedVector3Array, at: PackedFloat32Array, s: float) -> Array:
	var i := clampi(at.bsearch(s) - 1, 0, way.size() - 2)
	var f := clampf((s - at[i]) / maxf(at[i + 1] - at[i], 0.001), 0.0, 1.0)
	return [way[i].lerp(way[i + 1], f), way[i + 1] - way[i]]


# ---- the train: out of one tunnel, over the arches, into the other

func _train(t: Dictionary, kit: RefCounted) -> void:
	var nodes := []
	for k in int(t.cars):
		var id := "train_car" if k in [0, int(t.cars) - 1] else "train_wagon"
		var m := Kit.mesh(id)
		if m == null:
			return
		var n := Node3D.new()
		for level: String in ["base", "near"]:
			var part := Kit.mesh(id, level)
			if part == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = part
			kit.dress(mi, part)
			if level == "near":
				mi.visibility_range_end = 160.0
			n.add_child(mi)
		add_child(n)
		nodes.append(n)
	_trains.append({"nodes": nodes, "a": Vector3(t.a[0], t.a[1], t.a[2]), "b": Vector3(t.b[0], t.b[1], t.b[2]), "v": float(t.speed), "wait": float(t.wait), "s": 60.0})


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt := minf(delta, 0.1)
	_t += dt
	for q: Array in _turn:
		(q[0] as Node3D).basis = (q[3] as Basis) * Basis(q[1], fposmod(_t * float(q[2]), TAU))
	for q: Array in _swing:
		(q[0] as Node3D).basis = (q[2] as Basis) * Basis(q[1], float(q[3]) * (sin(_t * float(q[4]) + float(q[5])) + 0.35 * sin(_t * float(q[4]) * 2.3)))
	for q: Array in _boats:
		var mi: MultiMeshInstance3D = q[0]
		if not mi.is_visible_in_tree():
			continue
		var x: Transform3D = q[2]
		var a := _t * 0.9 + float(q[4])
		var b := x.basis * Basis.from_euler(Vector3(0.035 * sin(a * 1.1), 0.02 * sin(a * 0.4), 0.016 * sin(a * 0.83 + 1.0)) * float(q[3]))
		mi.multimesh.set_instance_transform(q[1], Transform3D(b, x.origin + Vector3(0.0, 0.05 * float(q[3]) * sin(a), 0.0)))
	for q: Array in _track:
		(q[0] as Node3D).basis = (q[2] as Basis) * Basis(q[1], 0.55 * sin(_t * 0.045))
	for q: Array in _lamps:
		if q[1] == "beacon":
			(q[0] as Node3D).visible = fposmod(_t, 2.0) < 1.2
	for c: Dictionary in _cars:
		c.s = fposmod(float(c.s) + float(c.v) * dt, float(c.long))
		var p := _on(c.way, c.at, c.s)
		var d: Vector3 = p[1]
		d.y = 0.0
		var z := d.normalized()
		# it hangs, and swings a little
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z) * Basis(Vector3.BACK, 0.02 * sin(_t * 0.9 + float(c.v)))
		(c.node as Node3D).transform = Transform3D(b, p[0])
	for t: Dictionary in _trains:
		var a: Vector3 = t.a
		var way: Vector3 = (t.b as Vector3) - a
		var long := way.length()
		var cars := 11.6
		var all := long + cars * (t.nodes as Array).size()
		t.s = float(t.s) + float(t.v) * dt
		if float(t.s) > all + float(t.v) * float(t.wait):
			t.s = 0.0
			var c: Vector3 = t.a
			t.a = t.b
			t.b = c
			continue
		var x := way / long
		var z := x.cross(Vector3.UP)
		for k in (t.nodes as Array).size():
			var s := float(t.s) - cars * (k + 0.5)
			var n: Node3D = t.nodes[k]
			n.visible = s > 4.0 and s < long - 4.0
			if n.visible:
				n.transform = Transform3D(Basis(x, Vector3.UP, z), a + x * s)

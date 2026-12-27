## gates.gd (v8.0): the start gantry and the lights that mark the next checkpoint, on a track with a real place.
## ------------------------------------------------------------------
## The gantry over the line: two truss towers behind the barriers, a truss beam with an LED board to both sides and the
## five pods of start lights, 5.2 m clear.
## The checkpoints: node.cp_materials[k] is the light the game colours (TrackMesh.set_checkpoint_state: next, passed,
## idle). As on real circuits it is a light panel on a post behind the barrier, one on each side of the road, so the
## road stays free (v6.27: no gates over the road any more). They fit the tunnel too. With GANTRIES on, every
## checkpoint gets a truss over the road with the light along its beam instead; in a tunnel (the data's "tunnels")
## a slim frame on the walls and the ceiling.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const TrackMesh = preload("res://world/track_mesh.gd")
const Kit = preload("res://world/real/kit.gd")
const GANTRIES := false
const CLEAR := 5.2  # m under a gantry


static func build(node: Node3D, _site: Site, c: RefCounted, data: Dictionary) -> void:
	var root := RealTrack.root(node, "road")
	var t: BuiltTrack = c.track
	var b := Kit.Batch.new(400.0)
	var rows := [Vector2(0, 1), Vector2(0, 0)]
	if t.closed:
		_gantry(b, c, 0, rows, true)
	else:
		_gantry(b, c, t.start_line, rows, true)
		_gantry(b, c, t.finish_idx, rows, false)
	node.cp_materials.resize(t.cp_samples.size())
	for k in t.cp_samples.size():
		var m: StandardMaterial3D = node._strip_material(TrackMesh.GATE_STATE["next"])
		m.emission_texture = _dots()
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.albedo_texture = _dots()
		m.roughness = 0.4
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
		node.cp_materials[k] = m
		var i := t.cp_samples[k]
		var s := i * t.seg_len
		if not GANTRIES:
			_panels(root, b, c, i, m, k)
		elif data.get("tunnels", []).any(func(r: Array) -> bool: return s > float(r[0]) and s < float(r[1])):
			_frame(root, b, c, i, m, k)
		else:
			_gantry(b, c, i, [], false)
			_beam_light(root, c, i, m, k)
	b.build(root, "gates")


static func apply_quality(_node: Node3D, _q: Dictionary) -> void:
	pass


## The frame of the road at sample i: x to the right of the way the cars go, y up, z back at them (what faces +z they see).
static func _facing(c: TrackCtx, i: int) -> Transform3D:
	var t := c.track
	var z := -Vector3(t.tx[i], 0.0, t.tz[i]).normalized()
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(t.px[i], t.py[i], t.pz[i]))


static func _gantry(b: Kit.Batch, c: TrackCtx, i: int, boards: Array, start: bool) -> void:
	var f := _facing(c, i)
	var arm := c.track.hw[i] + 1.62
	var y := CLEAR + 1.85
	var n := ceili(arm)
	for k in n:
		b.add("truss", f * Transform3D(Basis.from_scale(Vector3(arm / n, 1, 1)), Vector3(-arm + (k + 0.5) * 2.0 * arm / n, y, 0.0)), Color.WHITE, 0.1)
	for s: float in [-1.0, 1.0]:
		var ground := minf(c.edge_y(i, -s) - f.origin.y, 0.0)
		b.add("gantry_foot", f * Transform3D(Basis.IDENTITY, Vector3(s * arm, ground - 0.05, 0.0)), Color.WHITE, 0.2)
		var h := y + 0.27 - ground - 0.55
		for k in 4:
			b.add("truss_up", f * Transform3D(Basis.from_scale(Vector3(1, h / 8.0, 1)), Vector3(s * arm, ground + 0.55 + (k + 0.5) * h / 4.0, 0.0)), Color.WHITE, 0.1)
	var w := (2.0 * c.track.hw[i] - 0.6) / 8.0
	for k in boards.size():
		var turn := Basis(Vector3.UP, PI * k)
		b.add("led_board", f * Transform3D(turn * Basis.from_scale(Vector3(w, 1.3, 1.0)), Vector3(0.0, y + 0.05, 0.34 if k == 0 else -0.34)), Color(boards[k].x, boards[k].y, 0.0))
		b.add("led_back", f * Transform3D(turn * Basis.from_scale(Vector3(w * 8.0 + 0.16, 1.46, 0.06)), Vector3(0.0, y + 0.05, 0.30 if k == 0 else -0.30)), Color(0.03, 0.03, 0.035), 0.1)
	if start:
		b.add("start_lights", f * Transform3D(Basis.IDENTITY, Vector3(0.0, CLEAR + 0.52, 0.12)), Color.WHITE, 0.1)


## A light panel on each side of the road, turned a little towards the middle of it.
static func _panels(root: Node3D, b: Kit.Batch, c: TrackCtx, i: int, m: Material, k: int) -> void:
	var f := _facing(c, i)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var x := f * Transform3D(Basis(Vector3.UP, -s * 0.22), Vector3(s * (c.track.hw[i] + 0.44), c.edge_y(i, -s) - f.origin.y + 0.12, 0.0))
		b.add("light_panel", x, Color.WHITE, 0.1)
		_quad(st, x * Transform3D(Basis.IDENTITY, Vector3(0.0, 2.62, 0.03)), 1.30, 0.86, 26.0)
	_light(root, st, m, k)


static func _beam_light(root: Node3D, c: TrackCtx, i: int, m: Material, k: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, _facing(c, i) * Transform3D(Basis.IDENTITY, Vector3(0.0, CLEAR + 1.85, 0.32)), 2.0 * c.track.hw[i] - 0.6, 0.62, 26.0)
	_light(root, st, m, k)


## In a tunnel: a flat frame along the walls and under the ceiling, the light on the side the cars see.
static func _frame(root: Node3D, b: Kit.Batch, c: TrackCtx, i: int, m: Material, k: int) -> void:
	var f := _facing(c, i)
	var w := c.track.hw[i] + 0.62
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.add("led_back", f * Transform3D(Basis.from_scale(Vector3(w * 2.0, 0.24, 0.14)), Vector3(0.0, 5.12, 0.0)), Color(0.2, 0.2, 0.21), 0.1)
	_quad(st, f * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.12, 0.08)), w * 2.0 - 0.2, 0.16, 26.0)
	for s: float in [-1.0, 1.0]:
		b.add("led_back", f * Transform3D(Basis.from_scale(Vector3(0.24, 4.0, 0.14)), Vector3(s * w, 3.1, 0.0)), Color(0.2, 0.2, 0.21), 0.1)
		_quad(st, f * Transform3D(Basis.IDENTITY, Vector3(s * w, 3.1, 0.08)), 0.16, 3.8, 26.0)
	_light(root, st, m, k)


static func _quad(st: SurfaceTool, x: Transform3D, w: float, h: float, dots: float) -> void:
	var p := [Vector3(-w / 2, h / 2, 0), Vector3(w / 2, h / 2, 0), Vector3(w / 2, -h / 2, 0), Vector3(-w / 2, -h / 2, 0)]
	for q: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(x.basis.z)
		st.set_uv(Vector2(p[q].x, -p[q].y) * dots / 8.0)
		st.add_vertex(x * p[q])


static func _light(root: Node3D, st: SurfaceTool, m: Material, k: int) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "checkpoint-light-%d" % k
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static var _dot_tex: ImageTexture = null


## 8 x 8 LED dots.
static func _dots() -> ImageTexture:
	if _dot_tex == null:
		var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in 128:
			for x in 128:
				var d := Vector2(fposmod(x + 0.5, 16.0) - 8.0, fposmod(y + 0.5, 16.0) - 8.0).length()
				var v := clampf((6.4 - d) / 1.5, 0.0, 1.0) * 0.92 + 0.08
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_dot_tex = ImageTexture.create_from_image(im)
	return _dot_tex

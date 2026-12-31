## town_kit.gd (v8.3): what the towns are put together from: faces, boxes, beams, tubes in one vertex layout, their materials, lights.
## ------------------------------------------------------------------
##   var g := Kit.Geo.new()                            faces of any material (M_*) in one surface
##   g.look(Kit.STEEL, colour, old, glow, a, b)        what the next faces are made of (town_parts.gdshader)
##   g.box(xform, size)  g.beam(a, b, w, h)  g.tube(points, r)  g.cyl(foot, r0, r1, h)  g.lathe(foot, profile)
##   g.lattice(a, b, wide)                             a lattice girder (four faces; its own surface and shader)
##   g.mesh() -> ArrayMesh                             or g.node("name")
##   Kit.Lights.new()  .add(at, size, colour, kind)    small lights, one MultiMesh
## Boxes stand on their foot's middle. Everything is safe on a worker thread.
extends RefCounted

enum { STEEL, CONCRETE, WOOD, GLASS, LAMP, CLOTH, SIGN, SEATS, SHEET, TILES, PLASTER, STONE, PAVING, WINDOWS, ASPHALT, CHROME, PEOPLE, NUMBERS,
	RUST, SEAM, BRICKWIN, SLATS }   # (the last four: v8.4, only baked parts have them: tools/real/town/geo.py)
const UP := Vector3.UP
const TEX := "res://assets/real/tex/"
## The signs' picture (tools/real/town/signs.py): 4 x 4 posters 2:1, 4 x 4 neon words 4:1, 16 upright signs 1:4 (all in 0..1).
const SIGN_W := 0.25

static var _mats := {}
static var _lock := Mutex.new()


static func lin(hex: int) -> Color:
	return Color.hex((hex << 8) | 255).srgb_to_linear()


## id: day, dusk, night: the parts by that light; day_real ...: the same on the real circuits, where undersides get the light of pale asphalt.
static func mat(id: String) -> ShaderMaterial:
	_lock.lock()
	var m: ShaderMaterial = _mats.get(id)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = load("res://world/wild/town_%s.gdshader" % ("house" if id.begins_with("house_") else {"day": "parts", "night": "parts", "dusk": "parts"}.get(id.trim_suffix("_real"), id)))
		if id.trim_suffix("_real") in ["day", "night", "dusk"]:
			m.set_shader_parameter("tex_alb", load(TEX + "tr_city/albedo.webp"))
			m.set_shader_parameter("tex_det", load(TEX + "tr_city/detail.webp"))
			m.set_shader_parameter("tex_noise", load(TEX + "tr_city/noise.png"))
			m.set_shader_parameter("tex_sign", load(TEX + "tr_town/signs.png"))
			m.set_shader_parameter("night", {"day": 0.0, "dusk": 0.6, "night": 1.0}[id.trim_suffix("_real")])
			m.set_shader_parameter("under", 1.0 if id.ends_with("_real") else 0.0)
		elif id.begins_with("house_"):
			m.set_shader_parameter("tex_alb", load(TEX + "tr_city/albedo.webp"))
			m.set_shader_parameter("tex_det", load(TEX + "tr_city/detail.webp"))
			m.set_shader_parameter("tex_noise", load(TEX + "tr_city/noise.png"))
			m.set_shader_parameter("night", {"house_day": 0.0, "house_dusk": 0.6, "house_night": 1.0}[id])
		elif id == "tower":
			m.set_shader_parameter("tex_noise", load(TEX + "tr_city/noise.png"))
		_mats[id] = m
	_lock.unlock()
	return m


## Where a sign lies in the picture: kind 0 a poster, 1 a neon word, 2 an upright one.
static func cell(kind: int, n: int) -> Rect2:
	n = posmod(n, 16)
	match kind:
		0:
			return Rect2((n % 4) * 0.25, (n / 4) * 0.125, 0.25, 0.125)
		1:
			return Rect2((n % 4) * 0.25, 0.5 + (n / 4) * 0.0625, 0.25, 0.0625)
	return Rect2(n * 0.0625, 0.75, 0.0625, 0.25)


class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var thin: Geo = null
	var at := Transform3D.IDENTITY
	var _c := Color.WHITE
	var _m := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])

	func look(m: int, c: Color, old := 0.3, glow := 0.0, a := 0.0, b := 0.0) -> Geo:
		_c = Color(c.r, c.g, c.b, old)
		_m = PackedFloat32Array([float(m), glow, a, b])
		return self

	## Corners clockwise seen from the front; uv of each.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
		a = at * a
		b = at * b
		c = at * c
		d = at * d
		var no := (c - a).cross(b - a).normalized()
		var k := v.size()
		v.append_array(PackedVector3Array([a, b, c, d]))
		n.append_array(PackedVector3Array([no, no, no, no]))
		uv.append_array(PackedVector2Array([ua, ub, uc, ud]))
		col.append_array(PackedColorArray([_c, _c, _c, _c]))
		c0.append_array(_m)
		c0.append_array(_m)
		c0.append_array(_m)
		c0.append_array(_m)
		idx.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))

	## A flat face from its lower left corner: x to the right, y up (metres in its uv).
	func face(o: Vector3, x: Vector3, y: Vector3, both := false, u0 := 0.0) -> void:
		var l := x.length()
		var h := y.length()
		quad(o, o + y, o + y + x, o + x, Vector2(u0, 0), Vector2(u0, h), Vector2(u0 + l, h), Vector2(u0 + l, 0))
		if both:
			quad(o + x, o + x + y, o + y, o, Vector2(u0, 0), Vector2(u0, h), Vector2(u0 + l, h), Vector2(u0 + l, 0))

	## A picture of the signs on a face.
	func sign(o: Vector3, x: Vector3, y: Vector3, kind: int, which: int) -> void:
		var r := Kit.cell(kind, which).grow(-0.0008)
		quad(o, o + y, o + y + x, o + x, Vector2(r.position.x, r.end.y), r.position, Vector2(r.end.x, r.position.y), r.end)

	## p: the middle of its foot; s: its size; b: which way it stands. faces: bits +x -x +y -y +z -z left out.
	func box(p: Vector3, s: Vector3, b := Basis.IDENTITY, skip := 8) -> void:
		var x := b.x * s.x
		var y := b.y * s.y
		var z := b.z * s.z
		var o := p - x * 0.5 - z * 0.5
		if skip & 16 == 0:
			face(o + z, x, y)
		if skip & 32 == 0:
			face(o + x, -x, y)
		if skip & 1 == 0:
			face(o + x + z, -z, y)
		if skip & 2 == 0:
			face(o, z, y)
		if skip & 4 == 0:
			face(o + y + z, x, -z)
		if skip & 8 == 0:
			face(o, x, z)

	## A bar from a to b, w wide and h high.
	func beam(a: Vector3, b: Vector3, w: float, h: float) -> void:
		var y := b - a
		var l := y.length()
		if l < 0.001:
			return
		y /= l
		var side := (UP if absf(y.y) < 0.95 else Vector3.RIGHT)
		var x := side.cross(y).normalized()
		var z := x.cross(y).normalized()
		x *= w * 0.5
		z *= h * 0.5
		var u := Vector2(0, 0)
		var t := Vector2(l, 0)
		for q: Array in [[-x + z, x + z, w], [-x - z, -x + z, h], [x - z, -x - z, w], [x + z, x - z, h]]:
			var p: Vector3 = q[0]
			var r: Vector3 = q[1]
			var s := Vector2(0, q[2])
			quad(a + p, b + p, b + r, a + r, u, t, t + s, u + s)
		quad(b + x + z, b - x + z, b - x - z, b + x - z, u, u, u, u)
		quad(a + x + z, a + x - z, a - x - z, a - x + z, u, u, u, u)

	func tube(pts: PackedVector3Array, r: float, sides := 6, closed := false) -> void:
		var m := pts.size()
		var k := v.size()
		var s := 0.0
		for i in m:
			var a := pts[(i - 1 + m) % m] if closed else pts[maxi(i - 1, 0)]
			var b := pts[(i + 1) % m] if closed else pts[mini(i + 1, m - 1)]
			var d := (b - a).normalized()
			var x := (UP if absf(d.y) < 0.95 else Vector3.RIGHT).cross(d).normalized()
			var z := d.cross(x)
			for q in sides + 1:
				var t := TAU * q / sides
				var o := x * cos(t) + z * sin(t)
				v.append(at * (pts[i] + o * r))
				n.append((at.basis * o).normalized())
				uv.append(Vector2(s, q * r))
				col.append(_c)
				c0.append_array(_m)
			s += pts[i].distance_to(b)
		for i in (m if closed else m - 1):
			for q in sides:
				var a := k + i * (sides + 1) + q
				var b := k + ((i + 1) % m) * (sides + 1) + q
				idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))

	## Round things: profile = (radius, height) from below to above; sides flat round the axis.
	func lathe(p: Vector3, profile: PackedVector2Array, sides := 16, b := Basis.IDENTITY) -> void:
		var arc := 0.0
		for i in profile.size() - 1:
			var a := profile[i]
			var e := profile[i + 1]
			var slope := (e - a).normalized()
			var k := v.size()
			var l := a.distance_to(e)
			for q in sides + 1:
				var t := TAU * q / sides
				var d := Vector3(cos(t), 0, sin(t))
				var no := (at.basis * b * (d * slope.y + UP * -slope.x)).normalized()
				for w in 2:
					var f := a if w == 0 else e
					v.append(at * (p + b * (d * f.x + UP * f.y)))
					n.append(no)
					uv.append(Vector2(t * maxf(a.x, e.x), arc + l * w))
					col.append(_c)
					c0.append_array(_m)
			for q in sides:
				var o := k + q * 2
				idx.append_array(PackedInt32Array([o, o + 2, o + 1, o + 2, o + 3, o + 1]))
			arc += l

	func cyl(p: Vector3, r0: float, r1: float, h: float, sides := 12, top := true) -> void:
		var f := PackedVector2Array([Vector2(r0, 0), Vector2(r1, h)])
		if top:
			f.append(Vector2(0.001, h))
		lathe(p, f, sides)

	func lattice(a: Vector3, b: Vector3, wide: float, field := 0.0, faces := 4, tall := 0.0) -> void:
		if thin == null:
			thin = Geo.new()
		thin.at = at
		var h := wide if tall <= 0.0 else tall
		thin._c = _c
		thin._m = PackedFloat32Array([0.0, _m[1], wide * 1.3 if field <= 0.0 else field, wide])
		var y := b - a
		var l := y.length()
		y /= l
		var x := (UP if absf(y.y) < 0.95 else Vector3.RIGHT).cross(y).normalized()
		var z := x.cross(y).normalized()
		x *= wide * 0.5
		z *= h * 0.5
		var u := Vector2(0, 0)
		var t := Vector2(l, 0)
		var s := Vector2(0, 1)
		var list := [[x + z, -x + z], [-x - z, x - z], [-x + z, -x - z], [x - z, x + z]]
		if faces == 1:
			list = [[-z, z]]
		for i in mini(faces, 4):
			var p: Vector3 = list[i][0]
			var r: Vector3 = list[i][1]
			thin.quad(a + p, b + p, b + r, a + r, u, t, t + s, u + s)

	func empty() -> bool:
		return idx.is_empty() and thin == null

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = idx
		return a

	func mesh(light := "day") -> ArrayMesh:
		var m := ArrayMesh.new()
		var f := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if not idx.is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(), [], {}, f)
			m.surface_set_material(0, Kit.mat(light))
		if thin != null and not thin.idx.is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, thin.arrays(), [], {}, f)
			m.surface_set_material(m.get_surface_count() - 1, Kit.mat("lattice"))
		return m

	func node(name: String, light := "day", shadow := true, reach := 0.0) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh(light)
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if reach > 0.0:
			mi.visibility_range_end = reach
		return mi


const Kit = preload("res://world/wild/town_kit.gd")


## The same mesh many times; tint: the instance's colour (multiplies the vertex colour).
class Many:
	var buf := PackedFloat32Array()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)

	func put(x: Transform3D, tint := Color.WHITE, custom := Color(0, 0, 0, 0)) -> void:
		var b := x.basis
		var o := x.origin
		buf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
			tint.r, tint.g, tint.b, tint.a, custom.r, custom.g, custom.b, custom.a]))
		lo = lo.min(o)
		hi = hi.max(o)

	func count() -> int:
		return buf.size() / 20

	func node(name: String, m: Mesh, shadow := false, reach := 0.0, own: Material = null, grow := -1.0) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = m
		mm.instance_count = count()
		mm.buffer = buf
		var g := grow if grow >= 0.0 else m.get_aabb().size.length() + 0.5
		mm.custom_aabb = AABB(lo, hi - lo).grow(g)
		var mi := MultiMeshInstance3D.new()
		mi.name = name
		mi.multimesh = mm
		mi.material_override = own
		if not shadow:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if reach > 0.0:
			mi.visibility_range_end = reach
		return mi


class Lights:
	extends Many

	## size: radius of the halo (m); least: of the screen (0.001 = about a pixel); kind: town_glow.gdshader
	func add(p: Vector3, size: float, c: Color, energy := 1.0, kind := 0, phase := 0.0, least := 0.0022) -> void:
		put(Transform3D(Basis.from_scale(Vector3.ONE * size), p), Color(c.r * energy, c.g * energy, c.b * energy), Color(kind, phase, least, 0))

	func lights(name: String) -> MultiMeshInstance3D:
		return node(name, Kit._disc(), false, 0.0, Kit.mat("glow"), 6.0)


static func _disc() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

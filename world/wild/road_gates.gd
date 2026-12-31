## road_gates.gd (v8.2): the start and the finish of an off-road track, inflatable arches as rallies have them, and the checkpoints:
## a light on a stand at each side of the road, coloured by the game (node.cp_materials, TrackMesh.set_checkpoint_state).
## ------------------------------------------------------------------
## The arches' feet stand behind the barriers, their beam 5 m and more above the road. The stands give way (road_things.gd).
extends RefCounted

const RoadLook = preload("res://world/wild/road_look.gd")
const RoadKit = preload("res://world/wild/road_kit.gd")
const Things = preload("res://world/wild/road_things.gd")
const Gates = preload("res://world/real/gates.gd")
const TrackMesh = preload("res://world/track_mesh.gd")
const R := 0.58          # m, the arch's tube
const TOP := 6.55        # m above the road, the middle of its beam
const BEND := 2.1        # m, the radius of its shoulders
const BLUE := Color(0.045, 0.13, 0.42)
const RED := Color(0.55, 0.03, 0.04)
const YELLOW := Color(0.86, 0.58, 0.03)
const WHITE := Color(0.86, 0.87, 0.88)


static func build(node: Node3D, root: Node3D, k: RoadLook, things: Things) -> void:
	var t := k.t
	var b := RoadKit.Batch.new(RoadKit.of(k), 420.0)
	if t.closed:
		_arch(root, b, k, 0, BLUE, "start-arch", 0.0)
	else:
		_arch(root, b, k, t.start_line, BLUE, "start-arch", 0.0)
		_arch(root, b, k, t.finish_idx, RED, "finish-arch", 4.0)
	node.cp_materials.resize(t.cp_samples.size())
	var made := []
	for q in t.cp_samples.size():
		var m := light_material(node)
		node.cp_materials[q] = m
		var i := t.cp_samples[q]
		for side: float in [1.0, -1.0]:
			var x := stand(k, i, side, 1.5, 0.22)
			x.basis = x.basis.scaled(Vector3.ONE * 1.12)
			var h := b.add("cp_stand", x, Color.WHITE, k.snow[i], 0.3)
			var mi := light(root, x, m, q, side)
			made.append([x.origin, [[b, h]], mi])
			# a feather flag before it, so it is seen from afar by day
			var y := stand(k, t.wrap(i - 3), side, 2.6, -0.5 * side)
			made.append([y.origin, [[b, b.flag(y, 1)]], null])
	b.build(root, "gates")
	for q: Array in made:
		var id := things.add(q[0], 0.55 if q[2] != null else 0.2, q[1], 0.75 if q[2] != null else 0.2)
		if q[2] != null:
			things.nodes(id, [q[2]])


## The lit face of a checkpoint's stand (cp_stand of the kit) that stands at x, its arrows pointing at the road.
static func light(root: Node3D, x: Transform3D, m: Material, q: int, side: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q2: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(q2.x if side > 0.0 else 1.0 - q2.x, q2.y))
		st.add_vertex(Vector3((q2.x - 0.5) * 1.08, 2.35 + (0.5 - q2.y) * 1.28, 0.03))
	var mi := MeshInstance3D.new()
	mi.name = "checkpoint-light-%d-%s" % [q, "l" if side > 0.0 else "r"]
	mi.mesh = st.commit()
	mi.material_override = m
	mi.transform = x
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## What the game colours: a black panel of LEDs, those of two arrows alight.
static func light_material(node: Node3D) -> StandardMaterial3D:
	var m: StandardMaterial3D = node._strip_material(TrackMesh.GATE_STATE["next"])
	m.emission_texture = _panel(true)
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.albedo_texture = _panel(false)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.4
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
	return m


static var _panel_tex := {}


## A checkpoint's panel: 22 x 26 LEDs, two arrows pointing right. lit: what shines (the strip's glow is made for thin strips: toned down here,
## or the arrows burn out to one white patch); else the face by daylight, black with the dots of the lamps in it.
static func _panel(lit: bool) -> ImageTexture:
	if not _panel_tex.has(lit):
		var im := Image.create(22 * 8, 26 * 8, false, Image.FORMAT_RGB8)
		for y in 26 * 8:
			for x in 22 * 8:
				var d := Vector2(fposmod(x + 0.5, 8.0) - 4.0, fposmod(y + 0.5, 8.0) - 4.0).length()
				var dot := clampf(4.1 - d, 0.0, 1.0)
				# (how far along the row the arrow is that ends here)
				var off := absf(floorf(y / 8.0) - 12.5)
				var a := floorf(x / 8.0) + off * 0.68
				var on := off < 12.0 and ((a > 7.4 and a < 13.0) or (a > 15.9 and a < 21.5))
				var v := 0.0
				if lit:
					v = lerpf(0.13, 0.64, dot) if on else 0.03 * dot
				else:
					v = lerpf(0.10, 0.55 if on else 0.22, dot)
				im.set_pixel(x, y, Color(v, v, v))
		im.generate_mipmaps()
		_panel_tex[lit] = ImageTexture.create_from_image(im)
	return _panel_tex[lit]


## The frame of something that stands e m beyond the road's edge (behind the barrier, if one is there) and faces the cars that
## come, turned towards the road by `turn` rad.
static func stand(k: RoadLook, i: int, side: float, e: float, turn := 0.0) -> Transform3D:
	var t := k.t
	if not t.fenced.is_empty() and (t.fence_near[i] & (1 if side > 0.0 else 2)) != 0:
		e = maxf(e, fence_out(k, i, side) + 1.15)
	var z := -Vector3(t.tx[i], 0.0, t.tz[i]).normalized()
	return Transform3D(Basis(Vector3.UP, side * turn) * Basis(Vector3.UP.cross(z), Vector3.UP, z), k.ground_at(i, side, e))


## How far beyond the road's edge the barrier's line is at sample i (only where fence_near says so).
static func fence_out(k: RoadLook, i: int, side: float) -> float:
	var t := k.t
	var bit := 1 if side > 0.0 else 2
	if (t.fenced[i] & bit) != 0:
		return 0.0
	var lead := roundi(TrackBuilder.FENCE_LEAD / t.seg_len)
	for q in range(1, lead + 1):
		if (t.fenced[t.wrap(i - q)] & bit) != 0 or (t.fenced[t.wrap(i + q)] & bit) != 0:
			var u := float(q) / lead
			return TrackBuilder.FENCE_FLARE * u * u
	return TrackBuilder.FENCE_FLARE


## An inflatable arch over the road: `cell` = where its lower banner begins on the sign sheet's last row (0 START .. FINISH, 4 FINISH).
static func _arch(root: Node3D, b: RoadKit.Batch, k: RoadLook, i: int, color: Color, name: String, cell: float) -> void:
	var t := k.t
	var f := Gates._facing(k.c, i)
	var w := t.hw[i] + 0.62 + R + 0.35
	# its line: up the left leg (as the cars see it), over, and down; every half a metre a seam
	var g := [0.0, 0.0]
	for o in 2:
		var p := f * Vector3(-w if o == 0 else w, 0.0, 0.0)
		g[o] = k.site.height(p.x, p.z) - f.origin.y - 0.05
	var line := PackedVector2Array()
	var add := func(p: Vector2) -> void: line.append(p)
	var h0 := TOP - BEND - float(g[0])
	for q in roundi(h0 / 0.5):
		add.call(Vector2(-w, float(g[0]) + q * h0 / roundi(h0 / 0.5)))
	for q in 7:
		var a := q / 6.0 * PI / 2.0
		add.call(Vector2(-w + BEND - cos(a) * BEND, TOP - BEND + sin(a) * BEND))
	var span := 2.0 * (w - BEND)
	var n := roundi(span / 0.6)
	for q in range(1, n):
		add.call(Vector2(-w + BEND + q * span / n, TOP))
	for q in 7:
		var a := PI / 2.0 - q / 6.0 * PI / 2.0
		add.call(Vector2(w - BEND + cos(a) * BEND, TOP - BEND + sin(a) * BEND))
	var h1 := TOP - BEND - float(g[1])
	for q in range(1, roundi(h1 / 0.5) + 1):
		add.call(Vector2(w, TOP - BEND - q * h1 / roundi(h1 / 0.5)))
	var arr := _tube(line, color, WHITE, YELLOW)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, b.kit.mat("thin"))
	# the banners: the name on the beam, START and FINISH hanging under it; both sides
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := minf(span - 0.4, 9.0)
	for back in 2:
		var x := Transform3D(Basis(Vector3.UP, PI * back), Vector3.ZERO)
		_print(st, x * Transform3D(Basis.IDENTITY, Vector3(0.0, TOP + 0.02, R + 0.05)), wide, wide / 8.0 * 0.86, Rect2(0, 6, 8, 1), 0.10)
		_print(st, x * Transform3D(Basis.IDENTITY, Vector3(0.0, TOP - R - 0.42, 0.05)), wide * 0.80, 0.84, Rect2(cell, 7, 8.0 - cell, 1), 0.0)
	st.commit(mesh)
	mesh.surface_set_material(1, b.kit.mat("cloth"))
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.transform = f
	root.add_child(mi)
	# sandbags round its feet, straps to pegs, the fan that keeps it up
	for o in 2:
		var s := -1.0 if o == 0 else 1.0
		for q in 5:
			var a := q * 1.257 + o
			var p := f * Vector3(s * w + sin(a) * (R + 0.16), 0.0, cos(a) * (R + 0.16))
			p.y = k.foot(p.x, p.z) + 0.03
			b.add("bag", Transform3D(Basis(Vector3.UP, a), p), Color(0.55, 0.47, 0.34), k.snow[i], 0.6)
		for q: float in [-1.0, 1.0]:
			var top := f * Vector3(s * w, TOP - BEND - 0.4, 0.0)
			var peg := f * Vector3(s * (w + 1.7), 0.0, q * 2.6)
			peg.y = k.site.height(peg.x, peg.z)
			var d := peg - top
			var x := d.cross(Vector3.UP).normalized() * 1.0
			b.add("strap", Transform3D(Basis(x, d, x.cross(d.normalized())), top), Color(0.75, 0.75, 0.72), 0.0, 0.2)
	var fan := f * Vector3(w + 1.15, 0.0, -0.9)
	fan.y = k.foot(fan.x, fan.z)
	b.add("blower", Transform3D(f.basis, fan), Color.WHITE, k.snow[i], 0.3)


## A tube along `line` (x, y), pinched at its seams, with light rings round its feet and shoulders.
static func _tube(line: PackedVector2Array, color: Color, ring: Color, band: Color) -> Array:
	const SEG := 16
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var n := line.size()
	var s := 0.0
	var rows := 0
	for q in n:
		var d := (line[mini(q + 1, n - 1)] - line[maxi(q - 1, 0)]).normalized()
		if q > 0:
			s += line[q].distance_to(line[q - 1])
		var c := color
		if q == 2 or q == n - 3:
			c = band
		elif q == 3 or q == n - 4:
			c = ring
		# three rings a seam: pinched, round, round
		for sub: float in [0.0, 0.16, 0.5, 0.84]:
			if q == n - 1 and sub > 0.0:
				break
			var p := line[q].lerp(line[mini(q + 1, n - 1)], sub)
			var r := R * (0.955 if sub == 0.0 else (1.0 if sub != 0.5 else 1.012))
			if q == 0 and sub == 0.0:
				r *= 1.02
			for a in SEG + 1:
				var u := float(a) / SEG * TAU
				var out := Vector3(-d.y * cos(u), d.x * cos(u), sin(u))
				pos.append(Vector3(p.x, p.y, 0.0) + out * r)
				var lean := 0.35 if sub == 0.84 else (-0.35 if sub == 0.16 else 0.0)
				nor.append((out + Vector3(d.x, d.y, 0.0) * lean).normalized())
				uv.append(Vector2((s + sub * 0.5) / 4.0, 0.877 + 0.055 * float(a % 9) / 8.0))
				col.append(c * (0.62 if sub == 0.0 else 1.0))
			rows += 1
	for q in rows - 1:
		for a in SEG:
			var o := q * (SEG + 1) + a
			idx.append_array(PackedInt32Array([o, o + SEG + 1, o + 1, o + 1, o + SEG + 1, o + SEG + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## A print of the sign sheet (cells `r`) w x h m, facing +z of x, bulging by `bulge` m.
static func _print(st: SurfaceTool, x: Transform3D, w: float, h: float, r: Rect2, bulge: float) -> void:
	var rows := 4 if bulge > 0.0 else 1
	for q in rows:
		var v0 := float(q) / rows
		var v1 := float(q + 1) / rows
		var z0 := bulge * (1.0 - pow(v0 * 2.0 - 1.0, 2.0)) - bulge
		var z1 := bulge * (1.0 - pow(v1 * 2.0 - 1.0, 2.0)) - bulge
		var c := [[0.0, v0, z0], [1.0, v0, z0], [1.0, v1, z1], [0.0, v1, z1]]
		for e: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(x.basis.z)
			st.set_uv(r.position + Vector2(c[e][0], c[e][1]) * r.size)
			st.add_vertex(x * Vector3((c[e][0] - 0.5) * w, (0.5 - c[e][1]) * h, c[e][2]))

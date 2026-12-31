## road_kit.gd (v8.2): what stands beside the off-road tracks' roads, as pieces: assets/real/models/wild_road.glb (made by
## tools/real/wild_road/kit.py) and, by the same names, Monaco's (world/real/kit.gd): their materials for this place, batches of them.
## ------------------------------------------------------------------
## A piece stands in the frame x along the road, y up, z away from it, metres; signs face +z.
##   var kit := RoadKit.of(look)             one set of materials a place: its dust, rust and snow (look: RoadLook)
##   var b := RoadKit.Batch.new(kit, 150.0)  many pieces: one MultiMesh a piece and patch of ground
##   var h := b.add("rail_a", xform, tint, snow 0..1, battered 0..1)
##   b.sign("sign_low", xform, SIGNS.left)   a piece with a cell of the sign sheet
##   b.flag(xform, row)                      a feather flag with one of Monaco's prints
##   b.build(root, "barriers")               -> MultiMeshInstance3Ds named <prefix>-<piece>-<n>;  b.at(h) -> [MultiMesh, index]
extends RefCounted

const Self = preload("res://world/wild/road_kit.gd")
const Kit = preload("res://world/real/kit.gd")
const RoadLook = preload("res://world/wild/road_look.gd")
const Shade = preload("res://world/wild/shade.gd")
const FILE := "res://assets/real/models/wild_road.glb"
const RACE := "res://assets/real/models/wild_race.glb"  # (v8.3) what the walled tracks have besides (tools/real/wild_road/kit_race.py)
const TEX := "res://assets/real/tex/"
## the cells of wr_signs (8 x 8): column, row; right, left = the way the road goes
const SIGNS := {
	"chevron_right": Vector2(0, 0), "chevron_left": Vector2(1, 0), "arrow_right": Vector2(2, 0), "arrow_left": Vector2(3, 0),
	"right": Vector2(4, 0), "left": Vector2(5, 0), "hairpin_right": Vector2(6, 0), "hairpin_left": Vector2(7, 0),
	"easy_right": Vector2(0, 1), "easy_left": Vector2(1, 1), "caution": Vector2(2, 1), "crest": Vector2(3, 1),
	"slippery": Vector2(4, 1), "rocks": Vector2(5, 1), "deer": Vector2(6, 1), "bends": Vector2(7, 1),
	"300": Vector2(0, 2), "200": Vector2(1, 2), "100": Vector2(2, 2), "50": Vector2(3, 2), "km": Vector2(4, 2),
	"start": Vector2(0, 3), "finish": Vector2(2, 3), "stop": Vector2(4, 3), "time": Vector2(5, 3), "flag": Vector2(6, 3), "snow": Vector2(7, 3),
	"tape": Vector2(0, 4), "tape_yellow": Vector2(0, 4.5), "net": Vector2(0, 5), "spectators": Vector2(2, 5), "danger": Vector2(4, 5), "ice": Vector2(6, 5), "info": Vector2(7, 5),
}
## the cells of wr_boards (8 x 8)
const BOARDS := {"orsa": Vector2(0, 0), "nova": Vector2(4, 0), "soleada": Vector2(0, 2), "voltage": Vector2(4, 2), "city": Vector2(0, 4), "airport": Vector2(4, 4),
	"80": Vector2(0, 6), "60": Vector2(1, 6), "go": Vector2(2, 6), "closed": Vector2(3, 6), "exit": Vector2(4, 6), "tunnel": Vector2(6, 6), "way_out": Vector2(7, 6), "show": Vector2(0, 7), "track_rush": Vector2(4, 7)}
## how far away small things are still drawn (m); the rest always
const FAR := {"reflector": 130.0, "delineator": 190.0, "snow_pole": 260.0, "stake": 170.0, "tape": 230.0, "net": 230.0, "firepoint": 170.0, "bolt": 60.0,
	"flag": 420.0, "cp_stand": 480.0, "sign_low": 380.0, "sign_tri": 420.0, "sign": 460.0, "chevron": 380.0, "sign_wide": 320.0, "tent": 520.0, "banner_frame": 300.0, "banner": 460.0,
	"bag": 160.0, "strap": 200.0, "blower": 220.0, "clock": 320.0, "wood_post": 420.0, "cone": 220.0, "pebble_a": 110.0, "pebble_b": 110.0, "pebble_c": 110.0, "pebble_d": 90.0, "sleeper": 200.0, "bale": 320.0, "tyre_stack": 320.0,
	"white_post": 260.0, "festoon": 260.0, "led_tube": 320.0, "extinguishers": 160.0, "corner_board": 620.0, "light_panel": 420.0, "fan": 220.0, "small_sign": 300.0, "marshal": 420.0, "camera": 420.0, "fence_post": 420.0, "oval_post": 520.0}
const SHADE := 100.0 # m: how far away barriers and the like still throw a shadow on the walled tracks
const NO_SHADOW := ["festoon", "led_tube", "small_sign", "extinguishers", "fence_net", "oval_net", "lantern", "reflector", "tape", "net", "pebble_a", "pebble_b", "pebble_c", "pebble_d", "banner", "block_paint"]
const LOW := 760.0 # barriers of the walled tracks: a metre high, less than a pixel beyond
## (v8.3) walls whose shadow plain boxes throw (shade.gd): hundreds of stones each, along the whole road
const BOXES := ["stone_a", "stone_b", "stone_c", "parapet_a", "parapet_b", "straw", "block"]

static var _kit: Self = null
static var _lock := Mutex.new()

var look: RoadLook
var _mats := {}
var _meshes := {}


## `mi` throws no shadow any more; the node returned does, as long as it is no more than `reach` m away.
static func near_shade(mi: MultiMeshInstance3D, reach: float) -> MultiMeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var out := MultiMeshInstance3D.new()
	out.name = String(mi.name) + "-shade"
	out.multimesh = mi.multimesh
	out.material_override = mi.material_override
	out.transform = mi.transform
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	out.visibility_range_end = reach if mi.visibility_range_end <= 0.0 else minf(reach, mi.visibility_range_end)
	return out


static func of(p_look: RoadLook) -> Self:
	_lock.lock()
	if _kit == null or _kit.look != p_look:
		_kit = Self.new()
		_kit.look = p_look
		_kit._load()
	var k := _kit
	_lock.unlock()
	return k


func _load() -> void:
	for f: String in ([FILE, RACE] if look.walled else [FILE]):
		var root: Node = (load(f) as PackedScene).instantiate()
		for n in root.get_children():
			if n is MeshInstance3D:
				_dress(String(n.name), n.mesh)
		root.free()
	if look.circuit:
		_corner_board()


## (v8.4) A corner's name on two posts, 4.4 x 0.62 m, over the barrier it stands behind: a cell of wr_circuit 2 wide, half a one high.
func _corner_board() -> void:
	var st := SurfaceTool.new()
	var m := ArrayMesh.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for q: int in [0, 1, 2, 0, 2, 3]:
		var v: Vector2 = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][q]
		st.set_uv(Vector2(v.x * 2.0, v.y * 0.5))
		st.add_vertex(Vector3((v.x - 0.5) * 4.4, 2.42 - v.y * 0.62, 0.0))
	st.commit(m)
	m.surface_set_material(0, mat("names"))
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1.7, 1.7]:
		for f in 4:
			var a := f * PI / 2.0
			var z := Vector3(sin(a), 0.0, cos(a))
			var r := Vector3(cos(a), 0.0, -sin(a))
			b.set_normal(z)
			for q: int in [0, 1, 2, 0, 2, 3]:
				var v: Vector2 = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, 0), Vector2(-1, 0)][q]
				b.set_uv(Vector2(0.02, 0.9))
				b.add_vertex(Vector3(x, -0.4 + v.y * 2.75, -0.06) + (z + r * v.x) * 0.04)
	b.commit(m)
	m.surface_set_material(1, mat("thin"))
	_meshes["corner_board"] = m


## The mesh in this place's materials (a copy: the next place has others).
func _dress(name: String, src: Mesh) -> Mesh:
	var m: Mesh = src.duplicate()
	for i in m.get_surface_count():
		var old := src.surface_get_material(i)
		var what := old.resource_name if old != null and old.resource_name != "" else "kit"
		if old is ShaderMaterial and old.shader != null:  # (Monaco's: by its shader)
			what = String(old.shader.resource_path).get_file().get_basename().trim_prefix("kit_")
		if what == "net" and not (old is ShaderMaterial and old.shader != null):
			old = Kit.mat("net")
		m.surface_set_material(i, mat(what) if ["kit", "thin", "own", "own_thin", "sign", "cloth", "flag", "light", "board", "names"].has(what) and not (what == "light" and old is ShaderMaterial and old.shader != null) else old)
	_meshes[name] = m
	return m


## A piece's mesh: ours, or Monaco's in this place's dust.
func mesh(piece: String) -> Mesh:
	if _meshes.has(piece):
		return _meshes[piece]
	var m := Kit.mesh(piece)
	return _dress(piece, m) if m != null else null


func mat(which: String) -> ShaderMaterial:
	if _mats.has(which):
		return _mats[which]
	var m := ShaderMaterial.new()
	var place := look.place
	var dust := look.dust()
	match which:
		"flag":
			m.shader = load("res://world/wild/shaders/road_flag.gdshader")
			m.set_shader_parameter("banner_tex", load(TEX + "tr_banners/albedo.jpg"))
		"sign", "cloth":
			m.shader = load("res://world/wild/shaders/road_sign.gdshader")
			m.set_shader_parameter("sign_tex", load(TEX + "wr_signs/map.webp"))
		"board", "names":
			m.shader = load("res://world/wild/shaders/road_sign.gdshader")
			m.set_shader_parameter("sign_tex", load(TEX + "wr_%s/albedo.jpg" % ("boards" if which == "board" else ("circuit" if look.circuit else "names"))))
			m.set_shader_parameter("glow", float(place.get("board_glow", 0.0)))
		"light":
			m.shader = load("res://world/wild/shaders/road_lamp.gdshader")
			m.set_shader_parameter("glow", float(place.get("lamp_glow", 0.6)))
		_:
			m.shader = load("res://world/wild/shaders/road_kit%s.gdshader" % ("_thin" if which.ends_with("thin") else ""))
			var own := which.begins_with("own")
			m.set_shader_parameter("albedo_tex", load(TEX + ("wr_trim" if own else "tr_trackside") + "/albedo.jpg"))
			m.set_shader_parameter("normal_tex", load(TEX + ("wr_trim" if own else "tr_trackside") + "/normal.jpg"))
			if own:
				m.set_shader_parameter("plain", true)
			else:
				m.set_shader_parameter("arm_tex", load(TEX + "tr_trackside/arm.jpg"))
			m.set_shader_parameter("rust", float(place.get("rust", 0.12)))
			m.set_shader_parameter("dirty", float(place.get("dirty", 0.8)))
	m.set_shader_parameter("macro_tex", load(TEX + "tr_road_macro/map.png"))
	m.set_shader_parameter("dust", dust)
	_mats[which] = m
	return m


class Batch:
	var kit: Self
	var cell := 150.0
	var data := {}   # piece -> {patch Vector2i -> PackedFloat32Array (16 floats an instance)}
	var made := {}   # piece -> {patch -> MultiMesh}

	func _init(p_kit: Self, p_cell := 150.0) -> void:
		kit = p_kit
		cell = p_cell

	## -> what at() finds it by once it is built
	func add(piece: String, x: Transform3D, tint := Color.WHITE, snow := 0.0, battered := 0.4) -> Array:
		var by: Dictionary = data.get_or_add(piece, {})
		var key := Vector2i(floori(x.origin.x / cell), floori(x.origin.z / cell))
		var b := x.basis
		var row := PackedFloat32Array([b.x.x, b.y.x, b.z.x, x.origin.x, b.x.y, b.y.y, b.z.y, x.origin.y, b.x.z, b.y.z, b.z.z, x.origin.z,
			tint.r, tint.g, tint.b, clampf(battered, 0.01, 0.98) + roundf(clampf(snow, 0.0, 1.0) * 8.0)])
		var buf: PackedFloat32Array = by.get(key, PackedFloat32Array())
		buf.append_array(row)
		by[key] = buf
		return [piece, key, buf.size() / 16 - 1]

	## A piece with a sign: `at` a cell of SIGNS, wind: m that it moves.
	func sign(piece: String, x: Transform3D, at: Vector2, snow := 0.0, wind := 0.0, battered := 0.3) -> Array:
		return add(piece, x, Color(at.x, at.y, wind), snow, battered)

	## A feather flag with print `row` (0..7) of tr_banners.
	func flag(x: Transform3D, row: int) -> Array:
		return add("flag", x, Color(0.0, row, 0.0), 0.0, 0.2)

	func at(h: Array) -> Array:
		return [made[h[0]][h[1]], h[2]]

	func build(root: Node3D, prefix: String) -> void:
		var shade := Shade.new(cell)
		for piece: String in data:
			var m := kit.mesh(piece)
			if m == null:
				continue
			made[piece] = {}
			var n := 0
			for key: Vector2i in data[piece]:
				var buf: PackedFloat32Array = data[piece][key]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.mesh = m
				mm.instance_count = buf.size() / 16
				mm.buffer = buf
				made[piece][key] = mm
				var mi := MultiMeshInstance3D.new()
				mi.name = "%s-%s-%d" % [prefix, piece, n]
				mi.multimesh = mm
				if FAR.has(piece):
					mi.visibility_range_end = FAR[piece] + cell * 0.5
				elif prefix == "barriers" and kit.look.walled:
					mi.visibility_range_end = LOW + cell * 0.5
				if NO_SHADOW.has(piece) or BOXES.has(piece):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif kit.look.walled: # barriers all the way round: only those near by throw a shadow (they were half of all the sun's triangles)
					root.add_child(Self.near_shade(mi, SHADE + cell * 0.5))
				root.add_child(mi)
				if BOXES.has(piece):
					var box := Shade.box(m.get_aabb())
					for q in mm.instance_count:
						var o := q * 16
						shade.add(box, Transform3D(Basis(Vector3(buf[o], buf[o + 4], buf[o + 8]), Vector3(buf[o + 1], buf[o + 5], buf[o + 9]), Vector3(buf[o + 2], buf[o + 6], buf[o + 10])),
							Vector3(buf[o + 3], buf[o + 7], buf[o + 11])))
				n += 1
		shade.build(root, "shade-" + prefix)

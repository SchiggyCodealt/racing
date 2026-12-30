extends Node3D
## track_mesh.gd (port of web/src/game/trackMesh.js)
## ------------------------------------------------------------------
## Builds the visible 3D world of one built track (sim/ BuiltTrack):
##
##   - road: procedural asphalt (colour, roughness and normal maps) with
##     rubbered racing line, painted edge/centre lines, start grid boxes;
##     dirt and packed snow stretches (v6.3, sim/surfaces.gd) blend in with a
##     ragged border (world/shaders/road_surface.gdshader) and have no paint
##     or curbs; the barriers along them get dusty feet or snow on top. v6.10:
##     ruts, puddles, packed tracks, powder and ice on them, the change of
##     surface spread out over about ±20 m (wide_weights(): patches, tongues,
##     drifts and clumps around the line the car feels), and grimy barriers
##     (world/shaders/barrier_grime.gdshader: mud spray, streaks and mud at the
##     foot along dirt, snow crust and ice along snow)
##   - raised 3D curbs on corners, concrete barriers with coloured panels,
##     embankments under raised road
##   - checkpoint and start/finish gates with emissive light strips
##   - trackside props: lamp posts, chevron boards, banners, a grandstand
##     (world/track_scenery.gd)
##   - a large terrain: flat under and around the road, gentle hills further
##     out and a ring of mountains (or mesas) towards the horizon
##     (world/track_terrain.gd)
##   - themed, instanced scenery (trees, cacti, rocks, ...) never on the road
##   - theme extras: glowing barrier stripes and a lit city skyline (night);
##     the sea on one side of the track with a beach, a lighthouse and
##     boats (seaside)
##
## Everything is merged or instanced (MultiMeshInstance3D) to keep draw calls
## low; the terrain and (long tracks) the barriers are split into spatial
## chunks so the camera and the shadow splits skip the far parts. The look
## follows track.theme (world/themes.gd).
##
## Use: var node := TrackMesh.build(track)   (World.show_track does this)
##      node.apply_quality(Themes.get_quality("low"))
##      node.set_checkpoint_state(k, "next" | "passed" | "idle")
##      node.stats   build times (ms) and sizes

const TrackMesh = preload("res://world/track_mesh.gd")
const Geo = preload("res://world/geo.gd")
const Themes = preload("res://world/themes.gd")
const VNoise = preload("res://world/noise.gd")
const Tex = preload("res://world/textures.gd")
const TrackCtx = preload("res://world/track_ctx.gd")
const Terrain = preload("res://world/track_terrain.gd")
const Scenery = preload("res://world/track_scenery.gd")
const RealTrack = preload("res://world/real/real_track.gd")
const PAINT_SHADER = preload("res://world/shaders/road_paint.gdshader")
const SURFACE_SHADER = preload("res://world/shaders/road_surface.gdshader")
const GRIME_SHADER = preload("res://world/shaders/barrier_grime.gdshader")

const BARRIER_H := TrackCtx.BARRIER_H
const BARRIER_W := TrackCtx.BARRIER_W

const GATE_STATE := {
	"next": {"color": 0x19d3ff, "glow": 3.2},
	"passed": {"color": 0x2ee66a, "glow": 2.2},
	"idle": {"color": 0x56636f, "glow": 0.25},
	"start": {"color": 0xfff1c8, "glow": 2.6},
}

## Gate light strips glow this much more than in the JS: Godot's glow spreads a thin bright strip
## far less than UnrealBloom (the strip itself looks the same, its halo was missing). Measured
## against v5 shots of a checkpoint gate 25 m ahead (tests/visual/world_preview.gd): 2.2 matches
## the halo at dusk, 1.4 at night; the daytime start gate looks the same with 2.2.
const STRIP_GLOW := {"night": 1.4}
const STRIP_GLOW_DEFAULT := 2.2

# Barrier cross-section: [outward offset from the road edge, height]; part 0 = concrete,
# 1 = coloured panel, 2 = top cap (per profile segment)
const BARRIER_PROFILE := [
	Vector2(0.0, 0.0), Vector2(0.05, 0.26), Vector2(0.12, 0.32), Vector2(0.2, 0.96), Vector2(0.24, 1.05),
	Vector2(0.3, BARRIER_H), Vector2(0.58, BARRIER_H), Vector2(BARRIER_W, 0.0),
]
const BARRIER_PART := [0, 0, 1, 0, 2, 2, 0]

const WHITE := Color(1, 1, 1)
## Barriers of tracks with this many triangles or more are split into CHUNK m cells
## (only shadow casters gain: the main camera sees most of the track anyway).
const CHUNK_TRIS := 30000
const CHUNK := 500.0

## Build times (ms) and sizes, like the JS group.userData.stats.
var stats: Dictionary = {}
var ctx: TrackCtx
var theme: Dictionary
var theme_name := ""
var terrain: Terrain
## (v6.27) open edges: the cones (sim/cones.gd), their MultiMesh, rest transforms and the ones flying
var cones: Cones = null
var cone_mmi: MultiMeshInstance3D = null
var cone_rest: Array[Transform3D] = []
var _flying: Array[Dictionary] = []
var _cone_loc := Collision.Loc.new()
var _cone_down := PackedByteArray()
## (v8.2) called with every car near the ground each step, touch(): func(pos: Vector3, vel: Vector3) (things that give way)
var touchers: Array[Callable] = []
## (v8.2) called by reset_cones(): func() (what had given way stands again)
var resetters: Array[Callable] = []
## checkpoint gate light materials, by checkpoint index
var cp_materials: Array[StandardMaterial3D] = []
## instanced scenery thinned by the quality level: {node: MultiMeshInstance3D, full: int, kind: "scenery" | "tuft"}
var detail_nodes: Array[Dictionary] = []
## real lights under the lamps (high quality), and the additive pools that stand in for them
var lamp_lights: Array[Light3D] = []
var lamp_pool: GeometryInstance3D = null
## the terrain chunks (they cast shadows on high only: hills and banks in a low sun)
var terrain_nodes: Array[MeshInstance3D] = []


static func build(track: BuiltTrack) -> TrackMesh:
	var t0 := Time.get_ticks_usec()
	var node := TrackMesh.new()
	node.name = "Track"
	node.theme = Themes.get_theme(track.theme)
	node.theme_name = track.theme if Themes.THEMES.has(track.theme) else "meadow"
	node.ctx = TrackCtx.analyse(track, node.theme)
	var c := node.ctx
	var t1 := Time.get_ticks_usec()
	var site := Site.of(track)
	if site != null:
		# (v8.0) a real place: the realistic world, layer by layer
		RealTrack.build(node, site, c)
		node.stats["build_ms"] = (Time.get_ticks_usec() - t0) / 1000
		return node
	node.terrain = Terrain.new()
	node.terrain.build(c)
	c.terrain = node.terrain
	node._add_terrain()
	var t2 := Time.get_ticks_usec()

	var lap := {}
	var tl := Time.get_ticks_usec()
	node._add(node._build_road(), "road")
	lap["road"] = (Time.get_ticks_usec() - tl) / 1000
	tl = Time.get_ticks_usec()
	node._add(node._build_lines(), "lines")
	lap["lines"] = (Time.get_ticks_usec() - tl) / 1000
	tl = Time.get_ticks_usec()
	node._build_curbs()
	lap["curbs"] = (Time.get_ticks_usec() - tl) / 1000
	tl = Time.get_ticks_usec()
	if track.open_edges:
		# (v6.27) no barriers: the run-off beside the road, and cones on its edges
		node._build_runoff()
		node._build_cones()
	else:
		node._build_barriers()
	lap["barriers"] = (Time.get_ticks_usec() - tl) / 1000
	tl = Time.get_ticks_usec()
	if not track.open_edges:
		node._build_embankments()
	lap["embank"] = (Time.get_ticks_usec() - tl) / 1000
	tl = Time.get_ticks_usec()
	node._build_start_lines()
	node._build_gates()
	lap["gates"] = (Time.get_ticks_usec() - tl) / 1000
	var t3 := Time.get_ticks_usec()
	Scenery.add_props(node, c)
	var t4 := Time.get_ticks_usec()
	Scenery.add_scenery(node, c)
	Scenery.add_set_pieces(node, c)
	var t5 := Time.get_ticks_usec()
	node.stats = {
		"build_ms": (t5 - t0) / 1000,
		"analyse_ms": (t1 - t0) / 1000,
		"terrain_ms": (t2 - t1) / 1000,
		"track_ms": (t3 - t2) / 1000,
		"props_ms": (t4 - t3) / 1000,
		"scenery_ms": (t5 - t4) / 1000,
		"terrain_verts": node.terrain.vertex_count,
		"scenery_instances": c.scenery_count,
		"lap": lap,
	}
	return node


## Colour a checkpoint gate: "next" (cyan), "passed" (green) or "idle".
func set_checkpoint_state(k: int, state: String) -> void:
	if k < 0 or k >= cp_materials.size() or cp_materials[k] == null:
		return
	var s: Dictionary = GATE_STATE.get(state, GATE_STATE["idle"])
	_strip_style(cp_materials[k], s)


## Thin the scenery, drop the grass and the scenery shadows, switch the lamp lights for the quality.
func apply_quality(q: Dictionary) -> void:
	RealTrack.apply_quality(self, q)
	for d in detail_nodes:
		var mmi: MultiMeshInstance3D = d["node"]
		if d["kind"] == "tuft":
			mmi.visible = q["tufts"]
		else:
			mmi.multimesh.visible_instance_count = maxi(1, roundi(int(d["full"]) * float(q["scenery"])))
			mmi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q["scenery_shadows"]
				else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var lights: bool = q.get("lamp_lights", false)
	for l in lamp_lights:
		l.visible = lights
	var ts: bool = q.get("terrain_shadows", false)
	for n in terrain_nodes:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# =============================================================================
# helpers
# =============================================================================

## Adds a mesh made from `g` with material `mat` as a child; returns the MeshInstance3D.
func _add_geo(g: Geo, mat: Material, node_name: String, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = g.to_mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _add(n: Node3D, node_name: String) -> void:
	if n == null:
		return
	n.name = node_name
	add_child(n)


static func std_mat(color: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Vertex-coloured material (colours from Geo are sRGB in the mesh).
static func vc_mat(rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := std_mat(Color.WHITE, rough, metal)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	return m


## Dissolves the surface (screen-door dither) where it comes within a few metres
## of the camera, so a gate beam or lamp post the chase camera passes through
## never blacks out the view (trackMesh.js fadeNearCamera).
static func fade_near_camera(m: BaseMaterial3D, near := 1.2, far := 4.5) -> BaseMaterial3D:
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = near
	m.distance_fade_max_distance = far
	return m


## Road paint material (world/shaders/road_paint.gdshader).
static func paint_mat(rough: float, tex: Texture2D = null, pull := 0.0006) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT_SHADER
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("pull", pull)
	if tex != null:
		m.set_shader_parameter("albedo_tex", tex)
	return m


func _strip_style(m: StandardMaterial3D, s: Dictionary) -> void:
	var c := Themes.col(s["color"])
	m.albedo_color = c
	m.emission = c
	m.emission_energy_multiplier = (float(s["glow"]) * (1.25 if theme.get("lamps", false) else 1.0)
		* float(STRIP_GLOW.get(theme_name, STRIP_GLOW_DEFAULT)))


func _strip_material(s: Dictionary) -> StandardMaterial3D:
	var m := std_mat(Color.WHITE, 0.35)
	m.emission_enabled = true
	_strip_style(m, s)
	fade_near_camera(m)
	return m


# =============================================================================
# Terrain (chunks of the grid built by track_terrain.gd)
# =============================================================================

func _add_terrain() -> void:
	var t := terrain
	var src: Array = t.arrays
	var pos: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var col: PackedColorArray = src[Mesh.ARRAY_COLOR]
	# 3 x 3 chunks of the vertex grid (sharing their border rows), as the JS splitMesh(cell = size / 3)
	var NX := t.NX
	var NZ := t.NZ
	var cuts_x := [0, (NX - 1) / 3, 2 * (NX - 1) / 3, NX - 1]
	var cuts_z := [0, (NZ - 1) / 3, 2 * (NZ - 1) / 3, NZ - 1]
	for cz in 3:
		for cx in 3:
			var i0: int = cuts_x[cx]
			var i1: int = cuts_x[cx + 1]
			var k0: int = cuts_z[cz]
			var k1: int = cuts_z[cz + 1]
			var w := i1 - i0 + 1
			var h := k1 - k0 + 1
			var p2 := PackedVector3Array()
			var n2 := PackedVector3Array()
			var u2 := PackedVector2Array()
			var c2 := PackedColorArray()
			for k in range(k0, k1 + 1):
				var a := k * NX + i0
				p2.append_array(pos.slice(a, a + w))
				n2.append_array(nor.slice(a, a + w))
				u2.append_array(uv.slice(a, a + w))
				c2.append_array(col.slice(a, a + w))
			var idx := PackedInt32Array()
			idx.resize((w - 1) * (h - 1) * 6)
			var p := 0
			for k in h - 1:
				for i in w - 1:
					var a := k * w + i
					idx[p] = a
					idx[p + 1] = a + 1
					idx[p + 2] = a + w
					idx[p + 3] = a + 1
					idx[p + 4] = a + w + 1
					idx[p + 5] = a + w
					p += 6
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = p2
			arr[Mesh.ARRAY_NORMAL] = n2
			arr[Mesh.ARRAY_TEX_UV] = u2
			arr[Mesh.ARRAY_COLOR] = c2
			arr[Mesh.ARRAY_INDEX] = idx
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			m.surface_set_material(0, t.material)
			var mi := MeshInstance3D.new()
			mi.name = "terrain-%d" % (cz * 3 + cx)
			mi.mesh = m
			# the terrain casts shadows on high (hills and road-side banks in a low sun), see apply_quality
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			terrain_nodes.append(mi)
	t.arrays = []  # free the big source arrays
	add_child(t.far_plane)
	if t.water != null:
		add_child(t.water)


# =============================================================================
# Road, lines, curbs, start line
# =============================================================================

func _build_road() -> MeshInstance3D:
	var c := ctx
	var t := c.track
	# Lateral columns (fraction of half width) and their wear tint.
	var cols := [1.0, 0.78, 0.45, 0.0, -0.45, -0.78, -1.0]
	var wear := [1.06, 0.98, 0.84, 0.93, 0.84, 0.98, 1.06]
	var C := cols.size()
	var rows := c.segs + 1
	var g := Geo.new()
	var tan := PackedFloat32Array()
	# the tint goes up to ~1.12, over what 8-bit vertex colours hold: scaled down here, up in the material
	var K := 1.13
	# dirt and snow (v6.3): their blend weights ride in the green and blue of the vertex colour;
	# v6.10: CUSTOM0 = (lateral fraction, half width, the wide weights of surfaces 1 and 2);
	# v6.23: "1 and 2" are the track's two slots (Surfaces.slots(): any two surfaces of the table)
	var loose := t.has_surfaces()
	var S := t.surf_n
	var slots := Surfaces.slots(t)
	var s1 := slots[0]
	var s2 := slots[1]
	var wide := wide_weights() if loose else PackedFloat32Array()
	var custom := PackedFloat32Array()
	for k in rows:
		var i := c.wrap(k)
		var s := k * t.seg_len
		var patch := 0.94 + 0.12 * VNoise.fbm(s * 0.02, 3.7, 2, c.seed + 21)
		var w1 := t.surf_w[i * S + s1] if loose and s1 >= 0 else 0.0
		var w2 := t.surf_w[i * S + s2] if loose and s2 >= 0 else 0.0
		for cc in C:
			var lat: float = cols[cc] * t.hw[i]
			var tint: float = wear[cc] * patch / K
			g.vert(Vector3(t.px[i] + t.nx[i] * lat, c.surf_y(i, lat), t.pz[i] + t.nz[i] * lat), Vector3.UP,
				Vector2(lat / 7.0, s / 7.0), Color(tint, w1, w2) if loose else Color(tint, tint, tint))
			tan.append_array([t.nx[i], 0.0, t.nz[i], -1.0])
			if loose:
				custom.append_array([cols[cc], t.hw[i], wide[i * S + s1] if s1 >= 0 else 0.0, wide[i * S + s2] if s2 >= 0 else 0.0])
	for k in c.segs:
		for cc in C - 1:
			var a := k * C + cc
			var b := a + 1
			var d := a + C
			var e := d + 1
			g.tri(a, b, d)
			g.tri(b, e, d)
	g.compute_normals()
	var arr := g.to_arrays()
	arr[Mesh.ARRAY_TANGENT] = tan
	var tex := Tex.asphalt()
	if loose:
		arr[Mesh.ARRAY_CUSTOM0] = custom
		return _road_node(arr, _surface_mat(tex, K, slots), Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mat := std_mat(Color(K, K, K).linear_to_srgb(), 1.0)
	mat.albedo_texture = tex["map"]
	mat.roughness_texture = tex["rough"]
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_texture = tex["normal"]
	mat.normal_scale = 0.55
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	return _road_node(arr, mat)


func _road_node(arr: Array, mat: Material, flags := 0) -> MeshInstance3D:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	m.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The road material of a track that is not all asphalt: asphalt as the plain road's material
## draws it, blended with the surfaces in the track's two slots (road_surface.gdshader;
## Surfaces.slots(): dirt and packed snow on the older tracks).
static func _surface_mat(tex: Dictionary, K: float, slots: PackedInt32Array = PackedInt32Array([1, 2])) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SURFACE_SHADER
	var lt := Tex.loose()
	m.set_shader_parameter("asphalt_map", tex["map"])
	m.set_shader_parameter("asphalt_rough", tex["rough"])
	m.set_shader_parameter("asphalt_normal", tex["normal"])
	m.set_shader_parameter("loose_map", lt["map"])
	m.set_shader_parameter("tint_scale", K)
	m.set_shader_parameter("asphalt_normal_scale", 0.55)
	for k in 2:
		# (an empty slot keeps the look of the table's entry, with weight 0 everywhere)
		var d: Dictionary = Surfaces.def(slots[k] if slots[k] >= 0 else k + 1)
		var st: Dictionary = Tex.surface(String(d.get("tex", "loose")))
		var style: Array = d.get("style", [0.0, 0.0, 0.0, 0.0])
		var slot := k + 1
		m.set_shader_parameter("color_%d" % slot, Color.html(d.road))
		m.set_shader_parameter("rough_%d" % slot, float(d.rough))
		m.set_shader_parameter("normal_%d" % slot, float(d.bumps))
		m.set_shader_parameter("kind_%d" % slot, float(maxi(0, Surfaces.LOOKS.find(String(d.get("look", "earth"))))))
		m.set_shader_parameter("style_%d" % slot, Vector4(style[0], style[1], style[2], style[3]))
		m.set_shader_parameter("tex_%d" % slot, st["map"])
		m.set_shader_parameter("texn_%d" % slot, st["normal"])
	return m


## Samples each side the look of a change of surface spreads over (v6.10): 10 (about ±20 m),
## where the physics blends over ±Surfaces.BLEND (about ±5 m).
const WIDE := 10
var _wide := PackedFloat32Array()


## The surface weights for the look (v6.10): per sample and surface (count × surf_n, like
## BuiltTrack.surf_w), each surface's share of the samples within ±WIDE, weighted by a
## triangle (nearer samples count more): 1 well inside a stretch, 0 well away from it, 0.5 at
## the border, spread over about 40 m. Made once a track.
func wide_weights() -> PackedFloat32Array:
	var t := ctx.track
	if not _wide.is_empty() or not t.has_surfaces():
		return _wide
	var S := t.surf_n
	var n := t.count
	_wide.resize(n * S)
	var total := float((WIDE + 1) * (WIDE + 1))
	for i in n:
		for k in range(-WIDE, WIDE + 1):
			var j := t.wrap(i + k)
			_wide[i * S + t.surface[j]] += (WIDE + 1 - absi(k)) / total
	return _wide


## True when paint (lines, curbs) belongs on the road between samples i and j: both on a
## surface that has it (asphalt; not dirt or snow).
func _painted(i: int, j: int) -> bool:
	var t := ctx.track
	if t.surface.is_empty():
		return true
	return bool(Surfaces.def(t.surface[i]).lines) and bool(Surfaces.def(t.surface[j]).lines)


## Painted edge lines, dashed centre line and the start grid boxes.
func _build_lines() -> MeshInstance3D:
	var c := ctx
	var t := c.track
	var g := Geo.new()
	var white := Themes.lin(0xe8e8e2)
	var lift := 0.012
	for k in c.segs:
		var i := c.wrap(k)
		var j := c.wrap(k + 1)
		if not _painted(i, j):
			continue
		if not c.corner[i] or not c.corner[j]:
			for s: float in [1.0, -1.0]:
				_strip(g, i, j, s * (t.hw[i] - 0.38), s * (t.hw[i] - 0.62), s * (t.hw[j] - 0.38), s * (t.hw[j] - 0.62), lift, white)
		if int(floorf(k * t.seg_len / 4.0)) % 3 == 0:
			_strip(g, i, j, 0.12, -0.12, 0.12, -0.12, lift, white)
	# Start grid: the player's box at the start sample, staggered boxes behind the line.
	_grid_box(g, t.start_idx, 0.0, lift, white)
	if t.closed:
		for k in 4:
			_grid_box(g, t.count - 8 - k * 5, (-1.0 if k % 2 else 1.0) * minf(4.0, t.hw[0] * 0.45), lift, white)
	var mi := MeshInstance3D.new()
	mi.mesh = g.to_mesh(paint_mat(0.62))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _strip(g: Geo, i: int, j: int, la: float, lb: float, laj: float, lbj: float, lift: float, color: Color) -> void:
	g.flat_quad(ctx.P(i, la, lift), ctx.P(j, laj, lift), ctx.P(j, lbj, lift), ctx.P(i, lb, lift), color)


## Point at fractional sample fi, lat metres left, lift above the road.
func _at(fi: float, lat: float, lift: float) -> Vector3:
	var c := ctx
	var t := c.track
	var i0 := int(floorf(fi))
	var f := fi - i0
	var a := c.wrap(i0)
	var b := c.wrap(i0 + 1)
	var ux := t.nx[a] + (t.nx[b] - t.nx[a]) * f
	var uz := t.nz[a] + (t.nz[b] - t.nz[a]) * f
	var y := c.surf_y(a, lat) + (c.surf_y(b, lat) - c.surf_y(a, lat)) * f
	return Vector3(t.px[a] + (t.px[b] - t.px[a]) * f + ux * lat, y + lift, t.pz[a] + (t.pz[b] - t.pz[a]) * f + uz * lat)


func _grid_box(g: Geo, i: int, lat: float, lift: float, white: Color) -> void:
	var sl := ctx.track.seg_len
	var w := 1.45
	var th := 0.16
	var df := 2.7 / sl
	var dt := th / sl
	var rect := func(f0: float, f1: float, l0: float, l1: float) -> void:
		g.flat_quad(_at(i + f0, l0, lift), _at(i + f1, l0, lift), _at(i + f1, l1, lift), _at(i + f0, l1, lift), white)
	rect.call(-df, df, lat + w, lat + w - th)
	rect.call(-df, df, lat - w + th, lat - w)
	rect.call(-df, -df + dt, lat + w - th, lat - w + th)
	rect.call(df - dt * 2.5, df, lat + w - th, lat - w + th)


## Raised red/white curbs on both edges of every corner.
func _build_curbs() -> void:
	var c := ctx
	var t := c.track
	var g := Geo.new()
	var red := Themes.lin(0xd8322b)
	var white := Themes.lin(0xf2f2f2)
	var H := 0.075
	var W := 1.5
	var ramp := 0.35
	var n := 0
	for k in c.segs:
		var i := c.wrap(k)
		var j := c.wrap(k + 1)
		if not c.corner[i] or not c.corner[j] or not _painted(i, j):
			continue
		var hi := H * _taper(i)
		var hj := H * _taper(j)
		for half in 2:
			var f0 := half * 0.5
			var f1 := f0 + 0.5
			var h0 := hi + (hj - hi) * f0
			var h1 := hi + (hj - hi) * f1
			var color := red if (k * 2 + half) % 2 else white
			for s: float in [1.0, -1.0]:
				var w0 := t.hw[i] + (t.hw[j] - t.hw[i]) * f0
				var w1 := t.hw[i] + (t.hw[j] - t.hw[i]) * f1
				var in_a := s * (w0 - W)
				var in_b := s * (w1 - W)
				var top_a := s * (w0 - W + ramp)
				var top_b := s * (w1 - W + ramp)
				var out_a := s * (w0 - 0.01)
				var out_b := s * (w1 - 0.01)
				# ramp up from the road, then the flat top to the barrier
				g.flat_quad(_pt(i, f0, in_a, 0.004), _pt(i, f1, in_b, 0.004), _pt(i, f1, top_b, h1), _pt(i, f0, top_a, h0), color)
				g.flat_quad(_pt(i, f0, top_a, h0), _pt(i, f1, top_b, h1), _pt(i, f1, out_b, h1), _pt(i, f0, out_a, h0), color)
				n += 1
	if n == 0:
		return
	_add_geo(g, paint_mat(0.5, null, 0.0003), "curbs")


## Curbs ramp up over the first and last few samples of a corner.
func _taper(i: int) -> float:
	for d in range(1, 4):
		if not ctx.corner[ctx.wrap(i - d)] or not ctx.corner[ctx.wrap(i + d)]:
			return d / 4.0
	return 1.0


## Point between sample i (f = 0) and its successor (f = 1).
func _pt(i: int, f: float, lat: float, dy: float) -> Vector3:
	var c := ctx
	var t := c.track
	var j := c.wrap(i + 1)
	var x := t.px[i] + (t.px[j] - t.px[i]) * f
	var z := t.pz[i] + (t.pz[j] - t.pz[i]) * f
	var ux := t.nx[i] + (t.nx[j] - t.nx[i]) * f
	var uz := t.nz[i] + (t.nz[j] - t.nz[i]) * f
	var y := c.surf_y(i, lat) + (c.surf_y(j, lat) - c.surf_y(i, lat)) * f
	return Vector3(x + ux * lat, y + dy, z + uz * lat)


## Checkered start (and finish) lines across the road.
func _build_start_lines() -> void:
	var c := ctx
	var t := c.track
	var g := Geo.new()
	var line := func(i: int) -> void:
		var a := c.wrap(i - 1)
		var b := c.wrap(i + 1)
		var v1 := 2.0 * t.seg_len / 1.6
		g.quad_uv(c.P(a, t.hw[a], 0.02), c.P(b, t.hw[b], 0.02), c.P(b, -t.hw[b], 0.02), c.P(a, -t.hw[a], 0.02),
			Vector2((t.hw[a] + 40.0) / 1.6, 0.0), Vector2((t.hw[b] + 40.0) / 1.6, v1),
			Vector2((-t.hw[b] + 40.0) / 1.6, v1), Vector2((-t.hw[a] + 40.0) / 1.6, 0.0), WHITE, Vector3.UP)
	if t.closed:
		line.call(0)
	else:
		line.call(t.start_line)
		line.call(t.finish_idx)
	_add_geo(g, paint_mat(0.6, Tex.checker(), 0.0009), "start-line")


# =============================================================================
# Barriers and embankments
# =============================================================================

func _build_barriers() -> void:
	var c := ctx
	var t := c.track
	var concrete := Themes.lin(0xb9bbbd)
	var cap := Themes.lin(0xd9dadb)
	var accent: Array = theme["accent"]
	var panel_a := Themes.lin(accent[0])
	var panel_b := Themes.lin(accent[1])
	var nP := BARRIER_PROFILE.size() - 1
	# 2D normals of each profile segment (outward, up)
	var pn: Array[Vector2] = []
	for p in nP:
		var d: Vector2 = BARRIER_PROFILE[p + 1] - BARRIER_PROFILE[p]
		pn.append(Vector2(-d.y, d.x) / d.length())
	# chunks (long tracks): one Geo per CHUNK m cell of the segment's position
	var chunked := 28 * c.segs >= CHUNK_TRIS
	var geos: Dictionary = {}
	var glow := theme.get("glow", false) as bool
	var loose := t.has_surfaces()
	var stripes: Dictionary = {}
	for s: float in [1.0, -1.0]:
		for k in c.segs:
			var i := c.wrap(k)
			var j := c.wrap(k + 1)
			var key := Vector2i(floori(t.px[i] / CHUNK), floori(t.pz[i] / CHUNK)) if chunked else Vector2i.ZERO
			if not geos.has(key):
				geos[key] = Geo.new()
			var g: Geo = geos[key]
			var panel := panel_a if (k / 5) % 2 else panel_b
			var u0 := k * t.seg_len / 3.0
			var u1 := (k + 1) * t.seg_len / 3.0
			var dust_i := _barrier_dust(i)
			var dust_j := _barrier_dust(j)
			var oix := t.nx[i] * s
			var oiz := t.nz[i] * s
			var ojx := t.nx[j] * s
			var ojz := t.nz[j] * s
			var ei := Vector3(t.px[i] + oix * t.hw[i], c.edge_y(i, s), t.pz[i] + oiz * t.hw[i])
			var ej := Vector3(t.px[j] + ojx * t.hw[j], c.edge_y(j, s), t.pz[j] + ojz * t.hw[j])
			for p in nP:
				var pa: Vector2 = BARRIER_PROFILE[p]
				var pb: Vector2 = BARRIER_PROFILE[p + 1]
				var nO := pn[p].x
				var nY := pn[p].y
				var part: int = BARRIER_PART[p]
				var color := panel if part == 1 else (cap if part == 2 else concrete)
				var ni := Vector3(oix * nO, nY, oiz * nO)
				var nj := Vector3(ojx * nO, nY, ojz * nO)
				var v0 := g.vert(ei + Vector3(oix * pa.x, pa.y, oiz * pa.x), ni, Vector2(u0, pa.y / 3.0), _grimed(color, dust_i, loose))
				var v1 := g.vert(ej + Vector3(ojx * pa.x, pa.y, ojz * pa.x), nj, Vector2(u1, pa.y / 3.0), _grimed(color, dust_j, loose))
				var v2 := g.vert(ej + Vector3(ojx * pb.x, pb.y, ojz * pb.x), nj, Vector2(u1, pb.y / 3.0), _grimed(color, dust_j, loose))
				var v3 := g.vert(ei + Vector3(oix * pb.x, pb.y, oiz * pb.x), ni, Vector2(u0, pb.y / 3.0), _grimed(color, dust_i, loose))
				# counter-clockwise around the outward profile normal
				if s > 0.0:
					g.quad(v0, v1, v2, v3)
				else:
					g.quad(v0, v3, v2, v1)
			if glow:
				if not stripes.has(key):
					stripes[key] = Geo.new()
				_glow_stripe(stripes[key], i, j, s)
	# Sprint tracks: a barrier across each end of the road.
	if not t.closed:
		var g0: Geo = geos.values()[0]
		for e: Vector2i in [Vector2i(0, -1), Vector2i(t.count - 1, 1)]:
			var i := e.x
			var dir := float(e.y)
			var key := Vector2i(floori(t.px[i] / CHUNK), floori(t.pz[i] / CHUNK)) if chunked else Vector2i.ZERO
			var g: Geo = geos.get(key, g0)
			var ox := t.tx[i] * dir
			var oz := t.tz[i] * dir
			var steps := 8
			for q in steps:
				var la := -t.hw[i] - BARRIER_W + (2.0 * (t.hw[i] + BARRIER_W)) * q / steps
				var lb := -t.hw[i] - BARRIER_W + (2.0 * (t.hw[i] + BARRIER_W)) * (q + 1) / steps
				var ya := c.surf_y(i, clampf(la, -t.hw[i], t.hw[i]))
				var yb := c.surf_y(i, clampf(lb, -t.hw[i], t.hw[i]))
				for p in nP:
					var p0: Vector2 = BARRIER_PROFILE[p]
					var p1: Vector2 = BARRIER_PROFILE[p + 1]
					var part: int = BARRIER_PART[p]
					var color := panel_b if part == 1 else (cap if part == 2 else concrete)
					var n := Vector3(ox * pn[p].x, pn[p].y, oz * pn[p].x)
					var at := func(lat: float, yy: float, o: float, y: float) -> Vector3:
						return Vector3(t.px[i] + t.nx[i] * lat + ox * o, yy + y, t.pz[i] + t.nz[i] * lat + oz * o)
					g.sweep_quad(at.call(la, ya, p0.x, p0.y), at.call(lb, yb, p0.x, p0.y), at.call(lb, yb, p1.x, p1.y),
						at.call(la, ya, p1.x, p1.y), n, n, _grimed(color, _barrier_dust(i), loose),
						Vector2(la / 3.0, p0.y / 3.0), Vector2(lb / 3.0, p0.y / 3.0), Vector2(lb / 3.0, p1.y / 3.0), Vector2(la / 3.0, p1.y / 3.0))
	var mat: Material = _grime_mat() if loose else vc_mat(0.82)
	if not loose:
		(mat as StandardMaterial3D).albedo_texture = Tex.detail()
	var n := 0
	for key: Vector2i in geos:
		_add_geo(geos[key], mat, "barriers-%d" % n, true)
		n += 1
	if glow:
		# Night: an emissive stripe along the coloured panel of every barrier, for the glow to pick up.
		var sm := std_mat(Themes.col(0x06242e), 0.4)
		sm.emission_enabled = true
		sm.emission = Themes.col(accent[0])
		sm.emission_energy_multiplier = 1.4
		n = 0
		for key: Vector2i in stripes:
			_add_geo(stripes[key], sm, "glow-stripes-%d" % n)
			n += 1


## What the road's surface does to the barrier at sample i: Vector2(dust, snow) weights (0..1)
## from the surfaces whose "dust" is "dust" or "snow" (v6.10: the wide weights, so the grime
## fades in and out over about ±20 m).
func _barrier_dust(i: int) -> Vector2:
	var t := ctx.track
	if t.surf_w.is_empty():
		return Vector2.ZERO
	var w := wide_weights()
	var out := Vector2.ZERO
	for s in t.surf_n:
		var kind: String = Surfaces.def(s).dust
		if kind == "dust":
			out.x += w[i * t.surf_n + s]
		elif kind == "snow":
			out.y += w[i * t.surf_n + s]
	return out


## A barrier vertex colour: on a track with dirt or snow (v6.10) the plain colour with what the
## road throws at it in the alpha for barrier_grime.gdshader (0.5 nothing, 1 dirt, 0 snow); on
## an all-asphalt track the plain colour.
static func _grimed(col: Color, d: Vector2, loose: bool) -> Color:
	if not loose:
		return col
	return Color(col.r, col.g, col.b, clampf(0.5 + 0.5 * (d.x - d.y), 0.0, 1.0))


## The barriers' material on a track with dirt or snow (v6.10, world/shaders/barrier_grime.gdshader).
static func _grime_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRIME_SHADER
	m.set_shader_parameter("detail", Tex.detail())
	m.set_shader_parameter("noise", Tex.loose()["map"])
	m.set_shader_parameter("roughness", 0.82)
	return m


func _glow_stripe(g: Geo, i: int, j: int, s: float) -> void:
	var t := ctx.track
	var y0 := 0.5
	var y1 := 0.66
	# just in front of the sloping panel face (BARRIER_PROFILE points 2-3)
	var at := func(n: int, y: float) -> Vector3:
		var o := t.hw[n] + 0.12 + (y - 0.32) * 0.08 / 0.64 - 0.015
		return Vector3(t.px[n] + t.nx[n] * s * o, ctx.edge_y(n, s) + y, t.pz[n] + t.nz[n] * s * o)
	g.quad_uv(at.call(i, y0), at.call(j, y0), at.call(j, y1), at.call(i, y1), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0),
		WHITE, Vector3(-t.nx[i] * s, 0.0, -t.nz[i] * s))


## Earth slopes from the outside of the barriers down into the terrain.
# =============================================================================
# (v6.27) Open edges: the run-off and the cones
# =============================================================================

## The ground beside an open-edged road, exactly where the car physics has it (Collision.locate:
## down the slope from the road edge to side_y, then flat out to the end of the run-off), then a
## short bank down to the terrain.
func _build_runoff() -> void:
	var c := ctx
	var t := c.track
	var rows := c.segs + 1
	var g := Geo.new()
	var gc: Dictionary = theme["ground"]
	# the run-off is the track's loose ground (t.verge, what the physics drives on there): the grass
	# tinted well over to that surface's colour, so it reads as a gravel trap
	var loose := Color(String(Surfaces.def(t.verge).road)).srgb_to_linear()
	var verge := (Themes.lin(gc["a"]) * 0.85).lerp(loose, 0.5)
	var earth := Themes.lin(gc["dirt"])
	verge.a = 1.0
	earth.a = 1.0
	var steps := [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
	var per := steps.size() + 2
	for s: float in [1.0, -1.0]:
		var start := g.count()
		for k in rows:
			var i := c.wrap(k)
			var eY := c.edge_y(i, s)
			var gy: float = t.side_y[i]
			var drop := eY - gy
			var w := clampf(Collision.OFF_SLOPE + Collision.OFF_SLOPE_K * maxf(drop, 0.0), Collision.OFF_SLOPE, Collision.OFF_SLOPE_MAX)
			var ro: float = t.runoff[i * 2 + (0 if s > 0.0 else 1)]
			var far := maxf(ro + 1.0, w + 0.5)
			for f: float in steps:
				var e: float = f * minf(w, far)
				var q := _side(i, s, t.hw[i] + e)
				var y := eY + (gy - eY) * Collision.off_slope(drop, e)
				g.vert(Vector3(q.x, y - 0.015, q.y), Vector3.UP, q / 7.0, verge)
			var q1 := _side(i, s, t.hw[i] + far)
			g.vert(Vector3(q1.x, gy - 0.015, q1.y), Vector3.UP, q1 / 7.0, verge.lerp(earth, 0.35))
			# a short bank down below the terrain (which may lie lower: its cells are coarse)
			var q2 := _side(i, s, t.hw[i] + far + 2.0)
			var toe := minf(terrain.height_at(q2.x, q2.y) - 0.6, gy - 0.4)
			g.vert(Vector3(q2.x, toe, q2.y), Vector3.UP, q2 / 7.0, earth)
		for k in rows - 1:
			var a := start + k * per
			var cc := a + per
			for m in per - 1:
				if s > 0.0:
					g.quad(a + m, cc + m, cc + m + 1, a + m + 1)
				else:
					g.quad(a + m, a + m + 1, cc + m + 1, cc + m)
	g.compute_normals()
	_add_geo(g, terrain.material, "runoff")


## The cones along both edges (sim/cones.gd), one MultiMesh; knock_cone() throws one aside.
func _build_cones() -> void:
	cones = Cones.new(ctx.track)
	var n := cones.count()
	if n == 0:
		return
	var orange := Themes.lin(0xff6a13)
	var white := Themes.lin(0xf4f4f0)
	var base := Themes.lin(0x26262a)
	var geo := Geo.new()
	geo.add_geometry(Geo.box(0.42, 0.04, 0.42).translate(0, 0.02, 0).paint_solid(base))
	geo.add_geometry(Geo.cylinder(0.035, 0.1, 0.24, 12).translate(0, 0.62, 0).paint_solid(orange))
	geo.add_geometry(Geo.cylinder(0.1, 0.13, 0.16, 12).translate(0, 0.42, 0).paint_solid(white))
	geo.add_geometry(Geo.cylinder(0.13, 0.17, 0.3, 12).translate(0, 0.19, 0).paint_solid(orange))
	var mat := vc_mat(0.55)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = geo.to_mesh(mat)
	mm.instance_count = n
	cone_rest.resize(n)
	_cone_down.resize(n)
	_cone_down.fill(0)
	var t := ctx.track
	for k in n:
		var i: int = cones.sample[k]
		var xf := Transform3D(Basis(Vector3.UP, atan2(t.tx[i], t.tz[i])), Vector3(cones.x[k], cones.y[k], cones.z[k]))
		cone_rest[k] = xf
		mm.set_instance_transform(k, xf)
	cone_mmi = MultiMeshInstance3D.new()
	cone_mmi.name = "cones"
	cone_mmi.multimesh = mm
	cone_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone_mmi)


## (v8.2) A car is at `pos` (its middle, on the ground) moving at `vel` (m/s): the bushes, signs and fences of the land
## that give way listen here (add a Callable to `touchers`). Never changes the simulation.
func touch(pos: Vector3, vel: Vector3) -> void:
	for f in touchers:
		f.call(pos, vel)


## (v6.27) Throw cone k aside: it flies off the way the car (vx, vz m/s) pushed it, tumbling, and
## comes to rest on its side. A cone that is down already stays where it is.
func knock_cone(k: int, vx: float, vz: float) -> void:
	if cone_mmi == null or k < 0 or k >= cone_rest.size() or _cone_down[k] != 0:
		return
	_cone_down[k] = 1
	var v := Vector2(vx, vz)
	var sp := v.length()
	var out := Vector2(cones.side[k] * ctx.track.nx[cones.sample[k]], cones.side[k] * ctx.track.nz[cones.sample[k]])
	var dir := (v * 0.7 + out * 3.0) if sp > 0.5 else out * 3.0
	var fly := {"k": k, "p": cone_rest[k].origin, "v": Vector3(dir.x, 2.0 + sp * 0.12, dir.y),
		"axis": Vector3(dir.y, 0.0, -dir.x).normalized() if dir.length() > 0.01 else Vector3.RIGHT,
		"a": 0.0, "w": 6.0 + sp * 0.4, "i": cones.sample[k], "yaw": cone_rest[k].basis}
	_flying.append(fly)
	set_process(true)


## Every cone standing again (a restart).
func reset_cones() -> void:
	for f in resetters:
		f.call()
	_flying.clear()
	_cone_down.fill(0)
	if cone_mmi == null:
		return
	for k in cone_rest.size():
		cone_mmi.multimesh.set_instance_transform(k, cone_rest[k])


func _process(dt: float) -> void:
	if _flying.is_empty():
		set_process(false)
		return
	var mm := cone_mmi.multimesh
	var keep: Array[Dictionary] = []
	for f: Dictionary in _flying:
		var v: Vector3 = f.v
		var p: Vector3 = f.p + v * dt
		v.y -= 9.81 * dt
		var a: float = f.a + float(f.w) * dt
		var landed := false
		# the ground under it, as the physics has it (road, run-off slope, flat run-off)
		var loc := Collision.locate_near(ctx.track, p.x, p.z, int(f.i), _cone_loc)
		f.i = loc.idx
		var fl: float = loc.ground_y
		if p.y <= fl and v.y < 0.0:
			p.y = fl
			if v.y < -2.0:
				v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
				f.w = float(f.w) * 0.5
			else:
				landed = true
		f.v = v
		f.p = p
		f.a = a
		var b: Basis = Basis(f.axis, a) * (f.yaw as Basis)
		if landed:
			# on its side, lying where it came down
			b = Basis(f.axis, PI / 2.0) * (f.yaw as Basis)
			p.y = fl + 0.14
		mm.set_instance_transform(int(f.k), Transform3D(b, p))
		if not landed:
			keep.append(f)
	_flying = keep


func _build_embankments() -> void:
	var c := ctx
	var t := c.track
	var rows := c.segs + 1
	var g := Geo.new()
	var gc: Dictionary = theme["ground"]
	# the terrain material brightens by 1/0.86 (Tex.BOOST), as the JS colours here do
	var verge := Themes.lin(gc["a"]) * 0.85
	var earth := Themes.lin(gc["dirt"])
	var rock := Themes.lin(gc["rock"])
	verge.a = 1.0
	for s: float in [1.0, -1.0]:
		var start := g.count()
		for k in rows:
			var i := c.wrap(k)
			var eY := c.edge_y(i, s)
			var inner := s * c.kappa[i] > 0.0
			var max_ext := clampf(1.0 / maxf(1e-4, absf(c.kappa[i])) - t.hw[i] - BARRIER_W - 1.0, 0.4, 10.0) if inner else 10.0
			var o0 := t.hw[i] + BARRIER_W
			var o1 := o0 + 0.35
			var q := _side(i, s, o1 + 2.0)
			var drop := eY - terrain.height_at(q.x, q.y)
			var ext := clampf(drop * 1.15, 0.6, max_ext)
			q = _side(i, s, o1 + ext)
			var toe_y := minf(terrain.height_at(q.x, q.y) - 0.9, eY - 0.5)
			var steep := (eY - toe_y) / ext
			var a := _side(i, s, o0)
			var b := _side(i, s, o1)
			var tc := earth.lerp(rock, VNoise.smoothstep(0.9, 1.6, steep))
			g.vert(Vector3(a.x, eY - 0.02, a.y), Vector3.UP, a / 7.0, verge)
			g.vert(Vector3(b.x, eY - 0.1, b.y), Vector3.UP, b / 7.0, verge)
			g.vert(Vector3(q.x, toe_y, q.y), Vector3.UP, q / 7.0, tc)
		for k in rows - 1:
			var a := start + k * 3
			var cc := a + 3
			# counter-clockwise seen from above on both sides
			if s > 0.0:
				g.quad(a, cc, cc + 1, a + 1)
				g.quad(a + 1, cc + 1, cc + 2, a + 2)
			else:
				g.quad(a, a + 1, cc + 1, cc)
				g.quad(a + 1, a + 2, cc + 2, cc + 1)
	if not t.closed:
		# end of a sprint: slope down behind the end barriers
		for e: Vector2i in [Vector2i(0, -1), Vector2i(t.count - 1, 1)]:
			var i := e.x
			var dir := float(e.y)
			var ox := t.tx[i] * dir
			var oz := t.tz[i] * dir
			var start := g.count()
			var steps := 8
			for q in steps + 1:
				var lat := -t.hw[i] - BARRIER_W + (2.0 * (t.hw[i] + BARRIER_W)) * q / steps
				var y := c.surf_y(i, clampf(lat, -t.hw[i], t.hw[i]))
				var ax := t.px[i] + t.nx[i] * lat + ox * BARRIER_W
				var az := t.pz[i] + t.nz[i] * lat + oz * BARRIER_W
				var ext := clampf((y - terrain.height_at(ax + ox * 3.0, az + oz * 3.0)) * 1.15, 0.6, 10.0)
				var qx := ax + ox * ext
				var qz := az + oz * ext
				var toe_y := minf(terrain.height_at(qx, qz) - 0.9, y - 0.5)
				g.vert(Vector3(ax, y - 0.02, az), Vector3.UP, Vector2(ax, az) / 7.0, verge)
				g.vert(Vector3(qx, toe_y, qz), Vector3.UP, Vector2(qx, qz) / 7.0, earth)
			for q in steps:
				var a := start + q * 2
				if dir < 0.0:
					g.quad(a, a + 2, a + 3, a + 1)
				else:
					g.quad(a, a + 1, a + 3, a + 2)
	g.compute_normals()
	_add_geo(g, terrain.material, "embankments")


## (x, z) of the point o metres out from the centre of sample i on side s.
func _side(i: int, s: float, o: float) -> Vector2:
	var t := ctx.track
	return Vector2(t.px[i] + t.nx[i] * s * o, t.pz[i] + t.nz[i] * s * o)


# =============================================================================
# Gates
# =============================================================================

func _build_gates() -> void:
	var c := ctx
	var t := c.track
	var defs: Array[Dictionary] = []
	if t.closed:
		defs.append({"i": 0, "kind": "start", "label": "START · FINISH"})
	else:
		defs.append({"i": t.start_line, "kind": "start", "label": "START"})
		defs.append({"i": t.finish_idx, "kind": "start", "label": "FINISH"})
	# (v6.27: no checkpoint gates any more, only the start and the finish; the checkpoints still count)
	var atlas := Tex.gate_atlas(defs)
	var frame := Geo.new()
	var banner := Geo.new()
	var dark := Themes.lin(0x2b2f37)
	var steel := Themes.lin(0x8b9099)
	var foot := Themes.lin(0xa9abad)
	cp_materials.resize(t.cp_samples.size())
	var start_mat := _strip_material(GATE_STATE["start"])
	for row in defs.size():
		var d := defs[row]
		var i: int = d["i"]
		var big: bool = d["kind"] == "start"
		var cb := cos(t.bank[i])
		var W := (t.hw[i] + 0.38) / cb  # pillar centre, in the frame tilted with the road
		var Hh := 8.2 if big else 7.2
		var m := Transform3D(Basis(Vector3.UP, atan2(t.tx[i], t.tz[i])) * Basis(Vector3.BACK, -t.bank[i]), Vector3(t.px[i], t.py[i], t.pz[i]))
		var pw := 1.0 if big else 0.8
		var pd := 1.2 if big else 0.9
		for s: float in [1.0, -1.0]:
			frame.box_at(m, Vector3(s * W, (Hh - 2.5) / 2.0, 0.0), Vector3(pw, Hh + 2.5, pd), dark)
			frame.box_at(m, Vector3(s * W, 0.3, 0.0), Vector3(pw + 0.4, 0.6, pd + 0.4), foot)
			frame.box_at(m, Vector3(s * (W + pw / 2.0 + 0.02), Hh * 0.5, 0.0), Vector3(0.06, Hh * 0.8, 0.3), steel)
		var beam_h := 2.0 if big else 1.6
		var beam_d := 1.4 if big else 1.0
		frame.box_at(m, Vector3(0.0, Hh - beam_h / 2.0, 0.0), Vector3(2.0 * W + pw, beam_h, beam_d), dark)
		# banner on both faces of the beam (atlas rows from the top of the image)
		var va := float(row + 1) / defs.size()
		var vb := float(row) / defs.size()
		var bx := W - pw / 2.0 - 0.05
		var by0 := Hh - beam_h + 0.12
		var by1 := Hh - 0.12
		var bz := beam_d / 2.0 + 0.02
		banner.quad_uv(m * Vector3(bx, by0, -bz), m * Vector3(-bx, by0, -bz), m * Vector3(-bx, by1, -bz), m * Vector3(bx, by1, -bz),
			Vector2(0, va), Vector2(1, va), Vector2(1, vb), Vector2(0, vb), WHITE)
		banner.quad_uv(m * Vector3(-bx, by0, bz), m * Vector3(bx, by0, bz), m * Vector3(bx, by1, bz), m * Vector3(-bx, by1, bz),
			Vector2(0, va), Vector2(1, va), Vector2(1, vb), Vector2(0, vb), WHITE)
		# emissive light strips: inside the pillars and under the beam
		var sb := Geo.new()
		var ix := W - pw / 2.0 - 0.05
		for s: float in [1.0, -1.0]:
			sb.box_at(m, Vector3(s * ix, 0.65 + (Hh - beam_h - 0.75) / 2.0, 0.0), Vector3(0.12, Hh - beam_h - 0.75, 0.42), WHITE)
		sb.box_at(m, Vector3(0.0, Hh - beam_h - 0.06, 0.0), Vector3(2.0 * ix, 0.12, 0.42), WHITE)
		for z: float in [-1.0, 1.0]:
			sb.box_at(m, Vector3(0.0, Hh - 0.06, z * (beam_d / 2.0 + 0.03)), Vector3(2.0 * W + pw - 0.2, 0.1, 0.08), WHITE)
		var mat := start_mat
		if d["kind"] == "cp":
			mat = _strip_material(GATE_STATE["next"])
			cp_materials[d["k"]] = mat
		_add_geo(sb, mat, "gate-lights-%d" % row)
	var fm := vc_mat(0.42, 0.55)
	fade_near_camera(fm)
	_add_geo(frame, fm, "gate-frames", true)
	var bm := std_mat(Color.WHITE, 0.55)
	bm.albedo_texture = atlas
	bm.emission_enabled = true
	bm.emission = Color.WHITE
	bm.emission_texture = atlas
	bm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY  # the texture glows (the default adds the colour)
	bm.emission_energy_multiplier = 0.55 if theme.get("lamps", false) else 0.12
	fade_near_camera(bm)
	_add_geo(banner, bm, "gate-banners")

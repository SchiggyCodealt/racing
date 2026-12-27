## land.gd (v8.0): the ground of a real place: streets, squares, quays, walls, cliffs, the sea, the far mountains, the tunnel.
## ------------------------------------------------------------------
## The meshes are baked (data/sites/<id>/land.scn, made by tools/real/land/: heights.py -> ground.bin, masks.py, mesh.py,
## far.py, bake.gd); here they only get their materials:
##   "ground"   land_ground.gdshader, by world position and the mask of streets, pavements, lawns (land_mask.png)
##   "far"      land_far.gdshader: the coast, hills and mountains out to 25 km; "houses" land_houses.gdshader: the towns there
##   "walls"    land_wall.gdshader: retaining walls, quays, copings, pontoons, rock faces
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Themes = preload("res://world/themes.gd")
## What the tunnel's reflection probes see (besides layer 1 for everybody).
const PROBE_LAYER := 1 << 18
## Small things are left out further away than this (m).
const REACH := {"kerbs": 330.0, "paint": 700.0, "bollards": 420.0, "fenders": 420.0, "boulders": 900.0}
const TEX := "res://assets/real/tex/land/"


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "land")
	var mats := {"ground": ground_material(site), "walls": wall_material(), "far": far_material(site), "houses": _hazy(site, "land_houses"),
		"tunnel": lining_material(), "lamps": _lamps(), "view": _hazy(site, "land_view"),
		"paint": _paint(), "kerbs": null, "iron": _iron()}
	mats.kerbs = mats.walls
	var baked: Node3D = load(site.path("land.scn")).instantiate()
	for g: GeometryInstance3D in baked.get_children():
		var kind := String(g.get_meta("mat"))
		g.material_override = mats[kind]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "walls" or kind == "tunnel" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = REACH.get(String(g.name).get_slice("_", 0), 0.0)
		if kind in ["tunnel", "lamps", "view"]:
			g.layers |= PROBE_LAYER
	root.add_child(baked)
	root.add_child(_sea(site))
	if FileAccess.file_exists(site.path("tunnel.json")):
		root.add_child(_tunnel_light(site.json("tunnel")))


## (thins the land out for the slower levels; the tunnel stays lit: its lining's light is baked)
static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root := node.get_node_or_null(^"land")
	if root == null:
		return
	var low: bool = float(q.get("scenery", 1.0)) < 0.5
	for g in root.find_children("houses_*", "", true, false):
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		mm.visible_instance_count = mm.instance_count / 3 if low else -1
	for l in root.find_children("day_*", "OmniLight3D", true, false):
		l.visible = not low


## The light in the tunnel for what is not the lining (the road, the barriers, the cars): a row of small lamps without
## shadows, bluish ones at the openings, and reflection probes that swap the sky's light for a dim, warm one.
static func _tunnel_light(t: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "tunnel_light"
	for i in (t.lights as Array).size():
		n.add_child(_omni("lamp_%d" % i, t.lights[i], Color(1.0, 0.93, 0.82), 2.0, 15.0))
	for i in (t.daylights as Array).size():
		n.add_child(_omni("day_%d" % i, t.daylights[i], Color(0.80, 0.90, 1.0), 1.6, 9.0))
	for b: Dictionary in t.boxes:
		var p := ReflectionProbe.new()
		p.position = Vector3(b.at[0], b.at[1], b.at[2])
		p.rotation.y = b.yaw
		p.size = Vector3(b.size[0], b.size[1], b.size[2])
		p.origin_offset = Vector3(0.0, -0.6, 0.0)
		p.interior = true
		p.box_projection = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = Color(1.0, 0.90, 0.76)
		p.ambient_color_energy = 0.07
		p.cull_mask = PROBE_LAYER
		p.reflection_mask = 0xFFFFF
		p.max_distance = 60.0
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		n.add_child(p)
	return n


static func _omni(nm: String, at: Array, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.position = Vector3(at[0], at[1], at[2])
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.0
	l.light_specular = 0.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 40.0
	return l


static func _paint() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/land_paint.gdshader")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	return m


## Bollards (painted cast iron) and the tyres on the quay walls.
static func _iron() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.072, 0.078)
	m.roughness = 0.6
	return m


static func lining_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/land_tunnel.gdshader")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	return m


static func _lamps() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(3.2, 2.9, 2.4)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The sea: one sheet at y = 0 around the site.
static func _sea(site: Site) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "sea"
	var pm := PlaneMesh.new()
	pm.size = Vector2(11600, 11600)
	pm.subdivide_width = 15
	pm.subdivide_depth = 15
	mi.mesh = pm
	var m := _hazy(site, "land_sea")
	m.set_shader_parameter("waves", load(TEX + "water.png"))
	m.set_shader_parameter("shore", load(site.path("land_shore.png")))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A material whose shader brings its own air (land_haze.gdshaderinc), in the colour and distances of the theme's fog.
static func _hazy(site: Site, shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/%s.gdshader" % shader)
	var fog: Dictionary = Themes.get_theme(site.track.theme)["fog"]
	m.set_shader_parameter("haze_color", Themes.col(fog["color"]))
	m.set_shader_parameter("haze_near", float(fog["near"]))
	m.set_shader_parameter("haze_far", float(fog["far"]))
	return m


static func far_material(site: Site) -> ShaderMaterial:
	var m := _hazy(site, "land_far")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	return m


static func ground_material(site: Site) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/land_ground.gdshader")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	m.set_shader_parameter("tex_n", load(TEX + "detail.webp"))
	m.set_shader_parameter("mask", load(site.path("land_mask.png")))
	m.set_shader_parameter("area", Vector4(site.x0, site.z0, (site.nx - 1) * site.step, (site.nz - 1) * site.step))
	return m


static func wall_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/land_wall.gdshader")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	m.set_shader_parameter("tex_n", load(TEX + "detail.webp"))
	return m

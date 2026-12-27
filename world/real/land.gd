## land.gd (v8.0): the ground of a real place: streets, squares, quays, walls, cliffs, the sea, the far mountains, the tunnel.
## ------------------------------------------------------------------
## The meshes are baked (data/sites/<id>/land.scn, made by tools/real/land/: heights.py -> ground.bin, masks.py, mesh.py,
## far.py, bake.gd); here they only get their materials:
##   "ground"   land_ground.gdshader, by world position and the mask of streets, pavements, lawns (land_mask.png)
##   "far"      land_far.gdshader: the coast, hills and mountains out to 25 km; "houses" land_houses.gdshader: the towns there
##   "walls"    land_wall.gdshader: retaining walls, quays, copings, pontoons, rock faces
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
## Small things are left out further away than this (m).
const REACH := {"kerbs": 330.0, "paint": 700.0, "bollards": 420.0, "fenders": 420.0, "boulders": 900.0}
const TEX := "res://assets/real/tex/land/"


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "land")
	var mats := {"ground": ground_material(site), "walls": wall_material(), "far": far_material(), "houses": _material("land_houses"),
		"tunnel": lining_material(), "lamps": _lamps(), "view": _material("land_view"),
		"paint": _paint(), "kerbs": null, "iron": _iron()}
	mats.kerbs = mats.walls
	var baked: Node3D = load(site.path("land.scn")).instantiate()
	for g: GeometryInstance3D in baked.get_children():
		var kind := String(g.get_meta("mat"))
		g.material_override = mats[kind]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "walls" or kind == "tunnel" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = REACH.get(String(g.name).get_slice("_", 0), 0.0)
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
## shadows and bluish ones at the openings. (The dim light all round and the reflections in there are world/real/air.gd's.)
static func _tunnel_light(t: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "tunnel_light"
	for i in (t.lights as Array).size():
		n.add_child(_omni("lamp_%d" % i, t.lights[i], Color(1.0, 0.93, 0.82), 2.0, 15.0))
	for i in (t.daylights as Array).size():
		n.add_child(_omni("day_%d" % i, t.daylights[i], Color(0.80, 0.90, 1.0), 1.6, 9.0))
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
	var m := _material("land_paint")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	return m


## Bollards (painted cast iron) and the tyres on the quay walls.
static func _iron() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.07, 0.072, 0.078)
	m.roughness = 0.6
	return m


static func lining_material() -> ShaderMaterial:
	var m := _material("land_tunnel")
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
	var m := _material("land_sea")
	m.set_shader_parameter("waves", load(TEX + "water.png"))
	m.set_shader_parameter("shore", load(site.path("land_shore.png")))
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _material(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/real/%s.gdshader" % shader)
	return m


static func far_material() -> ShaderMaterial:
	var m := _material("land_far")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	return m


static func ground_material(site: Site) -> ShaderMaterial:
	var m := _material("land_ground")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	m.set_shader_parameter("tex_n", load(TEX + "detail.webp"))
	m.set_shader_parameter("mask", load(site.path("land_mask.png")))
	m.set_shader_parameter("area", Vector4(site.x0, site.z0, (site.nx - 1) * site.step, (site.nz - 1) * site.step))
	return m


static func wall_material() -> ShaderMaterial:
	var m := _material("land_wall")
	m.set_shader_parameter("tex_a", load(TEX + "albedo.webp"))
	m.set_shader_parameter("tex_n", load(TEX + "detail.webp"))
	return m

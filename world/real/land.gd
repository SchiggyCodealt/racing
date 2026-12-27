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
const TEX := "res://assets/real/tex/land/"


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "land")
	var mats := {"ground": ground_material(site), "walls": wall_material(), "far": far_material(site), "houses": _hazy(site, "land_houses")}
	var baked: Node3D = load(site.path("land.scn")).instantiate()
	for g: GeometryInstance3D in baked.get_children():
		var kind := String(g.get_meta("mat"))
		g.material_override = mats[kind]
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "walls" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(baked)
	root.add_child(_sea(site))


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

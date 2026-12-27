## landmarks.gd (v8.0): the places that make a real track's town recognisable, and the boats in its harbour.
## ------------------------------------------------------------------
## data/sites/<id>/landmarks.json (made by tools/real/landmarks/):
##   replaces   ids of buildings.json the city leaves out
##   models     [{file, x, z, y | road | ground, dy}]: a .glb of assets/real/models/<id>/ standing at (x, z). Its zero
##              level is y, or the road's level nearest to the point `road`, or the ground's at the point `ground`
##   boats      {kind: [[x, z, yaw, paint, size], ...]}
## Every surface uses one of four shared materials, by its name in the .glb: arch (a texture array: a whole building is
## one draw call), cut (railings), glass (canopies), water (pools). Mesh nodes named "..._near" are details that go away
## with the distance; "..._far" are their stand-ins.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const TEX := "res://assets/real/tex/tr_landmarks/"
static var _mats := {}


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "landmarks")
	var d: Dictionary = site.json("landmarks")
	for m: Dictionary in d.get("models", []):
		_model(root, site, m)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var low: bool = String(q.get("id", q.get("name", ""))) == "low"
	for n in node.get_node("landmarks").get_children():
		if n.has_meta("near"):
			n.visible = not low


static func _model(root: Node3D, site: Site, m: Dictionary) -> void:
	var path := "res://assets/real/models/%s/%s.glb" % [site.id, m.file]
	if not ResourceLoader.exists(path):
		return
	var scene: Node = (load(path) as PackedScene).instantiate()
	var at := Vector3(m.x, level(site, m), m.z)
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := MeshInstance3D.new()
		mi.name = n.name
		mi.mesh = (n as MeshInstance3D).mesh
		mi.position = at
		dress(mi)
		if String(n.name).ends_with("_near"):
			mi.set_meta("near", true)
			mi.visibility_range_end = float(m.get("near", 260.0))
			mi.visibility_range_end_margin = 10.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	scene.free()


## The height a model's zero level stands at.
static func level(site: Site, m: Dictionary) -> float:
	var dy := float(m.get("dy", 0.0))
	if m.has("road"):
		var r := site.near(m.road[0], m.road[1], 150.0)
		if r.i >= 0:
			return site.track.py[r.i] + dy
	if m.has("ground"):
		return site.height(m.ground[0], m.ground[1]) + dy
	return float(m.get("y", 0.0)) + dy


## The shared materials, by the names of the surfaces.
static func dress(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var old := mi.mesh.surface_get_material(i)
		mi.set_surface_override_material(i, mat(old.resource_name if old != null else "arch"))


static func mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var r: Material
	if kind == "glass":
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.vertex_color_use_as_albedo = true
		g.albedo_color = Color(1.5, 1.6, 1.6, 0.38)
		g.roughness = 0.06
		g.metallic_specular = 0.8
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		r = g
	else:
		var s := ShaderMaterial.new()
		s.shader = load("res://world/real/%s.gdshader" % {"cut": "landmarks_cut", "water": "landmarks_water", "boat": "landmarks_boat"}.get(kind, "landmarks"))
		if kind == "cut":
			s.set_shader_parameter("cut_tex", load(TEX + "cut.png"))
		else:
			s.set_shader_parameter("albedo_tex", load(TEX + "albedo.png"))
			s.set_shader_parameter("nr_tex", load(TEX + "nr.png"))
		r = s
	_mats[kind] = r
	return r

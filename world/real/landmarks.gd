## landmarks.gd (v8.0): the places that make a real track's town recognisable, and the boats in its harbour.
## ------------------------------------------------------------------
## data/sites/<id>/landmarks.json (made by tools/real/landmarks/):
##   replaces   ids of buildings.json the city leaves out
##   models     [{file, x, z, y | road | ground, dy}]: a .glb of assets/real/models/<id>/ standing at (x, z). Its zero
##              level is y, or the road's level nearest to the point `road`, or the ground's at the point `ground`
##   props      {kind: [[x, z, turn in degrees, r, g, b, (height)], ...]}: prop_<kind>.glb, on the ground or at the height
##   boats      {kind: [[x, z, turn in degrees, paint], ...]}: boat_<kind>.glb, its stern at (x, z); paints: hull colours (sRGB),
##              accents: colours of cushions and awnings. A second mesh "<kind>_near" is what stands on the decks.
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
	_props(root, site, d.get("props", {}))
	_boats(root, site, d)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var low: bool = float(q.get("scenery", 1.0)) < 0.5
	var shade: bool = q.get("scenery_shadows", true)
	for n: GeometryInstance3D in node.get_node(^"landmarks").get_children():
		if n.has_meta("near"):
			n.visible = not low
		else:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(mat("arch") as ShaderMaterial).set_shader_parameter("rooms", not low)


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


## Parked cars, tubs: one MultiMesh a kind and place, so that each group is one draw call and goes away with the distance.
static func _props(root: Node3D, site: Site, props: Dictionary) -> void:
	for kind: String in props:
		var path := "res://assets/real/models/%s/prop_%s.glb" % [site.id, kind]
		if not ResourceLoader.exists(path):
			continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var mesh: Mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
		var groups := {}
		for p: Array in props[kind]:
			var cell := Vector2i(floori(float(p[0]) / 100.0), floori(float(p[1]) / 100.0))
			groups.get_or_add(cell, []).append(p)
		for cell: Vector2i in groups:
			var all: Array = groups[cell]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = all.size()
			for i in all.size():
				var p: Array = all[i]
				var b := Basis(Vector3.UP, deg_to_rad(p[2]))
				var y := float(p[6]) if p.size() > 6 else 0.0
				if p.size() <= 6:
					var up := _slope(site, p[0], p[1])
					b = Basis(Quaternion(Vector3.UP, up)) * b
					y = site.height(p[0], p[1])
				mm.set_instance_transform(i, Transform3D(b, Vector3(p[0], y, p[1])))
				mm.set_instance_custom_data(i, Color(p[3], p[4], p[5]))
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d_%d" % [kind, cell.x, cell.y]
			mi.multimesh = mm
			mi.material_override = mat("arch")
			mi.set_meta("near", true)
			mi.visibility_range_end = 240.0
			root.add_child(mi)


static func _slope(site: Site, x: float, z: float) -> Vector3:
	return Vector3(site.height(x - 1.5, z) - site.height(x + 1.5, z), 3.0, site.height(x, z - 1.5) - site.height(x, z + 1.5)).normalized()


## The harbour's boats: one node each (the renderer draws the same mesh in one go), so that every boat has its own LOD.
static func _boats(root: Node3D, site: Site, d: Dictionary) -> void:
	var boats: Dictionary = d.get("boats", {})
	for kind: String in boats:
		var path := "res://assets/real/models/%s/boat_%s.glb" % [site.id, kind]
		if not ResourceLoader.exists(path):
			continue
		var scene: Node = (load(path) as PackedScene).instantiate()
		var mesh: Mesh = null
		var near: Mesh = null
		for n: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			if String(n.name).ends_with("_near"):
				near = n.mesh
			else:
				mesh = n.mesh
		scene.free()
		var length := mesh.get_aabb().size.x
		for b: Array in boats[kind]:
			var mi := _boat(mesh, b, length, d)
			mi.visibility_range_end = clampf(length * 60.0, 500.0, 6000.0)
			if length < 20.0:
				if absi(int(b[0]) + int(b[1])) % 2 == 1:
					mi.set_meta("near", true)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			if near != null:
				mi = _boat(near, b, length, d)
				mi.set_meta("near", true)
				mi.visibility_range_end = 130.0 + length * 0.5
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mi)


## One boat (or what is on its decks), at its berth and in its colours.
static func _boat(mesh: Mesh, b: Array, length: float, d: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(b[0], 0.0, b[1])
	mi.rotation.y = deg_to_rad(b[2])
	for i in mesh.get_surface_count():
		var cut := mesh.surface_get_material(i) != null and mesh.surface_get_material(i).resource_name == "cut"
		mi.set_surface_override_material(i, mat("boat_cut" if cut else "boat"))
	var paints: Array = d.get("paints", [[1.0, 1.0, 1.0]])
	var accents: Array = d.get("accents", [[0.1, 0.15, 0.3]])
	var p: Array = paints[int(b[3]) % paints.size()]
	var a: Array = accents[absi(int(b[0] * 3.0) + int(b[1])) % accents.size()]
	mi.set_instance_shader_parameter("paint", Color(p[0], p[1], p[2]))
	mi.set_instance_shader_parameter("accent", Color(a[0], a[1], a[2]))
	mi.set_instance_shader_parameter("sway", clampf(30.0 / length, 0.35, 2.2))
	mi.extra_cull_margin = 0.5
	return mi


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
		s.shader = load("res://world/real/%s.gdshader" % ("landmarks" if kind == "arch" else "landmarks_" + kind))
		if kind.ends_with("cut"):
			s.set_shader_parameter("cut_tex", load(TEX + "cut.png"))
		else:
			s.set_shader_parameter("albedo_tex", load(TEX + "albedo.png"))
			s.set_shader_parameter("nr_tex", load(TEX + "nr.png"))
		r = s
	_mats[kind] = r
	return r

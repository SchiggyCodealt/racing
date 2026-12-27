## land.gd (v8.0, first version): the ground from ground.bin and a flat sea.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Mats = preload("res://world/real/mats.gd")

static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var root := RealTrack.root(node, "land")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in site.nz:
		for i in site.nx:
			var x := site.x0 + i * site.step
			var z := site.z0 + k * site.step
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, site.h[k * site.nx + i], z))
	for k in site.nz - 1:
		for i in site.nx - 1:
			var a := k * site.nx + i
			for v: int in [a, a + 1, a + site.nx, a + 1, a + site.nx + 1, a + site.nx]:
				st.add_index(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Mats.tex("asphalt_02", 6.0, Color(1.3, 1.25, 1.15))
	root.add_child(mi)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12000, 12000)
	sea.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.13, 0.2)
	m.roughness = 0.08
	sea.material_override = m
	root.add_child(sea)

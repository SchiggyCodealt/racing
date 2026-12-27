## city.gd (v8.0, first version): the real buildings as plain blocks.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Mats = preload("res://world/real/mats.gd")

static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Dictionary in site.json("buildings").buildings:
		if b.has("part"):
			continue
		var ring := PackedVector2Array()
		for p: Array in b.ring:
			ring.append(Vector2(p[0], p[1]))
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var y0 := INF
		for p in ring:
			y0 = minf(y0, site.height(p.x, p.y))
		var top := y0 + float(b.get("h", float(b.get("floors", 5)) * 3.2))
		y0 -= 2.0
		var u := 0.0
		for i in ring.size():
			var a := ring[i]
			var e := ring[(i + 1) % ring.size()]
			var l := a.distance_to(e)
			for v: Array in [[a, y0, u], [e, y0, u + l], [a, top, u], [e, y0, u + l], [e, top, u + l], [a, top, u]]:
				st.set_uv(Vector2(v[2], v[1]))
				st.add_vertex(Vector3(v[0].x, v[1], v[0].y))
			u += l
		var tri := Geometry2D.triangulate_polygon(ring)
		for k in range(0, tri.size(), 3):
			for j: int in [2, 1, 0]:
				var p := ring[tri[k + j]]
				st.set_uv(p)
				st.add_vertex(Vector3(p.x, top, p.y))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := Mats.tex("painted_plaster_wall", 3.0, Color(1.1, 1.0, 0.85))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	RealTrack.root(node, "city").add_child(mi)

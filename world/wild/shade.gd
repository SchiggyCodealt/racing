## shade.gd (v8.3): what throws the shadows of many things that stand still: one plain mesh for all of a patch, drawn into the sun's shadow maps only.
## ------------------------------------------------------------------
## Every kind of thing in a patch is a draw call in each of the four shadow maps; gathered here they are one together. The things themselves throw none.
##   var s := Shade.new(260.0)
##   s.add(faces, xform)          faces: Mesh.get_faces() of the simple shape (corners of triangles); a third number: how far (m) the thing is seen
##   s.build(root, "shade")       -> MeshInstance3Ds shade-0, shade-1, ...
extends RefCounted

var cell := 200.0
var _of := {}  # patch -> [PackedVector3Array, ...]


func _init(p_cell := 200.0) -> void:
	cell = p_cell


func add(faces: PackedVector3Array, x: Transform3D, reach := 0.0) -> void:
	var key := Vector3i(floori(x.origin.x / cell), floori(x.origin.z / cell), ceili(reach))
	(_of.get_or_add(key, []) as Array).append(x * faces)


func build(root: Node3D, prefix: String) -> void:
	for key: Vector3i in _of:
		var all := PackedVector3Array()
		for faces: PackedVector3Array in _of[key]:
			all.append_array(faces)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = all
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.name = "%s-%d" % [prefix, root.get_child_count()]
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if key.z > 0:
			mi.visibility_range_end = key.z + cell * 0.6
		root.add_child(mi)
	_of = {}


## The sides and the top of a box, `inset` m inside `of` (or its own sunny side would lie in its shadow), as add() wants it.
static func box(of: AABB, inset := 0.08) -> PackedVector3Array:
	var a := of.position + Vector3(0.0, 0.0, minf(inset, of.size.z * 0.3))
	var b := of.end - Vector3(0.0, inset, minf(inset, of.size.z * 0.3))
	var v: Array[Vector3] = [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	var out := PackedVector3Array()
	for q: Array in [[0, 4, 5, 1], [2, 6, 7, 3], [4, 7, 6, 5], [1, 5, 6, 2], [3, 7, 4, 0]]:
		for i: int in [0, 2, 1, 0, 3, 2]:
			out.append(v[q[i]])
	return out

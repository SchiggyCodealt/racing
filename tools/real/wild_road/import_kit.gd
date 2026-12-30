@tool
extends EditorScenePostImport
## import_kit.gd (v8.2): the import script of the trackside kits (wild_road.glb, trackside.glb). Their materials are only names
## (world/real/kit.gd and world/wild/road_kit.gd put the real ones on), so the standard materials the importer makes are replaced
## by empty ones of the same name: no shader is compiled for them, and nothing has to wait for that when they are thrown away
## (two seconds a kit on a machine without a graphics card).

var _names := {}


func _post_import(scene: Node) -> Object:
	_strip(scene)
	return scene


func _strip(n: Node) -> void:
	if n is MeshInstance3D and n.mesh is ArrayMesh:
		var m: ArrayMesh = n.mesh
		for i in m.get_surface_count():
			var old := m.surface_get_material(i)
			var what := old.resource_name if old != null else "kit"
			if not _names.has(what):
				_names[what] = ShaderMaterial.new()
				_names[what].resource_name = what
			m.surface_set_material(i, _names[what])
	for q in n.get_children():
		_strip(q)

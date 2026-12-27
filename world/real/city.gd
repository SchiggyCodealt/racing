## city.gd (v8.0): the ordinary buildings of a real place (every one that isn't a landmark).
## ------------------------------------------------------------------
##   data/sites/<id>/city.bin, city.json   the plan: outlines, storeys, kinds, roofs (tools/real/city/plan.py, from
##                                          buildings.json, city_rules.json and ../city_kinds.json)
##   city_walls.gd                          one chunk's walls, roofs and small pieces from the plan and the ground
##   city_kit.gd                            materials and unit meshes
##   real_facade.gdshader                   storeys, windows, shops and loggias inside the flat walls
## Buildings that a landmark replaces (landmarks.json "replaces") are left out. Tiers by distance from the road (city_rules.json
## "reach"): 0 and 1 have real balconies, mouldings and roof gardens, 2 only walls, roofs and larger things on them, 3 walls and
## roofs. Chunks of CHUNK m (by tier) let the camera and the shadows skip what they don't see.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Kit = preload("res://world/real/city_kit.gd")
const Walls = preload("res://world/real/city_walls.gd")
const CHUNK: Array[float] = [130.0, 130.0, 260.0, 520.0]
## How far each piece is drawn (m, from its chunk's middle) at quality 1, and whether it casts a shadow.
const REACH: Array[float] = [1100.0, 330.0, 420.0, 330.0, 330.0, 260.0, 260.0]
const CASTS: Array[bool] = [true, true, false, true, false, false, false]


static func build(node: Node3D, site: Site, _c: RefCounted) -> void:
	if not FileAccess.file_exists(site.path("city.bin")):
		return
	var root := RealTrack.root(node, "city")
	var plan := Walls.Plan.new()
	plan.load_from(site)
	var gone := {}
	if FileAccess.file_exists(site.path("landmarks.json")):
		var l: Variant = site.json("landmarks")
		if l is Dictionary:
			for id: String in (l as Dictionary).get("replaces", []):
				gone[id.left(8)] = true
	var chunks := {}
	for i in plan.ids.size():
		if gone.has(String(plan.ids[i]).left(8)):
			continue
		var o := i * Walls.Plan.WB
		var t := int(plan.b[o + 7])
		var size := CHUNK[t]
		var key := Vector3i(maxi(t, 1), floori(plan.b[o] / size), floori(plan.b[o + 1] / size))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(i)
	var keys := chunks.keys()
	var made: Array[Walls] = []
	made.resize(keys.size())
	var work := func(k: int) -> void:
		var w := Walls.new(plan, site)
		for i: int in chunks[keys[k]]:
			w.building(i)
		made[k] = w
	var id := WorkerThreadPool.add_group_task(work, keys.size(), -1, true, "city")
	WorkerThreadPool.wait_for_group_task_completion(id)
	var stats := {"buildings": plan.ids.size() - gone.size(), "chunks": keys.size(), "triangles": 0, "pieces": 0}
	for k in keys.size():
		_nodes(root, made[k], keys[k], stats)
	node.stats["city"] = stats


static func _nodes(root: Node3D, w: Walls, key: Vector3i, stats: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	var f := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
			| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	if not w.v.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = w.v
		a[Mesh.ARRAY_NORMAL] = w.n
		a[Mesh.ARRAY_TEX_UV] = w.uv
		a[Mesh.ARRAY_TEX_UV2] = w.uv2
		a[Mesh.ARRAY_CUSTOM0] = w.c0
		a[Mesh.ARRAY_CUSTOM1] = w.c1
		a[Mesh.ARRAY_CUSTOM2] = w.c2
		a[Mesh.ARRAY_COLOR] = w.col
		a[Mesh.ARRAY_INDEX] = w.idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, f)
		mesh.surface_set_material(0, Kit.mat("facade"))
	if not w.rv.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = w.rv
		a[Mesh.ARRAY_NORMAL] = w.rn
		a[Mesh.ARRAY_TEX_UV] = w.ruv
		a[Mesh.ARRAY_CUSTOM0] = w.rl
		a[Mesh.ARRAY_COLOR] = w.rc
		a[Mesh.ARRAY_INDEX] = w.ridx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.mat("roof"))
	stats.triangles += (w.idx.size() + w.ridx.size()) / 3
	var part := Node3D.new()
	part.name = "t%d_%d_%d" % [key.x, key.y, key.z]
	root.add_child(part)
	var mi := MeshInstance3D.new()
	mi.name = "walls"
	mi.mesh = mesh
	part.add_child(mi)
	for p in w.bins.size():
		if w.bins[p].buf.is_empty():
			continue
		var m := Kit.node(p, w.bins[p])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if CASTS[p] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = REACH[p]
		part.add_child(m)
		stats.pieces += m.multimesh.instance_count


## The small pieces reach less far on lower quality, and leave the shadows on "low".
static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var share: float = q.get("scenery", 1.0)
	var root: Node3D = node.get_node("city")
	for part in root.get_children():
		for m in part.get_children():
			var p := Kit.NAMES.find(m.name)
			if p >= 0:
				m.visibility_range_end = REACH[p] * lerpf(0.35, 1.0, share)
				m.visible = share > 0.5 or p != Kit.LEAF
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if CASTS[p] and q.get("scenery_shadows", true) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

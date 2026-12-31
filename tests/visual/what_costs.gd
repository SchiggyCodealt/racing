extends SceneTree
## what_costs.gd (v8.3): which parts of a track cost the most triangles from the chase camera, without drawing anything (seconds, not minutes).
##
##   godot --headless --path . --script res://tests/visual/what_costs.gd -- track=grand-marathon at=1500,4400 quality=high top=14 by=calls
##
## Counts every mesh and MultiMesh whose box is in sight, and every one that throws a shadow once for each of the sun's cascades its box may
## reach. Meshes count at full detail (no levels of detail), so it says too much for single far models; real numbers: real_shots.gd.

const Leave = preload("res://game/leave.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var track := Tracks.build(o.get("track", "grand-marathon"))
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car := CarModel.new("racer")
	world.add_child(car)
	cam.follow(car)
	var sun: DirectionalLight3D = null
	for l: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
		if l.shadow_enabled:
			sun = l
	var reach := sun.directional_shadow_max_distance if sun != null else 0.0
	var splits := [0.0, sun.directional_shadow_split_1, sun.directional_shadow_split_2, sun.directional_shadow_split_3, 1.0] if sun != null else [0.0, 1.0]
	for at: String in String(o.get("at", "840")).split(","):
		var i := track.wrap(roundi(float(at) / track.seg_len))
		var yaw := track.heading(i)
		var state := {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": yaw, "vx": sin(yaw) * 40.0, "vz": cos(yaw) * 40.0, "speed": 40.0, "forward_speed": 40.0,
			"idx": i, "throttle": 1.0, "grounded": true, "steer_angle": 0.0, "gear": 4, "rpm": 6400.0}
		cam.snap(state, track)
		for f in 3:
			car.update(state, null, 1.0, 1.0 / 60.0, track)
			await process_frame
		var eye := cam.global_transform
		var rows := {}
		var sums := {}
		for n: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
			if not n.is_visible_in_tree():
				continue
			var tris := _tris(n)
			if tris == 0:
				continue
			var box: AABB = n.global_transform * (n.multimesh.custom_aabb if n is MultiMeshInstance3D and n.multimesh.custom_aabb.has_surface() else n.get_aabb())
			var d := (box.get_center() - eye.origin).length()
			if (n.visibility_range_end > 0.0 and d > n.visibility_range_end + n.visibility_range_end_margin) or d < n.visibility_range_begin:
				continue
			var path := String(world.track_node.get_path_to(n)) if world.track_node.is_ancestor_of(n) else String(n.name)
			var layer := path.get_slice("/", 0) if path.contains("/") else "other"
			var key := layer + "/" + _plain(path.get_file())
			var seen: bool = n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and _in_sight(cam, box)
			var times := 0
			if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and sun != null:
				for k in splits.size() - 1:
					times += int(_in_cascade(cam, sun, box, reach * float(splits[k]), reach * float(splits[k + 1])))
			for e: Array in [[rows, key], [sums, layer]]:
				var r: Array = (e[0] as Dictionary).get_or_add(e[1], [0, 0, 0, 0])
				r[0] += tris if seen else 0
				r[1] += int(seen)
				r[2] += tris * times
				r[3] += times
		print("== %s m: seen, calls, in shadows, calls" % at)
		for part: Array in [[sums, 99], [rows, int(o.get("top", "14"))]]:
			var keys: Array = (part[0] as Dictionary).keys()
			var by := (func(r: Array) -> int: return r[1] + r[3]) if o.get("by", "") == "calls" else (func(r: Array) -> int: return r[0] + r[2])
			keys.sort_custom(func(a: String, b: String) -> bool: return by.call(part[0][a]) > by.call(part[0][b]))
			for k: String in keys.slice(0, part[1]):
				var r: Array = part[0][k]
				print("  %-44s %8d %4d %8d %4d" % [k, r[0], r[1], r[2], r[3]])
	Leave.now(self)


func _plain(n: String) -> String:
	var r := RegEx.create_from_string("(_-?\\d+)+$")
	return r.sub(n, "")


func _tris(n: GeometryInstance3D) -> int:
	var m: Mesh = null
	var many := 1
	if n is MultiMeshInstance3D:
		var mm: MultiMesh = n.multimesh
		if mm == null:
			return 0
		m = mm.mesh
		many = mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
	elif n is MeshInstance3D:
		m = n.mesh
	if m == null:
		return 0
	var sum := 0
	for s in m.get_surface_count():
		var k: int = (m as ArrayMesh).surface_get_array_index_len(s) if m is ArrayMesh else 0
		sum += (k if k > 0 else ((m as ArrayMesh).surface_get_array_len(s) if m is ArrayMesh else 36)) / 3
	return sum * many


func _in_sight(cam: Camera3D, box: AABB) -> bool:
	for p: Plane in cam.get_frustum():
		var c := box.position
		for a in 3:
			if p.normal[a] < 0.0:
				c[a] += box.size[a]
		if p.is_point_over(c): # (the planes look outwards)
			return false
	return true


## May the box throw its shadow into the slice near .. far of what the camera sees? The slice as a ball, looked at along the light.
func _in_cascade(cam: Camera3D, sun: DirectionalLight3D, box: AABB, near: float, far: float) -> bool:
	var t := cam.global_transform
	var high := tan(deg_to_rad(cam.fov * 0.5))
	var size := cam.get_viewport().get_visible_rect().size
	var wide := high * size.x / maxf(size.y, 1.0)
	var mid := t * Vector3(0.0, 0.0, -(near + far) * 0.5)
	var ball := Vector3(far * wide, far * high, (far - near) * 0.5).length()
	var c := box.get_center()
	var l := sun.global_basis.inverse() * (c - mid)
	var r := box.size.length() * 0.5
	return Vector2(l.x, l.y).length() < ball + r and l.z > -(ball + r)

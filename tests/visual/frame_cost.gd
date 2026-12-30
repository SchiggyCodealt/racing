extends SceneTree
## frame_cost.gd (v8.2): how long a frame takes from the chase camera at some places of a track, compared with Monaco.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 640x360 \
##       --script res://tests/visual/frame_cost.gd -- track=forest-rally at=450,900 quality=high hide=plants/far,life,sun frames=2
##   hide: measured once with everything and once more without each of these layers (or parts of them; "sun": its shadows)
##
## There is no graphics card in the build machine (software Vulkan), so the numbers only mean something next to each other:
## Monaco ran smoothly on High on the owner's PC, so no place should cost much more than Monaco's dearest one.

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var tid: String = o.get("track", "monaco")
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car := CarModel.new("racer")
	world.add_child(car)
	cam.follow(car)
	for at: String in String(o.get("at", "840,2200")).split(","):
		var i := track.wrap(roundi(float(at) / track.seg_len) + track.start_line)
		var yaw := track.heading(i)
		var state := {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": yaw, "vx": sin(yaw) * 40.0, "vz": cos(yaw) * 40.0,
			"speed": 40.0, "forward_speed": 40.0, "idx": i, "throttle": 1.0, "grounded": true, "steer_angle": 0.0, "gear": 4, "rpm": 6400.0}
		cam.snap(state, track)
		for without: String in ("," + String(o.get("hide", ""))).split(","):
			var gone: Array = _hide(world, without)
			var ms := PackedFloat32Array()
			var warm := 3 if without == "" else 1
			for f in warm + int(o.get("frames", "2")):
				car.update(state, null, 1.0, 1.0 / 60.0, track)
				var t := Time.get_ticks_usec()
				await process_frame
				await RenderingServer.frame_post_draw
				if f >= warm:
					ms.append((Time.get_ticks_usec() - t) / 1000.0)
			ms.sort()
			var r := world.render_stats()
			print("%s %s m%s: %d ms (%d calls, %d triangles seen, %d in shadows)" % [tid, at, "" if without == "" else " without " + without,
				ms[ms.size() / 2], r.calls, r.visible_primitives, r.shadow_primitives])
			for n: Node in gone:
				if n is DirectionalLight3D:
					n.shadow_enabled = true
				else:
					n.visible = true
	Leave.now(self)


func _hide(world: Node, what: String) -> Array:
	var out := []
	if what == "sun":
		for l: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
			if l.shadow_enabled:
				l.shadow_enabled = false
				out.append(l)
	elif what.ends_with("*"): # (all of a layer's parts whose names begin so)
		for n: Node in world.track_node.get_node(NodePath(what.get_base_dir())).get_children():
			if String(n.name).begins_with(what.get_file().trim_suffix("*")) and n.visible:
				n.visible = false
				out.append(n)
	elif what != "":
		var n: Node3D = world.track_node.get_node_or_null(NodePath(what))
		if n != null and n.visible:
			n.visible = false
			out.append(n)
	return out

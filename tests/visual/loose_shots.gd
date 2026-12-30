extends SceneTree
## loose_shots.gd (v8.2): pictures of what the wheels throw up, the tracks they leave and the weather, with a car that has really driven.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 960x540 \
##       --script res://tests/visual/loose_shots.gd -- track=dune-sea spots=900,1500 out=/tmp/loose
##
## The car drives the last `secs` (2.5) at `speed` (35 m/s) up to each spot (m from the first sample) before the picture is taken. Options:
## slip=0..1, off=M (M m left of the road's middle), view=chase|bonnet|cockpit|side|ahead (side, ahead: from beside the road, looking at the car),
## car=racer, field=N (N more cars in front), weather=..., t=s (the air's clock), layers=..., quality=high, fov, out=folder.
## Several in one go, on one sheet: jobs="dune-sea:2600;frozen-lake:900,view=side,slip=0.7" (track:spot, then options of its own).

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out: String = o.get("out", "/tmp/loose")
	DirAccess.make_dir_recursive_absolute(out)
	if o.has("layers"):
		RealTrack.only = String(o.layers).split(",")
	var pictures: Array[Image] = []
	await process_frame # (what is added from here on is in the tree at once)
	if o.has("jobs"):
		for j in String(o.jobs).split(";"):
			var q := o.duplicate()
			for part in j.split(","):
				if part.contains("="):
					q[part.get_slice("=", 0)] = part.get_slice("=", 1)
				else:
					q["track"] = part.get_slice(":", 0)
					q["spots"] = part.get_slice(":", 1)
			await _job(q, out, pictures)
	else:
		await _job(o, out, pictures)
	if pictures.size() > 1:
		var w := pictures[0].get_width()
		var h := pictures[0].get_height()
		var sheet := Image.create_empty(w * 2, h * ceili(pictures.size() / 2.0), false, Image.FORMAT_RGB8)
		for k in pictures.size():
			pictures[k].convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pictures[k], Rect2i(0, 0, w, h), Vector2i(k % 2 * w, k / 2 * h))
		sheet.save_png(out + "/sheet.png")
	Leave.now(self)


func _job(o: Dictionary, out: String, pictures: Array[Image]) -> void:
	var tid := String(o.get("track", "dune-sea"))
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	if o.has("weather"):
		world.set_weather(o.weather)
	if world.air != null:
		world.air._clock = float(o.get("t", "20"))
		world.air._clouds = Vector2.ONE * float(o.get("clouds", "0"))
	if o.has("fast"):  # (this machine has no graphics card)
		world.env.ssao_enabled = false
		get_root().msaa_3d = Viewport.MSAA_DISABLED
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		world.sun.directional_shadow_max_distance = 90.0
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var view: String = o.get("view", "chase")
	var cars: Array[CarModel] = []
	for k in 1 + int(o.get("field", "0")):
		var m := CarModel.new(o.get("car", "racer"), {} if k == 0 else {"rival": true, "color": Color.from_hsv(k * 0.27, 0.7, 0.7)})
		world.add_child(m)
		cars.append(m)
	cam.follow(cars[0])
	if view in ["bonnet", "cockpit"]:
		cam.view = view
	var v := float(o.get("speed", "35"))
	var secs := float(o.get("secs", "2.5"))
	var off := float(o.get("off", "0"))
	for sp in String(o.get("spots", "300")).split(","):
		var s1 := float(sp)
		var steps := roundi(secs * 60.0)
		var st := {}
		for m in cars:
			m.reset_effects()
		for f in steps:
			for k in cars.size():
				var s := s1 - v * (steps - 1 - f) / 60.0 + k * 16.0
				var i := track.wrap(floori(s / track.seg_len))
				var j := track.wrap(i + 1)
				var u := fposmod(s / track.seg_len, 1.0)
				var lat := off + (0.0 if k == 0 else (2.2 if k % 2 == 0 else -2.0))
				var x := lerpf(track.px[i], track.px[j], u) + lerpf(track.nx[i], track.nx[j], u) * lat
				var z := lerpf(track.pz[i], track.pz[j], u) + lerpf(track.nz[i], track.nz[j], u) * lat
				var y := lerpf(track.py[i], track.py[j], u)
				if absf(lat) > track.hw[i] and track.land != null:
					y = track.land.height(x, z)
				var h := lerp_angle(track.heading(i), track.heading(j), u)
				st = {"x": x, "y": y, "z": z, "yaw": h + float(o.get("slip", "0")) * 0.25, "vx": sin(h) * v, "vz": cos(h) * v, "speed": v, "forward_speed": v, "idx": i,
					"throttle": 1.0, "grounded": true, "slip": float(o.get("slip", "0")), "gear": 3, "rpm": 6400.0}
				cars[k].update(st, null, 1.0, 1.0 / 60.0, track)
				if k == 0:
					if f == 0:
						cam.snap(st, track)
					cam.update(cars[0].pose if cam.in_car() else st, 1.0 / 60.0, track)
			# (the air's clock runs with the car's, so the wind carries the dust as far as it would)
			if world.air != null:
				world.air._clock += 1.0 / 60.0
				world.air._cam_vel = Vector3(st.vx, 0.0, st.vz)
				world.air._cam_at = cam.global_position
		if view == "side" or view == "ahead":
			var c := cars[0].position
			var h2 := cars[0].rotation.y
			var a := h2 + (deg_to_rad(float(o.get("from", "120"))) if view == "side" else 0.35)
			var d := float(o.get("dist", "11"))
			cam.fov = float(o.get("fov", "60"))
			var eye := c + Vector3(sin(a) * d, 1.7, cos(a) * d)
			if track.land != null:
				eye.y = maxf(eye.y, track.land.height(eye.x, eye.z) + 1.5)
			cam.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(c + Vector3(0, 0.9, 0) - Vector3(sin(h2), 0, cos(h2)) * 3.0)
		for m in cars: # (hide=dust,skids,clods: to see which is which)
			for nm: String in String(o.get("hide", "")).split(",", false):
				var fx: Variant = m.get(nm)
				if fx != null:
					fx.node.visible = false
		for f in int(o.get("frames", "2")):
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/%s_%s_%s.png" % [out, tid, sp, o.get("tag", view)]
		var img := get_root().get_texture().get_image()
		img.save_png(file)
		pictures.append(img)
		var r := world.render_stats()
		print("%s: %d calls, %d triangles seen; dust %s, spray %s" % [file, r.visible_calls, r.visible_primitives,
			cars[0].dust.alive if cars[0].dust != null else -1, cars[0].spray.alive if cars[0].spray != null else -1])
	get_root().remove_child(world)
	world.free()

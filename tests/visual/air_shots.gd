extends SceneTree
## air_shots.gd (v8.2): light, sky, haze, weather and what falls, of several tracks in one go, on one sheet.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --fixed-fps 60 --path . --resolution 960x540 \
##       --script res://tests/visual/air_shots.gd -- tracks=monsoon-trail,summit-rush spots=~60,~900 fast out=/tmp/air
##
## The car really moves between the frames, so that rain and snow lean as they do in a race (with --fixed-fps 60: a frame counts as 1/60 s
## however long it takes to draw). Spots: ~S behind the car S m from the line; @S+LEFT+UP+YAW+PITCH: free, looking along the road turned by YAW.
## Options: weather, quality, layers, view=chase|bonnet|cockpit, speed (40), frames (3), car, clouds=m (where the cloud shadows have come to),
## t=s (the air's clock), fast (no SSAO, no MSAA, small shadows), msaa=0|2|4, cols (2), fov.

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out: String = o.get("out", "/tmp/air")
	DirAccess.make_dir_recursive_absolute(out)
	if o.has("layers"):
		RealTrack.only = String(o.layers).split(",")
	var pictures: Array[Image] = []
	for tid in String(o.get("tracks", "monsoon-trail")).split(","):
		await _track(tid, o, out, pictures)
	if pictures.size() > 1:
		var cols := mini(int(o.get("cols", "2")), pictures.size())
		var w := pictures[0].get_width()
		var h := pictures[0].get_height()
		var sheet := Image.create_empty(w * cols, h * ceili(pictures.size() / float(cols)), false, Image.FORMAT_RGB8)
		for k in pictures.size():
			pictures[k].convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pictures[k], Rect2i(0, 0, w, h), Vector2i(k % cols * w, k / cols * h))
		sheet.save_png(out + "/sheet.png")
	Leave.now(self)


func _track(tid: String, o: Dictionary, out: String, pictures: Array[Image]) -> void:
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	if o.has("weather"):
		world.set_weather(o.weather)
	if world.air != null:
		world.air._clock = float(o.get("t", "20"))
		world.air._clouds = Vector2.ONE * float(o.get("clouds", "0"))
	if o.has("fast"):
		world.env.ssao_enabled = false
		get_root().msaa_3d = Viewport.MSAA_DISABLED
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		world.sun.directional_shadow_max_distance = 90.0
	if o.has("msaa"):
		get_root().msaa_3d = {"0": Viewport.MSAA_DISABLED, "2": Viewport.MSAA_2X, "4": Viewport.MSAA_4X}[o.msaa]
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car: CarModel = null
	if String(o.get("car", "racer")) != "none":
		car = CarModel.new(o.get("car", "racer"))
		world.add_child(car)
		cam.follow(car)
		cam.view = o.get("view", "chase")
	var v := float(o.get("speed", "40"))
	var frames := int(o.get("frames", "3"))
	for sp in String(o.get("spots", "~900")).split(","):
		var free := sp.begins_with("@")
		var q := sp.substr(1).split_floats("+")
		for f in frames:
			var s := q[0] - v * (frames - 1 - f) / 60.0
			var i := track.wrap(floori(s / track.seg_len))
			var j := track.wrap(i + 1)
			var u := fposmod(s / track.seg_len, 1.0)
			var h := lerp_angle(track.heading(i), track.heading(j), u)
			var p := Vector3(lerpf(track.px[i], track.px[j], u), lerpf(track.py[i], track.py[j], u), lerpf(track.pz[i], track.pz[j], u))
			var st := {"x": p.x, "y": p.y, "z": p.z, "yaw": h, "vx": sin(h) * v, "vz": cos(h) * v, "speed": v, "forward_speed": v, "idx": i,
				"throttle": 1.0, "grounded": true, "gear": 4, "rpm": 6400.0}
			if car != null:
				car.update(st, null, 1.0, 1.0 / 60.0, track)
			if free:
				var w := track.heading(i) + deg_to_rad(q[3] if q.size() > 3 else 0.0)
				var e := deg_to_rad(q[4] if q.size() > 4 else 0.0)
				cam.fov = float(o.get("fov", "60"))
				var eye := p + Vector3(track.nx[i] * q[1], q[2], track.nz[i] * q[1])
				cam.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(eye + Vector3(sin(w) * cos(e), sin(e), cos(w) * cos(e)))
			else:
				if f == 0:
					cam.snap(st, track)
				cam.update(car.pose if car != null and cam.in_car() else st, 1.0 / 60.0, track)
			await process_frame
		await RenderingServer.frame_post_draw
		var img := get_root().get_texture().get_image()
		var file := "%s/%s_%s%s.png" % [out, tid, sp.replace("@", "at").replace("~", ""), "_" + String(o.tag) if o.has("tag") else ""]
		img.save_png(file)
		pictures.append(img)
		var r := world.render_stats()
		print("%s: %d calls, %d triangles seen" % [file, r.visible_calls, r.visible_primitives])
	get_root().remove_child(world)
	world.free()

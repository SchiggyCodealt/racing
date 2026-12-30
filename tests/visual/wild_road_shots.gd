extends SceneTree
## wild_road_shots.gd (v8.2): pictures of the off-road tracks' roads, from the chase camera, standing and close up.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 960x540 \
##       --script res://tests/visual/wild_road_shots.gd -- track=pine-ridge spots=400,900 out=/tmp/road
##
## spots, by commas: S = behind the car at S m from the first sample; S+LAT+UP+YAW+PITCH = standing: S m, LAT m left of
## the middle, UP m above the road, YAW degrees off its direction, PITCH degrees down.
## Options: track (several by commas: spots of each separated by /), layers=land,road,trackside (all), light=<another theme>,
## weather=clear|rain|..., wet=0..1, quality=high,
## car=racer|none, speed=m/s, fov=60, frames=3, hit=1 (a car runs through the signs first), cp=1 (gate colours), out=folder.
## ground=1: the first plain land gets about the colour of the place's own ground, so the road can be judged against it.
## fast=1: no smoothing, no soft shade, a near shadow only: for trying things out.
## count=road,trackside: prints what these layers draw in each view (the view with and without them; no pictures).
## Prints what each picture draws: the camera's pass and the shadows'.

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")
const GROUND := {"alpine": 0x6b6a3a, "pass": 0x68654a, "desert": 0xb0744a, "canyon": 0xac6c44, "autumn": 0x6c6a38, "arctic": 0xe8ecf2, "highland": 0x656a38,
	"pinewood": 0x72723e, "dunes": 0xcfa76f, "frozen": 0xe8ecf2, "jungle": 0x506a30}


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RealTrack.only = String(o.get("layers", "land,road,trackside")).split(",") if o.get("layers", "") != "all" else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(o.get("out", "/tmp/road"))
	var spots := String(o.get("spots", "300")).split("/")
	var ids := String(o.get("track", "pine-ridge")).split(",")
	for k in ids.size():
		await _track(o, ids[k], spots[mini(k, spots.size() - 1)].split(","))
	Leave.now(self)


func _track(o: Dictionary, tid: String, spots: PackedStringArray) -> void:
	var out: String = o.get("out", "/tmp/road")
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	if o.has("light"):
		world.set_theme(o.light, Site.of(track))
	if o.has("weather"):
		world.set_weather(o.weather)
	if o.has("ground"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.hex((int(GROUND.get(track.theme, 0x6b6a3a)) << 8) | 255)
		m.albedo_texture = load("res://assets/real/tex/wr_gravel/albedo.jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 3.1
		m.albedo_color *= 1.35
		m.roughness = 1.0
		for n in world.track_node.get_node("land").get_children():
			if n is MeshInstance3D:
				n.material_override = m
	if o.has("fast"):  # (this machine has no graphics card)
		world.env.ssao_enabled = false
		get_root().msaa_3d = Viewport.MSAA_DISABLED
		get_root().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		world.sun.directional_shadow_max_distance = 90.0
	print("%s layers ms: " % tid, world.track_node.stats.get("layers_ms", {}), " ", world.track_node.stats.get("road_ms", {}))
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car: CarModel = null
	if String(o.get("car", "racer")) != "none":
		car = CarModel.new(o.get("car", "racer"))
		world.add_child(car)
		cam.follow(car)
	if o.has("cp"):
		for k in track.cp_samples.size():
			world.set_checkpoint_state(k, o.cp if String(o.cp).length() > 1 else ["next", "passed", "idle"][k % 3])
	if o.has("hit"):
		# a car goes along both edges, 1.2 m outside
		for i in range(0, track.count, 1):
			for s: float in [1.0, -1.0]:
				var lat := s * (track.hw[i] + float(o.hit))
				world.track_node.touch(Vector3(track.px[i] + track.nx[i] * lat, track.py[i], track.pz[i] + track.nz[i] * lat), Vector3(track.tx[i], 0, track.tz[i]) * 25.0)
		if world.track_node.cones != null:
			for k in range(0, world.track_node.cones.count(), 2):
				world.track_node.knock_cone(k, track.tx[world.track_node.cones.sample[k]] * 20.0, track.tz[world.track_node.cones.sample[k]] * 20.0)
	for nm in spots:
		var q := nm.trim_prefix("~").split_floats("+")
		var i := track.wrap(roundi(q[0] / track.seg_len))
		var yaw := track.heading(i)
		var v := float(o.get("speed", "35"))
		var state := {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": yaw, "vx": sin(yaw) * v, "vz": cos(yaw) * v,
			"speed": v, "forward_speed": v, "idx": i, "throttle": 1.0, "grounded": true, "steer_angle": 0.0, "gear": 4, "rpm": 6000.0}
		if q.size() == 1:
			cam.snap(state, track)
		for f in int(o.get("frames", "2")):
			if car != null:
				car.update(state, null, 1.0, 1.0 / 60.0, track)
				car.visible = q.size() == 1
			if q.size() > 1:
				cam.fov = float(o.get("fov", "60"))
				var w := yaw + deg_to_rad(q[3] if q.size() > 3 else 0.0)
				var p := Vector3(track.px[i] + track.nx[i] * q[1], track.py[i] + q[2], track.pz[i] + track.nz[i] * q[1])
				cam.global_transform = Transform3D(Basis.IDENTITY, p).looking_at(p + Vector3(sin(w), -tan(deg_to_rad(q[4] if q.size() > 4 else 0.0)), cos(w)))
			if o.has("wet"):  # (the air sets it every frame)
				RenderingServer.global_shader_parameter_set("real_wet", float(o.wet))
			await process_frame
		await RenderingServer.frame_post_draw
		var r := world.render_stats()
		if o.has("count"):
			for l in String(o.count).split(","):
				var root := world.track_node.get_node(NodePath(l)) as Node3D
				root.visible = false
				for f in 2:
					await process_frame
				await RenderingServer.frame_post_draw
				var u := world.render_stats()
				root.visible = true
				print("%s %s %s: %d calls %d triangles, shadows %d / %d" % [tid, nm, l, r.visible_calls - u.visible_calls, r.visible_primitives - u.visible_primitives,
					r.shadow_calls - u.shadow_calls, r.shadow_primitives - u.shadow_primitives])
			continue
		var file := "%s/%s_%s.png" % [out, o.get("name", tid), nm.replace("+", "_").replace("~", "")]
		get_root().get_texture().get_image().save_png(file)
		print("%s: seen %d calls %d triangles, shadows %d / %d" % [file, r.visible_calls, r.visible_primitives, r.shadow_calls, r.shadow_primitives])
	world.free()

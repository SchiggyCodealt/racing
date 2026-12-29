extends SceneTree
## car_sheet.gd: one car from several sides on one contact sheet, under the realistic sky's picture (no track, no World):
## for judging a car's model and materials (world/car_real.gd).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 640x400 --script res://tests/visual/car_sheet.gd -- \
##       car=racer views=front34,rear34,eye,wheel cols=2 out=/tmp/car/sheet.png
##
## Options: car; views: front34 rear34 side front rear top low chase eye down hands wheel rwheel nose tail engine driver mirror; eyel eyer eyed eyeu (the driver's looks aside, down, up);
## x:y:z:tx:ty:tz:fov (a camera of your own);
## cockpit bonnet (the game's own cameras: world/car_views.gd);
## up=3,3,..(upgrade levels) looks=paint,livery,glow ghost=1 detail=0|1 rival=1 steer=rad brake=1 boost=1 celebrate=s
## speed=m/s sun=0.. (its energy) dirt=0..1 fov.

const Leave = preload("res://game/leave.gd")
const CarViews = preload("res://world/car_views.gd")
const VIEWS := {
	"front34": [Vector3(3.5, 1.55, 4.9), Vector3(0, 0.42, 0.15), 36.0], "rear34": [Vector3(-3.3, 1.75, -5.0), Vector3(0, 0.45, -0.2), 36.0],
	"side": [Vector3(7.5, 0.95, 0), Vector3(0, 0.5, 0), 36.0], "front": [Vector3(0, 0.9, 7.0), Vector3(0, 0.5, 0), 28.0], "rear": [Vector3(0, 1.1, -7.0), Vector3(0, 0.55, 0), 28.0],
	"top": [Vector3(0, 7.5, 0.05), Vector3(0, 0, 0), 38.0], "low": [Vector3(2.2, 0.35, 3.9), Vector3(0.1, 0.42, 0.6), 44.0], "chase": [Vector3(0, 2.6, -6.6), Vector3(0, 0.9, 2.0), 60.0],
	"down": [Vector3(0, 1.0, -0.42), Vector3(0, 0.62, 0.1), 74.0], "hands": [Vector3(0.45, 1.05, -0.35), Vector3(0.1, 0.70, 0.05), 40.0],
	"wheel": [Vector3(2.3, 0.62, 1.9), Vector3(0.9, 0.38, 1.4), 32.0], "rwheel": [Vector3(2.4, 0.75, -2.2), Vector3(0.9, 0.42, -1.4), 34.0],
	"nose": [Vector3(1.3, 0.95, 3.6), Vector3(0.45, 0.38, 2.0), 38.0], "tail": [Vector3(-1.0, 0.75, -4.0), Vector3(-0.2, 0.5, -2.2), 40.0],
	"engine": [Vector3(1.6, 1.9, -2.6), Vector3(0.1, 0.8, -1.2), 40.0], "driver": [Vector3(1.15, 1.45, 1.05), Vector3(0, 0.80, -0.25), 34.0], "mirror": [Vector3(0.35, 1.0, -0.5), Vector3(0.7, 0.8, 0.5), 44.0],
}

const EYES := {"eye": Vector3(0, -0.16, 1.0), "eyel": Vector3(0.87, -0.2, 0.5), "eyer": Vector3(-0.87, -0.2, 0.5), "eyed": Vector3(0, -0.8, 0.6), "eyeu": Vector3(0, 0.5, 0.86)} # what the driver sees


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	var pan := PanoramaSkyMaterial.new()
	pan.panorama = load("res://assets/real/sky/riviera.hdr")
	env.sky.sky_material = pan
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = float(o.get("exposure", "1.0"))
	env.ssao_enabled = o.has("ssao")
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, 35, 0)
	sun.light_energy = float(o.get("sun", "2.2"))
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 25.0
	root.add_child(sun)
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	pad.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.19, 0.19, 0.195)
	mat.roughness = 0.9
	pad.material_override = mat
	root.add_child(pad)
	var ints := func(s: String) -> Array: return Array(s.split(",", false)).map(func(x: String) -> int: return int(x))
	var opts := {"ghost": o.has("ghost"), "rival": o.has("rival"), "levels": ints.call(String(o.get("up", "")))}
	if o.has("detail"):
		opts["detail"] = int(o["detail"])
	if o.has("looks"):
		var l: Array = ints.call(o["looks"])
		opts["looks"] = {"paint": l[0], "livery": l[1], "glow": l[2]}
	if o.has("ghost"):
		opts["color"] = Color("#8fd6ff")
	var t0 := Time.get_ticks_usec()
	var car := CarModel.new(o.get("car", "racer"), opts)
	print("built in ", (Time.get_ticks_usec() - t0) / 1000, " ms, ", car.triangles(), " triangles")
	car.dirt = float(o.get("dirt", "-1"))
	root.add_child(car)
	if o.has("fine"):
		car.opaque_mesh.lod_bias = float(o["fine"])
	var sp := float(o.get("speed", "0"))
	for f in 40:
		var st := {"x": 0.0, "y": 0.0, "z": 0.0, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "steer_angle": float(o.get("steer", "0")), "wheel_rot": 0.7, "speed": sp, "forward_speed": sp,
			"side_speed": 0.0, "vx": 0.0, "vz": sp, "grounded": true, "slip": 0.0, "braking": o.has("brake"), "boosting": o.has("boost"), "boost": 0.7 if o.has("boost") else 0.0, "gear": 4, "rpm": 6400.0}
		car.update(st, null, 1.0, 1.0 / 60.0)
		if o.has("celebrate"):
			car.celebration = float(o["celebrate"])
	var cam := Camera3D.new()
	cam.near = 0.03
	root.add_child(cam)
	cam.make_current()
	var shots: Array[Image] = []
	for v: String in String(o.get("views", "front34,rear34,side,top")).split(","):
		var q: Array = VIEWS.get(v, [])
		if v.contains(":"): # (camera:target:field of view, seven numbers)
			var n := Array(v.split(":")).map(func(x: String) -> float: return float(x))
			q = [Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]), n[6]]
		if EYES.has(v):
			var e: Vector3 = car.rig.get("eye", Vector3(0, 0.94, -0.42))
			q = [e, e + EYES[v], 70.0]
			car.skeleton.set_bone_pose_scale(CarBuildKit.HEAD_BONE, Vector3.ONE * 0.001) # (inside the helmet)
		car.view = CarViews.clean(v)
		if car.view != "chase":
			cam.fov = float(o.get("fov", str(CarViews.fov_of(v, sp))))
			var seat := CarViews.new(car.car_id, car.rig, car.levels)
			for i in 60: # (the head has settled)
				cam.global_transform = seat.pose(v, car.feel(), 1.0 / 60.0)
		else:
			cam.fov = float(o.get("fov", str(q[2])))
			cam.look_at_from_position(q[0], q[1], Vector3.UP if v != "top" else Vector3.BACK)
		for i in int(o.get("frames", "4")):
			await process_frame
		await RenderingServer.frame_post_draw
		print(v, ": ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " triangles, ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " calls")
		shots.append(root.get_texture().get_image())
	var cols := mini(int(o.get("cols", "2")), shots.size())
	var s := shots[0].get_size()
	var sheet := Image.create(s.x * cols, s.y * ((shots.size() + cols - 1) / cols), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols * s.x, i / cols * s.y))
	sheet.save_png(o.get("out", "/tmp/car/sheet.png"))
	Leave.now(self)


const CarBuildKit = preload("res://world/car_kit.gd")

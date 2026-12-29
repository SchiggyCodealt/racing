extends SceneTree
## car_views.gd: what a driver sees: a car driven by the track's AI, and pictures at given places from the cameras of the game
## (world/car_views.gd, ChaseCamera), without the menu and the race display. Nothing is drawn on the way there.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 640x360 --script res://tests/visual/car_views.gd -- \
##       track=monaco car=racer at=1190,1640 views=cockpit,bonnet quality=high out=/tmp/views/sheet.png
##
## Options: at (metres from the line), views (chase bonnet cockpit), cols=2 up=3,3,..(upgrade levels) looks=paint,livery,glow
## still=1 (ChaseCamera.reduce_motion) frames=4 (drawn before each picture). Prints speed, steering and the camera's move.

const Leave = preload("res://game/leave.gd")
const AiLink := preload("res://game/ai_link.gd")
const PlayMode := preload("res://modes/play_mode.gd")
const STEP := 1.0 / 60.0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func _run() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var tid: String = o.get("track", "monaco")
	var cid: String = o.get("car", "racer")
	ChaseCamera.reduce_motion = o.has("still")
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	root.add_child(world)
	var ints := func(s: String) -> Array: return Array(s.split(",", false)).map(func(x: String) -> int: return int(x))
	var opts := {"levels": ints.call(String(o.get("up", "")))}
	if o.has("looks"):
		var l: Array = ints.call(o["looks"])
		opts["looks"] = {"paint": l[0], "livery": l[1], "glow": l[2]}
	var model := CarModel.new(cid, opts)
	world.add_child(model)
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.set_track(track)
	cam.follow(model)
	cam.make_current()
	var spec: CarSpec = Opponents.spec(cid)
	var ai: Object = AiLink.driver(AiLink.clone_net(AiLink.opponent(tid, cid).net), INF, track, spec)
	var car := Car.new(track, track.start_idx, spec)
	var race := RaceState.new(track)
	var prev := {}
	cam.snap(car, track)
	var shots: Array[Image] = []
	for at: String in String(o.get("at", "1190,1640")).split(",", false):
		var to := track.start_idx + float(at) / track.seg_len
		var n := 0
		while car.prog < to and n < 60 * 300:
			n += 1
			PlayMode._store_pose(prev, car)
			car.step(track, ai.call("drive", track, car, race), STEP)
			race.update(car, STEP)
			model.update(car, prev, 1.0, STEP, track)
			cam.update(model.pose, STEP, track)
		for v: String in String(o.get("views", "cockpit,bonnet")).split(",", false):
			cam.view = v
			for i in 60: # (the head has settled in this corner)
				cam.update(model.pose, STEP, track)
			RenderingServer.render_loop_enabled = true
			for i in int(o.get("frames", "4")):
				await process_frame
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
			RenderingServer.render_loop_enabled = false
			print("%s m, %s: %.0f km/h, wheels %.2f rad, camera at %s" % [at, v, car.speed * 3.6, model.feel().steer, model.global_transform.affine_inverse() * cam.global_position])
	var cols := mini(int(o.get("cols", "2")), shots.size())
	var s := shots[0].get_size()
	var sheet := Image.create(s.x * cols, s.y * ((shots.size() + cols - 1) / cols), false, shots[0].get_format())
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, s), Vector2i(i % cols * s.x, i / cols * s.y))
	sheet.save_png(o.get("out", "/tmp/views.png"))
	RenderingServer.render_loop_enabled = true
	Leave.now(self)

extends SceneTree
## wild_live.gd (v8.2): keeps an off-road track open and takes pictures on demand, with the wild plants made anew each time: a second instead of minutes.
##   xvfb-run ... godot --path . --resolution 960x540 --script res://tools/real/plants/wild_live.gd &
##   echo "track=pine-ridge spots=~900,@900+20+1.5+40 out=/tmp/x" > /tmp/plants/live/cmd      then wait for /tmp/plants/live/done
## Keys: track, spots (as tests/visual/real_shots.gd), out, quality; plants=1: read the shaders, models and places again from the disk; tex=1: the
## leaves' pictures too (from the PNG, no import needed); size=640x360; count=1: calls and triangles of the plants alone; fov=30: closer to it; quit=1.

const RealTrack = preload("res://world/real/real_track.gd")
const DIR := "/tmp/plants/live/"
const WILD := "res://assets/real/models/plants/wild/"

var world: World
var track: BuiltTrack
var cam: ChaseCamera
var car: CarModel
var tid := ""
var tex := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	OS.low_processor_usage_mode = true # (idle between two commands)
	OS.low_processor_usage_mode_sleep_usec = 60000
	while true:
		if not FileAccess.file_exists(DIR + "cmd"):
			await create_timer(0.3).timeout
			continue
		var line := FileAccess.get_file_as_string(DIR + "cmd").strip_edges()
		DirAccess.remove_absolute(DIR + "cmd")
		var o := {}
		for a in line.split(" ", false):
			var kv := a.split("=", true, 1)
			o[kv[0]] = kv[1] if kv.size() > 1 else "1"
		if o.has("quit"):
			break
		var said: PackedStringArray = await run(o)
		var f := FileAccess.open(DIR + "done", FileAccess.WRITE)
		f.store_string("\n".join(said) + "\n")
		f.close()
	load("res://game/leave.gd").now(self)


func run(o: Dictionary) -> PackedStringArray:
	var said := PackedStringArray()
	RenderingServer.render_loop_enabled = true
	if o.has("layers"):
		RealTrack.only = String(o.layers).split(",")
	if String(o.get("track", tid)) != tid:
		if world != null:
			world.queue_free()
			await process_frame
		tid = o.track
		track = Tracks.build(tid)
		world = World.build(track, o.get("quality", "high"))
		world.auto_quality = false
		get_root().add_child(world)
		cam = ChaseCamera.new()
		world.add_child(cam)
		cam.make_current()
		car = CarModel.new("racer")
		world.add_child(car)
		cam.follow(car)
		said.append("layers ms: %s" % world.track_node.stats.get("layers_ms", {}))
	if o.has("plants") or o.has("tex"):
		_again(o.has("tex"))
	if o.has("quality"):
		world.quality = o.quality
		world._apply_quality()
	var out: String = o.get("out", "/tmp/plants/live")
	DirAccess.make_dir_recursive_absolute(out)
	if o.has("size"):
		get_root().size = Vector2i(int(String(o.size).get_slice("x", 0)), int(String(o.size).get_slice("x", 1)))
	for nm in String(o.get("spots", "")).split(",", false):
		var spot := []
		var state := {}
		var chase := nm.begins_with("~")
		var i := 0
		if nm.begins_with("@"):
			var q := nm.substr(1).split_floats("+")
			i = track.wrap(roundi(q[0] / track.seg_len))
			var p := Vector3(track.px[i] + track.nx[i] * q[1], track.py[i] + q[2], track.pz[i] + track.nz[i] * q[1])
			var site := Site.of(track)
			p.y = site.height(p.x, p.z) + q[2]
			var w := track.heading(i) + deg_to_rad(q[3] if q.size() > 3 else 0.0)
			spot = [p, p + Vector3(sin(w) * 50.0, (q[4] if q.size() > 4 else 0.0), cos(w) * 50.0)]
			state = {"x": track.px[0], "y": track.py[0], "z": track.pz[0], "yaw": track.heading(0), "speed": 0.0, "idx": 0, "grounded": true}
		else:
			i = track.wrap(roundi(float(nm.substr(1)) / track.seg_len))
			var yaw := track.heading(i)
			state = {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": yaw, "vx": sin(yaw) * 40.0, "vz": cos(yaw) * 40.0,
				"speed": 40.0, "forward_speed": 40.0, "idx": i, "throttle": 1.0, "grounded": true, "steer_angle": 0.0, "braking": false, "gear": 4, "rpm": 6400.0}
			cam.snap(state, track)
		var frames := int(o.get("frames", "3"))
		for f in frames: # (only the last one is drawn)
			RenderingServer.render_loop_enabled = f == frames - 1
			car.update(state, null, 1.0, 1.0 / 60.0, track)
			if not chase:
				cam.fov = float(o.get("fov", "60"))
				cam.global_transform = Transform3D(Basis.IDENTITY, spot[0]).looking_at(spot[1])
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [out, nm.replace("@", "at").replace("~", "chase").replace("+", "_")]
		get_root().get_texture().get_image().save_png(file)
		var r := world.render_stats()
		said.append("%s: seen %d / %d, shadows %d / %d" % [file, r.visible_calls, r.visible_primitives, r.shadow_calls, r.shadow_primitives])
		print(said[-1])
		if o.has("count"): # (once more without the plants: what they alone take)
			var plants: Node3D = world.track_node.get_node("plants")
			plants.visible = false
			await process_frame
			await RenderingServer.frame_post_draw
			var q := world.render_stats()
			plants.visible = true
			said.append("   plants alone: seen %d / %d, shadows %d / %d" % [r.visible_calls - q.visible_calls, r.visible_primitives - q.visible_primitives,
				r.shadow_calls - q.shadow_calls, r.shadow_primitives - q.shadow_primitives])
			print(said[-1])
	RenderingServer.render_loop_enabled = false
	return said


## The plants' layer once more, from what lies on the disk now.
func _again(pictures: bool) -> void:
	var node: Node3D = world.track_node
	for f in ["plants.gdshader", "plants_far.gdshader", "plants_grass.gdshader", "plants_rock.gdshader"]:
		var s: Shader = load("res://world/wild/" + f)
		var code := FileAccess.get_file_as_string("res://world/wild/" + f)
		if s.code != code:
			s.code = code
	for f in ["plants_view.gd", "plants_grass.gd", "plants_push.gd", "plants.gd"]:
		var s: GDScript = load("res://world/wild/" + f)
		var code := FileAccess.get_file_as_string("res://world/wild/" + f)
		if s.source_code != code:
			s.source_code = code
			s.reload(true)
	var old := node.get_node_or_null("plants")
	if old != null:
		node.touchers.clear()
		node.remove_child(old)
		old.free()
	for f in DirAccess.get_files_at(WILD):
		if f.ends_with(".res"):
			ResourceLoader.load(WILD + f, "", ResourceLoader.CACHE_MODE_REPLACE)
	var plants: GDScript = load("res://world/wild/plants.gd")
	plants._kit.clear()
	plants.build(node, Site.of(track), null)
	if pictures or not tex.is_empty():
		if pictures:
			tex.clear()
			for n in ["leaves_albedo", "leaves_normal", "far_albedo", "far_normal"]:
				tex[n] = _picture(n)
		_swap(node.get_node("plants"))
	plants.apply_quality(node, load("res://world/themes.gd").get_quality(world.quality))


func _swap(root: Node) -> void:
	var mats: Array = root.get_meta("mats").values()
	mats.append(root.get_meta("far_mat"))
	mats.append(root.get_meta("far_mat").get_meta("bush"))
	if root.has_node("grass"):
		mats.append(root.get_node("grass")._mat)
	for m: ShaderMaterial in mats:
		for n: String in tex:
			if m.get_shader_parameter(n.replace("leaves", "leaf")) != null:
				m.set_shader_parameter(n.replace("leaves", "leaf"), tex[n])


func _picture(n: String) -> Texture:
	var im := Image.load_from_file(ProjectSettings.globalize_path(WILD + n + ".png"))
	im.convert(Image.FORMAT_RGBA8)
	if n.begins_with("far"):
		im.generate_mipmaps()
		return ImageTexture.create_from_image(im)
	var t := FileAccess.get_file_as_string(WILD + n + ".png.import")
	var w := int(t.get_slice("slices/horizontal=", 1).get_slice("\n", 0))
	var h := int(t.get_slice("slices/vertical=", 1).get_slice("\n", 0))
	var s := im.get_width() / w
	var list: Array[Image] = []
	for k in w * h:
		var a := im.get_region(Rect2i((k % w) * s, (k / w) * s, s, s))
		a.generate_mipmaps()
		list.append(a)
	var out := Texture2DArray.new()
	out.create_from_images(list)
	return out

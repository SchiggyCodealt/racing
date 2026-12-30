extends SceneTree
## wild_shots.gd (v8.2): pictures of the wild lands (docs/3d-offroad.md), several tracks and lights in one go.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 960x540 \
##       --script res://tests/visual/wild_shots.gd -- track=hairpin-valley,dune-sea spots=@300+12+1.5+40 light=low out=/tmp/shots
##
## Options (key=value): track (one or more, or all); spots: @S+LEFT+UP+YAW+PITCH, S m from the line (or 0.35 = share of the lap),
## LEFT m left of the middle, UP m over the ground there, YAW degrees off the road's direction (+ = left); free=x,y,z,lookx,looky,lookz;
## layers=land,road; quality=high; car=racer|none (chase view: spots=chase@S); fov=70 (as the chase camera);
## haze=0 (without the air's haze); light=theme (what themes.gd says) | day | low | night; weather=clear|rain|...; sun=ELEVATION,AZIMUTH; exposure=x; frames=4; out=folder.

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")
const Air_ = preload("res://world/real/air.gd")

var o := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var out: String = o.get("out", "/tmp/shots")
	DirAccess.make_dir_recursive_absolute(out)
	if o.has("layers"):
		RealTrack.only = String(o.layers).split(",")
	var ids := String(o.get("track", "hairpin-valley")).split(",")
	if ids[0] == "all":
		ids = PackedStringArray()
		for d: Dictionary in Tracks.defs():
			if Land.kind(String(d.get("site", ""))) == "wild":
				ids.append(d.id)
	for tid in ids:
		await _one(tid, out)
	print("graphics memory: %d MB (textures %d, meshes %d)" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])
	Leave.now(self)


func _one(tid: String, out: String) -> void:
	var track := Tracks.build(tid)
	var site := Site.of(track)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	_light(world, site)
	if o.has("haze") and world.env != null: # haze=0: without the air's haze and mist
		world.env.fog_enabled = false
		world.env.volumetric_fog_enabled = false
	print(tid, " layers ms: ", world.track_node.stats.get("layers_ms", {}))
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car: CarModel = null
	if String(o.get("car", "none")) != "none":
		car = CarModel.new(o.car)
		world.add_child(car)
		cam.follow(car)
	var names := String(o.get("spots", "@0.1+0+1.5")).split(",")
	if o.has("free"):
		names = PackedStringArray(["free"])
	for k in names.size():
		var nm := names[k]
		var state := {"x": track.px[0], "y": track.py[0], "z": track.pz[0], "yaw": track.heading(0), "speed": 0.0, "idx": 0, "grounded": true}
		var from := Vector3.ZERO
		var to := Vector3.FORWARD
		if nm == "free":
			var f := String(o.free).split_floats(",")
			from = Vector3(f[0], f[1], f[2])
			to = Vector3(f[3], f[4], f[5])
		else:
			var q := nm.get_slice("@", 1).split_floats("+")
			var j := track.wrap(roundi((q[0] * track.length if q[0] > 0.0 and q[0] < 1.0 else q[0]) / track.seg_len))
			var w := track.heading(j)
			if nm.begins_with("chase"):
				state = {"x": track.px[j], "y": track.py[j], "z": track.pz[j], "yaw": w, "vx": sin(w) * 40.0, "vz": cos(w) * 40.0, "speed": 40.0,
					"forward_speed": 40.0, "idx": j, "throttle": 1.0, "grounded": true, "steer_angle": 0.0, "gear": 4, "rpm": 6400.0}
				cam.snap(state, track)
			else:
				q.resize(5)
				var x := track.px[j] + track.nx[j] * q[1]
				var z := track.pz[j] + track.nz[j] * q[1]
				from = Vector3(x, maxf(site.height(x, z), track.py[j] if absf(q[1]) < track.hw[j] else -1e9) + (q[2] if q[2] > 0.0 else 1.5), z)
				w += deg_to_rad(q[3])
				to = from + Vector3(sin(w), tan(deg_to_rad(q[4])), cos(w)) * 50.0
		for f in int(o.get("frames", "4")):
			if car != null:
				car.update(state, null, 1.0, 1.0 / 60.0, track)
			if not nm.begins_with("chase"):
				cam.fov = float(o.get("fov", "70"))
				cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(to)
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/%s_%d.png" % [out, tid, k]
		get_root().get_texture().get_image().save_png(file)
		var r := world.render_stats()
		print("%s %s: seen %d calls, %d triangles; shadows %d, %d" % [file, nm, r.visible_calls, r.visible_primitives, r.shadow_calls, r.shadow_primitives])
	world.queue_free()
	await process_frame


## A light for judging the land before the place has its own (themes.gd "real"): Monaco's, or one like it.
func _light(world: World, site: Site) -> void:
	var what: String = o.get("light", "theme" if world.air != null else "day")
	if what != "theme":
		var look: Dictionary = (World.Themes.THEMES["riviera"]["real"] as Dictionary).duplicate(true)
		look.ground = {"albedo": [0.25, 0.23, 0.18], "lit": 0.8}
		look.fog = {"color": [0.78, 0.98, 1.30], "near": 500.0, "far": 30000.0, "curve": 0.55, "most": 0.9, "aerial": 0.0, "scatter": 0.10}
		look.tone.saturation = 1.12
		look.tone.contrast = 1.55
		if what == "low":
			look.sun = {"color": 0xffc890, "energy": 1.7, "elevation": 11.0, "azimuth": 318.0}
			look.sky.energy = 0.32
		elif what == "night":
			look.sun = {"color": 0xb8ccff, "energy": 0.055, "elevation": 32.0, "azimuth": 318.0}
			look.sky.energy = 0.012
			look.tone.exposure = 14.0
			look.fog.color = [0.3, 0.42, 0.8]
		if o.has("sun"):
			var s := String(o.sun).split_floats(",")
			look.sun.elevation = s[0]
			look.sun.azimuth = s[1]
		if o.has("exposure"):
			look.tone.exposure = float(o.exposure)
		if world.air != null:
			world.air.free()
		world.air = Air_.new()
		world.add_child(world.air)
		world.air.setup(world, {"real": look}, site)
		world._apply_quality()
	if o.has("weather") and world.air != null:
		world.set_weather(o.weather)

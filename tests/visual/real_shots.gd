extends SceneTree
## real_shots.gd (v8.0): pictures of a real track from the same spots every time.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 \
##       --script res://tests/visual/real_shots.gd -- track=monaco spots=start,casino out=/tmp/shots
##
## Options (key=value): track (monaco); spots (names from SPOTS, or all; or @S+LAT+UP+YAW: S m from the
## line, LAT m left, UP m high, YAW degrees off the road's direction; or ~S: behind the car there); layers=land,road,city (only these
## layers of world/real/); quality=high|...; car=racer|none; size of the window: --resolution;
## view=chase|bonnet|cockpit steer=rad brake=1 speed=m/s (the car's own cameras); free=x,y,z,lookx,looky,lookz; frames=5; out=folder. Prints each picture's draw calls and triangles.

const Leave = preload("res://game/leave.gd")
const RealTrack = preload("res://world/real/real_track.gd")
## name: [m from the start line, "chase" (behind the car)] or [camera x, y, z, look x, y, z]
const SPOTS := {
	"monaco": {
		"start": [3290.0, "chase"], "devote": [170.0, "chase"], "climb": [420.0, "chase"], "massenet": [690.0, "chase"],
		"casino": [840.0, "chase"], "mirabeau": [1060.0, "chase"], "hairpin": [1190.0, "chase"], "portier": [1370.0, "chase"],
		"tunnel": [1520.0, "chase"], "tunnel_mid": [1640.0, "chase"], "tunnel_out": [1870.0, "chase"], "chicane": [2040.0, "chase"],
		"quay": [2200.0, "chase"], "tabac": [2420.0, "chase"], "pool": [2600.0, "chase"], "rascasse": [2870.0, "chase"],
		"pits": [3090.0, "chase"],
		"harbour": [420.0, 120.0, 380.0, -120.0, 0.0, 60.0], "above": [150.0, 420.0, 520.0, 100.0, 0.0, -40.0],
		"casino_square": [235.0, 53.0, -290.0, 330.0, 50.0, -330.0], "rock": [60.0, 30.0, 330.0, -60.0, 35.0, 700.0],
		"city": [-60.0, 14.0, 20.0, -240.0, 25.0, -120.0],
	},
}


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var tid: String = o.get("track", "monaco")
	var out: String = o.get("out", "/tmp/shots")
	DirAccess.make_dir_recursive_absolute(out)
	if o.has("layers"):
		RealTrack.only = String(o.layers).split(",")
	var track := Tracks.build(tid)
	var world := World.build(track, o.get("quality", "high"))
	world.auto_quality = false
	get_root().add_child(world)
	print("layers ms: ", world.track_node.stats.get("layers_ms", {}))
	var table: Dictionary = SPOTS.get(tid, {})
	var names := PackedStringArray(table.keys()) if String(o.get("spots", "all")) == "all" else String(o.get("spots")).split(",")
	if o.has("free"):
		names = PackedStringArray(["free"])
		table = {"free": Array(String(o.free).split_floats(","))}
	var cam := ChaseCamera.new()
	world.add_child(cam)
	cam.make_current()
	var car: CarModel = null
	if String(o.get("car", "racer")) != "none":
		car = CarModel.new(o.get("car", "racer"))
		world.add_child(car)
		cam.follow(car)
		cam.view = o.get("view", "chase")
	for nm in names:
		var spot: Array = table.get(nm, [])
		var state := {}
		if nm.begins_with("@"):
			var q := nm.substr(1).split_floats("+")
			var j := track.wrap(roundi(q[0] / track.seg_len))
			var p := Vector3(track.px[j] + track.nx[j] * q[1], track.py[j] + q[2], track.pz[j] + track.nz[j] * q[1])
			var w := track.heading(j) + deg_to_rad(q[3] if q.size() > 3 else 0.0)
			spot = [p.x, p.y, p.z, p.x + sin(w) * 50.0, p.y, p.z + cos(w) * 50.0]
		if nm.begins_with("~"): # ~S: the chase camera S m from the line
			spot = [float(nm.substr(1)), "chase"]
		if spot.is_empty():
			push_error("no spot " + nm)
			continue
		if spot[1] is String:
			var i := track.wrap(roundi(float(spot[0]) / track.seg_len))
			var yaw := track.heading(i)
			var v := float(o.get("speed", "40"))
			state = {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": yaw, "vx": sin(yaw) * v, "vz": cos(yaw) * v,
				"speed": v, "forward_speed": v, "idx": i, "throttle": 1.0, "grounded": true, "steer_angle": float(o.get("steer", "0")), "braking": o.has("brake"), "gear": 4, "rpm": 6400.0}
			cam.snap(state, track)
		else:
			var i := 0
			state = {"x": track.px[i], "y": track.py[i], "z": track.pz[i], "yaw": track.heading(i), "speed": 0.0, "idx": i, "grounded": true}
		for f in int(o.get("frames", "5")):
			if car != null:
				car.update(state, null, 1.0, 1.0 / 60.0, track)
				if cam.in_car():
					cam.update(car.pose, 1.0 / 60.0, track)
			if not (spot[1] is String):
				cam.fov = 60.0
				cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(spot[0], spot[1], spot[2])).looking_at(Vector3(spot[3], spot[4], spot[5]))
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [out, nm.replace("@", "at").replace("~", "chase").replace("+", "_")]
		get_root().get_texture().get_image().save_png(file)
		var r := world.render_stats()
		print("%s: %d calls, %d triangles (seen %d / %d, shadows %d / %d)" % [file, r.calls, r.primitives, r.visible_calls, r.visible_primitives, r.shadow_calls, r.shadow_primitives])
	print("graphics memory: %d MB (textures %d, meshes %d)" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])
	Leave.now(self)

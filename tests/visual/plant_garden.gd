extends SceneTree
## plant_garden.gd (v8.0): every plant of the kit in rows on a meadow, in the light of a realistic theme.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script res://tests/visual/plant_garden.gd -- \
##       ids=date_palm,olive lod=0 dist=0 out=/tmp/garden.png quality=high
## dist: metres added to the camera's distance; lod=far: their pictures (plants_far.gdshader).

const Leave = preload("res://game/leave.gd")
const Plants = preload("res://world/real/plants.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var world := World.new()
	world.quality = o.get("quality", "high")
	get_root().add_child(world)
	world.set_theme("riviera", Site.of(Tracks.build("monaco")))
	world._apply_quality()
	if o.has("weather"):
		world.set_weather(o.weather)
	var kit: Dictionary = Plants.kit()
	var ids := PackedStringArray(kit.keys()) if not o.has("ids") else String(o.ids).split(",")
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.44, 0.3)
	gm.roughness = 1.0
	ground.material_override = gm
	world.add_child(ground)
	var rows: Array = [[], [], []]
	for id in ids:
		for v in (kit[id] as Array).size():
			var h: float = kit[id][v].h
			rows[0 if h < 3.6 else 1 if h < 9.8 else 2].append([id, v])
	var z := 0.0
	var wide := 0.0
	for r: Array in rows:
		var x := 0.0
		var xs := []
		for e: Array in r:
			var rad: float = maxf(kit[e[0]][e[1]].r, 0.8)
			x += rad * 1.15
			xs.append(x)
			x += rad * 1.15
		wide = maxf(wide, x)
		if not r.is_empty():
			z -= 1.5
		for k in r.size():
			var e: Array = r[k]
			var mi := Plants.single(e[0], e[1], String(o.get("lod", "0")))
			mi.position = Vector3(xs[k] - x * 0.5, 0.0, z)
			world.add_child(mi)
		z -= 7.0
	var cam := Camera3D.new()
	cam.fov = 45.0
	world.add_child(cam)
	var d := maxf(wide * 0.62, 8.0) + float(o.get("dist", "0"))
	cam.look_at_from_position(Vector3(0, float(o.get("up", "3")), d), Vector3(0, float(o.get("look", "4.5")), -10))
	cam.make_current()
	for f in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(String(o.get("out", "/tmp/garden.png")))
	Leave.now(self)

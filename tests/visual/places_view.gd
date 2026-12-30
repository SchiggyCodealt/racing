extends SceneTree
## places_view.gd (v8.2): the models of the wild places side by side on a plain, in the light of "riviera".
##   xvfb-run ... godot --path . --resolution 960x540 --script res://tests/visual/places_view.gd -- models=chalet_a,chalet_b biome=alpine
##       [dist=22] [height=2.2] [yaw=25 (turns the models)] [gap=4] [look=3 (m up)] [night=1] [out=/tmp/places/view/x.png] [ground=a colour]

const Kit = preload("res://world/wild/village_kit.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var world := World.new()
	get_root().add_child(world)
	world.auto_quality = false
	var track := Tracks.build("monaco")
	world.set_theme("riviera", Site.of(track))
	if o.has("night"):
		world.sun.light_energy = 0.12
		world.sun.light_color = Color(0.6, 0.75, 1.0)
		world.env.background_energy_multiplier = 0.05
		world.env.ambient_light_energy = 0.05
		world.env.fog_enabled = false
	var kit := Kit.of(o.get("biome", "alpine"))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(o.get("ground", "7d8f55" if float(kit.look.snow) < 0.5 else "e4e9f0"))
	gm.roughness = 1.0
	ground.material_override = gm
	world.add_child(ground)
	var x := 0.0
	var turn := deg_to_rad(float(o.get("yaw", "25")))
	var tris := 0
	var ids := String(o.models).split(",")
	var root := Node3D.new()
	world.add_child(root)
	var at := []
	for id in ids:
		var s: Array = Kit.info(id).size
		var w: float = (float(s[1]) - float(s[0])) * absf(cos(turn)) + (float(s[3]) - float(s[2])) * absf(sin(turn))
		x += w * 0.5
		at.append([id, x])
		x += w * 0.5 + float(o.get("gap", "4"))
	for q: Array in at:
		var paint := Color(o.get("paint", "ffffff"))
		var t := Transform3D(Basis(Vector3.UP, turn), Vector3(float(q[1]) - x * 0.5, 0.0, 0.0))
		kit.place(root, q[0], t, paint, 400.0)
		var m := Kit.mesh(q[0])
		for level in (m.get_meta_list() if m != null else []):
			if String(level).begins_with("move_"):
				var mi := MeshInstance3D.new()
				mi.mesh = m.get_meta(level)
				kit.dress(mi, mi.mesh)
				var mv: Dictionary = Kit.info(q[0]).get("move", {}).get(String(level).substr(5), {})
				var p: Array = mv.get("at", [0, 0, 0])
				mi.transform = t * Transform3D(Basis.IDENTITY, Vector3(p[0], p[1], p[2]))
				root.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = float(o.get("fov", "50"))
	world.add_child(cam)
	var d := float(o.get("dist", "22"))
	cam.look_at_from_position(Vector3(float(o.get("side", "0")), float(o.get("height", "2.2")), d), Vector3(float(o.get("side", "0")), float(o.get("look", "3")), 0.0))
	cam.make_current()
	for f in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var out: String = o.get("out", "/tmp/places/view/view.png")
	get_root().get_texture().get_image().save_png(out)
	print(out, " ", world.render_stats())
	quit()

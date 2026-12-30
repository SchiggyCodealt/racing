extends SceneTree
## wild_show.gd (v8.2): the wild plants of a place side by side in its light: near model, light model, far picture.
##   xvfb-run ... godot --path . --resolution 960x540 --script res://tools/real/plants/wild_show.gd -- track=forest-rally of=beech.0,maple.1,hazel.0.hazel out=/tmp/x.png
## of: id.variant.look, or a number: that model of the place's plants.json; lod=0|1|2|all; dist, up (m), turn: the camera; hue, tint 0..1 (else at random)

const Plants = preload("res://world/wild/plants.gd")
const RealTrack = preload("res://world/real/real_track.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	RealTrack.only = PackedStringArray(["none"])
	var track := Tracks.build(String(o.get("track", "forest-rally")))
	var world := World.build(track, "high")
	world.auto_quality = false
	get_root().add_child(world)
	var site := Site.of(track)
	var info: Dictionary = site.json("plants")
	var list := []
	for s in String(o.get("of", "0,1,2,3")).split(","):
		var q := s.split(".")
		if q.size() == 1:
			list.append(info.models[int(s)])
		else:
			var look: String = q[2] if q.size() > 2 else q[0]
			if not info.look.has(look):
				info.look[look] = info.look.values()[0]
			list.append([q[0], int(q[1]), look])
	info = info.duplicate()
	info.models = list
	if o.has("nosnow"):
		info.snow = [1e6, 20.0, 0.0]
	var far := Plants._far_mat(info)
	for m: ShaderMaterial in [far]:
		m.set_shader_parameter("from", 0.0)
		m.set_shader_parameter("shade_from", 0.0)
	var base := Vector3(0.0, 300.0, 0.0)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400.0, 400.0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color.hex(int(o.get("ground", "0x5f5a42").hex_to_int()) << 8 | 255)
	pm.material = gm
	ground.mesh = pm
	ground.position = base
	world.add_child(ground)
	var mats := {}
	var x := 0.0
	var lods := [0, 1, 2] if String(o.get("lod", "0")) == "all" else [int(o.get("lod", "0"))]
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var top := 0.0
	for i in list.size():
		var e: Array = list[i]
		var k: Dictionary = Plants.kit()[e[0]][int(e[1])]
		for l: int in lods:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = Plants._card() if l == 2 else Plants.mesh(e[0], int(e[1]), l)
			mm.instance_count = 1
			var r: float = maxf(k.r, 0.3) * 1.1
			x += r
			mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, float(o.get("rot", "0"))), Vector3(x, 0.0, 0.0)))
			x += r
			mm.set_instance_custom_data(0, Color(float(o.get("tint", str(rng.randf()))), float(o.get("hue", str(rng.randf()))), rng.randf(), i / 255.0))
			mm.custom_aabb = AABB(Vector3(-500, -10, -50), Vector3(1000, 60, 100))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			if l == 2:
				mi.material_override = far
			else:
				var m := Plants._mat(mats, info, "show%d" % l, i)
				m.set_shader_parameter("to", 0.0)
				mi.material_override = m
			mi.position = base
			world.add_child(mi)
			top = maxf(top, k.h)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	cam.fov = 45.0
	var w := maxf(x, top * 16.0 / 9.0) * 1.05
	var dist: float = float(o.get("dist", str(w * 0.68)))
	var at := base + Vector3(x * 0.5, float(o.get("look", str(top * 0.48))), 0.0)
	var a := deg_to_rad(float(o.get("turn", "0")))
	await process_frame
	cam.look_at_from_position(at + Vector3(sin(a) * dist, float(o.get("up", str(top * 0.1))), cos(a) * dist), at)
	for f in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png(o.get("out", "/tmp/plants/show.png"))
	load("res://game/leave.gd").now(self)

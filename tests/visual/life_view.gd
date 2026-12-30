extends SceneTree
## life_view.gd (v8.2): people and animals of the wild tracks on a plain, near by.
##   ... --script res://tests/visual/life_view.gd -- what=people|animals [set=cold|cool|warm|sand|rain] [biome=alpine] [dist=6] [height=1.5] [car=1] [out=x.png]

const Crowd = preload("res://world/real/life_crowd.gd")
const Folk = preload("res://world/wild/life_folk.gd")
const Beasts = preload("res://world/wild/life_beasts.gd")


func _initialize() -> void:
	var o := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var world := World.new()
	get_root().add_child(world)
	world.auto_quality = false
	var mona := Tracks.build("monaco")
	world.set_theme("riviera", Site.of(mona))
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(o.get("ground", "7d8f55"))
	gm.roughness = 1.0
	ground.material_override = gm
	world.add_child(ground)
	var dist := float(o.get("dist", "6"))
	if o.get("what", "people") == "people":
		var f := Folk.new()
		f.crowd = Crowd.new(Folk.DIR)
		f.rng.seed = int(o.get("seed", "3"))
		f.kit = Crowd.kit(Folk.DIR)
		for i in (f.kit.looks as Array).size():
			f.looks[f.kit.looks[i]] = i
		for i in (f.kit.clips as Array).size():
			f.clips[f.kit.clips[i]] = i
		var flat := Flat.new()
		f.site = flat
		f.set_name = o.get("set", "cool")
		var acts := ["fan", "fan", "talk", "fan", "marshal", "photo", "fan", "work", "talk", "mech"]
		for i in 20:
			f.person(Vector2((i % 10 - 4.5) * 0.95 + 0.4 * (i / 10), -(i / 10) * 1.3), 0.25 * sin(i * 3.0), acts[(i + i / 10) % 10])
		if o.has("flags"):
			Crowd.always = 1.0
		f.crowd.done()
		world.add_child(f.crowd)
		if o.has("car"):
			f.crowd.cars(PackedVector4Array([Vector4(0.0, 0.0, 0.0, 15.0)]), PackedVector4Array([Vector4(0.0, 1.0, 0.0, 0.0)]))
	else:
		var b := Beasts.new()
		b._site = Flat.new()
		var biome: String = o.get("biome", "alpine")
		(b._site as Flat).info = {"biome": biome}
		var x := -7.0
		for id: String in String(o.get("ids", "cow,horse,camel,reindeer,deer,ibex,goat,sheep,dog,hen,buffalo")).split(","):
			b._ids.append(id)
			var k := b._ids.size() - 1
			for q: Array in [["graze", 0.0, 0.0], ["stand", 0.0, -3.0], ["rest", 0.0, -6.0], ["stand", 1.0, -9.0], ["stand", 9.0, -12.5]]:
				var i := b._add(k, Vector2(x, q[2]), 1.2, 1.0, q[0], id == "camel" and q[2] < -5.0)
				b._v[i] = minf(float(q[1]), float(Beasts.joints(id).run)) if q[1] > 1.0 else float(q[1])
				b._herd[i] = 0
				b._put(i)
			x += maxf(1.0, float(Beasts.joints(id).size[5]) * 1.9)
			b._mm.append(b._nodes(id, biome))
		b._herds.append({"c": Vector2(0, -6), "r": 20.0, "who": range(b._p.size()), "shy": 1.0, "walls": []})
		b._first = [b._p, b._yaw]
		b.set_level(o.get("quality", "high"))
		b.set_meta("still", true)
		world.add_child(b)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = float(o.get("fov", "50"))
	cam.look_at_from_position(Vector3(float(o.get("x", "0")), float(o.get("height", "1.5")), dist), Vector3(float(o.get("x", "0")), float(o.get("look", "1.0")), 0.0))
	cam.make_current()
	for i in int(o.get("frames", "8")):
		await process_frame
	await RenderingServer.frame_post_draw
	var out: String = o.get("out", "/tmp/places/view/life.png")
	get_root().get_texture().get_image().save_png(out)
	print(out)
	preload("res://game/leave.gd").now(self)


class Flat:
	extends Site

	func height(_x: float, _z: float) -> float:
		return 0.0

	func near(_x: float, _z: float, _reach := 75.0) -> Dictionary:
		return {"d": 100.0, "i": -1, "side": 1.0}

extends SceneTree
## far.gd (v8.0): the pictures of the plants that stand in for them far away.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 64x64 --script res://tools/real/plants/far.gd
## (after pack.gd) -> assets/real/models/plants/far_albedo.png, far_normal.png and "far" in kit.json: {i: the model's number,
## w, h: the picture's size in metres}. Four sides of each model of kind tree, palm and column, 128 px each, 16 in a row.

const DIR := "res://assets/real/models/plants/"
const CELL := 128
const FINE := 4   # drawn four times as large and averaged
const ACROSS := 16


func _initialize() -> void:
	var kit: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "kit.json"))
	var jobs := []
	for id: String in kit:
		if not (String(kit[id][0].kind) in ["tree", "palm", "column"]):
			continue
		for v in (kit[id] as Array).size():
			var m: ArrayMesh = load("%s%s_%d_0.res" % [DIR, id, v])
			var r := 0.0
			for p: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				r = maxf(r, Vector2(p.x, p.z).length())
			kit[id][v]["far"] = {"i": jobs.size(), "w": snappedf(r * 2.0 + 0.1, 0.01), "h": snappedf(m.get_aabb().end.y + 0.1, 0.01)}
			jobs.append([m, kit[id][v].far])
	var down := ceili(jobs.size() * 4.0 / ACROSS)
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL * FINE, CELL * FINE)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(vp)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://tools/real/plants/bake.gdshader")
	mat.set_shader_parameter("leaf_albedo", load(DIR + "leaves_albedo.png"))
	mat.set_shader_parameter("leaf_normal", load(DIR + "leaves_normal.png"))
	var mi := MeshInstance3D.new()
	mi.material_override = mat
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.1
	cam.far = 200.0
	vp.add_child(cam)
	cam.make_current()
	for mode in 2:
		var atlas := Image.create_empty(CELL * ACROSS, CELL * down, false, Image.FORMAT_RGBA8)
		mat.set_shader_parameter("mode", mode)
		for j: Array in jobs:
			var f: Dictionary = j[1]
			mi.mesh = j[0]
			# the square picture is stretched to the card's w x h: the model is drawn squeezed the other way
			mi.scale = Vector3(1.0, 1.0, 1.0)
			for side in 4:
				var a := side * TAU / 8.0
				var dir := Vector3(sin(a), 0.0, cos(a))
				cam.size = float(f.w)
				var squeeze := float(f.w) / float(f.h)
				mi.transform = Transform3D(Basis.from_scale(Vector3(1.0, squeeze, 1.0)), Vector3.ZERO)
				cam.look_at_from_position(dir * 60.0 + Vector3(0.0, float(f.w) * 0.5, 0.0), Vector3(0.0, float(f.w) * 0.5, 0.0))
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var im := vp.get_texture().get_image()
				im.convert(Image.FORMAT_RGBA8)
				im = _shrink(im)
				var k := int(f.i) * 4 + side
				atlas.blit_rect(im, Rect2i(0, 0, CELL, CELL), Vector2i((k % ACROSS) * CELL, (k / ACROSS) * CELL))
		var p := DIR + ("far_albedo.png" if mode == 0 else "far_normal.png")
		_bleed(atlas).save_png(p)
		print(p, " ", atlas.get_size())
	var out := FileAccess.open(DIR + "kit.json", FileAccess.WRITE)
	out.store_string(JSON.stringify(kit, "\t"))
	quit()


## Averaged down with the cut-out as the weight, so that no background creeps into the edges.
static func _shrink(im: Image) -> Image:
	var d := im.get_data()
	var o := PackedByteArray()
	o.resize(CELL * CELL * 4)
	var w := CELL * FINE
	for y in CELL:
		for x in CELL:
			var r := 0
			var g := 0
			var b := 0
			var a := 0
			for v in FINE:
				var i := ((y * FINE + v) * w + x * FINE) * 4
				for u in FINE:
					var al := d[i + 3]
					if al > 127:
						r += d[i]
						g += d[i + 1]
						b += d[i + 2]
						a += 1
					i += 4
			var k := (y * CELL + x) * 4
			if a > 0:
				o[k] = r / a
				o[k + 1] = g / a
				o[k + 2] = b / a
				o[k + 3] = a * 255 / (FINE * FINE)
	return Image.create_from_data(CELL, CELL, false, Image.FORMAT_RGBA8, o)


## The colours carried on into the empty parts around (for the mipmaps), cell by cell in a few rounds of growing.
static func _bleed(im: Image) -> Image:
	im.fix_alpha_edges()
	return im

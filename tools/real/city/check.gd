extends SceneTree
## check.gd (v8.0): does the ordinary city keep off the road? Every wall, roof and small piece within 60 m
## of the road is held against the clear envelope: 3 m beside the road's edge, 9 m above it. Prints what is inside it.
##   godot --headless --path . --script res://tools/real/city/check.gd -- [track=monaco]

const RealTrack = preload("res://world/real/real_track.gd")
const City = preload("res://world/real/city.gd")
const Walls = preload("res://world/real/city_walls.gd")
const Kit = preload("res://world/real/city_kit.gd")


func _initialize() -> void:
	var tid := "monaco"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("track="):
			tid = a.trim_prefix("track=")
	var site := Site.of(Tracks.build(tid))
	var node := Node3D.new()
	node.set_script(load("res://world/track_mesh.gd"))
	var t := Time.get_ticks_msec()
	City.build(node, site, null)
	print("built in %d ms: %s" % [Time.get_ticks_msec() - t, node.stats.city])
	var bad := {}
	var n := 0
	var plan := Walls.Plan.new()
	plan.load_from(site)
	for i in plan.ids.size():
		if plan.b[i * Walls.Plan.WB + 23] > 60.0:
			continue
		var w := Walls.new(plan, site)
		w.building(i)
		var id := String(plan.ids[i]).left(8)
		for k in range(0, w.v.size(), 4):                 # along the foot of each wall
			for e in 9:
				n += _look(site, w.v[k].lerp(w.v[k + 3], e / 8.0), id + " wall", bad)
		for k in range(0, w.ridx.size(), 3):              # round each piece of roof and moulding
			for e in 5:
				n += _look(site, w.rv[w.ridx[k]].lerp(w.rv[w.ridx[k + 1]], e / 4.0), id + " roof", bad)
				n += _look(site, w.rv[w.ridx[k + 1]].lerp(w.rv[w.ridx[k + 2]], e / 4.0), id + " roof", bad)
		for p in w.bins.size():
			var f := w.bins[p].buf
			for q in range(0, f.size(), Kit.STRIDE):
				var o := Vector3(f[q + 3], f[q + 7], f[q + 11])
				var x := Vector3(f[q], f[q + 4], f[q + 8])
				var z := Vector3(f[q + 2], f[q + 6], f[q + 10])
				for c: Vector3 in [o, o + x, o + z, o + x + z]:
					n += _look(site, c, "%s %s" % [id, Kit.NAMES[p]], bad)
	print("%d points looked at, inside the envelope: %s" % [n, bad if not bad.is_empty() else "none"])
	node.free()
	quit(0 if bad.is_empty() else 1)


func _look(site: Site, p: Vector3, what: String, bad: Dictionary) -> int:
	var r := site.near(p.x, p.z, 25.0)
	if r.d < 3.0 and p.y < site.track.py[r.i] + 9.0:
		var e: Array = bad.get(what, [0, INF, 0, Vector3.ZERO])
		e[0] += 1
		if r.d < e[1]:
			e[1] = snappedf(r.d, 0.01)
			e[2] = roundi(r.i * site.track.seg_len)
			e[3] = p.round()
		bad[what] = e
	return 1

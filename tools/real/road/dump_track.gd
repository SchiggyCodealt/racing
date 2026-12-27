extends SceneTree
## dump_track.gd (v8.0): a built track as JSON, for the Python tools here (line.py, furniture.py, plan.py).
##   godot --headless --path . --script res://tools/real/road/dump_track.gd -- track=monaco out=/tmp/track.json

func _initialize() -> void:
	var o := {"track": "monaco", "out": "/tmp/track.json"}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		o[kv[0]] = kv[1]
	var t := Tracks.build(o.track)
	var c := preload("res://world/track_ctx.gd").analyse(t, preload("res://world/themes.gd").get_theme(t.theme))
	FileAccess.open(o.out, FileAccess.WRITE).store_string(JSON.stringify({
		"id": t.id, "site": t.def.get("site", ""), "n": t.count, "seg": t.seg_len, "cp": Array(t.cp_samples), "start": t.start_idx,
		"x": Array(t.px), "y": Array(t.py), "z": Array(t.pz), "nx": Array(t.nx), "nz": Array(t.nz), "tx": Array(t.tx), "tz": Array(t.tz),
		"hw": Array(t.hw), "bank": Array(t.bank), "kappa": Array(c.kappa), "corner": Array(c.corner), "G": Array(c.G)}))
	print(o.out, ": ", t.count, " samples, ", t.count * t.seg_len, " m")
	quit()

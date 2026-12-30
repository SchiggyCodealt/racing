extends SceneTree
## dump.gd (v8.2): the built roads of the tracks with land of their own, for the Python tools beside this one.
##   godot --headless --path . --script res://tools/land/dump.gd [-- track=dune-sea,pine-ridge]
## Writes .land/<id>.json (not in git): one array per field, one value per sample (see lib.py Road).


func _initialize() -> void:
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("track="):
			only = a.substr(6).split(",")
	DirAccess.make_dir_recursive_absolute("res://.land")
	if not FileAccess.file_exists("res://.land/.gdignore"):
		FileAccess.open("res://.land/.gdignore", FileAccess.WRITE).close()
	for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks.json")):
		var kind := String(d.get("site", ""))
		if kind == "" or kind == "monaco" or (not only.is_empty() and not only.has(String(d.id))):
			continue
		var t: BuiltTrack = TrackBuilder.build_track(d)
		var names := PackedStringArray()
		for s in t.surface:
			names.append(Surfaces.id(s))
		if names.is_empty():
			names.resize(t.count)
			names.fill("asphalt")
		var fences: Array = []
		for f: Dictionary in t.fences:
			fences.append({"side": f.side, "from": f.from, "to": f.to, "closed": f.closed, "pts": Array(f.pts)})
		var kick: Array = []
		for k: Dictionary in t.kickers:
			kick.append([k.foot, k.lip, k.land, k.height])
		var o := {"id": t.id, "theme": t.theme, "closed": t.closed, "count": t.count, "seg_len": t.seg_len, "length": t.length,
			"start_idx": t.start_idx, "start_line": t.start_line, "finish_idx": t.finish_idx, "gates": Array(t.cp_samples),
			"kickers": kick, "surface": Array(names), "fenced": Array(t.fenced), "fences": fences, "side_y": Array(t.side_y),
			"px": Array(t.px), "py": Array(t.py), "pz": Array(t.pz), "tx": Array(t.tx), "tz": Array(t.tz),
			"nx": Array(t.nx), "nz": Array(t.nz), "hw": Array(t.hw), "bank": Array(t.bank)}
		var out := FileAccess.open("res://.land/%s.json" % t.id, FileAccess.WRITE)
		out.store_string(JSON.stringify(o))
		out.close()
		print("%s: %d samples" % [t.id, t.count])
	quit()

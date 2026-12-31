extends SceneTree
## pack_ground.gd (v8.3): the heights of the tracks (data/sites/<id>/ground.bin) packed for the released game.
## ------------------------------------------------------------------
##   godot --headless --path <a copy of the project> --script res://tools/pack_ground.gd -- --here
## tools/release.sh runs it on its copy just before the export: float32 heights as the four channels of a PNG, whose filters take what one height has
## in common with the next (27 MB in the zip -> 22). Land.read_heights reads both. Not for the project itself: the tools in tools/land/ read the
## plain numbers (so it wants --here).


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--here"):
		push_error("this packs the files where they are: only in a copy (tools/release.sh), with --here")
		quit(1)
		return
	var was := 0
	var now := 0
	for id in DirAccess.get_directories_at("res://data/sites"):
		var path := "res://data/sites/%s/ground.bin" % id
		var raw := FileAccess.get_file_as_bytes(path)
		if raw.is_empty() or raw.slice(0, 4).hex_encode() == "89504e47":
			continue
		var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s/ground.json" % id))
		var png := Image.create_from_data(int(g.nx), int(g.nz), false, Image.FORMAT_RGBA8, raw).save_png_to_buffer()
		FileAccess.open(path, FileAccess.WRITE).store_buffer(png)
		if Land.read_heights(path).to_byte_array() != raw:
			FileAccess.open(path, FileAccess.WRITE).store_buffer(raw)
			push_error("%s does not come back as it was: left as it is" % path)
			continue
		was += raw.size()
		now += png.size()
	print("ground: %.1f MB -> %.1f MB" % [was / 1e6, now / 1e6])
	quit()

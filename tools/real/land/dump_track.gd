extends SceneTree
## dump_track.gd (v8.0): the built track of a site, sample by sample, for the Python side of the land.
##   godot --headless --path . --script res://tools/real/land/dump_track.gd -- monaco /tmp/land/track.json

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Tracks.build(a[0])
	var tan_b := PackedFloat32Array()
	for b in t.bank:
		tan_b.append(tan(b))
	var d := {"count": t.count, "seg_len": t.seg_len, "closed": t.closed, "x": Array(t.px), "y": Array(t.py), "z": Array(t.pz),
		"nx": Array(t.nx), "nz": Array(t.nz), "tx": Array(t.tx), "tz": Array(t.tz), "hw": Array(t.hw), "tan_b": Array(tan_b)}
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(d))
	print("samples ", t.count, " seg ", t.seg_len, " length ", t.count * t.seg_len, " bank max ", Array(t.bank).max(), " min ", Array(t.bank).min())
	quit()

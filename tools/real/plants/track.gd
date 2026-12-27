extends SceneTree
## track.gd (v8.0): a track's middle line, normals, half width and the ground its stands and pits take, for the Python tools here.
##   godot --headless --path . --script res://tools/real/plants/track.gd -- monaco /tmp/track.json


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Tracks.build(a[0])
	var taken := []
	for q in load("res://world/real/trackside.gd").areas(Site.of(t)):
		taken.append(Array(q).map(func(p: Vector2) -> Array: return [p.x, p.y]))
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_string(JSON.stringify({"id": a[0], "seg": t.seg_len, "px": Array(t.px), "py": Array(t.py), "pz": Array(t.pz),
		"nx": Array(t.nx), "nz": Array(t.nz), "hw": Array(t.hw), "taken": taken}))
	f.close()
	quit()

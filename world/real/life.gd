## life.gd (v8.0): the life of a Grand Prix weekend around a real track: people everywhere, and what moves.
## ------------------------------------------------------------------
##   life_crowd.gd    draws the people (three levels of detail, clips, looks after the car)
##   life_places.gd   says where they are: the stands' seats, fences, terraces, balconies, roofs, decks, pits, posts
##   life_moving.gd   flags, birds, the helicopter, boats under way
## All of it lives on the graphics card or in a small _process; nothing knows the simulation, and it goes on in the pause.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Themes = preload("res://world/themes.gd")
const Crowd = preload("res://world/real/life_crowd.gd")
const Moving = preload("res://world/real/life_moving.gd")
const Places = preload("res://world/real/life_places.gd")


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "life")
	var crowd := Crowd.new()
	crowd.name = "crowd"
	node.stats["people"] = Places.fill(crowd, site, c)
	crowd.done()
	root.add_child(crowd)
	var moving := Moving.new()
	moving.name = "moving"
	moving.build(site, crowd)
	root.add_child(moving)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node("life")
	var level: Variant = Themes.QUALITY.find_key(q)
	(root.get_node("crowd") as Crowd).set_level(String(level) if level != null else "high")
	(root.get_node("moving") as Node3D).visible = level != "low"

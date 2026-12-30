## life.gd (v8.2): the life of the wild tracks: people, animals, and what moves.
## ------------------------------------------------------------------
## Data: people, animals, birds, movers, poles, heli in data/sites/<id>/places.json (tools/land/places.py). Pieces:
##   life_folk.gd     who stands where, dressed for the place; drawn by world/real/life_crowd.gd
##   life_beasts.gd   cows, goats, reindeer, camels ...: they graze, walk about and run from cars
##   life_moves.gd    birds, tractors, boats, the television helicopter
##   life_cars.gd     where the cars are, for all who get out of their way
## It knows nothing of the simulation but where cars pass (TrackMesh.touch), and goes on in the pause.
extends RefCounted

const RealTrack = preload("res://world/real/real_track.gd")
const Themes = preload("res://world/themes.gd")
const Crowd = preload("res://world/real/life_crowd.gd")
const Folk = preload("res://world/wild/life_folk.gd")
const Beasts = preload("res://world/wild/life_beasts.gd")
const Moves = preload("res://world/wild/life_moves.gd")
const Cars = preload("res://world/wild/life_cars.gd")


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var root := RealTrack.root(node, "life")
	var d: Dictionary = site.json("places")
	var crowd := Crowd.new(Folk.DIR)
	crowd.name = "crowd"
	crowd.reach = 430.0
	node.stats["people"] = Folk.fill(crowd, site, d, int(c.seed) if "seed" in c else 1)
	crowd.done()
	root.add_child(crowd)
	var beasts := Beasts.new()
	beasts.name = "beasts"
	beasts.setup(site, d)
	root.add_child(beasts)
	node.stats["animals"] = beasts.count()
	var moves := Moves.new()
	moves.name = "moves"
	moves.setup(site, d)
	root.add_child(moves)
	var cars := Cars.new()
	cars.name = "cars"
	cars.crowd = crowd
	cars.beasts = beasts
	cars.moves = moves
	if "touchers" in node:
		node.touchers.append(cars.touch)
		node.resetters.append(beasts.reset)
	root.add_child(cars)


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var root: Node3D = node.get_node("life")
	var level: Variant = Themes.QUALITY.find_key(q)
	var l := String(level) if level != null else "high"
	(root.get_node("crowd") as Crowd).set_level(l)
	(root.get_node("beasts") as Beasts).set_level(l)
	(root.get_node("moves") as Moves).set_level(l)

## road.gd (v8.0, first version): the road, its lines, kerbs, barriers and gates, still the old builders.
extends RefCounted

static func build(node: Node3D, _site: Site, _c: RefCounted) -> void:
	node._add(node._build_road(), "road-surface")
	node._add(node._build_lines(), "lines")
	node._build_curbs()
	node._build_barriers()
	node._build_start_lines()
	node._build_gates()

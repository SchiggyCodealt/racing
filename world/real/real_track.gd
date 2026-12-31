## real_track.gd (v8.0): the realistic world around a track that has a real place (def.site).
## ------------------------------------------------------------------
## TrackMesh.build() hands such a track over to build(): the same TrackMesh node (its public
## functions stay: set_checkpoint_state, apply_quality, stats), filled by the layers below, in
## this order. A layer is world/real/<name>.gd with
##
##   static func build(node: Node3D, site: Site, c: RefCounted) -> void
##   static func apply_quality(node: Node3D, q: Dictionary) -> void      (optional)
##
## It adds its nodes under its own Node3D: RealTrack.root(node, "<name>"). build() may run on a worker
## thread: no scene tree, no viewport, no RenderingServer calls that need the main thread.
## (v8.2) Invented land (site.kind "wild", docs/3d-offroad.md) has its own layers, WILD_LAYERS, in world/wild/<name>.gd.
## Trackside things look up the ground with site.height(x, z) and never stand on the road (site.near).
extends RefCounted

const Self = preload("res://world/real/real_track.gd")
const LAYERS: PackedStringArray = ["land", "road", "trackside", "city", "landmarks", "plants", "life"]
const WILD_LAYERS: PackedStringArray = ["land", "road", "trackside", "village", "town", "plants", "life"]
## Tests and pictures: only these layers (empty: all).
static var only := PackedStringArray()


static func build(node: Node3D, site: Site, c: RefCounted) -> void:
	var ms := {}
	node.set_meta("site_kind", site.kind)
	for l in layers(site.kind):
		if (not only.is_empty() and not only.has(l)) or not ResourceLoader.exists(script_path(l, site.kind)):
			continue
		var t := Time.get_ticks_msec()
		load(script_path(l, site.kind)).build(node, site, c)
		ms[l] = Time.get_ticks_msec() - t
	node.stats["layers_ms"] = ms


static func apply_quality(node: Node3D, q: Dictionary) -> void:
	var kind: String = node.get_meta("site_kind", "real")
	for l in layers(kind):
		if node.has_node(NodePath(l)):
			var s: GDScript = load(script_path(l, kind))
			for m in s.get_script_method_list():
				if m.name == "apply_quality":
					s.call("apply_quality", node, q)


static func layers(kind: String) -> PackedStringArray:
	return WILD_LAYERS if kind == "wild" else LAYERS


static func script_path(layer: String, kind := "real") -> String:
	return "res://world/%s/%s.gd" % ["wild" if kind == "wild" else "real", layer]


## The layer's own node under the track, made when it isn't there yet.
static func root(node: Node3D, layer: String) -> Node3D:
	var r: Node3D = node.get_node_or_null(NodePath(layer))
	if r == null:
		r = Node3D.new()
		r.name = layer
		node.add_child(r)
	return r

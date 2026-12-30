## road_things.gd (v8.2): what stands loose beside a road and gives way: signs, posts, poles, tape, flags, tents.
## ------------------------------------------------------------------
## They are pieces in batches (road_kit.gd) or nodes of their own; a car that runs into one tips it over the way it drives, a light
## one flies a little, tape sinks to the ground, and there they lie until the restart (TrackMesh.reset_cones()).
##   var things := RoadThings.of(node)                  one for the track
##   var id := things.add(foot, radius, [[batch, handle], ...], weight)      weight: 0 = a stick .. 1 = a heavy board
##   things.link(id, other)                            goes down with it: a tape between two stakes (its radius 0)
##   things.nodes(id, [light])                         nodes that move along with the piece they belong to
extends Node3D

const Self = preload("res://world/wild/road_things.gd")
const CELL := 8.0
const HALF_LENGTH := 2.35  # the car as a box round its middle (m)
const HALF_WIDTH := 1.0

var _p := PackedVector3Array()
var _r := PackedFloat32Array()
var _weight := PackedFloat32Array()
var _down := PackedByteArray()
var _parts: Array[Array] = []   # per thing: [batch, handle, soft]
var _links: Array[PackedInt32Array] = []
var _nodes: Array[Array] = []
var _grid := {}
var _rest := {}                 # thing -> [[MultiMesh, index, Transform3D]], looked up when it first moves
var _moving := {}               # thing -> {dir, t, speed, yaw}


static func of(node: Node3D) -> Self:
	var t: Self = node.get_node_or_null(^"road/things")
	if t == null:
		t = Self.new()
		t.name = "things"
		var root := node.get_node_or_null(^"road")
		root.add_child(t)
		node.touchers.append(t.touch)
		node.resetters.append(t.reset)
		t.set_process(false)
	return t


func add(foot: Vector3, radius: float, parts: Array, weight := 0.3) -> int:
	var id := _p.size()
	_p.append(foot)
	_r.append(radius)
	_weight.append(weight)
	_down.append(0)
	_parts.append(parts)
	_links.append(PackedInt32Array())
	_nodes.append([])
	if radius > 0.0:
		var reach := HALF_LENGTH + radius + 0.5
		for a in range(floori((foot.x - reach) / CELL), floori((foot.x + reach) / CELL) + 1):
			for b in range(floori((foot.z - reach) / CELL), floori((foot.z + reach) / CELL) + 1):
				var key := Vector2i(a, b)
				var l: PackedInt32Array = _grid.get(key, PackedInt32Array())
				l.append(id)
				_grid[key] = l
	return id


func link(id: int, other: int) -> void:
	_links[id].append(other)


func nodes(id: int, list: Array) -> void:
	for n: Node3D in list:
		_nodes[id].append([n, n.transform])


func count() -> int:
	return _p.size()


## The things that stand within r m of (x, z)? (so nothing is put into another)
func is_free(x: float, z: float, r: float) -> bool:
	for id: int in _grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array()):
		var d := Vector2(_p[id].x - x, _p[id].z - z).length()
		if d < r + _r[id]:
			return false
	return true


## A car's middle is at pos and moves at vel (TrackMesh.touch, every step).
func touch(pos: Vector3, vel: Vector3) -> void:
	var l: PackedInt32Array = _grid.get(Vector2i(floori(pos.x / CELL), floori(pos.z / CELL)), PackedInt32Array())
	if l.is_empty():
		return
	var v := Vector2(vel.x, vel.z)
	var speed := v.length()
	if speed < 0.4:
		return
	v /= speed
	for id in l:
		if _down[id] != 0:
			continue
		var to := Vector2(_p[id].x - pos.x, _p[id].z - pos.z)
		if absf(to.dot(v)) > HALF_LENGTH + _r[id] or absf(to.cross(v)) > HALF_WIDTH + _r[id] or absf(_p[id].y - pos.y) > 2.0:
			continue
		var side := Vector2(v.y, -v.x) * signf(to.dot(Vector2(v.y, -v.x)))
		knock(id, (v + side * 0.45).normalized(), speed)


## Thing `id` goes over towards dir (x, z).
func knock(id: int, dir: Vector2, speed: float) -> void:
	if _down[id] != 0:
		return
	_down[id] = 1
	_moving[id] = {"dir": dir, "t": 0.0, "speed": speed}
	for o in _links[id]:
		knock(o, dir, speed)
	set_process(is_inside_tree())
	if not is_inside_tree():
		_pose(id, _moving[id], 9.0)


func reset() -> void:
	_moving.clear()
	for id in _down.size():
		if _down[id] != 0:
			_down[id] = 0
			for r: Array in _rest.get(id, []):
				(r[0] as MultiMesh).set_instance_transform(r[1], r[2])
			for q: Array in _nodes[id]:
				q[0].transform = q[1]
	set_process(false)


func _process(dt: float) -> void:
	for id: int in _moving.keys():
		var m: Dictionary = _moving[id]
		m.t += dt
		_pose(id, m, m.t)
		if m.t > 1.6:
			_moving.erase(id)
	if _moving.is_empty():
		set_process(false)


func _pose(id: int, m: Dictionary, t: float) -> void:
	if not _rest.has(id):
		var rest := []
		for q: Array in _parts[id]:
			var h: Array = (q[0] as RefCounted).call("at", q[1])
			rest.append([h[0], h[1], (h[0] as MultiMesh).get_instance_transform(h[1])])
		_rest[id] = rest
	var x: Transform3D
	var d := Vector3(m.dir.x, 0.0, m.dir.y)
	var w := _weight[id]
	if _r[id] <= 0.0:
		# tape: down to the grass, dragged along a little
		var f := smoothstep(0.0, 0.5, t)
		for r: Array in _rest[id]:
			var y: Transform3D = r[2]
			var a := y.basis.y
			y.basis = Basis(y.basis.x, a * (1.0 - 0.94 * f), y.basis.z)
			y.origin += d * 0.5 * f + a * 0.03 * f
			(r[0] as MultiMesh).set_instance_transform(r[1], y)
		return
	# over its foot, a small bounce, and dragged or thrown a way
	var fast := 5.0 + minf(m.speed, 30.0) * 0.30 * (1.2 - w)
	var a := minf(t * fast, PI / 2.0)
	var after := maxf(t - PI / 2.0 / fast, 0.0)
	a -= absf(sin(after * 9.0)) * exp(-after * 5.0) * 0.22
	var slide := clampf(float(m.speed) * 0.10, 0.1, 2.6) * (1.0 - 0.7 * w) * (1.0 - exp(-t * 3.2))
	var hop := maxf(sin(minf(t * 2.6, PI)), 0.0) * clampf(float(m.speed) * 0.02, 0.0, 0.55) * (1.0 - w)
	var turn := Basis(Vector3.UP, slide * 0.35 * (1.0 if id % 2 == 0 else -1.0))
	var up := Basis(Vector3.UP.cross(d).normalized(), a) * turn
	x = Transform3D(up, _p[id] + d * slide + Vector3.UP * (hop + 0.05 * smoothstep(0.5, 1.5, a))) * Transform3D(Basis.IDENTITY, -_p[id])
	for r: Array in _rest[id]:
		(r[0] as MultiMesh).set_instance_transform(r[1], x * (r[2] as Transform3D))
	for q: Array in _nodes[id]:
		(q[0] as Node3D).transform = x * (q[1] as Transform3D)

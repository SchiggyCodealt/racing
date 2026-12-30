## life_cars.gd (v8.2): where the cars are, told to all who get out of their way: people (life_crowd.gd), animals, birds.
## ------------------------------------------------------------------
## TrackMesh.touch() calls touch() for every car and step. Once a frame the MOST nearest to the camera are handed on, each with
## its place, speed and direction; a car that stands keeps the direction it had.
extends Node

const MOST := 6

var crowd: Node3D
var beasts: Node3D
var moves: Node3D
var _at := PackedVector4Array()     # x, y, z, speed
var _way := PackedVector4Array()
var _new := false
var _was_at := PackedVector4Array()
var _was_way := PackedVector4Array()
var _idle := 0.0


func _init() -> void:
	process_priority = -10       # before the crowd and the animals


func touch(pos: Vector3, vel: Vector3) -> void:
	if not _new:
		_new = true
		_at.clear()
		_way.clear()
	var v := Vector2(vel.x, vel.z)
	var s := v.length()
	if s > 0.8:
		v /= s
	else:
		v = Vector2(0.0, 1.0)
		for i in _was_at.size():
			var o := _was_at[i]
			if absf(o.x - pos.x) + absf(o.z - pos.z) < 4.0:
				v = Vector2(_was_way[i].x, _was_way[i].y)
				break
	_at.append(Vector4(pos.x, pos.y, pos.z, s))
	_way.append(Vector4(v.x, v.y, 0.0, 0.0))


func _process(delta: float) -> void:
	if not _new:
		_idle += delta
		if _idle > 1.0 and not _was_at.is_empty():
			_was_at.clear()
			_was_way.clear()
			_tell()
		return
	_idle = 0.0
	_new = false
	var cam := get_viewport().get_camera_3d()
	if cam != null and _at.size() > MOST:
		var p := cam.global_position
		var order := []
		for i in _at.size():
			order.append([Vector3(_at[i].x, _at[i].y, _at[i].z).distance_squared_to(p), i])
		order.sort()
		var a := PackedVector4Array()
		var w := PackedVector4Array()
		for q: Array in order.slice(0, MOST):
			a.append(_at[q[1]])
			w.append(_way[q[1]])
		_at = a
		_way = w
	_was_at = _at.duplicate()
	_was_way = _way.duplicate()
	_tell()


func _tell() -> void:
	crowd.cars(_was_at.duplicate(), _was_way.duplicate())
	beasts.cars(_was_at, _was_way)
	moves.cars(_was_at)

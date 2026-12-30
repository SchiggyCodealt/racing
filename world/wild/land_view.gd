## land_view.gd (v8.2): draws the near ground of invented land: chooses, for where the camera is, which square patches cover
## the grid at which fineness (a quadtree, "CDLOD"); land.gdshader lifts them to the ground's height and bends each patch into
## the next coarser one before that takes its place.
## ------------------------------------------------------------------
## A patch is 32 x 32 cells of 2 m near the camera (up to `reach`), 4 m up to twice that, and so on to 32 m. Where only a part
## of a patch is too near for it, its other quarters are drawn (a 16 x 16 mesh). All patches of a kind are one draw call.
## The camera's place for all this goes to the shader as `eye`, so what is chosen and what is bent always agree, in the
## shadow maps too.
extends Node3D

const CELLS := 32
const LEAF := 64.0
const LEVELS := 5
const REACH := 200.0
## chosen again when the camera has moved this far (m)
const MOVE := 1.5

var mat: ShaderMaterial
var origin := Vector2.ZERO
var size := Vector2.ZERO
## lowest and highest ground: level -> values of its tiles (x, z rows), Vector2 each
var _tiles: Array[PackedVector2Array] = []
var _nx := PackedInt32Array()
var _nz := PackedInt32Array()
var _meshes: Array[Mesh] = []
var _pool: Array[Array] = [[], []]
var _used := PackedInt32Array([0, 0])
var _eye := Vector3(INF, 0, 0)
var _coarse := false
var _shadows := true


## tiles: lowest, highest of every tile of 64 m, rows along x (land_look.bin).
func setup(p_mat: ShaderMaterial, p_origin: Vector2, p_size: Vector2, tiles: PackedVector2Array, nx: int, nz: int) -> void:
	name = "near"
	mat = p_mat
	origin = p_origin
	size = p_size
	_tiles = [tiles]
	_nx = PackedInt32Array([nx])
	_nz = PackedInt32Array([nz])
	for l in range(1, LEVELS):
		var a := _tiles[l - 1]
		var ax := _nx[l - 1]
		var az := _nz[l - 1]
		var w := (ax + 1) / 2
		var d := (az + 1) / 2
		var b := PackedVector2Array()
		for k in d:
			for i in w:
				var v := a[mini(k * 2, az - 1) * ax + mini(i * 2, ax - 1)]
				for n in 3:
					var u := a[mini(k * 2 + (n + 1) / 2, az - 1) * ax + mini(i * 2 + (n + 1) % 2, ax - 1)]
					v = Vector2(minf(v.x, u.x), maxf(v.y, u.y))
				b.append(v)
		_tiles.append(b)
		_nx.append(w)
		_nz.append(d)
	_make_meshes()


func apply_quality(q: Dictionary) -> void:
	var coarse := float(q.get("scenery", 1.0)) < 0.5
	_shadows = bool(q.get("terrain_shadows", true))
	if coarse != _coarse:
		_coarse = coarse
		mat.set_shader_parameter("cells", 2.0 if coarse else 1.0)
		_free_pool()
		_make_meshes()
	else:
		_free_pool()
	_eye.x = INF


func _make_meshes() -> void:
	var step := 2 if _coarse else 1
	_meshes = [patch(CELLS, step), patch(CELLS / 2, step)]


## A square of n x n cells, corners at whole numbers.
static func patch(n: int, step := 1) -> ArrayMesh:
	var m := n / step
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in m + 1:
		for i in m + 1:
			v.append(Vector3(i * step, 0, k * step))
	for k in m:
		for i in m:
			var q := k * (m + 1) + i
			# (the diagonal changes from cell to cell, so that no direction is better than the other)
			if (i + k) % 2 == 0:
				idx.append_array(PackedInt32Array([q, q + 1, q + m + 2, q, q + m + 2, q + m + 1]))
			else:
				idx.append_array(PackedInt32Array([q, q + 1, q + m + 1, q + 1, q + m + 2, q + m + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _enter_tree() -> void:
	# (roads and fields are seen at two or three degrees: with the project's 4 samples they smear)
	if not OS.has_environment("ANISO4"):
		get_viewport().anisotropic_filtering_level = Viewport.ANISOTROPY_16X


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not is_visible_in_tree():
		return
	var e := cam.global_position
	if e.distance_squared_to(_eye) < MOVE * MOVE:
		return
	_eye = e
	mat.set_shader_parameter("eye", e)
	_used[0] = 0
	_used[1] = 0
	var top := LEVELS - 1
	for k in _nz[top]:
		for i in _nx[top]:
			_choose(top, i, k)
	for m in 2:
		for n in range(_used[m], _pool[m].size()):
			RenderingServer.instance_set_visible(_pool[m][n], false)


## Is the tile within `r` of the eye?
func _within(l: int, i: int, k: int, r: float) -> bool:
	var s := LEAF * (1 << l)
	var t := _tiles[l][k * _nx[l] + i]
	var x := origin.x + i * s
	var z := origin.y + k * s
	var dx := maxf(maxf(x - _eye.x, _eye.x - x - s), 0.0)
	var dz := maxf(maxf(z - _eye.z, _eye.z - z - s), 0.0)
	var dy := maxf(maxf(t.x - _eye.y, _eye.y - t.y), 0.0)
	return dx * dx + dy * dy + dz * dz < r * r


func _choose(l: int, i: int, k: int) -> void:
	if l == 0 or not _within(l, i, k, REACH * (1 << (l - 1))):
		_draw(0, l, i * 2, k * 2, i, k, l)
		return
	for n in 4:
		var a := i * 2 + n % 2
		var b := k * 2 + n / 2
		if a >= _nx[l - 1] or b >= _nz[l - 1]:
			continue
		if _within(l - 1, a, b, REACH * (1 << (l - 1))):
			_choose(l - 1, a, b)
		else:
			_draw(1, l, a, b, a, b, l - 1)


## One patch: mesh 0 (whole) or 1 (a quarter), cells of level l, its corner at half tile (hi, hk) of that level;
## (ti, tk) of level tl is the tile that knows its lowest and highest ground.
func _draw(m: int, l: int, hi: int, hk: int, ti: int, tk: int, tl: int) -> void:
	var pool := _pool[m]
	var n := _used[m]
	_used[m] = n + 1
	if n >= pool.size():
		var r := RenderingServer.instance_create2(_meshes[m].get_rid(), get_world_3d().scenario)
		RenderingServer.instance_geometry_set_material_override(r, mat.get_rid())
		RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_ON if _shadows else RenderingServer.SHADOW_CASTING_SETTING_OFF)
		pool.append(r)
	var rid: RID = pool[n]
	var cell := 2.0 * (1 << l)
	var half := LEAF * 0.5 * (1 << l)
	RenderingServer.instance_set_transform(rid, Transform3D(Basis.from_scale(Vector3(cell, 1, cell)), Vector3(origin.x + hi * half, 0, origin.y + hk * half)))
	var t := _tiles[tl][tk * _nx[tl] + ti]
	var w := float(CELLS if m == 0 else CELLS / 2)
	RenderingServer.instance_set_custom_aabb(rid, AABB(Vector3(0, t.x - 1.0, 0), Vector3(w, t.y - t.x + 2.0, w)))
	RenderingServer.instance_set_visible(rid, true)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_EXIT_TREE, NOTIFICATION_PREDELETE:
			_free_pool()
		NOTIFICATION_VISIBILITY_CHANGED:
			if is_inside_tree() and not is_visible_in_tree():
				_free_pool()


func _free_pool() -> void:
	for p in _pool:
		for r: RID in p:
			RenderingServer.free_rid(r)
		p.clear()
	_eye.x = INF

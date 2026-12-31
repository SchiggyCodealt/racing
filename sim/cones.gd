class_name Cones
extends RefCounted
## cones.gd (v6.27.0; v8.2: only at sharp corners, and they cost nothing): the traffic cones on a track with
## open edges (BuiltTrack.open_edges: every track with loose surfaces). Pure logic (no nodes): where they
## stand and which ones a car knocks over. The play modes keep one set a race (shared by every car on the
## road), the world draws them and throws the knocked ones aside.
## ------------------------------------------------------------------
## Cones mark the inside of a sharp corner: where the road's radius is under SHARP m, or where it turns by more
## than TURN over TURN_LEN m (JOIN m apart or less: one corner). FEW to MANY of them (more in a long corner) stand round its apex, SPACING m apart, EDGE m
## beyond the inner edge, on loose ground and never where a barrier stands. A car knocks one over when its
## capsule (Car: core segment, radius) comes within RADIUS of it while the car is not flying over it; a
## knocked cone stays down for the rest of the race.
##
##   var cones := Cones.new(track)        (track.open_edges false: no cones)
##   cones.count() -> int;  cones.x / z / y (PackedFloat32Array), cones.side (+1 left, -1 right),
##   cones.sample (PackedInt32Array);  cones.down (PackedByteArray: 1 = knocked)
##   cones.hit(car) -> PackedInt32Array   the cones `car` knocked over in its last step
##   cones.reset()                        all standing again (a restart)

const EDGE: float = 0.6
const SPACING: float = 4.0
const SHARP: float = 60.0
const TURN: float = 50.0 * PI / 180.0
const TURN_LEN: float = 40.0
const JOIN: float = 30.0
const FEW: int = 3
const MANY: int = 5
const RADIUS: float = 0.25
## how many samples either side of the car's sample are looked at (the longest car with margin)
const WINDOW: int = 5

var x := PackedFloat32Array()
var z := PackedFloat32Array()
var y := PackedFloat32Array()
var side := PackedFloat32Array()
var sample := PackedInt32Array()
var down := PackedByteArray()
var _track: BuiltTrack
var _first := PackedInt32Array()   # per sample: the first cone at or after it (cones are in sample order)


func _init(track: BuiltTrack) -> void:
	_track = track
	if track == null or not track.open_edges or track.edges != null: # (v8.4: none on a real circuit)
		return
	var n: int = track.count
	# the road's curvature (1/m, + = to the left) and its sharp stretches: runs of samples that turn hard
	# the same way
	var k := PackedFloat32Array()
	k.resize(n)
	var half: int = maxi(1, roundi(TURN_LEN * 0.5 / track.seg_len))
	var sharp := PackedInt32Array()
	sharp.resize(n)
	for i in n:
		k[i] = _turn(track, i, 2) / (4.0 * track.seg_len)
		if absf(k[i]) > 1.0 / SHARP or absf(_turn(track, i, half)) > TURN:
			sharp[i] = 1 if k[i] > 0.0 else -1
	var join: int = roundi(JOIN / track.seg_len)
	var i0: int = 0
	while track.closed and i0 < n and sharp[i0] != 0:
		i0 += 1
	var a: int = 0
	while a < n:
		var w: int = sharp[track.wrap(i0 + a)]
		if w == 0:
			a += 1
			continue
		var b: int = a
		var apex: int = a
		var q: int = a
		while q < n and q - b <= join: # (a short easier piece in between: the same corner)
			if sharp[track.wrap(i0 + q)] == w:
				b = q + 1
				if absf(k[track.wrap(i0 + q)]) > absf(k[track.wrap(i0 + apex)]):
					apex = q
			elif sharp[track.wrap(i0 + q)] == -w:
				break
			q += 1
		_corner(track, i0 + (a + b - 1) / 2 if absi(apex - (a + b) / 2) * track.seg_len < 8.0 else i0 + apex, (b - a) * track.seg_len, float(w))
		a = b
	_sort()
	down.resize(x.size())
	down.fill(0)


func count() -> int:
	return x.size()


func reset() -> void:
	down.fill(0)


## The cones `car` knocked over in its last step (and marks them down).
func hit(car: Car) -> PackedInt32Array:
	var out := PackedInt32Array()
	if x.is_empty():
		return out
	var t := _track
	var P: CarSpec = car.spec
	var fx: float = sin(car.yaw)
	var fz: float = cos(car.yaw)
	var ax: float = car.x - fx * P.core
	var az: float = car.z - fz * P.core
	var ex: float = fx * 2.0 * P.core
	var ez: float = fz * 2.0 * P.core
	var ee: float = ex * ex + ez * ez
	var reach: float = P.radius + RADIUS
	var n: int = t.N if t.closed else t.count
	for k in range(-WINDOW, WINDOW + 1):
		var i: int = car.idx + k
		if t.closed:
			i = posmod(i, n)
		elif i < 0 or i >= n:
			continue
		var c: int = _first[i]
		while c < sample.size() and sample[c] == i:
			if down[c] == 0 and car.y - y[c] < 1.0:
				var u: float = ((x[c] - ax) * ex + (z[c] - az) * ez) / ee if ee > 0.0 else 0.0
				u = clampf(u, 0.0, 1.0)
				var qx: float = ax + ex * u - x[c]
				var qz: float = az + ez * u - z[c]
				if qx * qx + qz * qz < reach * reach:
					down[c] = 1
					out.append(c)
			c += 1
	return out


## How far the road turns from h samples before sample i to h after it (rad, + = to the left).
static func _turn(t: BuiltTrack, i: int, h: int) -> float:
	var d: float = t.heading(t.wrap(i + h)) - t.heading(t.wrap(i - h))
	return atan2(sin(d), cos(d))


## The cones of one corner of `length` m round sample `apex`, on its inside `s` (+1 left).
@warning_ignore("integer_division")
func _corner(t: BuiltTrack, apex: int, length: float, s: float) -> void:
	var many: int = clampi(roundi(length / 15.0) + 1, FEW, MANY)
	var gap: int = maxi(1, roundi(SPACING / t.seg_len))
	var bit: int = 1 if s > 0.0 else 2
	for m in many:
		var i: int = apex + (m - many / 2) * gap
		if not t.closed and (i < 0 or i >= t.count - 1):
			continue
		i = t.wrap(i)
		if t.surface[i] == Surfaces.ASPHALT or (t.fence_near[i] & bit) != 0:
			continue
		_add(t, i, s)


func _add(t: BuiltTrack, i: int, s: float) -> void:
	var lat: float = (t.hw[i] + EDGE) * s
	x.append(t.px[i] + t.nx[i] * lat)
	z.append(t.pz[i] + t.nz[i] * lat)
	y.append(Collision.locate_near(t, x[x.size() - 1], z[z.size() - 1], i, Collision.Loc.new()).ground_y)
	side.append(s)
	sample.append(i)


## Cones in sample order (both sides merged) and the index of the first one at each sample.
func _sort() -> void:
	var order: Array = range(x.size())
	order.sort_custom(func(a: int, b: int) -> bool: return sample[a] < sample[b] or (sample[a] == sample[b] and side[a] > side[b]))
	var nx := PackedFloat32Array()
	var nz := PackedFloat32Array()
	var ny := PackedFloat32Array()
	var ns := PackedFloat32Array()
	var nsm := PackedInt32Array()
	for k: int in order:
		nx.append(x[k])
		nz.append(z[k])
		ny.append(y[k])
		ns.append(side[k])
		nsm.append(sample[k])
	x = nx
	z = nz
	y = ny
	side = ns
	sample = nsm
	var n: int = _track.count
	_first.resize(n)
	var c: int = 0
	for i in n:
		while c < sample.size() and sample[c] < i:
			c += 1
		_first[i] = c

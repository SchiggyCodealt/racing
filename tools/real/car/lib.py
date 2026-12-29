"""lib.py: the car kit's meshes in numpy. A Part is a triangle mesh with its own normals, a material kind, a bone
(or a blend of two) and a linear colour; a Model is the list of them that becomes one car.

Car frame: x = left, y = up, z = forward, metres, the origin on the road between the axles (as world/car_build.gd).
Triangles are counter-clockwise seen from outside. The kinds and bones are those of world/car_kit.gd.

The primitives: lathe, tube (along a curve), prism (a 2D outline pushed along an axis, with rounded edges), rbox (a box with
rounded edges), sheet (a grid of points), thicken; weighted normals (big faces win, so flat faces look flat and
only the rounded edges carry a gradient). bpy is used where it is good: bevels, booleans, subdivision, decimation."""
import math
import bpy  # (first: mathutils comes with it)
import numpy as np

# --- material kinds (world/car_kit.gd) ---
PAINT, ACCENT, STRIPE, GLOSS, MATTE, METAL, CARBON, DARK_GLASS, HEAD, TAIL, TYRE = range(11)
FABRIC, SATIN, BRUSHED, DISC, REFLECTOR, DISPLAY, DECAL, MIRROR, SCREEN, LENS, GRILLE, VISOR = range(11, 23)
KIND_NAMES = ["PAINT", "ACCENT", "STRIPE", "GLOSS", "MATTE", "METAL", "CARBON", "DARK_GLASS", "HEAD", "TAIL", "TYRE",
	"FABRIC", "SATIN", "BRUSHED", "DISC", "REFLECTOR", "DISPLAY", "DECAL", "MIRROR", "SCREEN", "LENS", "GRILLE", "VISOR"]
GLASS_KINDS = (SCREEN, LENS)
# --- bones (world/car_kit.gd) ---
BODY, UPRIGHT0, SPIN0, STEERING, TORSO, HEAD_BONE, ARM_UL, ARM_FL, ARM_UR, ARM_FR, FLAP = 0, 1, 5, 9, 10, 11, 12, 13, 14, 15, 16
MIRROR_BONE = {1: 2, 2: 1, 3: 4, 4: 3, 5: 6, 6: 5, 7: 8, 8: 7, 12: 14, 14: 12, 13: 15, 15: 13}


def lin(h):
	"""Linear colour of 0xRRGGBB."""
	c = np.array([(h >> 16) & 255, (h >> 8) & 255, h & 255]) / 255.0
	return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def norm(v):
	v = np.asarray(v, float)
	l = np.linalg.norm(v, axis=-1, keepdims=True)
	return v / np.maximum(l, 1e-12)


def rot(axis, a):
	"""3x3 rotation about a named or given axis."""
	ax = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis] if isinstance(axis, str) else axis
	x, y, z = norm(np.array(ax, float))
	c, s = math.cos(a), math.sin(a)
	C = 1 - c
	return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s], [y * x * C + z * s, c + y * y * C, y * z * C - x * s],
		[z * x * C - y * s, z * y * C + x * s, c + z * z * C]])


def frame(z, up=(0, 1, 0)):
	"""3x3 (columns x, y, z) with z along `z` and y near `up`."""
	z = norm(z)
	up = np.asarray(up, float)
	if abs(np.dot(z, norm(up))) > 0.999:
		up = np.array([1.0, 0, 0]) if abs(z[0]) < 0.9 else np.array([0, 0, 1.0])
	x = norm(np.cross(up, z))
	return np.stack([x, np.cross(z, x), z], 1)


class Part:
	def __init__(self, P, T, N=None, kind=MATTE, bone=BODY, col=(1, 1, 1), uv=None, angle=35.0, name=""):
		self.P = np.asarray(P, float).reshape(-1, 3)
		self.T = np.asarray(T, int).reshape(-1, 3)
		self.name = name
		n = len(self.P)
		self.UV = np.zeros((n, 2)) if uv is None else np.asarray(uv, float).reshape(-1, 2)
		self.kind = kind
		self.col = np.asarray(lin(col) if isinstance(col, int) else col, float)
		self.C = None # per-vertex linear colour (else col)
		self.bone = bone
		self.bone2 = -1
		self.w2 = None
		self.lod = 0  # 0: in every level; 1: only in the full one (small things)
		self.tex = False # its UVs mean something (the atlas, a pattern)
		self.N = None
		if N is not None:
			self.N = norm(N)
		elif angle is not None:
			self.shade(angle)

	def copy(self):
		p = Part.__new__(Part)
		p.__dict__ = {k: (v.copy() if isinstance(v, np.ndarray) else v) for k, v in self.__dict__.items()}
		return p

	def shade(self, angle=35.0):
		"""Weighted normals, split where faces meet at more than `angle` degrees."""
		weld_shade(self, angle)
		return self

	def set(self, kind=None, bone=None, col=None, name=None, lod=None):
		if kind is not None: self.kind = kind
		if bone is not None: self.bone = bone
		if col is not None: self.col = np.asarray(lin(col) if isinstance(col, int) else col, float)
		if name is not None: self.name = name
		if lod is not None: self.lod = lod
		return self

	def move(self, x=0.0, y=0.0, z=0.0):
		self.P = self.P + np.array([x, y, z])
		return self

	def xf(self, M, t=(0, 0, 0)):
		"""P = M p + t (a mirroring M turns the triangles round)."""
		M = np.asarray(M, float)
		self.P = self.P @ M.T + np.asarray(t, float)
		self.N = norm(self.N @ np.linalg.inv(M))
		if np.linalg.det(M) < 0:
			self.T = self.T[:, ::-1]
		return self

	def rot(self, axis, a, about=(0, 0, 0)):
		R = rot(axis, a)
		c = np.asarray(about, float)
		return self.xf(R, c - R @ c)

	def scale(self, x, y=None, z=None):
		y = x if y is None else y
		z = x if z is None else z
		return self.xf(np.diag([x, y, z]))

	def mirrored(self):
		p = self.copy()
		p.xf(np.diag([-1.0, 1, 1]))
		p.bone = MIRROR_BONE.get(p.bone, p.bone)
		p.bone2 = MIRROR_BONE.get(p.bone2, p.bone2)
		return p

	def flip(self):
		self.T = self.T[:, ::-1]
		self.N = -self.N
		return self

	def blend(self, bone2, a, b, t0=0.0, t1=1.0):
		"""Weighted between self.bone (at a) and bone2 (at b)."""
		a, b = np.asarray(a, float), np.asarray(b, float)
		t = np.clip(((self.P - a) @ (b - a)) / np.dot(b - a, b - a), 0, 1)
		t = np.clip((t - t0) / (t1 - t0), 0, 1)
		self.bone2 = bone2
		self.w2 = t
		return self

	def tris(self):
		return len(self.T)


def merge(parts, **kw):
	"""One Part of several (same kind, bone and colour: the first one's, unless given)."""
	parts = [p for p in parts if p is not None and len(p.T)]
	if not parts:
		return None
	o = parts[0].copy()
	off = np.cumsum([0] + [len(p.P) for p in parts])
	o.P = np.concatenate([p.P for p in parts])
	o.N = np.concatenate([p.N for p in parts])
	o.UV = np.concatenate([p.UV for p in parts])
	o.T = np.concatenate([p.T + off[i] for i, p in enumerate(parts)])
	if any(p.C is not None for p in parts):
		o.C = np.concatenate([p.C if p.C is not None else np.tile(p.col, (len(p.P), 1)) for p in parts])
	else:
		o.C = None
	o.tex = any(p.tex for p in parts)
	return o.set(**kw)


def weld_shade(p, angle):
	P, T, UV = p.P, p.T, p.UV
	a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
	fn = np.cross(b - a, c - a)
	area = np.linalg.norm(fn, axis=1)
	good = area > 1e-14
	T, fn, area = T[good], fn[good], area[good]
	fu = fn / area[:, None]
	key = np.round(P * 20000).astype(np.int64)
	_, inv = np.unique(key, axis=0, return_inverse=True)
	inv = inv.reshape(-1)
	W = inv[T]
	# corner angles
	E = [P[T[:, (k + 1) % 3]] - P[T[:, k]] for k in range(3)]
	ang = np.zeros((len(T), 3))
	for k in range(3):
		u, v = norm(E[k]), norm(-E[(k + 2) % 3])
		ang[:, k] = np.arccos(np.clip((u * v).sum(1), -1, 1))
	corner_w = W.reshape(-1)
	corner_f = np.repeat(np.arange(len(T)), 3)
	order = np.argsort(corner_w, kind="stable")
	cw = corner_w[order]
	starts = np.flatnonzero(np.r_[True, cw[1:] != cw[:-1]])
	ends = np.r_[starts[1:], len(cw)]
	cosl = math.cos(math.radians(angle))
	CN = np.zeros((len(T) * 3, 3))
	wt = (area[:, None] * ang).reshape(-1)
	for s, e in zip(starts, ends):
		o = order[s:e]
		f = corner_f[o]
		nn = fu[f]
		if e - s == 1:
			CN[o] = nn
			continue
		d = nn @ nn.T
		m = d >= cosl
		CN[o] = m @ (nn * wt[o][:, None])
	CN = norm(CN)
	# new vertices: unique (position, uv, normal)
	ci = T.reshape(-1)
	k2 = np.concatenate([inv[ci][:, None], np.round(UV[ci] * 8192).astype(np.int64), np.round(CN * 512).astype(np.int64)], 1)
	_, first, inv2 = np.unique(k2, axis=0, return_index=True, return_inverse=True)
	p.P = P[ci[first]]
	p.UV = UV[ci[first]]
	p.N = CN[first]
	if p.C is not None:
		p.C = p.C[ci[first]]
	p.T = inv2.reshape(-1).reshape(-1, 3)


# =============================================================================
# primitives
# =============================================================================

def grid_tris(nu, nv, closed_u=False, closed_v=False):
	"""Triangles of an nu x nv grid of points (index = i * nv + j), counter-clockwise for du x dv."""
	T = []
	iu = nu if closed_u else nu - 1
	iv = nv if closed_v else nv - 1
	i, j = np.meshgrid(np.arange(iu), np.arange(iv), indexing="ij")
	i, j = i.ravel(), j.ravel()
	a = i * nv + j
	b = ((i + 1) % nu) * nv + j
	c = ((i + 1) % nu) * nv + (j + 1) % nv
	d = i * nv + (j + 1) % nv
	return np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])


def sheet(G, uv=None, closed_u=False, closed_v=False, angle=60.0, **kw):
	"""A surface through a grid of points G[nu, nv, 3] (front: du x dv)."""
	G = np.asarray(G, float)
	nu, nv = G.shape[:2]
	if uv is None:
		uu, vv = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
		uv = np.stack([uu, vv], -1)
	return Part(G.reshape(-1, 3), grid_tris(nu, nv, closed_u, closed_v), uv=np.asarray(uv).reshape(-1, 2), angle=angle, **kw)


def lathe(profile, seg=48, axis="x", a0=0.0, a1=2 * math.pi, angle=35.0, uvs=None, **kw):
	"""A profile [(along the axis, radius)] turned about `axis`. The outside is on the left of the profile's direction
	seen with the axis to the right and the radius up (so go from +axis to -axis for an outer surface)."""
	pr = np.asarray(profile, float)
	full = abs(a1 - a0 - 2 * math.pi) < 1e-9
	n = seg + 1
	A = np.linspace(a0, a1, n)
	G = np.zeros((n, len(pr), 3))
	G[..., 0] = pr[None, :, 0]
	G[..., 1] = pr[None, :, 1] * np.sin(A)[:, None]
	G[..., 2] = pr[None, :, 1] * np.cos(A)[:, None]
	if uvs is None:
		d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]
		v = d / max(d[-1], 1e-9)
	else:
		v = np.asarray(uvs, float)
	uu, vv = np.meshgrid(np.linspace(0, 1, n), v, indexing="ij")
	p = sheet(G, uv=np.stack([uu, vv], -1), angle=angle, **kw)
	if axis == "y":
		p.xf(np.array([[0, 1.0, 0], [1, 0, 0], [0, 0, -1]]))
	elif axis == "z":
		p.xf(np.array([[0, 0, 1.0], [0, 1, 0], [1, 0, 0]]) @ np.diag([1, 1, -1.0]))
	return p


def spline(pts, n=24, closed=False):
	"""A Catmull-Rom curve (centripetal) through points; n samples (more points: evenly by length)."""
	P = np.asarray(pts, float)
	if closed:
		Q = np.concatenate([P[-1:], P, P[:2]])
	else:
		Q = np.concatenate([2 * P[:1] - P[1:2], P, 2 * P[-1:] - P[-2:-1]])
	out = []
	for i in range(1, len(Q) - 2):
		p0, p1, p2, p3 = Q[i - 1:i + 3]
		t = [0.0]
		for a, b in ((p0, p1), (p1, p2), (p2, p3)):
			t.append(t[-1] + max(np.linalg.norm(b - a), 1e-9) ** 0.5)
		u = np.linspace(t[1], t[2], 24, endpoint=False)[:, None]
		A1 = (t[1] - u) / (t[1] - t[0]) * p0 + (u - t[0]) / (t[1] - t[0]) * p1
		A2 = (t[2] - u) / (t[2] - t[1]) * p1 + (u - t[1]) / (t[2] - t[1]) * p2
		A3 = (t[3] - u) / (t[3] - t[2]) * p2 + (u - t[2]) / (t[3] - t[2]) * p3
		B1 = (t[2] - u) / (t[2] - t[0]) * A1 + (u - t[0]) / (t[2] - t[0]) * A2
		B2 = (t[3] - u) / (t[3] - t[1]) * A2 + (u - t[1]) / (t[3] - t[1]) * A3
		out.append((t[2] - u) / (t[2] - t[1]) * B1 + (u - t[1]) / (t[2] - t[1]) * B2)
	out = np.concatenate(out + ([P[:1]] if closed else [P[-1:]]))
	return resample(out, n)


def resample(P, n):
	"""n points evenly along a polyline (both ends kept)."""
	P = np.asarray(P, float)
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
	s = np.linspace(0, d[-1], n)
	return np.stack([np.interp(s, d, P[:, k]) for k in range(P.shape[1])], 1)


def tube(path, r, seg=10, caps=True, closed=False, up=(0, 1, 0), flat=1.0, angle=50.0, **kw):
	"""A round bar along a path; r: a radius or one per point; flat: the section's height against its width."""
	P = np.asarray(path, float)
	n = len(P)
	R = np.broadcast_to(np.asarray(r, float), (n,))
	T = np.zeros_like(P)
	if closed:
		T = norm(np.roll(P, -1, 0) - np.roll(P, 1, 0))
	else:
		T[1:-1] = norm(norm(P[2:] - P[1:-1]) + norm(P[1:-1] - P[:-2])) if n > 2 else T[1:-1]
		T[0], T[-1] = norm(P[1] - P[0]), norm(P[-1] - P[-2])
	F = frame(T[0], up)
	X = [F[:, 0]]
	for i in range(1, n):
		x = X[-1] - T[i] * np.dot(X[-1], T[i])
		X.append(norm(x))
	X = np.array(X)
	if closed: # spread the twist
		x = X[-1] - T[0] * np.dot(X[-1], T[0])
		x = norm(x)
		tw = math.atan2(np.dot(np.cross(x, X[0]), T[0]), np.dot(x, X[0]))
		for i in range(n):
			X[i] = rot(T[i], tw * i / n) @ X[i]
	Y = np.cross(T, X)
	A = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	G = P[:, None] + R[:, None, None] * (np.cos(A)[None, :, None] * X[:, None] + flat * np.sin(A)[None, :, None] * Y[:, None])
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
	uu, vv = np.meshgrid(d, A / (2 * math.pi), indexing="ij")
	T3 = grid_tris(n, seg, closed, True)[:, ::-1]
	V, uv = G.reshape(-1, 3), np.stack([uu, vv], -1).reshape(-1, 2)
	if caps and not closed:
		for k, e in ((0, 0), (n - 1, 1)):
			c = len(V)
			V = np.concatenate([V, P[k:k + 1]])
			uv = np.concatenate([uv, uv[k * seg:k * seg + 1]])
			ring = k * seg + np.arange(seg)
			nx = np.roll(ring, -1)
			tri = np.stack([np.full(seg, c), nx, ring], 1) if e == 0 else np.stack([np.full(seg, c), ring, nx], 1)
			T3 = np.concatenate([T3, tri])
	return Part(V, T3, uv=uv, angle=angle, **kw)


def tri2d(outline, holes=(), pts=None):
	"""Triangulates a polygon (counter-clockwise) with holes: (points, triangles); extra interior points `pts`."""
	from mathutils.geometry import delaunay_2d_cdt
	import shapely
	from shapely.geometry import Polygon
	loops = [np.asarray(outline, float)] + [np.asarray(h, float) for h in holes]
	V, E = [], []
	for l in loops:
		s = len(V)
		V += [tuple(q) for q in l]
		E += [(s + i, s + (i + 1) % len(l)) for i in range(len(l))]
	if pts is not None:
		V += [tuple(q) for q in np.asarray(pts, float)]
	v2, _, f2, ov, _, _ = delaunay_2d_cdt(V, E, [], 0, 1e-9, True)
	v2 = np.array([(q[0], q[1]) for q in v2])
	f2 = np.array([f for f in f2 if len(f) == 3], int)
	poly = Polygon(loops[0], loops[1:])
	if not poly.is_valid:
		poly = poly.buffer(0)
	c = v2[f2].mean(1)
	f2 = f2[shapely.contains_xy(poly, c[:, 0], c[:, 1])]
	a = np.cross(np.c_[v2[f2[:, 1]] - v2[f2[:, 0]], np.zeros(len(f2))], np.c_[v2[f2[:, 2]] - v2[f2[:, 0]], np.zeros(len(f2))])[:, 2]
	f2[a < 0] = f2[a < 0][:, ::-1]
	# delaunay keeps the input order for the first vertices unless it merged some
	return v2, f2[np.abs(a) > 1e-14]


def offset_loop(L, d):
	"""A closed 2D loop (counter-clockwise) moved outwards by d along its mitred normals."""
	L = np.asarray(L, float)
	e = norm(np.roll(L, -1, 0) - L)
	n = np.stack([e[:, 1], -e[:, 0]], 1)
	m = n + np.roll(n, 1, 0)
	m = m / np.maximum((m * m).sum(1, keepdims=True), 0.5) * 2
	return L + m * d


def prism(outline, h, r=0.0, holes=(), seg=2, bottom=True, axis="z", centre=True, angle=32.0, **kw):
	"""A 2D outline (counter-clockwise) pushed along z by h, its top and bottom edges rounded by r. For axis x or y the
	outline's (a, b) are (z, y) or (x, z) and it is pushed along that axis."""
	loops = [np.asarray(outline, float)] + [np.asarray(l, float) for l in holes]
	a2 = lambda l: 0.5 * np.sum(l[:, 0] * np.roll(l[:, 1], -1) - np.roll(l[:, 0], -1) * l[:, 1])
	loops[0] = loops[0] if a2(loops[0]) > 0 else loops[0][::-1]
	loops[1:] = [l if a2(l) < 0 else l[::-1] for l in loops[1:]]
	parts = []
	ins = [offset_loop(l, -r) if r > 0 else l for l in loops]
	v, f = tri2d(ins[0], ins[1:])
	z0, z1 = (-h / 2, h / 2) if centre else (0.0, h)
	V, T = [np.c_[v, np.full(len(v), z1)]], [f]
	if bottom:
		V.append(np.c_[v, np.full(len(v), z0)])
		T.append(f[:, ::-1] + len(v))
	base = sum(len(q) for q in V)
	for l in loops:
		rows = []
		if r > 0:
			for k in range(seg + 1):
				t = k / seg * math.pi / 2
				rows.append((offset_loop(l, -r * (1 - math.sin(t))), z1 - r * (1 - math.cos(t))))
			if bottom:
				for k in range(seg + 1):
					t = (1 - k / seg) * math.pi / 2
					rows.append((offset_loop(l, -r * (1 - math.sin(t))), z0 + r * (1 - math.cos(t))))
			else:
				rows.append((l, z0))
		else:
			rows = [(l, z1), (l, z0)]
		m = len(l)
		G = np.array([np.c_[q, np.full(m, z)] for q, z in rows])
		V.append(G.reshape(-1, 3))
		T.append(grid_tris(len(rows), m, False, True) + base)
		base += len(rows) * m
	p = Part(np.concatenate(V), np.concatenate(T), angle=angle, **kw)
	if axis == "x":
		p.xf(np.array([[0, 0, 1.0], [0, 1, 0], [1, 0, 0]]))
	elif axis == "y":
		p.xf(np.array([[1.0, 0, 0], [0, 0, 1], [0, 1, 0]]))
	return p


def rrect(w, h, r, n=5):
	"""A rounded rectangle outline about the origin."""
	r = min(r, w / 2 - 1e-6, h / 2 - 1e-6)
	o = []
	for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
		for i in range(n + 1):
			a = (k + i / n) * math.pi / 2
			o.append((sx * (w / 2 - r) + r * math.cos(a), sy * (h / 2 - r) + r * math.sin(a)))
	return np.array(o)


def ellipse(rx, ry, n=24, a0=0.0):
	a = a0 + np.arange(n) / n * 2 * math.pi
	return np.stack([rx * np.cos(a), ry * np.sin(a)], 1)


def round_poly(pts, r, n=4):
	"""A polygon with rounded corners (r: one radius or one a corner)."""
	P = np.asarray(pts, float)
	R = np.broadcast_to(np.asarray(r, float), (len(P),))
	o = []
	for i in range(len(P)):
		p, a, b = P[i], P[i - 1], P[(i + 1) % len(P)]
		u, v = a - p, b - p
		lu, lv = np.linalg.norm(u), np.linalg.norm(v)
		u, v = u / lu, v / lv
		th = math.acos(max(-1, min(1, float(u @ v))))
		if R[i] < 1e-5 or th > 3.1:
			o.append(p)
			continue
		d = min(R[i] / math.tan(th / 2), lu * 0.48, lv * 0.48)
		s, e = p + u * d, p + v * d
		for k in range(n + 1):
			t = k / n
			o.append((1 - t) ** 2 * s + 2 * t * (1 - t) * p + t * t * e)
	return np.array(o)


def rbox(sx, sy, sz, r=0.004, seg=2, **kw):
	"""A box about the origin with rounded edges and corners."""
	r = min(r, sx / 2.01, sy / 2.01, sz / 2.01)
	S = np.array([sx, sy, sz]) / 2 - r
	# a cube sphere: each face a grid; points = clamp + r * direction
	t = np.tan(np.linspace(-1, 1, 2 * seg + 1) * math.pi / 4) if seg > 1 else np.array([-1.0, 0.0, 1.0])
	g = np.concatenate([t[:seg + 1] if seg else t, t[seg:]])
	m = len(g)
	sg = np.concatenate([-np.ones(seg + 1), np.ones(seg + 1)])
	Ps, Ns, Ts, base = [], [], [], 0
	for ax in range(3):
		for s in (1, -1):
			a, b = (ax + 1) % 3, (ax + 2) % 3
			U, V = np.meshgrid(np.arange(m), np.arange(m), indexing="ij")
			D = np.zeros((m, m, 3))
			D[..., ax] = s
			D[..., a] = g[U]
			D[..., b] = g[V]
			D = norm(D)
			C = np.zeros((m, m, 3))
			C[..., ax] = s * S[ax]
			C[..., a] = sg[U] * S[a]
			C[..., b] = sg[V] * S[b]
			Ps.append((C + r * D).reshape(-1, 3))
			Ns.append(D.reshape(-1, 3))
			t3 = grid_tris(m, m)
			Ts.append((t3 if s > 0 else t3[:, ::-1]) + base)
			base += m * m
	P, N, T = np.concatenate(Ps), np.concatenate(Ns), np.concatenate(Ts)
	ar = np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1)
	p = Part(P, T[ar > 1e-12], N=N, **kw)
	return p


def cyl(r, h, seg=24, bevel=0.0, axis="y", r2=None, caps=(True, True), bseg=2, **kw):
	"""A cylinder (or cone: r2 at the +axis end) about the origin with rounded rims."""
	r2 = r if r2 is None else r2
	pr = []
	b = bevel
	if caps[1]:
		pr.append((h / 2, 0.0))
	if b > 0:
		for k in range(bseg + 1):
			t = k / bseg * math.pi / 2
			pr.append((h / 2 - b * (1 - math.cos(t)), r2 - b * (1 - math.sin(t))))
		for k in range(bseg + 1):
			t = (1 - k / bseg) * math.pi / 2
			pr.append((-h / 2 + b * (1 - math.cos(t)), r - b * (1 - math.sin(t))))
	else:
		pr += [(h / 2, r2), (-h / 2, r)]
	if caps[0]:
		pr.append((-h / 2, 0.0))
	return lathe(pr, seg, axis, **kw)


def hexnut(af, h, r=0.001, **kw):
	"""A hexagon (across flats af), pushed along z."""
	a = np.arange(6) * math.pi / 3 + math.pi / 6
	R = af / math.sqrt(3)
	return prism(np.stack([R * np.cos(a), R * np.sin(a)], 1), h, r, **kw)


def bolt(p, n, d=0.008, h=0.004, seg=10, socket=True, **kw):
	"""A socket-head cap: a small button with a dark hexagon in it; its foot at p, along n."""
	kw.setdefault("kind", METAL)
	kw.setdefault("col", 0x8d9096)
	c = cyl(d / 2, h, seg, h * 0.35, "z", bseg=1).move(0, 0, h / 2)
	F = frame(n)
	out = [c.xf(F, p).set(**kw)]
	if socket:
		s = lathe([(0, 0), (0, d * 0.27)][::-1], 6, "z").move(0, 0, h + 0.0002)
		s.N[:] = (0, 0, 1)
		if np.cross(s.P[s.T[0, 1]] - s.P[s.T[0, 0]], s.P[s.T[0, 2]] - s.P[s.T[0, 0]])[2] < 0:
			s.T = s.T[:, ::-1]
		k2 = dict(kw)
		k2.update(kind=MATTE, col=0x0a0a0b)
		out.append(s.xf(F, p).set(**{k: v for k, v in k2.items() if k in ("kind", "bone", "col", "name", "lod")}))
	return out


def airfoil(chord, thick, camber=0.05, n=14, te=0.003):
	"""An inverted wing section, (back from the leading edge, up): counter-clockwise; it pushes down."""
	t = (1 - np.cos(np.linspace(0, math.pi, n))) / 2
	yt = 5 * thick * (0.2969 * np.sqrt(t) - 0.126 * t - 0.3516 * t ** 2 + 0.2843 * t ** 3 - 0.1036 * t ** 4) + te / chord * t / 2
	yc = -4 * camber * t * (1 - t)
	up = np.stack([t, yc + yt], 1)
	lo = np.stack([t, yc - yt], 1)
	o = np.concatenate([up[::-1], lo[1:]])
	return o * chord


class Model:
	def __init__(self):
		self.parts = []

	def add(self, p, mirror=False, **kw):
		if p is None:
			return self
		if isinstance(p, (list, tuple)):
			for q in p:
				self.add(q, mirror, **kw)
			return self
		p.set(**kw)
		self.parts.append(p)
		if mirror:
			self.parts.append(p.mirrored())
		return self

	def tris(self):
		return sum(len(p.T) for p in self.parts)

	def report(self):
		by = {}
		for p in self.parts:
			k = p.name.split(".")[0] or "?"
			by[k] = by.get(k, 0) + len(p.T)
		return ", ".join("%s %d" % kv for kv in sorted(by.items(), key=lambda x: -x[1])) + " = %d" % self.tris()


# =============================================================================
# through Blender
# =============================================================================

def to_bpy(p, name="tmp"):
	import bpy
	me = bpy.data.meshes.new(name)
	me.from_pydata(p.P.tolist(), [], p.T.tolist())
	me.update()
	ob = bpy.data.objects.new(name, me)
	bpy.context.scene.collection.objects.link(ob)
	return ob


def from_bpy(ob, like=None, angle=35.0, **kw):
	import bpy
	dg = bpy.context.evaluated_depsgraph_get()
	ev = ob.evaluated_get(dg)
	me = ev.to_mesh()
	me.calc_loop_triangles()
	P = np.zeros(len(me.vertices) * 3)
	me.vertices.foreach_get("co", P)
	T = np.zeros(len(me.loop_triangles) * 3, int)
	me.loop_triangles.foreach_get("vertices", T)
	ev.to_mesh_clear()
	if like is not None:
		kw = {"kind": like.kind, "bone": like.bone, "col": like.col, "name": like.name, **kw}
	return Part(P.reshape(-1, 3), T.reshape(-1, 3), angle=angle, **kw)


def drop(ob):
	import bpy
	me = ob.data
	bpy.data.objects.remove(ob, do_unlink=True)
	bpy.data.meshes.remove(me)


def weld(P, T, tol=1e-5):
	_, first, inv = np.unique(np.round(P / tol).astype(np.int64), axis=0, return_index=True, return_inverse=True)
	T = inv.reshape(-1)[T]
	T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
	return P[first], T


def boolean(a, b, op="DIFFERENCE", angle=30.0):
	"""a op b (closed meshes) with Blender's exact solver."""
	import bpy
	a2, b2 = a.copy(), b.copy()
	a2.P, a2.T = weld(a.P, a.T)
	b2.P, b2.T = weld(b.P, b.T)
	oa, ob = to_bpy(a2, "a"), to_bpy(b2, "b")
	m = oa.modifiers.new("b", "BOOLEAN")
	m.object = ob
	m.operation = op
	m.solver = "EXACT"
	r = from_bpy(oa, a, angle)
	drop(oa)
	drop(ob)
	return r


def bevel(p, w=0.003, seg=2, limit=30.0, angle=40.0):
	import bpy
	q = p.copy()
	q.P, q.T = weld(p.P, p.T)
	ob = to_bpy(q)
	m0 = ob.modifiers.new("d", "DECIMATE")
	m0.decimate_type = "DISSOLVE"
	m0.angle_limit = math.radians(1.0)
	m = ob.modifiers.new("b", "BEVEL")
	m.width = w
	m.segments = seg
	m.limit_method = "ANGLE"
	m.angle_limit = math.radians(limit)
	m.use_clamp_overlap = True
	r = from_bpy(ob, p, angle)
	drop(ob)
	return r


def subsurf(V, F, level=2, creases=None, angle=60.0, mirror=False, **kw):
	"""A Catmull-Clark surface of a cage (points, faces of 3-4); creases {(i, j): 0..1}."""
	import bpy
	me = bpy.data.meshes.new("cage")
	me.from_pydata([tuple(v) for v in V], [], [tuple(f) for f in F])
	me.update()
	if creases:
		at = me.attributes.new("crease_edge", "FLOAT", "EDGE")
		for e in me.edges:
			k = tuple(sorted(e.vertices))
			at.data[e.index].value = creases.get(k, creases.get((k[1], k[0]), 0.0))
	ob = bpy.data.objects.new("cage", me)
	bpy.context.scene.collection.objects.link(ob)
	m = ob.modifiers.new("s", "SUBSURF")
	m.levels = m.render_levels = level
	r = from_bpy(ob, None, angle, **kw)
	drop(ob)
	return r


def decimate(p, tris, angle=60.0):
	import bpy
	if len(p.T) <= tris:
		return p
	q = p.copy()
	q.P, q.T = weld(p.P, p.T)
	ob = to_bpy(q)
	m = ob.modifiers.new("d", "DECIMATE")
	m.ratio = tris / len(q.T)
	r = from_bpy(ob, p, angle)
	drop(ob)
	return r


# =============================================================================
# soft shapes: signed distance fields turned into meshes
# =============================================================================

def stand_in(m, p, tris=None, part=None):
	"""Keeps p's shape in the lighter meshes, where the simplifier would tear it (tubes, a helmet): p itself (already in m)
	shows in the full one only, a coarser copy - `part`, or p with about `tris` triangles - in the lighter ones, as it is.
	Only with pack_car.gd's marks=1."""
	q = decimate(p.copy(), tris) if part is None else part
	q.name, q.lod = p.name + ".stand", 4
	q.P = q.P + q.N * .0004 # (so that no corner is taken for one of the fine part's)
	p.lod |= 1
	return m.add(q, lod=4)


def smin(a, b, k):
	h = np.maximum(k - np.abs(a - b), 0) / k
	return np.minimum(a, b) - h * h * k * 0.25


def sd_capsule(p, a, b, ra, rb=None):
	rb = ra if rb is None else rb
	a, b = np.asarray(a, float), np.asarray(b, float)
	pa, ba = p - a, b - a
	h = np.clip((pa @ ba) / max(ba @ ba, 1e-12), 0, 1)
	return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)


def sd_ellipsoid(p, c, r, M=None):
	q = p - np.asarray(c, float)
	if M is not None:
		q = q @ np.asarray(M)
	r = np.asarray(r, float)
	k0 = np.linalg.norm(q / r, axis=-1)
	k1 = np.linalg.norm(q / (r * r), axis=-1)
	return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def sd_box(p, c, half, r=0.0, M=None):
	q = p - np.asarray(c, float)
	if M is not None:
		q = q @ np.asarray(M)
	d = np.abs(q) - (np.asarray(half, float) - r)
	return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - r


def mesh_sdf(f, lo, hi, h, tris=None, **kw):
	"""The zero surface of f(points) in a box, voxel h, thinned to about `tris`; normals from the field."""
	from skimage.measure import marching_cubes
	lo, hi = np.asarray(lo, float), np.asarray(hi, float)
	n = np.ceil((hi - lo) / h).astype(int) + 1
	ax = [lo[k] + np.arange(n[k]) * h for k in range(3)]
	X = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
	D = f(X.reshape(-1, 3)).reshape(n)
	v, t, _, _ = marching_cubes(D, 0.0, spacing=(h, h, h))
	v = v + lo
	a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
	e = h * 0.5
	def grad(q):
		return norm(np.stack([f(q + e * np.eye(3)[k]) - f(q - e * np.eye(3)[k]) for k in range(3)], -1))
	g = grad(v[t].mean(1))
	if ((a * g).sum(1)).mean() < 0:
		t = t[:, ::-1]
	p = Part(v, t, angle=None, N=grad(v), **kw)
	if tris and len(t) > tris:
		p = decimate(p, tris)
		p.P, p.T = weld(p.P, p.T)
		p.UV = np.zeros((len(p.P), 2))
		p.N = grad(p.P)
	return p


def split(p, g):
	"""Cuts a part's triangles along g(points) = 0, so a colour can end in a sharp line there."""
	v = g(p.P)
	s = v > 0
	T = p.T
	k = s[T].sum(1)
	keep = T[(k == 0) | (k == 3)]
	cut = T[(k == 1) | (k == 2)]
	if not len(cut):
		return p
	# turn each so its lone corner is first
	st = s[cut]
	lone = np.where(st.sum(1) == 1, st.argmax(1), (~st).argmax(1))
	i = np.arange(len(cut))
	a, b, c = cut[i, lone], cut[i, (lone + 1) % 3], cut[i, (lone + 2) % 3]
	E = np.concatenate([np.stack([a, b], 1), np.stack([a, c], 1)])
	E.sort(1)
	U, inv = np.unique(E, axis=0, return_inverse=True)
	inv = inv.reshape(-1)
	t = np.clip(v[U[:, 0]] / (v[U[:, 0]] - v[U[:, 1]]), .02, .98)[:, None]
	base = len(p.P)
	mix = lambda A: A[U[:, 0]] * (1 - t) + A[U[:, 1]] * t
	p.P = np.concatenate([p.P, mix(p.P)])
	p.N = np.concatenate([p.N, norm(mix(p.N))])
	p.UV = np.concatenate([p.UV, mix(p.UV)])
	ab, ac = base + inv[:len(cut)], base + inv[len(cut):]
	p.T = np.concatenate([keep, np.stack([a, ab, ac], 1), np.stack([ab, b, c], 1), np.stack([ab, c, ac], 1)])
	return p


def band(h, c, w, col, also=None):
	"""A colour() layer: the band |h(points) - c| < w (where also(points) > 0)."""
	f = lambda P: w - np.abs(h(P) - c)
	g = f if also is None else (lambda P: np.minimum(f(P), also(P)))
	return (g, col, [lambda P: h(P) - c - w, lambda P: h(P) - c + w] + ([also] if also is not None else []))


def colour(p, layers, base=None):
	"""Colours with sharp edges: layers of (g, colour): where g(points) > 0 it takes the colour; the last one wins."""
	for l in layers:
		for g in l[2] if len(l) > 2 else (l[0],): # (narrow bands name their two edges: a band inside a triangle would be missed)
			split(p, g)
	c = p.P[p.T].mean(1)
	C = np.tile(p.col if base is None else lin(base), (len(p.T), 1))
	for g, col in (l[:2] for l in layers):
		C[g(c) > 0] = lin(col) if isinstance(col, int) else col
	key = np.concatenate([p.T.reshape(-1, 1), np.round(np.repeat(C, 3, 0) * 4096).astype(np.int64)], 1)
	_, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
	vi = p.T.reshape(-1)[first]
	p.P, p.N, p.UV = p.P[vi], p.N[vi], p.UV[vi]
	p.C = np.repeat(C, 3, 0)[first]
	p.T = inv.reshape(-1, 3)
	return p

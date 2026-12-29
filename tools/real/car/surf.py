"""surf.py: the body's skins. A Skin is a smooth B-spline surface over a net of points; Trim cuts it into panels:
holes (wheel arches, vents, the cockpit), gaps between panels, each edge rounded and folded inwards, and all of it
keeps the smooth surface's own normals, so reflections run through cuts and joints without a wobble.

	skin = Skin(net)                     # net[i, j] = points: i along the car, j across it
	uv = skin.side([(z, y), ...], +1)    # a curve seen from the side, laid on the skin
	uv = skin.top([(x, z), ...])         # a curve seen from above
	panels = trim(skin, holes=[uv, ...], gaps=[(uv, width, closed), ...], flange=0.012)
	patch = trim(skin, only=uv, inset=0.003)   # the piece that fits a hole (a lamp's lens)"""
import math
import numpy as np
from lib import Part, norm, grid_tris, resample


class Skin:
	"""A smooth (twice differentiable) surface through its net's points, give or take `fair` metres (it takes out what
	would be dents in the reflections); u and v run in metres, about."""

	def __init__(self, net, fair=0.002):
		from scipy.interpolate import RectBivariateSpline
		self.pts = P = np.asarray(net, float)
		n, m = P.shape[:2]
		self.u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
		self.v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))]
		self.U, self.V = self.u[-1], self.v[-1]
		self.f = [RectBivariateSpline(self.u, self.v, P[..., k], s=n * m * fair * fair) for k in range(3)]
		self._bvh = None

	def ev(self, uv, d=False):
		"""Points at uv (u along, v across); with d also the two derivatives."""
		uv = np.asarray(uv, float)
		u, v = np.clip(uv[..., 0], 0, self.U), np.clip(uv[..., 1], 0, self.V)
		P = np.stack([f.ev(u, v) for f in self.f], -1)
		if not d:
			return P
		return P, np.stack([f.ev(u, v, dx=1) for f in self.f], -1), np.stack([f.ev(u, v, dy=1) for f in self.f], -1)

	def nor(self, uv):
		_, U, V = self.ev(uv, True)
		return norm(np.cross(U, V))

	def bvh(self):
		if self._bvh is None:
			from mathutils.bvhtree import BVHTree
			U = np.unique(np.concatenate([np.linspace(a, b, 9) for a, b in zip(self.u[:-1], self.u[1:])]))
			V = np.unique(np.concatenate([np.linspace(a, b, 7) for a, b in zip(self.v[:-1], self.v[1:])]))
			self._uv = np.stack(np.meshgrid(U, V, indexing="ij"), -1)
			P = self.ev(self._uv).reshape(-1, 3)
			self._uv = self._uv.reshape(-1, 2)
			self._T = grid_tris(len(U), len(V))
			self._P = P
			self._bvh = BVHTree.FromPolygons(P.tolist(), self._T.tolist())
		return self._bvh

	def ray(self, o, d, last=False):
		"""uv where a ray meets the skin (the first hit, or the last), or None."""
		from mathutils import Vector
		t = self.bvh()
		o, d = Vector(o), Vector(d)
		hit = None
		for _ in range(12):
			p, _, i, _ = t.ray_cast(o, d)
			if p is None:
				break
			hit = (np.array(p), i)
			if not last:
				break
			o = p + d * 1e-4
		if hit is None:
			return None
		p, i = hit
		a, b, c = self._P[self._T[i]]
		v0, v1, v2 = b - a, c - a, p - a
		d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
		k = d00 * d11 - d01 * d01
		w1, w2 = (d11 * d20 - d01 * d21) / k, (d00 * d21 - d01 * d20) / k
		uv = self._uv[self._T[i]]
		uv = uv[0] * (1 - w1 - w2) + uv[1] * w1 + uv[2] * w2
		# a few Newton steps: the point stays on the ray
		dd = norm(np.array(d))
		oo = np.array(o)
		for _ in range(4):
			P, U, V = self.ev(uv, True)
			r = P - oo
			r = r - dd * (r @ dd)
			U = U - dd * (U @ dd)
			V = V - dd * (V @ dd)
			A = np.stack([U, V], 1)
			s, *_ = np.linalg.lstsq(A, -r, rcond=None)
			if np.abs(s).max() > 0.05:
				break
			uv = uv + s
		return uv

	def near(self, p):
		"""uv of the skin's nearest point to p."""
		from mathutils import Vector
		t = self.bvh()
		q, n, i, _ = t.find_nearest(Vector(p))
		n = np.array(n)
		uv = self.ray(np.array(q) + n * 0.02, -n)
		return uv if uv is not None else self._uv[self._T[i]].mean(0)

	def side(self, zy, sx=1, from_x=3.0):
		"""A curve of (z, y) seen from the left (sx = 1) or the right, as uv on the skin (missed points are left out)."""
		out = [self.ray((sx * from_x, y, z), (-sx, 0, 0)) for z, y in zy]
		return np.array([q for q in out if q is not None])

	def top(self, xz, from_y=3.0):
		out = [self.ray((x, from_y, z), (0, -1, 0)) for x, z in xz]
		return np.array([q for q in out if q is not None])

	def front(self, xy, from_z=6.0, back=False):
		s = -1.0 if back else 1.0
		out = [self.ray((x, y, s * from_z), (0, 0, -s)) for x, y in xy]
		return np.array([q for q in out if q is not None])

	def proj(self, pts, d):
		"""Points moved along direction d onto the skin."""
		d = norm(np.asarray(d, float))
		out = [self.ray(np.asarray(p, float) - d * 2.0, d) for p in pts]
		return np.array([q for q in out if q is not None])

	def step(self, uv, dirs, dist):
		"""uv moved by `dist` along tangent directions `dirs` (3D)."""
		uv = np.asarray(uv, float).copy()
		dist = np.broadcast_to(np.asarray(dist, float), uv.shape[:-1])
		k = max(1, int(np.ceil(np.abs(dist).max() / 0.01)))
		for _ in range(k):
			_, U, V = self.ev(uv, True)
			a, b, c = (U * U).sum(-1), (U * V).sum(-1), (V * V).sum(-1)
			e, f = (U * dirs).sum(-1), (V * dirs).sum(-1)
			det = a * c - b * b
			uv += np.stack([(c * e - b * f) / det, (a * f - b * e) / det], -1) * (dist / k)[..., None]
		return uv

	def offset(self, uv, dist, closed=True):
		"""A curve on the skin moved sideways in the surface (to the right of its direction seen from outside)."""
		uv = np.asarray(uv, float)
		P = self.ev(uv)
		N = self.nor(uv)
		if closed:
			T = norm(np.roll(P, -1, 0) - np.roll(P, 1, 0))
		else:
			T = norm(np.gradient(P, axis=0))
		return self.step(uv, np.cross(T, N), dist)


def tidy(skin, uv, tol=0.0002, hmax=0.035, hmin=0.002, closed=True, keep=()):
	"""A curve on the skin with as few points as its bends in space allow."""
	uv = np.asarray(uv, float)
	if closed:
		uv = np.concatenate([uv, uv[:1]])
	P = skin.ev(uv)
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
	m = max(16, int(d[-1] / 0.0015))
	s = np.linspace(0, d[-1], m)
	uvd = np.stack([np.interp(s, d, uv[:, 0]), np.interp(s, d, uv[:, 1])], 1)
	Q = skin.ev(uvd)
	k = 3
	if closed:
		a, c = np.roll(Q[:-1], k, 0), np.roll(Q[:-1], -k, 0)
		b = Q[:-1]
	else:
		idx = np.arange(m - 1)
		a, b, c = Q[np.maximum(idx - k, 0)], Q[idx], Q[np.minimum(idx + k, m - 1)]
	h = s[1] * k
	cur = np.linalg.norm(a - 2 * b + c, axis=1) / (h * h)
	cur = np.convolve(np.r_[cur[-2:], cur, cur[:2]], np.ones(5) / 5, "valid") if closed else cur
	step = np.clip(np.sqrt(8 * tol / np.maximum(cur, 1e-6)), hmin, hmax)
	t = np.r_[0, np.cumsum(s[1] / step)]
	n = max(6 if closed else 2, int(math.ceil(t[-1])))
	ss = np.interp(np.linspace(0, t[-1], n + 1), t, s)
	r = np.stack([np.interp(ss, s, uvd[:, 0]), np.interp(ss, s, uvd[:, 1])], 1)
	return r[:-1] if closed else r


def lines(skin, tol=0.00035, hmin=0.008, hmax=0.06):
	"""Parameter lines along and across, closer where the skin bends more."""
	out = []
	for ax in (0, 1):
		n, o = (skin.U, skin.V) if ax == 0 else (skin.V, skin.U)
		U = np.linspace(0, n, int(n / 0.012) + 1)
		V = np.linspace(0, o, int(o / 0.04) + 1)
		G = np.stack(np.meshgrid(U, V, indexing="ij"), -1)
		if ax == 1:
			G = G[..., ::-1]
		P = skin.ev(G)
		N = skin.nor(G)
		d1 = np.linalg.norm(np.diff(P, axis=0), axis=2)
		dn = np.linalg.norm(np.diff(N, axis=0), axis=2)
		c = dn / np.maximum(d1, 1e-6)
		need = d1 / np.clip(np.sqrt(8 * tol / np.maximum(c, 1e-6)), hmin, hmax)
		t = np.r_[0, np.cumsum(np.quantile(need, 0.9, axis=1))]
		k = int(math.ceil(t[-1]))
		out.append(np.interp(np.linspace(0, t[-1], k + 1), t, U))
		must = getattr(skin, "must", (None, None))[ax] # (a skin may name lines that have to be there: where its bends begin and end)
		if must is not None:
			m = np.asarray(must, float)
			q = out[-1][1:-1]
			near = np.abs(q[:, None] - m[None]).min(1)
			gap = np.interp(q, (out[-1][1:] + out[-1][:-1]) / 2, np.diff(out[-1]))
			out[-1] = np.unique(np.r_[0, q[near > .45 * gap], m[(m > .002) & (m < n - .002)], n])
	return out


def trim(skin, holes=(), gaps=(), only=None, inset=0.0, r=0.0018, flange=0.012, tol=0.00035, hmin=0.008, hmax=0.06,
		edge_tol=0.0002, edge_hmax=0.03, no_flange=None, offset=0.0, min_area=2e-4, **kw):
	"""The skin's panels as Parts. holes: closed uv curves cut out; gaps: (uv, width, closed) grooves right through;
	only: just the piece inside this curve, `inset` smaller. Every edge is rounded with radius r and folded in by
	`flange` (None: a plain edge). no_flange(points) -> mask of edge points that stay plain. offset: moved out by this."""
	import shapely
	from shapely.geometry import Polygon, MultiPolygon, box
	from shapely.ops import unary_union
	from mathutils.geometry import delaunay_2d_cdt
	lu, lv = lines(skin, tol, hmin, hmax)
	# u and v run in metres: the plane of the triangulation
	to = back = lambda uv: np.asarray(uv, float)
	if only is not None:
		c = tidy(skin, only, edge_tol, edge_hmax)
		dom = Polygon(to(c)).buffer(0)
		if inset:
			P = skin.ev(c)
			ccw = _ccw(c)
			c2 = skin.offset(c if ccw else c[::-1], -inset)
			dom = Polygon(to(c2)).buffer(0)
	else:
		edge = np.concatenate([np.c_[lu, np.zeros(len(lu))], np.c_[np.full(len(lv) - 1, skin.U), lv[1:]],
			np.c_[lu[::-1][1:], np.full(len(lu) - 1, skin.V)], np.c_[np.zeros(len(lv) - 2), lv[::-1][1:-1]]])
		dom = Polygon(to(edge))
	cut = []
	for h in holes:
		if isinstance(h, tuple): # an open curve, closed by points outside the skin
			q = np.concatenate([tidy(skin, h[0], edge_tol, edge_hmax, closed=False), np.asarray(h[1], float)])
		else:
			q = tidy(skin, h, edge_tol, edge_hmax)
		cut.append(Polygon(q).buffer(0))
	for g in gaps:
		c, w, closed = g
		c = tidy(skin, c, edge_tol, edge_hmax, closed=closed)
		wh = w / 2 + r
		if closed:
			a, b = skin.offset(c, wh), skin.offset(c, -wh)
			ring = Polygon(to(a)).buffer(0).symmetric_difference(Polygon(to(b)).buffer(0))
			cut.append(ring)
		else:
			a, b = skin.offset(c, wh, False), skin.offset(c, -wh, False)
			cut.append(Polygon(np.concatenate([to(a), to(b)[::-1]])).buffer(0))
	if cut:
		dom = dom.difference(unary_union(cut))
	polys = list(dom.geoms) if isinstance(dom, MultiPolygon) else [dom]
	out = []
	tu, tv = to(np.c_[lu, np.zeros(len(lu))])[:, 0], to(np.c_[np.zeros(len(lv)), lv])[:, 1]
	gx, gy = np.meshgrid(tu, tv, indexing="ij")
	grid = np.stack([gx.ravel(), gy.ravel()], 1)
	hu = np.interp(gx.ravel(), (tu[1:] + tu[:-1]) / 2, np.diff(tu))
	hv = np.interp(gy.ravel(), (tv[1:] + tv[:-1]) / 2, np.diff(tv))
	hh = np.minimum(hu, hv)
	for poly in polys:
		if not isinstance(poly, Polygon) or poly.area < min_area:
			continue
		rings = [np.array(q.coords)[:-1] for q in [poly.exterior] + list(poly.interiors) if Polygon(q).area > 1e-7]
		rings = [_clean(q) for q in rings]
		inside = shapely.contains_xy(poly, grid[:, 0], grid[:, 1])
		g2 = grid[inside]
		if len(g2):
			dist = shapely.distance(shapely.points(g2), poly.boundary)
			g2 = g2[dist > 0.42 * np.clip(hh[inside], 0, edge_hmax * 1.6)]
		V2, E = [], []
		for q in rings:
			s = len(V2)
			V2 += [tuple(p) for p in q]
			E += [(s + i, s + (i + 1) % len(q)) for i in range(len(q))]
		V2 += [tuple(p) for p in g2]
		if getattr(skin, "even", False):
			# (each cell of the grid counts as a square: no triangle leaps over the close lines of a bend)
			iu, iv = np.arange(len(tu), dtype=float), np.arange(len(tv), dtype=float)
			W2 = np.array(V2)
			W2 = np.c_[np.interp(W2[:, 0], tu, iu), np.interp(W2[:, 1], tv, iv)]
			v2, _, f2, _, _, _ = delaunay_2d_cdt([tuple(p) for p in W2], E, [], 0, 1e-9, False)
			v2 = np.array([(np.interp(p[0], iu, tu), np.interp(p[1], iv, tv)) for p in v2])
		else:
			v2, _, f2, _, _, _ = delaunay_2d_cdt(V2, E, [], 0, 1e-9, False)
			v2 = np.array([(p[0], p[1]) for p in v2])
		f2 = np.array([f for f in f2 if len(f) == 3], int)
		c = v2[f2].mean(1)
		pp = Polygon(rings[0], rings[1:])
		pp = pp if pp.is_valid else pp.buffer(0)
		f2 = f2[shapely.contains_xy(pp, c[:, 0], c[:, 1])]
		a = v2[f2[:, 1]] - v2[f2[:, 0]]
		b = v2[f2[:, 2]] - v2[f2[:, 0]]
		cr = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
		f2[cr < 0] = f2[cr < 0][:, ::-1]
		f2 = f2[np.abs(cr) > 1e-13]
		uv = back(v2)
		P, Uu, Vv = skin.ev(uv, True)
		N = norm(np.cross(Uu, Vv))
		Pa, Na, Ta = [P + N * offset], [N], [f2]
		base = len(P)
		if flange is not None:
			for q in rings:
				q = np.asarray(q)
				cuv = back(q)
				p, n = skin.ev(cuv) , skin.nor(cuv)
				p = p + n * offset
				t = norm(np.roll(p, -1, 0) - np.roll(p, 1, 0))
				ar = 0.5 * np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1])
				# outwards: the exterior ring's right, a hole's inside. The panel lies left of a ccw exterior.
				is_ext = q is rings[0] or np.allclose(q, rings[0]) if len(q) == len(rings[0]) else False
				ccw = ar > 0
				left_in = ccw if is_ext else (not ccw)
				o = norm(np.cross(t, n)) * (1 if left_in else -1)
				mask = no_flange(p) if no_flange is not None else np.zeros(len(p), bool)
				rows = [(p, n), (p + o * r * 0.7071 - n * r * 0.2929, norm(n + o)), (p + o * r - n * r, o)]
				if flange > r:
					rows.append((p + o * r - n * flange, o))
				k = len(rows)
				G = np.array([x[0] for x in rows]).reshape(-1, 3)
				Nn = np.array([x[1] for x in rows]).reshape(-1, 3)
				m = len(p)
				tt = grid_tris(k, m, False, True)
				keep = ~(mask[tt % m].all(1))
				tt = tt[keep]
				if left_in:
					tt = tt
				else:
					tt = tt[:, ::-1]
				Pa.append(G)
				Na.append(Nn)
				Ta.append(tt + base)
				base += k * m
		part = Part(np.concatenate(Pa), np.concatenate(Ta), N=np.concatenate(Na), **kw)
		_drop_unused(part)
		out.append(fix_winding(part))
	return out


def _ccw(uv):
	return np.sum(uv[:, 0] * np.roll(uv[:, 1], -1) - np.roll(uv[:, 0], -1) * uv[:, 1]) > 0


def _clean(q, eps=1e-5):
	d = np.linalg.norm(q - np.roll(q, 1, 0), axis=1)
	return q[d > eps]


def _drop_unused(p):
	used = np.zeros(len(p.P), bool)
	used[p.T.ravel()] = True
	ix = np.cumsum(used) - 1
	p.P, p.N, p.UV = p.P[used], p.N[used], p.UV[used]
	if p.C is not None:
		p.C = p.C[used]
	p.T = ix[p.T]


def fix_winding(p):
	"""Triangles turned to agree with the vertex normals."""
	T = p.T
	n = np.cross(p.P[T[:, 1]] - p.P[T[:, 0]], p.P[T[:, 2]] - p.P[T[:, 0]])
	bad = (n * p.N[T].sum(1)).sum(1) < 0
	p.T[bad] = p.T[bad][:, ::-1]
	return p

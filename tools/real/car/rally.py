"""rally.py: what the two rally cars (quadra, drifter) share: a body's net from its feature lines (sill, waist, shoulder,
belt, roof edge, middle), bands round the nose and the tail, box-flared arches with their wheel houses, gravel tyres,
struts, mud flaps, rally lamps, and the inside of a rally car: cage, seats, lever, handbrake, boxes, dials.

	net = loft(STATIONS, SOFT)            # stations of feature points -> the net of a Net (a surf.Skin)
	s = Body(STATIONS, SOFT); s.col           # s.col[j]: where feature j runs (its v on the left; the right one: s.V - v)"""
import math
import numpy as np
from lib import *
import surf
import atlas
import rig as rigs
from pieces import *

# =============================================================================
# surfaces from feature lines
# =============================================================================

def _stations(S, soft, h, nc):
	"""Rows through control stations S[K, J, c]: straight between them, each bend rounded over `soft` metres either way."""
	S = np.asarray(S, float)
	K = len(S)
	seg = np.maximum(np.linalg.norm(np.diff(S[..., :3], axis=0), axis=2).mean(1), 1e-6)
	soft = np.broadcast_to(np.asarray(soft, float), (K,))
	wl = np.r_[0, np.minimum(.5, soft[1:] / seg)]
	wr = np.r_[np.minimum(.5, soft[:-1] / seg), 0]
	wl[-1] = wr[0] = 0
	tt = []
	for k in range(K):
		a, b = k - wl[k], k + wr[k]
		tt += list(np.linspace(a, b, nc)) if b > a else [k]
		if k < K - 1:
			b2 = k + 1 - wl[k + 1]
			n = int(math.ceil((b2 - b) * seg[k] / h))
			if n > 1:
				tt += list(np.linspace(b, b2, n + 1)[1:-1])
	tt = np.unique(np.round(tt, 6))
	keep = [tt[0]]
	for t in tt[1:]:
		k = min(int(t), K - 2)
		if (t - keep[-1]) * seg[k] > .0025:
			keep.append(t)
	keep[-1] = tt[-1]
	def lerp(t):
		k = min(int(t), K - 2)
		return S[k] + (S[k + 1] - S[k]) * (t - k)
	out = []
	for t in keep:
		k = int(round(t))
		if 0 < k < K - 1 and k - wl[k] <= t <= k + wr[k]:
			A, P, B = lerp(k - wl[k]), S[k], lerp(k + wr[k])
			u = (t - (k - wl[k])) / (wl[k] + wr[k])
			out.append((1 - u) ** 2 * A + 2 * u * (1 - u) * P + u * u * B)
		else:
			out.append(lerp(t))
	return np.array(out), np.array(keep)


def _section(q, bulge, na, nf):
	"""One half of a cross-section: corners q[J, (x, y, z, r)] from the sill to the middle, each rounded; the last piece is a
	crown that runs level over the middle. The count of points never changes."""
	P, r = q[:, :3], q[:, 3]
	J = len(P)
	cen = P[-1]
	last = lambda s: P[-2] + (cen - P[-2]) * np.array([s, 1 - (1 - s) ** 2, 1 - (1 - s) ** 2])
	arcs = [None] * J
	for j in range(1, J - 1):
		u = P[j - 1] - P[j]
		v = (cen - P[j]) * [1, 2, 2] if j == J - 2 else P[j + 1] - P[j]
		lu, lv = np.linalg.norm(u), np.linalg.norm(v)
		u, v = u / lu, v / lv
		th = math.acos(max(-1.0, min(1.0, float(u @ v))))
		d = max(r[j] / max(math.tan(th / 2), 1e-6), .003)
		du, dv = min(d, .38 * lu), min(d, .38 * lv) # (room for the flat between two bends)
		a = P[j] + u * du
		b = last(dv / lv) if j == J - 2 else P[j] + v * dv
		t = np.linspace(0, 1, na)[:, None]
		arcs[j] = (1 - t) ** 2 * a + 2 * t * (1 - t) * P[j] + t * t * b
	out = [P[:1]]
	for j in range(J - 1):
		a = P[0] if j == 0 else arcs[j][-1]
		t = np.linspace(0, 1, nf[j] + 2)[1:-1, None]
		if j == J - 2:
			s0 = np.interp(a[0], sorted([P[-2][0], cen[0]]), [0, 1] if P[-2][0] < cen[0] else [1, 0])
			out.append(np.array([last(s0 + (1 - s0) * k) for k in t[:, 0]]).reshape(-1, 3))
			break
		b = arcs[j + 1][0]
		n = np.array([b[1] - a[1], a[0] - b[0], 0.0])
		n = n / max(np.linalg.norm(n), 1e-9)
		out.append(a + (b - a) * t + n * bulge[j] * 4 * t * (1 - t))
		out.append(arcs[j + 1])
	out.append(P[-1:])
	return np.concatenate(out)


def loft(stations, soft, bulge=None, na=6, nf=None, h=.11, nc=7):
	"""The net of a whole body. stations[K][J] = (x, y, z, r): feature points from the left sill to the middle line, r how round the
	section is there; soft[K]: metres over which the lines bend at a station. bulge[j]: how far the panel above feature j
	swells. Returns (net, index of each feature's middle across the net)."""
	J = len(stations[0])
	bulge = [0.0] * (J - 1) if bulge is None else bulge
	nf = [3] * (J - 1) if nf is None else nf
	rows, tt = _stations(stations, soft, h, nc)
	net = []
	for q in rows:
		l = _section(q, bulge, na, nf)
		net.append(np.concatenate([l, l[-2::-1] * [-1, 1, 1]]))
	at, i = [0], 1
	for j in range(J - 2):
		i += nf[j]
		at.append(i + (na - 1) / 2)
		i += na
	at.append(i + nf[J - 2])
	return np.array(net), np.array(at), tt


def joint(paths, r, n=7):
	"""Curves in uv put end to end, the corners between them rounded."""
	o = [np.asarray(p, float) for p in paths]
	out = o[0]
	for p in o[1:]:
		a, b = out, p
		c = (a[-1] + b[0]) / 2
		a = a[np.linalg.norm(a - c, axis=1) > r]
		b = b[np.linalg.norm(b - c, axis=1) > r]
		t = np.linspace(0, 1, n)[:, None]
		out = np.concatenate([a, (1 - t) ** 2 * a[-1] + 2 * t * (1 - t) * c + t * t * b[0], b])
	return out


class _Hermite:
	"""A surface through a grid of values that never overshoots between them, however uneven the grid (modified Akima slopes both
	ways, bicubic patches), with RectBivariateSpline's ev()."""

	def __init__(self, u, v, Z):
		from scipy.interpolate import Akima1DInterpolator as A
		slope = lambda x, y: A(x, y, axis=0, method="makima")(x, nu=1)
		self.u, self.v, self.Z = u, v, Z
		self.U, self.V = slope(u, Z), slope(v, Z.T).T
		self.W = slope(u, self.V)

	def ev(self, x, y, dx=0, dy=0):
		x, y = np.broadcast_arrays(np.asarray(x, float), np.asarray(y, float))
		i = np.clip(np.searchsorted(self.u, x, "right") - 1, 0, len(self.u) - 2)
		j = np.clip(np.searchsorted(self.v, y, "right") - 1, 0, len(self.v) - 2)
		h, k = self.u[i + 1] - self.u[i], self.v[j + 1] - self.v[j]
		def basis(t, l, d):
			if d == 0:
				return (1 + 2 * t) * (1 - t) ** 2, t * (1 - t) ** 2 * l, t * t * (3 - 2 * t), t * t * (t - 1) * l
			return 6 * t * (t - 1) / l, (1 - t) * (1 - 3 * t), 6 * t * (1 - t) / l, t * (3 * t - 2)
		a, b = basis((x - self.u[i]) / h, h, dx), basis((y - self.v[j]) / k, k, dy)
		o = 0.0
		for p, (p0, p1) in enumerate(((a[0], a[1]), (a[2], a[3]))):
			for q, (q0, q1) in enumerate(((b[0], b[1]), (b[2], b[3]))):
				n = (i + p, j + q)
				o = o + p0 * (q0 * self.Z[n] + q1 * self.V[n]) + p1 * (q0 * self.U[n] + q1 * self.W[n])
		return o


class Net(surf.Skin):
	"""A Skin exactly through its net's points (surf.Skin's splines ripple where the net's spacing is uneven)."""

	even = True # (surf.trim: triangles by the grid's cells)

	def __init__(self, net):
		self.pts = P = np.asarray(net, float)
		self.u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
		self.v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))]
		self.U, self.V = self.u[-1], self.v[-1]
		self.f = [_Hermite(self.u, self.v, P[..., k]) for k in range(3)]
		self._bvh = None


class Body(Net):
	"""A Skin made by loft(): s.col[j] = v of feature j on the left side."""

	def __init__(self, stations, soft, fit=None, **kw):
		na = kw.get("na", 6)
		net, at, tt = loft(stations, soft, **kw)
		if fit is not None:
			net = fit(net)
		self.net = net
		super().__init__(net)
		self.col = np.interp(at, np.arange(len(self.v)), self.v)
		# lines the panels' triangles must follow: the beginning, the middle and the end of every bend
		v = np.concatenate([self.v[[int(round(a - (na - 1) / 2 + q)) for q in (0, na // 3, na - 1 - na // 3, na - 1)]] for a in at[1:-1]])
		k = np.abs(tt - np.round(tt)) # (rows near a station: its bend; with a wide one the skin's own lines do)
		u = [self.u[i] for i in range(len(tt)) if soft[int(round(tt[i]))] < .12 and (i % 2 == 0 or i in (0, len(tt) - 1))]
		self.must = (np.array(u), np.concatenate([v, self.V - v]))

	def line(self, j, z0, z1, sx=1, n=80, dv=0.0):
		"""uv along feature j (or between two: 3.5) from z0 to z1; dv: metres above it."""
		v = np.interp(j, np.arange(len(self.col)), self.col) + dv
		v = v if sx > 0 else self.V - v
		U = np.linspace(0, self.U, 600)
		z = self.ev(np.stack([U, np.full(600, v)], 1))[:, 2]
		u = np.interp(-np.linspace(z0, z1, n), -z, U)
		return np.stack([u, np.full(n, v)], 1)

	def girth(self, z, v0, v1, sx=1, n=60):
		"""uv round the car at z from v0 to v1 (measured on the left side)."""
		v = np.linspace(v0, v1, n)
		v = v if sx > 0 else self.V - v
		U = np.linspace(0, self.U, 500)
		return np.array([(np.interp(-z, -self.ev(np.stack([U, np.full(500, q)], 1))[:, 2], U), q) for q in v])

	def v_at(self, z, y, sx=1):
		"""v (as on the left side) where the side is y high at z."""
		q = self.side([(z, y)], 1)[0]
		return q[1]

	def across(self, zs, v0=-.05, v1=None, n=170):
		"""uv across the whole car: zs(k) = z at k = 0 (the middle) .. 1 (the left edge); the same on the right."""
		v = np.linspace(v0, self.V - v0 if v1 is None else v1, n)
		o = []
		for q in v:
			c = min(max(q, 0), self.V)
			U = np.linspace(0, self.U, 400)
			z = self.ev(np.stack([U, np.full(400, c)], 1))[:, 2]
			o.append((np.interp(-zs(abs(c / self.V - .5) * 2), -z, U), q))
		return np.array(o)


def path_round(pts, r, h=.05, n=7):
	"""A path (x, z) from the car's left to its right round one of its ends, corners rounded, points no further apart than h."""
	P = np.asarray(pts, float)
	R = np.broadcast_to(np.asarray(r, float), (len(P),))
	o = [P[0]]
	for i in range(1, len(P) - 1):
		p, u, v = P[i], P[i - 1] - P[i], P[i + 1] - P[i]
		lu, lv = np.linalg.norm(u), np.linalg.norm(v)
		th = math.acos(max(-1, min(1, float(u @ v / lu / lv))))
		d = min(max(R[i] / max(math.tan(th / 2), 1e-6), .002), lu * .49, lv * .49)
		for t in np.linspace(0, 1, n):
			o.append((1 - t) ** 2 * (p + u / lu * d) + 2 * t * (1 - t) * p + t * t * (p + v / lv * d))
	o.append(P[-1])
	q = [o[0]]
	for a in o[1:]:
		k = int(math.ceil(np.linalg.norm(a - q[-1]) / h))
		b = q[-1]
		q += [b + (a - b) * j / k for j in range(1, k)] + [a]
	k = [q[0]]
	for a in q[1:-1]:
		if min(np.linalg.norm(a - k[-1]), np.linalg.norm(a - q[-1])) > .0035:
			k.append(a)
	return np.array(k + [q[-1]])


def inner_edge(path, d):
	"""The path (x, z) moved inwards by d: z of it at |x|, for fit_end()."""
	P = np.asarray(path, float)
	t = norm(np.gradient(P, axis=0))
	n = np.stack([t[:, 1], -t[:, 0]], 1)
	if (n * (P - P.mean(0))).sum() < 0:
		n = -n
	q = P - n * d
	q = q[q[:, 0] >= -1e-6]
	q = q[np.argsort(q[:, 0], kind="stable")]
	i = int(np.argmax(np.abs(q[:, 0]) >= q[:, 0].max() - 1e-9))
	return lambda x: np.interp(np.abs(x), q[:i + 1, 0], q[:i + 1, 1])


def fit_end(net, end, edge, side, reach=.16):
	"""Pulls the net's first (end = 0) or last (-1) row to z = edge(x) on top and z = side at the sides, fading out over `reach`."""
	N = net.copy()
	row = net[end]
	want = np.where(np.abs(row[:, 0]) > np.abs(row[:, 0]).max() - .03, side, edge(row[:, 0]))
	d = want - row[:, 2]
	k = np.clip(1 - np.abs(net[:, :, 2] - row[None, :, 2]) / reach, 0, 1)
	k = k * k * (3 - 2 * k)
	N[..., 2] += k * d[None]
	return N


def half(pts):
	"""A symmetric path or outline from its left half (x > 0, ending on the middle line)."""
	p = np.asarray(pts, float)
	m = p[::-1] * ([-1] + [1] * (p.shape[1] - 1))
	return np.concatenate([p, m[1:] if abs(p[-1][0]) < 1e-9 else m])


def band_net(path, prof, rows=None):
	"""A net round the nose or the tail: the path (x, z) seen from above, the profile [(out, y), ...] at each of its points: one
	profile, or prof(x, z, t) -> profile. From the bottom to the top."""
	P = np.asarray(path, float)
	t = norm(np.gradient(P, axis=0))
	n = np.stack([t[:, 1], -t[:, 0]], 1) # (to the left of the way round, turned outwards below)
	if (n * (P - P.mean(0))).sum() < 0:
		n = -n
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
	G = []
	for p, q, k in zip(P, n, d / d[-1]):
		f = np.asarray(prof(p[0], p[1], k) if callable(prof) else prof, float)
		G.append(np.c_[p[0] + q[0] * f[:, 0], f[:, 1], p[1] + q[1] * f[:, 0]])
	G = np.array(G).transpose(1, 0, 2) # [up, along]
	a, b, c = G[len(G) // 2, len(P) // 2], G[len(G) // 2 + 1, len(P) // 2], G[len(G) // 2, len(P) // 2 + 1]
	if np.cross(b - a, c - a) @ np.r_[n[len(P) // 2][0], 0, n[len(P) // 2][1]] < 0:
		G = G[::-1]
	return G


def band(path, prof):
	return Net(band_net(path, prof))


def sweep_band(path, prof, closed=True, caps=True, angle=40, **kw):
	"""A bar with the closed profile [(out, y)] along a path (x, z): bumpers, strips."""
	G = band_net(path, prof)
	p = sheet(G, closed_u=closed, angle=angle, **kw)
	parts = [p]
	if caps:
		for i in (0, -1):
			E = G[:, i]
			d = E - E.mean(0)
			ax = norm(np.cross(d[0], d[len(d) // 3]))
			F = frame(ax)
			v, f = tri2d(_ccw2(d @ F[:, :2]))
			parts.append(Part(v @ F[:, :2].T + E.mean(0), f, angle=40, **kw))
	from pieces import outward
	if closed:
		q = merge(parts)
		# the bar's own sense, then each cap outwards
		c = G.mean(0)
		near = c[np.argmin(np.linalg.norm(p.P[:, None] - c[None], axis=2), 1)]
		if ((p.P - near) * p.N).sum() < 0:
			p.flip()
		for i, e in zip((0, -1), parts[1:]):
			out = c[i] - c[1 if i == 0 else -2]
			if e.N.mean(0) @ out < 0:
				e.flip()
		return merge(parts)
	return p


def _ccw2(o):
	a = np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1])
	return o if a > 0 else o[::-1]


# =============================================================================
# box flares and wheel houses
# =============================================================================

class Flare:
	"""A box arch over the wheel at c = (z, y): outline [(z, y)] from its front foot over the top to its rear foot (corners rounded
	by ro), out to x = face; the opening: an ellipse (rx, ry). slope: how far the face's edge lies inside the outline."""

	def __init__(self, s, c, outline, face, rx, ry, ro=.05, slope=.02, rb=.014, foot=None, lean=0.0, n=54):
		self.s, self.c, self.face, self.rx, self.ry = s, np.array(c, float), face, rx, ry
		o = np.asarray(outline, float)
		self.outline = o
		o = round_poly(np.r_[o[:1] - (o[1:2] - o[:1]) * 0, o], [0] + [0] + list(np.broadcast_to(ro, (len(o) - 2,))) + [0], 6)[1:]
		y0 = o[0][1]
		a0 = math.asin(max(-1, (y0 - c[1]) / ry))
		a1 = math.pi - math.asin(max(-1, (o[-1][1] - c[1]) / ry))
		d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(o, axis=0), axis=1))]
		# match the two by angle, even at the feet
		ang = np.unwrap(np.arctan2(o[:, 1] - c[1], o[:, 0] - c[0]))
		ang = np.maximum.accumulate(ang)
		k = np.linspace(0, 1, n)
		want = a0 + (a1 - a0) * k
		phi = np.interp(d, d, a0 + (a1 - a0) * (ang - ang[0]) / (ang[-1] - ang[0]))
		s_ = np.unique(np.r_[np.interp(want, phi, d), d[1:-1]])
		s_ = s_[np.r_[True, np.diff(s_) > .004]]
		s_[-1] = d[-1]
		self.O = np.stack([np.interp(s_, d, o[:, 0]), np.interp(s_, d, o[:, 1])], 1)
		self.phi = np.interp(s_, d, phi)
		self.C = np.stack([c[0] + rx * np.cos(self.phi), c[1] + ry * np.sin(self.phi)], 1)
		self.slope, self.rb, self.lean = slope, rb, lean

	def part(self, sx, lip=.030, r=.006, coarse=False, **kw):
		s = self.s
		m = len(self.O)
		uv = s.side(self.O, 1)
		H = s.ev(uv)
		N = s.nor(uv)
		x = H[:, 0]
		B2 = self.O + norm(self.c + [0, .08] - self.O) * self.slope
		B2[:, 1] = np.where(self.O[:, 1] <= self.O[0, 1] + 1e-4, self.O[:, 1], B2[:, 1])
		face = lambda q: self.face - self.lean * np.abs(q[:, 1] - self.c[1])
		A = np.c_[x - .010, self.O[:, 1], self.O[:, 0]]
		A0 = np.c_[x + .0015, self.O[:, 1], self.O[:, 0]]
		B = np.c_[face(B2), B2[:, 1], B2[:, 0]]
		C = np.c_[face(self.C), self.C[:, 1], self.C[:, 0]]
		D = C - np.array([1.0, 0, 0]) * lip
		def arc(p, a, b, r, n):
			u, v = a - p, b - p
			lu, lv = np.linalg.norm(u, axis=1, keepdims=True), np.linalg.norm(v, axis=1, keepdims=True)
			du, dv = np.minimum(r, .45 * lu), np.minimum(r, .45 * lv)
			a, b = p + u / lu * du, p + v / lv * dv
			return [(1 - t) ** 2 * a + 2 * t * (1 - t) * p + t * t * b for t in np.linspace(0, 1, n)]
		rows = [A, A0] + arc(B, A0, C, self.rb, 5) + [B * .35 + C * .65] + arc(C, B, D, r, 4) + [D]
		if coarse: # (for the coarse levels: its corners alone)
			rows = [A0, B, C, D]
		G = np.stack(rows, 0)
		p = sheet(G, angle=48, **{**dict(kind=PAINT, name="body.flare"), **kw})
		if (p.N * [1, 0, 0]).sum() < 0:
			p.flip()
		if sx < 0:
			p = p.mirrored()
		return p

	def at(self, z, y):
		"""A point on the face."""
		return np.array([self.face - self.lean * abs(y - self.c[1]), y, z])


def gap_strips(m, s, gaps):
	"""What shows in the panels' gaps: a dark strip under each."""
	for uv, w, closed in gaps:
		q = surf.tidy(s, uv, .0015, .12, closed=closed)
		P, N = s.ev(q), s.nor(q)
		a, b = s.ev(s.offset(q, .007, False)), s.ev(s.offset(q, -.007, False))
		p = sheet(np.stack([a - N * .015, b - N * .015], 0), angle=70, kind=MATTE, col=BLACK, name="shell.gap")
		if (p.N.mean(0) @ N.mean(0)) < 0:
			p.flip()
		m.add(p, lod=1)


def scoop(m, s, rows, kind=ACCENT, name="roof.vent"):
	"""An air scoop on the roof, open to the front: rows [(z, half its width, its height)] from the mouth back; the mouth is a
	dark opening behind a lip."""
	g, inner = [], []
	y_at = lambda x, z: s.ev(s.top([(x, z)]))[0][1]
	for z, w, h in rows:
		o = half([(w, -.012), (w, h * .55), (w - .022, h), (0, h * 1.06)])
		o = resample(round_poly(np.r_[o], [0, .012, .02, 0, .02, .012, 0], 4), 27)
		g.append([[x, y_at(x, z) + y, z] for x, y in o])
	G = np.array(g[1:])
	v = sheet(G, angle=60, kind=kind, name=name)
	if v.N[:, 1].mean() < 0:
		v.flip()
	m.add(v)
	z, w, h = rows[1]
	c = G[0].mean(0)
	k = (G[0] - c) * [.93, .90, 1] + c
	lip = sheet(np.stack([G[0], G[0] + [0, 0, .003], k + [0, 0, .003], k + [0, 0, -.10]], 0), angle=40, kind=kind, name=name)
	if lip.N[:, 2].mean() < 0:
		lip.flip()
	m.add(lip)
	d = np.concatenate([k + [0, 0, -.045], (k[:1] + k[-1:]) / 2 + [0, 0, -.045]])
	q = Part(d, [(i, i + 1, len(d) - 1) for i in range(len(d) - 2)], angle=40, kind=MATTE, col=0x030304, name="roof.mouth")
	if q.N[:, 2].mean() < 0:
		q.flip()
	m.add(q)
	y0 = y_at(0, z)
	m.add(tube([(0, y0 - .01, z - .012), (0, y0 + h, z - .016)], .004, 6, kind=SATIN, col=0x141517, name="roof.mouth"))


def arch_hole(s, sx, c, rx, ry, y0, z0=None, z1=None):
	"""The hull's own opening under a flare: open downwards."""
	a = np.linspace(0, math.pi, 50)
	p = np.stack([c[0] + rx * np.cos(a), c[1] + ry * np.sin(a)], 1)
	p = np.concatenate([[(p[0, 0] + (0 if z0 is None else z0), y0)], p, [(p[-1, 0] + (0 if z1 is None else z1), y0)]])
	uv = s.side(densify(p, .02, False), sx)
	v = -.06 if sx > 0 else s.V + .06
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def densify(q, h=0.02, closed=True):
	from racer_body import densify as d
	return d(np.asarray(q, float), h, closed)


def wheel_house(m, c, rx, ry, xi, xo, y0=.21, sx=1, col=0x0e0f11, name="well.liner"):
	"""The dark tub round a wheel: an arch from xi to xo, its inner wall."""
	a = np.linspace(-math.asin(min(1, (c[1] - y0) / ry)), math.pi + math.asin(min(1, (c[1] - y0) / ry)), 26)
	p = np.stack([c[0] + rx * np.cos(a), c[1] + ry * np.sin(a)], 1)
	G = np.stack([np.c_[np.full(len(p), sx * x), p[:, 1], p[:, 0]] for x in (xi, (xi + xo) / 2, xo)], 0)
	q = sheet(G, angle=60, kind=MATTE, col=col, name=name)
	if ((np.array([0, c[1], c[0]]) - q.P) * q.N * [0, 1, 1]).sum() < 0:
		q.flip()
	m.add(q)
	v, f = tri2d(_ccw2(p))
	w = Part(np.c_[np.full(len(v), sx * xi), v[:, 1], v[:, 0]], f, angle=40, kind=MATTE, col=col, name=name)
	if w.N[:, 0].mean() * sx < 0:
		w.flip()
	m.add(w)


# =============================================================================
# wheels
# =============================================================================

def gravel_tyre(R, W, rr, rows=5, around=36, seg=54, knob=.0105):
	"""A gravel tyre facing +x: a thick sidewall with its lettering, a tread of blocks."""
	h = W / 2
	side = R - rr
	rb = R - knob
	out = [(h - .040, rr - .004), (h - .022, rr + .002), (h - .010, rr + .014), (h - .002, rr + side * .25), (h, rr + side * .42), (h - .0025, rr + side * .60), (h - .010, rr + side * .76), (h - .022, rb - .006)]
	tread = [(h - .036, rb), (h * .4, rb + .001), (0, rb + .001)]
	hf = out + tread
	pr = np.array(hf + [(-x, r) for x, r in hf[:-1][::-1]])
	A = np.linspace(0, 2 * math.pi, seg + 1)
	k = len(pr)
	G = np.zeros((seg + 1, k, 3))
	G[..., 0] = pr[None, :, 0]
	G[..., 1] = pr[None, :, 1] * np.sin(A)[:, None]
	G[..., 2] = pr[None, :, 1] * np.cos(A)[:, None]
	u0, u1, v0, v1 = atlas.SIDEWALL
	r0, r1 = rr + .010, rr + side * .76
	uv = np.zeros((seg + 1, k, 2))
	uv[..., 0] = u0 + (u1 - u0) * (np.arange(seg + 1) / seg)[:, None]
	uv[..., 1] = (v1 + (v0 - v1) * np.clip((pr[:, 1] - r0) / (r1 - r0), 0, 1))[None]
	n = len(out)
	a = sheet(G[:, :n - 1], uv=uv[:, :n - 1], angle=80, kind=TYRE, col=0x141415, name="wheel.tyre")
	b = sheet(G[:, n - 2:], angle=80, kind=TYRE, col=0x141415, name="wheel.tyre")
	for q in (a, b):
		rad = q.P - np.c_[np.zeros(len(q.P)), norm(q.P * [0, 1, 1])[:, 1:] * (R - .06)]
		if (q.N * rad).sum() < 0:
			q.flip()
	a.tex = True
	parts = [a, b]
	# the blocks: staggered rows, the outer ones reach down the shoulder
	V, T = [], []
	xs = np.linspace(-(h - .030), h - .030, rows)
	bw = (2 * h - .060) / (rows - 1) * .72
	for i, x in enumerate(xs):
		edge = i in (0, rows - 1)
		for j in range(around):
			t = (j + (.5 if i % 2 else 0) + (.18 if i == rows // 2 else 0)) / around * 2 * math.pi
			dt = math.pi / around * (.66 if not edge else .60)
			sk = 0.0 if edge else (.16 if i % 2 else -.16) / around * 2 * math.pi
			base = len(V)
			w = bw / 2
			sg = 1 if x > 0 else -1
			for (rad, inset) in ((rb - .002, 0.0), (R, .0022)):
				for (dx, da) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
					px = x + dx * (w - inset)
					rad2 = rad
					if edge and dx == sg:
						px = x + dx * (w * .82 - inset)
						rad2 = rad - (.016 if rad == R else .024)
					ang = t + da * (dt - inset / R) + sk * dx
					V.append((px, rad2 * math.sin(ang), rad2 * math.cos(ang)))
			for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
				T += [(base + f[0], base + f[1], base + f[2]), (base + f[0], base + f[2], base + f[3])]
	p = Part(V, T, angle=30, kind=TYRE, col=0x171718, name="wheel.block")
	c = p.P * [1, 1, 1]
	# (all blocks alike: one test turns them)
	k0 = p.T[0]
	mid = norm(p.P[k0].mean(0) * [0, 1, 1])
	if np.cross(p.P[k0[1]] - p.P[k0[0]], p.P[k0[2]] - p.P[k0[0]]) @ mid < 0:
		p.flip()
	parts.append(p)
	return parts


def barrel(W, rr, col, seg=48, kind=GLOSS, lip=.034):
	"""A rim's bed from the outside and from behind."""
	h = W / 2
	pr = [(h - lip, rr - .003), (h - lip + .010, rr + .005), (h - lip + .018, rr + .003), (h - lip + .018, rr - .005), (h - lip + .010, rr - .010), (h - lip - .012, rr - .014), (h - .070, rr - .022), (h - .10, rr - .026), (-h + .06, rr - .028), (-h + .03, rr - .015), (-h + .018, rr - .004), (-h + .018, rr + .003)]
	b = lathe(pr, seg, "x", angle=42, kind=kind, col=col, name="wheel.rim")
	k = b.P[:, 0] < h - .04
	if (b.N[k] * b.P[k] * [0, 1, 1]).sum() > 0:
		b.flip()
	bo = lathe([(-h + .018, rr + .003), (-h + .03, rr - .008), (-h + .06, rr - .021), (h - .085, rr - .019), (h - .05, rr - .008)], 26, "x", kind=SATIN, col=0x2a2b2e, name="wheel.barrel")
	if (bo.N * bo.P * [0, 1, 1]).sum() < 0:
		bo.flip()
	return [b, bo]


def lugs(x, r, n=5, col=0xb9bdc4, af=.019, name="wheel.lug"):
	out = []
	for i in range(n):
		a = i / n * 2 * math.pi + .3
		p = (x, math.sin(a) * r, math.cos(a) * r)
		out.append(hexnut(af, .016, .002, seg=1, kind=METAL, col=col, name=name).rot("y", math.pi / 2).move(x + .006, p[1], p[2]))
		out.append(cyl(af * .62, .003, 14, .001, "x", kind=METAL, col=col, name=name, bseg=1).move(x, p[1], p[2]))
	return out


def wheel(m, c, R, W, front, i, rim, rr, caliper_col, disc_r=None, tyre=None, xi=.42):
	"""Wheel i with its brake and its suspension; rim(W, rr, side) -> parts facing +x."""
	import wheels as wh
	sx = 1 if c[0] > 0 else -1
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	xd = h - .135
	dr = (rr - .038) if disc_r is None else disc_r
	for p in (tyre or gravel_tyre(R, W, rr)) + rim(W, rr, sx) + wh.disc(dr, xd, holes=24, seg=40):
		m.add(p.xf(turn, c), bone=SPIN0 + i)
	phi = 165 if front else 15
	up = wh.caliper(dr, xd, phi if sx > 0 else 180 - phi, caliper_col, span=26)
	up.append(cyl(.055, .070, 18, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(xd - .060))
	shield = lathe([(xd - .024, dr * .98), (xd - .030, dr * .94), (xd - .034, .05)], 30, "x", kind=SATIN, col=0x55585e, name="hub.shield")
	if shield.N[:, 0].mean() > 0:
		shield.flip()
	up.append(shield)
	o = round_poly([(-.045, -.135), (.045, -.135), (.050, .02), (.032, .150), (-.032, .150), (-.050, .02)], .014, 3)
	up.append(prism(o, .040, .006, axis="x", seg=1, kind=SATIN, col=0x55585e, name="hub.upright").move(-h + .030))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	strut(m, c, W, front, i, sx, xi)


def far_wheel(m, c, R, W, i, rr, bit, spokes=8, col=0xf4f4f0, seg=20, dish=.036, wide=.55, hub=.40):
	"""Wheel i as the coarse levels show it (bake.py far): a tyre, a dark well, flat spokes, a rim's ring. ~400 or 200 triangles."""
	sx = 1 if c[0] > 0 else -1
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	parts = [lathe([(h - .022, rr), (h, (R + rr) / 2), (h - .030, R - .003), (-h + .030, R - .003), (-h, (R + rr) / 2), (-h + .022, rr)], seg, "x", angle=50, kind=TYRE, col=0x141415, name="wheel.far"),
		lathe([(-h + .022, rr), (h - .105, rr * .93), (h - .105, 0)], seg, "x", angle=40, kind=SATIN, col=0x1b1c1f, name="wheel.far"),
		lathe([(h - .022, rr + .002), (h - .034, rr * .86)], seg, "x", angle=60, kind=GLOSS, col=col, name="wheel.far"),
		lathe([(h - dish - .010, rr * hub), (h - dish - .016, 0)], max(8, seg // 2), "x", angle=60, kind=GLOSS, col=col, name="wheel.far")]
	parts[1].flip()
	P, T = [], []
	for k in range(spokes):
		a = (k + .0) / spokes * 2 * math.pi
		w = wide * math.pi / spokes
		n = len(P)
		for r, x, f in ((rr * hub * .9, h - dish - .010, 1.0), (rr * .90, h - .034, .8)):
			f = f * w * (1.0 if r > rr * .6 else 1.5)
			P += [(x, r * math.sin(a - f), r * math.cos(a - f)), (x, r * math.sin(a + f), r * math.cos(a + f))]
		T += [(n, n + 1, n + 3), (n, n + 3, n + 2)]
	parts.append(Part(np.array(P), np.array(T), angle=30, kind=GLOSS, col=col, name="wheel.far"))
	for q in parts[0], parts[2], parts[3], parts[4]:
		if (q is parts[0] and (q.N * q.P * [0, 1, 1]).sum() < 0) or (q is not parts[0] and q.N[:, 0].mean() < 0):
			q.flip()
	for q in parts:
		q = q.xf(turn, c)
		m.add(q, bone=SPIN0 + i, lod=bit)


def strut(m, c, W, front, i, sx, xi):
	"""A strut, a lower arm, a track rod and a drive shaft, blended between the body and the upright."""
	import wheels as wh
	xo = abs(c[0]) - W / 2 + .010
	up = UPRIGHT0 + i
	z, y = c[2], c[1]
	def leg(a, b, r, col=0x1b1c1f, kind=SATIN, flat=1.0, n=5, seg=10):
		a, b = np.array(a, float), np.array(b, float)
		q = tube(a + (b - a) * np.linspace(0, 1, n)[:, None], r, seg, kind=kind, col=col, name="arm", up=(0, 0, 1))
		if flat != 1.0:
			off = q.P - (a + ((q.P - a) @ norm(b - a))[:, None] * norm(b - a))
			q.P = q.P - off * [0, 1 - flat, 0]
			q.shade(60)
		q.bone = BODY
		q.blend(up, a, b)
		m.add(q)
	# the lower arm: two legs to the ball joint
	o = (sx * xo, y - .105, z)
	for dz in (-.17, .15):
		leg((sx * xi, y - .085, z + dz), o, .017, flat=.7)
	m.add(wh.uvball(o, .020, up))
	leg((sx * xi, y + .0, z + (.11 if front else -.12)), (sx * xo, y + .01, z + (.095 if front else -.10)), .0095, 0x55585e, METAL)
	# the drive shaft with its boots (four driven wheels)
	leg((sx * xi, y - .005, z), (sx * xo, y, z), .015, 0x34363b, METAL)
	for x, b in ((xi + .035, BODY), (xo - .035, up)):
		t = lathe([(-.045, .022), (-.03, .038), (-.018, .031), (-.006, .041), (.006, .033), (.018, .043), (.035, .044), (.040, .02)][::-1], 16, "x", kind=MATTE, col=0x0c0c0d, name="arm.boot")
		if (t.N * t.P * [0, 1, 1]).sum() < 0:
			t.flip()
		m.add(t.xf(np.diag([sx * (1 if b == BODY else -1) * -1.0, 1, 1]), (sx * x, y - .003, z)), bone=b)
	# the damper's tube, held by the upright, running up into the wheel house
	leg((sx * (xo - .100), y + .37, z - .02), (sx * (xo - .012), y + .05, z), .0135, 0x9a9da3, METAL)
	leg((sx * (xo - .055), y + .205, z - .012), (sx * (xo - .010), y + .04, z), .0255, 0x2a2c30, SATIN)


def mud_flap(m, x, z, y0, y1, w, sx, col=None, kind=ACCENT, t=.006, bow=.030, name="flap.flap"):
	"""A hanging plate behind a wheel, swept back a little at its foot, held by a strip with screws."""
	n = 6
	o = []
	ys = np.linspace(y1, y0, n)
	zz = z - bow * np.linspace(0, 1, n) ** 1.6
	xs = np.linspace(-w / 2, w / 2, 4)
	F = np.array([[(sx * (x + a), yy, zc) for a in xs] for yy, zc in zip(ys, zz)])
	f = sheet(F, angle=60)
	if f.N[:, 2].mean() < 0:
		f.flip()
	b = f.copy()
	b.P = b.P - [0, 0, t]
	b.flip()
	e = []
	for A in (F[:, 0], F[:, -1], F[-1]):
		q = sheet(np.stack([A, A - [0, 0, t]], 0), angle=60)
		c = F.reshape(-1, 3).mean(0)
		if (q.N * (q.P - c)).sum() < 0:
			q.flip()
		e.append(q)
	kw = dict(kind=kind, name=name)
	if col is not None:
		kw["col"] = col
	m.add(merge([f, b] + e).set(**kw))
	m.add(rbox(w, .022, .012, .002, 1, kind=SATIN, col=0x17181b, name="flap.strip").move(sx * x, y1 - .008, z + .002))
	for a in (-.36, 0, .36):
		m.add(bolt((sx * (x + a * w), y1 - .008, z + .008), (0, 0, 1), .010, .003, 8, socket=False, name="flap.bolt"), lod=1)


# =============================================================================
# lamps
# =============================================================================

def round_lamp(m, p, d, r, depth=.085, cover=None, bracket=None, shell=0x141517, name="lamp.rally"):
	"""A big round rally lamp at p (its front's middle) facing d: shell, chrome ring, ribbed bowl, bulb, lens."""
	F = frame(d)
	p = np.asarray(p, float)
	k = depth / r
	sh = lathe([(.004, r * .99), (.0, r * 1.045), (-.012, r * 1.05), (-.020, r * 1.0), (-depth * .55, r * .86), (-depth * .88, r * .50), (-depth, r * .22), (-depth, 0)], 34, "z", kind=GLOSS, col=shell, name=name + ".shell", angle=50)
	ring = lathe([(-.004, r * .90), (.004, r * .92), (.0065, r * .97), (.002, r * 1.03)], 40, "z", kind=METAL, col=0xd5d8dd, name=name + ".ring", angle=70)
	bowl = lathe([(-depth * .62, 0.0), (-depth * .60, r * .18), (-depth * .52, r * .42), (-depth * .34, r * .68), (-.004, r * .91)], 34, "z", kind=REFLECTOR, col=0xe9ecf0, name=name + ".bowl", angle=60)
	bulb = lathe([(-depth * .16, 0), (-depth * .18, r * .13), (-depth * .30, r * .17), (-depth * .58, r * .17)], 18, "z", kind=HEAD, col=0xffffff, name=name + ".bulb", angle=70)
	cap = lathe([(-depth * .10, 0), (-depth * .12, r * .17), (-depth * .17, r * .18)], 18, "z", kind=METAL, col=0xc9ccd2, name=name + ".cap", angle=70)
	lens = lathe([(.010, 0), (.0085, r * .4), (.004, r * .75), (-.001, r * .91)], 34, "z", kind=LENS, col=0xffffff, name=name + ".lens", angle=80)
	for q in (sh, ring, bulb, cap, lens, bowl):
		inn = q is bowl
		s = (q.N * q.P * [1, 1, 0]).sum(1).mean() + (q.N[:, 2].mean() if q in (bulb, cap, lens) else 0)
		if (s < 0) != inn:
			q.flip()
		m.add(q.xf(F, p))
	# ribs across the lens
	for a in (-.5, 0, .5):
		w = r * .88 * math.sqrt(1 - a * a)
		m.add(tube([p + F @ np.array([-w, a * r, .003]), p + F @ np.array([w, a * r, .003])], .0016, 5, kind=SATIN, col=0xb9bdc4, name=name + ".rib"), lod=1)
	if bracket is not None:
		b = np.asarray(bracket, float)
		q = p + F @ np.array([0, -r * .95, -depth * .35])
		m.add(tube([q, (q + b) / 2 + [0, 0, .004], b], .009, 8, kind=METAL, col=0x3b3d42, name=name + ".leg"))
		m.add(rbox(.045, .012, .035, .003, 1, kind=METAL, col=0x3b3d42, name=name + ".foot").move(*b))


def square_lamp(m, p, w, h, F, depth=.06, name="lamp.square"):
	"""A square headlamp, its glass' middle at p, F: its frame (z ahead)."""
	p = np.asarray(p, float)
	put = lambda q: m.add(q.xf(F, p))
	put(prism(rrect(w, h, .012, 4), .014, .003, holes=[rrect(w - .016, h - .016, .008, 4)], seg=1, kind=METAL, col=0x8d9096, name=name + ".ring").move(0, 0, -.007))
	# the bowl: rounded squares shrinking inwards
	rings = []
	for z, k in ((-.004, 1.0), (-depth * .35, .86), (-depth * .7, .62), (-depth * .92, .34), (-depth, .12)):
		rings.append(np.c_[rrect((w - .016) * k, (h - .016) * k, .010 + .02 * (1 - k), 4), np.full(20, z)])
	g = sheet(np.stack(rings, 0), closed_v=True, angle=60, kind=REFLECTOR, col=0xe9ecf0, name=name + ".bowl")
	if (g.N * -g.P * [1, 1, 0]).sum() < 0:
		g.flip()
	put(g)
	put(prism(rrect(w * .14, h * .14, .004, 3), .002, 0, bottom=False, kind=REFLECTOR, col=0xe9ecf0, name=name + ".bowl").move(0, 0, -depth))
	b = lathe([(-depth * .30, 0), (-depth * .32, w * .10), (-depth * .45, w * .13), (-depth, w * .13)], 16, "z", kind=HEAD, col=0xffffff, name=name + ".bulb", angle=70)
	if (b.N * b.P * [1, 1, 0]).sum() < 0:
		b.flip()
	put(b)
	put(prism(rrect(w - .014, h - .014, .008, 4), .004, .0015, seg=1, kind=LENS, col=0xffffff, name=name + ".lens").move(0, 0, .0))
	for a in (-.30, -.10, .10, .30): # flutes
		put(tube([(a * w, -h * .42, -.0035), (a * w, h * .42, -.0035)], .0013, 4, kind=SATIN, col=0xb9bdc4, name=name + ".rib").set(lod=1))


def window_rim(W, rr, col, windows, f, lip=.034, inner=(), thick=.026, seg=60, kind=GLOSS, back=None):
	"""A cast wheel: a face x = h + f(radius) with openings `windows` [(across, up) loops], walls behind them, its bed."""
	h = W / 2
	Ro = rr - .010
	out = barrel(W, rr, col, seg=48, kind=kind, lip=lip)
	rings = []
	for r in np.linspace(.034, Ro - .012, 9):
		n = max(10, int(2 * math.pi * r / .020))
		a = (np.arange(n) + (.5 if len(rings) % 2 else 0)) / n * 2 * math.pi
		rings.append(np.stack([r * np.cos(a), r * np.sin(a)], 1))
	pts = np.concatenate(rings)
	import shapely
	from shapely.geometry import Polygon
	from shapely.ops import unary_union
	U = unary_union([Polygon(w) for w in windows]).buffer(.006)
	pts = pts[~shapely.contains_xy(U, pts[:, 0], pts[:, 1])]
	wins = [(w if np.sum(w[:, 0] * np.roll(w[:, 1], -1) - np.roll(w[:, 0], -1) * w[:, 1]) < 0 else w[::-1]) for w in windows]
	v, t = tri2d(ellipse(Ro, Ro, seg), wins, pts)
	R_ = np.linalg.norm(v, axis=1)
	face = Part(np.c_[h + f(R_), v[:, 1], v[:, 0]], t, angle=40, kind=kind, col=col, name="wheel.face")
	if face.N[:, 0].mean() < 0:
		face.flip()
	out.append(face)
	for w in wins:
		x = h + f(np.linalg.norm(w, axis=1))
		c = w.mean(0)
		e = norm(w - c)
		G = np.stack([np.c_[x, w[:, 1], w[:, 0]], np.c_[x - .002, (w - e * .0016)[:, 1], (w - e * .0016)[:, 0]], np.c_[x - thick, (w - e * .004)[:, 1], (w - e * .004)[:, 0]]], 0)
		q = sheet(G, closed_v=True, angle=60, kind=kind, col=col, name="wheel.window")
		if ((np.array([0, c[1], c[0]]) - q.P) * q.N * [0, 1, 1]).sum() < 0:
			q.flip()
		out.append(q)
	return out


def ring_window(r0, r1, a, w0, w1, r=.010, n=4):
	"""A wheel's opening between two radii about the angle a, w0 and w1 wide (half, metres) at its two ends."""
	arc = lambda rad, w, m: [(rad, t * w / rad) for t in np.linspace(-1, 1, m)]
	p = [(rad, t) for rad, t in arc(r0, w0, 3)] + [(rad, t) for rad, t in arc(r1, w1, 5)[::-1]]
	q = np.array([(rad * math.cos(a + t), rad * math.sin(a + t)) for rad, t in p])
	return round_poly(q, [r, 0, r, r, 0, 0, 0, r], n)


def rig(hip, lean, wheel_c, tilt, wheels, R=.170, **more):
	"""rig.make for a round wheel of radius R (the hands at a quarter to three)."""
	rg = rigs.make(hip, lean, wheel_c, tilt, wheels, **more)
	wc, wb = rg["wheel_c"], rg["wheel_basis"]
	rg["hands"] = [wc + wb[:, 0] * R, wc - wb[:, 0] * R]
	rg["elbows"] = [rigs.ik(rg["shoulders"][i], rg["hands"][i], rigs.UPPER_ARM, rigs.FOREARM, rg["poles"][i]) for i in range(2)]
	rg["R"] = R
	return rg


# =============================================================================
# the inside of a rally car
# =============================================================================

SHELL = 0x8f9094 # the painted steel inside

def _panel(m, G, n, kind=SATIN, col=SHELL, angle=50, name="cabin.panel", **kw):
	"""A sheet through a grid of points, turned to face n."""
	p = sheet(np.array(G, float), angle=angle, kind=kind, col=col, name=name)
	if p.N.mean(0) @ np.asarray(n, float) < 0:
		p.flip()
	m.add(p, **kw)
	return p


def floor(m, x=.80, z1=.94, z0=-1.12, y=.232, toe=(.80, .46), foot=.47, tunnel=(.115, .36), col=SHELL, wheel=.80, back=.93, name="cabin.floor"):
	"""The floor with its tunnel, the toe board, the walls beside the footwells, the bulkhead behind."""
	tw, ty = tunnel
	zs = np.linspace(z1, z0, 9)
	prof = [(x, y + .10), (x - .02, y), (tw + .045, y), (tw + .012, ty - .02), (tw - .02, ty)]
	prof = prof + [(-a, b) for a, b in prof[::-1]]
	r = np.array(round_poly(prof, [0, .03, .03, .02, .02, .02, .02, .03, .03, 0], 3))
	_panel(m, [[(a, b, z) for a, b in r] for z in zs], (0, 1, 0), col=col, name=name)
	# the toe board and the engine's bulkhead
	_panel(m, [[(a, y - .01, z1 - .16) for a in (-foot, foot)], [(a, y + .10, z1) for a in (-foot, foot)], [(a, .90, z1 + .02) for a in (-foot, foot)]], (0, .3, -1), col=0x2a2c30, name=name)
	for sx in (1, -1):
		_panel(m, [[(sx * foot, b, z) for z in (z1 + .02, wheel)] for b in (y - .01, .90)], (-sx, 0, 0), col=0x2a2c30, name=name)
		_panel(m, [[(sx * a, b, wheel) for a in (foot, x + .05)] for b in (y - .01, .90)], (0, 0, -1), col=0x2a2c30, name=name)
	_panel(m, [[(a, b, z0 - (b - y) * .12) for a in np.linspace(-x - .02, x + .02, 3)] for b in (y - .02, back)], (0, 0, 1), col=col, name=name)


def inner_arch(m, c, r, xi, xo, sx, col=SHELL, name="cabin.arch"):
	"""A rear wheel house as it stands in the cabin."""
	a = np.linspace(0, math.pi, 13)
	p = np.stack([c[0] + r * np.cos(a), c[1] + r * np.sin(a)], 1)
	p = np.concatenate([p, [(c[0] - r, .22), (c[0] + r, .22)]])
	q = prism(p, xo - xi, .025, axis="x", seg=2, kind=SATIN, col=col, name=name)
	m.add(q.move(sx * (xi + xo) / 2), lod=2)


def door_card(m, x, z0, z1, y0, y1, sx, col=0x4a4c52, lean=.012, handle=True, kind=SATIN, rail=None, rail_col=0x18191c, name="door.card"):
	"""The door's inside: a flat card with a pocket, a pull, a latch; rail: the padded top [(x, y)] up to the window."""
	X = lambda y: sx * (x - lean * (y - y0) / (y1 - y0))
	_panel(m, [[(X(b), b, z) for z in np.linspace(z0, z1, 9)] for b in np.linspace(y0, y1, 6)], (-sx, 0, 0), kind=kind, col=col, name=name)
	for b in (y0 + (y1 - y0) * .52, y0 + (y1 - y0) * .90): # pressed beads
		m.add(tube(np.array([(X(b) + sx * .003, b, z) for z in np.linspace(z0 + .02, z1 - .02, 5)]), .006, 6, kind=kind, col=col, name=name), lod=2)
	if rail is not None:
		r = np.array(round_poly(rail, [0] + [.012] * (len(rail) - 2) + [0], 4))
		_panel(m, [[(sx * a, b, z) for z in np.linspace(z0, z1, 5)] for a, b in r], (-sx, .6, 0), kind=MATTE, col=rail_col, angle=60, name="door.rail")
	if not handle:
		return
	zc = z0 + (z1 - z0) * .62
	yb = y0 + (y1 - y0) * .30
	m.add(rbox(.045, .13, .46, .012, 2, kind=MATTE, col=0x141518, name="door.pocket").move(X(yb) - sx * .020, yb, zc), lod=2)
	yh = y0 + (y1 - y0) * .72
	m.add(tube(spline([(X(yh), yh, zc - .10), (X(yh) - sx * .045, yh, zc - .085), (X(yh) - sx * .045, yh, zc + .085), (X(yh), yh, zc + .10)], 12), .010, 8, kind=FABRIC, col=0xb02318, name="door.pull"))
	m.add(cyl(.026, .012, 20, .003, "x", kind=METAL, col=0x8d9096, name="door.latch").move(X(yh + .06), yh + .06, z1 - (z1 - z0) * .10))
	m.add(rbox(.012, .018, .09, .004, 1, kind=METAL, col=0xb4b7bd, name="door.latch").move(X(yh + .06) - sx * .014, yh + .06, z1 - (z1 - z0) * .10 - .03))


def cage(m, hoop_z, hoop, roof, front, back, col=0x2b2d31, door=True, r=.020, x_door=.74, sill=.30, arch=0.0, kind=GLOSS):
	"""hoop: [(x, y)] half of the main hoop from its foot to the middle; roof: [(x, y, z)] its corner, the front corner, front: the
	A-pillar bar down to its foot; back: the stays' feet (x, y, z)."""
	import cabin as cb
	h = [(x, y, hoop_z) for x, y in hoop]
	k = dict(r=r, col=col, kind=kind)
	cb.cage(m, [h + [(-x, y, z) for x, y, z in h[::-1]]], bend=.09, **k)
	top = h[-2] # (its corner)
	for sx in (1, -1):
		s = np.array([sx, 1, 1])
		a = (np.array(top) - [.016, .014, 0]) * s
		cb.cage(m, [[a] + [np.array(q) * s for q in roof] + [np.array(q) * s for q in front]], bend=.07, **k)
		cb.cage(m, [[a, np.array(back) * s]], **{**k, "r": r * .9})
		if door:
			fy = front[-1][1]
			zf = front[-1][2] - .06
			cb.cage(m, [[(sx * x_door, sill + .04, hoop_z), (sx * x_door, .56, zf)], [(sx * x_door, .60, hoop_z), (sx * x_door, sill + .06, zf)]], **{**k, "r": r * .85})
	f = np.array(roof[-1])
	u = f + [-.13, arch, -.005]
	cb.cage(m, [[f, u, u * [-1, 1, 1], f * [-1, 1, 1]] if arch else [f, f * [-1, 1, 1]]], **{**k, "r": r * .9})
	cb.cage(m, [[np.array(top) - [.04, .02, 0], np.array([-hoop[0][0], hoop[0][1] + .12, hoop_z])], [np.array(top) - [.03, .015, 0], f * [-1, 1, 1] + [.03, .003, 0]]], **{**k, "r": r * .85})
	for sx in (1, -1):
		p, q = np.array(h[-2]) * [sx, 1, 1], np.array(h[-3]) * [sx, 1, 1]
		cb.pad(m, p + (q - p) * .28, p + (q - p) * .85, .031)


def seat(m, rg, hip=None, empty=False, shell=0x17181b, cloth=0x2a2b2f, belts=0xc4161f, wings=.10, kind=GLOSS, name="seat"):
	"""A bucket seat round hip: a shell with side bolsters and head wings, padded inside; an empty one has its belts laid over it."""
	hip = rg["hip"] if hip is None else np.array(hip, float)
	u, f = rg["u"], rg["f"]
	Y, Z = np.array([0, 1.0, 0]), np.array([0, 0, 1.0])
	c = lambda y, z: hip + Y * y + Z * z
	b = lambda a, k: hip + u * a - f * k
	# (the middle of the inside, half width, how high the sides stand, how far they lean out)
	st = [(c(-.050, .365), .205, .030, .00), (c(-.072, .30), .212, .070, .00), (c(-.095, .17), .216, .095, .01), (c(-.108, .03), .218, .125, .01), (c(-.088, -.075), .218, .160, .012),
		(b(.03, .118), .214, .165, .012), (b(.14, .122), .206, .145, .012), (b(.27, .124), .212, .130, .018), (b(.39, .124), .232, .120, .024), (b(.50, .122), .238, .095, .02), (b(.585, .128), .190, .060, .01), (b(.66, .136), .152, wings, .012), (b(.76, .142), .146, wings, .012), (b(.835, .150), .120, wings * .45, .0)]
	from scipy.interpolate import PchipInterpolator
	C = np.array([q[0] for q in st])
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))]
	k = np.linspace(0, d[-1], 26)
	C = PchipInterpolator(d, C)(k)
	W, H, L = (PchipInterpolator(d, np.array([q[i] for q in st]))(k) for i in (1, 2, 3))
	T = norm(np.gradient(C, axis=0))
	N = np.stack([np.zeros(len(T)), -T[:, 2], T[:, 1]], 1) # into the seat
	if (N[3] @ Y) < 0:
		N = -N
	X = np.array([1.0, 0, 0])
	def rows(g, t): # the section: over the left side, across, over the right side
		o = []
		for i in range(len(C)):
			w, h, l = W[i], H[i], L[i]
			hf = [(w + l + t, h), (w + l * .9 + t, h * .72), (w + l * .4 + t, h * .35), (w * .90 + t, .012 - t), (w * .55, .003 - t), (0, -t)]
			if g: # the padding: softer
				hf = [(w + l - .004, h - .004), (w + l * .9 - .020, h * .70), (w + l * .4 - .024, h * .36), (w * .82, .020), (w * .45, .012), (0, .014)]
			hf = np.array(hf + [(-a, b2) for a, b2 in hf[-2::-1]])
			hf = spline(hf, 19)
			o.append(C[i] + X * hf[:, :1] + N[i] * hf[:, 1:])
		return np.array(o)
	inner, outer = rows(True, 0.0), rows(False, .012)
	for G, s_, kd, cl, nm in ((inner, 1, FABRIC, cloth, ".pad"), (outer, -1, kind, shell, ".shell")):
		p = sheet(G, angle=70, kind=kd, col=cl, name=name + nm)
		i0 = len(p.P) // 2
		if (p.N * np.repeat(N, 19, 0)).sum() * s_ < 0 if len(p.P) == len(N) * 19 else p.N[:, 1].mean() * s_ < 0:
			p.flip()
		m.add(p, lod=0)
	# the rolled edge all round
	e = np.concatenate([(inner[:, 0] + outer[:, 0]) / 2, (inner[-1, 1:-1] + outer[-1, 1:-1]) / 2, ((inner[:, -1] + outer[:, -1]) / 2)[::-1], ((inner[0, 1:-1] + outer[0, 1:-1]) / 2)[::-1]])
	m.add(tube(e, .0095, 6, closed=True, up=(1, 0, 0), kind=MATTE, col=0x0f1012, name=name + ".edge"), lod=2)
	for sx in (1, -1): # its rails and side mounts, the belts' slots
		m.add(plate(round_poly([(-.10, -.20), (.24, -.20), (.24, -.12), (.10, -.03), (-.06, -.03)], .015, 3), .006, .001, kind=SATIN, col=0x3b3d42, name=name + ".mount").move(hip[0] + sx * .238, hip[1], hip[2] + .04), lod=2)
		m.add(prism(rrect(.070, .022, .009, 3), .004, .001, bottom=False, kind=SATIN, col=0x07070a, name=name + ".slot").xf(frame(f, u), hip + u * .535 - f * .108 + X * sx * .075), lod=1)
	if empty:
		X = np.array([1.0, 0, 0])
		at = lambda a, b=0.0, x=0.0: hip + u * a + f * b + X * x
		for sx in (1, -1):
			c = spline([at(.535, -.104, sx * .075), at(.42, -.100, sx * .078), at(.25, -.100, sx * .080), at(.10, -.096, sx * .070), at(-.03, -.045, sx * .055), at(-.062, .10, sx * .05)], 14)
			m.add(strip(c + X * .024, c - X * .024, .003, kind=FABRIC, col=belts, name="seat.belt"))
			c = spline([at(.02, -.03, sx * .185), at(-.03, .03, sx * .165), at(-.068, .10, sx * .11), at(-.072, .13, sx * .05)], 9)
			d = norm(np.cross(np.gradient(c, axis=0), u))
			m.add(strip(c + d * .023, c - d * .023, .003, kind=FABRIC, col=belts, name="seat.belt"))
		m.add(cyl(.030, .014, 24, .004, "y", kind=METAL, col=0xb4b7bd, name="seat.buckle").move(*(at(-.066, .125))))


def round_wheel(m, rg, spokes=3, col=0x141416, marker=0xf2b705, dish=.045, pad=None, spoke_col=0x2b2d31, grip=.0155, flat=False, holes=True):
	"""A round steering wheel of radius rg["R"], its frame as cockpit.steering_wheel's (z away from the driver)."""
	R = rg["R"]
	W = Model()
	a = np.linspace(0, 2 * math.pi, 57)[:-1]
	rad = np.full(len(a), R)
	P = np.c_[np.cos(a) * rad, np.sin(a) * rad, np.zeros(len(a))]
	if flat:
		P[:, 1] = np.maximum(P[:, 1], -R * .80)
	W.add(tube(P, grip, 12, closed=True, up=(0, 0, 1), kind=MATTE, col=col, name="swheel.rim"))
	if marker is not None:
		b = np.linspace(-.075, .075, 5) + math.pi / 2
		W.add(tube(np.c_[np.cos(b) * R, np.sin(b) * R, np.zeros(5)], grip + .0008, 12, up=(0, 0, 1), kind=FABRIC, col=marker, name="swheel.marker"))
	ang = [math.pi, 0, -math.pi / 2] if spokes == 3 else [math.pi * .97, math.pi * .03, -math.pi * .36, -math.pi * .64]
	for t in ang:
		r = np.linspace(.040, R - .004, 7)
		z = dish * (1 - np.clip((r - .045) / (R - .055), 0, 1) ** 1.5)
		w = np.interp(r, [.04, .08, R], [.026, .021, .016])
		d, e = np.array([math.cos(t), math.sin(t), 0]), np.array([-math.sin(t), math.cos(t), 0])
		c = d * r[:, None] + np.c_[np.zeros((7, 2)), z]
		W.add(strip(c + e * w[:, None], c - e * w[:, None], .0045, kind=BRUSHED, col=spoke_col, name="swheel.spoke"))
		if holes:
			for k in (.42, .60, .78):
				p = d * (R * k) + [0, 0, np.interp(R * k, r, z) - .0028]
				W.add(cyl(.0085 - .003 * (k - .4) * 2, .0006, 14, 0, "z", kind=MATTE, col=0x050506, name="swheel.hole", caps=(True, True)).move(*p), lod=1)
	W.add(cyl(.050, .012, 32, .003, "z", kind=SATIN, col=0x17181b, name="swheel.hub").move(0, 0, dish + .002))
	for i in range(6):
		t = i * math.pi / 3 + .5
		W.add(cyl(.0045, .004, 10, .001, "z", kind=METAL, col=0x9a9da3, name="swheel.bolt", bseg=1).move(math.cos(t) * .040, math.sin(t) * .040, dish - .006), lod=1)
	W.add(cyl(.027, .014, 26, .005, "z", kind=GLOSS, col=0x0c0c0e if pad is None else pad, name="swheel.horn").move(0, 0, dish - .009))
	W.add(cyl(.032, .05, 22, .004, "z", kind=SATIN, col=0x26282d, name="swheel.hub").move(0, 0, dish + .030))
	for p in W.parts:
		m.add(p.xf(rg["wheel_basis"], rg["wheel_c"]), bone=STEERING)


def column(m, rg, l=.42, stalks=True):
	"""The steering column in its square shroud, with the stalks."""
	B, c = rg["wheel_basis"], rg["wheel_c"]
	z = B[:, 2]
	at = lambda x, y, d: c + B @ np.array([x, y, d])
	m.add(rbox(.085, .075, .20, .014, 2, kind=MATTE, col=0x17181b, name="dash.column").xf(B, c + z * .200))
	m.add(tube([c + z * .10, c + z * l], .020, 12, kind=METAL, col=0x55585e, name="dash.column"))
	if stalks:
		for sx in (1, -1):
			m.add(tube(spline([at(sx * .035, .0, .125), at(sx * .10, .010, .118), at(sx * .150, .018, .098)], 7), [.006, .0055, .005, .005, .0055, .0065, .007], 8, kind=MATTE, col=0x101113, name="dash.stalk"))


def dial(m, c, F, r, k, rim=0x9a9da3, name="dash.dial"):
	"""A round instrument at c, F: its frame (z to the driver); k: which face (car_real.gdshader: 0 revs, 1 speed, 2 boost, 3 oil, 4 water)."""
	c = np.asarray(c, float)
	b = lathe([(-.012, r * 1.10), (.004, r * 1.10), (.0075, r * 1.06), (.0060, r * .985), (-.004, r * .965)][::-1], 34, "z", kind=SATIN, col=0x0b0c0e, name=name + ".bezel", angle=60)
	ring = lathe([(.0066, r * 1.06), (.0082, r * 1.03), (.0062, r * .985)][::-1], 34, "z", kind=METAL, col=rim, name=name + ".ring", angle=70)
	for q in (b, ring):
		if q.N[:, 2].mean() < 0:
			q.flip()
		m.add(q.xf(F, c))
	o = ellipse(r * .975, r * .975, 28)
	v, f = tri2d(o)
	d = Part(np.c_[v, np.full(len(v), -.003)], f, uv=np.c_[3.0 + k + .5 + v[:, 0] / (2 * r) * .97, .5 - v[:, 1] / (2 * r) * .97], angle=40, kind=DISPLAY, col=0x05070a, name=name)
	m.add(d.xf(F, c))


def facing(tilt=.0, turn=0.0):
	"""A frame looking back at the driver: x to his right (as he reads), y up, leaning back by `tilt`, turned by `turn` to the left."""
	return rot("y", turn) @ rot("x", tilt) @ np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])


def lever(m, foot, top, knob=.021, col=0x111113, boot=True, name="lever.gear"):
	"""A gear lever with its gaiter and knob."""
	a, b = np.array(foot, float), np.array(top, float)
	d = norm(b - a)
	m.add(tube([a, b], .0075, 8, kind=METAL, col=0x9a9da3, name=name))
	k = lathe([(knob * 1.05, 0), (knob * .95, knob * .5), (knob * .45, knob * .95), (0, knob), (-knob * .7, knob * .72), (-knob * 1.15, knob * .42)], 18, "z", kind=GLOSS, col=col, name=name, angle=80)
	if (k.N * k.P).sum() < 0:
		k.flip()
	m.add(k.xf(frame(d, (0, 0, 1)), b))
	if boot:
		g = lathe([(.085, .012), (.060, .020), (.055, .030), (.035, .034), (.030, .046), (.008, .054), (.0, .070)], 16, "z", kind=FABRIC, col=0x17181a, name=name + ".boot", angle=50)
		if (g.N * g.P * [1, 1, 0]).sum() < 0:
			g.flip()
		m.add(g.xf(frame((0, 1, 0), (0, 0, 1)), a - [0, .0, 0]))


def handbrake(m, foot, l=.34, lean=.10, name="lever.brake"):
	"""The hydraulic handbrake: an upright alloy lever with its cylinder and hose, a red grip."""
	a = np.array(foot, float)
	u = np.array([0, math.cos(lean), math.sin(lean)])
	m.add(rbox(.060, .014, .17, .003, 1, kind=METAL, col=0x55585e, name=name).move(*a))
	for sx in (1, -1):
		m.add(plate(round_poly([(-.045, 0), (.05, 0), (.018, .075), (-.018, .075)], .008, 3), .004, .001, kind=METAL, col=0x8d9096, name=name).move(a[0] + sx * .020, a[1] + .005, a[2]))
	m.add(tube([a + u * .02, a + u * l], [.011, .009], 8, kind=METAL, col=0xb9bdc4, name=name))
	m.add(tube([a + u * (l - .13), a + u * (l - .005), a + u * (l + .004)], [.0155, .0165, .010], 12, kind=FABRIC, col=0xb02318, name=name))
	c = a + np.array([0, .040, .030])
	m.add(tube([c, c + [0, -.004, .11]], .0135, 10, kind=METAL, col=0xc9ccd2, name=name))
	m.add(tube(spline([c + [0, 0, .11], c + [-.01, .01, .16], c + [-.02, -.03, .24]], 7), .004, 5, kind=MATTE, col=0x0f1011, name=name), lod=1)


def extinguisher(m, c, turn=0.0, name="kit"):
	"""The Racer's bottle, lying at c."""
	import cockpit
	M = Model()
	cockpit.kit(M, None)
	o = np.array([-.300, .195, .10])
	for p in M.parts:
		if p.name in ("kit.bottle", "kit.strap", "kit.valve", "kit.label"):
			p.P = p.P - o
			m.add(p.xf(rot("y", turn), c), lod=p.lod | 2)


def box(m, c, size, F=None, col=0x1b1c1f, kind=SATIN, r=.006, region=None, lw=None, name="kit.unit"):
	"""A box with a label on its face (z of F)."""
	from cockpit import label
	F = np.eye(3) if F is None else F
	m.add(rbox(size[0], size[1], size[2], r, 2, kind=kind, col=col, name=name).xf(F, c))
	if region is not None:
		h = (region[3] - region[2]) * atlas.H / ((region[1] - region[0]) * atlas.W)
		w = lw or size[0] * .8
		m.add(label(w, w * h, region, name=name + "label").xf(F, np.asarray(c) + F @ np.array([0, 0, size[2] / 2 + .0008])))


def map_light(m, a, b, name="kit.maplight"):
	"""The co-driver's lamp on its bent neck."""
	a, b = np.array(a, float), np.array(b, float)
	m.add(tube(spline([a, a + [0, .06, -.02], (a + b) / 2 + [0, .06, 0], b + [0, .02, 0], b], 14), .0045, 6, kind=SATIN, col=0x0f1012, name=name))
	m.add(cyl(.014, .032, 14, .004, "y", kind=SATIN, col=0x0f1012, name=name).move(*b))

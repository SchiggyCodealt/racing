"""rally.py: what the two rally cars (quadra, drifter) share: a body's net from its feature lines (sill, waist, shoulder,
belt, roof edge, middle), bands round the nose and the tail, box-flared arches with their wheel houses, gravel tyres,
struts, mud flaps, rally lamps, and the inside of a rally car: cage, seats, lever, handbrake, boxes, dials.

	net = loft(STATIONS, SOFT)            # stations of feature points -> the net of a surf.Skin
	s = Skin(net, .0003); s.col           # s.col[j]: where feature j runs (its v on the left; the right one: s.V - v)"""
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
		du, dv = min(d, .46 * lu), min(d, .46 * lv)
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
	rows, _ = _stations(stations, soft, h, nc)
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
	return np.array(net), np.array(at)


class Body(surf.Skin):
	"""A Skin made by loft(): s.col[j] = v of feature j on the left side."""

	def __init__(self, stations, soft, fair=.0003, **kw):
		net, at = loft(stations, soft, **kw)
		super().__init__(net, fair)
		self.col = np.interp(at, np.arange(len(self.v)), self.v)

	def line(self, j, z0, z1, sx=1, n=80, dv=0.0):
		"""uv along feature j (or between two: 3.5) from z0 to z1; dv: metres above it."""
		v = np.interp(j, np.arange(len(self.col)), self.col) + dv
		v = v if sx > 0 else self.V - v
		U = np.linspace(0, self.U, 600)
		z = self.ev(np.stack([U, np.full(600, v)], 1))[:, 2]
		u = np.interp(-np.linspace(z0, z1, n), -z, U)
		return np.stack([u, np.full(n, v)], 1)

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
	q = np.array(q)
	return q[np.r_[True, np.linalg.norm(np.diff(q, axis=0), axis=1) > 1e-4]]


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


def band(path, prof, fair=0.0):
	return surf.Skin(band_net(path, prof), fair)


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

	def part(self, sx, lip=.030, r=.006, **kw):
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

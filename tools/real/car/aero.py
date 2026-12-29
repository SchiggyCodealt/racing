"""aero.py: what the single-seater and the prototype (apex*.py, sarthe*.py) share: wing elements lofted from sections along
the span, lofts through rings, a part cut in two kinds along a line, fine suspension arms, wheels with an aero cover."""
import math
import numpy as np
from lib import *
import atlas
import surf
import wheels
from pieces import *

UP = np.array([0, 1.0, 0])


def skin(net, fair=.002):
	"""A Skin in two steps: the net's points evened out, then a surface through them (a fitted one alone may swing out between them)."""
	s = surf.Skin(net, fair)
	return surf.Skin(s.ev(np.stack(np.meshgrid(s.u, s.v, indexing="ij"), -1)), 0.0)


def out_of(p, c):
	"""Turns a surface so that it faces away from c (a point, or a function of points giving one each)."""
	q = c(p.P) if callable(c) else np.asarray(c, float)
	if ((p.P - q) * p.N).sum() < 0:
		p.flip()
	return p


def element(st, n=14, caps=True, angle=50.0, te=.003, **kw):
	"""A wing element through sections: st = [(x, y, z of the leading edge, chord, angle, thickness, camber)] from one end to the
	other (inverted sections: it pushes down; the angle lifts the trailing edge)."""
	G = []
	for x, y, z, c, a, th, cam in st:
		o = airfoil(c, th, cam, n, te)
		b, u = o[:, 0], o[:, 1]
		G.append(np.stack([np.full(len(o), x), y + u * math.cos(a) + b * math.sin(a), z - b * math.cos(a) + u * math.sin(a)], 1))
	G = np.array(G)
	return outward(loft(G, caps, angle, **kw))


def loft(G, caps=True, angle=50.0, **kw):
	"""A closed skin through rings G[k, m, 3], its ends filled."""
	G = np.asarray(G, float)
	k, m = G.shape[:2]
	V = [G.reshape(-1, 3)]
	T = [grid_tris(k, m, False, True)]
	if caps:
		base = k * m
		for i, r in ((0, G[0]), (k - 1, G[-1])):
			F = frame(norm(np.cross(r - r.mean(0), np.roll(r, -1, 0) - r.mean(0)).sum(0)))
			q = (r - r.mean(0)) @ F[:, :2]
			v, t = tri2d(q)
			if len(v) == m:
				a = np.arange(m) + i * m
				V.append(r)
				t = t + base
				base += m
			else:
				continue
			T.append(t if i == 0 else t[:, ::-1]) # (as the walls' winding wants)
	return Part(np.concatenate(V), np.concatenate(T), angle=angle, **kw)


def rings(st, k, shape, **kw):
	"""A loft through stations: shape(station) gives a ring of k points (x, y, z)."""
	return outward(loft(np.array([shape(s) for s in st]), **kw))


def smooth_rows(z, V, zi):
	"""Values V[station, ...] at z (falling or rising), monotone smooth in between, at zi."""
	from scipy.interpolate import PchipInterpolator
	z = np.asarray(z, float)
	s = 1 if z[-1] > z[0] else -1
	return PchipInterpolator(z * s, np.asarray(V, float))(np.asarray(zi, float) * s)


def led(w, h, d, **kw):
	"""A small light: a block with its corners cut."""
	kw.setdefault("kind", TAIL)
	kw.setdefault("col", 0x500404)
	return prism(rrect(w, h, min(w, h) * .3, 1), d, 0, **kw)


def two_kinds(p, g, kind, col=None, name=None):
	"""The part cut along g(points) = 0: [what is below, what is above in another kind]."""
	split(p, g)
	up = g(p.P[p.T].mean(1)) > 0
	a, b = p, p.copy()
	a.T, b.T = p.T[~up], p.T[up].copy()
	b.kind = kind
	if col is not None:
		b.col = np.asarray(lin(col) if isinstance(col, int) else col, float)
	if name:
		b.name = name
	out = []
	for q in (a, b):
		if len(q.T):
			surf._drop_unused(q)
			out.append(q)
	return out


def arm(m, a, b, r, bone, flat=.42, kind=CARBON, col=0x101113, seg=12, n=5, name="arm", lean=0.0):
	"""A suspension member from the body (a) to the upright (b): a wing-shaped section, flat across the car's length."""
	a, b = np.asarray(a, float), np.asarray(b, float)
	P = a + (b - a) * np.linspace(0, 1, n)[:, None]
	d = norm(b - a)
	x = norm(np.array([0, 0, 1.0]) - d * d[2])
	y = np.cross(d, x)
	t = np.linspace(0, 2 * math.pi, seg, endpoint=False)
	# rounder in front, drawn out behind
	cx = np.cos(t) * np.where(np.cos(t) < 0, 1.25, .75)
	sec = cx[:, None] * r * x + (np.sin(t) * r * flat * (1 - .25 * (np.cos(t) < 0) * np.abs(np.cos(t))))[:, None] * y
	q = outward(loft(P[:, None] + sec[None], True, 60, kind=kind, col=col, name=name))
	q.bone = BODY
	q.blend(bone, a, b)
	m.add(q)
	return q


def rod(m, a, b, r, bone, kind=METAL, col=0x5b5e64, seg=8, name="arm"):
	a, b = np.asarray(a, float), np.asarray(b, float)
	q = tube([a, a * .5 + b * .5, b], r, seg, kind=kind, col=col, name=name)
	q.bone = BODY
	q.blend(bone, a, b)
	m.add(q)


def boot(m, p, sx, inner, bone, r=1.0, name="arm.boot"):
	"""A drive shaft's rubber boot at p."""
	t = lathe([(-.045, .024 * r), (-.03, .040 * r), (-.018, .033 * r), (-.006, .043 * r), (.006, .035 * r), (.018, .045 * r), (.035, .046 * r), (.040, .02 * r)][::-1], 18, "x", kind=MATTE, col=0x0c0c0d, name=name)
	if (t.N * t.P * [0, 1, 1]).sum() < 0:
		t.flip()
	m.add(t.xf(np.diag([sx * (1 if inner else -1) * -1.0, 1, 1]), p), bone=bone)


def spoked(W, rr, n=10, col=0x1b1c20, face=.030, dish=.030, wd=(.0125, .0090, .0072, .0085, .0130), dp=(.030, .034, .030, .022), hub=.036, kind=SATIN, seg=56, nut=0xb3261e, lip=None, twist=0.0):
	"""A forged rim with n single spokes: its barrel, the spokes, the hub and the centre lock. Facing +x, for a tyre W wide."""
	h = W / 2
	out = []
	pr = [(h - .034, rr - .003), (h - .024, rr + .004), (h - .016, rr + .003), (h - .015, rr - .004), (h - .022, rr - .0085), (h - .040, rr - .012), (h - .060, rr - .020), (h - .085, rr - .024), (-h + .06, rr - .026), (-h + .03, rr - .014), (-h + .018, rr - .004), (-h + .018, rr + .003)]
	b = lathe(pr, seg, "x", angle=42, kind=kind, col=col, name="wheel.rim")
	k = b.P[:, 0] < h - .03
	if (b.N[k] * b.P[k] * [0, 1, 1]).sum() > 0:
		b.flip()
	out.append(b)
	if lip is not None: # a machined edge
		q = lathe([(h - .0225, rr - .0085), (h - .0150, rr - .0040), (h - .0157, rr + .0030)][::-1], seg, "x", angle=60, kind=BRUSHED, col=lip, name="wheel.lip")
		if q.N[:, 0].mean() < 0:
			q.flip()
		q.P = q.P + q.N * .0006
		out.append(q)
	bo = lathe([(-h + .018, rr + .003), (-h + .03, rr - .006), (-h + .06, rr - .020), (h - .085, rr - .018), (h - .05, rr - .008)], 28, "x", kind=SATIN, col=0x141518, name="wheel.barrel")
	if (bo.N * bo.P * [0, 1, 1]).sum() < 0:
		bo.flip()
	out.append(bo)
	r = np.array([hub, hub + .022, .090, .125, .165, rr - .024, rr - .009]) if rr > .20 else np.array([hub, hub + .02, .085, .115, .145, rr - .024, rr - .009])
	t = (r - r[0]) / (r[-1] - r[0])
	xf = h - face - dish * (1 - t) ** 2.0
	w_ = np.interp(t, np.linspace(0, 1, len(wd)), wd)
	d_ = np.interp(t, np.linspace(0, 1, len(dp)), dp)
	for i in range(n):
		a = i / n * 2 * math.pi + twist * t
		rows = []
		for j in range(len(r)):
			w, d, x = w_[j], d_[j], xf[j]
			e = np.array([0, math.sin(a[j]), math.cos(a[j])])
			f = np.array([0, math.cos(a[j]), -math.sin(a[j])])
			sec = [(x - .0035, -w), (x, -w + .0035), (x, w - .0035), (x - .0035, w), (x - d * .8, w * .80), (x - d, w * .5), (x - d, -w * .5), (x - d * .8, -w * .80)]
			rows.append([e * r[j] + f * q + np.array([p, 0, 0]) for p, q in sec])
		p = sheet(np.array(rows), closed_v=True, angle=38, kind=kind, col=col, name="wheel.spoke")
		out.append(outward(p))
	x0 = xf[0]
	hb = lathe([(x0 - .008, .0), (x0 - .008, hub - .004), (x0 - .002, hub + .002), (x0 - .004, hub + .014), (x0 - .022, hub + .026), (x0 - .055, hub + .034)], 28, "x", kind=kind, col=col, name="wheel.hub")
	if hb.N[:, 0].mean() < 0:
		hb.flip()
	out.append(hb)
	# the nut: a crown of nine teeth
	o = []
	for i in range(9):
		for da, q in ((-.30, .0270), (-.17, .0312), (.17, .0312), (.30, .0270)):
			a = (i + da * 1.35) / 9 * 2 * math.pi
			o.append((q * math.cos(a), q * math.sin(a)))
	out.append(prism(np.array(o), .024, .0022, holes=[ellipse(.0165, .0165, 14)], seg=1, axis="x", kind=METAL, col=nut, name="wheel.nut").move(x0 + .004))
	pin = lathe([(x0 + .018, 0), (x0 + .018, .007), (x0 + .015, .010), (x0 - .004, .0105)], 16, "x", kind=METAL, col=0xd5d8dd, name="wheel.pin")
	pit = lathe([(x0 + .004, .0165), (x0 + .004, .010)], 20, "x", kind=MATTE, col=BLACK, name="wheel.pin")
	for q in (pin, pit):
		if q.N[:, 0].mean() < 0:
			q.flip()
		out.append(q)
	return out


def cover(W, rr, r0, r1, col=0x0d0e10, kind=GLOSS, ring=None, n=0, dome=.010, x=.026, seg=60, rows=8):
	"""The aero cover on a rim's face: a shallow dish from r0 to r1, a coloured ring near its edge, n countersunk screws."""
	h = W / 2
	r = np.linspace(r1, r0, rows)
	t = (r1 - r) / (r1 - r0)
	xs = h - x + dome * np.sin(t * math.pi * .5) - .004 * t ** 4
	pr = [(h - x - .010, r1)] + [(h - x - .003, r1)] + [(a - (.0 if i else .001), b - (.0 if i else .002)) for i, (a, b) in enumerate(zip(xs, r))] + [(xs[-1] - .003, r0 - .002), (xs[-1] - .014, r0 - .002)]
	out = []
	p = lathe(pr, seg, "x", angle=50, kind=kind, col=col, name="wheel.cover")
	if p.N[:, 0].mean() < 0:
		p.flip()
	out.append(p)
	if ring is not None:
		ra, rb, rc, rk = ring
		q = np.linspace(rb, ra, 3)
		q = lathe([(np.interp(r1 - v, r1 - r, xs) + .0007, v) for v in q], seg, "x", angle=80, kind=rk, col=rc, name="wheel.ring")
		if q.N[:, 0].mean() < 0:
			q.flip()
		out.append(q)
	for i in range(n):
		a = (i + .5) / n * 2 * math.pi
		v = r1 - .012
		out += bolt((np.interp(r1 - v, r1 - r, xs), v * math.sin(a), v * math.cos(a)), (1, 0, 0), .009, .0022, 8, name="wheel.bolt")
	return out

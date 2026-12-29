"""dune_wheels.py: the Dune's wheels (tall knobbly tyres on bead-lock rims) and its long suspension: wishbones in front, trailing
arms and drive shafts behind, coil-overs in the open. What moves is blended between the body and the upright (wheels.py arms)."""
import math
import numpy as np
from lib import *
import atlas
import wheels
from kestrel_ext import turned
from kestrel_wheels import flipped
from pieces import BLACK

RR = .545
STEEL, DARK, GREEN = 0x9a9da3, 0x1d1e21, 0x74b524


def tyre(R, W, rr, seg=48, fine=True, rear=False):
	h = W / 2
	Rc = R - .024 # the carcass; the blocks stand on it
	side = Rc - rr
	pr = [(h - .046, rr - .004), (h - .030, rr + .004), (h - .016, rr + side * .20), (h - .006, rr + side * .42), (h - .004, rr + side * .62), (h - .014, rr + side * .82), (h - .034, Rc - .008), (h - .064, Rc)]
	pr = pr + [(h * .3, Rc + .003), (-h * .3, Rc + .003)] + [(-x, r) for x, r in pr[::-1]] if fine else [pr[i] for i in (0, 2, 4, 6)] + [(-pr[i][0], pr[i][1]) for i in (6, 4, 2, 0)]
	pr = np.array(pr)
	A = np.linspace(0, 2 * math.pi, seg + 1)
	G = np.stack([np.tile(pr[:, 0], (seg + 1, 1)), pr[None, :, 1] * np.sin(A)[:, None], pr[None, :, 1] * np.cos(A)[:, None]], 2)
	u0, u1, v0, v1 = atlas.SIDEWALL
	r0, r1 = rr + .006, rr + side * .80
	uv = np.zeros((seg + 1, len(pr), 2))
	uv[..., 0] = u0 + (u1 - u0) * (np.arange(seg + 1) / seg)[:, None]
	uv[..., 1] = (v1 + (v0 - v1) * np.clip((pr[:, 1] - r0) / (r1 - r0), 0, 1))[None]
	k = 6 if fine else 3
	a = sheet(G[:, :k + 1], uv=uv[:, :k + 1], angle=80, kind=TYRE, col=0x151516, name="wheel.tyre")
	b = sheet(G[:, k:], angle=80, kind=TYRE, col=0x111112, name="wheel.tyre")
	for q in (a, b):
		if (q.N * (q.P - np.c_[np.zeros(len(q.P)), norm(q.P * [0, 1, 1])[:, 1:] * (rr + side * .5)])).sum() < 0:
			q.flip()
	a.tex = True
	# the blocks: rows round the tyre: (x, half width, half length, lean, phase, height at its outer and inner end)
	n = 22 if fine else 16
	rows = []
	for sx in (1, -1):
		rows.append((sx * h * .20, h * .155, .022, sx * .30, .0 if sx > 0 else .5, (.0, .0)))
		rows.append((sx * h * .58, h * .150, .021, -sx * .22, .25 if sx > 0 else .75, (.001, .0)))
		rows.append((sx * (h - .026), .024, .017, 0, .62 if sx > 0 else .12, (.030, .004)))
	if rear: # paddles right across between the blocks, bent forward in the middle
		rows = [q for q in rows if abs(q[0]) > h * .7]
		for sx in (1, -1):
			rows.append((sx * h * .34, h * .33, .013, sx * .16, .12, (.002, .0)))
			rows.append((sx * h * .34, h * .33, .013, sx * .16, .62, (.002, .0)))
	P, T = [], []
	quad = lambda i, a, b, c, d: [(i + a, i + b, i + c), (i + a, i + c, i + d)]
	for x, w, l, lean, ph, (d0, d1) in rows:
		for i in range(n):
			t0 = (i + ph) / n * 2 * math.pi
			at = len(P)
			for r_, g in ((Rc - .010, 1.18), (R, 1.0)): # foot, top (the foot wider)
				for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
					xx = x + a_ * w * (g if fine else 1)
					rr_ = r_ - (d0 if a_ * x > 0 else d1) * (1 if r_ == R else 1.0)
					t = t0 + (b_ * l * g + a_ * w * lean) / R
					P.append((xx, rr_ * math.sin(t), rr_ * math.cos(t)))
			T += quad(at, 4, 5, 6, 7) + quad(at, 0, 1, 5, 4) + quad(at, 1, 2, 6, 5) + quad(at, 2, 3, 7, 6) + quad(at, 3, 0, 4, 7)
	s = Part(P, T, kind=TYRE, col=0x161617, angle=25, name="wheel.block")
	c = np.repeat(np.array(P).reshape(-1, 8, 3).mean(1), 10, 0)
	f = s.P[s.T]
	nn = np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0])
	if ((f.mean(1) - c) * nn).sum() < 0:
		s.flip()
	return [a, b, s]


def rim(W, rr, col, side=1, fine=True):
	h = W / 2
	out = []
	seg = 48 if fine else 24
	if fine:
		pr = [(h - .046, rr - .004), (h - .034, rr + .004), (h - .040, rr - .014), (h - .070, rr - .020), (-h + .06, rr - .022), (-h + .03, rr - .010), (-h + .030, rr + .003)]
		b = lathe(pr, seg, "x", angle=42, kind=SATIN, col=col, name="wheel.rim")
		k = b.P[:, 0] < h - .05
		out.append(flipped(b, (b.N[k] * b.P[k] * [0, 1, 1]).sum() < 0))
	b = lathe([(-h + .030, rr + .003), (-h + .05, rr - .012), (h - .070, rr - .014), (h - .05, rr - .006)], 28 if fine else 16, "x", kind=SATIN, col=col, name="wheel.barrel")
	out.append(flipped(b, (b.N * b.P * [0, 1, 1]).sum() > 0))
	# the bead lock: a bright ring with its bolts
	ring = lathe([(h - .034, rr - .024), (h - .022, rr - .022), (h - .019, rr - .016), (h - .019, rr + .002), (h - .023, rr + .008), (h - .036, rr + .006)], seg, "x", angle=40, kind=GLOSS, col=GREEN, name="wheel.lock")
	out.append(flipped(ring, ring.N[:, 0].mean() > 0))
	if fine:
		for i in range(16):
			a = i / 16 * 2 * math.pi
			out.append(cyl(.0065, .007, 6, .001, "x", kind=METAL, col=0xc9ccd2, name="wheel.bolt", caps=(False, True), bseg=1).move(h - .016, math.sin(a) * (rr - .008), math.cos(a) * (rr - .008)))
			out[-1].lod = 1
	# the face: a dished disc with six round-cornered windows
	ro, n = rr - .017, 6
	win = []
	for i in range(n):
		a = i / n * 2 * math.pi
		half = math.pi / n
		r1, r0 = ro - .022, .094
		wi, wo = half - .030 / r0, half - .026 / r1
		p = [(r1 * math.cos(t), r1 * math.sin(t)) for t in np.linspace(-wo, wo, 5 if fine else 3)] + [(r0 * math.cos(t), r0 * math.sin(t)) for t in (wi, -wi)]
		rad = [.016] + [0] * ((5 if fine else 3) - 2) + [.016, .014, .014]
		q = np.array(round_poly(p, rad, 4) if fine else p)
		c, s = math.cos(a), math.sin(a)
		win.append(q @ np.array([[c, s], [-s, c]]))
	p = prism(ellipse(ro, ro, 48 if fine else 20), .020, .0035 if fine else 0, holes=win, seg=1, axis="x", kind=SATIN, col=col, name="wheel.face", angle=38)
	r = np.linalg.norm(p.P[:, 1:], axis=1)
	k = np.clip((r - .07) / (ro - .07), 0, 1)
	p.P[:, 0] += h - .078 + .030 * (1 - k) ** 1.3 # (it bulges out towards the hub)
	out.append(p.shade(38))
	x = h - .046
	hub = lathe([(x + .046, 0), (x + .045, .020), (x + .040, .027), (x + .004, .031), (x - .002, .036)], 24 if fine else 10, "x", kind=METAL, col=0xb4b7bd, angle=40, name="wheel.hub")
	out.append(flipped(hub, hub.N[:, 0].mean() > 0))
	if fine:
		for i in range(5):
			a = (i + .25) / 5 * 2 * math.pi
			out.append(cyl(.0100, .018, 6, .0015, "x", kind=METAL, col=0xc9ccd2, name="wheel.nut", caps=(False, True), bseg=1).move(x + .008, math.sin(a) * .055, math.cos(a) * .055))
	return out


def wheel(m, c, R, W, front, i, rim_col=0x2a2c30, caliper_col=GREEN):
	sx = 1 if c[0] > 0 else -1
	rr, h = R * RR, W / 2
	turn = np.diag([sx, 1.0, sx])
	xd = h - .185
	rd = rr - .058
	whole = tyre(R, W, rr, rear=not front) + rim(W, rr, rim_col, sx)
	for p in whole + wheels.disc(rd, xd, 30, 40):
		m.add(p.xf(turn, c), bone=SPIN0 + i, lod=p.lod | (1 if p in whole else 0))
	for p in tyre(R, W, rr, 22, False, not front) + rim(W, rr, rim_col, sx, False):
		m.add(p.xf(turn, c), bone=SPIN0 + i, lod=4, name=p.name + ".stand")
	up = []
	phi = 180 if front else 0
	up += wheels.caliper(rd, xd, phi if sx > 0 else 180 - phi, caliper_col, 29)
	# the hub carrier: a stub, a plate with two arms for the ball joints
	up.append(cyl(.050, abs(-h + .02 - xd) + .05, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move((xd - h) / 2))
	hi = .115 if front else .10
	o = round_poly([(-.050, -hi), (.050, -hi), (.058, .0), (.034, hi), (-.034, hi), (-.058, .0)], .018, 3)
	up.append(prism(o, .040, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(-h + .006))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	(front_links if front else rear_links)(m, np.array(c, float), W, UPRIGHT0 + i, sx)


def link(m, a, b, r, up, w=(0, 1), kind=SATIN, col=DARK, seg=8, n=5, name="arm", r2=None):
	"""A bar from a to b whose ends follow the upright by the shares w (0: the body, 1: the wheel)."""
	a, b = np.array(a, float), np.array(b, float)
	P = a + (b - a) * np.linspace(0, 1, n)[:, None]
	for fine in (True, False):
		q = tube(P if fine else P[[0, -1]], np.linspace(r, r2 or r, n if fine else 2), seg if fine else 5, kind=kind, col=col, name=name if fine else name + ".stand", up=(0, 0, 1))
		q.bone = BODY
		share(q, up, a, b, w)
		m.add(q, lod=1 if fine else 4)


def share(p, up, a, b, w):
	"""Blends p between the body and the upright: w[0] of the upright at a, w[1] at b."""
	p.bone = BODY
	p.blend(up, a, b)
	p.w2 = w[0] + (w[1] - w[0]) * p.w2
	return p


def joint(m, p, r, up, w=1.0, col=STEEL):
	n = 6
	q = lathe([(r * math.sin(a), r * math.cos(a)) for a in np.linspace(math.pi / 2, -math.pi / 2, n + 1)], 12, "y", angle=80, kind=METAL, col=col, name="arm.ball")
	q.move(*p)
	q.bone, q.bone2, q.w2 = BODY, up, np.full(len(q.P), w)
	m.add(q)


def coil(m, top, low, up, w, r=.047, turns=8, col=GREEN):
	"""A coil-over from its upper end on the frame to its foot on an arm (which moves w as far as the wheel): spring, damper, a bottle beside it."""
	top, low = np.array(top, float), np.array(low, float)
	d = norm(low - top)
	L = np.linalg.norm(low - top)
	F = frame(d)
	at = lambda t, x=0.0, y=0.0: top + d * L * t + F[:, 0] * x + F[:, 1] * y
	def put(q, stand=False):
		share(q, up, top, low, (0, w))
		m.add(q, lod=4 if stand else q.lod | 1)
	n = turns * 14
	t = np.linspace(0, 1, n)
	a = t * turns * 2 * math.pi
	k = .20 + .62 * t
	P = np.array([at(q, r * math.cos(b), r * math.sin(b)) for q, b in zip(k, a)])
	put(tube(P, .0066, 7, kind=GLOSS, col=col, name="coil.spring"))
	put(cyl(r + .004, L * .60, 8, 0, "z", kind=GLOSS, col=0x4f7d1a, name="coil.spring.stand", caps=(False, False)).xf(F, at(.51)), True)
	put(tube([at(.06), at(.50)], .0290, 16, kind=METAL, col=0xb4b7bd, name="coil.body"))
	put(tube([at(.46), at(.93)], .0105, 10, kind=METAL, col=0xd5d8dd, name="coil.shaft"))
	put(tube([at(.04), at(.95)], .020, 5, kind=METAL, col=0x9a9da3, name="coil.body.stand"), True)
	for q, rr in ((.185, r + .010), (.84, r + .010)):
		put(cyl(rr, .012, 22, .003, "z", kind=SATIN, col=0x1b1c20, name="coil.seat", bseg=1).xf(F, at(q)))
	for i in range(3): # the thread its upper seat is set on
		put(cyl(.0315, .005, 18, .001, "z", kind=METAL, col=0x8d9096, name="coil.thread", bseg=1).xf(F, at(.09 + i * .03)))
	for q in (.03, .965): # the eyes
		e = cyl(.021, .030, 14, .003, "x", kind=SATIN, col=0x1b1c20, name="coil.eye", bseg=1).xf(np.stack([norm(np.cross([0, 1.0, 0], [0, 0, 1.0])), [0, 1.0, 0], [0, 0, 1.0]], 1), at(q))
		put(e)
	side = norm(np.cross(d, [1.0, 0, 0]))
	side = side if side[2] < 0 else -side
	p = at(.27) + side * (r + .040)
	put(tube([p - d * .085, p - d * .08, p + d * .08, p + d * .085], [.017, .021, .021, .017], 14, kind=GLOSS, col=0x1b1c20, name="coil.bottle"))
	put(tube(spline([at(.06) + side * .025, at(.03) + side * .06, p - d * .11, p - d * .085], 10), .0055, 6, kind=METAL, col=STEEL, name="coil.hose"))


def front_links(m, c, W, up, sx):
	xo = abs(c[0]) - W / 2 - .012
	z = c[2]
	low, high = np.array([sx * xo, c[1] - .105, z]), np.array([sx * (xo - .010), c[1] + .108, z - .010])
	for q, dz in ((low, (-.235, .205)), (high, (-.175, .120))):
		xi, yi = (.268, .372) if q is low else (.292, .610)
		ends = [np.array([sx * (xi + .045 * (d < 0)), yi, z + d]) for d in dz]
		for e in ends:
			link(m, e, q, .0165 if q is low else .0135, up)
			joint(m, e, .024, up, 0.0, 0x4a4d52)
		k = .42 # a tie between the two legs
		link(m, ends[0] + (q - ends[0]) * k, ends[1] + (q - ends[1]) * k, .0105, up, (k, k), n=2)
		joint(m, q, .023, up)
	f = np.array([sx * .635, 0, 0])
	t = (abs(f[0]) - .30) / (xo - .30)
	foot = np.array([f[0], .372 + (low[1] - .372) * t + .022, z - .055])
	link(m, foot + [0, -.020, .050], foot + [0, -.020, -.050], .013, up, (t, t), n=2, kind=METAL, col=STEEL)
	coil(m, (sx * .352, .872, 1.085), foot, up, t)
	link(m, (sx * .20, .455, z + .155), (sx * (xo - .005), c[1] - .010, z + .135), .0105, up, kind=METAL, col=STEEL, name="arm.track")
	joint(m, (sx * (xo - .005), c[1] - .010, z + .135), .018, up)
	h = [(sx * .40, .43, z - .09), (sx * .55, .47, z - .12), (sx * .72, .50, z - .11), (sx * (xo + .04), c[1] + .03, z - .08)]
	q = tube(spline(h, 14), .0055, 6, kind=MATTE, col=0x0d0d0e, name="arm.hose")
	m.add(share(q, up, h[0], h[-1], (0, 1)), lod=1)


def rear_links(m, c, W, up, sx):
	xo = abs(c[0]) - W / 2 - .012
	hub = np.array([sx * xo, c[1], c[2]])
	piv = np.array([sx * .500, .385, -.560])
	# the trailing arm: a boxed beam that widens towards the hub
	d = norm(hub - piv)
	F = frame(d)
	st = [(0, .026, .026), (.12, .030, .030), (.45, .036, .052), (.80, .036, .068), (1.0, .030, .060)]
	L = np.linalg.norm(hub + d * .05 - piv)
	for fine in (True, False):
		G = [np.array([piv + d * L * t + F @ np.array([a, b, 0]) for a, b in (round_poly([(w, -h), (w, h), (-w, h), (-w, -h)], .012, 3) if fine else [(w, -h), (w, h), (-w, h), (-w, -h)])]) for t, w, h in st]
		q = sheet(np.array(G), closed_v=True, angle=40, kind=SATIN, col=DARK, name="arm.trail" + ("" if fine else ".stand"))
		mid = piv + ((q.P - piv) @ d)[:, None] * d
		if ((q.P - mid) * q.N).sum() < 0:
			q.flip()
		m.add(share(q, up, piv, hub, (0, 1)), lod=1 if fine else 4)
	joint(m, piv, .030, up, 0.0, 0x4a4d52)
	link(m, piv + [0, .03, 0], piv + [-sx * .030, -.055, 0], .012, up, (0, 0), n=2)
	# two links across, the shaft with its boots
	for dy, dz, yi in ((.075, -.055, .520), (-.095, -.045, .400)):
		e = np.array([sx * .305, yi, c[2] - .105])
		o = np.array([sx * (xo - .004), c[1] + dy, c[2] + dz])
		link(m, e, o, .0125, up, kind=METAL, col=STEEL)
		joint(m, e, .019, up, 0.0, 0x4a4d52)
		joint(m, o, .019, up)
	a, b = np.array([sx * .175, .485, c[2]]), hub
	link(m, a, b, .0165, up, kind=METAL, col=0x5b5e64, name="arm.shaft")
	for p, w, s in ((a + (b - a) * .06, 0.0, 1), (a + (b - a) * .95, 1.0, -1)):
		t = lathe([(-.055, .026), (-.040, .046), (-.026, .038), (-.012, .050), (.002, .041), (.016, .053), (.034, .055), (.040, .02)][::-1], 18, "x", kind=MATTE, col=0x0c0c0d, name="arm.boot")
		turned(t, (0, 0, 0), (0, 1, 1))
		t.xf(np.diag([-sx * s * 1.0, 1, 1]), p)
		t.bone, t.bone2, t.w2 = BODY, up, np.full(len(t.P), w)
		m.add(t)
	# the damper: from the arm to the main hoop
	t = .66
	foot = piv + (hub - piv) * t + np.array([-sx * .012, .072, 0])
	link(m, foot + [sx * .040, -.004, 0], foot - [sx * .040, .004, 0], .013, up, (t, t), n=2, kind=METAL, col=STEEL)
	coil(m, (sx * .530, 1.075, -.735), foot, up, t, .052, 9)

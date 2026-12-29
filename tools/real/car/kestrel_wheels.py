"""kestrel_wheels.py: the Kestrel's wheels: a treaded club-racing tyre, a dark eight-spoke rim with a bright lip, four nuts and a cap;
disc, caliper and wishbones come from wheels.py."""
import math
import numpy as np
from lib import *
import atlas
import wheels
from pieces import BLACK, CF

RR = .66 # the rim's radius over the tyre's


def flipped(p, ok):
	return p if ok else p.flip()


def tyre(R, W, rr, seg=64, grooves=(-.40, 0.0, .40), slots=30, fine=True):
	"""As wheels.tyre, with a rounder shoulder, grooves round the tread and slanted slots in its shoulders."""
	h = W / 2
	sh, side = .030, R - rr
	out = [(h - .034, rr - .004), (h - .018, rr + .003), (h - .008, rr + .014), (h - .001, rr + side * .30), (h + .003, rr + side * .48), (h, rr + side * .66), (h - .007, R - sh * .72)]
	arc = [(h - .009 - sh * (1 - math.cos(t)) - .001, R - .0025 - sh + sh * math.sin(t)) for t in np.radians([28, 46, 64, 80])]
	half = out + arc
	if not fine:
		half = [out[i] for i in (0, 2, 4, 6)] + [arc[1]]
	tr = [(h - .058, R - .0006)]
	w, dp = .0062, .0065
	for g in sorted(grooves, reverse=True):
		x = g * h
		tr += [(x + w, R), (x + w * .72, R - dp), (x - w * .72, R - dp), (x - w, R)]
	tr += [(-h + .058, R - .0006)]
	pr = np.array(half + tr + [(-x, r) for x, r in half[::-1]])
	k0 = len(half) - 1
	A = np.linspace(0, 2 * math.pi, seg + 1)
	G = np.stack([np.tile(pr[:, 0], (seg + 1, 1)), pr[None, :, 1] * np.sin(A)[:, None], pr[None, :, 1] * np.cos(A)[:, None]], 2)
	u0, u1, v0, v1 = atlas.SIDEWALL
	r0, r1 = rr + .004, R - sh * .55
	v = v1 + (v0 - v1) * np.clip((pr[:, 1] - r0) / (r1 - r0), 0, 1)
	uv = np.zeros((seg + 1, len(pr), 2))
	uv[..., 0] = u0 + (u1 - u0) * (np.arange(seg + 1) / seg)[:, None]
	uv[..., 1] = v[None]
	a = sheet(G[:, :k0], uv=uv[:, :k0], angle=80, kind=TYRE, col=0x141415, name="wheel.tyre")
	b = sheet(G[:, k0 - 1:], angle=50, kind=TYRE, col=0x141415, name="wheel.tyre")
	for q in (a, b):
		if (q.N * (q.P - np.c_[np.zeros(len(q.P)), norm(q.P * [0, 1, 1])[:, 1:] * (R - .06)])).sum() < 0:
			q.flip()
	a.tex = True
	o = [a, b]
	if not slots:
		return o
	# the slots: thin dark wedges laid on the tread between the outer groove and the shoulder
	P, T = [], []
	for sx in (1, -1):
		for i in range(slots):
			t0 = (i + (.5 if sx < 0 else 0)) / slots * 2 * math.pi
			for j, (x, dt, w_) in enumerate(((h * .49, 0, .0035), (h - .058, .045, .0050), (h - .035, .080, .0046), (h - .019, .098, .003))):
				r = R + (.0005, .0, -.0022, -.0100)[j]
				for s in (-1, 1):
					a_ = t0 + (dt + s * w_ / R) * (1 if sx > 0 else -1)
					P.append((sx * x, r * math.sin(a_), r * math.cos(a_)))
			n = len(P) - 8
			for j in range(3):
				q = n + 2 * j
				T += [(q, q + 1, q + 3), (q, q + 3, q + 2)]
	s = Part(P, T, kind=MATTE, col=0x060607, angle=60, name="wheel.slot")
	n = np.cross(s.P[s.T[:, 1]] - s.P[s.T[:, 0]], s.P[s.T[:, 2]] - s.P[s.T[:, 0]])
	bad = (n * s.P[s.T[:, 0]] * [0, 1, 1]).sum(1) < 0
	s.T[bad] = s.T[bad][:, ::-1]
	s.shade(60)
	s.lod = 1
	o.append(s)
	return o


def face(W, rr, n=8, col=0x24262b, fine=True):
	"""The rim's face: one casting with n rounded windows, dished towards the hub."""
	h = W / 2
	ro, r1, r0 = rr - .016, rr - .036, .082
	win = []
	for i in range(n):
		a = (i + .5) / n * 2 * math.pi
		half = math.pi / n
		wi, wo = half - .0150 / r0, half - .0125 / r1 # (what the spokes leave)
		p = [(r1 * math.cos(t), r1 * math.sin(t)) for t in np.linspace(-wo, wo, 5)] + [(r0 * math.cos(t), r0 * math.sin(t)) for t in (wi, -wi)]
		q = np.array(round_poly(p, [.012, 0, 0, 0, .012, .010, .010], 3) if fine else [p[0], p[2], p[4], p[5], p[6]])
		c, s = math.cos(a), math.sin(a)
		win.append(q @ np.array([[c, s], [-s, c]]))
	p = prism(ellipse(ro, ro, 64 if fine else 28), .026, .0032 if fine else 0, holes=win, seg=1, axis="x", kind=SATIN, col=col, name="wheel.face", angle=38)
	r = np.linalg.norm(p.P[:, 1:], axis=1)
	k = np.clip((r - .055) / (ro - .055), 0, 1)
	p.P[:, 0] += h - .046 - .022 * (1 - k) ** 1.6 - .006 * np.sin(k * math.pi)
	p.shade(38)
	return p


def rim(W, rr, side=1, col=0x24262b, accent=0xd8322b):
	h = W / 2
	out = []
	pr = [(h - .034, rr - .003), (h - .022, rr + .004), (h - .013, rr + .003), (h - .012, rr - .004), (h - .020, rr - .009), (h - .044, rr - .0125), (h - .052, rr - .018)]
	b = lathe(pr, 56, "x", angle=42, kind=BRUSHED, col=0xc8ccd2, name="wheel.rim") # the bright lip
	k = b.P[:, 0] < h - .03
	out.append(flipped(b, (b.N[k] * b.P[k] * [0, 1, 1]).sum() < 0))
	b = lathe([(h - .052, rr - .018), (h - .080, rr - .023), (-h + .06, rr - .026), (-h + .03, rr - .014), (-h + .018, rr - .004), (-h + .018, rr + .003)], 44, "x", angle=42, kind=SATIN, col=0x1b1c20, name="wheel.barrel")
	out.append(flipped(b, (b.N * b.P * [0, 1, 1]).sum() < 0))
	b = lathe([(-h + .018, rr + .003), (-h + .03, rr - .006), (-h + .06, rr - .020), (h - .085, rr - .018), (h - .05, rr - .008)], 28, "x", kind=SATIN, col=0x1b1c20, name="wheel.barrel")
	out.append(flipped(b, (b.N * b.P * [0, 1, 1]).sum() > 0))
	out.append(face(W, rr, 8, col))
	# four nuts in the dish, the cap with a coloured ring
	x = h - .055
	for i in range(4):
		a = (i + .5) * math.pi / 2
		c = np.array([0, math.sin(a), math.cos(a)]) * .054
		out.append(cyl(.0125, .003, 14, .001, "x", kind=METAL, col=0x8d9096, name="wheel.nut", caps=(False, True), bseg=1).move(x + .0005, c[1], c[2]))
		out.append(cyl(.0088, .017, 6, .0015, "x", kind=METAL, col=0xc9ccd2, name="wheel.nut", caps=(False, True), bseg=1).move(x + .008, c[1], c[2]))
	cap = lathe([(x + .022, 0), (x + .0215, .012), (x + .019, .022), (x + .013, .0285), (x - .004, .030)], 30, "x", kind=SATIN, col=0x111215, angle=50, name="wheel.cap")
	out.append(flipped(cap, cap.N[:, 0].mean() > 0))
	ring = lathe([(x + .0222, .0105), (x + .0225, .0125), (x + .0203, .0195), (x + .0193, .0215)], 30, "x", kind=GLOSS, col=accent, name="wheel.cap")
	out.append(flipped(ring, ring.N[:, 0].mean() > 0))
	a = math.pi / 8
	out.append(tube([(h - .044, math.sin(a) * (rr - .019), math.cos(a) * (rr - .019)), (h - .026, math.sin(a) * (rr - .032), math.cos(a) * (rr - .032))], .0033, 8, kind=METAL, col=0x9a9da3, name="wheel.valve"))
	return out


def wheel(m, c, R, W, front, i, caliper_col=0xd8322b, rim_col=0x24262b, accent=0xd8322b):
	sx = 1 if c[0] > 0 else -1
	rr = R * RR
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	xd = h - .148
	rd = rr - (.046 if front else .056)
	whole = tyre(R, W, rr) + rim(W, rr, sx, rim_col, accent)
	for p in whole + wheels.disc(rd, xd):
		m.add(p.xf(turn, c), bone=SPIN0 + i, lod=p.lod | (1 if p in whole else 0))
	# the wheel of the lighter meshes
	lip = lathe([(h - .034, rr - .003), (h - .013, rr + .004), (h - .020, rr - .010), (h - .080, rr - .023), (-h + .02, rr - .012)], 28, "x", angle=42, kind=BRUSHED, col=0xaeb2b8, name="wheel.rim")
	k = lip.P[:, 0] < h - .03
	flipped(lip, (lip.N[k] * lip.P[k] * [0, 1, 1]).sum() < 0)
	nut = cyl(.026, .02, 10, .004, "x", kind=GLOSS, col=accent, name="wheel.cap", caps=(False, True), bseg=1).move(h - .040)
	for p in tyre(R, W, rr, 30, (), 0, False) + [face(W, rr, 8, rim_col, False), lip, nut]:
		m.add(p.xf(turn, c), bone=SPIN0 + i, lod=4, name=p.name + ".stand")
	up = []
	phi = 180 if front else 0
	up += wheels.caliper(rd, xd, phi if sx > 0 else 180 - phi, caliper_col)
	up.append(cyl(.058, .072, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(xd - .062))
	drum = lathe([(xd - .020, rr - .044), (xd - .030, rr - .040), (xd - .050, rr - .046), (xd - .060, rr - .070), (xd - .064, .06)], 30, "x", kind=SATIN, col=0x2b2d31, name="hub.drum")
	up.append(flipped(drum, drum.N[:, 0].mean() < 0))
	o = round_poly([(-.042, -.145), (.042, -.145), (.048, .02), (.028, .145), (-.028, .145), (-.048, .02)], .014, 3)
	up.append(prism(o, .042, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(-h + .012))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	wheels.arms(m, c, W, front, i, sx)

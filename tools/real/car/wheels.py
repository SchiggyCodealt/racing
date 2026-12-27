"""wheels.py: a racing wheel (slick tyre, forged rim, centre lock, drilled disc, caliper, upright) and its suspension.
Everything is laid out facing +x (a left wheel's outside) at the origin; wheel() turns it for the right side, so
the lettering reads on both. The tyre's side uses the atlas' lettering strip (atlas.SIDEWALL)."""
import math
import numpy as np
from lib import *
import atlas
from pieces import BLACK, CF

NUT = {1: 0xb3261e, -1: 0x1f4fae}


def tyre(R, W, rr, seg=72):
	h = W / 2
	sh = .034                      # the shoulder's radius
	side = R - rr
	# from the outer bead over the tread to the inner bead: (x, r, v of the lettering strip or -1)
	out = [(h - .036, rr - .004), (h - .020, rr + .002), (h - .010, rr + .012), (h - .003, rr + side * .28), (h, rr + side * .46), (h - .002, rr + side * .62), (h - .008, R - sh * .72)]
	arc = [(h - .010 - sh * (1 - math.cos(t)) - .001, R - .003 - sh + sh * math.sin(t)) for t in np.radians([28, 46, 64, 80])]
	tread = [(h - .060, R - .0006), (h * .45, R), (0, R + .0006)]
	half = out + arc + tread
	pr = half + [(-x, r) for x, r in half[:-1][::-1]]
	pr = np.array(pr)
	A = np.linspace(0, 2 * math.pi, seg + 1)
	k = len(pr)
	G = np.zeros((seg + 1, k, 3))
	G[..., 0] = pr[None, :, 0]
	G[..., 1] = pr[None, :, 1] * np.sin(A)[:, None]
	G[..., 2] = pr[None, :, 1] * np.cos(A)[:, None]
	u0, u1, v0, v1 = atlas.SIDEWALL
	r0, r1 = rr + .004, R - sh * .55
	v = v1 + (v0 - v1) * np.clip((pr[:, 1] - r0) / (r1 - r0), 0, 1)
	uv = np.zeros((seg + 1, k, 2))
	uv[..., 0] = u1 + (u0 - u1) * (np.arange(seg + 1) / seg)[:, None] # (the letters read clockwise seen from outside)
	uv[..., 1] = v[None]
	uv[:, k // 2 - 3:] = atlas.BLANK
	uv[:, 9:k // 2 + 1] = atlas.BLANK
	# the tread as its own sheet, so the strip's edge stays sharp
	a = sheet(G[:, :10], uv=uv[:, :10], angle=80, kind=TYRE, col=0x141415, name="wheel.tyre")
	uvb = np.tile(np.array(atlas.BLANK, float), (seg + 1, k - 9, 1))
	b = sheet(G[:, 9:], uv=uvb, angle=80, kind=TYRE, col=0x141415, name="wheel.tyre")
	for q in (a, b):
		rad = q.P * [1, 1, 1] - np.c_[np.zeros(len(q.P)), norm(q.P * [0, 1, 1])[:, 1:] * (R - .06)]
		if (q.N * rad).sum() < 0:
			q.flip()
	# (the two share their seam's normals)
	return [a, b]


def rim(W, rr, spokes=6, col=0xb9bdc4, seg=60, side=1, spread=.155):
	h = W / 2
	out = []
	# the barrel: outer flange, the drop inside, the inner flange
	pr = [(h - .034, rr - .003), (h - .024, rr + .004), (h - .016, rr + .003), (h - .015, rr - .004), (h - .022, rr - .0085), (h - .040, rr - .012), (h - .060, rr - .020), (h - .085, rr - .024), (-h + .06, rr - .026), (-h + .03, rr - .014), (-h + .018, rr - .004), (-h + .018, rr + .003)]
	b = lathe(pr, seg, "x", angle=42, kind=BRUSHED, col=col, name="wheel.rim")
	k = b.P[:, 0] < h - .03
	if (b.N[k] * b.P[k] * [0, 1, 1]).sum() > 0:
		b.flip()
	out.append(b)
	# the outside of the barrel (seen from behind)
	bo = lathe([(-h + .018, rr + .003), (-h + .03, rr - .006), (-h + .06, rr - .020), (h - .085, rr - .018), (h - .05, rr - .008)], 40, "x", kind=SATIN, col=0x2a2b2e, name="wheel.barrel")
	if (bo.N * bo.P * [0, 1, 1]).sum() < 0:
		bo.flip()
	out.append(bo)
	# spokes: pairs that leave the hub together and spread out to the rim
	r = np.array([.040, .062, .090, .125, .165, .205, rr - .024, rr - .009])
	t = (r - r[0]) / (r[-1] - r[0])
	xf = h - .030 - .030 * (1 - t) ** 2.2 - .004 * np.sin(t * math.pi)  # the face: dished towards the hub
	wd = np.interp(t, [0, .2, .55, .85, 1], [.0150, .0120, .0088, .0098, .0165])
	dp = np.interp(t, [0, .3, .8, 1], [.030, .036, .032, .022])
	for i in range(spokes):
		for sg in (1, -1):
			a = i / spokes * 2 * math.pi + sg * (spread * t ** .85 + .012)
			rows = []
			for j in range(len(r)):
				w, d, x = wd[j], dp[j], xf[j]
				e = np.array([0, math.sin(a[j]), math.cos(a[j])])   # out
				f = np.array([0, math.cos(a[j]), -math.sin(a[j])])  # across
				c = e * r[j]
				sec = [(x - .0035, -w), (x, -w + .0035), (x, w - .0035), (x - .0035, w), (x - d * .8, w * .80), (x - d, w * .5), (x - d, -w * .5), (x - d * .8, -w * .80)]
				rows.append([c + f * q + np.array([p, 0, 0]) for p, q in sec])
			G = np.array(rows)
			p = sheet(G, closed_v=True, angle=38, kind=BRUSHED, col=col, name="wheel.spoke")
			mid = G.mean(1)
			near = mid[np.argmin(np.linalg.norm(p.P[:, None] - mid[None], axis=2), 1)]
			if ((p.P - near) * p.N).sum() < 0:
				p.flip()
			out.append(p)
	# the hub: a shell with pockets, the centre lock
	hb = lathe([(h - .040, .0), (h - .040, .038), (h - .042, .052), (h - .050, .064), (h - .075, .072), (h - .115, .076)], 36, "x", kind=BRUSHED, col=col, name="wheel.hub")
	if hb.N[:, 0].mean() < 0:
		hb.flip()
	out.append(hb)
	n = 12
	o = []
	for i in range(n):
		for da, q in ((-.30, .0300), (-.17, .0345), (.17, .0345), (.30, .0300)):
			a = (i + da * 1.35) / n * 2 * math.pi
			o.append((q * math.cos(a), q * math.sin(a)))
	nut = prism(np.array(o), .024, .0022, 1, holes=[ellipse(.0175, .0175, 20)], seg=2, axis="x", kind=GLOSS, col=NUT[side], name="wheel.nut") if False else \
		prism(np.array(o), .024, .0022, holes=[ellipse(.0175, .0175, 20)], seg=1, axis="x", kind=METAL, col=NUT[side], name="wheel.nut")
	out.append(nut.move(h - .030))
	out.append(cyl(.036, .006, 28, .0015, "x", kind=METAL, col=0xd5d8dd, name="wheel.nut").move(h - .0415))
	pin = lathe([(h - .016, 0), (h - .016, .007), (h - .019, .010), (h - .030, .0105)], 16, "x", kind=METAL, col=0xd5d8dd, name="wheel.pin")
	if pin.N[:, 0].mean() < 0:
		pin.flip()
	out.append(pin)
	out.append(lathe([(h - .0275, .0175), (h - .0275, .010)], 20, "x", kind=MATTE, col=BLACK, name="wheel.pin"))
	if out[-1].N[:, 0].mean() < 0:
		out[-1].flip()
	# the valve
	a = math.pi / spokes
	out.append(tube([(h - .040, math.sin(a) * (rr - .018), math.cos(a) * (rr - .018)), (h - .022, math.sin(a) * (rr - .034), math.cos(a) * (rr - .034))], .0035, 8, kind=METAL, col=0x9a9da3, name="wheel.valve"))
	return out


def disc(r, x, holes=40, seg=56):
	"""A ventilated, drilled disc on its bell (it spins)."""
	th = .032
	hs = []
	for ring, rad in enumerate((.70, .81, .92)):
		n = holes // 2
		for i in range(n):
			a = (i + ring / 3) / n * 2 * math.pi + rad * .8
			hs.append(ellipse(.0042, .0042, 6) + np.array([math.cos(a), math.sin(a)]) * r * rad)
	v, f = tri2d(ellipse(r, r, seg), [ellipse(r * .60, r * .60, 36)[::-1]] + [q[::-1] for q in hs])
	P = np.c_[np.full(len(v), x + th / 2), v[:, 1], v[:, 0]]
	face = Part(P, f[:, ::-1], N=np.tile([1.0, 0, 0], (len(P), 1)), kind=DISC, col=0x8c8d90, name="wheel.disc")
	n = np.cross(P[face.T[:, 1]] - P[face.T[:, 0]], P[face.T[:, 2]] - P[face.T[:, 0]])
	face.T[n[:, 0] < 0] = face.T[n[:, 0] < 0][:, ::-1]
	out = [face]
	dark = lathe([(x + th / 2 - .004, r * .985), (x + th / 2 - .004, r * .6)], 28, "x", kind=MATTE, col=0x0b0b0c, name="wheel.disc")
	if dark.N[:, 0].mean() < 0:
		dark.flip()
	out.append(dark)
	rim_ = lathe([(x + th / 2, r), (x + .006, r), (x + .006, r - .012), (x - .006, r - .012), (x - .006, r), (x - th / 2, r), (x - th / 2, r * .6)], 40, "x", kind=DISC, col=0x6d6e72, name="wheel.disc")
	if (rim_.N * rim_.P * [0, 1, 1]).sum() < 0:
		rim_.flip()
	out.append(rim_)
	bell = lathe([(x + th / 2 + .012, .040), (x + th / 2 + .012, r * .50), (x + th / 2 + .006, r * .56), (x + th / 2 + .001, r * .60)], 36, "x", kind=SATIN, col=0x33353a, name="wheel.bell")
	if bell.N[:, 0].mean() < 0:
		bell.flip()
	out.append(bell)
	for i in range(10):
		a = i / 10 * 2 * math.pi
		out.append(cyl(.0052, .006, 8, .001, "x", kind=METAL, col=0xb4b7bd, name="wheel.bobbin", bseg=1, caps=(False, True)).move(x + th / 2 + .006, math.sin(a) * r * .58, math.cos(a) * r * .58))
	return out


def caliper(r, x, phi, col, span=31):
	"""A six-piston caliper round the disc's edge at angle phi (degrees from straight ahead over the top)."""
	a = np.radians(np.linspace(-span, span, 9))
	ro, ri = r + .024, r * .62
	o = np.concatenate([np.stack([np.cos(a), np.sin(a)], 1) * ro, np.stack([np.cos(a[::-1]), np.sin(a[::-1])], 1) * ri])
	o = round_poly(o, [.012] + [0] * 7 + [.012, .012] + [0] * 7 + [.012], 3)
	out = []
	for s in (1, -1):
		q = prism(o, .026, .005, seg=2, kind=GLOSS, col=col, name="wheel.caliper").move(0, 0, s * .033)
		out.append(q)
	win = []
	for i in (-1, 0, 1): # bridges over the disc's edge
		b = rbox(.012, .030, .062, .003, 1, kind=GLOSS, col=col, name="wheel.caliper").move(ro - .010, 0, 0).rot("z", i * math.radians(span * .72))
		out.append(b)
	for i in (-1, 0, 1):
		c = cyl(.0165, .004, 18, .0012, "z", kind=GLOSS, col=col, name="wheel.piston", bseg=1).move(r * .82, 0, .047).rot("z", i * math.radians(span * .60))
		out.append(c)
		out.append(cyl(.0095, .0015, 14, 0, "z", kind=METAL, col=0x8d9096, name="wheel.piston", caps=(False, True)).move(r * .82, 0, .0497).rot("z", i * math.radians(span * .60)))
	p = math.radians(phi)
	# (a, b) of the outline -> along the radius d and across it, z of the prism -> x of the wheel
	d = np.array([0, math.sin(p), math.cos(p)])
	M = np.stack([d, np.cross([1.0, 0, 0], d), [1.0, 0, 0]], 1)
	for q in out:
		q.xf(M, (x, 0, 0))
	return out


def wheel(m, c, R, W, front, i, caliper_col=0xd8322b, rim_col=0xc3c7cf, spokes=6):
	"""The whole wheel i (0..3: front left, front right, rear left, rear right) with its centre c (wheels.* spin, hub.* steer)."""
	sx = 1 if c[0] > 0 else -1
	rr = R * .68
	h = W / 2
	turn = np.diag([sx, 1.0, sx]) # (a half turn about y for the right side)
	xd = h - .150
	for p in tyre(R, W, rr) + rim(W, rr, spokes, rim_col, side=sx) + disc(rr - (.052 if front else .066), xd):
		m.add(p.xf(turn, c), bone=SPIN0 + i)
	up = []
	# (behind the axle in front, ahead of it at the back: where the wheel opening leaves it to be seen; the angle runs the other way on the turned side)
	phi = 180 if front else 0
	up += caliper(rr - (.052 if front else .066), xd, phi if sx > 0 else 180 - phi, caliper_col)
	# the upright, its duct drum, the hub's snout
	up.append(cyl(.062, .075, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(xd - .065))
	drum = lathe([(xd - .020, rr - .050), (xd - .030, rr - .046), (xd - .055, rr - .050), (xd - .066, rr - .075), (xd - .070, .06)], 30, "x", kind=CARBON, col=CF, name="hub.drum")
	if drum.N[:, 0].mean() > 0:
		drum.flip()
	up.append(drum)
	o = round_poly([(-.045, -.150), (.045, -.150), (.050, .02), (.030, .150), (-.030, .150), (-.050, .02)], .014, 3)
	up.append(prism(o, .045, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(-h + .012))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	arms(m, c, W, front, i, sx)


def arms(m, c, W, front, i, sx):
	"""Two wishbones, a push rod, a track rod, and at the back a drive shaft: blended between the body and the upright."""
	xo = abs(c[0]) - W / 2 - .004
	xi = .345 if front else .335
	up = UPRIGHT0 + i
	seg = 10
	def leg(a, b, r, flat=.55, kind=CARBON, col=0x101113, n=5):
		P = np.array(a) + (np.array(b) - np.array(a)) * np.linspace(0, 1, n)[:, None]
		q = tube(P, r, seg, kind=kind, col=col, name="arm", up=(0, 0, 1), flat=1.0)
		k = np.minimum(np.arange(len(q.P)), len(q.P) - 1)
		# flat sections: thinner in height than along the car
		d = norm(np.array(b) - np.array(a))
		off = q.P - (np.array(a) + ((q.P - np.array(a)) @ d)[:, None] * d)
		q.P = q.P - off * [0, 1 - flat, 0]
		q.shade(60)
		q.bone = BODY
		q.blend(up, a, b)
		m.add(q)
	z = c[2]
	for dy, dy2, zs, r in ((.128, .118, (-.20, .16), .0125), (-.135, -.128, (-.24, .20), .0145)):
		o = (sx * xo, c[1] + dy, z)
		for dz in zs:
			leg((sx * xi, c[1] + dy2 - (.02 if dy > 0 else -.03), z + dz), o, r)
		m.add(uvball(o, .017, up))
	leg((sx * (xi + .005), c[1] + .055, z + .035), (sx * (xo - .03), c[1] - .115, z + .012), .0095, 1.0, METAL, 0x5b5e64)
	if front:
		leg((sx * xi, c[1] + .02, z + .125), (sx * xo, c[1] + .015, z + .105), .0085, 1.0, METAL, 0x5b5e64)
	else:
		leg((sx * .27, c[1] - .01, z), (sx * xo, c[1], z), .021, 1.0, METAL, 0x34363b)
		for x, b in ((.36, BODY), (xo - .02, up)):
			t = lathe([(-.045, .024), (-.03, .040), (-.018, .033), (-.006, .043), (.006, .035), (.018, .045), (.035, .046), (.040, .02)][::-1], 18, "x", kind=MATTE, col=0x0c0c0d, name="arm.boot")
			if (t.N * t.P * [0, 1, 1]).sum() < 0:
				t.flip()
			m.add(t.xf(np.diag([sx * (1 if b == BODY else -1) * -1.0, 1, 1]), (sx * x, c[1] - .005, z)), bone=b)


def uvball(p, r, bone):
	n = 6
	t = np.linspace(-math.pi / 2, math.pi / 2, n + 1)
	q = lathe([(r * math.sin(a), r * math.cos(a)) for a in t[::-1]], 10, "y", angle=80, kind=METAL, col=0x3b3d42, name="arm.ball", bone=bone)
	return q.move(*p)

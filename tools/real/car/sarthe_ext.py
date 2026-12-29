"""sarthe_ext.py: the outside of the Sarthe: skins and windows, lamps, splitter, floor, the radiators in their channels, tail and
diffuser, the wing on swan necks, roof intake and shark fin, mirrors, number panels, small things; its wheels."""
import math
import numpy as np
from lib import *
import atlas
import cabin
import surf
import wheels
import sarthe_body as sb
from aero import *
from pieces import *

SIDES = (1, -1)


def _sill(P):
	"""Above this line the paint starts: the flanks' foot and the chin are bare carbon."""
	z = P[:, 2]
	f = np.interp(z, [-1.3, -1.15, -.9, .55, .75, 1.0], [.10, .262, .275, .255, .235, .10])
	return np.maximum(f, np.interp(z, [2.05, 2.2, 2.75], [.10, .238, .214])) - P[:, 1]


def exterior(m, s, c, k):
	_skins(m, s, c, k)
	_glass(m, s, c, k)
	_front(m, s, k)
	_floor(m, s)
	_channel(m, s, k)
	_tail(m, s)
	_rear_wing(m, s)
	_roof(m, s, c)
	_mirrors(m, s)
	_numbers(m, s)
	_small(m, s, c, k)


def far_skins(sk, k, kw):
	"""The body and the cabin for the coarse levels (bake.py coarse)."""
	s, c = sk
	out = surf.trim(c, holes=[k.screen] + k.side, kind=PAINT, name="body.far", **kw)
	for p in surf.trim(s, holes=k.holes(), kind=PAINT, name="body.far", **kw):
		for q in two_kinds(p, lambda P: _sill(P) + .020, ACCENT, 0xffffff, "body.far"):
			out += [w for w in two_kinds(q, _sill, CARBON, CF, "body.far") if len(w.T)]
	return out


def _skins(m, s, c, k):
	for p in sb.panels(s, k):
		for q in two_kinds(p, lambda P: _sill(P) + .020, ACCENT, 0xffffff, "body.line"):
			for w in two_kinds(q, _sill, CARBON, CF, "body.lower"):
				m.add(w)
	for p in sb.cab_panels(c, k):
		# (its foot and its end lie under the body: not needed)
		m.add(p)
	kw = dict(flange=None, tol=.003, hmin=.05, hmax=.16, edge_hmax=.10, edge_tol=.0015)
	big = sb.both(lambda x: sb.front_arch(s, x, .012)) + sb.both(lambda x: sb.rear_arch(s, x, .012)) + [sb.cab_hole(s, .02)]
	op = k.louvre + k.lamp + k.duct + [k.nose] + k.scoop
	for p in surf.trim(s, holes=k.holes(), offset=-.013, kind=MATTE, col=0x101114, name="shell.under", **kw):
		m.add(p.flip())
	for p in surf.trim(s, holes=big + op, offset=-.045, kind=MATTE, col=BLACK, name="shell.inner", **kw):
		m.add(p)
	ce = lambda z: np.interp(-z, [-q[0] for q in sb.CAB], c.u)
	reg = np.array([(ce(-.74), a) for a in np.linspace(.02, c.V - .02, 40)] + [(ce(-2.38), a) for a in np.linspace(c.V - .02, .02, 40)])
	for p in surf.trim(c, only=reg, offset=-.014, kind=MATTE, col=BLACK, name="shell.inner", **kw):
		m.add(p)
	for sx in SIDES:
		m.add(louvres(s, sx, *k.lv_f, 8, lift=.005, depth=.034, m=5, name="body.louvre", kind=CARBON, col=CF))
		m.add(louvres(s, sx, *k.lv_r, 8, lift=.005, depth=.034, m=5, name="body.louvre", kind=CARBON, col=CF))
	for i, sx in enumerate(SIDES): # the scoops on the pods: a dark throat running back and in, two vanes
		m.add(bucket(s, k.scoop[i], .085, back=(0, -.80, -.60), cone=.90, kind=CARBON, col=0x0c0d0f, name="pod.scoop"))
		for f in (.33, .66):
			x = .665 + .165 * f
			uv = s.top([(sx * (x + 0.0), z - .55 * (x - .7475)) for z in np.linspace(.385, .075, 9)])
			P = s.ev(uv)
			m.add(strip(P - [0, .004, 0], P - [0, .062, 0], .004, kind=CARBON, col=CF, name="pod.scoopvane"))


def _glass(m, s, c, k):
	cabin.window(m, c, k.screen, band=.024)
	for uv in k.side:
		cabin.window(m, c, uv, band=.022, name="window.side")
	# a sun strip along the screen's upper edge
	top = c.top([(x, -.062 + .045 * (x / .3) ** 2) for x in np.linspace(.29, -.29, 25)])
	low = c.top([(x, .045 + .045 * (x / .3) ** 2) for x in np.linspace(-.33, .33, 25)])
	st = np.concatenate([top, low]) if len(top) and len(low) else None
	for p in surf.trim(c, only=st, holes=[], offset=-.0005, flange=None, tol=.001, hmin=.02, hmax=.09, edge_tol=.0005, edge_hmax=.05, kind=SATIN, col=0x08080a, name="window.strip"):
		m.add(p)
	cabin.wiper(m, c, (.13, .985), (.355, .545), blade=.40)


def _front(m, s, k):
	for i, sx in enumerate(SIDES):
		m.add(bucket(s, k.lamp[i], .15, back=(sx * -.05, -.05, -1.0), cone=.88, kind=SATIN, col=0x0c0d0f, name="lamp.housing"))
		d = norm(np.array([sx * .10, -.02, 1.0]))
		hit = lambda x, y: s.ev(s.front([(sx * x, y)]))[0]
		for x, y in ((.775, .405), (.785, .520)): # two projectors one over the other, each on its shelf
			p = hit(x, y)
			m.add(projector((sx * x, y, p[2] - .055), d, .040, name="lamp.unit"))
			sh = lay(rrect(.20, .10, .03, 4), .005, .0015, kind=CARBON, col=CF, name="lamp.shelf")
			m.add(sh.move(sx * x, y - .056, p[2] - .075))
		# the light blade: up the outer edge and over, just under the cover
		path = spline([(.690, .352), (.80, .343), (.910, .340), (.948, .368), (.940, .46), (.920, .545), (.855, .604)], 44)
		uv = s.front(sb.densify(path * [sx, 1], .016, False))
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P - N * .015, .0060, 8, kind=HEAD, col=0xffffff, name="lamp.drl", up=(0, 0, 1)))
		m.add(tube(P - N * .022, .0095, 8, kind=SATIN, col=0x1a1b1e, name="lamp.drlback", up=(0, 0, 1)))
		m.add(lens(s, k.lamp[i], name="lamp.lens"))
		m.add(bucket(s, k.duct[i], .10, back=(0, .05, -1.0), cone=.78, kind=CARBON, col=0x0e0f11, name="front.duct"))
		m.add(canard(s, sx, (2.36, .235), (2.02, .345), .046, name="front.canard"))
		m.add(canard(s, sx, (2.29, .370), (2.02, .490), .040, name="front.canard"))
	m.add(bucket(s, k.nose, .16, back=(0, .10, -1.0), cone=.93, kind=MATTE, col=0x0b0b0d, name="front.inlet"))
	for x in (-.30, -.15, 0, .15, .30):
		m.add(plate(round_poly([(2.655, .180), (2.660, .245), (2.53, .245), (2.53, .180)], .004, 2), .005, kind=CARBON, col=CF, name="front.vane").move(x))


def splitter_outline():
	h = [(0, 2.752), (.30, 2.745), (.60, 2.690), (.86, 2.575), (1.005, 2.42), (1.052, 2.25), (1.055, 2.08)]
	f = spline(h, 28)
	o = np.concatenate([[(-x, z) for x, z in f[::-1]], f[1:]])
	back = [(1.045, 2.045), (.70, 2.03), (.655, 1.99), (.62, 1.15), (.62, .95)]
	return np.concatenate([o, back, [(-x, z) for x, z in back[::-1]]])


def _floor(m, s):
	m.add(lay(splitter_outline(), .020, .006, 3, kind=CARBON, col=CF, name="floor.splitter").move(0, .105))
	for sx in SIDES:
		o = [(2.46, .113), (2.36, .205), (2.06, .205), (2.045, .113)]
		m.add(plate(round_poly(o, [.004, .025, .025, .004], 3), .005, kind=ACCENT, name="floor.fence").rot("y", sx * .10, (0, 0, 2.25)).move(sx * 1.035))
		for x, z in ((.22, 2.712), (.60, 2.655)):
			top = s.ev(s.front([(sx * x, .235)]))[0]
			m.add(tie((sx * x, .113, z), top, .0035, name="floor.stay"))
	h = [(.62, 1.12), (.90, 1.10), (1.03, 1.02), (1.045, .90), (1.03, .0), (1.045, -.82), (1.01, -1.02), (.68, -1.06), (.64, -1.12), (.62, -1.95)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])[::-1]
	m.add(lay(round_poly(o, [0, .05, .06, .04, 0, .04, .06, .05, .03, 0] + [0, .03, .05, .06, .04, 0, .04, .06, .05, 0], 4), .018, .005, 2, kind=CARBON, col=CF, name="floor.main").move(0, .105))
	m.add(lay(np.array([(.30, 1.9), (-.30, 1.9), (-.30, -1.9), (.30, -1.9)]), .014, 0, kind=MATTE, col=0x6b5a3e, name="floor.plank").move(0, .088))
	for sx in SIDES:
		z = np.linspace(.94, -.94, 34)
		x = np.interp(-z, [-1.02, -.90, 0, .82, .98], [1.03, 1.045, 1.03, 1.045, 1.015])
		a = np.stack([sx * (x - .012), np.full(34, .110), z], 1)
		w = np.sin(np.linspace(0, math.pi, 34)) ** .4
		b = a + np.stack([sx * .016 * w, .036 * w + .001, np.zeros(34)], 1)
		m.add(strip(a, b, .004, kind=CARBON, col=CF, name="floor.edge"))
		# the sill closes the skin's lower edge to the floor
		zz = np.linspace(.92, -.96, 26)
		uv = np.stack([np.interp(-zz, -np.array(sb.Z0), s.u), np.full(26, 0.0 if sx > 0 else s.V)], 1)
		P = s.ev(uv)
		G = np.stack([P + [0, .012, 0] - np.array([sx * .012, 0, 0]), P * [1, 0, 1] + [-sx * .012, .110, 0]], 0)
		q = sheet(G, angle=70, kind=CARBON, col=CF, name="floor.sill")
		if q.N[:, 0].mean() * sx < 0:
			q.flip()
		m.add(q)
	# the diffuser: a deep ramp behind the rear axle, strakes, side plates
	n = 12
	t = np.linspace(0, 1, n)
	z = -1.90 - .82 * t
	y = .097 + .275 * t ** 1.4
	w = np.interp(t, [0, .25, .5, 1], [.62, .62, .82, .98])
	G = np.stack([np.stack([q * w, y, z], 1) for q in np.linspace(-1, 1, 11)], 1)
	m.add(outward(loft(np.concatenate([G + [0, .008, 0], G[:, ::-1]], 1), True, 40, kind=CARBON, col=CF, name="diffuser.main")))
	m.add(tube(np.stack([np.linspace(.98, -.98, 9), np.full(9, y[-1] + .006), np.full(9, z[-1])], 1), .0065, 8, kind=CARBON, col=CF, name="diffuser.lip"))
	for x in (.14, .40, .62, .80):
		q = z <= (-1.92 if x < .62 else -2.30)
		zz, yy = z[q], y[q]
		low = np.interp(zz, [-2.72, -2.3, -1.9], [.215, .130, .088])
		o = np.concatenate([np.stack([zz, yy + .003], 1), np.stack([zz, low], 1)[::-1] + [(-.014, 0)]])
		for sx in SIDES:
			m.add(plate(o, .006, .001, kind=SATIN, col=0x0d0e10, name="diffuser.strake").rot("y", -sx * x * .14, (0, 0, -1.9)).move(sx * x))
	for sx in SIDES:
		q = z <= -2.24
		zz, yy = z[q], y[q]
		o = np.concatenate([[(zz[0] + .01, .118)], np.stack([zz, yy + .014], 1), [(-2.735, .20), (-2.60, .125)]])
		m.add(plate(round_poly(o, .004, 2), .008, .0015, kind=SATIN, col=0x0d0e10, name="diffuser.end").move(sx * .975))


def _inner(s, P, sx, x):
	"""Where a wheel house's wall ends inside: at the wing's inner wall, or at x below the channel."""
	Q = P.copy()
	for i, p in enumerate(P):
		uv = s.ray((sx * .30, p[1], p[2]), (sx, 0, 0))
		hit = s.ev(uv)[0] * sx if uv is not None else 0.0
		Q[i, 0] = sx * (max(x, hit + .016) if hit < abs(p[0]) - .05 else x)
	return Q


def _channel(m, s, k):
	# the tub: a dark body from the nose to the gearbox
	st = [(2.46, .25, .150, .25, .05), (2.10, .31, .145, .32, .06), (1.60, .325, .13, .385, .07), (1.12, .39, .115, .455, .08), (.70, .46, .115, .52, .08), (.40, .495, .115, .54, .07), (-.80, .495, .115, .54, .07), (-1.2, .42, .13, .52, .08), (-2.05, .34, .16, .49, .08), (-2.50, .27, .24, .46, .08)]
	G = np.stack([np.c_[round_poly([(w, y0), (w * .97, y1), (-w * .97, y1), (-w, y0)], r, 5), np.full(24, z)] for z, w, y0, y1, r in st], 0)
	tub = sheet(G, closed_v=True, angle=50, kind=CARBON, col=0x121316, name="chassis.tub")
	if (tub.N * (tub.P - [0, .32, 0]) * [1, 1, 0]).sum() < 0:
		tub.flip()
	q = tub.P[tub.T]
	tub.T = tub.T[~((q[:, :, 2] < 1.13).all(1) & (q[:, :, 2] > -.81).all(1) & (tub.N[tub.T].mean(1)[:, 1] > .5))] # (open under the cabin)
	m.add(tub)
	for sx in SIDES:
		F = rot("y", sx * -.22) @ rot("x", .16)
		o = np.array([(-.215, -.185), (.215, -.185), (.215, .165), (-.215, .185)])
		v, f = tri2d(o)
		core = Part(np.c_[v, np.zeros(len(v))], f, uv=v * [40, 40], angle=40, kind=GRILLE, col=0x4a4d52, name="pod.radiator")
		fr = prism(round_poly(o * 1.06, .02, 4), .03, .004, holes=[round_poly(o * .97, .012, 3)], kind=SATIN, col=0x1c1d20, name="pod.frame")
		blk = prism(o * 1.0, .002, 0, kind=MATTE, col=BLACK, name="pod.back").move(0, 0, -.012)
		for q in (core, fr, blk):
			m.add(q.xf(F, (sx * .735, .312, .50)))
		for (x, z0, z1, h, b) in ((.80, 1.12, .76, .32, .12), (.91, 1.03, .70, .24, .09), (.70, 1.14, .80, .36, .10)):
			z = np.linspace(z0, z1, 12)
			t = np.linspace(0, 1, 12)
			xx = x + b * t ** 1.6
			lo = np.stack([sx * xx, np.full(12, .110), z], 1)
			hi = np.stack([sx * (xx - .035 * t), .110 + h * (.62 + .38 * np.sin(t * math.pi * .75)), z - .05 * (1 - t)], 1)
			m.add(strip(lo, hi, .0045, kind=CARBON if x != .80 else ACCENT, col=CF if x != .80 else 0xffffff, name="pod.vane"))
		for arch, arch_y, a0, a1, r, ry, ix, nm in ((sb.FRONT, .36, -20, 88, .433, .362, .575, "well.front"), (sb.REAR, .37, 20, 178, .443, .365, .60, "well.rear")):
			uv = s.side(sb.arc(arch, r, a0, a1, 20, ry), sx)
			P = s.ev(uv) - s.nor(uv) * .012
			q = sheet(np.stack([P, _inner(s, P, sx, ix)], 0), angle=60, kind=MATTE, col=0x0f1012, name=nm)
			if ((np.array([0, arch[1], arch[0]]) - q.P) * q.N * [0, 1, 1]).sum() < 0:
				q.flip()
			m.add(q)


def _tail(m, s):
	"""The cut-off tail: a carbon panel inside the skin's edge, light blades on the wings' ends, the mesh, one round exhaust, the crash box."""
	z0 = -2.572
	uv = np.stack([np.full(130, s.U), np.linspace(s.V * .06, s.V * .94, 130)], 1)
	e = s.ev(uv)[:, :2]
	e = e[e[:, 1] > .43]
	c = resample(e, 96)
	t = norm(np.gradient(c, axis=0))
	n = np.stack([t[:, 1], -t[:, 0]], 1)
	c = c + n * (.0125 if (n * (c - [0, .55])).sum() < 0 else -.0125)
	low = [(-.64, .435), (-.58, .385), (.58, .385), (.64, .435)]
	o = np.concatenate([c, low]) if c[0, 0] > 0 else np.concatenate([c[::-1], low])
	mesh_o = round_poly([(-.44, .400), (.44, .400), (.47, .530), (-.47, .530)], .02, 4)
	pod = lambda sx: round_poly([(sx * .655, .465), (sx * .985, .465), (sx * .995, .560), (sx * .655, .560)][::sx], .02, 4)
	m.add(prism(o, .010, .002, holes=[mesh_o, pod(1), pod(-1)], kind=SATIN, col=0x121316, name="tail.panel").move(0, 0, z0))
	for q in (mesh_o, pod(1), pod(-1)):
		m.add(mesh_panel(q, 0, .017, kind=GRILLE, col=0x2a2b2f, name="tail.mesh").flip().move(0, 0, z0 + .004))
	m.add(prism(o * [.985, .985] + [0, .008], .002, 0, kind=MATTE, col=BLACK, name="tail.dark").move(0, 0, z0 + .10))
	# light blades: up the outer edge of each wing's end and in over its top; three brake bars inside
	for sx in SIDES:
		p = spline([(sx * .700, .590, 0), (sx * .860, .588, 0), (sx * .962, .592, 0), (sx * .990, .628, 0), (sx * .982, .690, 0), (sx * .940, .742, 0), (sx * .850, .772, 0), (sx * .745, .762, 0)], 30) + [0, 0, z0 - .012]
		m.add(tube(p, .0150, 8, kind=TAIL, col=0x500404, name="tail.blade", up=(0, 0, 1)))
		m.add(tube(p + [0, 0, .010], .0205, 8, kind=GLOSS, col=0x0a0a0c, name="tail.bladeback", up=(0, 0, 1)))
		m.add(rbox(.215, .115, .008, .006, 1, kind=GLOSS, col=0x0a0a0c, name="tail.pocket").move(sx * .822, .676, z0 - .0045))
		for j in range(3): # (deep bars and a thick blade: they last into the light model)
			w = (.150, .185, .185)[j]
			m.add(led(w, .023, .036, name="tail.block").move(sx * (.825 - (.185 - w) / 2 * 0), .640 + j * .036, z0 + .002))
	# the exhaust: one wide pipe on the middle line
	p = lathe([(-.050, .055), (-.053, .0575), (-.050, .061), (.0, .061), (.20, .061)][::-1], 44, "z", kind=METAL, col=0x9b938a)
	i = lathe([(-.050, .055), (.0, .054), (.22, .054)], 44, "z", kind=METAL, col=0x35302c)
	for q in (p, i):
		rad = (q.N * q.P * [1, 1, 0]).sum(1).mean()
		if (rad < 0) == (q is p):
			q.flip()
		C = np.tile(q.col, (len(q.P), 1))
		f = np.clip((.06 - q.P[:, 2]) / .11, 0, 1)[:, None]
		q.C = C * (1 - f * .55) + f * .55 * lin(0x5b4a6b)
		m.add(q.set(name="exhaust.pipe").move(0, .466, z0 - .013))
	m.add(cyl(.054, .004, 24, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(0, .466, z0 + .15))
	m.add(tube([(.074 * math.cos(a), .466 + .074 * math.sin(a), z0 - .006) for a in np.arange(32) / 32 * 2 * math.pi], .006, 6, closed=True, kind=METAL, col=0x7e8085, name="exhaust.ring"))
	# the crash box and the rain light
	st = [(-2.36, .085, .060), (-2.60, .075, .052), (-2.690, .066, .044), (-2.702, .056, .036)]
	G = np.stack([np.c_[rrect(2 * w, 2 * h, .02, 4) + [0, .300], np.full(20, z)] for z, w, h in st], 0)
	m.add(outward(loft(G, True, 50, kind=CARBON, col=CF, name="tail.crash")))
	m.add(prism(rrect(.112, .062, .014, 4), .003, .001, kind=GLOSS, col=0x0a0a0c, name="tail.rainback").move(0, .300, -2.7035))
	for i in range(5):
		for j in range(2):
			m.add(led(.0165, .020, .006, name="tail.rain").move(-.040 + i * .020, .288 + j * .024, -2.706))
	m.add(tow_loop((-.14, .31, -2.66), (0, -.15, -1), name="tail.tow"))


def _rear_wing(m, s):
	W = .985
	xs = np.array([-1, -.75, -.4, 0, .4, .75, 1]) * W
	m.add(element([(x, 1.040, -2.185, .345, .09, .115, .085) for x in xs], 20, kind=CARBON, col=CF, name="wing.main"))
	m.add(element([(x, 1.090, -2.512, .160, .50, .10, .07) for x in xs], 14, kind=CARBON, col=CF, name="wing.flap"))
	e = np.array([0, 1.090 + .160 * math.sin(.50), -2.512 - .160 * math.cos(.50)])
	m.add(rbox(2 * W, .016, .0035, .001, 1, kind=ACCENT, name="wing.gurney").rot("x", .50).move(0, e[1] + .010, e[2] + .003))
	o = round_poly([(-2.125, .905), (-2.095, 1.060), (-2.200, 1.170), (-2.690, 1.186), (-2.708, .900), (-2.590, .800), (-2.300, .800)], [.05, .05, .07, .03, .04, .07, .06], 6)
	slots = [round_poly([(-2.30 - i * .055, 1.150), (-2.30 - i * .055 - .030, 1.150), (-2.32 - i * .055 - .030, 1.112), (-2.32 - i * .055, 1.112)], .007, 3) for i in range(4)]
	for sx in SIDES:
		m.add(plate(o, .012, .003, 1, holes=slots, kind=ACCENT, name="wing.end").move(sx * (W + .006)))
		m.add(plate(offset_loop(o, -.004), .002, 0, holes=slots, kind=CARBON, col=CF, name="wing.endin").move(sx * (W - .001)))
		for z, y in ((-2.25, 1.045), (-2.43, 1.063), (-2.545, 1.110), (-2.625, 1.150)):
			m.add(bolt((sx * (W + .012), y, z), (sx, 0, 0), .012, .004, 10, name="wing.bolt"), lod=1)
		# a light strip on its trailing edge
		m.add(rbox(.010, .200, .008, .003, 1, kind=GLOSS, col=0x0a0a0c, name="wing.lampback").move(sx * (W + .006), 1.035, -2.703))
		for i in range(9):
			m.add(led(.008, .0165, .006, name="wing.lamp").move(sx * (W + .006), .951 + i * .021, -2.7075))
		# swan necks: from the deck over the leading edge down onto the wing's top
		yd = s.ev(s.top([(sx * .33, -1.95)]))[0, 1]
		p = round_poly([(-1.850, yd - .03), (-1.880, .940), (-1.990, 1.100), (-2.140, 1.140), (-2.400, 1.115), (-2.410, 1.080), (-2.210, 1.080), (-2.100, 1.025), (-2.055, .92), (-2.050, yd - .03)],
			[.0, .14, .10, .06, .012, .012, .05, .05, .06, 0], 6)
		m.add(plate(p, .013, .004, 2, kind=CARBON, col=CF, name="wing.neck").move(sx * .330))
		m.add(rbox(.040, .012, .255, .004, 2, kind=METAL, col=0x55585e, name="wing.foot").rot("x", .045).move(sx * .330, yd + .003, -1.95))
		for z in (-1.845, -2.055):
			for dx in (-.0125, .0125):
				m.add(bolt((sx * .330 + dx, yd + .011, z), UP, .009, .004, 8, name="wing.bolt"), lod=1)
		for z in (-2.25, -2.36):
			m.add(bolt((sx * (.330 + .0065), 1.100, z), (sx, 0, 0), .011, .003, 10, name="wing.bolt"), lod=1)


def _roof(m, s, c):
	"""The engine's intake on the roof and the shark fin behind it, down to the deck."""
	k = 40
	at = lambda z: c.ev(c.top([(0, z)]))[0, 1]
	st = [(-.400, .112, 1.018, 1.122), (-.46, .120, 1.010, 1.121), (-.58, .118, .985, 1.114), (-.74, .100, .96, 1.098), (-.92, .070, .93, 1.072), (-1.10, .040, .90, 1.036), (-1.28, .020, .86, 1.000)]
	zz = np.concatenate([np.linspace(-.400, -1.28, 22)])
	par = smooth_rows([q[0] for q in st], [q[1:] for q in st], zz)
	G = []
	for z, (w, y0, y1) in zip(zz, par):
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		e = 2 / 2.8
		x = w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e
		y = (y0 + y1) / 2 + (y1 - y0) / 2 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e
		x = x * np.where(np.sin(a) < 0, 1 + .30 * np.abs(np.sin(a)), 1 - .15 * np.abs(np.sin(a)))
		G.append(np.c_[x, y, np.full(k, z)])
	G = np.array(G)
	f = sheet(G, closed_v=True, angle=70, kind=PAINT, name="roof.scoop")
	out_of(f, lambda P: P * [0, 0, 1] + [0, 1.02, 0])
	m.add(f)
	r0 = G[0]
	cy = r0[:, 1].mean()
	inn = lambda q, z: np.c_[r0[:, 0] * q, cy + (r0[:, 1] - cy) * q, np.full(k, z)]
	z0 = st[0][0]
	lip = sheet(np.stack([inn(1.0, z0 - .003), inn(1.004, z0 + .003), inn(.98, z0 + .009), inn(.94, z0 + .009), inn(.91, z0 + .002), inn(.88, z0 - .05), inn(.80, z0 - .18)], 0), closed_v=True, angle=75, kind=ACCENT, name="roof.lip")
	if lip.N[lip.P[:, 2] > z0 + .006][:, 2].mean() < 0:
		lip.flip()
	m.add(lip)
	g = prism(inn(.81, 0)[:, :2], .003, 0, kind=GRILLE, col=0x26272b, name="roof.filter").move(0, 0, z0 - .17)
	g.UV = g.P[:, :2] / .014
	m.add(g)
	m.add(prism(np.array([(-.004, 1.022), (.004, 1.022), (.004, 1.116), (-.004, 1.116)]), .07, .002, kind=CARBON, col=CF, name="roof.blade").move(0, 0, z0 - .05))
	# the fin
	z = np.linspace(-.98, -2.42, 34)
	low = np.array([at(q) if q > -2.38 else at(-2.38) for q in z])
	body = np.array([s.ev(s.top([(0, q)]))[0, 1] for q in z])
	low = np.maximum(low, body) - .014
	hi = np.interp(z, [-2.42, -2.36, -2.1, -1.6, -1.2, -.98], [.985, 1.028, 1.062, 1.080, 1.074, 1.052])
	o = np.concatenate([np.stack([z, low], 1), np.stack([z, hi], 1)[::-1]])
	m.add(plate(o, .0075, .0022, 2, kind=PAINT, name="roof.fin"))
	# aerials, the roof's marker lights, a hook to lift the car by
	for x, zz_, h in ((.16, -.02 - .30, .10), (-.16, -.32, .055)):
		p = c.ev(c.top([(x, zz_)]))[0]
		m.add(cyl(.012, .012, 14, .003, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .003, p[2]))
		m.add(tube([p, p + [0, h, -h * .35]], [.0030, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))


def _mirrors(m, s):
	k = 32
	def ring(w, h, z, dy=0.0, e=2 / 3.4):
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		return np.c_[w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e, dy + h * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.full(k, z)]
	for sx in SIDES:
		c = np.array([sx * .745, .846, .890])
		rr = [ring(.006, .003, .085), ring(.040, .014, .076), ring(.066, .026, .052), ring(.080, .034, .020), ring(.0855, .0370, -.014), ring(.0860, .0373, -.040), ring(.0845, .0360, -.046), ring(.0810, .0330, -.044), ring(.0800, .0322, -.036)]
		sh = sheet(np.stack(rr, 0), closed_v=True, angle=70, kind=ACCENT, name="mirror.shell")
		if sh.N[:, 2][sh.P[:, 2] > .05].mean() < 0:
			sh.flip()
		gl = prism(ring(.0805, .0325, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").move(0, 0, -.037)
		tilt = rot("y", sx * .20) @ rot("x", -.03)
		for q in (sh, gl):
			m.add(q.xf(tilt, c))
		foot = s.ev(s.top([(sx * .775, .95)]))[0]
		a = np.linspace(0, 2 * math.pi, 10, endpoint=False)
		p = spline([foot - [0, .012, 0], foot * .5 + c * .5 - [0, .02, -.01], c - [0, .020, 0]], 9)
		G = [q + np.stack([np.cos(a) * .0055, np.zeros(10), np.sin(a) * r], 1) for q, r in zip(p, np.linspace(.040, .028, 9))]
		m.add(outward(loft(np.array(G), True, 60, kind=CARBON, col=CF, name="mirror.arm")))


def _numbers(m, s):
	"""A lit number panel on each flank: a white plate in a thin frame of light; three marker lights under it."""
	r = (atlas.EXTRA[0], atlas.EXTRA[0] + 270 / atlas.W, atlas.EXTRA[2], atlas.EXTRA[3])
	c, w, h = (-.20, .438), .245, .163
	for sx in SIDES:
		o = rrect(w, h, .018, 4) + c
		uv = s.side(sb.densify(o, .02), sx)
		for p in surf.trim(s, only=uv, offset=.0070, r=.001, flange=.009, tol=.0006, hmin=.02, hmax=.06, kind=GLOSS, col=0xf4f4f2, name="number.plate"):
			q = np.stack([(p.P[:, 2] - c[0]) / w * -sx + .5, .5 - (p.P[:, 1] - c[1]) / h], 1)
			q = np.clip(q, .004, .996)
			p.UV = np.stack([r[0] + (r[1] - r[0]) * q[:, 0], r[2] + (r[3] - r[2]) * q[:, 1]], 1)
			p.tex = True
			m.add(p)
		uv = s.side(sb.densify(rrect(w + .016, h + .016, .024, 3) + c, .04), sx)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .0082, .0046, 5, closed=True, kind=HEAD, col=0xffffff, name="number.light", up=(sx, 0, 0), angle=75))
		m.add(tube(P + N * .0022, .0088, 5, closed=True, kind=GLOSS, col=0x0a0a0c, name="number.frame", up=(sx, 0, 0)))


def _small(m, s, c, k):
	def at(x, z, q=s):
		uv = q.top([(x, z)])
		return q.ev(uv)[0], q.nor(uv)[0]
	def side_at(z, y, sx, q=s):
		uv = q.side([(z, y)], sx)
		return q.ev(uv)[0], q.nor(uv)[0]
	for sx in SIDES:
		for x, z in ((.17, 1.055), (.17, .985), (.42, 1.02), (.60, .90), (.60, .82), (.83, .84), (.83, .765), (.50, -.93), (.50, -.85), (.84, -.90), (.84, -.82), (.325, 1.45), (.325, 1.95), (.325, 2.40), (.40, -1.05)):
			p, n = at(sx * x, z)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		for z, y in ((-.82, .48), (-.82, .32), (-.915, .52), (-.915, .30)):
			p, n = side_at(z, y, sx)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		p, n = at(sx * .355, 1.03)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		p, n = side_at(-.865, .42, sx)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		p, n = side_at(-.475, .72, sx, c)
		m.add(latch(p, n, np.array([0, .3, 1.0]), .07, .024, name="small.handle"))
	for z in (-1.02, -1.13): # the fuel couplings on the left
		p, n = at(.50, z)
		m.add(filler(p, n, .036, name="small.filler"))
	p, n = at(-.50, -1.06)
	m.add(filler(p, n, .026, 0x7b1a1a, name="small.vent"))
	m.add(tow_loop((.44, .190, 2.60), (0, -.05, 1), name="small.tow"))
	m.add(cyl(.020, .02, 20, .004, "z", kind=METAL, col=0xc0392b, name="small.jack").move(-.36, .465, -2.582))
	m.add(cyl(.011, .004, 16, 0, "z", kind=MATTE, col=BLACK, name="small.jack").move(-.36, .465, -2.5935))


# =============================================================================
# the wheels
# =============================================================================

def wheel(m, c, R, W, front, i):
	"""A black ten-spoke rim under an aero ring with a lime line; a lime caliper."""
	sx = 1 if c[0] > 0 else -1
	rr = R * .68
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	xd = h - .135
	rd = rr - .055
	spin = wheels.tyre(R, W, rr, 60) + spoked(W, rr, 10, face=.032, dish=.034, twist=.16, nut=0xb3261e if sx > 0 else 0x1f4fae)
	spin += cover(W, rr, rr * .66, rr - .0125, col=0x0c0d0f, ring=(rr * .900, rr * .935, 0xffffff, ACCENT), dome=.010, x=.026, seg=48, rows=5)
	spin += wheels.disc(rd, xd, 30, 44)
	for p in spin:
		m.add(p.xf(turn, c), bone=SPIN0 + i)
	phi = 180 if front else 0
	up = wheels.caliper(rd, xd, phi if sx > 0 else 180 - phi, 0xb8e62a)
	up.append(cyl(.062, .075, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(xd - .065))
	drum = lathe([(xd - .020, rr - .050), (xd - .030, rr - .046), (xd - .055, rr - .050), (xd - .066, rr - .075), (xd - .070, .06)], 30, "x", kind=CARBON, col=CF, name="hub.drum")
	if drum.N[:, 0].mean() > 0:
		drum.flip()
	up.append(drum)
	o = round_poly([(-.045, -.150), (.045, -.150), (.050, .02), (.030, .150), (-.030, .150), (-.050, .02)], .014, 3)
	up.append(prism(o, .045, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(-h + .012))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	wheels.arms(m, c, W, front, i, sx)

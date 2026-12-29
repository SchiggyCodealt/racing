"""kestrel_ext.py: the outside of the Kestrel: skin, lamps, mouth, floor, wheel houses, tail, hoops with their fairings, screen, mirrors, small things."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from lib import *
import surf
import kestrel_body as kb
from pieces import *

SEAT_X = .29 # the seats' middles


def turned(p, c, axes=(1, 1, 1), inwards=False):
	"""p with its normals pointing away from c (or towards it), judged in the given axes."""
	k = ((p.P - np.array(c, float)) * p.N * np.array(axes)).sum()
	return p.flip() if (k > 0) == inwards else p


def exterior(m, s, c):
	_skins(m, s, c)
	_front(m, s, c)
	_floor(m, s)
	for sx in (1, -1):
		well(m, s, sx, kb.FRONT, .383, kb.front_arch, .575, "well.front")
		well(m, s, sx, kb.REAR, .398, kb.rear_arch, .565, "well.rear")
	_tail(m, s, c)
	for sx in (1, -1):
		_hoop(m, s, sx * SEAT_X)
	_mirrors(m, s)
	_screen(m, s)
	_small(m, s)


def _skins(m, s, c):
	m.add(kb.panels(s, c))
	# the underside of the panels, and a dark skin deeper down: what gaps and vents show
	for p in surf.trim(s, holes=c.holes(), flange=None, tol=.003, hmin=.05, hmax=.16, edge_hmax=.10, edge_tol=.0015, offset=-.013, kind=MATTE, col=0x101114, name="shell.under"):
		m.add(p.flip())
	big = kb.both(lambda x: kb.front_arch(s, x, .012)) + kb.both(lambda x: kb.rear_arch(s, x, .012)) + [kb.cockpit(s, .004)]
	for p in surf.trim(s, holes=big + c.openings(), flange=None, tol=.004, hmin=.06, hmax=.18, edge_hmax=.12, edge_tol=.002, offset=-.040, kind=MATTE, col=BLACK, name="shell.inner"):
		m.add(p)
	for sx in (1, -1):
		m.add(louvres(s, sx, .150, .335, .82, 1.10, 6, depth=.022, name="body.louvre", kind=PAINT))
	# the leather roll round the cockpit
	uv = surf.tidy(s, kb.cockpit(s, .0), .0002, .024)
	P, N = s.ev(uv), s.nor(uv)
	o = norm(np.cross(norm(np.roll(P, -1, 0) - np.roll(P, 1, 0)), N))
	o = o if (o * (P - P.mean(0))).sum() > 0 else -o
	a = np.radians([-150, -110, -60, -10, 40, 90, 130, 165])
	G = np.stack([P - o * .0045 - N * .020] + [P + o * (.0035 + .0135 * math.sin(t)) + N * (.0025 + .0085 * math.cos(t)) for t in a], 0) # (it hangs down inside over the skin's edge)
	p = sheet(G, closed_v=True, angle=80, kind=FABRIC, col=0x1a1614, name="body.lip")
	near = np.argmin(np.linalg.norm(p.P[:, None, ::1] - (P + o * .0035)[None], axis=2), 1)
	if ((p.P - (P + o * .0035)[near]) * p.N).sum() < 0:
		p.flip()
	m.add(p)


def _lamp(m, s, uv, d, r, tail=False, sx=1):
	"""An oval lamp: a dark bowl with a bright ring round its edge, a projector or a red block of light, the cover."""
	back = -np.asarray(d) if not tail else np.array([0, 0, 1.0])
	m.add(bucket(s, uv, .12 if not tail else .06, back=back, cone=.86, kind=SATIN, col=0x0d0e10, name="lamp.housing"))
	c = surf.tidy(s, uv, .0003, .02)
	c = c if surf._ccw(c) else c[::-1]
	q = s.offset(c, -.013)
	P, N = s.ev(q), s.nor(q)
	R = P - N * .012
	m.add(tube(R, .0050, 7, closed=True, kind=TAIL if tail else HEAD, col=0x500404 if tail else 0xffffff, name="tail.ring" if tail else "lamp.drl"))
	R = P - N * .016
	m.add(tube(R, .0100, 7, closed=True, kind=REFLECTOR, col=0x9da2a8, name="lamp.drlback"))
	mid, n = s.ev(c).mean(0), norm(s.nor(c).mean(0))
	if tail:
		F = frame(np.asarray(d, float))
		o = mid + np.asarray(d) * -.012
		for i in range(3): # stop and tail in the middle and outside, the amber turn signal inside
			x = (.038, -.004, -.046)[i] * sx
			b = prism(rrect(.036, .058 - .012 * (i != 1), .014, 4), .012, .004, kind=TAIL if i < 2 else GLOSS, col=0x500404 if i < 2 else 0xd87a10, name="tail.block")
			m.add(b.xf(np.stack([np.array([1.0, 0, 0]), np.array([0, 1.0, 0]), np.array([0, 0, 1.0])], 1)).rot("y", math.pi).rot("y", -sx * .22).move(o[0] + x, o[1], o[2] + abs(x + sx * .05) * .16 + .010))
	else:
		m.add(projector(mid - n * .034 + np.array([-sx * .008, -.004, 0]), d, r, name="lamp.unit"))
		b = mid + np.array([sx * .066, .018, -.052])
		m.add(cyl(.017, .012, 16, .004, "z", kind=GLOSS, col=0xd87a10, name="lamp.turn").move(*b)) # (the turn signal)
	m.add(lens(s, uv, name="lamp.lens"))


def _front(m, s, c):
	for i, sx in enumerate((1, -1)):
		_lamp(m, s, c.lamp[i], norm(np.array([sx * .10, -.01, 1.0])), .047, sx=sx)
		# round ducts to the brakes, a dark throat with a mesh
		uv = c.duct[i]
		m.add(bucket(s, uv, .09, back=(0, .05, -1.0), cone=.80, kind=MATTE, col=0x0c0d0f, name="front.duct"))
		P = s.ev(uv)
		k = P[:, :2].mean(0) + (P[:, :2] - P[:, :2].mean(0)) * .96
		g = mesh_panel(k if surf._ccw(k) else k[::-1], 0, .011, kind=GRILLE, col=0x55585e, name="front.mesh")
		g.P[:, 2] = P[:, 2].min() - .012
		m.add(turned(g, g.P.mean(0) - [0, 0, 1]))
		ring(m, s, uv, .0042, 0xb9bdc4, "front.ring")
	# the mouth: a bright rim, a mesh, two bars, the radiator behind
	m.add(bucket(s, c.mouth, .15, back=(0, .06, -1.0), cone=.94, kind=MATTE, col=0x0b0b0d, name="front.inlet"))
	ring(m, s, c.mouth, .0062, 0xc4c8ce, "front.ring")
	P = s.ev(c.mouth)
	k = P[:, :2] - [0, .318]
	k = k * [.985, .96] + [0, .318]
	k = k if surf._ccw(k) else k[::-1]
	v, f = tri2d(k, pts=np.array([(x, .318 + y) for x in np.linspace(-.28, .28, 15) for y in (-.03, 0, .03)]))
	zz = np.array([np.interp(abs(x), [0, .17, .34], [2.140, 2.136, 2.098]) for x in v[:, 0]])
	g = Part(np.c_[v, zz], f, uv=v / .013, angle=80, kind=GRILLE, col=0x4a4d52, name="front.mesh")
	m.add(turned(g, g.P.mean(0) - [0, 0, 1]))
	m.add(turned(Part(np.c_[v * [1, .98] + [0, .006], zz - .085], f, uv=v * 40, angle=80, kind=GRILLE, col=0x8d9096, name="front.radiator"), (0, .3, 1.0)))
	for y in (.302, .336):
		x = np.linspace(-.322, .322, 25)
		x = x[np.abs(x) < (.325 if abs(y - .318) < .02 else .3)]
		z = np.interp(np.abs(x), [0, .17, .34], [2.153, 2.149, 2.112])
		m.add(tube(np.stack([x, np.full(len(x), y), z], 1), .0050, 8, kind=METAL, col=0xc4c8ce, name="front.bar", flat=.6))
	# the maker's sign over it: a small enamel wing
	uv = s.front([(0, .455)])
	p, n = s.ev(uv)[0], s.nor(uv)[0]
	F = frame(n)
	for sx in (1, -1):
		w = round_poly([(0, -.004), (.020, .0), (.046, .012), (.050, .020), (.024, .016), (0, .013)], .003, 3)
		w = w if sx > 0 else (np.array(w) * [-1, 1])[::-1]
		m.add(prism(w, .004, .0012, kind=METAL, col=0xd5d8dd, bottom=False, name="small.badge").xf(F, p + n * .002))
	m.add(cyl(.0125, .006, 24, .002, "z", kind=GLOSS, col=0xb3261e, name="small.badge").xf(F, p + n * .003))


def ring(m, s, uv, r, col, name, kind=METAL):
	c = surf.tidy(s, uv, .0004, .03)
	m.add(tube(s.ev(c) + s.nor(c) * r * .25, r, 8, closed=True, kind=kind, col=col, name=name))


def edge(s, end, n=61):
	"""The skin's free edge at the nose (0) or the tail (1), left to right."""
	return s.ev(np.stack([np.full(n, s.U if end else 0.0), np.linspace(0, s.V, n)], 1))


def _floor(m, s):
	# the splitter: a lip under the nose's edge
	e = edge(s, 0, 49)
	t = norm(np.gradient(e[:, [0, 2]], axis=0))
	n = np.stack([t[:, 1], -t[:, 0]], 1)
	n = n if (n[24] @ [0, 1.0]) > 0 else -n
	k = np.clip(np.minimum(np.arange(49), 48 - np.arange(49)) / 9, 0, 1)[:, None]
	o = e[:, [0, 2]] + n * (.006 + .026 * k)
	o = np.concatenate([o, [(-.60, 1.665), (-.55, 1.60), (.55, 1.60), (.60, 1.665)]])
	o = o if surf._ccw(o) else o[::-1]
	m.add(lay(o, .013, .004, 2, kind=CARBON, col=CF, name="floor.splitter").move(0, .1585))
	# the flat floor and the sills
	h = [(.55, 1.95), (.56, .90), (.80, .885), (.842, .84), (.830, .0), (.842, -.74), (.80, -.795), (.56, -.81), (.55, -1.64)]
	o = np.array([(-x, z) for x, z in h] + h[::-1])
	o = o if surf._ccw(o) else o[::-1]
	m.add(lay(o, .016, .004, 1, kind=CARBON, col=CF, name="floor.main").move(0, .114))
	for sx in (1, -1):
		z = np.linspace(.90, -.83, 34)
		uv = kb.at_z(s, z, np.full(34, .0 if sx > 0 else s.V))
		P = s.ev(uv)
		x = np.interp(z, [-.83, -.74, 0, .84, .90], [.825, .842, .830, .842, .825]) * sx
		mid = np.stack([P[:, 0] * .4 + x * .6 - sx * .010, np.full(34, .147), z], 1)
		G = np.stack([P + [-sx * .004, .010, 0], P * [1, 0, 1] + [-sx * .010, .166, 0], mid, np.stack([x + sx * .012, np.full(34, .122), z], 1), np.stack([x, np.full(34, .110), z], 1)], 0)
		m.add(turned(sheet(G, angle=50, kind=SATIN, col=0x131417, name="floor.sill"), (0, .15, 0), (1, 0, 0)))
	# the body's frame between the wheels: what is seen past the wheels and from below
	for z0, z1, w0, w1, y1 in ((2.02, 1.13, .30, .355, .50), (-.70, -1.93, .355, .32, .56)):
		G = []
		for z, w in ((z0, w0), (z0 * .7 + z1 * .3, w0 * .3 + w1 * .7), (z1, w1)):
			G.append(np.c_[round_poly([(w, .118), (w * .96, y1), (-w * .96, y1), (-w, .118)], .05, 3), np.full(16, z)])
		m.add(turned(sheet(np.stack(G), closed_v=True, angle=50, kind=MATTE, col=0x121316, name="chassis.tub"), (0, .33, 0), (1, 1, 0)))


def well(m, s, sx, c, r, arch, xi, name):
	"""A wheel house: from the opening's edge inwards, and its inner wall with a hole for the wishbones."""
	a = np.radians(np.linspace(-26, 206, 34))
	low = np.radians(14)
	col = np.where(np.sin(a) < -math.sin(low), math.cos(low), np.abs(np.cos(a))) * np.sign(np.cos(a)) # (straight down below, as the opening)
	z, y = c[0] + r * col, c[1] + r * np.sin(a)
	xo = np.full(len(a), np.nan)
	for i in range(len(a)):
		uv = s.ray((sx * 3, y[i], z[i]), (-sx, 0, 0))
		if uv is not None:
			xo[i] = s.ev(uv)[0] * sx
	ok = np.isfinite(xo) & (xo > .7)
	xo = np.interp(np.arange(len(a)), np.where(ok)[0], xo[ok]) - .010
	r2 = r + .014
	foot = np.where(z > c[0], .158 if c is kb.FRONT else .125, .125 if c is kb.FRONT else .268) # (not below the skin's edge)
	row = lambda x, rr: np.stack([sx * np.broadcast_to(x, a.shape), np.maximum(c[1] + rr * np.sin(a), foot), c[0] + rr * col], 1)
	G = np.stack([row(xo, r + .001), row(xo - .02, r2), row(xo * .5 + xi * .5, r2 + .004), row(xi + .03, r2 + .002), row(xi, r2 - .03)], 0)
	for g in G.reshape(-1, 3): # (the wing's inner side comes down lower than the wheel house's round)
		uv = s.ray((g[0], 3, g[2]), (0, -1, 0))
		if uv is not None and abs(g[0]) < .84:
			g[1] = min(g[1], s.ev(uv)[1] - .032)
	m.add(turned(sheet(G, angle=60, kind=MATTE, col=0x131417, name=name), (0, c[1], c[0]), (0, 1, 1), True))
	G = np.stack([row(xi, r2 - .03), row(xi - .004, .20), row(xi - .010, .165), row(xi - .035, .160)], 0)
	p = sheet(G, angle=40, kind=MATTE, col=0x101114, name=name)
	m.add(p if p.N[:, 0].mean() * sx > 0 else p.flip())


def _tail(m, s, c):
	for i, sx in enumerate((1, -1)):
		_lamp(m, s, c.tail[i], norm(np.array([sx * .22, .06, -1.0])), .04, True, sx)
	# the third brake light under the lip
	x = np.linspace(-.17, .17, 15)
	uv = s.front(np.stack([x, np.full(15, .762)], 1), back=True)
	P, N = s.ev(uv), s.nor(uv)
	m.add(tube(P + N * .0045, .0058, 8, kind=TAIL, col=0x500404, name="tail.third", up=(0, 0, 1)))
	m.add(tube(P - N * .0035, .0100, 8, kind=GLOSS, col=0x0a0a0c, name="tail.thirdback", up=(0, 0, 1)))
	# the valance: a dark skirt from the skin's edge to the diffuser
	n = 57
	e = edge(s, 1, n)
	mid = np.abs(e[:, 0]) < .135
	top = e + [0, .012, .012]
	top[mid, 1] = .283
	top[mid, 2] += .018
	w = np.clip(np.abs(e[:, 0]) / .60, 0, 1)
	low = np.stack([e[:, 0] * .955, np.full(n, .262) - .010 * w ** 2, e[:, 2] + .030], 1)
	G = np.stack([top, top * .45 + low * .55 + [0, 0, .004], low], 0)
	m.add(turned(sheet(G, angle=60, kind=SATIN, col=0x17181b, name="tail.valance"), (0, .3, -1.0), (1, 0, 1)))
	# the diffuser: a ramp with fences, its edge
	k = 9
	t = np.linspace(0, 1, k)
	xs = low[:, 0]
	G = np.stack([np.stack([np.where(np.abs(xs) > .56, np.sign(xs) * (.56 + (np.abs(xs) - .56) * np.clip((q - .25) / .5, 0, 1)), xs), .110 + (low[:, 1] - .110) * q ** 1.25, -1.60 + (low[:, 2] + 1.60) * q], 1) for q in t], 0)
	d = sheet(G, angle=60, kind=CARBON, col=CF, name="diffuser.under")
	m.add(d if d.N[:, 1].mean() < 0 else d.flip())
	d = d.copy()
	d.P = d.P + [0, .006, 0]
	m.add(d.flip().set(name="diffuser.top"))
	m.add(tube(low, .0048, 7, kind=CARBON, col=CF, name="diffuser.lip"))
	for x in (.17, .36, .54):
		z = np.linspace(-1.70, np.interp(x, np.sort(np.abs(low[:, 0])), low[np.argsort(np.abs(low[:, 0])), 2]) + .004, 9)
		q = (z + 1.60) / (low[n // 2, 2] + 1.60)
		y = .110 + .150 * np.clip(q, 0, 1) ** 1.25
		o = np.concatenate([np.stack([z, y + .004], 1), np.stack([z, np.interp(z, [-2.02, -1.7], [.185, .098])], 1)[::-1]])
		for sx in (1, -1):
			m.add(plate(o, .005, .001, kind=SATIN, col=0x0d0e10, name="diffuser.strake").move(sx * x))
	# two pipes in the notch, thin-walled, blued at the end, with a rolled lip
	for sx in (1, -1):
		o = lathe([(.0, .0405), (-.003, .0425), (0, .0445), (.02, .0440), (.24, .0440)][::-1], 36, "z", kind=METAL, col=0xa9a39b)
		q = lathe([(.0, .0405), (.03, .0385), (.20, .0385)], 36, "z", kind=METAL, col=0x35302c)
		turned(o, (0, 0, .1), (1, 1, 0))
		turned(q, (0, 0, .1), (1, 1, 0), True)
		for p in (o, q):
			C = np.tile(p.col, (len(p.P), 1))
			f = np.clip((.10 - p.P[:, 2]) / .10, 0, 1)[:, None]
			p.C = C * (1 - f * .5) + f * .5 * lin(0x5b4a6b)
			m.add(p.set(name="exhaust.pipe").move(sx * .062, .338, -2.112))
		m.add(cyl(.0385, .003, 20, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(sx * .062, .338, -1.95))
	m.add(rbox(.30, .15, .004, .001, 1, kind=MATTE, col=BLACK, name="exhaust.dark").move(0, .345, -1.955))
	m.add(tow_loop((-.32, .315, -2.045), (0, -.10, -1), name="tail.tow"))
	# the rain light over the pipes
	uv = s.front([(0, .452)], back=True)
	p, nn = s.ev(uv)[0], s.nor(uv)[0]
	m.add(rbox(.112, .040, .016, .007, 2, kind=GLOSS, col=0x0c0c0e, name="tail.rainback").move(p[0], p[1], p[2] + .001))
	for i in range(5):
		m.add(rbox(.017, .024, .006, .003, 1, kind=TAIL, col=0x500404, name="tail.rain").move(-.040 + i * .020, p[1], p[2] - .0085))


def _hoop(m, s, x0):
	"""A roll hoop with its head pad, and the fairing that runs out of it into the boot."""
	deck = lambda z, x=x0: s.ev(s.top([(x, z)]))[0, 1]
	z0 = -.705
	y0 = deck(z0)
	half = [(.148, y0 - .02), (.146, y0 + .10), (.140, y0 + .225), (.110, y0 + .318), (.055, y0 + .358), (0, y0 + .366)]
	h = spline([(x0 + x, y, z0 - .02 * (y - y0)) for x, y in half] + [(x0 - x, y, z0 - .02 * (y - y0)) for x, y in half[-2::-1]], 40)
	hoop = tube(h, .0195, 12, kind=GLOSS, col=0x1a1b1f, name="roll.hoop")
	m.add(hoop)
	stand_in(m, hoop, part=tube(h[::3], .0195, 5, kind=GLOSS, col=0x1a1b1f))
	for sx in (1, -1):
		m.add(rbox(.075, .012, .075, .005, 1, kind=METAL, col=0x3b3d42, name="roll.foot").move(x0 + sx * .148, y0 + .004, z0))
		for dx in (-.026, .026):
			for dz in (-.026, .026):
				m.add(bolt((x0 + sx * .148 + dx, y0 + .010, z0 + dz), (0, 1, 0), .009, .004, 8, name="roll.bolt"), lod=1)
	# the fairing: (z, half width, height over the deck, squareness)
	st = [(-.728, .120, .285), (-.78, .1225, .284), (-.87, .121, .262), (-.98, .112, .214), (-1.09, .094, .150), (-1.19, .070, .086), (-1.27, .042, .035), (-1.325, .016, .004)]
	k = 33
	zz = np.array([q[0] for q in st])
	zi = np.concatenate([np.linspace(-.728, -1.19, 17), np.linspace(-1.215, -1.325, 6)])
	w, hh = PchipInterpolator(-zz, [q[1] for q in st])(-zi), PchipInterpolator(-zz, [q[2] for q in st])(-zi)
	a = np.linspace(-.12, math.pi + .12, k)
	G = []
	for z, ww, q in zip(zi, w, hh):
		x = ww * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .80
		y = q * np.abs(np.sin(a)) ** .72 * np.where(np.sin(a) < 0, 0, 1)
		x = x * (1 + .16 * np.clip(1 - y / max(q, .001), 0, 1) ** 2)
		base = np.array([deck(z, x0 + xx) for xx in x[::4]])
		base = np.interp(np.arange(k), np.arange(0, k, 4), base)
		G.append(np.c_[x0 + x, base - .010 * (np.sin(a) < .02) - .002 + y, np.full(k, z)])
	G = np.array(G)
	f = sheet(G, angle=70, kind=PAINT, name="roll.fairing")
	m.add(turned(f, (x0, y0, -.9), (1, 1, 0)))
	# its front: a carbon wall with the head pad
	o = G[0][:, :2]
	c = np.array([x0, y0 + .10])
	front = np.concatenate([o, [o[-1] - [0, .02], o[0] - [0, .02]]])
	front = front if surf._ccw(front) else front[::-1]
	m.add(prism(front, .006, .002, kind=CARBON, col=CF, name="roll.wall").move(0, 0, -.724))
	pad = mesh_sdf(lambda p: smin(sd_box(p, (0, 0, 0), (.092, .080, .022), .018), sd_box(p, (0, .004, .014), (.062, .052, .022), .02), .02), (-.12, -.11, -.05), (.12, .11, .06), .009, 420, kind=FABRIC, col=0x1b1816, name="roll.pad")
	m.add(pad.rot("x", .10).move(x0, y0 + .185, z0 + .008))


def _mirrors(m, s):
	"""Small round-backed mirrors on the doors."""
	for sx in (1, -1):
		uv = s.top([(sx * .775, .335)])
		foot, n = s.ev(uv)[0], s.nor(uv)[0]
		c = foot + [sx * .035, .118, .0]
		k = 28
		def ring_(w, h, z):
			a = np.linspace(0, 2 * math.pi, k, endpoint=False)
			return np.c_[w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .86, h * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .86, np.full(k, z)]
		rr = [ring_(.003, .002, .074), ring_(.026, .018, .068), ring_(.046, .032, .052), ring_(.061, .042, .028), ring_(.069, .0475, -.004), ring_(.0705, .0485, -.030), ring_(.069, .047, -.036), ring_(.066, .044, -.035), ring_(.065, .043, -.028)]
		sh = turned(sheet(np.stack(rr, 0), closed_v=True, angle=70, kind=PAINT, name="mirror.shell"), (0, 0, .0))
		inner = np.abs(sh.P[:, 2] + .030) < .0045
		gl = prism(ring_(.0652, .0432, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").move(0, 0, -.029)
		M = rot("y", sx * .20) @ rot("x", -.06)
		for q in (sh, gl):
			m.add(q.xf(M, c))
		p = spline([foot - n * .008, foot + [sx * .004, .030, .004], c + [-sx * .012, -.062, .012], c + [-sx * .004, -.036, .014]], 12)
		m.add(tube(p, np.linspace(.0115, .0078, 12), 10, kind=SATIN, col=0x17181b, name="mirror.arm"))
		m.add(cyl(.024, .010, 20, .004, "y", kind=SATIN, col=0x17181b, name="mirror.foot").xf(frame(n) @ rot("x", math.pi / 2), foot + n * .002))


def _screen(m, s):
	"""The low screen that wraps round the front of the cockpit: a bright foot, glass, a thin bright rim."""
	uv = kb.cockpit(s, .026)
	P = s.ev(uv)
	k = int(np.argmax(P[:len(P) // 2, 2] < .085))
	i = np.arange(-k, k + 1)
	B, N = P[i], s.nor(uv)[i]
	L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(B, axis=0), axis=1))]
	q = np.linspace(0, L[-1], 65)
	ip = lambda A: np.stack([np.interp(q, L, A[:, j]) for j in range(3)], 1)
	B, N = ip(B), norm(ip(N))
	t = norm(np.gradient(B, axis=0) * [1, 0, 1])
	inw = np.stack([-t[:, 2], np.zeros(65), t[:, 0]], 1)
	inw = inw if inw[32, 2] < 0 else -inw
	w = np.abs(q / L[-1] * 2 - 1)
	h = .168 * (1 - np.clip((w - .30) / .70, 0, 1) ** 2.0) + .012
	rake = np.interp(w, [0, .5, 1], [.72, .62, .35])
	T = B + np.array([0, 1.0, 0]) * h[:, None] + inw * (h * rake)[:, None]
	M = (B + T) / 2 + np.array([0, 1.0, 0]) * (h * .035)[:, None] - inw * (h * .05)[:, None]
	G = np.stack([B - N * .004, B * .55 + M * .45, M, M * .45 + T * .55, T], 0)
	g = sheet(G, angle=80, kind=SCREEN, col=0xffffff, name="screen.glass")
	turned(g, (0, .85, -.2), (1, 0, 1))
	inside = g.copy().flip()
	inside.P = inside.P + inside.N * .003
	m.add([g, inside])
	m.add(tube(T, .0042, 8, kind=METAL, col=0xc4c8ce, name="screen.edge"))
	od = -inw
	b0, b1 = B + od * .005 - N * .004, B * .86 + T * .14 + od * .005
	m.add(strip(b0, b1, .0035, kind=METAL, col=0xa9adb3, name="screen.band"))
	b2 = b1 - od * .010
	m.add(tube((b1 + b2) / 2 - [0, .002, 0], .0055, 6, kind=MATTE, col=0x0c0c0d, name="screen.seal"))
	for j in range(4, 62, 7):
		p = b0[j] * .5 + b1[j] * .5
		n = norm(np.cross(b1[j] - b0[j], b0[j + 1] - b0[j - 1]))
		n = n if n @ od[j] > 0 else -n
		m.add(bolt(p + n * .0016, n, .008, .0025, 10, name="screen.screw"), lod=1)
	# two stays inside
	for sx in (1, -1):
		j = int(np.argmin(np.abs(T[:, 0] - sx * .40)))
		m.add(tube([T[j] - [0, .003, 0], T[j] + inw[j] * .055 - [0, h[j] + .010, 0]], .0045, 8, kind=METAL, col=0xc4c8ce, name="screen.stay"))


def _small(m, s):
	"""Pins, handles, the filler, lamps on the flanks, tow loops, an aerial."""
	def at(x, z):
		uv = s.top([(x, z)])
		return s.ev(uv)[0], s.nor(uv)[0]
	def side_at(z, y, sx):
		uv = s.side([(z, y)], sx)
		return s.ev(uv)[0], s.nor(uv)[0]
	Z = np.array([0, 0, 1.0])
	for sx in (1, -1):
		# bonnet pins: a plate, the pin, its clip on a cord
		for x, z in ((.375, 1.80), (.455, .67)):
			p, n = at(sx * x, z)
			F = frame(n)
			m.add(cyl(.019, .003, 20, .001, "z", kind=METAL, col=0xb4b7bd, name="small.pin", bseg=1).xf(F, p + n * .0012), lod=0)
			m.add(tube([p, p + n * .024], [.0048, .0042], 8, kind=METAL, col=0xd5d8dd, name="small.pin"))
			q = p + n * .014
			m.add(tube([q + F @ np.array(v) for v in ((-.014, 0, 0), (.016, 0, 0), (.024, .004, 0), (.024, .011, 0), (.014, .012, .001), (-.010, .008, .001))], .0014, 5, kind=METAL, col=0xd5d8dd, name="small.clip"), lod=1)
			e = at(sx * (x - .045), z - .055)
			m.add(tube(spline([q + F @ np.array([.024, .008, 0]), p + n * .006 + [-sx * .02, 0, -.02], e[0] + e[1] * .002], 9), .0013, 5, kind=MATTE, col=0x1c1d20, name="small.clip"), lod=1)
		# door handles: a recessed button with a small bar
		p, n = side_at(-.36, .565, sx)
		F = np.stack([norm(np.cross([0, 1.0, 0], n)), np.array([0, 1.0, 0]), n], 1)
		m.add(prism(rrect(.105, .024, .011, 5), .004, .0015, kind=METAL, col=0xb4b7bd, bottom=False, name="small.handle").xf(F, p + n * .001))
		m.add(tube([p + F @ np.array(v) for v in ((-.040, 0, .003), (-.036, 0, .016), (.030, 0, .017), (.040, 0, .008))], .0052, 8, kind=METAL, col=0xd5d8dd, name="small.handle"))
		# the turn signal on the wing
		p, n = side_at(.70, .565, sx)
		F = np.stack([norm(np.cross([0, 1.0, 0], n)), np.array([0, 1.0, 0]), n], 1)
		m.add(prism(ellipse(.026, .012, 20), .008, .003, kind=GLOSS, col=0xe08a12, bottom=False, name="small.turn").xf(F, p + n * .001))
		m.add(tube([p + F @ np.array([.0275 * math.cos(a), .0135 * math.sin(a), .001]) for a in np.arange(20) / 20 * 2 * math.pi], .0022, 5, closed=True, kind=METAL, col=0xc4c8ce, name="small.turn"))
	# the fuel cap on the left hip: a wide ring with a lever cap
	p, n = at(.705, -1.02)
	m.add(filler(p, n, .046, name="small.filler"))
	# boot latch, tow loop in front, the kill switch by the screen, an aerial
	p, n = at(0, -1.90)
	m.add(latch(p, n, Z, name="small.latch"))
	m.add(tow_loop((.44, .20, 2.05), (.05, -.08, 1), name="small.tow"))
	p, n = at(-.62, .56)
	F = frame(n)
	m.add(cyl(.019, .006, 20, .002, "z", kind=METAL, col=0x9a9da3, name="small.kill").xf(F, p + n * .002))
	m.add(rbox(.030, .009, .012, .003, 1, kind=GLOSS, col=0xc21a12, name="small.kill").xf(F, p + n * .009))
	p, n = at(-.66, -.88)
	m.add(cyl(.013, .014, 14, .004, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .005, p[2]))
	m.add(tube([p, p + [0, .26, -.12]], [.0026, .0011], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))

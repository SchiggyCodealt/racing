"""apex_ext.py: the outside of the Apex: skins, front wing, floor and diffuser, side pods' insides, halo, airbox, tail, rear wing,
mirrors, small things; its wheels and suspension."""
import math
import numpy as np
from lib import *
import atlas
import surf
import wheels
import apex_body as ab
from aero import *
from pieces import *

SIDES = (1, -1)
TAILCOL = lambda P: -(P[:, 2] + .90) - (1.12 - P[:, 1]) * .92       # the accent covers the engine cover's tail behind a slanting line
SILL = lambda P: .325 - .03 * np.clip((-P[:, 2] - .5) / .6, 0, 1) - P[:, 1]    # under it the pods are bare carbon


def exterior(m, t, c, k):
	_skins(m, t, c, k)
	_front_wing(m, t)
	_nose(m, t)
	_floor(m, t, c)
	_pods(m, t, c, k)
	_airbox(m, t, c, k)
	_halo(m, t)
	_tail(m, c)
	_rear_wing(m, c)
	_mirrors(m, t)
	_small(m, t, c, k)


def far_skins(sk, k, kw):
	"""The tub and the engine cover for the coarse levels (bake.py coarse)."""
	t, c = sk
	out = surf.trim(t, holes=[k.cockpit], kind=PAINT, name="body.far", **kw)
	for p in surf.trim(c, holes=[k.middle] + k.gills, kind=PAINT, name="body.far", **kw):
		for q in two_kinds(p, lambda P: np.maximum(TAILCOL(P), SILL(P) + .022), ACCENT, name="body.far"):
			out += [w for w in two_kinds(q, SILL, CARBON, CF, "body.far") if len(w.T)]
	return out


def _skins(m, t, c, k):
	for p in ab.tub_panels(t, k):
		m.add(p)
	for p in ab.cover_panels(c, k):
		# the engine cover's tail in the accent, a line of it along the pods, their undercut in bare carbon
		for q in two_kinds(p, lambda P: np.maximum(TAILCOL(P), SILL(P) + .022), ACCENT, name="body.accent"):
			for w in two_kinds(q, SILL, CARBON, CF, "body.lower"):
				m.add(w)
	kw = dict(flange=None, tol=.003, hmin=.05, hmax=.16, edge_hmax=.10, edge_tol=.0015)
	for s, holes in ((c, [k.middle] + k.gills),):
		for p in surf.trim(s, holes=holes, offset=-.011, kind=MATTE, col=0x101114, name="shell.under", **kw):
			m.add(p.flip())
	for p in surf.trim(c, holes=[ab.middle_cut(c, .012)] + k.gills, offset=-.030, kind=MATTE, col=BLACK, name="shell.inner", **kw):
		m.add(p)
	for p in surf.trim(t, holes=[ab.cockpit(t, .006)], offset=-.014, kind=MATTE, col=BLACK, name="shell.inner", **kw):
		m.add(p)
	for i, sx in enumerate(SIDES):
		g = ab.GILLS
		m.add(louvres(c, sx, *g[:4], 7, lift=.004, depth=.026, over=.5, shear=g[4], m=6, name="body.louvre", kind=CARBON, col=CF))
	# a padded lip round the cockpit
	uv = surf.tidy(t, ab.cockpit(t), .0002, .02)
	P, N = t.ev(uv), t.nor(uv)
	o = norm(np.cross(norm(np.roll(P, -1, 0) - np.roll(P, 1, 0)), N))
	o = o if (o * (P - P.mean(0))).sum() > 0 else -o
	rows = [P - N * .014 - o * .008, P - o * .008 + N * .001, P - o * .004 + N * .005, P + o * .003 + N * .0055, P + o * .008 + N * .003, P + o * .0095 - N * .002]
	p = sheet(np.stack(rows, 0), closed_v=True, angle=70, kind=MATTE, col=0x0d0d0f, name="body.lip")
	m.add(out_of(p, P.mean(0) - [0, .3, 0]))
	# a low clear deflector on its front edge
	uv = ab.cockpit(t, .012)
	P, N = t.ev(uv), t.nor(uv)
	k = (P[:, 2] > .17)
	a = np.arctan2(P[k][:, 0], P[k][:, 2] + .1)
	P, N, a = P[k][np.argsort(a)], N[k][np.argsort(a)], np.sort(a)
	h = .050 * (1 - (a / a.max()) ** 4) + .002
	T = P + UP * h[:, None] - norm(P * [1, 0, 1] + [0, 0, .1]) * (h * .55)[:, None]
	g = sheet(np.stack([P - N * .004, P * .5 + T * .5 + UP * .001, T]), angle=80, kind=SCREEN, col=0xffffff, name="screen.glass")
	out_of(g, [0, .6, -.1])
	i = g.copy().flip()
	i.P = i.P + i.N * .0025
	m.add([g, i])
	m.add(tube(T, .0016, 5, kind=GLOSS, col=0x9fb0ba, name="screen.edge"), lod=2)
	b = strip(P - N * .002 + norm(P * [1, 0, 1] + [0, 0, .1]) * .003, P * .82 + T * .18 + norm(P * [1, 0, 1] + [0, 0, .1]) * .003, .0025, kind=SATIN, col=0x0d0e10, name="screen.band")
	m.add(b)


# =============================================================================
# the front wing: four elements that hang from the nose on two pylons, end plates, a cascade
# =============================================================================

def _station(x, el):
	"""(z, y, chord, angle) of the wing's element el (0: main plane .. 3) at |x|."""
	s = np.clip(x / .955, 0, 1)
	z0 = 2.690 - .235 * s ** 1.5              # the leading edge, swept back
	lift = .030 * np.clip((s - .72) / .28, 0, 1) ** 2 + .022 * np.clip(1 - x / .24, 0, 1) ** 1.5
	f = np.clip((x - .13) / .82, 0, 1)        # (the flaps grow towards the outside)
	if el == 0:
		return z0, .108 + lift, .235 - .03 * s, .05 + .02 * s
	zz = z0 - (.232 - .03 * s) + .018
	yy = .122 + lift + .006
	c = [0, .082 + .030 * f, .072 + .040 * f, .062 + .050 * f]
	a = [0, .22 + .10 * f, .36 + .20 * f, .52 + .26 * f]
	for e in range(1, el):
		zz -= c[e] * math.cos(a[e]) - .016
		yy += c[e] * math.sin(a[e]) + .011
	return zz, yy, c[el], a[el]


def _front_wing(m, t):
	W = .955
	xs = np.array([-1, -.94, -.82, -.62, -.42, -.24, -.12, 0, .12, .24, .42, .62, .82, .94, 1]) * W
	st = []
	for x in xs:
		z, y, c, a = _station(abs(x), 0)
		st.append((x, y, z, c, a, .11, .055))
	m.add(element(st, 13, kind=CARBON, col=CF, name="front.wing"))
	for el in (1, 2, 3):
		for sx in SIDES:
			st = []
			for x in np.array([.135, .20, .32, .48, .66, .82, .955]):
				z, y, c, a = _station(x, el)
				st.append((sx * x, y, z, c, a, .085, .06))
			m.add(element(st, 10, kind=(CARBON, CARBON, PAINT, ACCENT)[el], col=CF if el < 2 else 0xffffff, name="front.flap%d" % el))
		# the inboard tips close against the nose; adjusters and slot brackets
	for sx in SIDES:
		for x in (.30, .54, .78):
			z, y, c, a = _station(x, 0)
			z3, y3, c3, a3 = _station(x, 3)
			o = [(z - c * .80, y - .004), (z - c * .80, y + .022), (z3 - c3 * .3, y3 + .5 * c3 * a3 + .012), (z3 - c3 * .42, y3 + .3 * c3 * a3 - .004)]
			m.add(plate(round_poly(o, .004, 2), .003, .0006, kind=METAL, col=0x8d9096, name="front.bracket").move(sx * x))
		# the end plate: a bent sheet, its foot and its top edge rolled outwards
		n = 15
		s = np.linspace(0, 1, n)
		z = 2.500 - .60 * s
		x = .955 + .040 * np.sin(s * math.pi * .55) ** 2 + .020 * s
		lo = np.full(n, .070)
		hi = np.interp(s, [0, .08, .3, .62, 1], [.128, .172, .232, .292, .318])
		a = np.stack([sx * (x + .020 * s), lo, z], 1)
		b = np.stack([sx * x, lo + .030, z], 1)
		c_ = np.stack([sx * (x - .004), (lo + hi) / 2, z], 1)
		d = np.stack([sx * (x + .010 * s), hi - .015, z - .01 * s], 1)
		e = np.stack([sx * (x + .030 * s + .004), hi, z - .014 * s], 1)
		G = np.stack([a, b, c_, d, e], 1)
		nn = np.array([sx, 0, 0]) * .0022
		ring = np.concatenate([G + nn, (G - nn)[:, ::-1]], 1)
		m.add(outward(loft(ring, True, 45, kind=ACCENT, name="front.end")))
		# its foot plate and a dive plane on its outside
		o = [(.945, 2.485), (.962, 2.485), (1.030, 2.30), (1.042, 1.905), (.965, 1.905)]
		m.add(lay(round_poly(np.array(o) * [sx, 1], [.004, .004, .03, .012, .004], 4), .005, .0015, kind=CARBON, col=CF, name="front.foot").move(0, .0685))
		q = np.linspace(0, 1, 12)
		r0 = np.stack([sx * (.962 + .036 * np.sin((.35 + .6 * q) * math.pi * .55) ** 2 + .02 * q), .150 + .085 * q ** 1.4, 2.32 - .36 * q], 1)
		r1 = r0 + np.stack([sx * .052 * np.sin(np.clip(q * 1.25, 0, 1) * math.pi / 2), .004 * np.ones(12), np.zeros(12)], 1)
		m.add(strip(r0 - [sx * .006, 0, 0], r1, .0032, kind=CARBON, col=CF, name="front.dive"))
		# the pylon from the nose down to the main plane
		G = []
		for f in np.linspace(0, 1, 6):
			zc, yc, cc = 2.445 + .085 * f, .195 - .078 * f, .185 + .02 * f
			sec = airfoil(cc, .085, 0, 9, .004)
			G.append(np.stack([sx * (.088 - .010 * math.sin(f * math.pi)) + sec[:, 1], np.full(len(sec), yc), zc + .075 - sec[:, 0]], 1))
		m.add(outward(loft(np.array(G), True, 50, kind=CARBON, col=CF, name="front.pylon")))


def _nose(m, t):
	"""Light bars beside the nose, a camera pod on each side, the number's place is a decal."""
	for sx in SIDES:
		z = np.linspace(2.36, 2.02, 9)
		uv = np.array([t.near((sx * .16, y, q)) for q, y in zip(z, np.linspace(.235, .292, 9))])
		P, N = t.ev(uv), t.nor(uv)
		a, b = P + N * .0035, P + N * .0035
		m.add(tube(P + N * .001, .0135, 10, kind=GLOSS, col=0x0a0a0c, name="nose.lampback", up=(0, 0, 1)))
		m.add(tube((P + N * .0110)[1:-1], .0068, 8, kind=HEAD, col=0xffffff, name="nose.lamp", up=(0, 0, 1)))
		q = tube((P + N * .0045)[:], .0150, 10, kind=LENS, col=0xffffff, name="nose.lens", up=(0, 0, 1))
		m.add(q)
		# the camera on its stalk
		c = np.array([sx * .235, .375, 1.86])
		foot = t.ev(t.near((sx * .12, .365, 1.86))[None])[0]
		m.add(tube([foot - [sx * .01, 0, 0], c], .0085, 8, flat=1, up=(0, 0, 1), kind=CARBON, col=CF, name="nose.stalk"))
		q = rings([(.052, .006, .005), (.046, .017, .013), (.028, .023, .017), (-.02, .023, .017), (-.052, .013, .010), (-.062, .004, .004)], 16,
			lambda s: np.c_[ellipse(s[1], s[2], 16), np.full(16, s[0])], kind=GLOSS, col=0x101114, name="nose.camera")
		m.add(q.move(*c))
		m.add(cyl(.0095, .006, 14, .002, "z", kind=DARK_GLASS, col=0x07080a, name="nose.camera").move(c[0], c[1], c[2] + .050))
	# a pitot tube and a temperature camera on the scuttle's middle
	p = t.ev(t.top([(0, .72)]))[0]
	m.add(tube(spline([p - [0, .01, 0], p + [0, .055, .004], p + [0, .070, .024], p + [0, .072, .085]], 10), np.linspace(.0055, .0024, 10), 8, kind=METAL, col=0x9a9da3, name="nose.pitot"))


# =============================================================================
# floor, diffuser, gearbox
# =============================================================================

def _floor_y(z):
	"""The floor's height: its mouth behind the front wheels is raised."""
	return .092 + .125 * np.clip((z - .42) / .56, 0, 1) ** 1.7


def _edge(z):
	return np.interp(-np.asarray(z), [-.98, -.90, -.62, .30, .80, 1.02, 1.12, 1.55], [.74, .785, .806, .806, .790, .735, .585, .575])


def _floor(m, t, c):
	z = np.concatenate([np.linspace(.98, .42, 10), np.linspace(.26, -1.52, 14)])
	for sx in SIDES:
		f = np.linspace(0, 1, 7)
		x0 = np.where(z > .5, np.interp(z, [.5, .98], [.15, .235]), .15)
		X = x0[:, None] + (_edge(z) - x0)[:, None] * f[None]
		top = np.stack([sx * X, np.repeat(_floor_y(z)[:, None], 7, 1) + .012, np.repeat(z[:, None], 7, 1)], -1)
		ring = np.concatenate([top, (top - [0, .012, 0])[:, ::-1]], 1)
		m.add(outward(loft(ring, True, 40, kind=CARBON, col=CF, name="floor.main")))
		# the raised edge: a slim wing beside the floor, its end curled up
		zz = np.linspace(.70, -.80, 22)
		x = _edge(zz)
		w = np.sin(np.linspace(.12, 1, 22) * math.pi) ** .5
		a = np.stack([sx * (x - .006), _floor_y(zz) + .010, zz], 1)
		b = a + np.stack([sx * .034 * w, .030 * w + .001, np.zeros(22)], 1)
		m.add(strip(a, b, .0035, kind=CARBON, col=CF, name="floor.edge"))
		for q in (.35, -.05, -.45):
			i = int(np.argmin(np.abs(zz - q)))
			m.add(tie(a[i] + [0, .002, 0], b[i] + [0, .004, 0], .0022, False, name="floor.stay"), lod=1)
		# four fences under its mouth, turning the air outwards
		for i, x in enumerate((.30, .42, .54, .66)):
			q = np.linspace(0, 1, 9)
			zf = .965 - .50 * q
			xf = x + (.055 + .035 * i / 3) * q ** 1.8
			lo = np.stack([sx * xf, np.full(9, .062), zf], 1)
			hi = np.stack([sx * xf, _floor_y(zf) + .002, zf], 1)
			m.add(strip(lo, hi, .0045, kind=SATIN, col=0x0d0e10, name="floor.fence"))
		# the outer one stands up in front of the pod, with two slots
		o = [(.985, .075), (.955, .262), (.80, .292), (.70, .160), (.70, .105)]
		m.add(plate(round_poly(o, [.01, .03, .03, .03, .004], 4), .0045, .001, kind=CARBON, col=CF, name="floor.board").rot("y", -sx * .14, (0, 0, .98)).move(sx * .742))
		m.add(tie((sx * .742, .255, .90), t.ev(t.near((sx * .25, .36, .88))[None])[0], .0042, name="floor.stay"))
		# the tub's belly to the floor: a carbon keel
	m.add(lay(densify_(round_poly([(.125, .99), (-.125, .99), (-.155, .60), (-.155, -1.50), (.155, -1.50), (.155, .60)], [.05, .05, .05, 0, 0, .05], 4), .12), .016, .004, kind=CARBON, col=CF, name="floor.tray").move(0, .084))
	m.add(lay(round_poly([(.12, .96), (-.12, .96), (-.145, .62), (-.145, -1.48), (.145, -1.48), (.145, .62)], [.04, .04, .05, 0, 0, .05], 3), .014, 0, kind=MATTE, col=0x6b5a3e, name="floor.plank").move(0, .069))
	st = [(.985, .012, .094, .100), (.93, .040, .092, .130), (.80, .070, .092, .190), (.60, .110, .092, .25), (.35, .16, .092, .25), (-1.0, .16, .092, .25), (-1.5, .14, .092, .26)]
	m.add(rings(st, 16, lambda s: np.c_[round_poly([(s[1], s[2]), (s[1] * .9, s[3]), (-s[1] * .9, s[3]), (-s[1], s[2])], .02, 3)[:, :2], np.full(16, s[0])], kind=CARBON, col=0x121316, name="floor.keel"))
	# the diffuser: a ramp between the rear wheels, strakes, side walls
	n = 11
	q = np.linspace(0, 1, n)
	z = -1.50 - .80 * q
	y = .092 + .225 * q ** 1.5
	w = np.interp(q, [0, .55, .8, 1], [.575, .575, .600, .612])
	G = np.stack([np.stack([k * w, y, z], 1) for k in np.linspace(-1, 1, 9)], 1)
	ring = np.concatenate([G + [0, .010, 0], G[:, ::-1]], 1)
	m.add(outward(loft(ring, True, 40, kind=CARBON, col=CF, name="diffuser.main")))
	for x in (.12, .27, .42):
		k = q >= .1
		zz, yy = z[k], y[k]
		low = np.interp(zz, [-2.30, -1.9, -1.5], [.175, .095, .080])
		o = np.concatenate([np.stack([zz, yy + .003], 1), np.stack([zz, low], 1)[::-1]])
		for sx in SIDES:
			m.add(plate(o, .0045, .001, kind=SATIN, col=0x0d0e10, name="diffuser.strake").rot("y", -sx * x * .14, (0, 0, -1.5)).move(sx * x))
	for sx in SIDES:
		k = q >= .5
		zz, yy = z[k], y[k]
		o = np.concatenate([[(zz[0] + .06, .082), (zz[0] + .05, yy[0])], np.stack([zz, yy + .014], 1), [(-2.31, .20), (-2.22, .115)]])
		m.add(plate(o, .006, .0015, kind=CARBON, col=CF, name="diffuser.end").move(sx * .606))
	e = np.stack([np.linspace(-.61, .61, 13), np.full(13, y[-1] + .013), np.full(13, z[-1] - .001)], 1)
	m.add(tube(e, .0055, 8, kind=CARBON, col=CF, name="diffuser.lip"))
	# the gearbox and the crash structure behind it
	st = [(-1.40, .17, .115, .40), (-1.62, .15, .135, .40), (-1.86, .118, .20, .415), (-2.05, .088, .30, .43), (-2.22, .062, .345, .425), (-2.350, .046, .355, .418), (-2.362, .040, .362, .412)]
	m.add(rings(st, 24, lambda s: np.c_[round_poly([(s[1], s[2]), (s[1] * .92, s[3]), (-s[1] * .92, s[3]), (-s[1], s[2])], min(.03, s[1] * .5), 5), np.full(24, s[0])], kind=CARBON, col=0x141518, name="tail.crash"))


def densify_(q, h):
	return ab.densify(np.asarray(q, float), h)


# =============================================================================
# the pods' insides, the airbox, the tail
# =============================================================================

def _pods(m, t, c, k):
	for sx in SIDES:
		# the mouth's lip: a rounded edge, then a duct back to the radiator
		cols = np.linspace(5.02, 11.98, 40)
		uv = np.array([ab.cv(c, .62, q, sx) for q in cols])
		P, N = c.ev(uv), c.nor(uv)
		inn = c.ev(np.array([ab.cv(c, .40, q, sx) for q in cols])) - c.nor(np.array([ab.cv(c, .40, q, sx) for q in cols])) * .030
		f = np.array([0, 0, 1.0])
		rows = [P + N * .0, P + N * .0004 + f * .006, P - N * .004 + f * .0115, P - N * .011 + f * .011, P - N * .017 + f * .003, P - N * .022 - f * .03, inn]
		m.add(_lip(rows, sx, CARBON, "pod.lip"))
		# its bottom side: from the undercut's edge to the tub (the skin ends inside the tub)
		# the radiator, leaning, a dark box behind it
		F = rot("y", sx * .30) @ rot("x", .30)
		o = round_poly([(-.24, -.115), (.225, -.115), (.235, .06), (.16, .118), (-.24, .118)], .02, 3) * [sx, 1]
		o = o if sx > 0 else o[::-1]
		v, tt = tri2d(o)
		core = Part(np.c_[v, np.zeros(len(v))], tt, uv=v * [55, 55], angle=40, kind=GRILLE, col=0x4a4d52, name="pod.radiator")
		at = (sx * .475, .535, .40)
		m.add(core.xf(F, at))
		m.add(prism(o * 1.02, .002, 0, kind=MATTE, col=BLACK, name="pod.back").move(0, 0, -.012).xf(F, at))
		# a splitter vane across the mouth
		a = np.array([sx * .275, .528, .615])
		b = np.array([sx * .700, .545, .612])
		xs = np.linspace(0, 1, 7)
		m.add(element([(a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q + .006 * math.sin(q * math.pi), .622 - .03 * q, .085, .04, .12, 0) for q in xs], 9, kind=CARBON, col=CF, name="pod.vane"))


def _lip(rows, sx, kind, name):
	G = np.stack(rows, 0)
	p = sheet(G, angle=75, kind=kind, col=CF if kind == CARBON else 0x0b0b0d, name=name)
	if p.N[np.argmax(p.P[:, 2]), 2] < 0:
		p.flip()
	return p


def _airbox(m, t, c, k):
	"""The mouth over the driver's head with the roll structure in it, the head's padding, the camera on top, the fin."""
	cols = np.concatenate([np.linspace(4.15, 0, 30), np.linspace(0, 4.15, 30)[1:]])
	sd = np.array([1] * 30 + [-1] * 29)
	uv = np.array([ab.cv(c, -.668, q, s) for q, s in zip(cols, sd)])
	P, N = c.ev(uv), c.nor(uv)
	# closed below: the mouth's floor
	a, b = P[0], P[-1]
	bot = np.stack([np.linspace(b[0], a[0], 14)[1:-1], np.interp(np.linspace(-1, 1, 14)[1:-1], [-1, -.6, 0, .6, 1], [b[1], b[1] + .034, b[1] + .044, a[1] + .034, a[1]]), np.full(12, P[:, 2].mean())], 1)
	R = np.concatenate([P, bot])
	cen = np.array([0, (R[:, 1].max() + R[:, 1].min()) / 2, 0])
	def ring(f, z, lift=0.0):
		return np.c_[R[:, 0] * f, cen[1] + (R[:, 1] - cen[1]) * f + lift, np.full(len(R), z)]
	z0 = -.668
	G = np.stack([ring(.968, z0 - .012), ring(.985, z0 + .002), ring(.972, z0 + .010), ring(.93, z0 + .013), ring(.895, z0 + .005), ring(.87, z0 - .03), ring(.80, z0 - .16, .005)], 0)
	p = sheet(G, closed_v=True, angle=75, kind=ACCENT, name="airbox.lip")
	if p.N[p.P[:, 2] > z0 + .012][:, 2].mean() < 0:
		p.flip()
	m.add(p)
	f = prism(ring(.81, 0, .005)[:, :2], .003, 0, kind=GRILLE, col=0x26272b, name="airbox.filter").move(0, 0, z0 - .150)
	f.UV = f.P[:, :2] / .014
	m.add(f)
	# the roll hoop's blade in the mouth
	m.add(prism(np.array([(-.006, .90), (.006, .90), (.006, 1.10), (-.006, 1.10)]), .07, .002, kind=CARBON, col=CF, name="airbox.blade").move(0, 0, z0 - .045))
	# below the mouth: a bulkhead behind the driver's head, carbon, down into the tub
	low = np.concatenate([bot[::-1], [[-.205, .80, 0], [-.235, .70, 0], [.235, .70, 0], [.205, .80, 0]]])[:, :2]
	m.add(prism(low, .012, .003, kind=CARBON, col=CF, name="airbox.bulkhead").move(0, 0, z0 - .004))
	# the camera on top
	top = c.ev(ab.cv(c, -.80, 0)[None])[0]
	m.add(plate(round_poly([(-.835, top[1] - .02), (-.83, top[1] + .012), (-.775, top[1] + .012), (-.76, top[1] - .02)], .006, 3), .016, .004, kind=CARBON, col=CF, name="airbox.stalk"))
	q = rings([(-.722, .030, .010, 0), (-.728, .046, .017, 0), (-.76, .054, .021, 0), (-.83, .050, .020, 0), (-.875, .032, .014, .001), (-.895, .012, .006, .002)], 20,
		lambda s: np.c_[rrect(2 * s[1], 2 * s[2], s[2] * .9, 4)[:20] + [0, s[3]], np.full(20, s[0])], kind=ACCENT, name="airbox.camera")
	m.add(q.move(0, top[1] + .024, 0))
	for sx in SIDES:
		m.add(cyl(.0105, .008, 14, .002, "z", kind=DARK_GLASS, col=0x07080a, name="airbox.camera").move(sx * .024, top[1] + .024, -.722))
	# the fin on the engine cover's spine
	z = np.linspace(-1.02, -2.05, 24)
	y = np.array([c.ev(ab.cv(c, q, 0)[None])[0, 1] for q in z])
	hi = np.interp(z, [-2.05, -1.98, -1.7, -1.3, -1.02], [.80, .868, .925, .985, y[0] - .006])
	o = np.concatenate([np.stack([z, y - .012], 1), np.stack([z, np.maximum(hi, y - .010)], 1)[::-1]])
	m.add(plate(o, .006, .0018, 2, kind=ACCENT, name="body.fin"))


def _halo(m, t):
	"""The titanium hoop round the driver's head in its fairing, the pillar ahead of it."""
	half = [(.205, .760, -.615), (.222, .835, -.585), (.240, .905, -.48), (.252, .958, -.33), (.247, .988, -.14), (.212, 1.002, .02), (.130, 1.004, .125), (.045, 1.001, .160)]
	pts = np.array(half + [(-x, y, z) for x, y, z in half[::-1]])
	p = spline(pts, 64)
	T = norm(np.gradient(p, axis=0))
	# the section: a flat drop, its nose outwards
	k = 14
	a = np.linspace(0, 2 * math.pi, k, endpoint=False)
	G = []
	for i in range(len(p)):
		o = norm(np.cross(UP, T[i]))
		o = o if o @ (p[i] - np.array([0, 1.0, -.25])) > 0 else -o
		u = norm(np.cross(T[i], o))
		u = u if u[1] > 0 else -u
		w = np.interp(min(i, 63 - i), [0, 6, 20, 31], [.024, .026, .030, .034])
		G.append(p[i] + (np.cos(a) * w * np.where(np.cos(a) < 0, .85, 1.15))[:, None] * o + (np.sin(a) * .0195)[:, None] * u)
	h = outward(loft(np.array(G), True, 70, kind=GLOSS, col=0x101114, name="halo.hoop"))
	m.add(h)
	# the pillar: a thin blade from the hoop's middle down into the scuttle
	foot = t.ev(t.top([(0, .50)]))[0]
	G = []
	for f in np.linspace(0, 1, 12):
		c = (1 - f) ** 2 * np.array([0, 1.001, .150]) + 2 * f * (1 - f) * np.array([0, .955, .270]) + f * f * np.array([0, foot[1] - .01, .485])
		d = norm(2 * (1 - f) * np.array([0, -.046, .12]) + 2 * f * np.array([0, foot[1] - .965, .215]))
		x = np.interp(f, [0, .12, .35, .8, 1], [.030, .0165, .0115, .0125, .022])
		l = np.interp(f, [0, .15, .5, .85, 1], [.030, .032, .034, .040, .062])
		s = np.array([0, d[2], -d[1]])
		G.append(c + (np.cos(a) * l)[:, None] * s + np.stack([np.sin(a) * x, np.zeros(k), np.zeros(k)], 1))
	m.add(outward(loft(np.array(G), True, 70, kind=GLOSS, col=0x101114, name="halo.pillar")))
	m.add(prism(ellipse(.034, .080, 24), .010, .003, axis="y", kind=CARBON, col=CF, name="halo.foot").rot("x", .12).move(0, foot[1] + .003, .487))
	# a coloured blade on the hoop's front and a row of small fins
	e = [i for i in range(20, 44)]
	r = p[e] + np.array([0, .0185, 0])
	o = norm(r * [1, 0, 1] - [0, 0, -.25])
	m.add(strip(r - o * .012, r + o * .016, .0035, kind=ACCENT, name="halo.stripe"))
	for sx in SIDES: # the rear mounts
		c = np.array([sx * .205, .775, -.615])
		m.add(rbox(.060, .022, .095, .008, 2, kind=METAL, col=0x55585e, name="halo.mount").move(*c))
		for dz in (-.030, .030):
			m.add(bolt(c + [0, .011, dz], UP, .011, .005, 8, name="halo.bolt"), lod=1)


def _tail(m, c):
	"""The engine cover's open end: the exhaust in it, the wastegate pipes, the rain light on the crash structure."""
	uv = np.array([[c.U, v] for v in np.linspace(.02 * c.V, .98 * c.V, 90)])
	P, N = c.ev(uv), c.nor(uv)
	b = np.array([0, 0, -1.0])
	rows = [P, P - N * .001 + b * .004, P - N * .006 + b * .005, P - N * .010, P - N * .016 - b * .10]
	p = sheet(np.stack(rows, 0), angle=75, kind=CARBON, col=CF, name="tail.lip")
	if p.N[p.P[:, 2] < -2.12][:, 2].mean() > 0:
		p.flip()
	m.add(p)
	# (dark behind it)
	o = np.c_[P[:, 0] * .93, P[:, 1] - .005]
	m.add(prism(o, .002, 0, kind=MATTE, col=BLACK, name="tail.dark").move(0, 0, -2.02))
	def pipe(x, y, z0, z1, r):
		q = lathe([(z1, r - .004), (z1 - .002, r - .0015), (z1 + .001, r), (z0, r)][::-1], 32, "z", kind=METAL, col=0x9b938a, name="exhaust.pipe")
		i = lathe([(z1, r - .004), (z1 + .02, r - .005), (z0, r - .005)], 32, "z", kind=METAL, col=0x35302c, name="exhaust.pipe")
		for w, inside in ((q, False), (i, True)):
			if ((w.N * w.P * [1, 1, 0]).sum(1).mean() < 0) != inside:
				w.flip()
			C = np.tile(w.col, (len(w.P), 1))
			f = np.clip((z1 + .11 - w.P[:, 2]) / .11, 0, 1)[:, None]
			w.C = C * (1 - f * .55) + f * .55 * lin(0x5b4a6b)
			m.add(w.move(x, y))
		m.add(cyl(r - .004, .004, 24, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(x, y, z0 - .01))
	pipe(0, .535, -1.98, -2.235, .052)
	for sx in SIDES:
		pipe(sx * .062, .468, -2.0, -2.165, .017)
	# the rain light: a block of diodes at the end of the crash structure
	m.add(prism(rrect(.074, .050, .010, 4), .006, .002, kind=GLOSS, col=0x0a0a0c, name="tail.rainback").move(0, .387, -2.3625))
	m.add(led(.064, .040, .040, name="tail.rain").move(0, .387, -2.3465))
	for i in range(4):
		for j in range(3):
			m.add(led(.0135, .0115, .006, name="tail.rain").move(-.0246 + i * .0164, .3730 + j * .014, -2.366))
	m.add(tow_loop((0, .435, -2.23), (0, .35, -1), .045, .055, name="tail.tow"))


def _rear_wing(m, c):
	W = .578
	xs = np.array([-1, -.8, -.4, 0, .4, .8, 1]) * W
	dip = lambda x: -.022 * (1 - (abs(x) / W) ** 2)      # (the main plane sags a little in the middle)
	m.add(element([(x, .925 + dip(x), -1.935, .275, .10, .115, .085) for x in xs], 16, kind=CARBON, col=CF, name="wing.main"))
	m.add(element([(x, .985 + dip(x) * .4, -2.185, .165, .56, .10, .07) for x in xs], 13, kind=ACCENT, name="wing.flap"))
	# the beam wing: two small elements low between the end plates
	m.add(element([(x, .470 - .012 * (1 - (abs(x) / W) ** 2), -2.085, .125, .22, .11, .07) for x in xs], 11, kind=CARBON, col=CF, name="wing.beam"))
	m.add(element([(x, .520 - .012 * (1 - (abs(x) / W) ** 2), -2.190, .110, .48, .10, .07) for x in xs], 11, kind=CARBON, col=CF, name="wing.beam"))
	# end plates: tall in their upper half, a narrow leg down to the diffuser
	o = round_poly([(-1.880, .770), (-1.905, 1.075), (-2.335, 1.108), (-2.352, .800), (-2.318, .640), (-2.300, .325), (-2.180, .305), (-2.060, .420), (-2.045, .660)], [.07, .06, .035, .05, .06, .02, .02, .05, .09], 6)
	slots = [round_poly([(-2.245 - i * .030, 1.076), (-2.245 - i * .030 - .013, 1.077), (-2.262 - i * .030 - .013, .985), (-2.262 - i * .030, .985)], .004, 2) for i in range(3)]
	for sx in SIDES:
		m.add(plate(o, .010, .003, 2, holes=slots, kind=ACCENT, name="wing.end").move(sx * .585))
		m.add(plate(offset_loop(o, -.004), .002, 0, holes=slots, kind=CARBON, col=CF, name="wing.endin").move(sx * .579))
		# a light strip up its trailing edge
		m.add(rbox(.009, .150, .008, .003, 1, kind=GLOSS, col=0x0a0a0c, name="wing.lampback").move(sx * .585, .885, -2.346))
		for i in range(7):
			m.add(led(.0075, .0155, .006, name="wing.lamp").move(sx * .585, .825 + i * .020, -2.3505))
		for z, y in ((-1.99, .930), (-2.12, .945), (-2.225, 1.012), (-2.29, 1.050)):
			m.add(bolt((sx * .5902, y, z), (sx, 0, 0), .010, .003, 8, name="wing.bolt"), lod=1)
		# swan necks from the gearbox up over the leading edge
		q = round_poly([(-1.845, .575), (-1.800, .800), (-1.815, .930), (-1.880, .990), (-2.040, .985), (-2.052, .958), (-1.930, .945), (-1.890, .905), (-1.900, .790), (-1.985, .555)], [0, .10, .07, .05, .008, .008, .04, .04, .08, 0], 5)
		m.add(plate(q, .010, .0035, 2, kind=CARBON, col=CF, name="wing.neck").move(sx * .092))
	# the flap's actuator between the necks
	m.add(rings([(-2.03, .006, .006), (-2.045, .020, .020), (-2.12, .024, .024), (-2.20, .018, .018), (-2.235, .005, .006)], 16, lambda s: np.c_[ellipse(s[1], s[2], 16), np.full(16, s[0])], kind=CARBON, col=CF, name="wing.pod").move(0, 1.010))
	m.add(tie((0, 1.012, -2.21), (0, 1.050, -2.262), .004, name="wing.rod"))
	m.add(plate(round_poly([(-2.06, .930), (-2.05, 1.0), (-2.11, 1.0), (-2.13, .935)], .006, 2), .008, .002, kind=CARBON, col=CF, name="wing.podfoot"))


def _mirrors(m, t):
	k = 32
	def ring(w, h, z, dy=0.0, e=2 / 3.4):
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		return np.c_[w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e, dy + h * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.full(k, z)]
	for sx in SIDES:
		c = np.array([sx * .520, .800, .455])
		rr = [ring(.006, .003, .070), ring(.040, .012, .062), ring(.066, .021, .042), ring(.080, .0265, .014), ring(.0845, .0285, -.014), ring(.0850, .0288, -.034), ring(.0835, .0275, -.040), ring(.0800, .0245, -.038), ring(.0790, .0238, -.030)]
		sh = sheet(np.stack(rr, 0), closed_v=True, angle=70, kind=ACCENT, name="mirror.shell")
		if sh.N[:, 2][sh.P[:, 2] > .04].mean() < 0:
			sh.flip()
		gl = prism(ring(.0795, .0240, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").move(0, 0, -.031)
		tilt = rot("y", sx * .20) @ rot("x", -.04)
		for q in (sh, gl):
			m.add(q.xf(tilt, c))
		# the stalk from the cockpit's shoulder, a vane under the shell down to the pod's edge
		foot = t.ev(t.near((sx * .27, .70, .44))[None])[0]
		p = spline([foot - [sx * .012, .004, 0], foot + [sx * .07, .045, .004], c + [-sx * .095, -.004, .006], c + [-sx * .055, 0, .006]], 12)
		x = np.linspace(0, 1, 12)
		G = []
		a = np.linspace(0, 2 * math.pi, 10, endpoint=False)
		for q, r in zip(p, np.linspace(.022, .017, 12)):
			G.append(q + np.stack([np.zeros(10), np.sin(a) * .0050, np.cos(a) * r], 1))
		m.add(outward(loft(np.array(G), True, 60, kind=SATIN, col=0x0e0f11, name="mirror.arm")))
		q = round_poly([(.485, .640), (.480, .775), (.430, .775), (.400, .628)], .004, 2)
		m.add(plate(q, .0045, .0012, kind=CARBON, col=CF, name="mirror.vane").rot("z", sx * .10, (0, .70, 0)).move(sx * .585))


def _small(m, t, c, k):
	at = lambda s, x, z: (lambda uv: (s.ev(uv)[0], s.nor(uv)[0]))(s.top([(x, z)]))
	for sx in SIDES:
		for x, z in ((.095, 1.33), (.112, 1.05)):
			p, n = at(t, sx * x, z)
			m.add(dzus(p, n, .006, name="small.dzus"), lod=1)
		for z in (1.63, 1.57):
			for y in (.36, .30):
				uv = t.side([(z, y)], sx)
				m.add(dzus(t.ev(uv)[0], t.nor(uv)[0], .006, name="small.dzus"), lod=1)
		for z in (-.95, -1.02):
			for col in (1.4, 3.2, 5.2, 6.8):
				uv = ab.cv(c, z, col, sx)[None]
				m.add(dzus(c.ev(uv)[0], c.nor(uv)[0], .006, name="small.dzus"), lod=1)
		for z in np.linspace(.45, -.80, 6):
			for d in (-.32, .32):
				uv = ab.cv(c, z, 7.62 - .5 * max(0, -z - .5) + d, sx)[None]
				m.add(dzus(c.ev(uv)[0], c.nor(uv)[0], .0055, name="small.dzus"), lod=1)
		# aerials
		p, n = at(t, sx * .135, .64)
		m.add(cyl(.010, .010, 12, .003, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .003, p[2]))
		m.add(tube([p, p + [0, .075, -.03]], [.0026, .0013], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))
	# the kill switch and the neutral button beside the hatch: decals; the fuel coupling on the left of the engine cover
	uv = ab.cv(c, -.76, 6.45, 1)[None]
	m.add(filler(c.ev(uv)[0], c.nor(uv)[0], .032, name="small.filler"))
	# the jack's socket under the gearbox's end is hidden; the starter's hole in the crash structure's side
	m.add(cyl(.014, .008, 16, .002, "x", kind=METAL, col=0xc0392b, name="small.starter").move(.066, .385, -2.20))


# =============================================================================
# wheels and suspension
# =============================================================================

def wheel(m, c, R, W, front, i):
	"""Slick on a black ten-spoke rim behind an aero ring; red caliper; the drum with its brake duct; wishbones."""
	sx = 1 if c[0] > 0 else -1
	rr = R * .665
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	xd = h - .118
	rd = rr - .058
	spin = wheels.tyre(R, W, rr, 64) + spoked(W, rr, 10, face=.034, dish=.022, lip=0x8f1a14, nut=0xb3261e if sx > 0 else 0x1f4fae)
	spin += cover(W, rr, rr * .70, rr - .0125, col=0x0c0d0f, ring=(rr * .885, rr * .925, 0xffffff, ACCENT), dome=.007, x=.027)
	spin += wheels.disc(rd, xd, 30, 44)
	for p in spin:
		if p.name in ("wheel.tyre",):
			p.name = "wheel.tyre"
		m.add(p.xf(turn, c), bone=SPIN0 + i)
	phi = 180 if front else 0
	up = wheels.caliper(rd, xd, phi if sx > 0 else 180 - phi, 0xe2231a, 30)
	# the drum that closes the wheel's inside, with the duct's mouth ahead of it
	x1 = -h + .010
	drum = lathe([(xd - .030, rr - .040), (xd - .060, rr - .034), (x1 + .022, rr - .034), (x1 + .004, rr - .044), (x1, rr - .062), (x1 - .002, .075), (x1 + .010, .06)], 34, "x", kind=CARBON, col=CF, name="hub.drum")
	if drum.N[:, 0].mean() > 0:
		drum.flip()
	up.append(drum)
	up.append(cyl(.062, .085, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(x1 + .03))
	G = []
	for f in np.linspace(0, 1, 7): # the scoop: from the drum's face forward, its mouth ahead
		z = -.02 + .185 * f
		w, hh = .030 + .010 * f, .050 + .032 * f
		G.append(np.c_[x1 - .022 - .010 * f + ellipse(w, 1, 20)[:, 0], .010 + ellipse(1, hh, 20)[:, 1], np.full(20, z)])
	G = np.array(G)
	inn = lambda q, f: q.mean(0) + (q - q.mean(0)) * f
	rows = np.concatenate([G, [inn(G[-1], .97) + [0, 0, .004], inn(G[-1], .90) + [0, 0, .002], inn(G[-1], .84) - [0, 0, .03]]])
	sc = sheet(rows, closed_v=True, angle=70, kind=CARBON, col=CF, name="hub.scoop")
	if ((sc.P - G.mean((0, 1))) * sc.N)[: 20 * 6].sum() < 0:
		sc.flip()
	up.append(sc)
	v = inn(G[-1], .86)
	d = prism(v[:, :2], .002, 0, kind=MATTE, col=BLACK, name="hub.scoop").move(0, 0, v[0, 2] - .03)
	up.append(d)
	o = round_poly([(-.040, -.140), (.040, -.140), (.046, .02), (.026, .140), (-.026, .140), (-.046, .02)], .014, 3)
	up.append(prism(o, .040, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(x1 - .006))
	fwd = np.diag([1.0, 1, 1]) if sx > 0 else np.diag([1.0, 1, -1]) # (the scoop looks ahead on both sides)
	for p in up:
		if p.name == "hub.scoop":
			p.xf(fwd)
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	arms(m, c, W, front, i, sx)


def arms(m, c, W, front, i, sx):
	b = UPRIGHT0 + i
	z = c[2]
	xo = abs(c[0]) - W / 2 - .012
	P = lambda x, y, zz: (sx * x, y, zz)
	ball = lambda q: m.add(wheels.uvball(q, .015, b))
	if front:
		top, low = P(xo, .462, z), P(xo + .004, .222, z)
		for zi, xi, yi in ((z + .245, .125, .415), (z - .245, .160, .470)):
			arm(m, P(xi, yi, zi), top, .0175, b)
		for zi, xi, yi in ((z + .255, .100, .245), (z - .300, .135, .262)):
			arm(m, P(xi, yi, zi), low, .0195, b)
		arm(m, P(.120, .488, z - .01), P(xo - .055, .240, z + .004), .0135, b, .8, col=0x141518)      # the push rod
		arm(m, P(.105, .300, z + .135), P(xo, .300, z + .105), .0135, b, .5)                         # the steering's
		ball(top); ball(low); ball(P(xo, .300, z + .105))
	else:
		top, low = P(xo + .01, .470, z + .01), P(xo + .014, .225, z)
		for zi, xi, yi in ((z + .29, .14, .445), (z - .26, .105, .430)):
			arm(m, P(xi, yi, zi), top, .0185, b)
		for zi, xi, yi in ((z + .34, .16, .205), (z - .24, .11, .215)):
			arm(m, P(xi, yi, zi), low, .0205, b)
		arm(m, P(.115, .520, z + .06), P(xo - .05, .245, z + .02), .0140, b, .8, col=0x141518)
		arm(m, P(.115, .300, z - .19), P(xo + .01, .300, z - .115), .0125, b, .5)
		rod(m, P(.10, c[1] - .015, z), P(xo + .02, c[1], z), .021, b, METAL, 0x34363b, 12, "arm.shaft")
		boot(m, P(.335, c[1] - .010, z), sx, True, BODY, .9)
		boot(m, P(xo - .035, c[1] - .003, z), sx, False, b, .9)
		ball(top); ball(low)
	# the wheel's tethers and a brake line along the arms
	a, e = np.array(P(.17 if front else .15, .455, z - .10)), np.array(P(xo - .01, .440, z - .02))
	q = tube([a, (a + e) / 2 - [0, .006, 0], e], .0035, 6, kind=MATTE, col=0x111113, name="arm.line")
	q.bone = BODY
	q.blend(b, a, e)
	m.add(q, lod=1)

"""sarthe_inside.py: the Sarthe's cabin: the lining, a carbon tub with side boxes, a low dash with its screens, the rectangular wheel,
the seat with its head wings, the bulkhead, a net, switches."""
import math
import numpy as np
from lib import *
import atlas
import cabin
import cockpit
import surf
import sarthe_body as sb
from aero import *
from pieces import *

SIDES = (1, -1)


def inside(m, s, c, rg, k):
	_lining(m, c, k)
	_tub(m, s)
	_dash(m, s, c, rg)
	cockpit.steering_wheel(m, rg, [(0, .080), (.088, .080), (.112, .074), (.118, .050), (.098, .026), (.096, -.022), (.112, -.050), (.112, -.080), (.090, -.092), (0, -.092)])
	n = len(m.parts)
	cockpit.seat(m, rg)
	for p in m.parts[n:]: # (its lower end lies in the floor)
		p.P[:, 1] = np.maximum(p.P[:, 1], .134)
	cockpit.pedals(m, rg)
	_head(m, rg)
	_things(m, s, c, rg)


def _u(c, z):
	return np.interp(-np.asarray(z, float), [-q[0] for q in sb.CAB], c.u)


def _lining(m, c, k):
	e = c.V
	reg = np.array([(_u(c, 1.05), a) for a in np.linspace(.05, e - .05, 40)] + [(_u(c, -.80), a) for a in np.linspace(e - .05, .05, 40)])
	cabin.lining(m, c, [k.screen] + k.side, reg, .022, SATIN, 0x131417)
	# the frames beside the windscreen and round the roof: carbon mouldings with a soft edge
	for sx in SIDES:
		uv = c.top([(sx * x, z) for x, z in spline([(.492, .58), (.488, .42), (.458, .27), (.408, .09), (.376, -.10), (.366, -.32), (.352, -.60)], 26)])
		P, N = c.ev(uv), c.nor(uv)
		m.add(tube(P - N * .036, .0165, 10, kind=SATIN, col=0x0f1012, name="cabin.frame"))
	p = [c.ev(c.top([(x, -.55)]))[0] - [0, .042, 0] for x in np.linspace(.30, -.30, 13)]
	m.add(tube(np.array(p), .020, 10, kind=SATIN, col=0x0f1012, name="cabin.frame"))


def _tub(m, s):
	"""The tub under the cabin's opening: its broad sills, walls, floor; the footwell."""
	uv = sb.cab_hole(s)[::2]
	P, N = s.ev(uv), s.nor(uv)
	n = len(P)
	a = np.arctan2(P[:, 0] / .455, (P[:, 2] - .06) / .85)
	o = norm(P * [1, 0, 1] - [0, 0, .06])
	S = lambda w, z0, z1, y, e: np.stack([w * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.broadcast_to(y, (n,)), (z0 + z1) / 2 + (z1 - z0) / 2 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e], 1)
	rows = [P + o * .085 + UP * .040, P + o * .030 + UP * .050, P - o * .010 + UP * .040, P - o * .030 + UP * .010, P - o * .036 - UP * .060, S(.405, -.76, .80, .40, .60), S(.395, -.74, .78, .20, .55), S(.36, -.70, .74, .128, .55), S(.20, -.5, .5, .124, .7)]
	w = sheet(np.stack(rows, 0), closed_v=True, angle=60, kind=SATIN, col=0x16171a, name="tub.wall")
	if ((np.array([0, .55, .05]) - w.P) * w.N * [1, 0, 1])[np.abs(w.P[:, 1] - .4) < .1].sum() < 0:
		w.flip()
	q = w.UV[w.T].mean(1) * [len(rows) - 1, n]
	front = np.cos(a) > .80
	j = np.floor(q[:, 1] * (n - 1) / n + 1e-6).astype(int) % n
	w.T = w.T[~(front[j] & front[(j + 1) % n] & (q[:, 0] > 4) & (q[:, 0] < 7))]
	m.add(w)
	m.add(lay(rrect(.78, 1.5, .10, 4), .005, 0, kind=SATIN, col=0x101113, name="tub.floor").move(0, .124, .03))
	G = []
	for z, hw, y0, y1 in ((.62, .315, .122, .560), (.80, .315, .122, .550), (1.02, .30, .124, .510), (1.20, .27, .128, .470), (1.26, .26, .130, .460)):
		G.append(np.c_[round_poly([(hw, y0), (hw, y1), (-hw, y1), (-hw, y0)], .06, 4), np.full(20, z)])
	f = sheet(np.array(G), closed_v=True, angle=60, kind=SATIN, col=0x0e0f11, name="tub.footwell")
	if (f.N * ([0, .33, 0] - f.P) * [1, 1, 0]).sum() < 0:
		f.flip()
	m.add(f)
	m.add(prism(G[-1][:, :2], .004, 0, kind=MATTE, col=0x1f2023, name="tub.bulkhead").move(0, 0, 1.262))
	# behind the driver: a carbon bulkhead with a small window's frame, up to the roof
	o = round_poly([(.40, .13), (.50, .62), (.44, .86), (.30, .975), (-.30, .975), (-.44, .86), (-.50, .62), (-.40, .13)], [.03, .10, .10, .10, .10, .10, .10, .03], 5)
	m.add(prism(o, .012, .003, kind=CARBON, col=0x1a1b1e, name="tub.back").move(0, 0, -.742))
	for x in (-.30, .30):
		for y in (.30, .52, .74):
			for q in bolt((x, y, -.7355), (0, 0, 1), .010, .004, 8, name="tub.bolt"):
				m.add(q, lod=1)


def _dash(m, s, c, rg):
	z_of = lambda x: -.24 * (abs(x) / .5) ** 2.4
	y_of = lambda x: .020 * (abs(x) / .5) ** 2
	prof = [(.500, .470), (.462, .520), (.448, .585), (.452, .628), (.470, .650), (.505, .659), (.62, .660), (.80, .640), (.93, .610)]
	cabin.sweep(m, prof, np.linspace(-.50, .50, 29), z_of, y_of, MATTE, 0x131416, "dash.board")
	# its lower half in carbon, a bright line between
	xs = np.linspace(-.40, .40, 21)
	F = lambda dz, y: np.stack([xs, np.array([y + y_of(x) for x in xs]), np.array([dz + z_of(x) for x in xs])], 1)
	m.add(strip(F(.4445, .585), F(.4570, .522), .004, kind=CARBON, col=CF, name="dash.panel"))
	m.add(tube(F(.4430, .588), .0022, 6, kind=ACCENT, name="dash.line"))
	cockpit.pod(m, (0, .6950, .455), .22)
	# two more screens low on its sides: maps of the car (still pictures from the atlas)
	for sx in SIDES:
		cockpit.switches(m, (sx * .275, .578, .352), (-sx * .42, .34, -.84), sx, arm=False)
		m.add(tube([(sx * .285, .56, .365), (sx * .30, .55, .43)], .012, 8, kind=METAL, col=0x3b3d42, name="dash.arm"))
		# vents at its ends
		x = .405
		p = np.array([sx * x, .612, .4465 + z_of(x)])
		n = norm(np.array([-sx * .55, .12, -1.0]))
		Fm = frame(n)
		m.add(cyl(.030, .018, 26, .004, "z", kind=SATIN, col=0x1d1e21, name="dash.vent", caps=(False, True)).xf(Fm, p))
		m.add(cyl(.024, .002, 24, 0, "z", kind=MATTE, col=BLACK, name="dash.vent").xf(Fm, p + n * .0088))
		for i in (-1, 0, 1):
			m.add(rbox(.044, .003, .010, .001, 1, kind=SATIN, col=0x2a2c30, name="dash.vent").move(0, i * .012, .010).xf(Fm, p))
	# the rear view: a screen under the roof
	cabin.inside_mirror(m, (0, .962, .060), .19, .042, .16, (0, .034, .025))


def _head(m, rg):
	"""The seat's head wings: a cushioned shell round the helmet, open ahead."""
	h = rg["head"]
	half = [(.196, -.015, .100), (.205, -.012, .02), (.200, -.008, -.080), (.150, -.004, -.165), (0, 0, -.190)]
	p = spline(np.array(half + [(-x, y, z) for x, y, z in half[-2::-1]]) + h, 40)
	T = norm(np.gradient(p, axis=0))
	G = []
	for i, (q, d) in enumerate(zip(p, T)):
		o = norm(np.cross(UP, d))
		f = min(i, 39 - i)
		w, hh = np.interp(f, [0, 1, 4, 14, 20], [.012, .030, .042, .050, .055]), np.interp(f, [0, 1, 5, 14, 20], [.050, .100, .150, .185, .200])
		s = rrect(w, hh, min(w, hh) * .40, 3)
		G.append(q + s[:, :1] * o + s[:, 1:] * UP - UP * .020)
	m.add(outward(loft(np.array(G), True, 75, kind=FABRIC, col=0x1c1d21, name="seat.wings")))
	# its carbon back, and two struts to the bulkhead
	m.add(rbox(.34, .26, .016, .008, 2, kind=CARBON, col=CF, name="seat.back").move(0, h[1] - .02, h[2] - .206))
	for sx in SIDES:
		m.add(tube([(sx * .10, h[1] - .02, h[2] - .20), (sx * .12, h[1] - .02, -.742)], .012, 10, kind=METAL, col=0x3b3d42, name="seat.strut"))


def _things(m, s, c, rg):
	# the extinguisher across the floor under the knees, a box of electronics on the left, the drink's tube
	b = lathe([(.17, 0), (.168, .02), (.150, .042), (.125, .050), (-.14, .050), (-.16, .040), (-.168, .02), (-.17, 0)], 28, "x", kind=GLOSS, col=0xc21a12, angle=50, name="kit.bottle")
	m.add(out_of(b, lambda P: P * [1, 0, 0]).move(0, .185, .46))
	for x in (-.09, .09):
		m.add(cyl(.0525, .016, 28, .001, "x", kind=METAL, col=0x9a9da3, name="kit.strap", bseg=1, caps=(False, False)).move(x, .185, .46))
	for sx, z, l, reg, h in ((1, -.12, .30, atlas.BOX_LABEL, .16), (-1, -.05, .24, atlas.BOX_LABEL, .13)):
		m.add(rbox(.085, h, l, .010, 2, kind=SATIN, col=0x2a2c31, name="kit.box").move(sx * .335, .128 + h / 2, z))
		m.add(cockpit.label(.062, .036, reg, name="kit.boxlabel").rot("x", -math.pi / 2).rot("y", -sx * math.pi / 2).move(sx * .335, .1292 + h, z))
		for i in range(3):
			p = np.array([sx * (.312 + i * .022), .128 + h * .6, z + l / 2])
			m.add(cyl(.0095, .018, 14, .002, "z", kind=METAL, col=(0x9a9da3, 0xc89b2a, 0x9a9da3)[i], name="kit.plug").move(*p))
			m.add(tube(spline([p, p + [0, .01, .06], p + [sx * .02, .10, .16], p + [sx * .01, .20, .30]], 10), .005, 6, kind=MATTE, col=0x0f1011, name="kit.cable"), lod=1)
	# door handles and their straps on the sills, a net's hooks, a lamp under the roof
	for sx in SIDES:
		uv = c.side([(q, .690) for q in np.linspace(-.06, -.24, 7)], sx)
		P, N = c.ev(uv), c.nor(uv)
		p = P - N * .034
		p[1:-1] -= N[1:-1] * .022
		m.add(tube(spline(p, 16), .0085, 8, flat=.6, kind=FABRIC, col=0xb8e62a, name="kit.strapdoor"))
		q = c.ev(c.side([(.16, .690)], sx))[0]
		m.add(rbox(.012, .024, .060, .004, 1, kind=SATIN, col=0x25272b, name="kit.latch").move(q[0] - sx * .034, q[1], q[2]))
	m.add(rbox(.07, .012, .045, .005, 1, kind=SATIN, col=0x1d1e21, name="cabin.lamp").move(.12, c.ev(c.top([(.12, -.12)]))[0, 1] - .030, -.12))
	m.add(tube(spline([(-.24, .52, -.42), (-.23, .66, -.42), (-.15, .745, -.40), (-.055, .762, -.405)], 12), .0045, 6, kind=MATTE, col=0x2c5aa8, name="kit.tube"), lod=1)

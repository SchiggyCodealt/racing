"""vortex_inside.py: the Vortex's cabin: the driver alone in the middle, half lying: a carbon tub under a dark lining, a long low
dash with the display on a beam, panels at both hands and overhead, the hoop and the head's cushions behind."""
import math
import numpy as np
from lib import *
import surf
import cabin
import cockpit
import atlas
import vortex_body as vb
from vortex_ext import atlas_sign
from thunder_inside import under
from pieces import *
from thunder_kit import *

LINING = 0x1d1e22
STITCH = 0xff6b1a
REGION = [(0, 1.105), (.28, 1.095), (.45, 1.040), (.530, .930), (.545, .45), (.541, .10), (.527, -.30), (.503, -.60), (.470, -.752), (0, -.770)]


def inside(m, s, c, rg):
	region = vb.closed_top(s, vb.mirrored(REGION), .04)
	cabin.lining(m, s, c.windows(), region, .018, kind=FABRIC, col=LINING)
	_tub(m, s)
	_dash(m, s, rg)
	cockpit.steering_wheel(m, rg)
	cockpit.seat(m, rg)
	cockpit.pedals(m, rg)
	_behind(m, s, rg)
	_kit(m, rg)


def _tub(m, s):
	zs = np.array([1.05, .85, .60, .40, .20, .0, -.20, -.40, -.60, -.765])
	for sx in (1, -1):
		G = []
		for z in zs:
			xt = np.interp(-z, [-1.05, -.93, -.45, -.1, .30, .60, .765], [.50, .528, .543, .539, .525, .501, .466])
			t = under(s, sx * xt, z, .019)
			f = np.interp(-z, [-1.05, -.6, .4, .765], [.33, .47, .47, .43])
			G.append([t, (sx * (f + .035), t[1] - .050, z), (sx * (f + .030), .46, z), (sx * (f + .010), .30, z), (sx * (f - .010), .16, z), (sx * (f - .04), .094, z)])
		m.add(up_to(sheet(np.array(G), angle=50, kind=CARBON, col=0x202227, name="door.card"), [-sx, 0, 0]))
		# a cushion for the elbow with a seam in the car's colour, a strap, the handle
		m.add(rbox(.030, .085, .40, .014, 2, kind=FABRIC, col=LINING, name="door.pad").rot("z", sx * .06).move(sx * .492, .515, -.13))
		m.add(tube([(sx * .4765, .535, .050), (sx * .4765, .535, -.31)], .0014, 5, kind=FABRIC, col=STITCH, name="door.stitch"))
		m.add(tube(spline([(sx * .492, .425, .10), (sx * .462, .415, .07), (sx * .462, .405, -.04), (sx * .492, .410, -.07)], 14), .010, 8, flat=.35, kind=FABRIC, col=STITCH, name="door.strap"))
	m.add(lay(np.array([(.30, 1.38), (.33, 1.05), (.46, .60), (.46, -.75), (-.46, -.75), (-.46, .60), (-.33, 1.05), (-.30, 1.38)]), .006, 0, kind=CARBON, col=0x1d1f22, name="cabin.floor").move(0, .090))
	# the footwell
	st = [(.72, .47, .090, .550), (.95, .37, .090, .540), (1.12, .30, .094, .500), (1.38, .27, .100, .440)]
	G = np.stack([np.c_[round_poly([(w, y0), (w, y1), (-w, y1), (-w, y0)], .05, 4), np.full(20, z)] for z, w, y0, y1 in st], 0)
	m.add(away(sheet(G, closed_v=True, angle=60, kind=MATTE, col=0x1b1c1f, name="cabin.footwell"), [0, .32, 0], (1, 1, 0), True))
	m.add(prism(G[-1][:, :2], .004, 0, kind=MATTE, col=0x1f2023, name="cabin.footwell").move(0, 0, 1.382))


def _dash(m, s, rg):
	"""A long shelf from the windscreen's foot, its near edge a carbon beam that carries the display."""
	xs = np.linspace(-.520, .520, 31)
	ax = np.abs(xs)
	b = spline(vb.WINDSCREEN[0], 60)
	zb = np.interp(ax, b[:, 0], b[:, 1]) + .020
	zr = .500 - .100 * (ax / .52) ** 2.4
	zb = np.maximum(zb, zr + .06)
	yb = np.array([under(s, x, z, .028)[1] for x, z in zip(xs, zb)])
	yt = .634 + .006 * np.cos(xs * 5)
	yt = np.minimum(yt, yb + .02)
	low = np.full(31, .515)
	mid = lambda t: (yb * (1 - t) + yt * t - .022 * math.sin(t * math.pi), zb * (1 - t) + (zr + .045) * t)
	rows = [np.stack([xs, yb, zb], 1)] + [np.stack([xs, *mid(t)], 1) for t in (.25, .5, .75)] + [np.stack([xs, yt, zr + .045], 1), np.stack([xs, yt + .004, zr + .022], 1), np.stack([xs, yt - .004, zr + .004], 1), np.stack([xs, yt - .020, zr - .004], 1),
		np.stack([xs, yt * .4 + low * .6, zr + .002], 1), np.stack([xs, low, zr + .024], 1), np.stack([xs, low + .008, zr + .22], 1)]
	p = up_to(sheet(np.stack(rows[:6], 0), angle=55, kind=FABRIC, col=0x141518, name="dash.shelf"), [0, 1, -.3])
	q = up_to(sheet(np.stack(rows[5:], 0), angle=55, kind=CARBON, col=0x1a1b1f, name="dash.beam"), [0, .2, -1])
	m.add([p, q])
	for sx in (1, -1):
		k = [i for i in range(31) if xs[i] * sx > .13]
		m.add(tube(np.stack([xs[k], yt[k] + .0045, zr[k] + .024], 1), .0014, 5, kind=FABRIC, col=STITCH, name="dash.stitch"))
	cockpit.pod(m, (0, .668, .462), .22)
	# the car's name along the beam on the left, vents at both ends
	r_ = atlas_sign("name")
	z = lambda x: .500 - .100 * (abs(x) / .52) ** 2.4
	lx = np.linspace(.475, .275, 9)
	uv = np.array([[(r_[0] + (r_[1] - r_[0]) * k, r_[3 if e == 0 else 2]) for k in np.linspace(0, 1, 9)] for e in (0, 1)])
	face = lambda y: np.stack([lx, np.full(9, y), [z(x) - .0065 for x in lx]], 1)
	q = sheet(np.stack([face(.560), face(.5985)], 0), uv=uv, kind=MATTE, col=0x1a1b1f, name="dash.name")
	q.tex = True
	m.add(up_to(q, [0, 0, -1]))
	from thunder_inside import _vent
	for x in (-.27, -.40):
		_vent(m, (x, .578, z(x) - .010), .028)
	# panels at the hands, one overhead
	for sx in (1, -1):
		cockpit.switches(m, (sx * .418, .500, .285), (-sx * .74, .50, -.45), sx)
	r = under(s, 0, -.17, .030)
	o = r + [0, -.010, 0]
	Q = Model()
	n = norm(np.array([0, -.88, -.47]))
	Q.add(prism(rrect(.17, .070, .012, 4), .016, .004, seg=2, kind=CARBON, col=CF, name="switch.panel").move(0, 0, -.008))
	for i in range(5):
		cockpit._toggle(Q, -.060 + i * .030, .012, up=i % 2 == 0, guard=i == 2, col=0xb9bdc4)
	for i, col in enumerate((0xd02a1e, 0x2f9e44, 0x1c7ed6, 0xf0a000)):
		Q.add(cyl(.0070, .008, 14, .002, "z", kind=GLOSS, col=col, name="switch.button").move(-.045 + i * .030, -.018, .004))
	F = frame(n, (0, 0, 1))
	for q in Q.parts:
		m.add(q.xf(F, o))


def _behind(m, s, rg):
	# the wall to the engine, as high as the cabin; the hoop before it; cushions beside and behind the helmet
	xs = np.linspace(.455, -.455, 25)
	top = np.array([under(s, x, -.755, .019) for x in xs])
	o = np.concatenate([[(.43, .092)], top[::-1][:, :2][::-1], [(-.43, .092)]])
	m.add(prism(o, .006, 0, kind=CARBON, col=0x191a1e, name="cabin.wall").move(0, 0, -.758))
	P = lambda x, z, d=.044: under(s, x, z, d)
	z = -.690
	hoop = [(.415, .10, z), (.440, .50, z)] + [P(x, z) for x in (.440, .385, .30, .18, 0, -.18, -.30, -.385, -.440)] + [(-.440, .50, z), (-.415, .10, z)]
	cabin.cage(m, [hoop, [(.43, .33, z), (-.43, .33, z)], [(.36, .80, z), (-.36, .80, z)]], .0165, 0x2b2d31, SATIN, .06, 10)
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	B = np.stack([[1.0, 0, 0], u, -f], 1)
	h = hip + u * .735
	m.add(rbox(.26, .20, .050, .022, 3, kind=FABRIC, col=LINING, name="seat.head").xf(B, h - f * .170))
	for sx in (1, -1):
		m.add(rbox(.050, .17, .20, .022, 3, kind=FABRIC, col=LINING, name="seat.head").xf(B, h - f * .075 + np.array([sx * .188, 0, 0])))
		m.add(tube([h - f * .165 + u * .085 + np.array([sx * .188, 0, 0]), h + f * .015 + u * .085 + np.array([sx * .188, 0, 0])], .0014, 5, kind=FABRIC, col=STITCH, name="seat.stitch"))
		m.add(rbox(.020, .24, .28, .008, 2, kind=CARBON, col=0x1f2124, name="seat.wing").xf(B, h - f * .090 - u * .01 + np.array([sx * .222, 0, 0])))
		m.add(tube([h - f * .10 + np.array([sx * .230, -.03, 0]), (sx * .40, .72, z)], .013, 8, kind=SATIN, col=0x2b2d31, name="seat.brace"))


def _kit(m, rg):
	"""Under the driver's legs and beside them: the extinguisher across the floor, a drinking tube, a loom."""
	t = Model()
	cockpit.kit(t, rg)
	for q in t.parts:
		if q.P[:, 0].mean() < 0 and q.name != "kit.pipe":
			m.add(q.move(-.075, -.035, .08))
	m.add(rbox(.10, .075, .19, .008, 2, kind=SATIN, col=0x2a2c31, name="kit.box").move(.372, .135, .16))
	m.add(cockpit.label(.075, .042, atlas.BOX_LABEL, name="kit.boxlabel").rot("x", -math.pi / 2).rot("y", math.pi).move(.372, .1732, .16))
	for sx in (1, -1):
		for k in range(3):
			a = np.array([sx * (.43 + .008 * k), .455 - .014 * k, .31])
			m.add(tube(spline([a, a + [sx * .005, -.05, .05], a + [0, -.04, .16], a + [-sx * .05, .02, .26]], 12), .0045 - .0008 * k, 6, kind=MATTE, col=(0x111113, 0xb8501a, 0x1c1d20)[k], name="kit.cable"), lod=1)

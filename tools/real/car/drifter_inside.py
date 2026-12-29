"""drifter_inside.py: the Drifter's cabin: a bare shell with a cage, a slim dash with a display, a console with switches, the tall
sequential lever and the hydraulic handbrake, the co-driver's empty seat, the spare wheel in the back."""
import math
import numpy as np
from lib import *
import cabin
import cockpit
import rally
import surf
from rally import SHELL, _panel
from pieces import *
import drifter_body as qb
from drifter_body import SH, BE
from quadra_inside import _vent

DASH = 0x17181b


def inside(m, s, c, rg):
	_shell(m, s, c)
	_dash(m, rg)
	_things(m, rg)


def _shell(m, s, c):
	z1, z0 = .830, -1.915
	v0 = s.col[BE] - .012
	e = lambda z: s.line(SH, z, z - .001, 1, 2)[0][0]
	a, b = e(z1), min(e(-1.830), s.U)
	U = np.linspace(0, s.U, 400)
	mid = np.interp(-z0, -s.ev(np.stack([U, np.full(400, s.V / 2)], 1))[:, 2], U)
	n = 40
	k = np.linspace(-1, 1, n)
	rear = b + (mid - b) * (1 - np.abs(k) ** 2.5)
	reg = np.concatenate([np.c_[np.linspace(a, b, n), np.full(n, v0)], np.c_[rear, np.linspace(v0, s.V - v0, n)][1:-1], np.c_[np.linspace(b, a, n), np.full(n, s.V - v0)], np.c_[np.full(n, a), np.linspace(s.V - v0, v0, n)][1:-1]])
	cabin.lining(m, s, c.windows(), reg, .020, kind=SATIN, col=0x6d6f74)
	roof = s.top(rally.densify([(-.47, .02), (.47, .02), (.47, -1.46), (-.47, -1.46)], .04))
	for p in surf.trim(s, only=roof, offset=-.026, flange=None, tol=.002, hmin=.04, hmax=.14, edge_hmax=.12, kind=MATTE, col=0x2b2c30, name="cabin.head"):
		m.add(p.flip(), lod=2)
	rally.floor(m, x=.805, z1=1.02, z0=-.880, y=.222, foot=.485, wheel=.838, back=.470)
	x = np.linspace(-.82, .82, 7)
	_panel(m, [[(a, .470, z) for a in x] for z in np.linspace(-.905, -1.885, 7)], (0, 1, 0), name="cabin.boot")
	_panel(m, [[(a, y, -1.880 - .02 * (y - .47)) for a in x * .965] for y in np.linspace(.465, 1.010, 5)], (0, 0, 1), name="cabin.boot")
	for y in (.62, .80): # pressed beads in the tailgate
		m.add(tube([(-.62, y, -1.884), (.62, y, -1.884)], .008, 6, kind=SATIN, col=SHELL, name="cabin.boot"), lod=2)
	for sx in (1, -1):
		rally.inner_arch(m, qb.REAR, .480, .560, .86, sx)
		rail = lambda d: [(.797, .895 + d), (.790, .917 + d), (.758, .929 + d), (.747, .948 + d), (.750, .972 + d), (.774, .978 + d)]
		rally.door_card(m, .806, -.556, .740, .252, .912, sx, rail=rail(-.028))
		rally.door_card(m, .812, -1.700, -.566, .252, .942, sx, rail=rail(.012), handle=False, col=SHELL, name="door.rear")
		_panel(m, [[(sx * a, y, z) for a, z in ((.806, -1.698), (.770, -1.800), (.735, -1.890))] for y in np.linspace(.465, .985, 5)], (-sx, 0, 0), name="door.rear")
		m.add(rbox(.10, .09, 1.70, .02, 2, kind=SATIN, col=SHELL, name="cabin.sill").move(sx * .805, .252, -.05), lod=2)
	rally.cage(m, -.600, [(.700, .27), (.705, .92), (.572, 1.318), (0, 1.352)], [(.552, 1.288, .070)], [(.700, .960, .690), (.710, .28, .760)], (.560, .640, -1.560), col=0xdedfe0, x_door=.735, arch=.045)
	cabin.cage(m, [[(.540, 1.255, -.735), (-.560, .800, -1.500)], [(-.540, 1.255, -.735), (.560, .800, -1.500)]], r=.017, col=0xdedfe0, kind=GLOSS)


def _dash(m, rg):
	xs = np.linspace(-.780, .780, 25)
	prof = [(.840, .925), (.820, .940), (.700, .950), (.560, .950), (.480, .943), (.440, .926), (.424, .900), (.430, .865), (.462, .795), (.476, .775), (.540, .700), (.560, .690), (.760, .680)]
	# (lower before the co-driver: the top swings down a little to his side)
	cabin.sweep(m, prof, xs, z_of=None, y_of=None, kind=MATTE, col=DASH, angle=50)
	for sx in (1, -1):
		o = np.array(prof)
		v, f = tri2d(o if np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1]) > 0 else o[::-1])
		p = Part(np.c_[np.full(len(v), sx * .780), v[:, 1], v[:, 0]], f, angle=40, kind=MATTE, col=DASH, name="dash.board")
		if p.N[:, 0].mean() * sx < 0:
			p.flip()
		m.add(p, lod=2)
	# an orange seam along its edge
	m.add(tube([(x, .9275, .4395) for x in np.linspace(-.775, .775, 9)], .0022, 5, kind=ACCENT, name="dash.seam"))
	# ---- the display behind the wheel, shift lights over it
	cockpit.pod(m, (.290, .985, .455), .20)
	# ---- the console: a slab down from the dash with the switches, a round pair of gauges, fuses
	F2 = rally.facing(.24, .20)
	c2 = np.array([-.030, .800, .410])
	at2 = lambda x, y, z=0.0: c2 + F2 @ np.array([x, y, z])
	m.add(prism(round_poly([(-.105, -.190), (.105, -.190), (.135, .100), (-.135, .100)], .022, 5), .060, .008, seg=2, kind=SATIN, col=0x141518, name="dash.stack").xf(F2, at2(0, -.010, -.034)), lod=2)
	m.add(prism(round_poly([(-.094, -.180), (.094, -.180), (.121, .088), (-.121, .088)], .016, 5), .004, .001, bottom=False, kind=CARBON, col=CF, name="dash.stack").xf(F2, at2(0, -.010, -.004)))
	cockpit.switches(m, at2(0, .010, .012), F2[:, 2], -1, arm=False)
	for x, k in ((-.048, 2), (.048, 4)):
		rally.dial(m, at2(x, -.120, .004), F2, .030, k)
	# ---- the co-driver's side: the distance counter on a stalk, a grab bar, round vents
	F3 = rally.facing(.12, -.12)
	c3 = np.array([-.385, .995, .520])
	rally.box(m, c3, (.215, .080, .040), F3, 0x141518, region=TRIP(), lw=.190, name="dash.trip")
	m.add(tube([c3 + [0, -.03, .01], c3 + [0, -.065, .03]], .010, 8, kind=METAL, col=0x55585e, name="dash.trip"))
	F4 = rally.facing(-.36)
	p = np.array([-.450, .838, .4430])
	m.add(tube([p + [.200, 0, .010], p + [.195, 0, -.032], p + [-.195, 0, -.032], p + [-.200, 0, .010]], .009, 8, kind=METAL, col=0x9a9da3, name="dash.grab"))
	for x in (.700, .110, -.215, -.705):
		o = np.array([x, .884, .4250])
		F = rally.facing(-.16)
		r = lathe([(-.010, .034), (.006, .034), (.009, .031), (.007, .0275), (-.012, .0265)][::-1], 28, "z", kind=SATIN, col=0x0f1012, name="dash.vent", angle=50)
		if r.N[:, 2].mean() < 0:
			r.flip()
		m.add(r.xf(F, o))
		m.add(cyl(.0268, .002, 24, 0, "z", kind=MATTE, col=0x030304, name="dash.vent").xf(F, o + F @ np.array([0, 0, -.006])))
		for q in (-.012, 0, .012):
			m.add(rbox(.050, .0024, .010, .0008, 1, kind=SATIN, col=0x1b1c1f, name="dash.vent").rot("x", -.3).xf(F, o + F @ np.array([0, q, .000])), lod=1)
	m.add(cyl(.012, .012, 16, .002, "z", kind=GLOSS, col=0xc21a12, name="dash.kill").xf(F4, (.560, .842, .428)))
	m.add(cyl(.018, .006, 20, .002, "z", kind=METAL, col=0xe0b020, name="dash.kill").xf(F4, (.560, .842, .432)))
	rally.column(m, rg, stalks=False)
	_wheel(m, rg)


def _wheel(m, rg):
	"""A flat-bottomed suede wheel with an orange mark, a button plate, one long paddle behind it."""
	rally.round_wheel(m, rg, 3, col=0x121214, marker=0xff9f1c, dish=.040, pad=0x17181b, spoke_col=0x232428, grip=.0160, flat=True, holes=False)
	W = Model()
	W.add(prism(round_poly([(-.088, -.020), (.088, -.020), (.094, .026), (.040, .034), (-.040, .034), (-.094, .026)], .012, 4), .006, .0015, kind=CARBON, col=CF, name="swheel.plate").move(0, .004, .018))
	for x, y, col in ((.076, .018, 0x2f9e44), (.056, .020, 0xf2c200), (.074, -.004, 0x1c7ed6), (-.076, .018, 0xe03131), (-.056, .020, 0xf2f2f2), (-.074, -.004, 0xf08c00)):
		W.add(cyl(.0088, .004, 16, .0008, "z", kind=METAL, col=0x7b7e84, name="swheel.button", bseg=1).move(x, y, .0135))
		W.add(cyl(.0066, .007, 14, .002, "z", kind=GLOSS, col=col, name="swheel.button").move(x, y, .0115))
	W.add(prism(round_poly([(-.035, .040), (-.128, .062), (-.142, .030), (-.140, -.020), (-.035, -.012)], .012, 4), .004, .001, kind=METAL, col=0x8d9096, name="swheel.paddle").move(0, 0, .052))
	for p in W.parts:
		m.add(p.xf(rg["wheel_basis"], rg["wheel_c"]), bone=STEERING)


def TRIP():
	import drifter_ext
	return drifter_ext.TRIP


def _things(m, rg):
	cockpit.pedals(m, rg)
	rally.seat(m, rg, wings=.09, kind=SATIN)
	rally.seat(m, rg, hip=(-.29, .425, -.32), empty=True, wings=.09, belts=0xff9f1c, kind=SATIN)
	# the sequential lever and the handbrake stand side by side next to the wheel
	m.add(rbox(.11, .10, .22, .012, 2, kind=METAL, col=0x55585e, name="lever.box").move(.030, .400, .190))
	rally.lever(m, (.010, .440, .200), (.050, .800, .150), knob=.023, col=0xe8e8e4, boot=False)
	m.add(tube([(.018, .515, .1895), (.047, .772, .1535)], [.0125, .0105], 10, kind=CARBON, col=CF, name="lever.gear"))
	rally.handbrake(m, (.085, .392, .030), l=.400, lean=.10)
	rally.extinguisher(m, np.array([-.29, .290, -.80]), math.pi / 2)
	cabin.inside_mirror(m, (0, 1.270, .165), w=.25, h=.052, tilt=.12, stem=(0, .050, .010))
	m.add(lay(rrect(.34, .30, .02, 3), .008, .002, kind=BRUSHED, col=0x8d9096, name="kit.footrest").rot("x", -.62).move(-.28, .320, .860))
	rally.map_light(m, (-.610, .950, .480), (-.440, 1.060, .250))
	rally.box(m, (-.02, .386, -.24), (.10, .055, .14), None, 0x26272b, name="kit.intercom")
	for sx in (1, -1):
		m.add(tube(spline([(-.02 + sx * .03, .40, -.31), (-.02 + sx * .10, .43, -.44), (sx * .13, .62, -.54), (sx * .16, .98, -.57)], 12), .0045, 6, kind=MATTE, col=0x0f1011, name="kit.cable"), lod=1)
	m.add(rbox(.155, .012, .215, .003, 1, kind=FABRIC, col=0xe8e2c8, name="kit.notes").rot("x", .10).move(-.29, .358, -.135))
	m.add(rbox(.158, .003, .218, .001, 1, kind=SATIN, col=0xff9f1c, name="kit.notes").rot("x", .10).move(-.29, .3655, -.135))
	# the spare wheel, leaning on the boot's floor, strapped down
	import drifter
	T = rot("x", -.42) @ rot("z", math.pi / 2)
	at = np.array([0, .715, -1.330])
	for p in [decimate(merge(rally.gravel_tyre(.355, .230, .215, rows=3, around=22, seg=30)), 1500), decimate(merge([q for q in drifter.rim(.230, .215, 1)]), 1500)]:
		p.tex = False
		m.add(p.xf(T, at).set(name="spare.wheel"))
	n = T @ np.array([1.0, 0, 0])
	for a in (.5, .5 + 2.1, .5 + 4.2):
		e = T @ np.array([0, math.sin(a), math.cos(a)])
		p = [at + n * .070 + e * .05, at + n * .128 + e * .20, at + n * .128 + e * .335, at + n * .06 + e * .372, at - n * .06 + e * .372]
		m.add(tube(np.array(p), .012, 6, kind=FABRIC, col=0xff9f1c, name="spare.strap", flat=.25, up=n))
	m.add(cyl(.055, .02, 20, .004, "x", kind=METAL, col=0x8d9096, name="spare.nut").xf(T, at + n * .075))
	m.add(rbox(.30, .16, .40, .02, 2, kind=SATIN, col=0x3b3d42, name="spare.cradle").move(0, .530, -1.33), lod=2)

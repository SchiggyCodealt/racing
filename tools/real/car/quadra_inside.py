"""quadra_inside.py: the Quadra's cabin: painted steel, a cage, a square dash with round instruments, a plain round wheel."""
import math
import numpy as np
from lib import *
import cabin
import cockpit
import atlas
import rally
import surf
from rally import SHELL
from pieces import *
import quadra_body as qb
from quadra_body import SH, BE

DASH = 0x1b1c1f


def inside(m, s, c, rg):
	_shell(m, s, c)
	_dash(m, rg)
	_things(m, rg)


def _shell(m, s, c):
	# the roof, the pillars and what is over the doors, seen from inside
	z1, z0 = .672, -1.462
	v0 = s.col[BE] - .012
	e = lambda z: s.line(SH, z, z - .001, 1, 2)[0][0]
	a, b = e(z1), e(z0)
	n = 40
	reg = np.concatenate([np.c_[np.linspace(a, b, n), np.full(n, v0)], np.c_[np.full(n, b), np.linspace(v0, s.V - v0, n)][1:], np.c_[np.linspace(b, a, n), np.full(n, s.V - v0)][1:], np.c_[np.full(n, a), np.linspace(s.V - v0, v0, n)][1:-1]])
	cabin.lining(m, s, c.windows(), reg, .020, kind=SATIN, col=0x7c7d80)
	# the headlining: a dark cloth under the roof
	roof = s.top(densify_([(-.52, .06), (.52, .06), (.52, -.92), (-.52, -.92)]))
	for p in surf.trim(s, only=roof, offset=-.026, flange=None, tol=.002, hmin=.04, hmax=.14, edge_hmax=.12, kind=FABRIC, col=0x2a2b2e, name="cabin.head"):
		m.add(p.flip(), lod=2)
	rally.floor(m, x=.800, z1=.94, z0=-1.12, y=.232, foot=.485, wheel=.815, back=.92)
	for sx in (1, -1):
		rally.inner_arch(m, qb.REAR, .462, .545, .86, sx)
		# the front wheel houses' backs are the footwell's walls; the doors
		rally.door_card(m, .806, -.575, .640, .262, .912, sx)
		rally.door_card(m, .812, -1.14, -.590, .262, .912, sx, handle=False, col=SHELL, kind=SATIN, name="door.rear")
		m.add(tube(np.array([(sx * .792, .916, z) for z in (.640, .30, -.10, -.578)]), .021, 10, up=(1, 0, 0), flat=.8, kind=MATTE, col=0x141518, name="door.rail"))
		m.add(tube(np.array([(sx * .792, .916, z) for z in (-.588, -.85, -1.13)]), .021, 10, up=(1, 0, 0), flat=.8, kind=SATIN, col=SHELL, name="door.rail"))
		m.add(rbox(.10, .09, 1.74, .02, 2, kind=SATIN, col=SHELL, name="cabin.sill").move(sx * .800, .262, -.22), lod=2)
	# the shelf behind, with the strut brace over it
	m.add(rbox(1.56, .012, .46, .004, 1, kind=FABRIC, col=0x26272a, name="cabin.shelf").move(0, .912, -1.310), lod=2)
	rally.cage(m, -.600, [(.700, .27), (.705, .88), (.560, 1.292), (0, 1.325)], [(.545, 1.262, .080)], [(.672, .930, .565), (.705, .28, .640)], (.540, .915, -1.330), col=0xd9d6cc, x_door=.735, arch=.040)


def densify_(q):
	return rally.densify(q, .04)


def _dash(m, rg):
	xs = np.linspace(-.785, .785, 23)
	prof = [(.668, .884), (.660, .896), (.560, .902), (.430, .900), (.412, .894), (.402, .880), (.400, .862), (.420, .745), (.426, .735), (.470, .640), (.480, .630), (.640, .620)]
	cabin.sweep(m, prof, xs, kind=MATTE, col=DASH, angle=40)
	for sx in (1, -1): # its ends
		o = np.array(prof)
		v, f = tri2d(o if np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1]) > 0 else o[::-1])
		p = Part(np.c_[np.full(len(v), sx * .785), v[:, 1], v[:, 0]], f, angle=40, kind=MATTE, col=DASH, name="dash.board")
		if p.N[:, 0].mean() * sx < 0:
			p.flip()
		m.add(p, lod=2)
	# ---- the binnacle: a square hood over four round instruments
	F = rally.facing(.16)
	c = np.array([.290, .930, .432])
	at = lambda x, y, z=0.0: c + F @ np.array([x, y, z])
	w, h = .400, .118
	o = rrect(w, h, .012, 4)
	i = rrect(w - .016, h - .016, .008, 4)
	m.add(prism(o, .150, .006, holes=[i], seg=2, kind=MATTE, col=0x151618, name="dash.hood").xf(F, at(0, 0, -.045)))
	m.add(prism(offset_loop(i, .003), .004, 0, bottom=False, kind=SATIN, col=0x202125, name="dash.face").xf(F, at(0, 0, -.012)))
	for x, r, k in ((-.158, .031, 3), (-.066, .051, 0), (.066, .051, 1), (.158, .031, 2)):
		rally.dial(m, at(x, -.001, -.004), F, r, k)
	for k, col in enumerate((0xd02a1e, 0xf0a000, 0x2f9e44)): # warning lamps between the big ones
		m.add(cyl(.0045, .004, 10, .001, "z", kind=GLOSS, col=col, name="dash.lamp", bseg=1, caps=(False, True)).xf(F, at(0, .034 - k * .014, -.008)))
	# ---- the middle: vents, two small instruments, the switches
	F2 = rally.facing(.10, .16)
	c2 = np.array([-.020, .830, .398])
	at2 = lambda x, y, z=0.0: c2 + F2 @ np.array([x, y, z])
	m.add(prism(rrect(.246, .250, .012, 4), .060, .005, seg=2, kind=SATIN, col=0x151618, name="dash.stack").xf(F2, at2(0, -.045, -.030)), lod=2)
	for x, k in ((-.070, 4), (0, 3), (.070, 4)):
		rally.dial(m, at2(x, .040, .005), F2, .027, k)
	cockpit.switches(m, at2(0, -.048, .012), F2[:, 2], -1, arm=False)
	m.add(prism(rrect(.180, .040, .004, 3), .012, .003, seg=1, kind=SATIN, col=0x0c0d0f, name="dash.radio").xf(F2, at2(0, -.132, .004)))
	for i in range(5):
		m.add(cyl(.0068, .008, 12, .002, "z", kind=SATIN, col=0x3b3d42, name="dash.fuse", caps=(False, True)).xf(F2, at2(-.070 + i * .035, -.132, .012)), lod=1)
	# ---- the co-driver's side: the distance counter, a tray with its bar, square vents at both ends
	F3 = rally.facing(.12, -.10)
	rally.box(m, np.array([-.385, .945, .455]), (.215, .080, .070), F3, 0x202226, region=TRIP(), lw=.190, name="dash.trip")
	for dx in (-.07, .07):
		m.add(cyl(.011, .012, 16, .002, "z", kind=SATIN, col=0xc9ccd2, name="dash.knob").xf(F3, np.array([-.385, .945, .455]) + F3 @ np.array([dx, -.047, .030])), lod=1)
	F4 = rally.facing(-.17)
	for x, w in ((-.470, .420), (.660, .150)):
		p = np.array([x, .805, .4095])
		if x < 0:
			m.add(prism(rrect(w, .085, .010, 3), .010, .003, holes=[rrect(w - .024, .061, .006, 3)], seg=1, kind=SATIN, col=0x26272b, name="dash.tray").xf(F4, p))
			m.add(prism(rrect(w - .02, .065, .006, 3), .002, 0, bottom=False, kind=MATTE, col=0x050506, name="dash.tray").xf(F4, p + [0, 0, .001]))
			m.add(tube([p + [w * .44, .0, -.004], p + [w * .44, 0, -.030], p + [-w * .44, 0, -.030], p + [-w * .44, 0, -.004]], .008, 8, kind=METAL, col=0x9a9da3, name="dash.grab"))
		else:
			_vent(m, p, F4, .120, .070)
	m.add(cyl(.012, .012, 16, .002, "z", kind=GLOSS, col=0xc21a12, name="dash.kill").xf(F4, (.560, .835, .400)))
	m.add(cyl(.018, .006, 20, .002, "z", kind=METAL, col=0xe0b020, name="dash.kill").xf(F4, (.560, .835, .404)))
	rally.column(m, rg)
	rally.round_wheel(m, rg, 3, spoke_col=0x55585e, pad=0xf2b705)


def _vent(m, p, F, w, h):
	m.add(prism(rrect(w, h, .008, 3), .014, .003, holes=[rrect(w - .012, h - .012, .005, 3)], seg=1, kind=SATIN, col=0x0f1012, name="dash.vent").xf(F, p))
	m.add(prism(rrect(w - .010, h - .010, .005, 3), .002, 0, bottom=False, kind=MATTE, col=0x030304, name="dash.vent").xf(F, np.asarray(p) + F @ np.array([0, 0, -.004])))
	for i in range(4):
		y = (i - 1.5) * (h - .012) / 4
		m.add(rbox(w - .014, .0025, .012, .0008, 1, kind=SATIN, col=0x1b1c1f, name="dash.vent").xf(F, np.asarray(p) + F @ np.array([0, y, .000])), lod=1)


def TRIP():
	import quadra_ext
	return quadra_ext.TRIP


def _things(m, rg):
	cockpit.pedals(m, rg)
	rally.seat(m, rg, col=0x1c1d20)
	rally.seat(m, rg, hip=(-.29, .415, -.30), empty=True, col=0x1c1d20, belts=0xd9a406)
	rally.lever(m, (.0, .368, .100), (.030, .640, .055), boot=True)
	rally.handbrake(m, (.085, .372, -.020))
	rally.extinguisher(m, np.array([-.29, .300, -.86]), math.pi / 2)
	cabin.inside_mirror(m, (0, 1.281, .140), w=.23, h=.050, tilt=.12, stem=(0, .045, .010))
	# the co-driver's foot rest, his lamp, the intercom on the tunnel, the pace notes in the door's pocket
	m.add(lay(rrect(.34, .30, .02, 3), .008, .002, kind=BRUSHED, col=0x8d9096, name="kit.footrest").rot("x", -.62).move(-.28, .330, .800))
	rally.map_light(m, (-.600, .905, .440), (-.440, 1.010, .220))
	rally.box(m, (-.02, .388, -.22), (.10, .055, .14), None, 0x26272b, name="kit.intercom")
	for sx in (1, -1):
		m.add(tube(spline([(-.02 + sx * .03, .40, -.29), (-.02 + sx * .10, .43, -.42), (sx * .13, .62, -.52), (sx * .16, .95, -.55)], 12), .0045, 6, kind=MATTE, col=0x0f1011, name="kit.cable"), lod=1)
	m.add(rbox(.155, .012, .215, .003, 1, kind=FABRIC, col=0xe8e2c8, name="kit.notes").rot("x", .10).move(-.29, .348, -.115))
	m.add(rbox(.158, .003, .218, .001, 1, kind=SATIN, col=0x1f4fae, name="kit.notes").rot("x", .10).move(-.29, .3555, -.115))
	# behind the seats: a bag strapped down, a tyre iron
	m.add(rbox(.46, .16, .20, .05, 3, kind=FABRIC, col=0x3a4a34, name="kit.bag").move(.22, .315, -.98), lod=2)
	for x in (.10, .34):
		m.add(rbox(.03, .166, .206, .05, 2, kind=FABRIC, col=0x16171a, name="kit.strap").move(x, .316, -.98), lod=2)

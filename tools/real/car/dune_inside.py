"""dune_inside.py: where the Dune's driver sits: a bucket between the tubes, belts to the bar behind it, a flat dash under the cowl's
edge with the working display, switches, two dials, the gear lever and the two brake levers for turning on the spot."""
import math
import numpy as np
from lib import *
import atlas
import cockpit as ck
import dune_body as db
import kestrel_inside as ki

from kestrel_ext import turned
from pieces import *

GREEN, HIDE, DARK = 0x8cc63f, 0x1c1d1e, 0x1d1e21


def cockpit(m, s, rg):
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	ki.shell(m, hip, u, f, HIDE)
	_belts(m, rg)
	_dash(m, s, rg)
	ki.steering_wheel(m, rg, 0x17171a, GREEN, (SATIN, 0x2a2c30))
	B, c = rg["wheel_basis"], rg["wheel_c"]
	z = B[:, 2]
	m.add(tube([c + z * .22, c + z * .62], .012, 10, kind=METAL, col=0x9a9da3, name="dash.shaft"))
	ck.pedals(m, rg)
	_levers(m)
	# the bulkhead behind the seat: a brushed sheet with beads, bolted to the hoop
	o = round_poly([(.440, .335), (.500, .880), (-.500, .880), (-.440, .335)], .03, 4)
	m.add(prism(o, .004, 0, kind=BRUSHED, col=0x8d9096, name="cabin.wall").move(0, 0, -.632))
	for x in (-.30, -.10, .10, .30):
		for k in (-1, 1):
			m.add(tube([(x, .40, -.632 + k * .002), (x * 1.05, .82, -.632 + k * .002)], .006, 6, kind=BRUSHED, col=0x8d9096, name="cabin.bead"), lod=1)
	# the seat's rails and its cross bars
	for x in (.16, -.16):
		m.add(rbox(.030, .040, .46, .005, 1, kind=SATIN, col=DARK, name="seat.rail").move(x, .372, hip[2] - .02))
	for z_ in (-.44, -.12):
		m.add(tube([(.478, .345, z_), (-.478, .345, z_)], .0155, 8, kind=ACCENT, name="cabin.bar"))
	# the fire bottle on the floor beside the seat
	K = Model()
	ck.kit(K, rg)
	for p in K.parts:
		if p.name in ("kit.bottle", "kit.strap", "kit.valve", "kit.label"):
			m.add(p.xf(np.diag([-1.0, 1, 1]) if p.name != "kit.label" else rot("y", 0), (0, 0, 0) if p.name != "kit.label" else (.60, 0, 0)).move(.052, .192, -.36))


def _belts(m, rg):
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	at = lambda a, b=0.0, x=0.0: hip + u * a + f * b + np.array([x, 0, 0])
	B = np.stack([[1.0, 0, 0], u, -f], 1)
	X = np.array([.024, 0, 0])
	for x in (.075, -.075):
		m.add(prism(rrect(.066, .026, .010, 4), .046, .003, kind=SATIN, col=0x0c0c0d, name="seat.slot").xf(B, at(.500, -.060, x)))
		c = spline([at(.525, .055, x), at(.575, -.010, x), at(.570, -.060, x), at(.520, -.115, x), np.array([x * .95, .975, -.610]), np.array([x * .9, .950, -.655])], 16)
		m.add(strip(c - X, c + X, .003, kind=FABRIC, col=GREEN, name="seat.belt"))
		m.add(rbox(.056, .052, .052, .012, 2, kind=SATIN, col=0x55585e, name="seat.loop").move(x * .9, .930, -.665))
	for y, h, w in ((.40, .11, .15), (.20, .14, .14)): # piping round the pads
		P = np.stack([hip + u * (y + b) - f * .0975 + np.array([a, 0, 0]) for a, b in np.array(rrect(w * 2 - .02, h - .02, .012, 3))])
		m.add(tube(P, .0022, 5, closed=True, kind=FABRIC, col=GREEN, name="seat.piping"), lod=1)


def _dash(m, s, rg):
	# the panel fills the cowl's open end; a padded edge over it
	n = s["nose"]
	uv = np.stack([np.full(33, n.U - .015), np.linspace(n.V * .17, n.V * .83, 33)], 1)
	P = n.ev(uv) - n.nor(uv) * .006
	o = P[:, :2]
	y0 = .755
	o = o[o[:, 1] > y0]
	o = np.concatenate([o, [[o[-1, 0], y0], [o[0, 0], y0]]])
	import surf
	o = o if surf._ccw(o) else o[::-1]
	z0 = .392
	lean = rot("x", .16) # (it leans back to the driver's eyes)
	c0 = np.array([0, .85, z0])
	m.add(prism(o - [0, .85], .008, .002, kind=SATIN, col=0x16171a, name="dash.face").xf(lean, c0))
	F = lean @ np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])
	put = lambda q, x, y, zf=0.0: q.xf(F, c0 + F @ np.array([x, y - .85, zf + .004]))
	e = n.ev(np.stack([np.full(41, n.U), np.linspace(0, n.V, 41)], 1))
	m.add(tube(e + [0, .002, -.002], .0125, 10, kind=FABRIC, col=HIDE, name="dash.roll"))
	# the display in the middle, in a box with a hood
	q = round_poly([(-.088, -.046), (.088, -.046), (.088, .046), (-.088, .046)], .012, 4)
	m.add(put(prism(q, .050, .006, kind=SATIN, col=0x0f1012, name="dash.pod"), 0, .893, .020))
	m.add(put(prism(offset_loop(np.array(q), -.002), .005, .0015, holes=[rrect(.150, .072, .004, 3)], seg=1, kind=GLOSS, col=0x15161a, name="dash.bezel"), 0, .893, .047))
	d = Part([(-.0745, -.0355, 0), (.0745, -.0355, 0), (.0745, .0355, 0), (-.0745, .0355, 0)], [(0, 1, 2), (0, 2, 3)], uv=[(0, 1), (1, 1), (1, 0), (0, 0)], kind=DISPLAY, col=0x05070a, name="dash.display")
	m.add(put(d, 0, .893, .0462))
	hd = [(-.92, .20), (-.92, .46), (-.80, .56), (.80, .56), (.92, .46), (.92, .20), (.88, .20), (.88, .44), (.78, .52), (-.78, .52), (-.88, .44), (-.88, .20)] # (ten times as big: see kestrel_inside)
	hd = np.array(hd)
	hd = hd if surf._ccw(hd) else hd[::-1]
	m.add(put(prism(hd, .80, 0, kind=SATIN, col=0x0f1012, name="dash.hood").scale(.1), 0, .893, .040))
	for i, x in ((0, -.142), (3, .142)):
		ki.dial(m, F, c0 + F @ np.array([x, .040, .008]), i, .030)
	for i, (x, col) in enumerate(((-.142, 0xd02a1e), (.142, 0x2f9e44))):
		m.add(put(cyl(.0075, .008, 14, .002, "z", kind=GLOSS, col=col, name="dash.lamp", caps=(False, True)), x, .822, .004))
	for sx in (1, -1): # the switch panels at the sides, turned to him
		c = c0 + lean @ np.array([sx * .280, -.030, -.012])
		ck.switches(m, c, norm(np.array([-sx * .22, .16, -1.0])), sx, arm=False)


def _levers(m):
	# the gear lever on a rod beside the seat, the two cutting brakes ahead of it
	m.add(rbox(.070, .050, .160, .010, 2, kind=SATIN, col=DARK, name="cabin.gate").move(-.285, .350, .055))
	a, b = np.array([-.285, .365, .060]), np.array([-.275, .800, -.015])
	m.add(tube([a, a + (b - a) * .5, b], .0085, 10, kind=METAL, col=0xb4b7bd, name="cabin.stick"))
	m.add(turned(lathe([(.0, .034), (.012, .028), (.020, .031), (.032, .020), (.040, .021), (.052, .010)][::-1], 18, "y", kind=FABRIC, col=0x0f0f10, angle=70, name="cabin.boot"), (0, .02, 0), (1, 0, 1)).move(a[0], a[1] + .008, a[2]))
	m.add(mesh_sdf(lambda p: np.linalg.norm(p * [1, .9, 1], axis=1) - .026, (-.034,) * 3, (.034,) * 3, .006, 420, kind=GLOSS, col=GREEN, name="cabin.knob").move(*(b + [0, .012, 0])))
	m.add(rbox(.090, .046, .120, .008, 2, kind=METAL, col=0x7b7e84, name="cabin.master").move(-.385, .352, .20))
	for x in (-.360, -.408):
		a, b = np.array([x, .365, .200]), np.array([x, .720, .110])
		m.add(tube([a, a + (b - a) * .72], .0080, 10, kind=METAL, col=0xb4b7bd, name="cabin.stick"))
		m.add(tube([a + (b - a) * .66, a + (b - a) * .70, b - (b - a) * .02, b], [.012, .0150, .0145, .010], 12, kind=MATTE, col=0xc4161f if x < -.38 else 0x17181b, name="cabin.grip"))

"""cockpit.py: what the driver sees: the tub, the dash and its display, the steering wheel, switches, pedals, extinguisher."""
import math
import numpy as np
from lib import *
import atlas
from pieces import *


def uvbox(p, region, ax=(0, 1), flip=(1, 1)):
	"""Lays the atlas' region over a flat part by its own extent along two of its axes."""
	P = p.P[:, list(ax)]
	lo, hi = P.min(0), P.max(0)
	t = (P - lo) / np.maximum(hi - lo, 1e-9)
	u0, u1, v0, v1 = region
	a = t[:, 0] if flip[0] > 0 else 1 - t[:, 0]
	b = 1 - t[:, 1] if flip[1] > 0 else t[:, 1]
	p.UV = np.stack([u0 + (u1 - u0) * a, v0 + (v1 - v0) * b], 1)
	p.tex = True
	return p


def label(w, h, region, **kw):
	"""A flat decal facing +z (its colours and cover from the atlas)."""
	q = Part([(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)], [(0, 1, 2), (0, 2, 3)], kind=MATTE, col=0x101113, **kw)
	return uvbox(q, region)


def steering_wheel(m, rg, half=None):
	"""A racing wheel: a carbon plate with a display, shift lights, buttons, knobs and paddles, rubber grips at the sides.
	half: another outline of the plate, its left half from the top's middle to the bottom's. Laid out facing the driver along -z of the wheel's own frame (x left, y up, z away from the driver)."""
	W = Model()
	R = .135
	# the plate, a butterfly with cut-outs for the hands
	half = half or [(0, .066), (.062, .070), (.098, .076), (.118, .066), (.104, .030), (.092, .0), (.098, -.030), (.108, -.058), (.088, -.080), (.050, -.086), (0, -.088)]
	o = np.array(half + [(-x, y) for x, y in half[-2:0:-1]])[::-1]
	W.add(prism(round_poly(o, .014, 4), .012, .003, seg=2, kind=CARBON, col=CF, name="swheel.plate"))
	W.add(prism(round_poly(o * [.90, .88], .014, 3), .026, .006, seg=2, kind=CARBON, col=0x131416, name="swheel.box").move(0, 0, .016))
	# grips: an oval tube from the top corner to the bottom corner
	for sx in (1, -1):
		p = spline([(sx * .110, .070, 0), (sx * .126, .062, 0), (sx * .1345, .036, 0), (sx * .1355, .0, 0), (sx * .1325, -.036, 0), (sx * .120, -.066, 0), (sx * .098, -.076, 0)], 22)
		r = np.interp(np.linspace(0, 1, 22), [0, .12, .3, .5, .7, .88, 1], [.0095, .0145, .0168, .0160, .0168, .0140, .0095])
		W.add(tube(p, r, 14, up=(0, 0, 1), kind=MATTE, col=0x151517, name="swheel.grip"))
		# finger ridges at the back
		for i in range(5):
			y = .034 - i * .017
			W.add(tube([(sx * (.1345 + .015 * math.cos(a)), y, .0155 * math.sin(a)) for a in np.linspace(-.4, 1.9, 8) * (1 if sx > 0 else 1)] if sx > 0 else [(sx * (.1345 + .015 * math.cos(a)), y, .0155 * math.sin(a)) for a in np.linspace(-.4, 1.9, 8)], .0022, 5, kind=MATTE, col=0x101012, name="swheel.ridge"), lod=1)
		# paddles behind
		pd = round_poly([(.030, .052), (.108, .058), (.116, .030), (.110, .004), (.030, .012)], .012, 4) * [sx, 1]
		W.add(prism(pd, .0028, .0008, kind=CARBON, col=CF, name="swheel.paddle").move(0, 0, .043))
		pd = round_poly([(.036, -.020), (.100, -.016), (.104, -.050), (.040, -.056)], .010, 4) * [sx, 1]
		W.add(prism(pd, .0028, .0008, kind=METAL, col=0x8d9096, name="swheel.paddle").move(0, 0, .046))
	face = -.0062 # (the plate's front)
	def put(q, x, y, z=0.0):
		# parts drawn facing +z are turned to face the driver (-z), x stays the driver's left-to-right mirrored: the driver looks along +z, so +x is on his left
		return q.xf(np.diag([-1.0, 1, -1]), (x, y, face - z))
	# the display with its bezel
	W.add(put(prism(rrect(.106, .064, .007, 4), .006, .0016, holes=[rrect(.094, .0515, .003, 3)], kind=SATIN, col=0x0b0c0e, name="swheel.bezel").move(0, 0, .003), 0, .019))
	d = Part([(-.047, -.0258, 0), (.047, -.0258, 0), (.047, .0258, 0), (-.047, .0258, 0)], [(0, 1, 2), (0, 2, 3)], uv=[(0, 1), (1, 1), (1, 0), (0, 0)], kind=DISPLAY, col=0x05070a, name="swheel.display")
	W.add(put(d.move(0, 0, .0030), 0, .019))
	# shift lights: in a dark strip over it (UV x: which light, for the shader)
	W.add(put(prism(rrect(.112, .0105, .005, 4), .005, .0012, kind=SATIN, col=0x0b0c0e, name="swheel.leds").move(0, 0, .0025), 0, .0575))
	for i in range(12):
		q = cyl(.0026, .0022, 10, .0008, "z", kind=DISPLAY, col=0x05070a, name="swheel.led", bseg=1, caps=(False, True))
		q.UV = np.tile([2.0 + (i + .5) / 12, .5], (len(q.P), 1))
		W.add(put(q.move(0, 0, .0056), .0465 - i * .00845, .0575))
	# buttons: domed, in coloured rings; the label plate under them comes from the atlas
	plate_ = label(.21, .085, atlas.WHEEL_LABELS, name="swheel.labels")
	W.add(put(plate_.move(0, 0, .0004), 0, -.038))
	def button(x, y, col, r=.0062):
		W.add(put(cyl(r + .0022, .0034, 18, .0008, "z", kind=METAL, col=0x7b7e84, name="swheel.button", bseg=1, caps=(False, True)).move(0, 0, .0017), x, y))
		W.add(put(cyl(r, .0068, 16, .0022, "z", kind=GLOSS, col=col, name="swheel.button", caps=(False, True)).move(0, 0, .0034), x, y))
	for (x, y, c) in ((.078, .052, 0x2f9e44), (.080, .030, 0x1c7ed6), (.074, .008, 0xf2f2f2), (.076, -.040, 0xf08c00), (.070, -.062, 0xe8e8e8)):
		button(x, y, c)
		button(-x, y, {0x2f9e44: 0xd6336c, 0x1c7ed6: 0xe03131, 0xf2f2f2: 0xf2c200, 0xf08c00: 0x1c7ed6, 0xe8e8e8: 0x2f9e44}[c])
	# rotary knobs with a pointer
	def knob(x, y, col, a, r=.0098):
		o = np.array([(math.cos(t) * r * (1 + .06 * math.cos(9 * t)), math.sin(t) * r * (1 + .06 * math.cos(9 * t))) for t in np.linspace(0, 2 * math.pi, 45)[:-1]])
		W.add(put(prism(o, .013, .0014, seg=1, bottom=False, kind=SATIN, col=col, name="swheel.knob").move(0, 0, .0065), x, y))
		q = prism(rrect(.0018, r * .9, .0008, 2), .0008, 0, bottom=False, kind=GLOSS, col=0xf4f4f2, name="swheel.knob").move(0, r * .45, .0134).rot("z", a)
		W.add(put(q, x, y))
	knob(.040, -.034, 0x202226, .6)
	knob(0, -.034, 0xb02a20, 0)
	knob(-.040, -.034, 0x202226, -.5)
	knob(.024, -.064, 0x2b4fa0, -.8, .008)
	knob(-.024, -.064, 0x2f7d3b, .9, .008)
	for x, y in ((.052, .062), (-.052, .062), (.052, -.074), (-.052, -.074), (.094, .066), (-.094, .066)):
		for q in bolt((0, 0, 0), (0, 0, 1), .0065, .0022, 8, name="swheel.bolt"):
			W.add(put(q, x, y), lod=1)
	# the quick release and the hub
	W.add(cyl(.030, .036, 24, .003, "z", kind=METAL, col=0xb7862b, name="swheel.release").move(0, .0, .045))
	W.add(cyl(.036, .010, 24, .002, "z", kind=METAL, col=0x2b2d31, name="swheel.release").move(0, .0, .050))
	for p in W.parts:
		m.add(p.xf(rg["wheel_basis"], rg["wheel_c"]), bone=STEERING)
	# the column stays with the car
	B, c = rg["wheel_basis"], rg["wheel_c"]
	z = B[:, 2]
	m.add(tube([c + z * .055, c + z * .34], .021, 14, kind=CARBON, col=CF, name="dash.column"))
	m.add(cyl(.036, .05, 20, .006, "z", kind=SATIN, col=0x1b1c1f, name="dash.column").xf(B, c + z * .115))


def tub(m, s, rg, rb):
	"""The carbon tub under the opening: its walls, floor, footwell, the padded edge."""
	uv = rb.cockpit(s, .0)[::2]
	P, N = s.ev(uv), s.nor(uv)
	n = len(P)
	a = np.arctan2(P[:, 0] / .42, (P[:, 2] + .16) / .52)
	# the floor's outline, matched by angle
	fl = np.stack([.325 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .55, np.full(n, .130), -.14 + .50 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .55], 1)
	inw = norm(P * [-1, 0, -1] + [0, 0, -.14])
	rows = [P - N * .010, P - N * .030 + inw * .004, P + [0, -.10, 0] + inw * .014, P * .45 + fl * .55 + [0, .03, 0] - inw * .012, fl * .9 + P * .1 + [0, .0, 0], fl + inw * .035 + [0, -.004, 0]]
	G = np.stack(rows, 0)
	w = sheet(G, closed_v=True, angle=60, kind=CARBON, col=0x232529, name="tub.wall")
	c = np.array([0, .45, -.14])
	if ((c - w.P) * w.N * [1, 0, 1]).sum() < 0:
		w.flip()
	mid = w.P[w.T].mean(1)
	w.T = w.T[~((mid[:, 2] > .20) & (np.abs(mid[:, 0]) < .30) & (mid[:, 1] < .60))]
	m.add(w)
	m.add(lay(rrect(.72, 1.06, .06, 4), .006, 0, kind=CARBON, col=0x1d1f22, name="tub.floor").move(0, .124, -.13))
	# the footwell: a box narrowing forward to the pedals' bulkhead, open to the driver
	st = [(.20, .34, .126, .63), (.40, .33, .126, .63), (.70, .27, .128, .57), (1.02, .22, .132, .50), (1.16, .20, .135, .47)]
	G = np.stack([np.c_[round_poly([(hw, y0), (hw, y1), (-hw, y1), (-hw, y0)], .05, 4), np.full(20, z)] for z, hw, y0, y1 in st], 0)
	f = sheet(G, closed_v=True, angle=60, kind=MATTE, col=0x1b1c1f, name="tub.footwell")
	if (f.N * ([0, .35, 0] - f.P) * [1, 1, 0]).sum() < 0:
		f.flip()
	m.add(f)
	e = prism(G[-1][:, :2], .004, 0, kind=MATTE, col=0x1f2023, name="tub.bulkhead").move(0, 0, 1.162)
	m.add(e)


def pod(m, c, tilt=.26):
	"""The dash's display (speed, tyres, fuel) at c, turned to the driver and leaning back by `tilt`: a hood, a bezel, the screen, lamps."""
	c = np.array(c, float)
	F = np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]]) # (faces the driver)
	F = rot("x", tilt) @ F
	def put(q, x=0, y=0, zf=0.0):
		return q.xf(F, c + F @ np.array([x, y, zf]))
	m.add(put(prism(rrect(.186, .080, .014, 5), .034, .007, seg=2, kind=SATIN, col=0x121316, name="dash.pod"), 0, 0, -.018))
	m.add(put(prism(rrect(.186, .080, .014, 5), .007, .002, holes=[rrect(.166, .058, .004, 3)], kind=SATIN, col=0x0c0d0f, name="dash.bezel"), 0, 0, .002))
	d = Part([(-.083, -.029, 0), (.083, -.029, 0), (.083, .029, 0), (-.083, .029, 0)], [(0, 1, 2), (0, 2, 3)], uv=[(1.0, 1), (1.999, 1), (1.999, 0), (1.0, 0)], kind=DISPLAY, col=0x05070a, name="dash.display")
	m.add(put(d, 0, 0, .001))
	hood = sheet(np.stack([np.stack([np.linspace(-.095, .095, 9), .041 + .006 * np.cos(np.linspace(-1.5, 1.5, 9)) + dy, np.full(9, q)], 1) for q, dy in ((-.03, -.004), (.010, .001), (.026, -.002), (.026, -.004), (.010, -.002), (-.03, -.007))], 0), angle=50, kind=MATTE, col=0x0d0e10, name="dash.hood")
	if (hood.N[:, 1] * (hood.P[:, 1] - .045)).sum() < 0:
		hood.flip()
	m.add(put(hood))
	m.add(put(tube([(-.05, -.045, -.02), (-.055, -.075, -.04)], .008, 8, kind=METAL, col=0x55585e, name="dash.leg")))
	m.add(put(tube([(.05, -.045, -.02), (.055, -.075, -.04)], .008, 8, kind=METAL, col=0x55585e, name="dash.leg")))
	# warning lights beside it
	for i, x in enumerate((-.132, .132)):
		for k, col in enumerate((0xd02a1e, 0xf0a000) if i == 0 else (0x2f9e44, 0x1c7ed6)):
			q = put(cyl(.0065, .006, 14, .002, "z", kind=GLOSS, col=col, name="dash.lamp", caps=(False, True)), 0, 0)
			q.move(x + (.018 if x > 0 else -.018) * k, -.030, .012)
			m.add(q)


def switches(m, o, n, sx, arm=True):
	"""A panel with switches, 0.2 x 0.105 m, its middle at o, facing n: the right one's (sx = -1: toggles, buttons) or the left one's
	(1: dials, the fire handle); arm: its bracket outwards."""
	o, n = np.array(o, float), norm(np.array(n, float))
	reg_ = atlas.SWITCHES_R if sx < 0 else atlas.SWITCHES_L
	Zf = n
	Yf = norm(np.array([0, 1.0, 0]) - n * n[1])
	Xf = np.cross(Yf, Zf)
	B = np.stack([Xf, Yf, Zf], 1)
	Q = Model()
	Q.add(prism(rrect(.20, .105, .010, 4), .016, .004, seg=2, kind=CARBON, col=CF, name="switch.panel").move(0, 0, -.008))
	Q.add(label(.192, .097, reg_, name="switch.labels").move(0, 0, .0004))
	if sx < 0:
		for i in range(5):
			x = -.072 + i * .036
			_toggle(Q, x, .022, up=i % 2 == 0, guard=i in (0, 4), col=0xd02a1e if i in (0, 4) else 0xb9bdc4)
		for i, col in enumerate((0x2f9e44, 0xf2f2f2, 0xf0a000)):
			Q.add(cyl(.0105, .004, 18, .001, "z", kind=METAL, col=0x7b7e84, name="switch.button", bseg=1).move(-.066 + i * .036, -.026, .002))
			Q.add(cyl(.0078, .009, 16, .0022, "z", kind=GLOSS, col=col, name="switch.button").move(-.066 + i * .036, -.026, .0045))
		_dial(Q, .062, -.024, .015, 0xc89b2a)
	else:
		_dial(Q, -.062, .010, .017, 0x202226)
		_dial(Q, -.012, .010, .013, 0x2b4fa0)
		for i in range(3):
			_toggle(Q, .036 + i * .024, .012, up=i != 1)
		# fire handle: a red T
		Q.add(cyl(.006, .03, 10, .001, "z", kind=METAL, col=0xb9bdc4, name="switch.pull").move(.030, -.032, .015))
		Q.add(tube([(.004, -.032, .032), (.056, -.032, .032)], .0062, 10, kind=GLOSS, col=0xd02a1e, name="switch.pull"))
	for x in (-.092, .092):
		for y in (-.044, .044):
			for b in bolt((x, y, 0), (0, 0, 1), .007, .0025, 8, name="switch.bolt"):
				Q.add(b, lod=1)
	for q in Q.parts:
		m.add(q.xf(B, o))
	if arm: # its bracket to the tub
		m.add(tube([o - n * .01, o - n * .01 + np.array([sx * .05, -.03, .0])], .012, 8, kind=METAL, col=0x3b3d42, name="switch.arm"))


def dash(m, s, rg):
	"""The Racer's cowl behind the windscreen: a hooded display, warning lights, a switch panel on each side."""
	z = .335
	# the dash panel across the front of the opening, curved
	xs = np.linspace(-.36, .36, 21)
	zz = z - .16 * (np.abs(xs) / .36) ** 2.4
	yt = np.array([s.ev(s.top([(x, z + .055 - .15 * (abs(x) / .36) ** 2.4)]))[0, 1] for x in xs]) - .012
	rows = [np.stack([xs, yt, zz + .05], 1), np.stack([xs, yt - .004, zz + .010], 1), np.stack([xs, yt - .016, zz], 1), np.stack([xs, yt - .085, zz + .020], 1), np.stack([xs, yt - .10, zz + .055], 1)]
	p = sheet(np.stack(rows, 0), angle=70, kind=CARBON, col=CF, name="dash.panel")
	if p.N[:, 2].mean() > 0:
		p.flip()
	m.add(p)
	pod(m, (0, .7365, .318))
	# switch panels: on the tub's sides, turned to the driver
	for sx in (-1, 1):
		switches(m, (sx * .335, .525, .085), (-sx * .74, .52, -.42), sx)
	# a loom of cables from the panels forward
	for sx in (1, -1):
		for k in range(3):
			a = np.array([sx * (.345 + .008 * k), .50 - .012 * k, .13])
			m.add(tube(spline([a, a + [sx * .012, -.035, .05], a + [sx * .0, -.03, .14], a + [-sx * .04, -.02, .26]], 12), .0045 - .0008 * k, 6, kind=MATTE, col=(0x111113, 0x8f1f17, 0x1c1d20)[k], name="dash.loom"), lod=1)


def _toggle(Q, x, y, up=True, guard=False, col=0xb9bdc4):
	Q.add(hexnut(.0115, .003, .0006, seg=1, kind=METAL, col=0x9a9da3, name="switch.toggle").move(x, y, .0015))
	d = norm(np.array([0, .42 if up else -.42, 1.0]))
	Q.add(tube([np.array([x, y, .002]), np.array([x, y, .002]) + d * .012, np.array([x, y, .002]) + d * .020], [.0022, .0026, .0034], 8, kind=METAL, col=0xc9ccd2, name="switch.toggle"))
	if guard:
		for sx in (1, -1):
			Q.add(plate(round_poly([(.0, -.014), (.022, -.012), (.025, .012), (.0, .014)], .004, 2), .0014, 0, kind=GLOSS, col=0xd02a1e, name="switch.guard").move(x + sx * .0085, y, 0))


def _dial(Q, x, y, r, col):
	Q.add(cyl(r * 1.25, .003, 24, .0008, "z", kind=METAL, col=0x55585e, name="switch.dial", bseg=1).move(x, y, .0015))
	o = np.array([(math.cos(t) * r * (1 + .05 * math.cos(12 * t)), math.sin(t) * r * (1 + .05 * math.cos(12 * t))) for t in np.linspace(0, 2 * math.pi, 49)[:-1]])
	Q.add(prism(o, .016, .002, seg=1, bottom=False, kind=SATIN, col=col, name="switch.dial").move(x, y, .010))
	Q.add(prism(rrect(.002, r * .9, .0008, 2), .001, 0, bottom=False, kind=GLOSS, col=0xf4f4f2, name="switch.dial").move(x, y + r * .4, .0186))


def seat(m, rg):
	"""A carbon bucket with pads, worked round the driver."""
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	B = np.stack([[1.0, 0, 0], u, -f], 1) # x, up the back, backwards
	def sd(p):
		q = (p - hip) @ B
		x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
		w = np.interp(y, [-.16, 0, .25, .32, .40, .60], [.215, .225, .228, .222, .175, .150])
		shell = np.maximum(np.abs(z - .055) - .085 - .05 * np.clip((x - .13) / .1, 0, 1) * np.clip((.34 - y) / .08, 0, 1), np.maximum(x - w, np.maximum(-.17 - y, y - .555)))
		hol = np.maximum(z - .118 + np.clip((x - .12) / .08, 0, 1) ** 2 * .055, x - w + .022)
		return np.maximum(shell + .012, -hol) - .012
	p = mesh_sdf(sd, hip + [-.31, -.22, -.42], hip + [.31, .56, .28], .013, 1500, kind=CARBON, col=0x1f2124, name="seat.shell")
	m.add(p)
	# cloth pads: the back's two rolls and the cushion's front
	for y, h, w in ((.40, .11, .15), (.20, .14, .14)):
		q = rbox(w * 2, h, .024, .011, 2, kind=FABRIC, col=0x1b1c1f, name="seat.pad")
		m.add(q.xf(B, hip + u * y - f * .112))
	c = mesh_sdf(lambda p: sd_box(p, (0, 0, 0), (.19, .035, .17), .03) - .004 * np.cos(p[:, 0] * 40) * np.cos(p[:, 2] * 30), (-.21, -.05, -.19), (.21, .05, .19), .014, 500, kind=FABRIC, col=0x17181a, name="seat.cushion")
	m.add(c.rot("x", -.16).move(hip[0], hip[1] - .105, hip[2] + .12))


def pedals(m, rg):
	import driver
	hip, ank = rg["hip"], np.array(rg.get("ankle", driver.ANKLE))
	o_ = hip + [0, .015, 1.22] + [0, ank[1] - driver.ANKLE[1], ank[2] - driver.ANKLE[2]] - [0, .275, 1.0]
	n_ = len(m.parts)
	for x, col, h in ((.10, 0xb9bdc4, .13), (.0, 0xb9bdc4, .15), (-.115, 0xb9bdc4, .19)):
		o = rrect(.062 if x >= 0 else .050, h, .010, 3)
		hs = [ellipse(.0060, .0060, 6) + [dx, dy] for dx in (-.014, .014) for dy in np.arange(-h / 2 + .022, h / 2 - .012, .034)]
		q = prism(o, .006, .0015, holes=hs, seg=1, kind=BRUSHED, col=col, name="pedal.plate")
		m.add(q.rot("x", -.42).move(x, .275, 1.0))
		m.add(tube([(x, .275, 1.008), (x, .33, 1.10), (x, .42, 1.13)], .009, 8, kind=METAL, col=0x55585e, name="pedal.arm"))
	m.add(lay(rrect(.36, .24, .02, 3), .006, .002, kind=BRUSHED, col=0x8d9096, name="pedal.rest").rot("x", -.10).move(0, .146, .90))
	for q in m.parts[n_:]:
		q.move(*o_)


def kit(m, rg):
	"""Beside the seat: the fire extinguisher, a box of electronics, the drink bottle's tube."""
	o = [(.17, 0), (.168, .02), (.150, .042), (.125, .050), (-.14, .050), (-.16, .040), (-.168, .02), (-.17, 0)]
	b = lathe(o, 28, "z", kind=GLOSS, col=0xc21a12, angle=50, name="kit.bottle")
	if (b.N * b.P * [1, 1, 0]).sum() < 0:
		b.flip()
	m.add(b.move(-.300, .195, .10))
	for z in (.02, .17):
		m.add(cyl(.0525, .016, 28, .001, "z", kind=METAL, col=0x9a9da3, name="kit.strap", bseg=1, caps=(False, False)).move(-.300, .195, z))
	m.add(cyl(.016, .03, 14, .002, "z", kind=METAL, col=0xc89b2a, name="kit.valve").move(-.300, .195, .283))
	m.add(tube(spline([(-.30, .195, .30), (-.30, .21, .33), (-.27, .24, .36), (-.22, .20, .50)], 10), .005, 6, kind=METAL, col=0x9a9da3, name="kit.pipe"))
	q = label(.075, .11, atlas.EXTINGUISHER, name="kit.label")
	n = norm(np.array([.55, .83, 0]))
	F = np.stack([[0, 0, -1.0], np.cross(n, [0, 0, -1.0]), n], 1)
	g = 9 # (the label bends round the bottle)
	th = np.linspace(-.8, .8, g)
	V = np.array([[(-.300 + .0506 * math.sin(t + .585)), .195 + .0506 * math.cos(t + .585), .10 + dz] for dz in (-.05, .05) for t in th])
	u0, u1, v0, v1 = atlas.EXTINGUISHER
	uv = np.array([[u0 + (u1 - u0) * a, v1 + (v0 - v1) * t] for a in (1, 0) for t in np.linspace(0, 1, g)])
	lab = Part(V, grid_tris(2, g), uv=uv, angle=80, kind=GLOSS, col=0xc21a12, name="kit.label")
	lab.tex = True
	if (lab.N * n).sum() < 0:
		lab.flip()
	m.add(lab)
	m.add(rbox(.13, .085, .21, .008, 2, kind=SATIN, col=0x2a2c31, name="kit.box").move(.295, .178, .06))
	for i in range(3):
		m.add(cyl(.011, .02, 14, .002, "z", kind=METAL, col=(0x9a9da3, 0xc89b2a, 0x9a9da3)[i], name="kit.plug").move(.262 + i * .032, .185, .172))
		m.add(tube(spline([(.262 + i * .032, .185, .18), (.262 + i * .032, .20, .23), (.27, .26, .29), (.27, .33, .36)], 9), .0055, 6, kind=MATTE, col=0x0f1011, name="kit.cable"), lod=1)
	l = label(.09, .05, atlas.BOX_LABEL, name="kit.boxlabel").rot("x", -math.pi / 2).rot("y", math.pi).move(.295, .2212, .06)
	m.add(l)


def cockpit(m, s, rg, rb):
	tub(m, s, rg, rb)
	dash(m, s, rg)
	steering_wheel(m, rg)
	seat(m, rg)
	pedals(m, rg)
	kit(m, rg)

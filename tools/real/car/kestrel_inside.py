"""kestrel_inside.py: the Kestrel's cockpit: two buckets with a tunnel between them, a dash in the car's own paint under a leather
roll, a hooded cluster with the working display between two dials, a round leather wheel, door cards, belts, pedals."""
import math
import numpy as np
from lib import *
import atlas
import cabin
import cockpit as ck
import surf
import kestrel_body as kb
from kestrel_ext import turned
from pieces import *

LEATHER, HIDE, CARPET, YELLOW = 0x1f1a17, 0x2a221d, 0x17171a, 0xf2c14e
# the dials in the atlas' free region: four of them, then the name (kestrel.py draws them)
DIAL = lambda i: atlas.reg(1024 + 172 * i + 2, 458, 1024 + 172 * i + 170, 626)
NAME = atlas.reg(1724, 462, 2040, 542)


def cockpit(m, s, rg):
	tub(m, s)
	tunnel(m)
	dash(m, s, rg)
	steering_wheel(m, rg)
	for sx in (1, -1):
		seat(m, rg, sx)
	doors(m)
	ck.pedals(m, rg)
	things(m, rg)


def tub(m, s):
	uv = kb.cockpit(s, .0)[::2]
	P, N = s.ev(uv), s.nor(uv)
	n = len(P)
	c = np.array([0, .4, -.115])
	d = P - c
	a = np.arctan2(d[:, 0] / .60, d[:, 2] / .54)
	fl = np.stack([.572 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .38, np.full(n, .122), c[2] + .47 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .38], 1)
	inw = norm(-d * [1, 0, 1])
	rows = [P - N * .006, P - N * .028 + inw * .004, P * [1, 0, 1] + [0, .60, 0] + inw * .012, P * [.45, 0, .45] + fl * [.55, 0, .55] + [0, .36, 0], fl + [0, .06, 0], fl + inw * .05]
	w = turned(sheet(np.stack(rows, 0), closed_v=True, angle=60, kind=FABRIC, col=0x1b1a1c, name="cabin.wall"), c, (1, 0, 1), True)
	q = w.P[w.T].mean(1)
	w.T = w.T[~((q[:, 2] > .30) & (q[:, 1] < .62) & (np.abs(q[:, 0]) < .56))]
	m.add(w)
	# the footwell, narrowing forward past the wheel houses
	st = [(.325, .572, .122, .600), (.45, .570, .122, .610), (.80, .545, .124, .60), (.94, .46, .126, .57), (1.12, .40, .130, .54)]
	G = np.stack([np.c_[round_poly([(hw, y0), (hw, y1), (-hw, y1), (-hw, y0)], .05, 4), np.full(20, z)] for z, hw, y0, y1 in st], 0)
	m.add(turned(sheet(G, closed_v=True, angle=60, kind=MATTE, col=0x141416, name="cabin.footwell"), (0, .35, 0), (1, 1, 0), True))
	m.add(prism(G[-1][:, :2], .004, 0, kind=MATTE, col=0x1a1b1e, name="cabin.bulkhead").move(0, 0, 1.122))
	m.add(lay(rrect(1.12, 1.46, .05, 4), .006, 0, kind=FABRIC, col=CARPET, name="cabin.floor").move(0, .124, .18))
	for sx in (1, -1): # rubber mats with ribs, an aluminium heel plate
		m.add(lay(rrect(.36, .44, .03, 4), .008, .003, kind=MATTE, col=0x101012, name="cabin.mat").move(sx * .30, .131, .55))
		for i in range(7):
			m.add(rbox(.30, .004, .012, .0015, 1, kind=MATTE, col=0x1c1c1f, name="cabin.mat").move(sx * .30, .1365, .39 + i * .05), lod=1)
	# the padded wall behind the seats, the bar the belts go to
	for sx in (1, -1):
		for i in range(4):
			m.add(rbox(.105, .20, .030, .013, 2, kind=FABRIC, col=LEATHER, name="cabin.pad").rot("x", .06).move(sx * (.115 + i * .110), .655 - .004 * i, -.602 + .010 * max(0, i - 1) ** 2))
	m.add(tube([(-.575, .60, -.535), (.575, .60, -.535)], .0165, 12, kind=GLOSS, col=0x1a1b1f, name="cabin.bar"))


def tunnel(m):
	z = np.array([-.60, -.40, -.10, .12, .26, .40, .70, 1.10])
	y = np.array([.350, .345, .335, .335, .345, .37, .36, .33])
	w = np.array([.074, .074, .074, .076, .082, .09, .085, .08])
	G = []
	for a, b, c in zip(z, y, w):
		G.append([(c * 1.12, .12, a), (c * 1.02, b - .05, a), (c * .93, b - .018, a), (c * .62, b - .002, a), (0, b, a), (-c * .62, b - .002, a), (-c * .93, b - .018, a), (-c * 1.02, b - .05, a), (-c * 1.12, .12, a)])
	m.add(turned(sheet(np.array(G), angle=70, kind=FABRIC, col=LEATHER, name="cabin.tunnel"), (0, .15, 0), (1, 1, 0)))
	for sx in (1, -1): # stitched seams
		m.add(tube(np.stack([sx * w[:6] * .80, y[:6] - .0065, z[:6]], 1), .0016, 5, kind=FABRIC, col=YELLOW, name="cabin.seam"), lod=1)
	# the gear lever: a plate, a folded boot, the lever and its ball
	o = np.array([-.010, .340, .165])
	m.add(lay(rrect(.105, .150, .020, 5), .004, .0015, 2, kind=BRUSHED, col=0xa9adb3, name="cabin.gate").move(o[0], o[1] + .003, o[2]))
	pr = [(.004, .044), (.012, .036), (.018, .039), (.026, .029), (.033, .031), (.042, .021), (.049, .022), (.062, .012)]
	m.add(turned(lathe(pr[::-1], 20, "y", kind=FABRIC, col=0x15130f, angle=70, name="cabin.boot"), (0, .03, 0), (1, 0, 1)).move(*(o + [0, .004, 0])))
	d = norm(np.array([.06, 1.0, -.16]))
	m.add(tube([o + d * .05, o + d * .150], .0062, 10, kind=METAL, col=0xc9ccd2, name="cabin.lever"))
	m.add(mesh_sdf(lambda p: np.linalg.norm(p * [1, .92, 1], axis=1) - .0235, (-.03, -.03, -.03), (.03, .03, .03), .005, 420, kind=GLOSS, col=0x5a2f16, name="cabin.knob").move(*(o + d * .168)))
	# the handbrake beside the driver
	a, b = np.array([-.035, .335, -.32]), np.array([-.035, .405, -.10])
	m.add(rbox(.045, .020, .11, .008, 2, kind=FABRIC, col=0x15130f, name="cabin.brake").move(a[0], .345, -.29))
	m.add(tube([a, a + (b - a) * .55], .0085, 10, kind=METAL, col=0x8d9096, name="cabin.brake"))
	m.add(tube([a + (b - a) * .50, a + (b - a) * .55, a + (b - a) * .95, b], [.012, .0145, .0135, .010], 12, kind=FABRIC, col=LEATHER, name="cabin.brake"))
	m.add(tube([b, b + (b - a) * .05], .005, 8, kind=METAL, col=0xd5d8dd, name="cabin.brake"))


def dial(m, F, c, i, r):
	"""A round instrument facing along F's z: a bright ring, the face from the atlas, a glass-like rim shadow."""
	q = lathe([(.000, r * .98), (.006, r * 1.00), (.0075, r * 1.05), (.006, r * 1.12), (-.004, r * 1.15)], 32, "z", kind=METAL, col=0xc4c8ce, name="dash.ring")
	m.add(turned(q, (0, 0, -.05), (1, 1, 1)).xf(F, c))
	e = ellipse(r, r, 28)
	p = Part(np.c_[np.r_[[[0, 0]], e], np.zeros(29)], [(0, 1 + k, 1 + (k + 1) % 28) for k in range(28)], kind=SATIN, col=0x0b0b0d, name="dash.dial")
	m.add(ck.uvbox(p, DIAL(i)).xf(F, np.asarray(c) + F[:, 2] * .001))


def dash(m, s, rg):
	xs = np.linspace(-.588, .588, 41)
	ze = np.interp(np.abs(xs), [0, .20, .40, .53, .588], [.430, .425, .390, .300, .185]) # (the opening's edge)
	ye = np.array([s.ev(s.top([(x, z)]))[0, 1] for x, z in zip(xs, ze)]) - .012
	back = np.interp(np.abs(xs), [0, .30, .45, .53, .588], [.125, .118, .098, .070, .042]) # how far it stands out of the edge
	def rows(prof):
		return np.array([[(x, y + b, z - k * t + a) for t, a, b in prof] for x, y, z, k in zip(xs, ye, ze, back)])
	# (share of the way back, along z, up)
	top = sheet(rows([(0, .050, -.004), (.35, 0, .001), (.75, 0, -.001), (.95, 0, -.008), (1.0, -.005, -.021), (.97, 0, -.034), (.90, 0, -.041)]), angle=75, kind=FABRIC, col=LEATHER, name="dash.roll")
	m.add(turned(top, (0, .68, .42), (0, 1, 1)))
	pf = [(.90, 0, -.040), (.88, .0, -.050), (.80, .004, -.155), (.72, .010, -.168), (.30, .03, -.172)]
	G = rows(pf)
	face = [sheet(G[:13], angle=40, kind=PAINT, name="dash.face"), sheet(G[28:], angle=40, kind=PAINT, name="dash.face"), sheet(G[12:29], angle=40, kind=SATIN, col=0x121316, name="dash.face")]
	for q in face:
		m.add(turned(q, (0, .66, .50), (0, 1, 1)))
	for i in (12, 28): # bright strips where the paint meets the middle's black panel
		m.add(tube(G[i, :4] + [0, 0, -.001], .0022, 6, kind=METAL, col=0xc4c8ce, name="dash.trim"))
	j = np.arange(2, 39)
	g = rows([(.915, -.006, -.0385)])[j, 0]
	m.add(tube(g, .0014, 5, kind=FABRIC, col=YELLOW, name="dash.seam"), lod=1)
	def spot(x, y):
		"""A place on the painted face and a frame that looks out of it."""
		k = np.interp(x, xs, np.arange(41))
		R = rows([(.88, .0, -.050), (.80, .004, -.155)])
		a, b = R[int(k)] + (R[min(int(k) + 1, 40)] - R[int(k)]) * (k - int(k))
		t = (y - a[1]) / (b[1] - a[1])
		up = norm(a - b)
		p, q = rows([(.84, 0, -.10)])[[max(int(k) - 2, 0), min(int(k) + 2, 40)], 0]
		z_ = norm(np.cross(p - q, up)) # (out of the dash, towards the seats)
		z_ = z_ if z_[2] < 0 else -z_
		return np.array([x, y, (a + (b - a) * t)[2]]), np.stack([norm(np.cross(up, z_)), up, z_], 1)
	# ---- the cluster: a hooded box round the display and two dials, leaning back to the driver's eyes
	c = np.array([rg["wheel_c"][0], .711, .285])
	F = rot("x", .30) @ np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])
	put = lambda q, x=0, y=0, zf=0.0: q.xf(F, c + F @ np.array([x, y, zf]))
	o = round_poly([(-.158, -.046), (.158, -.046), (.166, .012), (.115, .052), (-.115, .052), (-.166, .012)], [.025, .025, .04, .05, .05, .04], 6)
	hole = [round_poly([(-.068, -.0345), (.068, -.0345), (.068, .0305), (-.068, .0305)], .006, 3)]
	m.add(put(prism(offset_loop(o, .004), .070, .008, kind=FABRIC, col=LEATHER, name="dash.pod"), 0, .001, -.032))
	m.add(put(prism(o, .006, .0015, holes=hole, seg=1, kind=SATIN, col=0x101113, name="dash.bezel"), 0, 0, .004))
	d = Part([(-.068, -.0325, 0), (.068, -.0325, 0), (.068, .0325, 0), (-.068, .0325, 0)], [(0, 1, 2), (0, 2, 3)], uv=[(0, 1), (1, 1), (1, 0), (0, 0)], kind=DISPLAY, col=0x05070a, name="dash.display")
	m.add(put(d, 0, -.002, .0035))
	for i, x in ((0, -.110), (1, .110)):
		dial(m, F, c + F @ np.array([x, -.004, .0075]), i, .030)
	# its hood: the outline's upper half drawn towards the driver
	k = o[(o[:, 1] > -.030)]
	k = k[np.argsort(-k[:, 0])]
	hood = []
	for z, g_ in ((-.05, .004), (.020, .006), (.050, .004), (.054, .000), (.048, -.003), (.004, -.002)):
		hood.append(np.c_[k * [1 + g_ / .16, 1] + [0, g_ * .8], np.full(len(k), z)])
	h = sheet(np.array(hood), angle=60, kind=FABRIC, col=LEATHER, name="dash.hood")
	r_ = np.repeat(np.arange(6), len(k))
	outer = h.N[h.P[:, 2] < .0] # (its outside looks away from the middle)
	if (outer * (h.P[h.P[:, 2] < .0] - [0, -.02, 0]) * [1, 1, 0]).sum() < 0:
		h.flip()
	m.add(put(h))
	# ---- the middle: two dials, lamps, the starter; on the right the name and a grab handle
	for i, x in ((2, .035), (3, -.055)):
		p, B = spot(x, .650)
		dial(m, B @ rot("y", .12), p + B[:, 2] * .006, i, .034)
	for i, (x, col) in enumerate(((-.125, 0x2f9e44), (-.125, 0xd02a1e), (-.125, 0xf0a000))):
		p, B = spot(x, .672 - i * .024)
		m.add(cyl(.0062, .006, 14, .002, "z", kind=GLOSS, col=col, name="dash.lamp", caps=(False, True)).xf(B, p + B[:, 2] * .003))
	p, B = spot(.098, .632)
	m.add(cyl(.0165, .006, 24, .0015, "z", kind=METAL, col=0xc4c8ce, name="dash.starter").xf(B, p + B[:, 2] * .003))
	m.add(cyl(.0125, .012, 20, .003, "z", kind=GLOSS, col=0xc21a12, name="dash.starter").xf(B, p + B[:, 2] * .006))
	p, B = spot(-.34, .668)
	q = ck.label(.150, .038, NAME, name="dash.name")
	m.add(prism(rrect(.162, .046, .012, 4), .005, .0015, kind=GLOSS, col=0x15161c, name="dash.plate").xf(B, p + B[:, 2] * .001))
	q.kind, q.col = GLOSS, lin(0x15161c)
	m.add(q.xf(B, p + B[:, 2] * .0040))
	p, B = spot(-.34, .622)
	m.add(tube(spline([p + B @ np.array(v) for v in ((-.095, 0, -.005), (-.092, 0, .024), (-.075, 0, .032), (.075, 0, .032), (.092, 0, .024), (.095, 0, -.005))], 22), .0082, 10, kind=METAL, col=0xc4c8ce, name="dash.handle"))
	# the switches under it on a slanted panel that runs down to the tunnel
	o, n = np.array([.0, .505, .305]), norm(np.array([.10, .42, -1.0]))
	up = norm(np.array([0, 1.0, 0]) - n * n[1])
	B = np.stack([np.cross(up, n), up, n], 1)
	m.add(prism(rrect(.224, .200, .02, 5), .05, .008, kind=FABRIC, col=LEATHER, name="dash.stack").xf(B, o - n * .042 - up * .035))
	ck.switches(m, o + up * .0, n, -1, arm=False)
	cabin.inside_mirror(m, (0, .845, .275), w=.17, h=.046, tilt=.06, stem=(0, -.075, .055))


def steering_wheel(m, rg, HIDE=HIDE, YELLOW=YELLOW, spoke=(BRUSHED, 0xc4c8ce)):
	"""A round wheel: a leather rim, three drilled spokes, a horn button; laid out as cockpit.steering_wheel."""
	W = Model()
	R = .135
	a = np.linspace(0, 2 * math.pi, 57)[:-1]
	r = .0142 + .0012 * np.exp(-((np.abs(np.angle(np.exp(1j * a))) - 0) / .35) ** 2) + .0012 * np.exp(-((np.abs(np.angle(np.exp(1j * a))) - math.pi) / .35) ** 2)
	W.add(tube(np.stack([R * np.cos(a), R * np.sin(a), 0 * a], 1), r, 12, closed=True, up=(0, 0, 1), kind=FABRIC, col=HIDE, name="swheel.rim"))
	W.add(tube(np.stack([(R - .0146) * np.cos(a), (R - .0146) * np.sin(a), 0 * a], 1), .0014, 5, closed=True, up=(0, 0, 1), kind=FABRIC, col=YELLOW, name="swheel.stitch"), lod=1)
	t = np.radians([84, 96])
	W.add(tube([(R * math.cos(q), R * math.sin(q), 0) for q in np.linspace(*t, 5)], .0158, 12, up=(0, 0, 1), kind=FABRIC, col=YELLOW, name="swheel.mark"))
	for g in (0, math.pi, -math.pi / 2):
		o = round_poly([(.026, -.017), (R - .010, -.0105), (R - .004, 0), (R - .010, .0105), (.026, .017)], .004, 3)
		hs = [ellipse(q, q, 14) + [x, 0] for x, q in ((.054, .0072), (.077, .0060), (.097, .0048))]
		W.add(prism(o, .0038, .001, holes=hs, seg=1, kind=spoke[0], col=spoke[1], name="swheel.spoke").rot("z", g).move(0, 0, .004))
	prof = [(-.020, 0), (-.0195, .012), (-.017, .021), (-.012, .027), (.002, .031), (.012, .036), (.034, .034)]
	W.add(turned(lathe(prof[::-1], 28, "z", kind=SATIN, col=0x131416, angle=50, name="swheel.boss"), (0, 0, .02)))
	W.add(cyl(.0172, .003, 26, .0012, "z", kind=GLOSS, col=YELLOW, name="swheel.horn").move(0, 0, -.0198))
	for sx in (1, -1): # the horn's small bird: two wings
		w = np.array(round_poly([(0, -.03), (.05, .0), (.115, .035), (.125, .055), (.06, .04), (0, .033)], .008, 2)) # (ten times as big: the triangulation welds what is tiny)
		w = w if sx > 0 else (w * [-1, 1])[::-1]
		W.add(prism(w, .01, 0, kind=GLOSS, col=0x14151a, name="swheel.horn").scale(.1).move(0, -.001, -.0214), lod=1)
	for i in range(6):
		q = i * math.pi / 3 + .3
		for b in bolt((.0285 * math.cos(q), .0285 * math.sin(q), .000), (0, 0, -1), .006, .002, 8, name="swheel.bolt"):
			W.add(b, lod=1)
	for sx, col in ((1, 0xe03131), (-1, 0x2f9e44)): # two buttons on the spokes
		W.add(cyl(.0085, .010, 16, .002, "z", kind=SATIN, col=0x0f1012, name="swheel.button").move(sx * .040, .026, -.002))
		W.add(cyl(.0060, .006, 14, .002, "z", kind=GLOSS, col=col, name="swheel.button").move(sx * .040, .026, -.0085))
		W.add(tube([(sx * .024, .012, .006), (sx * .040, .026, .003)], .004, 6, kind=SATIN, col=0x0f1012, name="swheel.button"))
	for p in W.parts:
		m.add(p.xf(rg["wheel_basis"], rg["wheel_c"]), bone=STEERING)
	B, c = rg["wheel_basis"], rg["wheel_c"]
	z = B[:, 2]
	m.add(tube([c + z * .034, c + z * .10, c + z * .105, c + z * .24], [.024, .024, .034, .036], 16, kind=SATIN, col=0x17181b, name="dash.column"))
	for sx in (1, -1): # stalks for the lamps and the wipers
		a = c + z * .125 + B[:, 0] * sx * .03
		m.add(tube([a, a + B[:, 0] * sx * .050 - z * .012, a + B[:, 0] * sx * .095 + B[:, 1] * .006 - z * .030], [.0055, .0050, .0070], 8, kind=SATIN, col=0x0f1012, name="dash.stalk"))


def smax(a, b, k):
	return -smin(-a, -b, k)


def shell(m, hip, u, f, hide, col=0x17181b, kind=SATIN):
	"""A bucket seat worked round a driver whose hip lies at `hip` (u up his back, f ahead): a moulded shell with a rolled edge, pads."""
	B = np.stack([[1.0, 0, 0], u, -f], 1) # x, up the back, backwards
	def sd(p):
		q = (p - hip) @ B
		x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
		w = np.interp(y, [-.16, 0, .20, .32, .42, .60], [.212, .224, .230, .222, .178, .140])
		wing = .050 * np.clip((x - .12) / .1, 0, 1) * np.clip((.36 - y) / .12, 0, 1)
		s_ = smax(np.abs(z - .055) - .085 - wing, smax(x - w, smax(-.165 - y, y - .56, .02), .03), .02)
		hol = smax(z - .118 + np.clip((x - .11) / .09, 0, 1) ** 2 * .060, x - w + .020, .02)
		return smax(s_ + .012, -hol, .010) - .012
	m.add(mesh_sdf(sd, hip + [-.32, -.24, -.44], hip + [.32, .60, .30], .0105, 2400, kind=kind, col=col, name="seat.shell"))
	for y, h, w in ((.40, .11, .15), (.20, .14, .14)):
		m.add(rbox(w * 2, h, .024, .011, 2, kind=FABRIC, col=hide, name="seat.pad").xf(B, hip + u * y - f * .112))
	c = mesh_sdf(lambda p: sd_box(p, (0, 0, 0), (.19, .035, .17), .03) - .003 * np.cos(p[:, 0] * 60), (-.21, -.05, -.19), (.21, .05, .19), .012, 520, kind=FABRIC, col=hide, name="seat.cushion")
	m.add(c.rot("x", -.16).move(hip[0], hip[1] - .105, hip[2] + .12))


def seat(m, rg, sx):
	"""A bucket on its rails; the belts from the bar behind it: worn by the driver, laid out on the empty seat."""
	hip = rg["hip"] * [sx, 1, 1]
	u, f = rg["u"], rg["f"]
	k = len(m.parts)
	shell(m, hip, u, f, HIDE)
	at = lambda a, b=0.0, x=0.0: hip + u * a + f * b + np.array([x, 0, 0])
	B = np.stack([[1.0, 0, 0], u, -f], 1)
	# yellow piping round the back pads, the slots for the belts
	for y, h, w in ((.40, .11, .15), (.20, .14, .14)):
		q = np.array(rrect(w * 2 - .02, h - .02, .012, 3))
		P = np.stack([hip + u * (y + b) - f * .0975 + np.array([a, 0, 0]) for a, b in q])
		m.add(tube(P, .0022, 5, closed=True, kind=FABRIC, col=YELLOW, name="seat.piping"), lod=1)
	for x in (.075, -.075):
		m.add(prism(rrect(.066, .026, .010, 4), .046, .003, kind=SATIN, col=0x0c0c0d, name="seat.slot").xf(B, at(.500, -.060, x)))
	for x in (.17, -.17):
		m.add(rbox(.030, .016, .46, .004, 1, kind=METAL, col=0x55585e, name="seat.rail").move(hip[0] + x, .135, hip[2] - .02))
	belt = 0x1c1d22 if sx > 0 else 0x1c1d22
	bar = np.array([0, .60, -.535])
	for x in (.075, -.075):
		top = [at(.525, .055, x), at(.575, -.010, x), at(.570, -.060, x), at(.520, -.115, x)] if sx > 0 else [at(.505, -.030, x), at(.510, -.070, x), at(.505, -.115, x)]
		c = spline(top + [np.array([hip[0] + x * .9, .640, -.500]), bar * [0, 1, 1] + [hip[0] + x * .85, .012, .010]], 16)
		X = np.array([.024, 0, 0])
		m.add(strip(c - X, c + X, .003, kind=FABRIC, col=belt, name="seat.belt"))
		m.add(rbox(.056, .040, .040, .012, 2, kind=METAL, col=0x55585e, name="seat.loop").move(hip[0] + x * .85, .60, -.535))
	if sx < 0:
		X = np.array([.023, 0, 0])
		for x in (.075, -.075):
			c = spline([at(.505, -.040, x), at(.485, -.078, x), at(.40, -.093, x * .95), at(.28, -.094, x * .85), at(.16, -.090, x * .7), at(.075, -.070, x * .5), at(.03, .0, x * .4)], 20)
			m.add(strip(c - X, c + X, .003, kind=FABRIC, col=belt, name="seat.belt"))
			c = spline([at(-.04, .02, x * 2.9), at(-.028, .05, x * 2.4), at(-.055, .06, x * 1.5), at(-.045, .055, x * .5)], 12)
			Y = f * .022
			m.add(strip(c - Y, c + Y, .003, kind=FABRIC, col=belt, name="seat.belt"))
		p = at(-.035, .055)
		m.add(cyl(.034, .014, 24, .004, "y", kind=METAL, col=0xb4b7bd, name="seat.buckle").move(*p))
		m.add(cyl(.021, .006, 20, .002, "y", kind=GLOSS, col=0xc4161f, name="seat.buckle").move(*(p + [0, .009, 0])))


def doors(m):
	for sx in (1, -1):
		o = round_poly([(-.44, .32), (-.40, .245), (.36, .245), (.42, .33), (.405, .575), (.20, .625), (-.32, .625), (-.42, .565)], [.05, .05, .05, .05, .06, .10, .10, .06], 5)
		lean = rot("z", -sx * .10) # (it leans with the wall)
		def put(q):
			m.add(q.move(0, -.45, 0).xf(lean, (sx * .583, .45, 0)))
		put(plate(o, .014, .005, 2, kind=FABRIC, col=LEATHER, name="cabin.door"))
		put(plate(round_poly([(-.36, .40), (-.33, .285), (.28, .285), (.33, .36), (.32, .43), (-.34, .43)], .03, 4), .014, .005, 2, kind=FABRIC, col=HIDE, name="cabin.pocket").move(-sx * .008))
		put(plate(round_poly([(-.405, .560), (-.405, .540), (.395, .540), (.395, .560)], .006, 2), .016, .003, 1, kind=PAINT, name="cabin.strip"))
		a = [(-sx * .012, .515, -.17), (-sx * .040, .508, -.13), (-sx * .043, .505, -.03), (-sx * .012, .512, .01)]
		c = spline(a, 14)
		Y = np.array([0, .013, 0])
		put(strip(c - Y, c + Y, .004, kind=FABRIC, col=YELLOW, name="cabin.pull"))
		for z in (-.17, .01):
			put(cyl(.010, .006, 14, .002, "x", kind=METAL, col=0xc4c8ce, name="cabin.pull").move(-sx * .014, .5135, z))
		put(tube([(-sx * .010, .588, .17), (-sx * .026, .588, .165), (-sx * .028, .588, .09)], [.006, .006, .0045], 8, kind=METAL, col=0xc4c8ce, name="cabin.latch"))
		put(cyl(.016, .006, 18, .002, "x", kind=METAL, col=0x8d9096, name="cabin.latch").move(-sx * .009, .588, .17))


def things(m, rg):
	"""The extinguisher across the passenger's footwell, a foot bar."""
	K = Model()
	ck.kit(K, rg)
	c = np.array([-.300, .195, .10])
	for p in K.parts:
		if p.name in ("kit.bottle", "kit.strap", "kit.valve", "kit.label"):
			p.rot("y", math.pi / 2, c)
			m.add(p.move(-.03, -.008, .22))
	m.add(tube([(-.42, .20, .86), (-.42, .22, .83), (-.16, .22, .83), (-.16, .20, .86)], .011, 10, kind=METAL, col=0x8d9096, name="kit.bar"))

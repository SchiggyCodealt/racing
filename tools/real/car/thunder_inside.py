"""thunder_inside.py: the Thunder's cabin: a stripped GT racer, left-hand drive: lining, doors, floor and tunnel, firewall, the
dash with its display and panels, the seat with its head wings, a welded cage, the tray with the fuel cell behind."""
import math
import numpy as np
from lib import *
import surf
import cabin
import cockpit
import atlas
from racer_body import densify
import thunder_body as tb
from thunder_ext import atlas_sign
from pieces import *
from thunder_kit import *

SHELL = 0x33363b    # the painted inside of the body
METAL_ = 0x6f737a   # floor, tunnel
CAGE = 0xc9ccd1
REGION = [(0, .435), (.30, .400), (.52, .300), (.655, .170), (.728, -.02), (.738, -.50), (.728, -.95), (.708, -1.36), (.50, -1.70), (0, -1.745)]


def inside(m, s, c, rg):
	region = tb.closed_top(s, tb.mirrored(REGION), .05)
	cabin.lining(m, s, c.windows(), region, .020, kind=SATIN, col=SHELL)
	_shell(m, s)
	_dash(m, s, rg)
	cockpit.steering_wheel(m, rg)
	_seat(m, rg)
	cockpit.pedals(m, rg)
	_cage(m, s)
	_kit(m, rg)
	cabin.inside_mirror(m, (.02, 1.078, -.215), .23, .055, .06, (0, .055, .045))


def under(s, x, z, d):
	"""A point d under the skin at (x, z)."""
	uv = s.top([(x, z)])
	return s.ev(uv)[0] - s.nor(uv)[0] * d


def _shell(m, s):
	# the doors and the footwell's sides: from the lining's edge down to the floor
	zs = np.array([.70, .50, .30, .12, -.02, -.20, -.45, -.70, -.90, -1.03])
	for sx in (1, -1):
		G = []
		for z in zs:
			xt = np.interp(-z, [-.70, -.12, .02, 1.03], [.70, .70, .728, .725])
			t = under(s, sx * xt, z, .021)
			f = np.interp(-z, [-.70, -.35, .0], [.72, .84, .90]) # (narrower towards the pedals)
			G.append([t, (sx * (f - .045), t[1] - .055, z), (sx * f, .68, z), (sx * f, .46, z), (sx * (f - .010), .25, z), (sx * (f - .035), .115, z)])
		q = sheet(np.array(G), angle=50, kind=CARBON, col=0x202227, name="door.card")
		m.add(up_to(q, [-sx, 0, 0]))
		# a pull strap, the opener, a pocket's edge
		m.add(tube(spline([(sx * .895, .60, -.36), (sx * .868, .585, -.40), (sx * .868, .57, -.52), (sx * .895, .575, -.56)], 14), .011, 8, flat=.35, kind=FABRIC, col=0xffb81c, name="door.strap"))
		m.add(rbox(.012, .036, .110, .005, 2, kind=METAL, col=0x9a9da3, name="door.opener").move(sx * .888, .665, -.30))
		m.add(rbox(.010, .10, .34, .004, 2, kind=SATIN, col=0x17181b, name="door.pocket").move(sx * .890, .30, -.42))
	# floor, firewall
	m.add(lay(rrect(1.80, 1.78, .02, 2), .006, 0, kind=SATIN, col=METAL_, name="cabin.floor").move(0, .112, -.17))
	o = [(.80, .11), (.80, .80), (-.80, .80), (-.80, .11)]
	m.add(prism(o, .006, 0, kind=SATIN, col=METAL_, name="cabin.firewall").move(0, 0, .705))
	for x in (-.52, -.18): # stiffening beads and a loom through it
		m.add(tube([(x, .20, .701), (x, .66, .701)], .012, 8, kind=SATIN, col=METAL_, name="cabin.firewall"))
	# the tunnel
	st = [(.71, .150, .40), (.40, .140, .385), (.0, .130, .36), (-.45, .125, .34), (-1.03, .125, .32)]
	G = np.stack([np.c_[round_poly([(w + .02, .11), (w, y - .02), (w - .03, y), (-w + .03, y), (-w, y - .02), (-w - .02, .11)], [0, .02, .02, .02, .02, 0], 4), np.full(22, z)] for z, w, y in st], 0)
	m.add(away(sheet(G, angle=50, kind=SATIN, col=METAL_, name="cabin.tunnel"), [0, .2, 0], (1, 1, 0)))
	# ribs across the floor
	for z in (.42, -.05):
		for sx in (1, -1):
			m.add(rbox(.60, .014, .030, .006, 1, kind=SATIN, col=METAL_, name="cabin.rib").move(sx * .49, .120, z))
	# behind the seats: a bulkhead, the tray over the axle, ledges over the wheels
	h = [(.905, .11), (.905, .70), (.735, .850), (.585, .846), (.575, .700)]
	o = np.array(h + [(-x, y) for x, y in h[::-1]])
	m.add(prism(o, .006, 0, kind=SATIN, col=SHELL, name="cabin.bulkhead").move(0, 0, -1.030))
	zz = np.linspace(-1.03, -1.76, 9)
	G = []
	for z in zz:
		k = (-1.03 - z) / .73
		xe = np.interp(-z, [1.03, 1.36, 1.70, 1.76], [.725, .708, .52, .40])
		t = under(s, xe, z, .021)
		w = min(.575, xe - .03)
		y = .700 + .105 * k
		half = [(0, y), (w - .02, y), (w, y + .02), (w, max(t[1] - .012, y + .03)), (t[0], t[1])]
		G.append([(x, b, z) for x, b in half[::-1]] + [(-x, b, z) for x, b in half[1:]])
	m.add(up_to(sheet(np.array(G), angle=45, kind=SATIN, col=SHELL, name="cabin.tray"), [0, 1, 0]))


def _dash(m, s, rg):
	"""A flat carbon board with a cowl over the display, and what hangs on it."""
	xs = np.linspace(-.715, .715, 33)
	base = np.array([(0, .372), (.30, .336), (.48, .245), (.574, .130), (.66, .05), (.72, -.01)])
	zb = np.interp(np.abs(xs), base[:, 0], base[:, 1]) + .022
	zr = .045 - .060 * (np.abs(xs) / .715) ** 3
	yb = np.array([under(s, x, z, .030)[1] for x, z in zip(xs, zb)])
	yt = np.minimum(.780, yb - .006)
	low = .565 + .0 * xs
	rows = [np.stack([xs, yb, zb], 1), np.stack([xs, yt * .6 + yb * .4 + .004, zb * .5 + zr * .5], 1), np.stack([xs, yt, zr + .040], 1), np.stack([xs, yt - .006, zr + .014], 1), np.stack([xs, yt - .024, zr], 1),
		np.stack([xs, yt * .5 + low * .5, zr + .004], 1), np.stack([xs, low + .02, zr + .016], 1), np.stack([xs, low, zr + .045], 1), np.stack([xs, low + .02, zr + .20], 1)]
	p = sheet(np.stack(rows, 0), angle=55, kind=MATTE, col=0x141518, name="dash.board")
	m.add(up_to(p, [0, .6, -1]))
	x0 = rg["hip"][0]
	cockpit.pod(m, (x0, .768, .012), .24)
	# a binnacle's cheeks beside the display, vents, the panels
	for x in (.62, .05, -.33, -.60):
		_vent(m, (x, .705 if x != .05 else .728, np.interp(abs(x), np.abs(xs[16:]), zr[16:]) - .004), .034 if x != .05 else .026)
	for x, sx in ((.055, -1),):
		o = np.array([x, .500, -.090])
		cockpit.switches(m, o, (.52, .42, -.62), sx, False)
	n = norm(np.array([.52, .42, -.62]))
	m.add(tube([np.array([.055, .500, -.090]) - n * .012, (.03, .43, -.02), (.02, .34, .02)], .022, 10, kind=SATIN, col=0x1b1c1f, name="dash.stalk"))
	m.add(tube([np.array([.055, .500, -.090]) - n * .012 + [0, .03, 0], (.05, .56, .035)], .014, 8, kind=SATIN, col=0x1b1c1f, name="dash.stalk"))
	cockpit.switches(m, (.715, .600, -.060), (-.62, .40, -.66), 1, False)
	m.add(tube([(.725, .595, -.050), (.76, .60, .03)], .018, 8, kind=SATIN, col=0x1b1c1f, name="dash.stalk"))
	# the car's name on the passenger's side; a data logger under it; the loom
	z = np.interp(.30, np.abs(xs[16:]), zr[16:])
	F = np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])
	lx = np.linspace(-.19, -.53, 9)
	r_ = atlas_sign("name")
	uv = np.array([[(r_[0] + (r_[1] - r_[0]) * k, r_[3 if e == 0 else 2]) for k in np.linspace(0, 1, 9)] for e in (0, 1)])
	face = lambda y: np.stack([lx, np.full(9, y), np.interp(-lx, np.abs(xs[16:]), zr[16:]) - .0025 + .004 * abs(y - .66) / .1], 1)
	q = sheet(np.stack([face(.622), face(.688)], 0), uv=uv, kind=MATTE, col=0x141518, name="dash.name")
	q.tex = True
	m.add(up_to(q, [0, 0, -1]))
	m.add(rbox(.16, .045, .12, .006, 2, kind=METAL, col=0x8d9096, name="dash.logger").move(-.28, .535, .10))
	m.add(rbox(.12, .07, .10, .006, 2, kind=SATIN, col=0x2a2c31, name="dash.logger").move(-.50, .525, .12))
	for k in range(4):
		a = np.array([-.20 - .10 * k, .55, .10 + .01 * k])
		m.add(tube(spline([a, a + [.05, -.06, .05], a + [.10, -.12, .20], (-.10 - .03 * k, .36 - .03 * k, .50), (-.12 - .03 * k, .34, .70)], 14), .0055 - .0006 * (k % 3), 6, kind=MATTE, col=(0x111113, 0x8f1f17, 0x1c1d20, 0x1f3f7f)[k], name="dash.loom"), lod=1)


def _vent(m, p, r):
	"""A round air nozzle facing the driver."""
	F = np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])
	a = lathe([(.0, r * .80), (.010, r * .84), (.012, r * .95), (.004, r * 1.08), (-.004, r * 1.10)], 26, "z", kind=SATIN, col=0x0e0f11, name="dash.vent")
	m.add(up_to(a, [0, 0, 1]).xf(F, p))
	m.add(cyl(r * .82, .002, 22, 0, "z", kind=MATTE, col=BLACK, name="dash.vent").xf(F, p))
	for k in (-1, 0, 1):
		m.add(rbox(r * 1.5 * (1 - .18 * abs(k)), .0025, .012, .001, 1, kind=SATIN, col=0x1b1c1f, name="dash.vent").rot("x", .3).move(0, k * r * .42, .004).xf(F, p))


def _seat(m, rg):
	cockpit.seat(m, rg)
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	B = np.stack([[1.0, 0, 0], u, -f], 1)
	# the wings beside the helmet: one curved shell round its back
	def sd(p):
		q = (p - hip) @ B
		x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2]
		# a horseshoe seen along the back's line: arms at |x| = .185 forward to z = -.03, the back at z = .16
		a = np.maximum(np.abs(x - .186) - .010, np.maximum(-.050 - z, z - .12))
		b = np.maximum(np.abs(z - .150) - .010, x - .150)
		cn = np.maximum(np.abs(np.hypot(np.maximum(x - .150, 0), np.maximum(z - .114, 0)) - .036) - .010, np.maximum(.150 - x, .114 - z))
		d = np.minimum(np.minimum(a, b), cn)
		top = np.interp(z, [-.05, .02, .16], [.79, .83, .85])
		return np.maximum(d, np.maximum(y - top, np.interp(z, [-.05, .05, .16], [.66, .56, .50]) - y))
	m.add(mesh_sdf(sd, hip + [-.23, .28, -.64], hip + [.23, .92, .0], .0105, 1300, kind=CARBON, col=0x1f2124, name="seat.wings"))
	for sx in (1, -1):
		m.add(rbox(.024, .150, .115, .011, 2, kind=FABRIC, col=0x1b1c1f, name="seat.pad").xf(B, hip + u * .735 - f * .040 + np.array([sx * .167, 0, 0])))
		# mounts to the floor
		o = round_poly([(-.16, .0), (.20, .0), (.17, .13), (.06, .10), (-.08, .10), (-.15, .17)], .015, 3)
		m.add(plate(o, .006, holes=[ellipse(.022, .022, 14) + [z, .055] for z in (-.08, .02, .12)], kind=METAL, col=0x55585e, name="seat.mount").move(hip[0] + sx * .222, .115, hip[2] + .05))


def _cage(m, s):
	zh = -.955
	P = lambda x, z, d=.052: under(s, x, z, d)
	for sx in (1,):
		A = P(.46, zh)
		hoop = [(.775, .115, zh), (.775, .45, zh), P(.690, zh, .050), A, A * [-1, 1, 1], P(-.690, zh, .050), (-.775, .45, zh), (-.775, .115, zh)]
	legs = []
	for sx in (1, -1):
		legs.append([P(sx * .505, zh), P(sx * .520, -.62), P(sx * .512, -.36, .050), P(sx * .548, -.14, .048), P(sx * .585, .035, .050), (sx * .655, .70, .205), (sx * .690, .42, .30), (sx * .690, .115, .335)])
		legs.append([(sx * .775, .60, zh), (sx * .815, .47, -.40), (sx * .690, .30, .310)])             # the door's cross
		legs.append([(sx * .775, .25, zh), (sx * .815, .40, -.36), (sx * .668, .62, .230)])
		legs.append([P(sx * .44, zh), P(sx * .40, -1.30, .060), (sx * .47, .785, -1.62)])                # back to the axle
	legs.append([P(-.500, -.40, .046), P(.42, -.90, .046)])                    # the roof's brace, behind the driver's head
	H = P(.505, -.355, .044)
	legs.append([H, P(.25, -.350, .042), P(-.25, -.350, .042), H * [-1, 1, 1]])
	legs.append([P(.45, zh), (-.765, .30, zh)])
	legs.append([(.735, .690, zh), (-.735, .690, zh)])
	legs.append([(.668, .60, .235), (-.668, .60, .235)]) # behind the dash
	cabin.cage(m, [hoop] + legs, .0180, CAGE, SATIN, .07, 10)
	for sx in (1, -1):
		m.add(rbox(.13, .010, .13, .004, 1, kind=SATIN, col=CAGE, name="cage.foot").move(sx * .775, .120, zh))
		m.add(rbox(.13, .010, .13, .004, 1, kind=SATIN, col=CAGE, name="cage.foot").move(sx * .690, .120, .335))
		# gussets at the hoop's corners
		cabin.pad(m, P(sx * .519, -.56, .054), P(sx * .507, -.80, .054), .031, col=0x17181b)


def _kit(m, rg):
	"""On the passenger's side: the extinguisher, the control unit; behind: the fuel cell and its hoses; the driver's air."""
	t = Model()
	cockpit.kit(t, rg)
	for q in t.parts:
		left = q.P[:, 0].mean() > 0
		m.add(q.move(*((-.66, -.012, -.30) if left else (-.30, -.012, -.34))))
	m.add(rbox(.78, .150, .46, .022, 3, kind=CARBON, col=0x1a1b1f, name="kit.cell").rot("x", -.14).move(0, .800, -1.33))
	for x in (-.26, .26):
		m.add(rbox(.035, .158, .47, .006, 1, kind=FABRIC, col=0x9a9da3, name="kit.cellstrap").rot("x", -.14).move(x, .801, -1.33))
	for dz in (0, .06):
		m.add(tube(spline([(.24 + dz, .860, -1.20), (.34 + dz, .905, -1.13), (.55, .880, -1.06 - dz * .4), (.72, .835, -1.03)], 14), .021, 10, kind=BRUSHED, col=0x8d9096, name="kit.hose"))
	m.add(cyl(.060, .020, 26, .004, "y", kind=METAL, col=0x8d9096, name="kit.cap").rot("x", -.14).move(0, .885, -1.30))
	q = cockpit.label(.13, .065, atlas.WARN, name="kit.label").rot("x", -math.pi / 2 - .14)
	m.add(q.move(-.13, .8845, -1.22))
	# a corrugated hose from the left vent to the seat
	n = 60
	path = spline([(.60, .56, .05), (.70, .46, -.02), (.74, .30, -.20), (.66, .22, -.50), (.60, .26, -.70)], n)
	m.add(tube(path, .021 + .0022 * np.sin(np.arange(n) * 2.1), 10, kind=MATTE, col=0x1a1b1e, name="kit.airhose"))

"""dune_ext.py: the outside of the Dune: the frame, its panels, lamps, the engine with its fan, pipes and filters, the tank, small things."""
import math
import numpy as np
from lib import *
import surf
import dune_body as db
import atlas
from cockpit import label
from kestrel_ext import turned, ring
from pieces import *
from racer_body import densify

FRAME = ACCENT
STEEL, DARK = 0x9a9da3, 0x1d1e21
NAME = atlas.reg(1724, 462, 2040, 542)


def bar(m, path, r, bend=.06, seg=10, kind=FRAME, col=0x2b2e33, name="cage.tube", coarse=None):
	"""A bent tube of the frame, and its coarse copy for the lighter meshes."""
	P = db.round_path(path, bend)
	Q = P if len(P) < 5 else np.array([P[0]] + [P[i] for i in range(1, len(P) - 1) if (i % 3) == 1] + [P[-1]])
	for _ in range(2): # (corners just outside the tubes it runs into: the baked shade must not spread from inside them along the whole bar)
		a, b = P[0], P[1]
		L = np.linalg.norm(b - a)
		new = [a + (b - a) * t for t in (min(.3, .05 / L), min(.45, .12 / L)) + ((.5,) if len(P) == 2 else ())]
		P = np.concatenate([P[:1], new, P[1:]])[::-1]
	m.add(tube(P, r, seg, kind=kind, col=col, name=name), lod=1)
	m.add(tube(Q, r, 5, caps=False, kind=kind, col=col, name=name + ".stand"), lod=4)


def exterior(m, s):
	for p, r, b in db.SIDES:
		bar(m, p, r, b)
		bar(m, db.M(p), r, b)
	for p, r, b in db.OVER:
		bar(m, p, r, b)
	_gussets(m)
	_nose(m, s)
	_flanks(m, s)
	_roof(m, s)
	_tail(m, s)
	_engine(m)
	_tank(m)
	_lamps(m)
	_small(m, s)


def _gussets(m):
	"""Small plates in the frame's corners, bolted feet of the pillars."""
	def g(a, b, c, t=.004):
		a, b, c = (np.array(q, float) for q in (a, b, c))
		n = norm(np.cross(b - a, c - a)) * t
		V = np.array([a + n, b + n, c + n, a - n, b - n, c - n])
		p = Part(V, [(0, 1, 2), (3, 5, 4), (0, 3, 4), (0, 4, 1), (1, 4, 5), (1, 5, 2), (2, 5, 3), (2, 3, 0)], kind=FRAME, angle=20, name="cage.gusset")
		m.add(outward(p), lod=1)
	for sx in (1, -1):
		q = lambda p: np.array(p) * [sx, 1, 1]
		g(q((.392, 1.545, .02)), q((.401, 1.575, -.16)), q((.411, 1.480, .095)))
		g(q((.405, 1.585, -.69)), q((.400, 1.580, -.52)), q((.470, 1.460, -.688)))
		g(q((.446, .905, .600)), q((.480, .900, .44)), q((.438, 1.050, .490)))
		m.add(cyl(.034, .012, 20, .002, "y", kind=SATIN, col=DARK, name="cage.collar", bseg=1).rot("x", -.45).move(sx * .448, .955, .555), lod=1)


def _panel(m, s, c, kind=PAINT, name="body.panel", back=0x1b1c1f, holes=(), t=.004, **kw):
	"""A thin panel: painted outside, dark inside, its edge folded."""
	q = dict(tol=.0007, hmin=.014, hmax=.09, edge_tol=.0004, edge_hmax=.05)
	for p in surf.trim(s, only=c, holes=holes, flange=.010, kind=kind, name=name, **{**q, **kw}):
		m.add(p)
	for p in surf.trim(s, only=c, holes=holes, flange=None, offset=-t, kind=SATIN, col=back, name=name + "back", tol=.0015, hmin=.02, hmax=.12, edge_tol=.0006, edge_hmax=.06):
		m.add(p.flip())


def fix(m, s, uvs, r=.0075):
	for uv in uvs:
		uv = np.atleast_2d(uv)
		m.add(dzus(s.ev(uv)[0], s.nor(uv)[0], r, name="small.dzus"), lod=1)


def _nose(m, s):
	n = s["nose"]
	hole = [n.top(densify(round_poly([(x + .085 * sx, z - .10), (x + .085 * sx, z + .10), (x - .085 * sx, z + .10), (x - .085 * sx, z - .10)][::sx], .022, 5))) for sx, x, z in ((1, .165, .82), (-1, -.165, .82))]
	edge = np.array([(u, v) for u, v in db.loop(n, .0, .0, .012)])
	_panel(m, n, edge, holes=hole, name="body.nose")
	for sx in (1, -1):
		m.add(louvres(n, sx, .080, .250, .72, .92, 5, depth=.018, name="body.louvre", kind=PAINT))
	# the closed front of the cowl: a mesh in a dark ring
	e = n.ev(np.stack([np.zeros(49), np.linspace(0, n.V, 49)], 1))
	o = np.concatenate([e[:, :2]])
	o = o if surf._ccw(o) else o[::-1]
	m.add(prism(o, .010, .004, seg=2, kind=PAINT, name="front.wall").move(0, 0, 1.7625))
	# its open underside: a pan from the lower rail to the skid plate
	pan = [(1.955, .378, .196), (1.70, .392, .160), (1.50, .345, .240), (1.10, .318, .335), (.50, .312, .450), (-.40, .312, .470), (-.68, .314, .462)]
	for y0, col, kind, nm in ((0, 0x8d9096, BRUSHED, "floor.pan"), (.005, 0x77797e, BRUSHED, "floor.inside")):
		G = np.array([[(w * t, y + y0, z) for t in np.linspace(1, -1, 5)] for z, y, w in pan])
		p = sheet(G, angle=30, kind=kind, col=col, name=nm)
		m.add(p if (p.N[:, 1].mean() < 0) == (y0 == 0) else p.flip())
	for z in np.linspace(.35, -.55, 6): # ribs pressed into the floor
		m.add(rbox(.78, .008, .022, .003, 1, kind=BRUSHED, col=0x8d9096, name="floor.rib").move(0, .318, z), lod=1)
	for x in (-.12, 0, .12): # and into the skid plate
		m.add(strip([(x - .012, .379, 1.94), (x - .012, .391, 1.71)], [(x + .012, .379, 1.94), (x + .012, .391, 1.71)], .012, kind=BRUSHED, col=0x9a9da3, name="floor.rib"), lod=1)
	for sx in (1, -1):
		vv = np.interp(sx * .5 + .5, [0, 1], [n.V * .90, n.V * .10])
		fix(m, n, [(u, vv) for u in np.linspace(.22, n.U - .06, 6)])
		fix(m, n, [(n.U - .03, n.V / 2 + sx * q) for q in (.12, .30)])


def _flanks(m, s):
	for k, sx in ((0, 1), (1, -1)):
		f = s["flank"][k]
		_panel(m, f, db.loop(f, .0, .0, .05), name="body.flank")
		# a pressed step along the panel, screws round its edge
		for v0 in (.20, .80):
			uv = np.stack([np.linspace(.06, f.U - .06, 20), np.full(20, f.V * v0)], 1)
			P, N = f.ev(uv), f.nor(uv)
			m.add(tube(P + N * .0010, .0042, 6, kind=PAINT, name="body.bead"), lod=1)
		fix(m, f, [(u, v) for u in (.03, f.U * .33, f.U * .67, f.U - .03) for v in (.028, f.V - .028)])


def _roof(m, s):
	r = s["roof"]
	_panel(m, r, db.loop(r, .0, .0, .05), name="body.roof")
	fix(m, r, [(u, v) for u in (.04, r.U * .5, r.U - .04) for v in (.030, r.V - .030)])
	for x in (-.19, .19): # beads that stiffen it
		uv = np.stack([np.linspace(.08, r.U - .08, 12), np.full(12, r.V / 2 + x)], 1)
		P, N = r.ev(uv), r.nor(uv)
		m.add(tube(P + N * .0010, .0045, 6, kind=PAINT, name="body.bead"), lod=1)


def _tail(m, s):
	l = s["lid"]
	vents = [l.top(densify(round_poly([(x + .072, -1.89), (x + .072, -1.69), (x - .072, -1.69), (x - .072, -1.89)][::1], .018, 4))) for x in (.125, -.125)]
	_panel(m, l, db.loop(l, .0, .0, .04), name="body.lid", holes=vents)
	for sx in (1, -1):
		m.add(louvres(l, sx, .053, .197, -1.89, -1.69, 5, depth=.016, name="body.louvre", kind=PAINT))
		# its brackets down to the tail's rail
		m.add(tube([(sx * .222, .916, -1.945), (sx * .262, .815, -1.935)], .009, 8, kind=SATIN, col=DARK, name="tail.stay"), lod=1)
		m.add(tube([(sx * .238, .990, -1.64), (sx * .325, .885, -1.56)], .009, 8, kind=SATIN, col=DARK, name="tail.stay"), lod=1)
	# the board between the pipes: the name, and the lights at the frame's corners
	F = np.diag([-1.0, 1, -1])
	z0 = -1.955
	m.add(prism(rrect(.250, .080, .014, 5), .006, .002, kind=METAL, col=0x8d9096, name="tail.plate").move(0, .705, z0))
	m.add(prism(rrect(.240, .070, .010, 5), .003, .001, kind=GLOSS, col=0x15161a, name="tail.plate").move(0, .705, z0 - .004))
	q = label(.226, .057, NAME, name="tail.name")
	q.kind, q.col = GLOSS, lin(0x15161a)
	m.add(q.xf(F, (0, .705, z0 - .0062)))
	for x in (-.095, .095):
		m.add(tube([(x, .74, z0 + .004), (x, .795, z0 + .022)], .007, 8, kind=SATIN, col=DARK, name="tail.stay"), lod=1)
	for sx in (1, -1):
		for k, (x, r_, col) in enumerate(((.375, .042, 0x500404), (.462, .033, 0x500404))):
			c = np.array([sx * x, .800, -1.955])
			h = lathe([(-.018, 0), (-.018, r_ * .7), (-.006, r_ * .98), (.030, r_ * 1.02), (.044, r_ * .8), (.048, 0)][::-1], 26, "z", kind=SATIN, col=0x141518, name="tail.housing")
			m.add(turned(h, (0, 0, .015)).move(*c))
			m.add(cyl(r_ * .86, .010, 24, .004, "z", kind=TAIL if k == 0 else GLOSS, col=col if k == 0 else 0xd87a10, name="tail.light").move(c[0], c[1], c[2] - .019))
			for i in range(8 if k == 0 else 0):
				a = i / 8 * 2 * math.pi
				m.add(cyl(.0065, .006, 8, .002, "z", kind=TAIL, col=0x900808, name="tail.diode", caps=(True, False), bseg=1).move(c[0] + math.cos(a) * r_ * .55, c[1] + math.sin(a) * r_ * .55, c[2] - .025), lod=1)
		m.add(tube([(sx * .30, .800, -1.932), (sx * .47, .800, -1.932)], .010, 8, kind=SATIN, col=DARK, name="tail.stay"))
	m.add(rbox(.110, .030, .022, .008, 2, kind=GLOSS, col=0x0c0c0e, name="tail.rainback").move(0, .560, -2.022))
	for i in range(5):
		m.add(rbox(.016, .018, .006, .003, 1, kind=TAIL, col=0x500404, name="tail.rain").move(-.038 + i * .019, .560, -2.034))
	m.add(tow_loop((-.20, .575, -1.99), (0, -.35, -1), name="tail.tow"))
	m.add(tow_loop((.13, .640, 2.03), (0, -.1, 1), name="small.tow"))


def _engine(m):
	"""An air-cooled flat four behind the axle: the case, four finned barrels, the shroud with its fan, two filters, pipes."""
	A = lambda p, **k: m.add(p, **k)
	# the gearbox round the axle, the case behind it
	st = [(-.98, .050, .050, .485), (-1.04, .085, .085, .485), (-1.15, .105, .115, .485), (-1.32, .115, .125, .485), (-1.38, .165, .165, .500), (-1.41, .165, .165, .500)]
	G = np.array([np.c_[round_poly([(w, y - h), (w, y + h), (-w, y + h), (-w, y - h)], min(w, h) * .55, 5), np.full(24, z)] for z, w, h, y in st])
	A(turned(sheet(G, closed_v=True, angle=40, kind=SATIN, col=0x7b7e84, name="engine.box"), (0, .485, -1.2)))
	for z in (-1.10, -1.18, -1.26, -1.34):
		A(prism(round_poly([(.112, -.122), (.112, .122), (-.112, .122), (-.112, -.122)], .05, 4), .008, .002, kind=SATIN, col=0x85888e, name="engine.rib").move(0, .485, z), lod=1)
	for sx in (1, -1):
		A(turned(lathe([(.095, .085), (.150, .070), (.165, .040), (.175, .040)][::-1], 20, "x", kind=SATIN, col=0x7b7e84, name="engine.box"), (0, 0, 0), (0, 1, 1)).xf(np.diag([sx, 1, 1]), (0, .485, -1.221)))
	A(rbox(.250, .230, .470, .03, 3, kind=SATIN, col=0x85888e, name="engine.case").move(0, .500, -1.640))
	A(prism(round_poly([(-.15, -.10), (.15, -.10), (.12, .07), (-.12, .07)][::1], .03, 4), .44, .01, kind=SATIN, col=0x6b6e74, name="engine.sump").move(0, .370, -1.64))
	for i in range(7):
		A(rbox(.27, .006, .006, .002, 1, kind=SATIN, col=0x55585e, name="engine.fin").move(0, .275 + .006, -1.46 - i * .06), lod=1)
	for sx in (1, -1):
		for z in (-1.515, -1.735):
			# a barrel: a stack of thin fins on a core, square at the head
			for i in range(8):
				w = .078
				A(plate(rrect(.158, .158, .035, 3), .0042, 0, kind=SATIN, col=0x9a9da3 if i > 4 else 0x3b3d42, name="engine.fin").move(sx * (.150 + i * .0165), .505, z), lod=1)
			A(cyl(.060, .150, 14, 0, "x", kind=SATIN, col=0x4a4d52, name="engine.barrel", caps=(False, False)).move(sx * .205, .505, z))
			A(rbox(.135, .150, .150, .02, 1, kind=SATIN, col=0x5b5e64, name="engine.barrel.stand").move(sx * .210, .505, z), lod=4)
		# the head, its cover with a spring clip, plug leads
		A(rbox(.075, .150, .400, .014, 2, kind=SATIN, col=0x9a9da3, name="engine.head").move(sx * .305, .505, -1.625))
		A(rbox(.036, .092, .350, .016, 3, kind=GLOSS, col=0x8cc63f, name="engine.cover").move(sx * .355, .492, -1.625))
		A(tube(spline([(sx * .345, .575, -1.50), (sx * .385, .50, -1.50), (sx * .385, .50, -1.75), (sx * .345, .575, -1.75)], 20), .0035, 6, kind=METAL, col=0xc9ccd2, name="engine.clip"), lod=1)
		for z in (-1.515, -1.735):
			A(tube(spline([(sx * .315, .575, z), (sx * .315, .640, z), (sx * .26, .70, z * .9 - .165), (sx * .14, .77, -1.60)], 14), .0052, 6, kind=MATTE, col=0xb3261e, name="engine.lead"), lod=1)
			A(cyl(.010, .030, 10, .003, "y", kind=MATTE, col=0x0c0c0d, name="engine.plug").move(sx * .315, .590, z), lod=1)
	# the shroud over the barrels: a painted sheet box with the fan's round mouth in front
	z0, z1 = -1.40, -1.57
	o = np.array(round_poly([(.290, .640), (.300, .800), (.225, .985), (.120, 1.030), (-.120, 1.030), (-.225, .985), (-.300, .800), (-.290, .640)], [.02, .08, .09, .08, .08, .09, .08, .02], 6))
	fc, fr = np.array([0, .855]), .150
	A(prism(o, z0 - z1, .014, kind=GLOSS, col=0x1b1c20, seg=2, name="engine.shroud").move(0, 0, (z0 + z1) / 2))
	# the fan: a ring, a dark throat, curved blades, the hub, a guard of wire
	r_ = lathe([(.030, fr + .004), (.036, fr - .004), (.028, fr - .012), (.0, fr - .014)], 40, "z", kind=METAL, col=0xb4b7bd, name="engine.ring")
	A(turned(r_, (0, 0, -.02)).move(fc[0], fc[1], z0))
	A(cyl(fr - .012, .003, 32, 0, "z", kind=MATTE, col=BLACK, name="engine.dark").move(fc[0], fc[1], z0 + .001))
	for i in range(14):
		a = i / 14 * 2 * math.pi
		P = []
		for t in np.linspace(0, 1, 4):
			q, b = .048 + (fr - .066) * t, a + .35 * t
			P.append([fc[0] + q * math.cos(b), fc[1] + q * math.sin(b), z0 + .006])
		P = np.array(P)
		n = np.stack([-np.sin(np.linspace(a, a + .35, 4)), np.cos(np.linspace(a, a + .35, 4)), np.zeros(4)], 1)
		A(strip(P - n * .012, P + n * .012 + [0, 0, .014], .0025, kind=METAL, col=0x8d9096, name="engine.blade"), lod=1)
	A(turned(lathe([(.030, 0), (.029, .020), (.024, .036), (.012, .046), (.0, .048)], 24, "z", kind=METAL, col=0x9a9da3, name="engine.hub"), (0, 0, 0)).move(fc[0], fc[1], z0))
	for q in (.055, .095, .130):
		A(tube([(fc[0] + q * math.cos(a), fc[1] + q * math.sin(a), z0 + .040) for a in np.arange(32) / 32 * 2 * math.pi], .0022, 5, closed=True, kind=METAL, col=0xc9ccd2, name="engine.guard"), lod=1)
	for i in range(6):
		a = i / 6 * 2 * math.pi + .3
		A(tube([(fc[0] + .02 * math.cos(a), fc[1] + .02 * math.sin(a), z0 + .042), (fc[0] + (fr - .004) * math.cos(a), fc[1] + (fr - .004) * math.sin(a), z0 + .034)], .0024, 5, kind=METAL, col=0xc9ccd2, name="engine.guard"), lod=1)
	# behind it: the alternator with its belt down to the crank's wheel
	A(cyl(.062, .13, 24, .008, "z", kind=SATIN, col=0x9a9da3, name="engine.alternator").move(0, .760, -1.640))
	pul = lambda r, y, z: A(turned(lathe([(.012, r * .3), (.014, r * .8), (.014, r), (.004, r * .93), (-.006, r), (-.010, r * .8), (-.010, 0)][::1], 28, "z", kind=METAL, col=0x8d9096, name="engine.pulley"), (0, 0, 0)).xf(np.diag([1.0, 1, -1]), (0, y, z)))
	pul(.052, .760, -1.895)
	pul(.082, .500, -1.895)
	A(cyl(.014, .20, 12, 0, "z", kind=METAL, col=0x8d9096, name="engine.pulley").move(0, .760, -1.80))
	b = [(.050 * math.cos(a), .760 + .050 * math.sin(a), -1.898) for a in np.linspace(-.1, math.pi + .1, 12)] + [(-.080 * math.cos(a), .500 - .080 * math.sin(a), -1.898) for a in np.linspace(-.1, math.pi + .1, 14)]
	A(tube(b, .0065, 6, closed=True, kind=MATTE, col=0x0c0c0d, name="engine.belt"))
	for sx in (1, -1):
		# a carburettor a side with its filter, on its manifold
		c = np.array([sx * .305, .0, -1.625])
		A(tube(spline([(sx * .305, .575, -1.625), (sx * .325, .66, -1.625), (sx * .345, .72, -1.625)], 8), .024, 12, kind=SATIN, col=0x9a9da3, name="engine.manifold"))
		A(rbox(.070, .080, .110, .010, 2, kind=METAL, col=0x9a9da3, name="engine.carb").move(sx * .348, .745, -1.625))
		A(cyl(.012, .12, 10, .003, "z", kind=METAL, col=0xd0a94a, name="engine.carb").move(sx * .395, .750, -1.625), lod=1)
		n = 36
		a = np.arange(n) / n * 2 * math.pi
		rr = .066 + .0045 * np.where(np.arange(n) % 2 == 0, 1, -1)
		G = np.array([np.c_[rr * np.cos(a), np.full(n, y), rr * np.sin(a)] for y in (0, .10)])
		A(turned(sheet(G, closed_v=True, angle=20, kind=FABRIC, col=0xb3261e, name="engine.filter"), (0, .05, 0), (1, 0, 1)).move(sx * .350, .795, -1.625))
		for y, h in ((.790, .016), (.900, .020)):
			A(cyl(.075, h, 28, .005, "y", kind=METAL, col=0xc4c8ce, name="engine.filtercap").move(sx * .350, y, -1.625))
		# the pipes: one from each barrel, together into a cone that turns up behind
		for z in (-1.515, -1.735):
			p = spline([(sx * .305, .440, z), (sx * .315, .375, z), (sx * .335, .345, z - .06), (sx * .355, .345, -1.845), (sx * .345, .385, -1.930)], 22)
			pipe(m, p, .0205)
		p = spline([(sx * .345, .380, -1.925), (sx * .318, .450, -1.950), (sx * .270, .570, -1.950), (sx * .218, .755, -1.988), (sx * .206, .835, -2.028)], 22)
		pipe(m, p, .028)
		# the megaphone: a cone, thin-walled, dark inside
		a, d = np.array([sx * .206, .835, -2.028]), norm(np.array([-sx * .012, .052, -.040]))
		F = frame(d)
		o = turned(lathe([(.062, .0405), (.064, .0425), (.062, .0445), (.0, .0290), (-.014, .0285)][::-1], 30, "z", kind=METAL, col=0xa39a8f, name="exhaust.tip"), (0, 0, 0), (1, 1, 0))
		q = turned(lathe([(.062, .0405), (.0, .0260), (-.03, .0260)], 30, "z", kind=METAL, col=0x35302c, name="exhaust.tip"), (0, 0, 0), (1, 1, 0), True)
		m.add([o.xf(F, a), q.xf(F, a)])
		m.add(cyl(.026, .003, 16, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").xf(F, a - d * .012))


def pipe(m, p, r, col=0xa39a8f, name="exhaust.pipe"):
	q = tube(p, r, 14, kind=METAL, col=col, name=name)
	k = np.clip((q.P[:, 1] - .36) / .10, 0, 1)[:, None]
	q.C = (lin(col) * k + lin(0x6b5a6b) * (1 - k)) # (blued by the heat near the heads)
	m.add(q)


def _tank(m):
	"""A spun tank across the frame behind the seat, in two straps, with its cap; the spare can on the right flank."""
	c = np.array([0, 1.010, -.940])
	o = [(.300, 0), (.297, .060), (.285, .105), (.262, .132), (.235, .140), (0, .140)]
	o = o + [(-x, r) for x, r in o[:-1][::-1]]
	m.add(turned(lathe(o, 40, "x", kind=BRUSHED, col=0xb9bdc4, angle=50, name="tank.shell"), (0, 0, 0)).move(*c))
	for x in (-.17, .17):
		m.add(cyl(.1435, .026, 40, .002, "x", kind=SATIN, col=DARK, name="tank.strap", caps=(False, False), bseg=1).move(c[0] + x, c[1], c[2]))
		m.add(tube([(x, .875, -.945), (x, .868, -.945)], .02, 8, kind=SATIN, col=DARK, name="tank.foot"))
	for z in (-.86, -1.02):
		bar(m, [(.470, .880, z), (-.470, .880, z)], db.R3 + .001, .02)
	m.add(filler(c + [.10, .138, 0], np.array([0, 1.0, 0]), .040, name="tank.cap"))
	m.add(tube(spline([c + [-.22, .135, 0], c + [-.22, .175, -.02], c + [-.20, .185, -.08], c + [-.20, .02, -.165]], 12), .006, 6, kind=MATTE, col=0x141416, name="tank.vent"), lod=1)
	# the can: a pressed steel box with a cross on its sides, three handles, a spout
	k = np.array([-.628, .570, -.435])
	m.add(rbox(.135, .400, .300, .028, 3, kind=GLOSS, col=0xb3261e, name="can.body").move(*k))
	for sx in (1, -1):
		for a, b in (((-.105, -.155), (.105, .125)), ((-.105, .125), (.105, -.155))):
			P = np.array([k + [sx * .0675, a[1] + (b[1] - a[1]) * t, a[0] + (b[0] - a[0]) * t] for t in np.linspace(0, 1, 5)])
			m.add(tube(P, .008, 6, kind=GLOSS, col=0xb3261e, name="can.press"), lod=1)
	for x in (-.040, 0, .040):
		m.add(tube(db.round_path([k + [x, .195, .085], k + [x, .240, .080], k + [x, .240, -.050], k + [x, .195, -.055]], .02), .0085, 8, kind=GLOSS, col=0xb3261e, name="can.handle"))
	m.add(cyl(.026, .040, 16, .004, "y", kind=METAL, col=0x9a9da3, name="can.cap").move(k[0], k[1] + .212, k[2] - .105))
	# its rack: a tray, two posts, a strap
	m.add(rbox(.170, .010, .330, .003, 1, kind=SATIN, col=DARK, name="can.rack").move(k[0], k[1] - .206, k[2]))
	for z in (-.12, .12):
		m.add(tube([(-.488, k[1] - .206, k[2] + z), (k[0] - .07, k[1] - .206, k[2] + z)], .010, 8, kind=SATIN, col=DARK, name="can.rack"))
		m.add(tube([(-.548, k[1] + .12, k[2] + z), (-.560, k[1] + .12, k[2] + z)], .012, 8, kind=SATIN, col=DARK, name="can.rack"))
	for dy in (.105,):
		w = round_poly([(.0735, -.156), (.0735, .156), (-.0735, .156), (-.0735, -.156)], .028, 4)
		P = np.array([(k[0] + a, k[1] + dy, k[2] + b) for a, b in w])
		P = np.concatenate([P, P[:1]])
		m.add(strip(P - [0, .016, 0], P + [0, .016, 0], .003, kind=FABRIC, col=0x141416, name="can.strap"))
	m.add(rbox(.012, .036, .050, .003, 1, kind=METAL, col=0x9a9da3, name="can.buckle").move(k[0] - .078, k[1] + .105, k[2] + .04), lod=1)


def lamp(m, p, d, r, name="lamp"):
	"""A round lamp in its own bowl, open to the back on a bracket."""
	F = frame(d)
	b = lathe([(-r * 1.15, 0), (-r * 1.10, r * .40), (-r * .80, r * .85), (-r * .30, r * 1.12), (r * .16, r * 1.20)], 28, "z", kind=SATIN, col=0x141518, name=name + ".bowl")
	m.add(turned(b, (0, 0, 0)).xf(F, p))
	m.add(projector(p, d, r, name=name + ".unit"))
	l = lathe([(r * .26, 0), (r * .24, r * .5), (r * .16, r * .95), (r * .10, r * 1.06)], 24, "z", kind=LENS, col=0xffffff, angle=80, name=name + ".lens")
	m.add(turned(l, (0, 0, -r)).xf(F, p))


def _lamps(m):
	for sx in (1, -1):
		p = np.array([sx * .305, .655, 1.625])
		lamp(m, p, norm(np.array([sx * .04, -.03, 1.0])), .068)
		m.add(tube([(sx * .225, .665, 1.585), p + [0, 0, -.055]], .011, 8, kind=SATIN, col=DARK, name="lamp.stay"))
		m.add(tube([p + [0, -.075, -.02], (p + [-sx * .055, -.13, -.055])], .009, 8, kind=SATIN, col=DARK, name="lamp.stay"))
		m.add(cyl(.021, .016, 16, .005, "z", kind=GLOSS, col=0xd87a10, name="lamp.turn").move(sx * .405, .635, 1.600))
		m.add(tube([p + [sx * .06, -.01, -.03], (sx * .405, .635, 1.592)], .008, 8, kind=SATIN, col=DARK, name="lamp.stay"))
	# the light bar on the roof: six lamps in a tray
	y, z = 1.638, .070
	m.add(rbox(.780, .012, .060, .004, 1, kind=SATIN, col=DARK, name="lamp.tray").move(0, y - .058, z - .035))
	for i in range(6):
		x = -.325 + i * .130
		lamp(m, np.array([x, y, z]), norm(np.array([x * .10, -.05, 1.0])), .043, "lamp")
		m.add(rbox(.018, .030, .030, .004, 1, kind=SATIN, col=DARK, name="lamp.foot").move(x, y - .048, z - .030), lod=1)
	for sx in (1, -1):
		m.add(tube([(sx * .345, y - .058, z - .035), (sx * .372, 1.548, .035)], .011, 8, kind=SATIN, col=DARK, name="lamp.stay"))


def _small(m, s):
	# mirrors on the pillars
	for sx in (1, -1):
		a = np.array([sx * .432, 1.150, .403])
		c = np.array([sx * .575, 1.165, .420])
		m.add(tube(spline([a, (a + c) / 2 + [0, .006, .008], c + [-sx * .03, 0, .010]], 8), .0085, 8, kind=SATIN, col=DARK, name="mirror.arm"))
		m.add(cyl(.030, .040, 18, .004, "x", kind=SATIN, col=DARK, name="mirror.clamp").xf(rot("x", -.42), a), lod=1)
		R = rot("y", sx * .20) @ rot("x", -.03)
		m.add(prism(rrect(.150, .100, .035, 6), .026, .010, seg=2, kind=GLOSS, col=0x17181b, name="mirror.shell").xf(R, c))
		m.add(prism(rrect(.136, .086, .029, 6), .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").xf(R, c + R @ np.array([0, 0, -.0135])))
	# the whip with its flag, on the left of the main hoop
	b = np.array([.508, 1.22, -.735])
	m.add(cyl(.016, .060, 14, .004, "y", kind=METAL, col=STEEL, name="small.whip").move(*b))
	m.add(tube([b + [-.03, -.01, .045], b], .010, 8, kind=SATIN, col=DARK, name="small.whip"))
	p = spline([b, b + [.0, .45, -.03], b + [.0, .90, -.15]], 14)
	m.add(tube(p, np.linspace(.0042, .0020, 14), 6, kind=GLOSS, col=0xe8e8e8, name="small.whip"))
	f, g = p[-1], p[-4]
	n = 7
	t = np.linspace(0, 1, n)
	wave = np.stack([.020 * np.sin(t * 7), np.zeros(n), np.zeros(n)], 1)
	hi = f + (np.array([0, -.075, -.30]) + 0) * t[:, None] + wave
	lo = g + (f + np.array([0, -.075, -.30]) - g) * t[:, None] * .985 + wave
	m.add(strip(hi, lo - [0, .002, 0], .0016, kind=FABRIC, col=0xf0641e, name="small.flag"))

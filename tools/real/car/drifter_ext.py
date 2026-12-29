"""drifter_ext.py: the outside of the Drifter: panels and glass, the face with its swept lamps, the lamp pod on the bonnet, the
tail with its diffuser, the two-storey wing, the underside, the small things."""
import math
import numpy as np
from lib import *
import surf
import cabin
import atlas
import rally
from rally import half, path_round, sweep_band, densify, round_lamp
from cockpit import label
from pieces import *
import drifter_body as qb
from drifter_body import SI, SC, WA, SH, BE, RC, CE
from quadra_ext import SKIN, RUBBER, _lie, _fp, _under_patch, _pin

COAL = 0x121316
# (the atlas' free region; drifter.py draws it)
PLATE = atlas.reg(1780, 458, 2040, 514)
NAME = atlas.reg(1780, 518, 2040, 574)
TRIP = atlas.reg(1780, 578, 2040, 634)


def exterior(m, s, c):
	_skins(m, s, c)
	_nose(m, s)
	_pod(m, s)
	_tail(m, s)
	_glass(m, s, c)
	_sides(m, s, c)
	_wing(m, s)
	_under(m, s)
	_small(m, s)


def _out(p, d):
	"""The part turned so that it faces d."""
	if (p.N @ np.asarray(d, float)).mean() < 0:
		p.flip()
	return p


def _skins(m, s, c):
	m.add(surf.trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", flange=.018, **SKIN))
	rally.gap_strips(m, s, c.gaps)
	for f in qb.flares(s):
		for sx in (1, -1):
			m.add(f.part(sx))
	# the panel before the windscreen: black, slotted
	m.add(surf.trim(s, only=c.cowl, inset=.002, offset=-.004, r=.001, flange=.006, tol=.002, hmin=.02, hmax=.09, kind=SATIN, col=0x0e0f11, name="cowl.panel"))
	for sx in (1, -1):
		for i in range(8):
			x = sx * (.09 + i * .066)
			z = .098 * (1 - (abs(x) / .70) ** 2) + .866
			p = s.top([(x, z)])
			P, N = s.ev(p)[0], s.nor(p)[0]
			m.add(rbox(.046, .0016, .018, .0007, 1, kind=MATTE, col=0x020203, name="cowl.slot").xf(_lie(N), P - N * .0036), lod=1)
	for i, sx in enumerate((1, -1)): # the bonnet's vents: blades over the dark
		_under_patch(m, s, c.vents[i], .055, "shell.vent")
		m.add(louvres(s, sx, .124, .440, 1.235, 1.470, 5, lift=.002, depth=.030, name="body.louvre", kind=SATIN, col=COAL))


def _nose(m, s):
	b = qb.nose_skin()
	face = lambda x, y: _fp(b, x, y)
	F = lambda o, r: b.front(densify(round_poly(o, r, 5), .018))
	lamp = qb.lamps(b)
	slot = F([(-.352, .700), (-.330, .640), (.330, .640), (.352, .700)], .012)
	mouth = F([(-.405, .262), (.405, .262), (.462, .505), (-.462, .505)], .026)
	duct = [F([(sx * .565, .285), (sx * .715, .310), (sx * .735, .480), (sx * .545, .505)], .020) for sx in (1, -1)]
	m.add(surf.trim(b, holes=lamp + [slot, mouth] + duct, kind=PAINT, name="body.nose", flange=.020, **SKIN))
	# ---- the lamps: a dark housing, two lights behind each other, a bright blade along the foot, amber in the corner
	for i, sx in enumerate((1, -1)):
		m.add(bucket(b, lamp[i], .085, back=(-sx * .22, -.02, -1.0), cone=.86, kind=SATIN, col=0x0b0c0e, name="nose.housing"))
		for x, y, r in ((.505, .678, .021), (.590, .672, .025), (.680, .668, .025)):
			p, n = face(sx * x, y)
			d = norm(np.array([sx * (x - .45) * .5, 0, 1.0]))
			for q in projector(p - d * (.030 + (x - .5) * .05), d, r, name="nose.unit"):
				m.add(q)
		for ys, zs, k, col, nm in (([(.410, .679), (.560, .6405), (.722, .6325)], [(1.972, .640)], HEAD, 0xffffff, "nose.blade"), ([(.560, .7065), (.722, .7025)], [(1.965, .698), (1.935, .686)], GLOSS, 0xd9660a, "nose.indicator")):
			uv = np.concatenate([b.front([(sx * x, y) for x, y in ys]), b.side(zs, sx)])
			t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(uv, axis=0), axis=1))]
			q = np.linspace(0, t[-1], 14)
			uv = np.stack([np.interp(q, t, uv[:, 0]), np.interp(q, t, uv[:, 1])], 1)
			m.add(tube(b.ev(uv) - b.nor(uv) * .013, .0048 if k == HEAD else .0042, 6, kind=k, col=col, name=nm))
		m.add(lens(b, lamp[i], name="nose.lens"))
	# ---- the slot between them, the mouth: black boxes, mesh, bars
	m.add(bucket(b, slot, .06, back=(0, 0, -1.0), cone=.95, kind=MATTE, col=0x060607, name="nose.box"))
	for y in (.656, .684):
		x = np.linspace(-.352, .352, 11)
		m.add(tube(np.array([face(k, y)[0] for k in x]) + [0, 0, -.016], .0045, 6, kind=SATIN, col=COAL, name="nose.slat", up=(0, 1, 0)))
	x = np.linspace(-.330, .330, 11)
	m.add(tube(np.array([face(k, .7065)[0] for k in x]) + [0, 0, .001], .0036, 6, kind=ACCENT, name="nose.line"))
	m.add(bucket(b, mouth, .15, back=(0, .02, -1.0), cone=.94, kind=MATTE, col=0x060607, name="dam.duct"))
	zc = face(0, .39)[0][2]
	m.add(mesh_panel(np.array([(-.42, .255), (.42, .255), (.48, .515), (-.48, .515)]), zc - .085, .022, kind=GRILLE, col=0x3a3c40, name="dam.mesh"))
	m.add(rbox(.72, .20, .03, .004, 1, kind=BRUSHED, col=0x7d8086, name="dam.core").move(0, .385, zc - .125)) # (the intercooler)
	for y in (.330, .420):
		w = np.interp(y, [.262, .505], [.402, .458])
		x = np.linspace(-w, w, 11)
		P = np.array([face(k, y)[0] for k in x])
		sec = np.array([(-.004, .002), (.004, .004), (.0065, -.010), (.004, -.030), (-.004, -.030)])
		G = np.stack([P + [0, a, e - .006] for a, e in sec], 0)
		q = sheet(G, closed_u=True, angle=40, kind=SATIN, col=COAL, name="dam.bar")
		if ((q.P - np.array([0, y, 0]) - np.interp(q.P[:, 0], x, P[:, 2])[:, None] * [0, 0, 1] + [0, 0, .018]) * q.N * [0, 1, 1]).sum() < 0:
			q.flip()
		m.add(q)
	for i, sx in enumerate((1, -1)): # side ducts: three blades each
		m.add(bucket(b, duct[i], .09, back=(-sx * .15, .02, -1.0), cone=.85, kind=MATTE, col=0x060607, name="dam.duct"))
		for y in (.345, .400, .455):
			x = np.linspace(.553, .728, 6) * sx
			P = np.array([face(k, y)[0] for k in x])
			G = np.stack([P + [0, a, e - .008] for a, e in ((-.003, 0), (.003, .001), (.004, -.030), (-.002, -.030))], 0)
			q = sheet(G, closed_u=True, angle=40, kind=SATIN, col=COAL, name="dam.blade")
			if ((q.P - P.mean(0)) * q.N * [0, 1, 0]).sum() < 0:
				q.flip()
			m.add(q)
		m.add(tow_loop((sx * .500, .245, face(sx * .50, .245)[0][2] - .012), (0, -.25, 1), w=.045, l=.062, name="dam.tow"))
	# a splitter under it, an orange line over that
	path = qb.NOSE[2:-2]
	m.add(sweep_band(path, [(-.05, .176), (.050, .176), (.060, .181), (.060, .186), (.050, .191), (-.03, .194)], kind=SATIN, col=0x0f1012, name="dam.lip"))
	m.add(sweep_band(path, [(.004, .198), (.026, .199), (.032, .206), (.034, .216), (.026, .222), (.010, .222)], kind=ACCENT, name="dam.line"))
	for sx in (1, -1): # its struts
		p = face(sx * .28, .235)[0]
		m.add(tube([p + [0, .0, .004], (p[0], .190, p[2] + .032)], .004, 6, kind=METAL, col=0x9a9da3, name="dam.strut"), lod=1)
	p, n = face(0, .575)
	T = frame(n)
	m.add(rbox(.27, .062, .006, .002, 1, kind=SATIN, col=0xe9e9e4, name="nose.plateback").xf(T, p + n * .004))
	m.add(label(.26, .056, PLATE, name="nose.plate").xf(T, p + n * .0076))


def _pod(m, s):
	"""The lamp pod on the bonnet's front: a painted cowl with a black face and four round lamps."""
	top = lambda x, z: s.ev(s.top([(x, z)]))[0, 1]
	X = np.concatenate([np.linspace(-.585, -.520, 5), np.linspace(-.40, .40, 9), np.linspace(.520, .585, 5)])
	rows, rim = [], []
	for x in X:
		e = math.sqrt(max(0.0, 1 - (max(0, abs(x) - .520) / .068) ** 2))
		z = 1.985 - .11 * x * x
		y0 = top(x, 1.93) - .012 - .5 * max(0, .82 - top(x, 1.93)) * 0
		h = .166 * (.35 + .65 * e)
		p = [(z, y0), (z + .004, y0 + h * .55), (z, y0 + h - .010), (z - .010, y0 + h - .002), (z - .030, y0 + h), (z - .085, y0 + h * .93), (z - .150, y0 + h * .70), (z - .215, top(x, z - .215) + .018 * e), (z - .265, top(x, z - .265) - .010)]
		rows.append([(x, y, q) for q, y in p])
	G = np.array(rows)
	q = sheet(G[:, 2:], angle=45, kind=PAINT, name="pod.cowl")
	_out(q, (0, 1, .1))
	m.add(q)
	m.add(_out(sheet(G[:, :3], angle=50, kind=SATIN, col=0x0b0c0e, name="pod.face"), (0, 0, 1)))
	for k, sx in ((0, -1), (-1, 1)): # its ends
		o = G[k][:, [2, 1]]
		v, f = tri2d(o if np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1]) > 0 else o[::-1])
		m.add(_out(Part(np.c_[np.full(len(v), G[k][0, 0]), v[:, 1], v[:, 0]], f, angle=40, kind=PAINT, name="pod.cowl"), (sx, 0, 0)))
	for x in (.150, .438):
		for sx in (1, -1):
			d = norm(np.array([sx * (.02 if x < .3 else .10), .0, 1.0]))
			round_lamp(m, (sx * x, top(x, 1.95) + .078, 2.024 - .11 * x * x), d, .078, .075, name="pod.lamp")
	for sx in (1, -1): # its catches
		p = np.array([sx * .294, 0, 1.955])
		p[1] = top(p[0], 1.93) + .150
		m.add(rbox(.026, .006, .050, .002, 1, kind=METAL, col=0x9a9da3, name="pod.latch").move(*p), lod=1)


def _tail(m, s):
	b = qb.tail_skin()
	at = lambda x, y: _fp(b, x, y, True)
	F = lambda o, r: b.front(densify(round_poly(o, r, 5), .018), back=True)
	lamp = qb.tail_lamps(b)
	panel = F([(-.432, .860), (.432, .860), (.427, .925), (-.427, .925)], .008)
	vent = [F([(sx * .640, .385), (sx * .748, .395), (sx * .752, .560), (sx * .660, .560)], .014) for sx in (1, -1)]
	cut = b.front(densify(round_poly([(-.585, .20), (-.520, .400), (.520, .400), (.585, .20)], [0, .045, .045, 0], 6), .018, False), back=True)
	# (the opening for the diffuser runs down over the edge)
	e = lambda q: (q[0] + (.10 if q[0] > b.U / 2 else -.10), q[1])
	lo = b.front([(x, .262) for x in (-.568, .568)], back=True)
	inner = [q for q in cut if True]
	hole = (np.concatenate([[lo[0]], [q for q in cut if b.ev(q[None])[0, 1] > .262], [lo[1]]]), [e(lo[1]), e(lo[0])])
	# the tailgate's gap: from the glass down beside the lamps, across under the plate
	gaps = []
	for sx in (1, -1):
		q = b.front([(sx * .628, y) for y in np.linspace(1.030, .945, 9)], back=True)
		q = np.concatenate([[[q[0, 0] + (.05 if q[0, 0] > b.U / 2 else -.05), q[0, 1]]], q])
		gaps.append((q, .003, False))
	lines = [b.front([(sx * x, y) for x, y in zip(np.linspace(.628, .615, 7), np.linspace(.808, .690, 7))], back=True) for sx in (1, -1)]
	across = b.front([(x, .690) for x in np.linspace(.615, -.615, 40)], back=True)
	gaps.append((rally.joint([lines[0], across, lines[1][::-1]], .04), .003, False))
	m.add(surf.trim(b, holes=lamp + [panel, hole] + vent, gaps=gaps, kind=PAINT, name="body.tail", flange=.018, **SKIN))
	rally.gap_strips(m, b, gaps)
	# ---- lamps: a dark red glass round the corner, two bright bars in it, amber and white blocks
	for i, sx in enumerate((1, -1)):
		m.add(surf.trim(b, only=lamp[i], inset=.0025, offset=-.001, r=.003, flange=.010, tol=.0006, hmin=.014, hmax=.05, kind=GLOSS, col=0x3a0305, name="tail.glass"))
		for ys, zs, k, col, w in (([(.462, .914), (.560, .9235), (.700, .9165)], [(-1.962, .913), (-1.900, .903)], TAIL, 0x500404, .0060), ([(.470, .8745), (.560, .8345), (.700, .8225)], [(-1.962, .8265), (-1.912, .8560)], TAIL, 0x500404, .0060), ([(.520, .879), (.600, .876)], [], GLOSS, 0xe6e4de, .0125), ([(.632, .874), (.716, .870)], [], GLOSS, 0xd9660a, .0125)):
			uv = b.front([(sx * x, y) for x, y in ys], back=True)
			if zs:
				uv = np.concatenate([uv, b.side(zs, sx)])
			t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(uv, axis=0), axis=1))]
			q = np.linspace(0, t[-1], 14 if zs else 5)
			uv = np.stack([np.interp(q, t, uv[:, 0]), np.interp(q, t, uv[:, 1])], 1)
			P, N = b.ev(uv), b.nor(uv)
			up = norm(np.cross(np.gradient(P, axis=0), N))
			G = np.stack([P + up * a * w + N * h for a, h in ((-1, -.002), (-.9, .0012), (.9, .0012), (1, -.002))], 0)
			q = sheet(G, angle=30, kind=k, col=col, name="tail.lamp")
			m.add(_out(q, N.mean(0)))
	# the black panel between them with the car's name
	m.add(surf.trim(b, only=panel, inset=.002, offset=-.002, r=.002, flange=.008, tol=.001, hmin=.02, hmax=.09, kind=GLOSS, col=0x0c0d0f, name="tail.middle"))
	p, n = at(0, .893)
	m.add(label(.230, .050, NAME, name="tail.name").xf(frame(n), p + n * .0004))
	# the plate's dish, its lamps; the tailgate's grip
	p, n = at(0, .775)
	T = frame(n)
	m.add(rbox(.30, .078, .006, .002, 1, kind=SATIN, col=0x0f1012, name="tail.plateback").xf(T, p + n * .001))
	m.add(label(.26, .056, PLATE, name="tail.plate").xf(T, p + n * .0048))
	m.add(rbox(.16, .012, .020, .004, 1, kind=SATIN, col=0x0b0c0e, name="tail.platelamp").xf(T, p + n * .006 + [0, .046, 0]))
	# the side outlets: blades in the dark
	for i, sx in enumerate((1, -1)):
		m.add(bucket(b, vent[i], .06, back=(-sx * .1, .02, 1.0), cone=.9, kind=MATTE, col=0x060607, name="tail.box"))
		for y in (.420, .460, .500, .538):
			x = np.linspace(.655, .746, 4) * sx
			P = np.array([at(k, y)[0] for k in x])
			G = np.stack([P + [0, a, e] for a, e in ((-.002, .003), (.003, .002), (.010, .022), (.005, .024))], 0)
			q = sheet(G, closed_u=True, angle=40, kind=SATIN, col=COAL, name="tail.slat")
			if ((q.P - P.mean(0) - [0, .004, .012]) * q.N * [0, 1, 0]).sum() < 0:
				q.flip()
			m.add(q)
	# ---- the diffuser: a black tray rising to the tail, fins, the rain light, the exhaust's mouth
	xs = np.linspace(-.575, .575, 13)
	zr = np.array([at(x, .395)[0][2] for x in xs])
	rows = [np.c_[xs, np.full(13, .404), zr + .010], np.c_[xs, np.full(13, .392), zr + .006], np.c_[xs, np.full(13, .340), zr + .060], np.c_[xs, np.full(13, .262), zr + .180], np.c_[xs, np.full(13, .215), zr + .34]]
	q = sheet(np.stack(rows, 0), angle=40, kind=SATIN, col=0x101113, name="tail.tray")
	m.add(_out(q, (0, -.4, -1)))
	for x in (-.215, -.072, .072, .215):
		z = np.interp(x, xs, zr)
		o = round_poly([(z - .006, .385), (z + .02, .222), (z + .30, .190), (z + .34, .214), (z + .180, .262), (z + .060, .345)], .004, 2)
		m.add(plate(o, .007, .002, 1, kind=CARBON, col=CF, name="tail.fin").move(x))
	for sx in (1, -1):
		o = round_poly([(zr[6] + .02, .398), (zr[6] + .035, .222), (zr[6] + .30, .195), (zr[6] + .34, .215)], .004, 2)
		m.add(plate(o, .010, .003, 1, kind=SATIN, col=0x101113, name="tail.fin").move(sx * .560))
	z = zr[6]
	m.add(prism(rrect(.090, .062, .010, 3), .018, .004, seg=1, bottom=False, kind=TAIL, col=0x500404, name="tail.rain").rot("y", math.pi).move(0, .322, z + .010))
	m.add(prism(rrect(.106, .078, .012, 3), .040, .003, seg=1, kind=SATIN, col=0x0b0c0e, name="tail.rainbox").move(0, .322, z + .030))
	# the exhaust: one wide oval end, burnt
	x, y, z = -.390, .306, zr[0] - .062
	k = ellipse(.064, .046, 34)
	def pipe(f, zs, col, flip):
		G = np.stack([np.c_[k * g, np.full(len(k), a)] for g, a in zip(f, zs)], 0)
		q = sheet(G, closed_v=True, angle=50, kind=METAL, col=col, name="exhaust.pipe")
		rad = (q.N * q.P * [1, 1, 0]).sum(1).mean()
		if (rad < 0) != flip:
			q.flip()
		C = np.tile(q.col, (len(q.P), 1))
		h = np.clip((.09 - q.P[:, 2]) / .14, 0, 1)[:, None]
		q.C = C * (1 - h * .6) + h * .6 * lin(0x57463f)
		return q.move(x, y, z)
	m.add(pipe([.93, .97, 1, 1, .92, .80], [.004, -.001, .004, .16, .24, .34], 0x9b938a, False))
	m.add(pipe([.93, .90, .88], [.004, .03, .24], 0x2a2623, True))
	m.add(prism(k * .90, .003, 0, bottom=False, kind=MATTE, col=BLACK, name="exhaust.dark").rot("y", math.pi).move(x, y, z + .22))
	m.add(tow_loop((.420, .300, zr[3] + .035), (0, -.10, -1), name="tail.tow"))


def _glass(m, s, c):
	for uv, nm in ((c.screen, "window.screen"), (c.rear, "window.rear")):
		cabin.window(m, s, uv, band=.034, name=nm)
	for uv in c.sides:
		cabin.window(m, s, uv, band=.018, name="window.side")
	cabin.wiper(m, s, (.10, .945), (.52, .735), blade=.52)
	cabin.wiper(m, s, (-.52, .870), (-.06, .800), blade=.50)
	cabin.wiper(m, s, (0, -1.900), (-.30, -1.800), blade=.30)
	for sx in (1, -1):
		uv = surf.tidy(s, s.line(RC, .230, -1.58, sx, 80, dv=.034), .0008, .09, closed=False) # black joints along the roof
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .0006, .0052, 6, kind=SATIN, col=0x121316, name="trim.gutter", flat=.6))
		uv = surf.tidy(s, s.line(BE, .640, -1.29, sx, 60, dv=.008), .0004, .05, closed=False) # rubber under the side windows
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .0045, .0060, 6, kind=MATTE, col=RUBBER, name="trim.belt"))
	for i in range(7): # the heated rear window's wires
		k = i / 6
		x = .43 + .07 * k
		uv = s.top([(a * x, -1.690 - .165 * k - .050 * (1 - (a * x / .56) ** 2)) for a in np.linspace(-1, 1, 9)])
		m.add(tube(s.ev(uv) - s.nor(uv) * .0045, .0008, 3, kind=MATTE, col=0x3a1d12, name="window.wire"), lod=1)
	# a sun strip across the windscreen's top
	o = s.top(densify([(x, .176 + qb.SCREEN_BOW(x)) for x in np.linspace(-.528, .528, 25)] + [(x, .222 + qb.SCREEN_BOW(x)) for x in np.linspace(.535, -.535, 25)], .03))
	for p in surf.trim(s, only=o, offset=-.0012, flange=None, tol=.001, hmin=.02, hmax=.09, kind=ACCENT, name="window.strip"):
		m.add(p)
		q = p.copy().flip()
		q.P = q.P - s.nor(o[:1]) * .004
		m.add(q.set(kind=MATTE, col=0x0a0a0b))


def _film(m, s, c, sx, poly, kind, col=None, lift=.0006, name="trim.stripe"):
	uv = s.side(densify(np.array(poly, float), .03), sx)
	kw = dict(kind=kind, name=name)
	if col is not None:
		kw["col"] = col
	for p in surf.trim(s, only=uv, gaps=c.gaps, offset=lift, flange=None, tol=.0012, hmin=.012, hmax=.12, edge_hmax=.12, r=.0014, **kw):
		m.add(p)


def _sides(m, s, c):
	for sx in (1, -1):
		# slashes across the door, rising to the tail
		_film(m, s, c, sx, [(.640, .315), (.360, .315), (-.560, .860), (-.660, .860), (-.660, .825)], ACCENT)
		_film(m, s, c, sx, [(.325, .315), (.255, .315), (-.560, .798), (-.560, .839)], GLOSS, 0xf4f4f2)
		# the sill: a black skirt with a fin
		P = np.array([[.852, .205, z] for z in np.linspace(.735, -.665, 9)])
		sec = [(-.05, -.012), (.022, -.012), (.045, -.006), (.048, .004), (.030, .012), (.018, .030), (.012, .062), (-.02, .070)]
		G = np.stack([P + [a, h, 0] for a, h in sec], 0) * [sx, 1, 1]
		q = sheet(G, angle=40, kind=SATIN, col=0x101113, name="trim.skirt")
		m.add(_out(q, (sx, 0, 0)))
		# the door's handle in its dish, the lock
		uv = s.side([(-.395, .872)], sx)
		P, N = s.ev(uv)[0], s.nor(uv)[0]
		F = frame(N)
		m.add(prism(rrect(.176, .034, .016, 5), .004, .0015, seg=1, bottom=False, kind=SATIN, col=0x0b0c0e, name="small.handle").xf(F, P + N * .001))
		m.add(rbox(.150, .015, .014, .006, 2, kind=SATIN, col=0x1b1c1f, name="small.handle").xf(F, P + N * .010))
		_mirror(m, s, sx)
		_flare_vent(m, s, sx)


def _flare_vent(m, s, sx):
	"""Slots in the front flares' rear face, an inlet in the rear ones' front face."""
	for i in range(4):
		y = .400 + i * .062
		z = np.interp(y, [.205, .560, .812], [.725, .800, .985]) - .003
		n = norm(np.array([0, .20 if y < .56 else .5, -1.0]))
		F = frame(n)
		m.add(prism(rrect(.074, .030, .008, 3), .010, .002, holes=[rrect(.062, .018, .004, 3)], seg=1, kind=SATIN, col=0x101113, name="flare.outlet").xf(F, (sx * .928, y, z)))
		m.add(prism(rrect(.064, .020, .004, 3), .001, 0, bottom=False, kind=MATTE, col=0x030304, name="flare.outlet").xf(F, np.array([sx * .928, y, z]) + n * .0015))
	n = norm(np.array([0, .22, 1.0]))
	F = frame(n)
	c = np.array([sx * .930, .470, np.interp(.470, [.205, .590], [-.650, -.735]) + .001])
	m.add(prism(rrect(.076, .190, .014, 4), .012, .003, holes=[rrect(.060, .174, .008, 3)], seg=1, kind=SATIN, col=0x101113, name="flare.inlet").xf(F, c))
	m.add(mesh_panel(rrect(.062, .176, .008, 3), 0, .012, kind=GRILLE, col=0x3a3c40, name="flare.mesh").xf(F, c + F @ np.array([0, 0, .0005])))


def _mirror(m, s, sx):
	"""A small rounded mirror on a flat stalk at the door's corner."""
	c = np.array([sx * .955, 1.055, .470])
	k = 28
	ring = lambda w, h, z, dx=0.0, r=.03: np.c_[rrect(2 * w, 2 * h, r, 6) + [dx, 0], np.full(k, z)]
	rr = [ring(.028, .014, .066, r=.013), ring(.054, .030, .058, r=.028), ring(.074, .042, .040, r=.036), ring(.084, .050, .012, r=.040), ring(.0855, .0515, -.024, r=.040), ring(.084, .050, -.030, r=.039), ring(.080, .046, -.029, r=.036), ring(.0785, .0445, -.020, r=.036)]
	sh = sheet(np.stack(rr, 0), closed_v=True, angle=60, kind=PAINT, name="mirror.shell")
	if sh.N[:, 2][sh.P[:, 2] > .035].mean() < 0:
		sh.flip()
	cap = prism(ring(.028, .014, 0, r=.013)[:, :2], .002, 0, bottom=False, kind=PAINT, name="mirror.shell").move(0, 0, .0652)
	gl = prism(ring(.0785, .0445, 0, r=.036)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").move(0, 0, -.022)
	tilt = rot("y", sx * .20) @ rot("x", -.03)
	for q in (sh, cap, gl):
		m.add(q.xf(tilt, c))
	uv = s.side([(.560, .955)], sx)
	P = s.ev(uv)[0]
	m.add(tube(np.array([P - [sx * .012, 0, 0], P + [sx * .045, .020, -.030], c + [-sx * .030, -.034, .010]]), [.022, .017, .015], 10, kind=SATIN, col=COAL, name="mirror.arm", flat=.55, up=(0, 1, 0)))


def _wing(m, s):
	"""Two storeys over the tailgate: the roof's own spoiler, a carbon plane above it, two end plates, two posts from the roof."""
	W = 1.352
	F1, F2 = rot("x", .16), rot("x", .24)
	a, b = np.array([0, 1.352, -1.690]), np.array([0, 1.476, -1.790])
	m.add(wing(W, .330, .12, .05, 18, kind=PAINT, name="wing.main").xf(F1, a))
	m.add(wing(W, .285, .12, .08, 18, kind=CARBON, col=CF, name="wing.upper").xf(F2, b))
	e = b + F2 @ np.array([0, .004, -.283])
	m.add(rbox(W, .026, .006, .002, 1, kind=ACCENT, name="wing.lip").rot("x", .24).move(0, e[1] + .006, e[2]))
	e = a + F1 @ np.array([0, .002, -.328])
	m.add(rbox(W, .018, .006, .002, 1, kind=MATTE, col=RUBBER, name="wing.lip").rot("x", .16).move(0, e[1] + .005, e[2]))
	for sx in (1, -1):
		o = round_poly([(-1.660, 1.300), (-1.720, 1.500), (-1.770, 1.530), (-2.110, 1.572), (-2.135, 1.500), (-2.075, 1.290), (-1.980, 1.225), (-1.760, 1.235)], [.03, .04, .04, .03, .04, .05, .04, .04], 5)
		m.add(plate(o, .014, .005, 2, kind=PAINT, name="wing.end").move(sx * .683))
		for z, y in ((-1.80, 1.359), (-1.92, 1.376), (-1.86, 1.500), (-1.98, 1.526)):
			m.add(bolt((sx * .6905, y, z), (sx, 0, 0), .013, .004, 10, name="wing.bolt"), lod=1)
		for x in (.300,): # posts: from the roof through the lower plane up to the upper one
			p = round_poly([(-1.470, 1.345), (-1.560, 1.400), (-1.770, 1.490), (-1.930, 1.520), (-1.950, 1.480), (-1.800, 1.350), (-1.700, 1.300), (-1.590, 1.310)], [.004, .06, .04, .02, .03, .05, .01, .004], 4)
			m.add(plate(p, .012, .003, 1, kind=SATIN, col=COAL, name="wing.post").move(sx * x))
		# a bracket from the tailgate's corner out to the end plate
		uv = s.side([(-1.780, 1.200)], sx)
		P = s.ev(uv)[0]
		m.add(tube(np.array([P - [sx * .03, 0, -.01], [sx * .676, 1.262, -1.800]]), .012, 8, kind=SATIN, col=COAL, name="wing.stay", flat=.6, up=(0, 1, 0)))


def _under(m, s):
	for sx in (1, -1):
		rally.wheel_house(m, qb.FRONT, .468, .444, .500, .968, .200, sx)
		rally.wheel_house(m, qb.REAR, .468, .444, .560, .968, .200, sx)
	h = [(.62, 2.08), (.77, 1.95), (.79, 1.80), (.49, 1.77), (.49, .85), (.82, .81), (.82, -.76), (.55, -.79), (.55, -1.72), (.78, -1.75), (.78, -1.84), (.56, -1.86)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])
	m.add(lay(o, .012, 0, kind=MATTE, col=0x141517, name="under.floor").move(0, .200))
	m.add(lay(round_poly([(.40, 2.06), (.46, 1.75), (.40, 1.05), (-.40, 1.05), (-.46, 1.75), (-.40, 2.06)], .03, 3), .008, .002, kind=BRUSHED, col=0x8d9096, name="under.guard").rot("x", .010, (0, 0, 1.05)).move(0, .180))
	m.add(tube(spline([(.10, .19, .95), (.12, .180, .60), (.10, .178, -.60), (-.02, .225, -1.0), (-.24, .245, -1.45), (-.36, .280, -1.75), (-.39, .306, -1.86)], 26), .030, 10, kind=METAL, col=0x6b625a, name="under.exhaust"))
	m.add(rbox(.20, .11, .46, .04, 3, kind=METAL, col=0x7a7168, name="under.silencer").move(.02, .185, .10))
	m.add(mesh_sdf(lambda p: smin(sd_ellipsoid(p, (0, 0, 0), (.12, .10, .14)), sd_capsule(p, (-.30, 0, 0), (.30, 0, 0), .035), .06), (-.36, -.12, -.16), (.36, .12, .16), .02, 300, kind=SATIN, col=0x2b2d31, name="under.axle").move(0, .275, -1.250))
	for sx in (1, -1):
		for z in (1.86, 1.40, 1.10):
			m.add(bolt((sx * .34, .1755, z), (0, -1, 0), .022, .006, 10, name="under.bolt"), lod=1)
		rally.mud_flap(m, .864, .698, .070, .330, .268, sx, name="flap.front")
		rally.mud_flap(m, .864, -1.812, .075, .350, .268, sx, name="flap.rear")


def _small(m, s):
	at = lambda x, z: (lambda uv: (s.ev(uv)[0], s.nor(uv)[0]))(s.top([(x, z)]))
	side_at = lambda z, y, sx: (lambda uv: (s.ev(uv)[0], s.nor(uv)[0]))(s.side([(z, y)], sx))
	for x, z in ((.62, 1.900), (-.62, 1.900), (.56, 1.090), (-.56, 1.090)):
		_pin(m, *at(x, z))
	# the roof's scoop: a proper box with a dark mouth over the windscreen's top
	rows = [(-.040, .150, .010), (-.075, .172, .060), (-.120, .178, .078), (-.240, .176, .076), (-.420, .160, .046), (-.560, .140, .014), (-.620, .125, -.002)]
	rally.scoop(m, s, rows, kind=ACCENT)
	for x, z, h in ((.16, -1.22, .40), (-.30, -1.05, .16)): # aerials
		p, n = at(x, z)
		m.add(cyl(.018, .016, 16, .005, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .006, p[2]))
		m.add(tube([p, p + [0, h * .5, -h * .22], p + [0, h * .97, -h * .52]], [.0034, .0024, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))
	# the fuel's cap on the right
	p, n = side_at(-1.640, .800, -1)
	F = frame(n)
	m.add(cyl(.056, .006, 32, .002, "z", kind=SATIN, col=0x141517, name="small.fuel").xf(F, p))
	m.add(cyl(.047, .010, 32, .003, "z", kind=BRUSHED, col=0xa9adb3, name="small.fuel").xf(F, p + n * .001))
	m.add(rbox(.054, .012, .010, .003, 1, kind=METAL, col=0x7f8288, name="small.fuel").xf(F, p + n * .009))
	for sx in (1, -1):
		p, n = at(sx * .24, 1.050)
		m.add(rbox(.018, .008, .014, .003, 1, kind=MATTE, col=RUBBER, name="small.jet").move(p[0], p[1] + .004, p[2]), lod=1)

"""quadra_ext.py: the outside of the Quadra: panels and glass, the face with its lamps, bumpers and air dam, the tail, the boot's
wing, the underside, the small things."""
import math
import numpy as np
from lib import *
import surf
import cabin
import atlas
import rally
from rally import half, path_round, band_net, sweep_band, densify, round_lamp, square_lamp
from cockpit import label
from pieces import *
import quadra_body as qb
from quadra_body import SI, SC, WA, SH, BE, RC, CE

SKIN = dict(tol=.0008, hmin=.011, hmax=.09, edge_tol=.0004, edge_hmax=.05)
RUBBER = 0x101113
STEEL_WHITE = 0xe9e7df


def exterior(m, s, c):
	_skins(m, s, c)
	_nose(m, s)
	_dam(m)
	_tail(m)
	_glass(m, s, c)
	_sides(m, s, c)
	_wing(m, s)
	_under(m, s)
	_small(m, s)


def _under_patch(m, s, uv, depth, name, col=BLACK):
	"""A dark plate under an opening."""
	for p in surf.trim(s, only=uv, inset=-.012, offset=-depth, flange=None, tol=.004, hmin=.05, hmax=.2, kind=MATTE, col=col, name=name):
		m.add(p)


def _skins(m, s, c):
	m.add(surf.trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", flange=.018, **SKIN))
	# what shows in the gaps: a dark strip under each
	for uv, w, closed in c.gaps:
		q = surf.tidy(s, uv, .0015, .12, closed=closed)
		P, N = s.ev(q), s.nor(q)
		a, b = s.ev(s.offset(q, .007, False)), s.ev(s.offset(q, -.007, False))
		p = sheet(np.stack([a - N * .015, b - N * .015], 0), angle=70, kind=MATTE, col=BLACK, name="shell.gap")
		if (p.N.mean(0) @ N.mean(0)) < 0:
			p.flip()
		m.add(p, lod=1)
	for f in qb.flares(s):
		for sx in (1, -1):
			m.add(f.part(sx))
	# the panel before the windscreen: black, slotted
	m.add(surf.trim(s, only=c.cowl, inset=.002, offset=-.004, r=.001, flange=.006, tol=.002, hmin=.02, hmax=.09, kind=SATIN, col=0x0e0f11, name="cowl.panel"))
	for sx in (1, -1):
		for i in range(9):
			x = sx * (.10 + i * .058)
			z = .062 * (1 - (abs(x) / .69) ** 2) + .716
			p = s.top([(x, z)])
			P, N = s.ev(p)[0], s.nor(p)[0]
			m.add(rbox(.040, .0016, .026, .0007, 1, kind=MATTE, col=0x020203, name="cowl.slot").xf(_lie(N), P - N * .0036), lod=1)
	# the bonnet's vents: blades over the dark
	for i, sx in enumerate((1, -1)):
		_under_patch(m, s, c.vents[i], .055, "shell.vent")
		m.add(louvres(s, sx, .150, .465, 1.03, 1.31, 6, lift=.004, depth=.030, name="body.louvre", kind=SATIN, col=0x141517))
		_under_patch(m, s, c.pillar[i], .035, "shell.vent")
		for k in range(5): # the vents in the rear pillars: slats
			y = .995 + k * .034
			z0, z1 = np.interp(y, [.985, 1.150], [-1.130, -1.060]), np.interp(y, [.985, 1.150], [-1.245, -1.150])
			uv = s.side([(z0 - .002, y), (z1 + .002, y)], sx)
			P, N = s.ev(uv), s.nor(uv)
			G = np.stack([P + N * .001 + [0, -.004, 0], P + N * .001 + [0, .012, 0], P - N * .016 + [0, .026, 0]], 0)
			q = sheet(G, angle=40, kind=SATIN, col=0x141517, name="body.slat")
			if q.N[:, 0].mean() * sx < 0:
				q.flip()
			m.add(q)


def _lie(n):
	"""A frame lying on a surface with normal n: y out of it, z forward."""
	n = norm(n)
	zz = norm(np.array([0, 0, 1.0]) - n * n[2])
	return np.stack([np.cross(n, zz), n, zz], 1)


def _fp(b, x, y, back=False):
	uv = b.front([(x, y)], back=back)
	return b.ev(uv)[0], b.nor(uv)[0]


def _nose(m, s):
	b = qb.nose_skin()
	face = lambda x, y: _fp(b, x, y)
	hole = b.front(densify(round_poly([(-.735, .594), (.735, .594), (.735, .722), (-.735, .722)], .016, 5), .02))
	corner = [b.side(densify(round_poly([(2.03, .600), (1.998, .600), (1.998, .716), (2.03, .716)], .008, 3), .012), sx) for sx in (1, -1)]
	corner = []
	m.add(surf.trim(b, holes=[hole], kind=PAINT, name="body.nose", flange=.022, **SKIN))
	# the frame round the grille in the accent's colour, just inside the opening
	c = surf.tidy(b, hole, .0003, .05)
	c = c if surf._ccw(c) else c[::-1]
	P, N = b.ev(b.offset(c, -.006)), b.nor(c)
	m.add(tube(P - N * .003, .0042, 6, closed=True, kind=ACCENT, name="nose.frame"))
	# behind it: a black box, the grille's slats, a lamp pair a side
	xs = np.linspace(-.76, .76, 25)
	back = np.array([[face(x, .66)[0] * [1, 0, 1] + [0, y, -d] for x in xs] for y, d in ((.580, .008), (.580, .085), (.736, .085), (.736, .010))])
	q = sheet(back, angle=40, kind=MATTE, col=0x050506, name="nose.box")
	if ((np.array([0, .66, 2.09]) - q.P) * q.N * [0, 1, 1]).sum() < 0:
		q.flip()
	m.add(q)
	for i in range(6):
		y = .609 + i * .0198
		x = np.linspace(-.505, .505, 15)
		F = np.array([face(k, y)[0] for k in x])
		t = np.stack([F + [0, -.0022, -.014], F + [0, .0022, -.013], F + [0, .0060, -.034], F + [0, .0015, -.034]], 0)
		p = sheet(t, closed_u=True, angle=35, kind=SATIN, col=0x17181b, name="nose.slat")
		if ((p.P - np.array([0, y, 0]) - np.interp(p.P[:, 0], x, F[:, 2])[:, None] * [0, 0, 1] + [0, 0, .024]) * p.N * [0, 1, 1]).sum() < 0:
			p.flip()
		m.add(p)
	for x in np.linspace(-.42, .42, 7):
		p, n = face(x, .66)
		m.add(rbox(.006, .124, .02, .001, 1, kind=SATIN, col=0x101113, name="nose.bar").move(p[0], .658, p[2] - .032))
	for sx in (1, -1):
		for x in (.571, .681):
			p, n = face(sx * x, .658)
			F = frame(norm(n * [1, .4, 1]))
			square_lamp(m, p - n * .012, .104, .116, F)
		# the lamps' plate
		p0, n0 = face(sx * .626, .658)
		# amber corners: a wrap-round lens let into the panel's corner
		zs = [(.752, None), (.775, None)]
		uv = np.array([q for q in b.proj([(sx * .757, y, 2.04) for y in (.600, .716)], (-sx * .55, 0, -1.0))])
		v0 = uv[:, 1].mean()
		uv2 = b.side([(2.012, .600), (2.012, .716)], sx)
		v1 = uv2[:, 1].mean()
		u0, u1 = b.front([(sx * .70, .600)])[0][0], b.front([(sx * .70, .716)])[0][0]
		o = densify(round_poly([(u0, v0), (u1, v0), (u1, v1), (u0, v1)], .010, 4), .012)
		m.add(surf.trim(b, only=o, offset=.0045, r=.003, flange=.006, tol=.0004, hmin=.012, hmax=.04, kind=GLOSS, col=0xd9660a, name="nose.indicator"))
		uv = surf.tidy(b, o, .0004, .03)
		m.add(tube(b.ev(uv) + b.nor(uv) * .0005, .0032, 5, closed=True, kind=MATTE, col=RUBBER, name="nose.indicatorseal"), lod=1)
	# the bumper: a black bar round the nose, rubber along its face
	path = path_round(half([(.842, 1.846), (.830, 1.985), (.812, 2.068), (.60, 2.112), (0, 2.140)]), [0, .3, .055, .6, .6, .6, .055, .3, 0])
	bar = [(-.03, .452), (.028, .452), (.036, .458), (.040, .468), (.040, .536), (.036, .546), (.028, .552), (-.05, .552)]
	m.add(sweep_band(path, bar, kind=SATIN, col=0x141517, name="bumper.front"))
	strip = [(.038, .486), (.049, .488), (.052, .494), (.052, .512), (.049, .518), (.038, .520)]
	m.add(sweep_band(path[2:-2], strip, kind=MATTE, col=0x08080a, name="bumper.strip"))
	# four rally lamps on it, before the grille
	for x in (.155, .405):
		for sx in (1, -1):
			d = norm(np.array([sx * (.02 if x < .3 else .09), .0, 1.0]))
			z = 2.226 - .10 * x * x
			round_lamp(m, (sx * x, .662, z), d, .096, .088, bracket=(sx * x, .556, z - .066))
	m.add(sweep_band(np.array([(.52, 2.122), (.30, 2.142), (0, 2.150), (-.30, 2.142), (-.52, 2.122)]), [(-.008, .553), (.008, .553), (.008, .566), (-.008, .566)], kind=METAL, col=0x3b3d42, name="lamp.rail"))
	# the number plate under the lamps
	p = label(.26, .056, PLATE, name="nose.plate").move(0, .504, 2.140 + .0535)
	m.add(rbox(.27, .064, .006, .002, 1, kind=SATIN, col=0xe9e9e4, name="nose.plateback").move(0, .504, 2.140 + .0500))
	m.add(p)


# (the atlas' free region, 1020 x 180: five dials, then the plate, the name, the co-driver's box; quadra.py draws it)
PLATE = atlas.reg(1780, 458, 2040, 514)
NAME = atlas.reg(1780, 518, 2040, 574)
TRIP = atlas.reg(1780, 578, 2040, 634)


def _dam(m):
	b = qb.dam_skin()
	mid = b.front(densify(round_poly([(-.330, .250), (.330, .250), (.345, .400), (-.345, .400)], .022, 5), .02))
	duct = [b.front(densify(round_poly([(sx * .455, .262), (sx * .700, .262), (sx * .700, .388), (sx * .455, .388)], .020, 5), .018)) for sx in (1, -1)]
	m.add(surf.trim(b, holes=[mid] + duct, kind=PAINT, name="body.dam", flange=.020, **SKIN))
	m.add(bucket(b, mid, .13, back=(0, .02, -1.0), cone=.94, kind=MATTE, col=0x060607, name="dam.duct"))
	g = np.array([(-.37, .235), (.37, .235), (.37, .415), (-.37, .415)])
	m.add(mesh_panel(g, 2.096, .020, kind=GRILLE, col=0x3a3c40, name="dam.mesh"))
	# the intercooler's fins glint behind the mesh; two bars across the mouth
	for y in (.300, .350):
		x = np.linspace(-.338, .338, 9)
		P = np.array([_fp(b, k, y)[0] for k in x])
		m.add(tube(P + [0, 0, -.012], .0055, 6, kind=SATIN, col=0x17181b, name="dam.bar", up=(0, 1, 0)))
	for i, sx in enumerate((1, -1)):
		m.add(bucket(b, duct[i], .11, back=(-sx * .10, .02, -1.0), cone=.80, kind=MATTE, col=0x060607, name="dam.duct"))
		# a brake hose's mouth in it, and a fog lamp's blank
		p, n = _fp(b, sx * .578, .325)
		r = lathe([(0, .050), (.010, .052), (.012, .047), (.0, .043), (-.05, .040)], 28, "z", kind=SATIN, col=0x202226, name="dam.hose", angle=60)
		if r.N[:28, 2].mean() < 0 and r.N[:, 2].mean() < 0:
			r.flip()
		m.add(r.move(p[0], p[1], p[2] - .035))
		m.add(mesh_panel(ellipse(.045, .045, 24), 0, .012, kind=GRILLE, col=0x55585e, name="dam.hosemesh").move(p[0], p[1], p[2] - .040))
		m.add(tow_loop((sx * .395, .245, _fp(b, sx * .395, .245)[0][2] - .012), (0, -.25, 1), w=.045, l=.062, name="dam.tow"))
	# the black lip along its foot
	lip = [(.006, .176), (.040, .170), (.046, .164), (.042, .158), (-.02, .158), (-.02, .176)]
	m.add(sweep_band(qb.DAM[3:-3], lip, kind=SATIN, col=0x0f1012, name="dam.lip"))


def _tail(m):
	b = qb.tail_skin()
	at = lambda x, y: _fp(b, x, y, True)
	hole = b.front(densify(round_poly([(-.735, .640), (.735, .640), (.735, .800), (-.735, .800)], .014, 5), .02), back=True)
	# (the boot lid's edges run on down the panel to the lamps)
	gaps = []
	for sx in (1, -1):
		q = b.front([(sx * .690, y) for y in np.linspace(.965, .800, 14)], back=True)
		q = np.concatenate([[[q[0, 0] + (.05 if q[0, 0] > b.U / 2 else -.05), q[0, 1]]], q])
		gaps.append((q, .003, False))
	m.add(surf.trim(b, holes=[hole], gaps=gaps, kind=PAINT, name="body.tail", flange=.018, **SKIN))
	for sx in (1, -1):
		P = np.array([at(sx * .690, y)[0] for y in (.80, .86, .92, .945)])
		m.add(tube(P + [0, 0, .016], .006, 5, kind=MATTE, col=BLACK, name="shell.gap"), lod=1)
	p, n = at(0, .845)
	m.add(cyl(.013, .006, 18, .0015, "z", kind=METAL, col=0xb4b7bd, name="tail.lock", bseg=1).xf(frame(n), p + n * .001))
	xs = np.linspace(-.75, .75, 21)
	back = np.array([[at(x, .72)[0] * [1, 0, 1] + [0, y, d] for x in xs] for y, d in ((.628, .006), (.628, .030), (.812, .030), (.812, .006))])
	q = sheet(back, angle=40, kind=SATIN, col=0x0b0c0e, name="tail.box")
	if ((np.array([0, .72, -2.09]) - q.P) * q.N * [0, 1, 1]).sum() < 0:
		q.flip()
	m.add(q)
	# lamps: three square glasses a side in one frame: amber, red with its reflector, white
	for sx in (1, -1):
		for x, w, k, col, nm in ((.662, .118, GLOSS, 0xd9660a, "tail.amber"), (.527, .134, TAIL, 0x500404, "tail.lamp"), (.402, .098, TAIL, 0x500404, "tail.lamp2"), (.309, .072, GLOSS, 0xe6e4de, "tail.white")):
			p, n = at(sx * x, .72)
			F = frame(norm(n * [1, 0, 1]))
			m.add(prism(rrect(w, .134, .010, 3), .016, .004, seg=1, bottom=False, kind=k, col=col, name=nm).xf(F, p - n * .008))
			for dy in (-.045, -.015, .015, .045): # the glass is ribbed
				m.add(rbox(w - .012, .004, .004, .001, 1, kind=k, col=col, name=nm + ".rib").xf(F, p + F @ np.array([0, dy, .0005])), lod=1)
		p, n = at(sx * .487, .72)
	# the black panel between them with the car's name
	p, n = at(0, .72)
	m.add(prism(rrect(.52, .134, .010, 3), .012, .003, seg=1, bottom=False, kind=SATIN, col=0x141517, name="tail.middle").rot("y", math.pi).move(0, .72, p[2] + .012))
	m.add(label(.34, .073, NAME, name="tail.name").rot("y", math.pi).move(0, .722, p[2] + .0055))
	for k in (GLOSS,):
		m.add(tube(np.array([(x, .642, at(x, .642)[0][2] - .000) for x in np.linspace(-.728, .728, 15)]), .0035, 6, kind=ACCENT, name="tail.line"))
	# the bumper
	path = path_round(half([(.843, -1.800), (.832, -1.955), (.816, -2.066), (.60, -2.092), (0, -2.108)]), [0, .3, .05, .5, .5, .5, .05, .3, 0])
	bar = [(-.03, .455), (.026, .455), (.034, .461), (.038, .471), (.038, .545), (.034, .555), (.026, .561), (-.05, .561)]
	m.add(sweep_band(path, bar, kind=SATIN, col=0x141517, name="bumper.rear"))
	strip = [(.036, .490), (.047, .492), (.050, .498), (.050, .518), (.047, .524), (.036, .526)]
	m.add(sweep_band(path[2:-2], strip, kind=MATTE, col=0x08080a, name="bumper.strip"))
	m.add(rbox(.27, .064, .006, .002, 1, kind=SATIN, col=0xe9e9e4, name="tail.plateback").move(0, .508, -2.160))
	m.add(label(.26, .056, PLATE, name="tail.plate").rot("y", math.pi).move(0, .508, -2.1636))
	for sx in (1, -1): # the plate's lamps
		m.add(rbox(.035, .012, .020, .003, 1, kind=SATIN, col=0x0b0c0e, name="tail.platelamp").move(sx * .09, .548, -2.156))
	# the valance below it, with the exhaust's cut-out
	v = qb.valance_skin()
	cut = v.front(densify(round_poly([(.395, .20), (.395, .335), (.565, .335), (.565, .20)], [0, .06, .06, 0], 6), .015, False), back=True)
	end = [(cut[-1, 0] + (.08 if cut[-1, 0] > v.U / 2 else -.08), cut[-1, 1]), (cut[0, 0] + (.08 if cut[0, 0] > v.U / 2 else -.08), cut[0, 1])]
	m.add(surf.trim(v, holes=[(cut, end)], kind=PAINT, name="body.valance", flange=.016, **SKIN))
	for i in range(5): # slots: air from under the boot
		p, n = _fp(v, -.10 - i * .055 + .08, .345, True)
		m.add(prism(rrect(.034, .062, .008, 3), .003, .001, bottom=False, kind=MATTE, col=0x040405, name="tail.slot").xf(frame(n), p + n * .0002))
	# the exhaust: one wide pipe, burnt at its end
	x, y, z = .48, .292, -2.150
	o = lathe([(-.052, .040), (-.055, .0425), (-.052, .0465), (.30, .0465)][::-1], 36, "z", kind=METAL, col=0x9b938a, name="exhaust.pipe")
	i = lathe([(-.052, .040), (.0, .039), (.22, .039)], 36, "z", kind=METAL, col=0x2a2623, name="exhaust.pipe")
	for q in (o, i):
		rad = (q.N * q.P * [1, 1, 0]).sum(1).mean()
		if (rad < 0) == (q is o):
			q.flip()
		C = np.tile(q.col, (len(q.P), 1))
		k = np.clip((.07 - q.P[:, 2]) / .12, 0, 1)[:, None]
		q.C = C * (1 - k * .6) + k * .6 * lin(0x57463f)
		m.add(q.move(x, y, z + .03))
	m.add(cyl(.039, .004, 24, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(x, y, z + .24))
	m.add(tow_loop((-.52, .262, -2.075), (0, -.15, -1), name="tail.tow"))


def _glass(m, s, c):
	for uv, nm in ((c.screen, "window.screen"), (c.rear, "window.rear")):
		cabin.window(m, s, uv, name=nm)
	for uv in c.sides:
		cabin.window(m, s, uv, band=.016, name="window.side")
	cabin.wiper(m, s, (.06, .778), (.49, .600), blade=.46)
	cabin.wiper(m, s, (-.53, .738), (-.10, .640), blade=.44)
	# rain gutters along the roof's edge, down the pillars
	for sx in (1, -1):
		uv = s.line(RC, .585, -1.41, sx, 80, dv=-.026)
		uv = surf.tidy(s, uv, .0008, .09, closed=False)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .0045, .0052, 6, kind=SATIN, col=0x121316, name="trim.gutter", flat=.8))
		# the rubber along the doors' top
		uv = surf.tidy(s, s.line(BE, .545, -1.02, sx, 60, dv=.012), .0004, .05, closed=False)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .0052, .0062, 6, kind=MATTE, col=RUBBER, name="trim.belt"))
	# the heated rear window's lines, tape across the windscreen's top: a sun strip
	for i in range(7):
		k = i / 6
		x = .52 + .02 * k
		z = -1.115 - .235 * k
		uv = s.top([(a * x, z - .045 * (1 - (a * x / .62) ** 2)) for a in np.linspace(-1, 1, 9)])
		m.add(tube(s.ev(uv) - s.nor(uv) * .0045, .0008, 3, kind=MATTE, col=0x3a1d12, name="window.wire"), lod=1)
	bow = lambda x: .072 * (1 - (abs(x) / .65) ** 2)
	o = s.top(densify([(x, .200 + bow(x)) for x in np.linspace(-.572, .572, 25)] + [(x, .236 + bow(x)) for x in np.linspace(.580, -.580, 25)], .03))
	for p in surf.trim(s, only=o, offset=-.0012, flange=None, tol=.001, hmin=.02, hmax=.09, kind=ACCENT, name="window.strip"):
		m.add(p)
		q = p.copy().flip()
		q.P = q.P - s.nor(o[:1]) * .004
		m.add(q.set(kind=MATTE, col=0x0a0a0b))


def _film(m, s, c, sx, z0, z1, y0, y1, kind, col=None, lift=.0006, name="trim.stripe", gaps=True):
	"""A strip of film on the side."""
	uv = s.side(densify([(z0, y0), (z1, y0), (z1, y1), (z0, y1)], .03), sx)
	kw = dict(kind=kind, name=name)
	if col is not None:
		kw["col"] = col
	for p in surf.trim(s, only=uv, gaps=c.gaps if gaps else (), offset=lift, flange=None, tol=.0012, hmin=.012, hmax=.12, edge_hmax=.12, r=.0014, **kw):
		m.add(p)


def _sides(m, s, c):
	for sx in (1, -1):
		for z0, z1 in ((1.982, 1.80), (.76, -.69), (-1.755, -1.960)):
			_film(m, s, c, sx, z0, z1, .415, .478, ACCENT)
			_film(m, s, c, sx, z0, z1, .490, .502, ACCENT)
		# the rubber strip: a half-round moulding, cut at the door's gaps
		for z0, z1 in ((1.978, 1.79), (.745, .596), (.584, -.542), (-.554, -.675), (-1.75, -1.958)):
			uv = s.side(np.stack([np.linspace(z0, z1, max(4, int(abs(z0 - z1) / .12) + 2)), np.full(max(4, int(abs(z0 - z1) / .12) + 2), .540)], 1), sx)
			P, N = s.ev(uv), s.nor(uv)
			sec = [(-.017, -.002), (-.016, .007), (-.009, .011), (.009, .011), (.016, .007), (.017, -.002)]
			G = np.stack([P + [0, a, 0] + N * b for a, b in sec], 0)
			q = sheet(G, angle=50, kind=MATTE, col=RUBBER, name="trim.rub")
			if q.N[:, 0].mean() * sx < 0:
				q.flip()
			m.add(q)
			for e, d in ((0, 1), (-1, -1)):
				pg = G[:, e]
				t = Part(pg, [(0, k, k + 1) for k in range(1, 5)], angle=40, kind=MATTE, col=RUBBER, name="trim.rub")
				if t.N[:, 2].mean() * d < 0:
					t.flip()
				m.add(t, lod=1)
		# the door's handle in its dish, the lock; the sill's jacking plates
		uv = s.side([(-.430, .800)], sx)
		P, N = s.ev(uv)[0], s.nor(uv)[0]
		F = frame(N)
		m.add(prism(rrect(.170, .042, .010, 4), .004, .0015, seg=1, bottom=False, kind=SATIN, col=0x0b0c0e, name="small.handle").xf(F, P + N * .001))
		m.add(rbox(.140, .017, .013, .005, 2, kind=SATIN, col=0x1b1c1f, name="small.handle").xf(F, P + N * .008))
		uv = s.side([(-.500, .745)], sx)
		P, N = s.ev(uv)[0], s.nor(uv)[0]
		m.add(cyl(.0105, .004, 16, .001, "z", kind=METAL, col=0xb4b7bd, name="small.lock", bseg=1).xf(frame(N), P + N * .001), lod=1)
		_mirror(m, s, sx)
		# the inlet for the rear brakes on the flare's front face
		_flare_vent(m, sx)
	# the fuel's flap on the right
	uv = s.side(densify(rrect(.150, .150, .02, 4) + [-1.335, .800], .03), -1)
	P0 = s.side([(-1.30, .862)], -1)


def _flare_vent(m, sx):
	"""A black inlet with a mesh let into the front face of the rear flares, and slots at the back of the front ones."""
	z0 = -.640 - .060 * (.62 - .222) / .616
	n = norm(np.array([0, .10, 1.0]))
	F = frame(n)
	c = np.array([sx * .936, .600, -.673])
	m.add(prism(rrect(.080, .240, .012, 4), .012, .003, holes=[rrect(.062, .222, .006, 3)], seg=1, kind=SATIN, col=0x101113, name="flare.inlet").xf(F, c))
	m.add(mesh_panel(rrect(.064, .224, .006, 3), 0, .012, kind=GRILLE, col=0x3a3c40, name="flare.mesh").xf(F, c + F @ np.array([0, 0, .0005])))
	n = norm(np.array([0, .18, -1.0]))
	F = frame(n)
	for i in range(3):
		y = .50 + i * .075
		z = np.interp(y, [.222, .815], [.690, .800]) - .004
		m.add(prism(rrect(.078, .030, .008, 3), .010, .002, holes=[rrect(.066, .018, .004, 3)], seg=1, kind=SATIN, col=0x101113, name="flare.outlet").xf(F, (sx * .934, y, z)))
		m.add(prism(rrect(.068, .020, .004, 3), .001, 0, bottom=False, kind=MATTE, col=0x030304, name="flare.outlet").xf(F, np.array([sx * .934, y, z]) + n * .0015))


def _mirror(m, s, sx):
	"""A square mirror on the door's corner."""
	c = np.array([sx * .945, .985, .430])
	k = 24
	ring = lambda w, h, z, dx=0.0, r=.018: np.c_[rrect(2 * w, 2 * h, r, 5) + [dx, 0], np.full(k, z)]
	rr = [ring(.030, .018, .060, r=.012), ring(.060, .038, .052, r=.02), ring(.078, .050, .032), ring(.084, .054, .008), ring(.0845, .0545, -.024), ring(.083, .053, -.029), ring(.080, .050, -.028), ring(.0785, .0485, -.020)]
	sh = sheet(np.stack(rr, 0), closed_v=True, angle=60, kind=SATIN, col=0x141517, name="mirror.shell")
	if sh.N[:, 2][sh.P[:, 2] > .035].mean() < 0:
		sh.flip()
	cap = prism(ring(.030, .018, 0, r=.012)[:, :2], .002, 0, bottom=False, kind=SATIN, col=0x141517, name="mirror.shell").move(0, 0, .0592)
	gl = prism(ring(.0785, .0485, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name="mirror.glass").move(0, 0, -.022)
	tilt = rot("y", sx * .20) @ rot("x", -.03)
	for q in (sh, cap, gl):
		m.add(q.xf(tilt, c))
	uv = s.side([(.445, .925)], sx)
	P = s.ev(uv)[0]
	m.add(tube(np.array([P - [sx * .01, 0, 0], P + [sx * .035, .018, 0], c + [-sx * .035, -.030, .012]]), [.017, .015, .013], 10, kind=SATIN, col=0x141517, name="mirror.arm"))


def _wing(m, s):
	"""A spoiler over the boot lid: a painted plane with a rubber edge between two plates, two uprights."""
	W = 1.40
	F = rot("x", .13)
	at = np.array([0, 1.128, -1.800])
	m.add(wing(W, .275, .13, .05, 18, kind=PAINT, name="wing.main").xf(F, at))
	e = at + F @ np.array([0, -.002, -.275])
	m.add(rbox(W, .030, .012, .004, 1, kind=MATTE, col=RUBBER, name="wing.lip").rot("x", .13).move(0, e[1] + .010, e[2] - .003))
	for sx in (1, -1):
		o = round_poly([(-1.775, .938), (-1.765, 1.160), (-2.105, 1.205), (-2.110, 1.090), (-2.000, .930)], [.02, .035, .02, .03, .02], 5)
		m.add(plate(o, .016, .005, 2, kind=PAINT, name="wing.end").move(sx * .700))
		for z in (-1.86, -1.98):
			m.add(bolt((sx * .7085, 1.140, z), (sx, 0, 0), .013, .004, 10, name="wing.bolt"), lod=1)
		p = round_poly([(-1.830, .955), (-1.845, 1.115), (-1.985, 1.135), (-1.985, .950)], [.004, .02, .02, .004], 3)
		m.add(plate(p, .012, .003, 1, kind=SATIN, col=0x141517, name="wing.post").move(sx * .30))
		m.add(rbox(.05, .010, .19, .003, 1, kind=SATIN, col=0x141517, name="wing.foot").move(sx * .30, .976, -1.905))


def _under(m, s):
	"""The underside: the floor, the wheel houses, the sump's guard, exhaust, axle."""
	for sx in (1, -1):
		rally.wheel_house(m, qb.FRONT, .446, .418, .500, .975, .212, sx)
		rally.wheel_house(m, qb.REAR, .446, .418, .560, .975, .212, sx)
		# the damper's towers inside
	h = [(.70, 2.10), (.775, 1.98), (.775, 1.74), (.49, 1.71), (.49, .84), (.80, .80), (.80, -.76), (.55, -.79), (.55, -1.66), (.76, -1.69), (.76, -1.95), (.70, -2.02)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])
	m.add(lay(o, .012, 0, kind=MATTE, col=0x141517, name="under.floor").move(0, .212))
	m.add(lay(round_poly([(.40, 2.09), (.46, 1.75), (.40, 1.05), (-.40, 1.05), (-.46, 1.75), (-.40, 2.09)], .03, 3), .008, .002, kind=BRUSHED, col=0x8d9096, name="under.guard").rot("x", .022, (0, 0, 1.05)).move(0, .186))
	m.add(tube(spline([(.10, .20, .95), (.12, .190, .60), (.14, .188, -.60), (.18, .235, -1.0), (.30, .250, -1.45), (.42, .270, -1.80), (.48, .292, -1.95)], 26), .030, 10, kind=METAL, col=0x6b625a, name="under.exhaust"))
	m.add(rbox(.20, .11, .46, .04, 3, kind=METAL, col=0x7a7168, name="under.silencer").move(.02, .195, .10))
	m.add(mesh_sdf(lambda p: smin(sd_ellipsoid(p, (0, 0, 0), (.12, .10, .14)), sd_capsule(p, (-.30, 0, 0), (.30, 0, 0), .035), .06), (-.36, -.12, -.16), (.36, .12, .16), .02, 300, kind=SATIN, col=0x2b2d31, name="under.axle").move(0, .262, -1.221))
	for sx in (1, -1):
		for z in (1.86, 1.40, 1.10):
			m.add(bolt((sx * .34, .1815, z), (0, -1, 0), .022, .006, 10, name="under.bolt"), lod=1)
		rally.mud_flap(m, .868, .668, .070, .335, .272, sx, name="flap.front")
		rally.mud_flap(m, .868, -1.812, .070, .345, .272, sx, name="flap.rear")


def _small(m, s):
	at = lambda x, z: (lambda uv: (s.ev(uv)[0], s.nor(uv)[0]))(s.top([(x, z)]))
	side_at = lambda z, y, sx: (lambda uv: (s.ev(uv)[0], s.nor(uv)[0]))(s.side([(z, y)], sx))
	# bonnet pins, two in front, two at the back: a plate, the pin, its clip on a cord
	for x, z in ((.48, 1.985), (-.48, 1.985), (.52, .845), (-.52, .845)):
		_pin(m, *at(x, z))
	for sx in (1, -1):
		p, n = at(sx * .50, -1.985)
		_pin(m, p, n)
	# the roof's vent: a low scoop in the accent's colour with a dark mouth
	g = []
	for z, w, h in ((-.125, .150, .012), (-.150, .160, .038), (-.200, .164, .046), (-.300, .160, .040), (-.420, .140, .018), (-.470, .125, .002)):
		o = half([(w, -.012), (w, h * .55), (w - .022, h), (0, h * 1.06)])
		o = resample(round_poly(np.r_[o], [0, .012, .02, 0, .02, .012, 0], 4), 27)
		P = []
		for x, y in o:
			q = s.ev(s.top([(x, z)]))[0]
			P.append([x, q[1] + y, z])
		g.append(P)
	v = sheet(np.array(g), angle=60, kind=ACCENT, name="roof.vent")
	if v.N[:, 1].mean() < 0:
		v.flip()
	m.add(v)
	y0 = s.ev(s.top([(0, -.13)]))[0, 1]
	fr = round_poly([(-.140, -.004), (.140, -.004), (.136, .034), (-.136, .034)], .010, 3)
	m.add(prism(fr, .004, 0, bottom=False, kind=MATTE, col=0x030304, name="roof.mouth").rot("x", .5).move(0, y0 + .004, -.140))
	# aerials: a long one at the back of the roof, a short one, on the boot the satellite's puck
	for x, z, h in ((.0, -.86, .40), (-.30, -.80, .17)):
		p, n = at(x, z)
		m.add(cyl(.018, .016, 16, .005, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .006, p[2]))
		m.add(tube([p, p + [0, h * .5, -h * .22], p + [0, h * .97, -h * .52]], [.0034, .0024, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))
	# the fuel's cap behind a round flap on the right, the fire handle's and the switch's places come with the decals
	p, n = side_at(-1.480, .800, -1)
	F = frame(n)
	m.add(cyl(.062, .006, 32, .002, "z", kind=SATIN, col=0x141517, name="small.fuel").xf(F, p))
	m.add(cyl(.052, .010, 32, .003, "z", kind=BRUSHED, col=0xa9adb3, name="small.fuel").xf(F, p + n * .001))
	m.add(rbox(.060, .012, .010, .003, 1, kind=METAL, col=0x7f8288, name="small.fuel").xf(F, p + n * .009))
	# the screen washers' jets, tow hook signs are decals; hinges of the boot
	for sx in (1, -1):
		p, n = at(sx * .22, .845)
		m.add(rbox(.018, .008, .014, .003, 1, kind=MATTE, col=RUBBER, name="small.jet").move(p[0], p[1] + .004, p[2]), lod=1)


def _pin(m, p, n, name="small.pin"):
	F = frame(n)
	m.add(prism(rrect(.052, .040, .012, 4), .0025, .0008, seg=1, bottom=False, kind=BRUSHED, col=0xb4b7bd, name=name).xf(F, p + n * .0005))
	m.add(cyl(.0065, .024, 12, .003, "z", kind=METAL, col=0xc9ccd2, name=name).xf(F, p + n * .010))
	m.add(tube([p + n * .014 + F @ np.array([a * math.cos(t) * .014 - .006, a * 0 + math.sin(t) * .011, 0]) for a in (1,) for t in np.linspace(-2.6, 2.6, 9)], .0014, 5, kind=METAL, col=0xd9dbe0, name=name), lod=1)

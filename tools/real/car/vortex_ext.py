"""vortex_ext.py: the outside of the Vortex: skin and glass, light strips, the flow through nose and flanks, the engine under its louvred
glass, roof scoop and fin, the active wing (bone FLAP), the diffuser, wheels, small things."""
import math
import numpy as np
from lib import *
import surf
import cabin
import atlas
import vortex_body as vb
from racer_body import arc, densify, both
from pieces import *
from thunder_kit import *
from thunder_ext import mirror, _cw

SILL = [-1.10, 1.105] # (between the wheels)
PIVOT = (0, 1.060, -2.200) # the active wing turns about this line (world/car_build.gd had it there: the camera and the driver know the wing's height)


def exterior(m, s, c):
	_skins(m, s, c)
	_glass(m, s, c)
	_front(m, s, c)
	_flanks(m, s, c)
	_engine(m, s)
	_roof(m, s)
	_floor(m, s)
	for sx in (1, -1):
		well(m, s, sx, arc(vb.FRONT, .414, -36, 216, 34, .388), vb.FRONT, .575, clip=.014, k=16)
		well(m, s, sx, arc(vb.REAR, .448, -33, 213, 34, .423), vb.REAR, .620, clip=.010, k=10)
	_tail(m, s, c)
	_wing(m, s)
	_small(m, s, c)


def _skins(m, s, c):
	for p in surf.trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", tol=.0010, hmin=.016, hmax=.095, edge_tol=.0004, edge_hmax=.05, flange=.014):
		m.add(p)
	for uv, w, closed in c.gaps:
		gap_back(m, s, uv, closed)
	for i, sx in enumerate((1, -1)):
		top = lambda q, sx=sx: s.top(np.asarray(q) * [sx, 1])
		side = lambda q, sx=sx: s.side(q, sx)
		for uv, A, B, n in ((c.fender[i], [(.765, 1.68), (.765, 1.37)], [(.925, 1.66), (.935, 1.37)], 7), (c.rearfender[i], [(.790, -1.38), (.775, -1.74)], [(.975, -1.38), (.955, -1.74)], 8)):
			m.add(slats(s, top, A, B, n, name="body.louvre", depth=.024))
			m.add(bucket(s, uv, .045, back=(0, -1, 0), cone=.96, kind=MATTE, col=BLACK, name="shell.box"))
		m.add(slats(s, side, [(-2.100, .565), (-2.085, .465)], [(-2.235, .610), (-2.205, .475)], 3, name="body.gill", depth=.028, over=.3))
		m.add(bucket(s, c.slot[i], .055, back=(-sx, 0, .3), cone=.92, kind=MATTE, col=BLACK, name="shell.box"))


def _glass(m, s, c):
	cabin.window(m, s, c.screen, band=.026, name="screen")
	for q in c.side:
		cabin.window(m, s, q, band=.017, name="window")
	cabin.wiper(m, s, (.0, 1.020), (.270, .905), .42)
	# over the engine: panes that overlap like a blind, their frame
	A, B = [(.236, -.850), (.205, -1.30), (.148, -1.835)], [(-.236, -.850), (-.205, -1.30), (-.148, -1.835)]
	m.add(slats(s, s.top, A, B, 7, depth=.034, over=.42, thick=.004, m=11, bow=.10, spill=.0, kind=SCREEN, col=0xffffff, name="cover.pane"))
	m.add(slats(s, s.top, [(a * 1.0, b - .004) for a, b in A], [(a * 1.0, b - .004) for a, b in B], 7, depth=.030, over=-.86, thick=.003, m=11, bow=0, spill=.0, kind=SATIN, col=0x0c0c0e, name="cover.edge"))
	u = surf.tidy(s, c.engine, .0005, .04)
	m.add(tube(s.ev(u) - s.nor(u) * .004, .0065, 8, closed=True, kind=SATIN, col=0x0c0c0e, name="cover.frame"))


def _front(m, s, c):
	for i, sx in enumerate((1, -1)):
		# the two mouths beside the keel: a dark throat, vanes, a mesh far back
		m.add(bucket(s, c.mouth[i], .22, back=(0, .10, -1.0), cone=.86, kind=MATTE, col=0x0b0b0d, name="front.throat"))
		for p in skin_mesh(s, c.mouth[i], .085, (0, 1), .020, col=0x303238, name="front.mesh"):
			m.add(p)
		for x, y0, y1 in ((.27, .194, .272), (.42, .185, .305), (.565, .176, .328)):
			q = s.front([(sx * x, y) for y in np.linspace(y0, y1, 5)])
			m.add(strip(s.ev(q) - s.nor(q) * .006, s.ev(q) - s.nor(q) * .075, .006, kind=CARBON, col=CF, name="front.blade"))
		m.add(bucket(s, c.corner[i], .08, back=(0, .05, -1.0), cone=.80, kind=MATTE, col=0x0c0d0f, name="front.duct"))
		for p in skin_mesh(s, c.corner[i], .032, (0, 1), .018, col=0x2c2e33, name="front.mesh"):
			m.add(p)
		# the light strip: a blade of light in a dark slit, four small lamps behind it
		m.add(bucket(s, c.lamp[i], .060, back=(-sx * .15, -.10, -1.0), cone=.90, kind=GLOSS, col=0x08080a, name="lamp.housing"))
		path = spline([(.615, .384), (.72, .408), (.84, .447), (.935, .500), (.958, .538)], 50) * [sx, 1]
		uv = s.front(path)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P - N * .009, .0052, 8, kind=HEAD, col=0xffffff, name="lamp.drl", up=(0, 0, 1)))
		m.add(tube(P - N * .016, .0090, 8, kind=SATIN, col=0x1a1b1e, name="lamp.drlback", up=(0, 0, 1)))
		for x, y in ((.665, .409), (.735, .430), (.805, .455), (.870, .485)):
			q = s.front([(sx * x, y)])
			F, p = lie(s, q[0], (0, 1, 0))
			F = frame(norm(F[:, 2] * .35 + [0, 0, 1.0]))
			m.add(rbox(.040, .017, .020, .004, 2, kind=REFLECTOR, col=0xe9ecf0, name="lamp.unit").xf(F, p - F[:, 2] * .024))
			m.add(rbox(.026, .010, .004, .002, 1, kind=HEAD, col=0xffffff, name="lamp.led").xf(F, p - F[:, 2] * .0125))
		m.add(lens(s, c.lamp[i], name="lamp.lens"))
		# the nose's air comes out on top: two ducts with a blade each
		m.add(bucket(s, c.duct[i], .075, back=(0, -.8, .6), cone=.95, kind=MATTE, col=0x0a0a0b, name="front.outlet"))
		q = [(sx * x, 1.60 + .02 * (x > .2)) for x in np.linspace(.040, .335, 7)]
		a = s.top(q)
		m.add(strip(s.ev(a) - s.nor(a) * .002, s.ev(a) - s.nor(a) * .040 + [0, 0, -.045], .005, kind=CARBON, col=CF, name="front.blade"))
		m.add(canard(s, sx, (2.05, .215), (1.945, .285), .050, name="front.canard"))
	badge(m, s, s.front([(0, .288)])[0], .062, .062, atlas_sign("swirl"), r=.5)


def atlas_sign(k):
	"""The Vortex's own signs in the atlas' free region (vortex.py draws them)."""
	x0, y0 = 1024, 456
	return {"swirl": atlas.reg(x0 + 4, y0 + 4, x0 + 176, y0 + 176), "name": atlas.reg(x0 + 184, y0 + 4, x0 + 640, y0 + 92), "arrows": atlas.reg(x0 + 184, y0 + 96, x0 + 640, y0 + 176),
		"v12": atlas.reg(x0 + 648, y0 + 4, x0 + 824, y0 + 92), "driver": atlas.reg(x0 + 648, y0 + 96, x0 + 1016, y0 + 136)}[k]


def _flanks(m, s, c):
	for i, sx in enumerate((1, -1)):
		# the channel ends in the radiator's mouth: a deep dark duct, a mesh, a vane that splits the flow
		m.add(bucket(s, c.intake[i], .24, back=(-sx * .75, 0, -.66), cone=.80, kind=MATTE, col=0x0b0b0d, name="flank.duct"))
		for p in skin_mesh(s, c.intake[i], .110, (2, 1), .022, col=0x34363b, name="flank.mesh"):
			m.add(p)
		q = s.side([(-.665, .500), (-.75, .505), (-.86, .512), (-.96, .518), (-1.030, .520)], sx)
		m.add(strip(s.ev(q) - s.nor(q) * .004, s.ev(q) - s.nor(q) * .105, .007, kind=GLOSS, col=0x0c0d10, name="flank.vane"))
		# a blade floating in the channel, from the front wheel to the intake
		n = 34
		z = np.linspace(1.00, -.60, n)
		t = np.linspace(0, 1, n)
		body = np.abs(s.ev(s.side([(a, .300) for a in z], sx))[:, 0])
		w = np.sin(np.clip(t, .02, .98) * math.pi) ** .45
		b = np.minimum(body + .012 + .150 * w, np.interp(t, [0, .2, .8, 1], [1.045, 1.070, 1.075, 1.050]))
		a = np.maximum(body - .010, b - .115 * w - .02)
		y = .286 + .028 * t + .010 * np.sin(t * math.pi)
		m.add(strip(np.stack([sx * a, y + .010, z], 1), np.stack([sx * b, y, z], 1), .013, kind=ACCENT, name="flank.blade"))
		for k in (9, 24):
			m.add(tie((sx * (body[k] - .01), y[k] + .012, z[k] - .02), (sx * (a[k] + .03), y[k] + .006, z[k]), .007, ends=False, kind=SATIN, col=0x15161a, name="flank.stay"))


def _engine(m, s):
	"""The twelve cylinders seen through the cover."""
	Q = Model()
	Q.add(rbox(.62, .010, 1.10, .003, 1, kind=MATTE, col=0x0c0c0e, name="engine.tray").move(0, .500, -1.36))
	Q.add(rbox(.30, .16, .90, .015, 2, kind=SATIN, col=0x3b3d42, name="engine.block").move(0, .585, -1.33))
	for sx in (1, -1):
		R = rot("z", -sx * .52)
		cov = rbox(.120, .046, .86, .016, 3, kind=PAINT, name="engine.cover").xf(R, (sx * .150, .700, -1.33))
		Q.add(cov)
		for k in range(5):
			Q.add(rbox(.013, .010, .80, .004, 1, kind=SATIN, col=0x1b1c1f, name="engine.rib").move((k - 2) * .021, .025, 0).xf(R, (sx * .150, .700, -1.33)))
		for k in range(6):
			z = -.985 - k * .138
			tr = lathe([(.070, .034), (.062, .029), (.045, .0225), (.0, .019), (-.06, .018)], 18, "y", kind=METAL, col=0xc9ccd2, name="engine.trumpet")
			Q.add(away(tr, [0, 0, 0], (1, 0, 1)).rot("z", sx * .10).move(sx * .046, .742, z))
			inn = lathe([(.070, .034), (.060, .027), (.03, .019)], 18, "y", kind=MATTE, col=0x0a0a0b, name="engine.trumpet")
			Q.add(away(inn, [0, 0, 0], (1, 0, 1), True).rot("z", sx * .10).move(sx * .046, .7425, z))
			Q.add(cyl(.0105, .020, 10, .003, "y", kind=SATIN, col=0x111113, name="engine.coil").xf(R, np.array([sx * .150, .700, z]) + R @ np.array([0, .034, 0])))
			# the exhaust's bends down the outside
			Q.add(tube(spline([(sx * .205, .640, z), (sx * .262, .625, z - .01), (sx * .285, .570, z - .035), (sx * .290, .530, z - .09)], 9), .0165, 10, kind=METAL, col=0x8a6a4c, name="engine.header"))
		Q.add(tube([(sx * .046, .700, -.93), (sx * .046, .700, -1.74)], .010, 8, kind=METAL, col=0xb9382c, name="engine.rail"))
	# belts and pulleys in front, the gearbox's top behind, a brace across
	for x, y, r in ((0, .60, .060), (.09, .69, .040), (-.09, .69, .040), (0, .74, .028)):
		Q.add(cyl(r, .026, 26, .004, "z", kind=METAL, col=0x55585e, name="engine.pulley").move(x, y, -.862))
	Q.add(rbox(.22, .13, .28, .03, 3, kind=SATIN, col=0x4a4d52, name="engine.box").move(0, .600, -1.92))
	for a, b in (((.31, .800, -.90), (-.31, .800, -.90)), ((.30, .795, -.92), (.10, .775, -1.86)), ((-.30, .795, -.92), (-.10, .775, -1.86))):
		Q.add(tube([a, b], .0125, 10, kind=CARBON, col=CF, name="engine.brace"))
	for p in Q.parts:
		m.add(p)
	# the bay's walls
	o = round_poly([(.34, .50), (.34, .800), (-.34, .800), (-.34, .50)], .02, 3)
	G = np.stack([np.c_[o, np.full(len(o), z)] for z in (-.795, -1.96)], 0)
	m.add(away(sheet(G, closed_v=True, angle=50, kind=MATTE, col=0x0e0f11, name="engine.bay"), [0, .65, 0], (1, 1, 0), True))
	m.add(prism(o, .004, 0, kind=MATTE, col=0x0e0f11, name="engine.bay").move(0, 0, -.797))


def _roof(m, s):
	"""The scoop on the roof and the fin it runs into."""
	st = [(-.170, .112, 1.000, 1.112), (-.26, .120, 1.000, 1.121), (-.42, .116, .990, 1.120), (-.62, .094, .975, 1.108), (-.84, .062, .950, 1.090), (-1.04, .034, .915, 1.074), (-1.22, .016, .885, 1.062), (-1.36, .0075, .860, 1.054)]
	k = 36
	G = []
	for z, w, y0, y1 in st:
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		e = 2 / 2.8
		G.append(np.c_[w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e * np.where(np.sin(a) < 0, 1.0 + .22 * np.abs(np.sin(a)), 1.0), (y0 + y1) / 2 + (y1 - y0) / 2 * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.full(k, z)])
	from scipy.interpolate import PchipInterpolator
	zz = np.array([q[0] for q in st])
	G = PchipInterpolator(-zz, np.array(G))(-np.linspace(-.170, -1.36, 24))
	m.add(away(sheet(G, closed_v=True, angle=70, kind=ACCENT, name="roof.scoop"), [0, 1.03, 0], (1, 1, 0)))
	r0 = G[0]
	cy = r0[:, 1].mean()
	inn = lambda f, z: np.c_[r0[:, 0] * f, cy + (r0[:, 1] - cy) * f, np.full(k, z)]
	m.add(up_to(sheet(np.stack([inn(1.0, -.170), inn(.985, -.162), inn(.94, -.158), inn(.90, -.163), inn(.885, -.175), inn(.86, -.25), inn(.80, -.36)], 0), closed_v=True, angle=70, kind=CARBON, col=CF, name="roof.mouth"), [0, 0, 1]))
	pl = prism(inn(.83, 0)[:, :2], .004, 0, kind=GRILLE, col=0x26272b, name="roof.filter").move(0, 0, -.33)
	pl.UV = pl.P[:, :2] / .016
	m.add(pl)
	m.add(plate(round_poly([(-.215, 1.02), (-.215, 1.108), (-.33, 1.108), (-.33, 1.02)], .004, 2), .006, kind=CARBON, col=CF, name="roof.mouth"))
	# the fin
	z = np.linspace(-1.20, -2.090, 30)
	foot = np.array([s.ev(s.top([(0, a)]))[0, 1] for a in z]) - .012
	top = spline([(-1.20, 1.063), (-1.45, 1.050), (-1.70, 1.022), (-1.88, .982), (-1.99, .925), (-2.090, .790)], 30)
	o = np.concatenate([top, np.stack([z, foot], 1)[::-1]])
	m.add(plate(o, .013, .003, 2, kind=PAINT, name="roof.fin"))


def splitter_line(n=26):
	return spline([(0, 2.590), (.32, 2.585), (.62, 2.525), (.84, 2.390), (.980, 2.215), (1.048, 2.045), (1.058, 1.945)], n)


def _floor(m, s):
	f = splitter_line()
	o = np.concatenate([[(-x, z) for x, z in f[::-1]], f[1:]])
	back = [(1.040, 1.925), (.66, 1.920), (.62, 1.87), (.60, 1.0)]
	m.add(lay(np.concatenate([o, back, [(-x, z) for x, z in back[::-1]]]), .016, .005, 3, kind=CARBON, col=CF, name="floor.splitter").move(0, .080))
	v = np.linspace(0, s.V, 90)
	P = s.ev(np.c_[np.zeros(90), v])
	valance(m, P, P * [.985, 0, 1] + [0, .084, -.012], [0, 0, 1.2])
	zs = np.linspace(SILL[0], SILL[1], 30)
	for sx in (1, -1):
		uu = np.linspace(0, s.U, 400)
		e = s.ev(np.c_[uu, np.full(400, 0 if sx > 0 else s.V)])
		k = np.argsort(e[:, 2])
		k = k[(e[k, 2] > -2.2) & (e[k, 2] < 1.95)]
		P = np.array([[np.interp(z, e[k, 2], e[k, a]) for a in range(3)] for z in zs])
		valance(m, P, P * [1, 0, 1] + [-sx * .010, .084, 0], [0, 0, 0], name="floor.sill")
		z = np.linspace(SILL[1] - .02, SILL[0] + .03, 36)
		t = np.linspace(0, 1, 36)
		xi = np.interp(z, zs, np.abs(P[:, 0])) - .03
		xo = np.interp(t, [0, .05, .4, .75, .95, 1], [1.055, 1.090, 1.075, 1.095, 1.108, 1.075])
		m.add(strip(np.stack([sx * xi, np.full(36, .092), z], 1), np.stack([sx * xo, .088 + .010 * np.sin(t * math.pi), z], 1), .012, kind=CARBON, col=CF, name="floor.skirt"))
		for z0 in (1.045, -1.065):
			o = round_poly([(z0 + .080, .092), (z0 + .030, .190), (z0 - .050, .200), (z0 - .080, .092)], [.004, .02, .02, .004], 3)
			m.add(plate(o, .005, kind=CARBON, col=CF, name="floor.fence").move(sx * 1.088))
		o = round_poly([(2.255, .088), (2.170, .180), (1.985, .185), (1.955, .088)], [.004, .02, .02, .004], 3)
		m.add(plate(o, .005, kind=CARBON, col=CF, name="floor.fence").rot("y", sx * .32, (0, 0, 2.1)).move(sx * 1.020))
		for x, z_ in ((.075, 2.565), (.45, 2.548)):
			q = s.front([(sx * x, .160)])
			m.add(tie((sx * x, .089, z_), s.ev(q)[0] + [0, 0, .004], .0036, name="floor.stay"))
	h = [(.62, 1.92), (.62, 1.06), (.80, 1.05), (1.0, 1.03), (1.0, -.95), (.66, -1.05), (.66, -1.62)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])[::-1]
	m.add(lay(o, .016, .004, 1, kind=CARBON, col=CF, name="floor.main").move(0, .076))
	# the diffuser: long, high and wide, with tall fences
	n = 15
	t = np.linspace(0, 1, n)
	z = -1.58 - 1.05 * t
	y = .072 + .345 * t ** 1.45
	w = np.interp(t, [0, .36, .47, 1], [.665, .665, .90, .955])
	ramp = lambda dy: np.stack([np.stack([k * w, y + dy, z], 1) for k in np.linspace(1, -1, 11)], 1)
	m.add(up_to(sheet(ramp(0), kind=CARBON, col=CF, name="diffuser.under"), [0, -1, 0]))
	m.add(up_to(sheet(ramp(.007), kind=CARBON, col=CF, name="diffuser.top"), [0, 1, 0]))
	m.add(tube(np.stack([np.linspace(.955, -.955, 9), np.full(9, y[-1] + .003), np.full(9, z[-1])], 1), .006, 8, kind=CARBON, col=CF, name="diffuser.lip"))
	for x in (.16, .36, .56, .76):
		k = z <= (-1.60 if x < .62 else -2.06)
		zz, yy = z[k], y[k]
		low = np.interp(zz, [-2.63, -2.25, -1.60], [.170, .085, .070])
		o = np.concatenate([np.stack([zz, yy + .003], 1), np.stack([zz, low], 1)[::-1] + [(-.016, 0)]])
		for sx in (1, -1):
			m.add(plate(o, .006, .0012, kind=SATIN, col=0x0d0e10, name="diffuser.strake").rot("y", -sx * x * .12, (0, 0, -1.6)).move(sx * x))
	for sx in (1, -1):
		o = np.concatenate([[(-2.045, .10)], np.stack([z[7:], y[7:] + .012], 1), [(-2.645, .22), (-2.48, .100)]])
		m.add(plate(round_poly(o, .004, 2), .008, .0016, kind=SATIN, col=0x0d0e10, name="diffuser.end").move(sx * .950))


def _tail(m, s, c):
	# the open tail: a dark hollow behind a mesh, a frame, the light strip right across, the pipes high in the middle
	m.add(bucket(s, c.tail, .16, back=(0, 0, 1.0), cone=.97, kind=MATTE, col=BLACK, name="tail.dark"))
	for p in skin_mesh(s, c.tail, .055, (0, 1), .022, name="tail.mesh"):
		m.add(p)
	at = lambda q, d: (lambda uv: s.ev(uv) - s.nor(uv) * d)(s.front(np.array(q, float), back=True))
	up = [(.0, .672), (.30, .6675), (.60, .6545), (.880, .6275), (.921, .582), (.892, .515)]
	line = spline([(-x, y) for x, y in up[::-1]] + up[1:], 90)
	m.add(tube(at(line, .012), .0072, 8, kind=TAIL, col=0x500404, name="tail.blade", up=(0, 0, 1)))
	m.add(tube(at(line, .021), .0125, 8, kind=GLOSS, col=0x0a0a0c, name="tail.bladeback", up=(0, 0, 1)))
	for sx in (1, -1):
		for k in range(4): # brake lights: four slanted cells under the strip
			x = .700 + k * .050
			p = at([(sx * x, .603 - (x - .70) * .06)], .024)[0]
			q = prism(round_poly(np.array([(-.017, -.016), (.013, -.016), (.021, .016), (-.009, .016)]) * [-sx, 1], .003, 2), .012, .003, kind=TAIL, col=0x500404, name="tail.block")
			m.add(q.xf(np.diag([-1.0, 1, -1]), p))
		q = s.front([(sx * x, .560 - (x - .30) * .02) for x in np.linspace(.30, .895, 9)], back=True)
		m.add(strip(s.ev(q) - s.nor(q) * .010, s.ev(q) - s.nor(q) * .052, .006, kind=CARBON, col=CF, name="tail.fin"))
	o = round_poly([(-.245, .485), (.245, .485), (.215, .645), (-.215, .645)], .045, 6)
	z0 = s.ev(s.front([(0, .56)], back=True))[0, 2]
	m.add(prism(o, .030, .006, holes=[ellipse(.071, .071, 32) + [x, .565] for x in (.105, -.105)], seg=2, kind=CARBON, col=CF, name="tail.plate").move(0, 0, z0 + .006))
	for x in (.105, -.105):
		pipe(m, (x, .565, z0 - .070), .062, slant=.18, length=.22)
	P = s.ev(np.c_[np.full(70, s.U), np.linspace(0, s.V, 70)])
	valance(m, P, P * [.955, 0, 1] + [0, .352, .035], [0, 0, -2.0], kind=SATIN, col=0x0d0e10, name="tail.valance")
	# a crash box with the rain light through the diffuser, a tow loop
	st = [(-2.30, .080, .070), (-2.58, .070, .058), (-2.645, .062, .050), (-2.655, .052, .042)]
	G = np.stack([np.c_[rrect(2 * w, 2 * h, .02, 4), np.full(20, z)] for z, w, h in st], 0)
	G[..., 1] += .345
	m.add(away(sheet(G, closed_v=True, angle=50, kind=CARBON, col=CF, name="tail.crash"), [0, .345, 0], (1, 1, 0)))
	m.add(prism(rrect(.096, .076, .014, 4), .003, .001, kind=GLOSS, col=0x0a0a0c, name="tail.rainback").move(0, .345, -2.6565))
	for a in range(4):
		for b in range(3):
			m.add(rbox(.018, .018, .006, .003, 1, kind=TAIL, col=0x500404, name="tail.rain").move(-.033 + a * .022, .323 + b * .022, -2.659))
	m.add(tow_loop((.42, .405, -2.50), (0, -.10, -1), name="tail.tow"))


def _wing(m, s):
	"""The plane with its end plates on the bone FLAP; the pylons and the rams stay with the car."""
	W = 1.90
	y, z = PIVOT[1], PIVOT[2]
	Q = Model()
	Q.add(wing(W, .400, .105, .075, 22, kind=CARBON, col=CF, name="wing.main").rot("x", .07).move(0, y + .016, z + .060))
	e = np.array([0, y + .016, z + .060]) + rot("x", .07) @ np.array([0, 0, -.400])
	Q.add(rbox(W, .016, .0035, .001, 1, kind=CARBON, col=CF, name="wing.gurney").rot("x", .07).move(0, e[1] + .010, e[2] + .002))
	o = round_poly([(z + .085, y - .035), (z + .080, y + .050), (z - .010, y + .098), (z - .345, y + .100), (z - .370, y - .020), (z - .270, y - .085), (z + .020, y - .085)], [.04, .05, .05, .02, .04, .05, .05], 6)
	for sx in (1, -1):
		Q.add(plate(o, .010, .003, 2, kind=ACCENT, name="wing.end").move(sx * (W / 2 + .005)))
		for a, b in ((z + .02, y + .012), (z - .14, y + .010), (z - .28, y + .022)):
			Q.add(bolt((sx * (W / 2 + .010), b, a), (sx, 0, 0), .012, .004, 10, name="wing.bolt"), lod=1)
		# the hinge's ear under the plane, the ram's ear behind it
		Q.add(plate(round_poly([(z + .030, y + .004), (z - .030, y - .022), (z - .050, y + .006), (z + .045, y + .018)], .008, 3), .030, .003, kind=SATIN, col=0x2b2d31, name="wing.ear").move(sx * .40))
	for p in Q.parts:
		m.add(p, bone=FLAP)
	for sx in (1, -1):
		a, b = s.ev(s.top([(sx * .40, -2.03)]))[0], s.ev(s.top([(sx * .40, -2.27)]))[0]
		p = round_poly([(-2.030, a[1] - .02), (-2.110, .90), (-2.165, y - .012), (-2.200, y + .012), (-2.232, y - .012), (-2.225, .90), (-2.270, b[1] - .02)], [0, .12, .02, .02, .02, .12, 0], 6)
		for dx in (-.022, .022):
			m.add(plate(p, .009, .003, 2, kind=CARBON, col=CF, name="wing.pylon").move(sx * .40 + dx))
		m.add(cyl(.011, .072, 14, .002, "x", kind=METAL, col=0xb9bdc4, name="wing.pivot").move(sx * .40, y, z))
		m.add(rbox(.080, .010, .28, .004, 2, kind=SATIN, col=0x2b2d31, name="wing.foot").rot("x", math.atan2(b[1] - a[1], .24)).move(sx * .40, (a[1] + b[1]) / 2 + .003, -2.15))
		# the ram that lifts it (its rod disappears under the plane)
		m.add(tube([(sx * .40, b[1] + .01, -2.300), (sx * .40, .925, -2.300)], .015, 12, kind=SATIN, col=0x15161a, name="wing.ram"))
		m.add(tube([(sx * .40, .92, -2.300), (sx * .40, y - .010, -2.300)], .0075, 10, kind=METAL, col=0xd5d8dd, name="wing.ram"))


def _small(m, s, c):
	def at(x, z):
		uv = s.top([(x, z)])
		return s.ev(uv)[0], s.nor(uv)[0]
	def side_at(z, y, sx):
		uv = s.side([(z, y)], sx)
		return s.ev(uv)[0], s.nor(uv)[0]
	for sx in (1, -1):
		foot = at(sx * .765, .425)[0]
		mirror(m, np.array([sx * .815, .712, .445]), foot, sx, .078, .038, .24, ACCENT, (1, 1, 1))
		F, p = lie(s, s.top([(sx * .765, .425)])[0])
		m.add(prism(rrect(.040, .090, .016, 4), .006, .002, kind=SATIN, col=0x0c0d10, name="mirror.foot").xf(F, p + F[:, 2] * .001))
		for x, z in ((.16, 1.330), (.47, 1.265), (.70, 1.170), (.62, -.905), (.44, -.830), (.45, -2.25), (.70, -2.15)):
			p, n = at(sx * x, z)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		for z, y in ((2.03, .270), (-2.05, .60), (-2.24, .72), (1.03, .22), (-1.02, .24)):
			p, n = side_at(z, y, sx)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		for x, z in ((.50, 1.330), (.52, -.880)):
			p, n = at(sx * x, z)
			m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		# the door's handle: a flap in the shoulder
		uv = s.side([(-.36, .500)], sx)
		F, p = lie(s, uv[0], (0, 0, 1))
		m.add(prism(rrect(.030, .120, .014, 5), .004, .0014, bottom=False, kind=SATIN, col=0x0c0d10, name="small.handle").xf(F, p + F[:, 2] * .001), lod=0)
	p, n = at(.565, -1.02)
	m.add(filler(p, n, .042, name="small.filler"), lod=0)
	m.add(tow_loop((.045, .120, 2.50), (0, -.05, 1), name="small.tow"))
	for x, z, h in ((-.20, -.62, .16), (.20, -.62, .055)):
		p, n = at(x, z)
		m.add(cyl(.013, .012, 14, .003, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .004, p[2]))
		m.add(tube([p, p + [0, h * .95, -h * .32]], [.0032, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))


# ---- the wheels

def face(W, rr, side):
	"""Ten thin blades, swept against the way it turns, in one forged piece; a line in the car's colour on the lip."""
	h = W / 2
	ro = rr - .0085
	r1 = rr - .026
	holes = []
	for i in range(10):
		a = i * 2 * math.pi / 10
		q = polar([(.072, 7.5), (.120, 9.0), (.180, 13.0), (r1, 17.5), (r1 + .001, 26), (r1, 36 + 4.5), (.180, 36 + 1.2), (.120, 36 - 1.0), (.072, 36 - 7.5 + 1.5)], a)
		holes.append(round_poly(q, [.008, .02, .02, .008, 0, .008, .02, .02, .008], 3))
	deep = .034 if W > .4 else .020
	dish = lambda r: h - .040 - deep * np.clip((ro - r) / (ro - .06), 0, 1) ** 1.5
	q = dished(ellipse(ro, ro, 60), holes, .030, .004, dish, [.10, .15, .20], seg=1, kind=BRUSHED, col=0x1d1f23, name="wheel.face")
	x = h - .0145
	ring = up_to(lathe([(x, rr - .0032), (x, rr + .0030)], 60, "x", kind=PAINT, name="wheel.line"), [1, 0, 0])
	return [q, ring, cyl(.045, .026, 28, .004, "x", kind=SATIN, col=0x34363b, name="wheel.hub").move(h - .058)]


def car_wheels(m):
	for i, (q, r, w, f) in enumerate(vb.WHEELS):
		wheel(m, np.array(q), r, w, f, i, face, 0xffc21a, 0x24262b)

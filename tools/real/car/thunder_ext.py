"""thunder_ext.py: the outside of the Thunder: skin and glass, lamps, grilles, splitter, skirts, floor, diffuser, wheel houses, the wing,
mirrors, pipes, wheels, small things."""
import math
import numpy as np
from lib import *
import surf
import cabin
import wheels
import atlas
import thunder_body as tb
from racer_body import arc, densify, both
from pieces import *
from thunder_kit import *

SILL = [-1.04, 1.10] # (between the wheels)


def exterior(m, s, c):
	_skins(m, s, c)
	_glass(m, s, c)
	_front(m, s, c)
	_floor(m, s)
	_wells(m, s)
	_tail(m, s, c)
	_wing(m, s)
	_mirrors(m, s)
	_small(m, s, c)


def _skins(m, s, c):
	for p in surf.trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", tol=.0010, hmin=.016, hmax=.095, edge_tol=.0004, edge_hmax=.05, flange=.014):
		m.add(p)
	for uv, w, closed in c.gaps:
		gap_back(m, s, uv, closed)
	# the bonnet's outlets, the fenders' and the gills behind the front wheels, each over a dark box
	for i, sx in enumerate((1, -1)):
		top = lambda q, sx=sx: s.top(np.asarray(q) * [sx, 1])
		side = lambda q, sx=sx: s.side(q, sx)
		for uv, A, B, n in ((c.vent[i], [(.165, 1.23), (.135, 1.72)], [(.375, 1.17), (.395, 1.66)], 8), (c.vent2[i], [(.19, .71), (.18, .90)], [(.39, .69), (.40, .87)], 4), (c.fender[i], [(.785, 1.37), (.785, 1.71)], [(.955, 1.37), (.945, 1.69)], 7)):
			m.add(slats(s, top, A[::-1], B[::-1], n, name="body.louvre", depth=.026))
			m.add(bucket(s, uv, .055, back=(0, -1, 0), cone=.96, kind=MATTE, col=BLACK, name="shell.box"))
		m.add(slats(s, side, [(1.065, .355), (.985, .640)][::-1], [(.865, .325), (.80, .610)][::-1], 5, name="body.gill", depth=.040, over=.35))
		m.add(bucket(s, c.gill[i], .075, back=(-sx, 0, -.35), cone=.92, kind=MATTE, col=BLACK, name="shell.box"))
		m.add(slats(s, side, [(-2.02, .57), (-2.005, .415)], [(-2.165, .63), (-2.135, .43)], 4, name="body.gill", depth=.030, over=.3))
		m.add(bucket(s, c.slot[i], .06, back=(-sx, 0, .3), cone=.92, kind=MATTE, col=BLACK, name="shell.box"))


def _glass(m, s, c):
	for uv, nm in [(c.screen, "screen")] + [(q, "window") for q in c.door + c.quarter] + [(c.rear, "window.rear")]:
		cabin.window(m, s, uv, band=.030 if nm == "screen" else .020, name=nm)
	# the sliding pane in the driver's window: a frame on the plastic, its catch
	for i, sx in enumerate((1, -1)):
		uv = s.side(densify(round_poly([(-.36, .905), (-.36, 1.012), (-.60, 1.045), (-.60, .905)], .02, 4), .02), sx)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P + N * .001, .0045, 6, closed=True, kind=SATIN, col=0x101113, name="window.slider"), lod=2)
		p = s.side([(-.385, .955)], sx)
		m.add(cyl(.010, .008, 12, .002, "z", kind=SATIN, col=0x15161a, name="window.catch").xf(frame(s.nor(p)[0]), s.ev(p)[0] + s.nor(p)[0] * .004))
		# a scoop in the rear quarter's window
		q = s.side([(-1.03, .965)], sx)
		F = frame(s.nor(q)[0])
		sc = mesh_sdf(lambda P: np.maximum(sd_ellipsoid(P, (0, 0, 0), (.060, .028, .026)), -sd_ellipsoid(P, (.045, 0, .004), (.050, .021, .018))), (-.07, -.035, .0), (.07, .035, .03), .0045, 260, kind=SATIN, col=0x15161a, name="window.scoop")
		m.add(sc.xf(F @ np.diag([1, 1, 1.0]) @ (np.eye(3) if sx < 0 else np.diag([-1.0, -1, 1])), s.ev(q)[0]))
	cabin.wiper(m, s, (-.43, .290), (.02, .300), .56)


def _front(m, s, c):
	# the grille: a deep dark throat, a mesh, one blade across it, the radiator far in
	m.add(bucket(s, c.grille, .20, back=(0, .05, -1.0), cone=.90, kind=MATTE, col=0x0b0b0d, name="front.throat"))
	for p in skin_mesh(s, c.grille, .045, (0, 1), .024, col=0x34363b, name="front.mesh"):
		m.add(p)
	xs = np.linspace(-.545, .545, 31)
	uv = s.front(np.c_[xs, np.full(31, .322)])
	P, N = s.ev(uv), s.nor(uv)
	bl = strip(P - N * .004 + [0, .007, 0], P - N * .052 + [0, -.002, 0], .009, kind=GLOSS, col=0x0c0d10, name="front.blade")
	m.add(bl)
	for x in (-.27, .27):
		q = s.front([(x, .24), (x, .33), (x * .985, .42)])
		a = s.ev(q)
		m.add(strip(a - s.nor(q) * .010, a - s.nor(q) * .050, .006, kind=GLOSS, col=0x0c0d10, name="front.blade"))
	for i, sx in enumerate((1, -1)):
		m.add(bucket(s, c.corner[i], .11, back=(0, .05, -1.0), cone=.80, kind=MATTE, col=0x0c0d0f, name="front.duct"))
		for p in skin_mesh(s, c.corner[i], .040, (0, 1), .020, col=0x2c2e33, name="front.mesh"):
			m.add(p)
		q = s.front(np.array([(.668, .305), (.76, .310), (.86, .312), (.948, .312)]) * [sx, 1])
		m.add(strip(s.ev(q) - s.nor(q) * .002, s.ev(q) - s.nor(q) * .042, .006, kind=CARBON, col=CF, name="front.blade"))
		# the lamp: black housing, two lenses side by side, a light line under them that turns up at its end, a clear cover
		m.add(bucket(s, c.lamp[i], .14, back=(-sx * .10, -.06, -1.0), cone=.86, kind=SATIN, col=0x0c0d0f, name="lamp.housing"))
		d = norm(np.array([sx * .12, -.02, 1.0]))
		for x, y, r in ((.700, .530, .031), (.800, .520, .031)):
			p = s.ev(s.front([(sx * x, y)]))[0] - [0, 0, .062]
			m.add(projector(p, d, r, name="lamp.unit"))
			m.add(tube([p + d * .006, p - d * .10], r * 1.18, 20, kind=SATIN, col=0x1a1b1e, name="lamp.barrel"))
		path = spline([(.575, .557), (.640, .511), (.76, .492), (.885, .475), (.925, .497), (.900, .535)], 44) * [sx, 1]
		uv = s.front(path)
		P, N = s.ev(uv), s.nor(uv)
		m.add(tube(P - N * .013, .0050, 8, kind=HEAD, col=0xffffff, name="lamp.drl", up=(0, 0, 1)))
		m.add(tube(P - N * .020, .0085, 8, kind=SATIN, col=0x1a1b1e, name="lamp.drlback", up=(0, 0, 1)))
		m.add(lens(s, c.lamp[i], name="lamp.lens"))
		# dive planes at the corner
		m.add(canard(s, sx, (2.13, .245), (1.985, .320), .055, name="front.canard"))
		m.add(canard(s, sx, (2.115, .395), (1.975, .465), .045, name="front.canard"))
	# the emblem over the grille
	badge(m, s, s.front([(0, .505)])[0], .092, .092, atlas_sign("bolt"), r=.5)


def atlas_sign(k):
	"""The Thunder's own signs in the atlas' free region (thunder.py draws them)."""
	x0, y0 = 1024, 456
	return {"bolt": atlas.reg(x0 + 4, y0 + 4, x0 + 176, y0 + 176), "name": atlas.reg(x0 + 184, y0 + 4, x0 + 640, y0 + 92), "bars": atlas.reg(x0 + 184, y0 + 96, x0 + 640, y0 + 176),
		"v8": atlas.reg(x0 + 648, y0 + 4, x0 + 824, y0 + 92), "driver": atlas.reg(x0 + 648, y0 + 96, x0 + 1016, y0 + 136)}[k]


def splitter_line(n=26):
	return spline([(0, 2.600), (.32, 2.590), (.62, 2.540), (.84, 2.435), (.985, 2.285), (1.055, 2.115), (1.070, 1.985)], n)


def _floor(m, s):
	f = splitter_line()
	o = np.concatenate([[(-x, z) for x, z in f[::-1]], f[1:]])
	back = [(1.045, 1.960), (.66, 1.950), (.62, 1.90), (.60, 1.0)]
	m.add(lay(np.concatenate([o, back, [(-x, z) for x, z in back[::-1]]]), .018, .006, 3, kind=CARBON, col=CF, name="floor.splitter").move(0, .088))
	m.add(lay(densify(round_poly([(0, 2.545), (-.58, 2.495), (-.86, 2.36), (-.82, 2.32), (-.55, 2.43), (0, 2.475), (.55, 2.43), (.82, 2.32), (.86, 2.36), (.58, 2.495)], .03, 3), .1), .006, 0, kind=MATTE, col=0x6b5a3e, name="floor.plank").move(0, .0765))
	# from the skin's lower edge to the floor: round the nose, along the sills, round the tail
	v = np.linspace(0, s.V, 90)
	P = s.ev(np.c_[np.zeros(90), v])
	valance(m, P, P * [.985, 0, 1] + [0, .092, -.012], [0, 0, 1.2])
	zs = np.interp(np.linspace(0, 1, 26), [0, 1], SILL)
	for sx in (1, -1):
		uu = np.linspace(0, s.U, 400)
		e = s.ev(np.c_[uu, np.full(400, 0 if sx > 0 else s.V)])
		k = np.argsort(e[:, 2])
		k = k[(e[k, 2] > -2.2) & (e[k, 2] < 1.95)]
		P = np.array([[np.interp(z, e[k, 2], e[k, a]) for a in range(3)] for z in zs])
		valance(m, P, P * [1, 0, 1] + [-sx * .010, .092, 0], [0, 0, P[:, 2].mean()], name="floor.sill")
		# the skirt: a blade along the sill, its ends turned up, with a groove
		z = np.linspace(SILL[1] - .02, SILL[0] + .03, 34)
		t = np.linspace(0, 1, 34)
		xi = np.interp(z, zs, np.abs(P[:, 0])) - .03
		w = np.interp(t, [0, .04, .5, .95, 1], [.045, .095, .105, .100, .040])
		a = np.stack([sx * xi, np.full(34, .100), z], 1)
		b = np.stack([sx * np.minimum(xi + w, 1.108), .096 + .012 * np.sin(t * math.pi), z], 1)
		m.add(strip(a, b, .012, kind=CARBON, col=CF, name="floor.skirt"))
		ee = b + [0, .014, 0]
		m.add(strip(b + [sx * -.003, -.004, 0], ee + [sx * .004, 0, 0], .006, kind=CARBON, col=CF, name="floor.skirt"))
		for z0, lean in ((1.075, .10), (-1.005, -.10)): # fins at the ends
			x = np.interp(z0, zs, np.abs(P[:, 0])) + .050
			o = round_poly([(z0 + .075, .100), (z0 + .035, .190), (z0 - .045, .190), (z0 - .075, .100)], [.004, .02, .02, .004], 3)
			m.add(plate(o, .005, kind=CARBON, col=CF, name="floor.fence").move(sx * min(x, 1.104)))
		# splitter's end plates and stays
		o = round_poly([(2.31, .096), (2.24, .190), (2.02, .190), (2.00, .096)], [.004, .02, .02, .004], 3)
		m.add(plate(o, .005, kind=CARBON, col=CF, name="floor.fence").rot("y", sx * .30, (0, 0, 2.15)).move(sx * 1.035))
		for x, z in ((.22, 2.565), (.56, 2.525)):
			q = s.front([(sx * x, .200)])
			m.add(tie((sx * x, .097, z), s.ev(q)[0] + [0, 0, .004], .0036, name="floor.stay"))
	# the floor
	h = [(.62, 1.95), (.62, 1.06), (.80, 1.05), (1.0, 1.03), (1.0, -.92), (.60, -.985), (.60, -1.86)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])[::-1]
	m.add(lay(o, .016, .004, 1, kind=CARBON, col=CF, name="floor.main").move(0, .084))
	# the diffuser: a ramp between the wheels, wider behind them
	n = 12
	t = np.linspace(0, 1, n)
	z = -1.82 - .66 * t
	y = .080 + .225 * t ** 1.4
	w = np.interp(t, [0, .10, .24, 1], [.60, .60, .86, .90])
	ramp = lambda dy: np.stack([np.stack([k * w, y + dy, z], 1) for k in np.linspace(1, -1, 9)], 1)
	m.add(up_to(sheet(ramp(0), kind=CARBON, col=CF, name="diffuser.under"), [0, -1, 0]))
	m.add(up_to(sheet(ramp(.007), kind=CARBON, col=CF, name="diffuser.top"), [0, 1, 0]))
	m.add(tube(np.stack([np.linspace(.90, -.90, 9), np.full(9, y[-1] + .003), np.full(9, z[-1])], 1), .006, 8, kind=CARBON, col=CF, name="diffuser.lip"))
	for x in (.13, .40, .62, .78):
		k = z <= (-1.84 if x < .6 else -2.0)
		zz, yy = z[k], y[k]
		low = np.interp(zz, [-2.48, -2.1, -1.82], [.165, .100, .078])
		o = np.concatenate([np.stack([zz, yy + .003], 1), np.stack([zz, low], 1)[::-1] + [(-.014, 0)]])
		for sx in (1, -1):
			m.add(plate(o, .006, .0012, kind=SATIN, col=0x0d0e10, name="diffuser.strake").rot("y", -sx * x * .14, (0, 0, -1.82)).move(sx * x))
	for sx in (1, -1):
		o = np.concatenate([[(-1.975, .10)], np.stack([z[4:], y[4:] + .010], 1), [(-2.50, .20), (-2.36, .105)]])
		m.add(plate(round_poly(o, .004, 2), .008, .0016, kind=SATIN, col=0x0d0e10, name="diffuser.end").move(sx * .895))


def _wells(m, s):
	for sx in (1, -1):
		well(m, s, sx, arc(tb.FRONT, .436, -36, 216, 34, .424), tb.FRONT, .555)
		well(m, s, sx, arc(tb.REAR, .470, -34, 214, 34, .454), tb.REAR, .585)


def _tail(m, s, c):
	for i, sx in enumerate((1, -1)):
		# the lamp: a black pocket with a light line round it and a block of diodes, a clear cover
		m.add(bucket(s, c.taillamp[i], .070, back=(0, 0, 1.0), cone=.94, kind=GLOSS, col=0x08080a, name="tail.pocket"))
		at = lambda q, d, sx=sx: (lambda uv: s.ev(uv) - s.nor(uv) * d)(s.front(np.array(q, float) * [sx, 1], back=True))
		line = spline([(.500, .757), (.66, .737), (.80, .714), (.925, .697), (.945, .735), (.880, .772), (.70, .789), (.500, .800)], 60)
		m.add(tube(at(line, .014), .0058, 8, kind=TAIL, col=0x500404, name="tail.blade", up=(0, 0, 1)))
		m.add(tube(at(line, .021), .0095, 8, kind=GLOSS, col=0x0a0a0c, name="tail.bladeback", up=(0, 0, 1)))
		for k in range(5):
			x = .575 + k * .062
			y = .7705 - (x - .575) * .085
			p = at([(x, y)], .030)[0]
			m.add(rbox(.050, .028, .014, .004, 1, kind=TAIL, col=0x500404, name="tail.block").move(*p))
		m.add(lens(s, c.taillamp[i], name="tail.lens"))
		# the bumper's corner: an outlet with a mesh behind two fins
		m.add(bucket(s, c.bumper[i], .07, back=(0, 0, 1.0), cone=.94, kind=MATTE, col=BLACK, name="tail.dark"))
		for p in skin_mesh(s, c.bumper[i], .034, (0, 1), .018, name="tail.mesh"):
			m.add(p)
		for k in (.33, .66):
			a, b = [np.array(tb.BUMPER[q]) for q in (0, 1)], [np.array(tb.BUMPER[q]) for q in (3, 2)]
			q = s.front([((a[0] * (1 - k) + a[1] * k) * (1 - t_) + (b[0] * (1 - k) + b[1] * k) * t_) * [sx, 1] for t_ in np.linspace(-.02, 1.02, 7)], back=True)
			m.add(strip(s.ev(q) - s.nor(q) * .001, s.ev(q) - s.nor(q) * .036, .007, kind=GLOSS, col=0x0a0a0c, name="tail.fin"))
	# the outlet over the pipes: mesh, a rain light in its middle
	m.add(bucket(s, c.tailmesh, .09, back=(0, 0, 1.0), cone=.95, kind=MATTE, col=BLACK, name="tail.dark"))
	for p in skin_mesh(s, c.tailmesh, .020, (0, 1), .018, name="tail.mesh"):
		m.add(p)
	uv = s.front([(0, .605)], back=True)
	F, p = lie(s, uv[0], (0, 1, 0))
	m.add(prism(rrect(.150, .066, .012, 4), .020, .003, kind=GLOSS, col=0x0a0a0c, name="tail.rainback").xf(F, p - F[:, 2] * .012))
	for a in range(6):
		for b in range(2):
			m.add(rbox(.018, .020, .006, .003, 1, kind=TAIL, col=0x500404, name="tail.rain").xf(F, p + F @ np.array([-.0575 + a * .023, -.012 + b * .024, -.001])))
	# four pipes in a dark recess
	m.add(bucket(s, c.pipes, .16, back=(0, 0, 1.0), cone=.95, kind=MATTE, col=0x0a0a0b, name="tail.dark"))
	for x in (.16, .30, -.16, -.30):
		pipe(m, (x, .425, -2.425), .048, slant=-.25)
		m.add(tube([(x + .0545 * math.cos(a), .425 + .0545 * math.sin(a), -2.350) for a in np.arange(24) / 24 * 2 * math.pi], .005, 6, closed=True, kind=METAL, col=0x55585e, name="exhaust.ring"))
	# from the hem in to the diffuser
	P = s.ev(np.c_[np.full(70, s.U), np.linspace(0, s.V, 70)])
	valance(m, P, P * [.94, 0, 1] + [0, .285, .045], [0, 0, -2.0], kind=SATIN, col=0x0d0e10, name="tail.valance")
	m.add(tow_loop((-.52, .300, -2.40), (0, -.10, -1), name="tail.tow"))


def _wing(m, s):
	W = 1.94
	y, z = 1.262, -2.035
	m.add(wing(W, .335, .115, .080, 20, kind=CARBON, col=CF, name="wing.main").rot("x", .09).move(0, y, z))
	m.add(wing(W, .150, .11, .07, 14, kind=CARBON, col=CF, name="wing.flap").rot("x", .48).move(0, y + .055, z - .318))
	e = np.array([0, y + .055, z - .318]) + rot("x", .48) @ np.array([0, .0, -.150])
	m.add(rbox(W, .015, .0035, .001, 1, kind=CARBON, col=CF, name="wing.gurney").rot("x", .48).move(0, e[1] + .009, e[2] + .003))
	o = round_poly([(-1.965, 1.155), (-1.960, 1.290), (-2.060, 1.395), (-2.500, 1.400), (-2.520, 1.180), (-2.400, 1.095), (-2.060, 1.095)], [.05, .06, .06, .02, .04, .06, .05], 6)
	slots = [round_poly([(-2.13 - i * .060, 1.380), (-2.165 - i * .060, 1.380), (-2.185 - i * .060, 1.338), (-2.15 - i * .060, 1.338)], .008, 3) for i in range(3)]
	for sx in (1, -1):
		m.add(plate(o, .011, .003, 2, holes=slots, kind=PAINT, name="wing.end").move(sx * (W / 2 + .006)))
		m.add(plate(offset_loop(o[::-1] if _cw(o) else o, -.004), .002, 0, holes=slots, kind=CARBON, col=CF, name="wing.endin").move(sx * (W / 2 - .001)))
		for a, b in ((-2.10, 1.262), (-2.30, 1.270), (-2.40, 1.330)):
			m.add(bolt((sx * (W / 2 + .0115), b, a), (sx, 0, 0), .012, .004, 10, name="wing.bolt"), lod=1)
		# tall mounts: from the deck forward of the wing, up and over its leading edge (it hangs from above)
		yd = .905
		p = round_poly([(-1.835, yd - .03), (-1.875, 1.10), (-1.960, 1.300), (-2.060, 1.352), (-2.250, 1.342), (-2.262, 1.306), (-2.110, 1.296), (-2.022, 1.240), (-1.992, 1.10), (-2.030, yd - .03)],
			[0, .12, .10, .06, .012, .012, .05, .06, .10, 0], 6)
		m.add(plate(p, .013, .004, 2, holes=[round_poly([(-1.905, .985), (-1.915, 1.10), (-1.955, 1.10), (-1.965, .985)], .014, 4)], kind=CARBON, col=CF, name="wing.neck").move(sx * .44))
		a, b = s.ev(s.top([(sx * .44, -1.835)]))[0], s.ev(s.top([(sx * .44, -2.035)]))[0]
		m.add(rbox(.040, .010, .245, .004, 2, kind=METAL, col=0x55585e, name="wing.foot").rot("x", math.atan2(b[1] - a[1], .2)).move(sx * .44, (a[1] + b[1]) / 2 + .003, -1.935))
		for q in (-1.83, -1.93, -2.04):
			for dx in (-.0135, .0135):
				yy = np.interp(-q, [1.835, 2.035], [a[1], b[1]])
				m.add(bolt((sx * .44 + dx, yy + .008, q), (0, 1, 0), .010, .004, 8, name="wing.bolt"), lod=1)
		for q in (-2.10, -2.19):
			m.add(bolt((sx * (.44 + .0065), 1.325, q), (sx, 0, 0), .012, .003, 10, name="wing.bolt"), lod=1)


def _cw(o):
	return np.sum(o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1]) < 0


def mirror(m, c, foot, sx, w=.092, h=.052, yaw=.20, kind=GLOSS, col=0x0c0d10, name="mirror"):
	"""A door mirror: a rounded shell open to the back, its glass, two thin stays."""
	k = 32
	def ring(a_, b_, z, dy=0.0):
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		e = 2 / 3.4
		return np.c_[a_ * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e, dy + b_ * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.full(k, z)]
	r = [ring(w * f, h * g, z, dy) for f, g, z, dy in ((.05, .06, .085, -.006), (.42, .42, .074, -.005), (.72, .74, .050, -.002), (.93, .94, .016, 0), (1, 1, -.020, 0), (1.0, 1.0, -.046, 0), (.985, .97, -.052, 0), (.945, .91, -.051, 0), (.935, .89, -.042, 0))]
	T = rot("y", sx * yaw) @ rot("x", -.04)
	sh = sheet(np.stack(r, 0), closed_v=True, angle=70, kind=kind, col=col, name=name + ".shell")
	if sh.N[:, 2][sh.P[:, 2] > .05].mean() < 0:
		sh.flip()
	m.add(sh.xf(T, c))
	m.add(prism(ring(w * .935, h * .89, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, name=name + ".glass").move(0, 0, -.043).xf(T, c))
	for dz, dy in ((.018, -.012), (-.022, -.012)):
		p = spline([foot + [0, -.008, dz * 1.5], foot + [sx * .030, .022, dz * 1.4], c + T @ np.array([-sx * w * .55, dy - h * .80, dz]), c + T @ np.array([-sx * w * .40, dy - h * .45, dz])], 12)
		m.add(tube(p, np.linspace(.0085, .0065, 12), 10, kind=kind, col=col, name=name + ".arm"))


def _mirrors(m, s):
	for sx in (1, -1):
		uv = s.side([(.105, .770)], sx)
		foot = s.ev(s.top([(sx * .855, .10)]))[0]
		mirror(m, np.array([sx * 1.010, .935, .115]), foot, sx)
		F, p = lie(s, s.top([(sx * .855, .10)])[0])
		m.add(prism(rrect(.050, .090, .018, 4), .006, .002, kind=GLOSS, col=0x0c0d10, name="mirror.foot").xf(F, p + F[:, 2] * .001))


def _small(m, s, c):
	def at(x, z):
		uv = s.top([(x, z)])
		return s.ev(uv)[0], s.nor(uv)[0]
	def side_at(z, y, sx):
		uv = s.side([(z, y)], sx)
		return s.ev(uv)[0], s.nor(uv)[0]
	# bonnet pins, quick fasteners
	for sx in (1, -1):
		for x, z in ((.33, 2.03), (.46, .60)):
			p, n = at(sx * x, z)
			pin(m, p, n)
		for x, z in ((.575, 1.85), (.575, 1.10), (.60, .75), (.62, -1.90), (.62, -2.15)):
			p, n = at(sx * x, z)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		for z, y in ((2.06, .30), (2.00, .40), (-1.96, .59), (-2.16, .74), (1.20, .22), (-1.0, .24)):
			p, n = side_at(z, y, sx)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		p, n = at(sx * .30, -2.17)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		# the door's pull: a flush handle
		uv = s.side([(-.735, .735)], sx)
		F, p = lie(s, uv[0], (0, 0, 1))
		m.add(prism(rrect(.040, .150, .017, 5), .004, .0014, bottom=False, kind=GLOSS, col=0x0c0d10, name="small.handle").xf(F, p + F[:, 2] * .001), lod=0)
		m.add(prism(rrect(.022, .085, .010, 5), .004, .0014, bottom=False, kind=METAL, col=0x8d9096, name="small.handle").xf(F, p + F[:, 2] * .003 + F[:, 1] * .02), lod=1)
		# air jacks' sockets
		p, n = side_at(.35, .215, sx)
	# fuel: two couplings side by side on the left hip
	for dz in (0, -.0):
		p, n = side_at(-1.03, .802, 1)
		m.add(filler(p, n, .046, name="small.filler"), lod=0)
	p, n = side_at(-1.03, .802, -1)
	m.add(filler(p, n, .032, 0x7b1a1a, name="small.vent"), lod=0)
	m.add(tow_loop((.40, .150, 2.44), (0, -.05, 1), name="small.tow"))
	# the roof: an escape hatch's outline is a gap (Cuts); aerials; an air scoop for the driver
	for x, z, h in ((-.16, -.93, .20), (.0, -1.0, .10), (.16, -.93, .06)):
		p, n = at(x, z)
		m.add(cyl(.014, .012, 14, .003, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .004, p[2]))
		m.add(tube([p, p + [0, h * .95, -h * .32]], [.0032, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))
	p, n = at(0, -.42)
	sc = mesh_sdf(lambda q: np.maximum(np.maximum(sd_ellipsoid(q, (0, -.004, -.05), (.105, .046, .135)), -sd_box(q, (0, .012, .08), (.075, .014, .10), .010)), -q[:, 1] - .012), (-.13, -.02, -.20), (.13, .06, .10), .0075, 900, kind=CARBON, col=CF, name="small.scoop")
	m.add(sc.move(*p))
	m.add(rbox(.140, .024, .004, .001, 1, kind=MATTE, col=BLACK, name="small.scoop").move(0, p[1] + .013, p[2] - .012))


# ---- the wheels

def face(W, rr, side):
	"""Five spokes that fork towards the rim, dished to the hub, in one forged piece."""
	h = W / 2
	ro = rr - .0085
	r1 = rr - .030
	holes = []
	for i in range(5):
		a = i * 2 * math.pi / 5 + math.pi / 2
		big = polar([(.080, 17), (.135, 8.6), (r1 * .80, 12.5), (r1, 18), (r1 + .002, 27), (r1 + .002, 36), (r1 + .002, 45), (r1, 54), (r1 * .80, 59.5), (.135, 63.4), (.080, 55), (.074, 36)], a)
		holes.append(round_poly(big, [.012, .02, .02, .010, 0, 0, 0, .010, .02, .02, .012, .02], 4))
		holes.append(round_poly(polar([(rr * .60, 0), (r1, 8.6), (r1 + .001, 0), (r1, -8.6)], a), [.006, .008, 0, .008], 4))
	deep = .030 if W > .4 else .022
	dish = lambda r: h - .040 - deep * np.clip((ro - r) / (ro - .06), 0, 1) ** 1.6 + .016 * np.clip((r - r1 + .02) / .03, 0, 1) * 0
	q = dished(ellipse(ro, ro, 60), holes, .028, .0045, dish, [.10, .145, .19, .23], seg=1, kind=BRUSHED, col=0x5a5f69, name="wheel.face")
	return [q, cyl(.047, .026, 28, .004, "x", kind=SATIN, col=0x24262b, name="wheel.hub").move(h - .058)]


def car_wheels(m):
	for i, (q, r, w, f) in enumerate(tb.WHEELS):
		wheel(m, np.array(q), r, w, f, i, face, 0xffc21a, 0x5a5f69)

"""racer_ext.py: the outside of the Racer: skin, shells, floor, splitter, diffuser, lamps, wing, roll structure, small things."""
import math
import numpy as np
from lib import *
import surf
import racer_body as rb
from pieces import *


def exterior(m, s, c):
	_skins(m, s, c)
	_front(m, s, c)
	_floor(m, s)
	_channel(m, s)
	_tail(m, s)
	_rear_wing(m, s)
	_roll(m, s)
	_mirrors(m, s)
	_screen(m, s, c)
	_small(m, s, c)


def _skins(m, s, c):
	m.add(rb.panels(s, c))
	big = rb.both(lambda x: rb.front_arch(s, x, .012)) + rb.both(lambda x: rb.rear_arch(s, x, .012)) + [rb.cockpit(s, .004)]
	op = c.louvre_f + c.louvre_r + c.lamp + c.duct + [c.nose]
	# the underside of the panels, seen from the wheel wells and through the openings
	for p in surf.trim(s, holes=c.holes(), flange=None, tol=.0012, hmin=.03, hmax=.10, edge_hmax=.08, edge_tol=.001, offset=-.013, kind=MATTE, col=0x101114, name="shell.under"):
		m.add(p.flip())
	# a dark skin under the panels: what the gaps and vents show
	for p in surf.trim(s, holes=big + op, flange=None, tol=.0014, hmin=.035, hmax=.11, edge_hmax=.08, edge_tol=.001, offset=-.045, kind=MATTE, col=BLACK, name="shell.inner"):
		m.add(p)
	# louvres
	for i, sx in enumerate((1, -1)):
		m.add(louvres(s, sx, .735, .945, 1.27, 1.65, 7, name="body.louvre"))
		m.add(louvres(s, sx, .745, .96, -1.63, -1.24, 7, name="body.louvre"))
		m.add(louvres(s, sx, .70, .885, -.47, -.05, 6, shear=.25, name="body.louvre", kind=CARBON, col=CF))
		m.add(louvres(s, sx, .075, .285, -2.08, -1.74, 6, name="body.louvre", kind=CARBON, col=CF))
	# a carbon lip round the cockpit
	uv = surf.tidy(s, rb.cockpit(s, .0), .0002, .02)
	P, N = s.ev(uv), s.nor(uv)
	o = norm(np.cross(norm(np.roll(P, -1, 0) - np.roll(P, 1, 0)), N))
	o = o if (o * (P - P.mean(0))).sum() > 0 else -o
	rows = [P - N * .012 - o * .006, P - o * .006 + N * .001, P - o * .003 + N * .0045, P + o * .003 + N * .005, P + o * .008 + N * .003, P + o * .0095 - N * .002]
	p = sheet(np.stack(rows, 0), closed_v=True, angle=70, kind=MATTE, col=0x0d0d0f, name="body.lip")
	if (p.N * N[np.arange(len(p.P)) % len(P)] if len(p.P) == 6 * len(P) else p.N[:, 1:2]).sum() < 0:
		p.flip()
	m.add(p)


def _front(m, s, c):
	for i, sx in enumerate((1, -1)):
		# headlamps: a black housing, two projectors, a light strip, a clear cover
		q = bucket(s, c.lamp[i], .17, back=(0, -.12, -1.0), cone=.86, kind=SATIN, col=0x0c0d0f, name="lamp.housing")
		m.add(q)
		d = norm(np.array([sx * .10, -.02, 1.0]))
		for (x, y, z), r in (((.735, .425, 2.17), .043), ((.852, .418, 2.12), .043)):
			m.add(projector((sx * x, y, z), d, r, name="lamp.unit"))
		# the plate the lamps sit in
		pl = prism(rrect(.285, .115, .04, 6), .004, .0015, holes=[ellipse(.050, .050, 24) + [-.059, .004], ellipse(.050, .050, 24) + [.059, -.004]], kind=CARBON, col=CF, name="lamp.plate")
		pl.xf(np.array([[sx, 0, 0], [0, 1, 0], [0, 0, 1.0]])).rot("y", -sx * .40).move(sx * .794, .421, 2.150)
		m.add(pl)
		# the light strip: along the lower edge and up the outside, just under the cover
		path = [(.655, .392), (.76, .376), (.885, .358), (.940, .378), (.940, .425), (.925, .455)]
		uv = s.front(rb.densify(spline(path, 40) * [sx, 1], .01, False))
		P = s.ev(uv) - s.nor(uv) * .016
		m.add(tube(P, .0052, 8, kind=HEAD, col=0xffffff, name="lamp.drl", up=(0, 0, 1)))
		m.add(tube(P - s.nor(uv) * .006, .0085, 8, kind=SATIN, col=0x1a1b1e, name="lamp.drlback", up=(0, 0, 1)))
		m.add(lens(s, c.lamp[i], name="lamp.lens"))
		# brake duct: a carbon throat with a mesh
		q = bucket(s, c.duct[i], .10, back=(0, .05, -1.0), cone=.78, kind=CARBON, col=0x0e0f11, name="front.duct")
		m.add(q)
		# dive planes
		m.add(canard(s, sx, (2.20, .225), (1.93, .315), .075, name="front.canard"))
		m.add(canard(s, sx, (2.13, .330), (1.90, .430), .060, name="front.canard"))
	# the nose inlet: a throat with vanes
	q = bucket(s, c.nose, .16, back=(0, .10, -1.0), cone=.93, kind=MATTE, col=0x0b0b0d, name="front.inlet")
	m.add(q)
	for x in (-.36, -.24, -.12, 0, .12, .24, .36):
		m.add(plate(round_poly([(2.418, .190), (2.425, .275), (2.30, .275), (2.30, .190)], .004, 2), .005, kind=CARBON, col=CF, name="front.vane").move(x))


def splitter_outline():
	h = [(0, 2.535), (.30, 2.53), (.60, 2.485), (.82, 2.40), (.945, 2.27), (.998, 2.10), (1.005, 1.95)]
	f = spline(h, 26)
	o = np.concatenate([[(-x, z) for x, z in f[::-1]], f[1:]])
	back = [(.99, 1.915), (.66, 1.90), (.62, 1.86), (.60, 1.0), (.60, .8)]
	return np.concatenate([o, back, [(-x, z) for x, z in back[::-1]]])


def _floor(m, s):
	m.add(lay(splitter_outline(), .020, .006, 3, kind=CARBON, col=CF, name="floor.splitter").move(0, .108))
	# a rubbing strip under it, vertical fences on it, two stays to the nose
	m.add(lay(rb.densify(round_poly([(.0, 2.49), (-.55, 2.46), (-.80, 2.33), (-.76, 2.28), (-.5, 2.38), (0, 2.42), (.5, 2.38), (.76, 2.28), (.80, 2.33), (.55, 2.46)], .03, 3), .1), .006, 0, kind=MATTE, col=0x6b5a3e, name="floor.plank").move(0, .0965))
	for sx in (1, -1):
		out = [(2.27, .116), (2.20, .182), (1.96, .182), (1.945, .116)]
		m.add(plate(round_poly(out, [.004, .02, .02, .004], 3), .004, kind=CARBON, col=CF, name="floor.fence").rot("y", sx * .10, (0, 0, 2.1)).move(sx * .985))
		m.add(tie((sx * .20, .116, 2.500), (sx * .20, .232, 2.440), .0035, name="floor.stay"))
		m.add(tie((sx * .56, .116, 2.455), (sx * .56, .232, 2.362), .0035, name="floor.stay"))
	# the main floor, wider between the wheels, and its raised edge
	h = [(.60, .98), (.86, .97), (.985, .90), (1.0, .80), (.985, .0), (1.0, -.72), (.97, -.86), (.66, -.90), (.62, -.96), (.60, -1.75)]
	o = np.array(h + [(-x, z) for x, z in h[::-1]])[::-1]
	m.add(lay(round_poly(o, [0, .05, .06, .04, 0, .04, .06, .05, .03, 0] + [0, .03, .05, .06, .04, 0, .04, .06, .05, 0], 4), .018, .005, 2, kind=CARBON, col=CF, name="floor.main").move(0, .108))
	for sx in (1, -1):
		z = np.linspace(.84, -.80, 30)
		x = np.interp(-z, [-.90, -.80, 0, .72, .86], [.985, 1.0, .985, 1.0, .97])
		a = np.stack([sx * (x - .012), np.full(30, .112), z], 1)
		w = np.sin(np.linspace(0, math.pi, 30)) ** .4
		b = a + np.stack([sx * .016 * w, .034 * w + .001, np.zeros(30)], 1)
		m.add(strip(a, b, .004, kind=CARBON, col=CF, name="floor.edge"))
		# the sill: carbon closing the skin's lower edge to the floor
		uv = np.stack([np.linspace(*np.interp([-.47, .83], [-q[0] for q in rb.SECT if not isinstance(q[0], list)], s.u[5:]), 24), np.full(24, 0.0 if sx > 0 else s.V)], 1)
		P = s.ev(uv)
		G = np.stack([P + [0, .012, 0] - np.array([sx * .012, 0, 0]), P * [1, 0, 1] + [-sx * .012, .112, 0]], 0)
		q = sheet(G, angle=70, kind=CARBON, col=CF, name="floor.sill")
		if q.N[:, 0].mean() * sx < 0:
			q.flip()
		m.add(q)
	# the diffuser: a ramp, a top skin, strakes, side plates
	n = 10
	t = np.linspace(0, 1, n)
	z = -1.70 - .70 * t
	y = .100 + .215 * t ** 1.35
	w = np.interp(t, [0, .3, .62, 1], [.60, .60, .80, .92])
	def ramp(dy):
		return np.stack([np.stack([k * w, y + dy, z], 1) for k in np.linspace(1, -1, 9)], 1)
	lo = sheet(ramp(0), kind=CARBON, col=CF, name="diffuser.under")
	if lo.N[:, 1].mean() > 0: lo.flip()
	up = sheet(ramp(.006), kind=CARBON, col=CF, name="diffuser.top")
	if up.N[:, 1].mean() < 0: up.flip()
	m.add([lo, up])
	e = [(sx, y[-1], z[-1]) for sx in (1, -1)]
	lip = tube(np.stack([np.linspace(.92, -.92, 9), np.full(9, y[-1] + .003), np.full(9, z[-1])], 1), .0055, 8, kind=CARBON, col=CF, name="diffuser.lip")
	m.add(lip)
	for x in (.10, .30, .50, .69):
		k = z <= (-1.72 if x < .6 else -2.10)
		zz, yy = z[k], y[k]
		low = np.interp(zz, [-2.40, -1.70], [.135, .092])
		o = np.concatenate([np.stack([zz, yy + .003], 1), np.stack([zz, low], 1)[::-1] + [(-.012, 0)]])
		for sx in (1, -1):
			m.add(plate(o, .006, .001, kind=CARBON, col=CF, name="diffuser.strake").rot("y", -sx * x * .16, (0, 0, -1.7)).move(sx * x))
	for sx in (1, -1):
		k = z <= -2.05
		zz, yy = z[k], y[k]
		o = np.concatenate([[(zz[0] + .01, .118)], np.stack([zz, yy + .012], 1), [(-2.415, .13), (-2.30, .112)]])
		m.add(plate(round_poly(o, .004, 2), .007, .0015, kind=CARBON, col=CF, name="diffuser.end").move(sx * .915))


def _channel(m, s):
	"""Behind the front wheels: the tub's flank, the radiator in the side pod's mouth, turning vanes."""
	# the tub: a dark body from the nose to the engine
	st = [(2.26, .23, .155, .28, .05), (1.9, .30, .145, .34, .06), (1.45, .33, .13, .40, .07), (1.0, .39, .118, .48, .08), (.6, .46, .118, .545, .08), (.35, .50, .118, .56, .07), (-.7, .50, .118, .56, .07), (-1.1, .42, .13, .56, .08), (-1.9, .34, .16, .55, .08), (-2.28, .28, .20, .52, .08)]
	rings = []
	for z, w, y0, y1, r in st:
		o = round_poly([(w, y0), (w * .97, y1), (-w * .97, y1), (-w, y0)], r, 5)
		rings.append(np.c_[o[:, 0], o[:, 1], np.full(len(o), z)])
	G = np.stack(rings, 0)
	tub = sheet(G, closed_v=True, angle=50, kind=CARBON, col=0x121316, name="chassis.tub")
	if (tub.N * (tub.P - [0, .33, 0]) * [1, 1, 0]).sum() < 0:
		tub.flip()
	keep = ~((tub.P[tub.T][:, :, 2] < .36).all(1) & (tub.P[tub.T][:, :, 2] > -.72).all(1) & (tub.N[tub.T].mean(1)[:, 1] > .5)) # (open under the cockpit)
	tub.T = tub.T[keep]
	m.add(tub)
	for sx in (1, -1):
		# the radiator, leaning back, in a frame
		F = rot("y", sx * -.22) @ rot("x", .16)
		o = np.array([(-.215, -.185), (.215, -.185), (.215, .165), (-.215, .185)])
		v, f = tri2d(o)
		core = Part(np.c_[v, np.zeros(len(v))], f, uv=v * [40, 40], angle=40, kind=GRILLE, col=0x4a4d52, name="pod.radiator")
		fr = prism(round_poly(o * 1.06, .02, 4), .03, .004, holes=[round_poly(o * .97, .012, 3)], kind=SATIN, col=0x1c1d20, name="pod.frame")
		for q in (core, fr):
			m.add(q.xf(F, (sx * .715, .315, .44)))
		blk = prism(o * 1.0, .002, 0, kind=MATTE, col=BLACK, name="pod.back").move(0, 0, -.012).xf(F, (sx * .715, .315, .44))
		m.add(blk)
		# turning vanes in the channel
		for (x, z0, z1, h, b) in ((.80, .98, .66, .30, .10), (.90, .90, .62, .22, .07)):
			z = np.linspace(z0, z1, 12)
			t = np.linspace(0, 1, 12)
			xx = x + b * t ** 1.6
			lo = np.stack([sx * xx, np.full(12, .112), z], 1)
			hi = np.stack([sx * (xx - .035 * t), .112 + h * (.62 + .38 * np.sin(t * math.pi * .75)), z - .05 * (1 - t)], 1)
			m.add(strip(lo, hi, .0045, kind=CARBON, col=CF, name="pod.vane"))
		# the wheel well's front wall (behind the lamps) and the wall between the front wheel and the nose
		uv = s.side(rb.arc(rb.FRONT, .445, -20, 88, 16, .372), sx)
		P = s.ev(uv) - s.nor(uv) * .012
		Q = _inner(s, P, sx, .565)
		q = sheet(np.stack([P, Q], 0), angle=60, kind=MATTE, col=0x0f1012, name="well.front")
		c = np.array([0, .37, 1.45])
		if ((c - q.P) * q.N * [0, 1, 1]).sum() < 0:
			q.flip()
		m.add(q)
		uv = s.side(rb.arc(rb.REAR, .475, 20, 178, 20, .407), sx)
		P = s.ev(uv) - s.nor(uv) * .012
		Q = _inner(s, P, sx, .60)
		q = sheet(np.stack([P, Q], 0), angle=60, kind=MATTE, col=0x0f1012, name="well.rear")
		c = np.array([0, .40, -1.42])
		if ((c - q.P) * q.N * [0, 1, 1]).sum() < 0:
			q.flip()
		m.add(q)


def _inner(s, P, sx, x):
	"""Where a wheel well's wall ends inside: at the fender's inner wall, or at x below the valley."""
	Q = P.copy()
	for i, p in enumerate(P):
		uv = s.ray((sx * .30, p[1], p[2]), (sx, 0, 0))
		hit = s.ev(uv)[0] * sx if uv is not None else 0.0
		Q[i, 0] = sx * (max(x, hit + .016) if hit < abs(p[0]) - .05 else x)
	return Q


def _tail(m, s):
	"""The cut-off tail: a carbon panel inside the skin's edge, the light blade, the mesh, exhausts, a crash box."""
	z0 = -2.352
	# the tail edge of the skin, inset
	uv = np.stack([np.full(120, s.U), np.linspace(s.V * .06, s.V * .94, 120)], 1)
	e = s.ev(uv)[:, :2]
	e = e[e[:, 1] > .44]
	c = resample(e, 90)
	t = norm(np.gradient(c, axis=0))
	n = np.stack([t[:, 1], -t[:, 0]], 1)
	c = c + n * (.0125 if (n * (c - [0, .55])).sum() < 0 else -.0125)
	x1 = c[0, 0]
	low = [(-.62, .445), (-.56, .33), (.56, .33), (.62, .445)]
	o = np.concatenate([c, low]) if c[0, 0] > 0 else np.concatenate([c[::-1], low])
	mesh_o = round_poly([(-.50, .37), (.50, .37), (.535, .565), (-.535, .565)], .02, 4)
	pod = lambda sx: round_poly([(sx * .635, .475), (sx * .96, .475), (sx * .975, .565), (sx * .635, .565)][::sx], .02, 4)
	panel = prism(o, .010, .002, holes=[mesh_o, pod(1), pod(-1)], kind=SATIN, col=0x121316, name="tail.panel").move(0, 0, z0)
	m.add(panel)
	for q in (mesh_o, pod(1), pod(-1)):
		g = mesh_panel(q, 0, .017, kind=GRILLE, col=0x2a2b2f, name="tail.mesh")
		m.add(g.flip().move(0, 0, z0 + .004))
	dark = prism(o * [.985, .985] + [0, .008], .002, 0, kind=MATTE, col=BLACK, name="tail.dark").move(0, 0, z0 + .10)
	m.add(dark)
	# the light blade: right across, turned up at its ends
	xs = np.linspace(-.90, .90, 41)
	y = .628 + .0 * xs
	pth = np.stack([xs, y, np.full(41, z0 - .012)], 1)
	ends = lambda sx: spline([(sx * .90, .628, z0 - .012), (sx * .955, .632, z0 - .012), (sx * .972, .66, z0 - .012), (sx * .945, .715, z0 - .012), (sx * .90, .762, z0 - .012)], 14)
	full = np.concatenate([ends(-1)[::-1], pth[1:-1], ends(1)])
	m.add(tube(full, .0085, 8, kind=TAIL, col=0x500404, name="tail.blade", up=(0, 0, 1)))
	m.add(tube(full + [0, 0, .008], .0145, 8, kind=GLOSS, col=0x0a0a0c, name="tail.bladeback", up=(0, 0, 1)))
	# brake lights: two blocks of diodes a side, in a dark pocket
	for sx in (1, -1):
		for i in range(3):
			for j in range(2):
				m.add(rbox(.052, .024, .010, .004, 2, kind=TAIL, col=0x500404, name="tail.block").move(sx * (.725 + i * .064), .705 + j * .034, z0 - .008))
		m.add(rbox(.205, .078, .008, .012, 3, kind=GLOSS, col=0x0a0a0c, name="tail.pocket").move(sx * .789, .722, z0 - .0045))
	# exhausts: two pipes through the mesh, thin-walled, blued at the end
	for sx in (1, -1):
		p = lathe([(-.052, .043), (-.055, .0455), (-.052, .050), (.0, .050), (.20, .050)][::-1], 40, "z", kind=METAL, col=0x9b938a)
		i = lathe([(-.052, .043), (.0, .042), (.22, .042)], 40, "z", kind=METAL, col=0x35302c)
		for q in (p, i):
			rad = (q.N * q.P * [1, 1, 0]).sum(1).mean()
			if (rad < 0) == (q is p):
				q.flip()
			C = np.tile(q.col, (len(q.P), 1))
			k = np.clip((.06 - q.P[:, 2]) / .11, 0, 1)[:, None]
			C = C * (1 - k * .55) + k * .55 * lin(0x5b4a6b)
			q.C = C
			m.add(q.set(name="exhaust.pipe").move(sx * .22, .38, -2.365))
		m.add(cyl(.042, .004, 24, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(sx * .22, .38, -2.20))
		m.add(tube([(sx * .22 + .062 * math.cos(a), .38 + .062 * math.sin(a), z0 - .006) for a in np.arange(28) / 28 * 2 * math.pi], .006, 6, closed=True, kind=METAL, col=0x7e8085, name="exhaust.ring"))
	# the crash box and the rain light under it
	st = [(-2.10, .085, .075), (-2.34, .075, .062), (-2.415, .066, .052), (-2.425, .056, .044)]
	G = np.stack([np.c_[rrect(2 * w, 2 * h, .02, 4), np.full(20, z)] for z, w, h in st], 0)
	G[..., 1] += .255 + .0
	q = sheet(G, closed_v=True, angle=50, kind=CARBON, col=CF, name="tail.crash")
	if (q.N * (q.P - [0, .255, 0]) * [1, 1, 0]).sum() < 0:
		q.flip()
	m.add(q)
	m.add(prism(rrect(.112, .088, .016, 4), .003, .001, kind=GLOSS, col=0x0a0a0c, name="tail.rainback").move(0, .255, -2.4265))
	for i in range(4):
		for j in range(3):
			m.add(rbox(.020, .020, .006, .003, 1, kind=TAIL, col=0x500404, name="tail.rain").move(-.036 + i * .024, .231 + j * .024, -2.429))
	m.add(tow_loop((-.13, .26, -2.40), (0, -.15, -1), name="tail.tow"))


def _rear_wing(m, s):
	W = 1.88
	a1, a2 = .10, .52
	main = wing(W, .37, .115, .085, 20, kind=CARBON, col=CF, name="wing.main").rot("x", a1).move(0, 1.075, -1.86)
	flap = wing(W, .165, .11, .07, 14, kind=CARBON, col=CF, name="wing.flap").rot("x", a2).move(0, 1.140, -2.215)
	m.add([main, flap])
	# the gurney on the flap's edge
	e = np.array([0, 1.140, -2.215]) + rot("x", a2) @ np.array([0, .0, -.165])
	m.add(rbox(W, .017, .0035, .001, 1, kind=CARBON, col=CF, name="wing.gurney").rot("x", a2).move(0, e[1] + .010, e[2] + .003))
	# end plates: a shaped plate with slots, its foot bent out
	o = round_poly([(-1.80, .945), (-1.775, 1.10), (-1.90, 1.272), (-2.455, 1.292), (-2.462, .96), (-2.30, .868), (-1.98, .868)], [.05, .05, .07, .025, .03, .07, .06], 6)
	slots = [round_poly([(-1.95 - i * .055, 1.243), (-1.95 - i * .055 - .033, 1.243), (-1.97 - i * .055 - .033, 1.190), (-1.97 - i * .055, 1.190)], .008, 3) for i in range(4)]
	back = round_poly([(-2.435, 1.10), (-2.435, .985), (-2.355, .930), (-2.365, 1.05)], .02, 4)
	for sx in (1, -1):
		m.add(plate(o, .011, .003, 2, holes=slots + [back], kind=PAINT, name="wing.end").move(sx * .955))
		m.add(plate(offset_loop(o[::-1] if False else o, -.004), .002, 0, holes=slots + [back], kind=CARBON, col=CF, name="wing.endin").move(sx * .948))
		for z, y in ((-1.93, 1.078), (-2.12, 1.098), (-2.26, 1.17), (-2.34, 1.215)):
			m.add(bolt((sx * .9605, y, z), (sx, 0, 0), .012, .004, 10, name="wing.bolt"), lod=1)
		# swan necks: from the deck over the leading edge to the wing's top
		y0 = .745
		p = round_poly([(-1.58, y0 - .02), (-1.60, 1.00), (-1.71, 1.150), (-1.86, 1.172), (-2.075, 1.155), (-2.085, 1.120), (-1.90, 1.110), (-1.800, 1.050), (-1.765, .95), (-1.76, y0 - .02)],
			[.0, .12, .09, .06, .012, .012, .05, .05, .05, 0], 6)
		m.add(plate(p, .012, .004, 2, kind=CARBON, col=CF, name="wing.neck").move(sx * .305))
		m.add(rbox(.034, .010, .235, .004, 2, kind=METAL, col=0x55585e, name="wing.foot").rot("x", .05).move(sx * .305, y0 + .004, -1.67))
		for z in (-1.575, -1.765):
			for dx in (-.0105, .0105):
				m.add(bolt((sx * .305 + dx, y0 + .011, z), (0, 1, 0), .009, .004, 8, name="wing.bolt"), lod=1)
		for z in (-1.93, -2.03):
			m.add(bolt((sx * (.305 + .006), 1.142, z), (sx, 0, 0), .011, .003, 10, name="wing.bolt"), lod=1)


def _roll(m, s):
	"""Behind the driver: the hoop, the head restraint, the air intake that runs back into a fin."""
	# the hoop: a bent tube with two stays
	h = spline([(.265, .70, -.735), (.262, .84, -.745), (.225, .985, -.760), (.150, 1.085, -.772), (0, 1.118, -.778), (-.150, 1.085, -.772), (-.225, .985, -.760), (-.262, .84, -.745), (-.265, .70, -.735)], 44)
	m.add(tube(h, .0215, 14, kind=GLOSS, col=0x16171a, name="roll.hoop"))
	for sx in (1, -1):
		m.add(tube(spline([(sx * .205, 1.02, -.768), (sx * .235, .90, -.93), (sx * .27, .75, -1.12)], 12), .0165, 12, kind=GLOSS, col=0x16171a, name="roll.stay"))
		m.add(rbox(.085, .012, .10, .005, 2, kind=METAL, col=0x3b3d42, name="roll.foot").move(sx * .265, .775, -.735))
		m.add(rbox(.075, .012, .085, .005, 2, kind=METAL, col=0x3b3d42, name="roll.foot").rot("x", .06).move(sx * .272, .771, -1.125))
		for dx, dz in ((-.028, -.034), (.028, -.034), (-.028, .034), (.028, .034)):
			m.add(bolt((sx * .265 + dx, .781, -.735 + dz), (0, 1, 0), .010, .005, 8, name="roll.bolt"), lod=1)
	# the intake and the fairing: sections from its mouth to the wing (z, half width, foot, top)
	st = [(-.792, .118, .905, 1.095), (-.85, .128, .85, 1.088), (-.95, .130, .775, 1.060), (-1.08, .112, .755, 1.015), (-1.22, .080, .75, .970), (-1.38, .046, .75, .940), (-1.56, .024, .745, .922), (-1.85, .0135, .74, .918), (-2.12, .010, .725, .915), (-2.24, .006, .72, .905)]
	k = 40
	G = []
	for z, w, y0, y1 in st:
		a = np.linspace(0, 2 * math.pi, k, endpoint=False)
		cy, hy = (y0 + y1) / 2, (y1 - y0) / 2
		e = 2 / 2.6
		x = w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e
		y = hy * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e
		x = x * np.where(y < 0, 1.0 + .25 * np.clip(-y / hy, 0, 1), 1.0 - .25 * np.clip(y / hy, 0, 1) ** 2)
		G.append(np.c_[x, cy + y, np.full(k, z)])
	G = np.array(G)
	# smooth along
	from scipy.interpolate import CubicSpline, PchipInterpolator
	zz = np.array([q[0] for q in st])
	zi = np.concatenate([np.linspace(-.792, -1.56, 26), np.linspace(-1.62, -2.24, 10)])
	G2 = PchipInterpolator(-zz, G)(-zi)
	fair = sheet(G2, closed_v=True, angle=70, kind=PAINT, name="roll.fairing")
	if (fair.N * (fair.P - [0, .9, 0]) * [1, 1, 0]).sum() < 0:
		fair.flip()
	m.add(fair)
	# its rounded mouth and the dark duct inside
	r0 = G2[0]
	cen = np.array([0, r0[:, 1].mean(), 0])
	inn = lambda f, z: np.c_[r0[:, 0] * f, cen[1] + (r0[:, 1] - cen[1]) * f, np.full(k, z)]
	lipm = sheet(np.stack([inn(1.0, -.792), inn(.985, -.784), inn(.945, -.780), inn(.905, -.784), inn(.89, -.795), inn(.87, -.86), inn(.80, -.98)], 0), closed_v=True, angle=70, kind=CARBON, col=CF, name="roll.mouth")
	if lipm.N[:k * 3, 2].mean() < 0:
		lipm.flip()
	m.add(lipm)
	pl = prism(inn(.82, 0)[:, :2], .004, 0, kind=GRILLE, col=0x26272b, name="roll.filter").move(0, 0, -.955)
	pl.UV = pl.P[:, :2] / .016
	m.add(pl)
	# the head restraint: a pad on a carbon plate in front of the hoop
	m.add(rbox(.30, .215, .012, .006, 2, kind=CARBON, col=CF, name="roll.plate").rot("x", .20).move(0, .855, -.735))
	pad = mesh_sdf(lambda p: smin(sd_box(p, (0, 0, 0), (.115, .075, .024), .018), sd_box(p, (0, -.01, .012), (.075, .05, .024), .02), .02), (-.14, -.1, -.05), (.14, .1, .06), .008, 700, kind=FABRIC, col=0x17181a, name="roll.pad")
	m.add(pad.rot("x", .20).move(0, .885, -.707))


def _mirrors(m, s):
	for sx in (1, -1):
		c = np.array([sx * .665, .842, .47])
		# the shell: a rounded wedge, its back open to the glass
		k = 36
		def ring(w, h, z, dy=0.0, dx=0.0):
			a = np.linspace(0, 2 * math.pi, k, endpoint=False)
			e = 2 / 3.2
			return np.c_[dx + w * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e, dy + h * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.full(k, z)]
		rr = [ring(.004, .003, .085, -.004), ring(.032, .018, .076, -.003), ring(.056, .030, .054), ring(.072, .037, .024), ring(.0785, .0400, -.012), ring(.0790, .0402, -.044), ring(.0775, .0388, -.050), ring(.0745, .0358, -.049), ring(.0735, .0350, -.040)]
		sh = sheet(np.stack(rr, 0), closed_v=True, angle=70, kind=PAINT, name="mirror.shell")
		if sh.N[:, 2][sh.P[:, 2] > .05].mean() < 0:
			sh.flip()
		gl = prism(ring(.0735, .035, 0)[:, :2], .002, 0, kind=MIRROR, col=0xdfe5ea, bottom=True, name="mirror.glass").move(0, 0, -.041)
		tilt = rot("y", sx * .16) @ rot("x", -.05)
		for q in (sh, gl):
			m.add(q.xf(tilt, c))
		# the arm: a flat strut from the scuttle's shoulder
		foot = s.ev(s.top([(sx * .545, .50)]))[0]
		p = spline([foot - [0, .01, 0], foot + [sx * .01, .05, -.004], c + [-sx * .035, -.055, .0], c + [-sx * .02, -.030, .0]], 14)
		arm = tube(p, np.linspace(.013, .009, 14), 12, up=(0, 0, 1), flat=1.0, kind=CARBON, col=CF, name="mirror.arm")
		cc = np.repeat(np.arange(14), 12)
		arm.P[:168, 2] = p[cc, 2] + (arm.P[:168, 2] - p[cc, 2]) * 1.9 if len(arm.P) >= 168 else arm.P[:, 2]
		m.add(arm)
		m.add(prism(rrect(.05, .075, .015, 4), .006, .002, axis="y", kind=CARBON, col=CF, name="mirror.foot").xf(_lie(s, sx * .545, .50), foot))


def _lie(s, x, z):
	"""A frame lying on the skin at (x, z): y out of it, z forward."""
	n = s.nor(s.top([(x, z)]))[0]
	zz = norm(np.array([0, 0, 1.0]) - n * n[2])
	return np.stack([np.cross(n, zz), n, zz], 1)


def _screen(m, s, c):
	"""The low wraparound windscreen: clear polycarbonate on the cockpit's front edge."""
	a = np.radians(np.linspace(-112, 112, 61))
	uv = rb.cockpit(s, .020)
	P = s.ev(uv)
	ang = np.arctan2(P[:, 0], P[:, 2] + .16)
	o = np.argsort(ang)
	P, ang, uv = P[o], ang[o], uv[o]
	ip = lambda A: np.stack([np.interp(a, ang, A[:, k]) for k in range(A.shape[1])], 1)
	B = ip(P)
	N = norm(ip(s.nor(uv)))
	k = np.abs(a) / a[-1]
	h = .118 * (1 - np.clip((k - .28) / .72, 0, 1) ** 2.2) + .006
	inw = norm(np.array([0, 0, -.16]) - B * [1, 0, 1])
	T = B + np.array([0, 1.0, 0]) * h[:, None] + inw * (h * .62)[:, None]
	M = B * .5 + T * .5 + np.array([0, 1.0, 0]) * (h * .035)[:, None] - inw * (h * .05)[:, None]
	G = np.stack([B - N * .004, B * .6 + M * .4 + (M - (B + T) / 2) * .0, M, M * .4 + T * .6, T], 0)
	g = sheet(G, angle=80, kind=SCREEN, col=0xffffff, name="screen.glass")
	if (g.N * -inw[np.arange(len(g.P)) % len(a)]).sum() < 0 if len(g.P) == 5 * len(a) else g.N[:, 2].mean() < 0:
		g.flip()
	inside = g.copy().flip()
	inside.P = inside.P + inside.N * .003
	m.add([g, inside])
	# its edge catches the light; a black band with screws holds the foot
	m.add(tube(T, .0022, 6, kind=GLOSS, col=0x9fb0ba, name="screen.edge"))
	outd = -inw
	b0, b1 = B + outd * .0045 - N * .003, B * .84 + T * .16 + outd * .0045
	band = strip(b0, b1, .003, kind=SATIN, col=0x0d0e10, name="screen.band")
	m.add(band)
	for i in range(4, 58, 6):
		p = (b0[i] * .45 + b1[i] * .55)
		n = norm(np.cross(b1[i] - b0[i], b0[i + 1] - b0[i - 1]))
		n = n if n @ outd[i] > 0 else -n
		m.add(bolt(p + n * .0014, n, .009, .0025, 10, name="screen.screw"), lod=1)


def _small(m, s, c):
	"""Fasteners, latches, fillers, hooks, aerials."""
	def at(x, z):
		uv = s.top([(x, z)])
		return s.ev(uv)[0], s.nor(uv)[0]
	def side_at(z, y, sx):
		uv = s.side([(z, y)], sx)
		return s.ev(uv)[0], s.nor(uv)[0]
	for sx in (1, -1):
		for x, z in ((.17, .775), (.17, .700), (.52, .770), (.52, .690), (.83, .745), (.83, .660), (.17, -.805), (.17, -.875), (.50, -.795), (.50, -.865), (.84, -.765), (.84, -.840),
				(.325, 1.30), (.325, 1.80), (.325, 2.20)):
			p, n = at(sx * x, z)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		for z, y in ((-.765, .50), (-.765, .32), (-.855, .53), (-.855, .30)):
			p, n = side_at(z, y, sx)
			m.add(dzus(p, n, name="small.dzus"), lod=1)
		p, n = at(sx * .345, .74)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		p, n = at(sx * .345, -.835)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
		p, n = side_at(-.80, .42, sx)
		m.add(latch(p, n, np.array([0, 0, 1.0]), name="small.latch"), lod=1)
	# fuel: two couplings on the left of the engine cover, a vent on the right
	for z in (-.955, -1.065):
		p, n = at(.475, z)
		m.add(filler(p, n, .036, name="small.filler"), lod=0)
	p, n = at(-.475, -1.0)
	m.add(filler(p, n, .026, 0x7b1a1a, name="small.vent"), lod=0)
	# tow loops in front
	m.add(tow_loop((.40, .185, 2.40), (0, -.05, 1), name="small.tow"))
	# aerials on the scuttle, a pitot tube on the nose
	for x, h, z in ((-.30, .20, .52), (.30, .07, .52)):
		p, n = at(x, z)
		m.add(cyl(.013, .012, 14, .003, "y", kind=MATTE, col=0x0e0e10, name="small.aerial").move(p[0], p[1] + .004, p[2]))
		m.add(tube([p, p + [0, h * .95, -h * .32]], [.0032, .0014], 6, kind=MATTE, col=0x0e0e10, name="small.aerial"))
	p, n = at(0, 2.02)
	m.add(tube(spline([p - [0, .01, 0], p + [0, .045, .005], p + [0, .062, .03], p + [0, .063, .11]], 12), .0042, 8, kind=METAL, col=0x8d9096, name="small.pitot"))
	# the air jack's socket and the battery socket in the tail
	m.add(cyl(.020, .02, 20, .004, "z", kind=METAL, col=0xc0392b, name="small.jack").move(-.42, .415, -2.362))
	m.add(cyl(.011, .004, 16, 0, "z", kind=MATTE, col=BLACK, name="small.jack").move(-.42, .415, -2.3735))

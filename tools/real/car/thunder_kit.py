"""thunder_kit.py: what a closed racing car needs besides pieces.py and cabin.py, used by the Thunder and the Vortex: slats in any
opening, meshes that follow the skin, wheel houses under a closed fender, dark strips behind the panel gaps, valances from the
skin's edge down to the floor, wheels with a face of one's own, pipes, brackets."""
import math
import numpy as np
from lib import *
import surf
import wheels
from pieces import *


def up_to(p, d):
	"""Turns a part so that it faces d on the whole."""
	if (p.N * np.asarray(d, float)).sum() < 0:
		p.flip()
	return p


def away(p, c, k=(1, 1, 1), inwards=False):
	"""Turns a part so that it faces away from (or towards) the point or line c."""
	if ((p.P - np.asarray(c, float)) * k * p.N).sum() * (-1 if inwards else 1) < 0:
		p.flip()
	return p


def shape(edges, r=.02, h=.02):
	"""A closed outline of smooth edges (each a list of points, a curve through them) that meet in corners rounded by r."""
	from shapely.geometry import Polygon
	q = np.concatenate([(spline(e, 24) if len(e) > 2 else resample(e, 6))[:-1] for e in edges])
	g = Polygon(q).buffer(0)
	g = g.buffer(-r).buffer(r, quad_segs=6) if r else g
	c = np.array(g.exterior.coords)
	return resample(c, max(12, int(g.exterior.length / h)))[:-1]


def mirrored_loop(half):
	"""The other half of edges given from the middle to the middle on the left (x > 0)."""
	return list(half) + [[(-x, z) for x, z in e[::-1]] for e in half[::-1]]


def poly_at(q, t):
	q = np.asarray(q, float)
	d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
	return np.array([np.interp(t * d[-1], d, q[:, k]) for k in range(q.shape[1])])


def slats(s, cast, A, B, n, depth=.030, over=.5, thick=.003, m=7, bow=.16, spill=.02, **kw):
	"""Blades across an opening of the skin between its two side edges A and B (2D polylines, cast(points) lays them on the
	skin): each starts flush and dips under the next one."""
	out = []
	kw.setdefault("kind", CARBON)
	kw.setdefault("col", CF)
	for i in range(n):
		t0, t1 = (i + .06) / n, min((i + 1 + over) / n, 1.0)
		k = (t1 - t0) * n / (1 + over)
		w = np.linspace(-spill, 1 + spill, m)[:, None]
		q = [cast(poly_at(A, t) * (1 - w) + poly_at(B, t) * w) for t in (t0, t1)]
		if len(q[0]) != m or len(q[1]) != m:
			continue
		na, nb = s.nor(q[0]), s.nor(q[1])
		pa, pb = s.ev(q[0]) - na * .0015, s.ev(q[1]) - nb * depth * k
		mid = (pa + pb) / 2 + (na + nb) / 2 * depth * bow
		G = np.stack([pa, pa * .55 + mid * .5 - pb * .05, mid, pb * .55 + mid * .5 - pa * .05, pb], 0)
		top = up_to(sheet(G, angle=60), na.mean(0))
		bot = top.copy()
		bot.P = bot.P - bot.N * thick
		bot.flip()
		edge = up_to(sheet(np.stack([pb, pb - nb * thick], 0), angle=60), pb.mean(0) - pa.mean(0))
		out.append(merge([top, bot, edge]).set(**kw))
	return out


def skin_mesh(s, uv, depth, axes=(0, 1), cell=.016, inset=.002, kind=GRILLE, col=0x2a2b2f, **kw):
	"""A mesh (or another sheet) that follows the skin in an opening, `depth` below it. axes: the two whose metres are the mesh's cells."""
	out = []
	for p in surf.trim(s, only=uv, inset=inset, offset=-depth, flange=None, tol=.002, hmin=.03, hmax=.09, edge_tol=.0008, edge_hmax=.05, kind=kind, col=col, **kw):
		p.UV = p.P[:, list(axes)] / cell
		out.append(p)
	return out


def gap_back(m, s, uv, closed=True, w=.030, sink=.014, name="shell.gap"):
	"""What a panel gap shows: a dark strip under it."""
	c = surf.tidy(s, uv, .0012, .08, closed=closed)
	a, b = s.offset(c, w / 2, closed), s.offset(c, -w / 2, closed)
	G = np.stack([s.ev(a) - s.nor(a) * sink, s.ev(b) - s.nor(b) * sink], 0)
	p = sheet(G, closed_v=closed, angle=80, kind=MATTE, col=BLACK, name=name)
	m.add(up_to(p, s.nor(c).mean(0) if not closed else [0, 0, 0]) if not closed else _face_skin(p, s, c))


def _face_skin(p, s, c):
	n = s.nor(c)
	i = np.argmin(np.linalg.norm(p.P[:, None] - s.ev(c)[None], axis=2), 1)
	if (p.N * n[i]).sum() < 0:
		p.flip()
	return p


def well(m, s, sx, arc_zy, c, xin, clip=.014, k=6, edge=.004, col=0x0f1012, name="well", floor=None):
	"""A closed wheel house: from the arch's edge (arc_zy, seen from the side) in to x = xin, under the fender's skin; then its wall."""
	P = []
	for z, y in arc_zy:
		uv = s.ray((sx * 3, y, z), (-sx, 0, 0))
		P.append(abs(s.ev(uv)[0]) - edge if uv is not None and s.ev(uv)[0] * sx > xin + .05 else np.nan)
	P = np.array(P)
	i = np.arange(len(P))
	ok = ~np.isnan(P)
	P = np.interp(i, i[ok], P[ok])
	G = np.zeros((k, len(P), 3))
	for a, t in enumerate(np.linspace(0, 1, k)):
		for b, (z, y) in enumerate(arc_zy):
			x = P[b] + (xin - P[b]) * t
			yy = y
			if a > 0 and y > c[1]:
				uv = s.ray((sx * x, 3, z), (0, -1, 0))
				if uv is not None:
					n_ = s.nor(uv)[1] # (down by more where the fender falls steeply)
					yy = min(y, s.ev(uv)[1] - clip / max(n_, .30))
			G[a, b] = (sx * x, yy, z)
	q = sheet(G, angle=50, kind=MATTE, col=col, name=name + ".arch")
	m.add(away(q, [0, c[1], c[0]], (0, 1, 1), True))
	r = G[-1]
	V = np.concatenate([r, [[sx * xin, c[1], c[0]]]])
	n = len(r)
	T = np.stack([np.arange(n), (np.arange(n) + 1) % n, np.full(n, n)], 1)
	m.add(up_to(Part(V, T, angle=60, kind=MATTE, col=col, name=name + ".wall"), [sx, 0, 0]))


def valance(m, P, foot, out, kind=CARBON, col=CF, name="floor.valance", bulge=0.0):
	"""A band from the points P (a skin's lower edge) down to the points foot; out: about where it faces, a point it faces away from."""
	P, foot = np.asarray(P, float), np.asarray(foot, float)
	rows = [P + [0, .010, 0], P * .5 + foot * .5, foot]
	q = sheet(np.stack(rows, 0), angle=60, kind=kind, col=col, name=name)
	m.add(away(q, out, (1, 0, 1)))


# ---- wheels

def dished(outline, holes, h, r, dish, rings, seg=2, **kw):
	"""A plate about the x axis (its outline and holes in (y, z)) whose front is dished: x += dish(radius). rings: radii with extra points to bend it at."""
	loops = [np.asarray(outline, float)] + [np.asarray(l, float) for l in holes]
	ar = lambda l: 0.5 * np.sum(l[:, 0] * np.roll(l[:, 1], -1) - np.roll(l[:, 0], -1) * l[:, 1])
	loops = [l if (ar(l) > 0) == (i == 0) else l[::-1] for i, l in enumerate(loops)]
	ins = [offset_loop(l, -r) for l in loops]
	import shapely
	from shapely.geometry import Polygon
	A = np.concatenate([ellipse(q, q, max(20, int(q * 260))) for q in rings])
	pl = Polygon(ins[0], ins[1:]).buffer(-.004)
	A = A[shapely.contains_xy(pl, A[:, 0], A[:, 1])]
	v, f = tri2d(ins[0], ins[1:], A)
	V, T = [np.c_[v, np.full(len(v), h / 2)], np.c_[v, np.full(len(v), -h / 2)]], [f, f[:, ::-1] + len(v)]
	base = 2 * len(v)
	for l in loops:
		rows = []
		for k in range(seg + 1):
			t = k / seg * math.pi / 2
			rows.append((offset_loop(l, -r * (1 - math.sin(t))), h / 2 - r * (1 - math.cos(t))))
		rows.append((l, -h / 2))
		G = np.array([np.c_[q, np.full(len(l), z)] for q, z in rows])
		V.append(G.reshape(-1, 3))
		T.append(grid_tris(len(rows), len(l), False, True) + base)
		base += len(rows) * len(l)
	V = np.concatenate(V)
	V[:, 2] += dish(np.linalg.norm(V[:, :2], axis=1))
	p = Part(V[:, [2, 0, 1]], np.concatenate(T), angle=kw.pop("angle", 34.0), **kw)
	return p


def polar(pts, a=0.0):
	"""(radius, angle in degrees) as (y, z), turned by a radians."""
	return np.array([(q * math.cos(math.radians(d) + a), q * math.sin(math.radians(d) + a)) for q, d in pts])


def wheel(m, c, R, W, front, i, face, caliper_col, rim_col, tread=None, phi=None, arms=True, disc_gap=None):
	"""wheels.wheel with a face of one's own: face(W, rr, side) -> the parts between hub and rim."""
	sx = 1 if c[0] > 0 else -1
	rr = R * .68
	h = W / 2
	turn = np.diag([sx, 1.0, sx])
	dg = disc_gap if disc_gap else (.050 if front else .064)
	xd = h - .155
	ps = (tread or wheels.tyre)(R, W, rr) + [q for q in wheels.rim(W, rr, 5, rim_col, side=sx) if not q.name.startswith(("wheel.spoke", "wheel.hub"))] + face(W, rr, sx) + wheels.disc(rr - dg, xd)
	for p in ps:
		m.add(p.xf(turn, c), bone=SPIN0 + i)
	up = []
	phi = (180 if front else 0) if phi is None else phi
	up += wheels.caliper(rr - dg, xd, phi if sx > 0 else 180 - phi, caliper_col)
	up.append(cyl(.062, .075, 20, .006, "x", kind=SATIN, col=0x4a4d52, name="hub.snout", bseg=1).move(xd - .065))
	drum = lathe([(xd - .020, rr - .050), (xd - .030, rr - .046), (xd - .055, rr - .050), (xd - .066, rr - .075), (xd - .070, .06)], 30, "x", kind=CARBON, col=CF, name="hub.drum")
	up.append(up_to(drum, [-1, 0, 0]))
	o = round_poly([(-.045, -.150), (.045, -.150), (.050, .02), (.030, .150), (-.030, .150), (-.050, .02)], .014, 3)
	up.append(prism(o, .045, .006, axis="x", seg=1, kind=SATIN, col=0x6b6e74, name="hub.upright").move(-h + .012))
	for p in up:
		m.add(p.xf(turn, c), bone=UPRIGHT0 + i)
	if arms:
		wheels.arms(m, c, W, front, i, sx)


# ---- small things

def pipe(m, p, r, d=(0, 0, -1), length=.24, wall=.004, blue=.55, col=0x9b938a, name="exhaust.pipe", seg=36, slant=0.0):
	"""An exhaust's end at p, its mouth facing d: thin-walled, rolled edge, blued; dark inside. slant: the mouth cut at a slope."""
	F = frame(np.asarray(d, float))
	a = lathe([(.0, r - wall), (.004, r - wall * .4), (.0, r), (-.05, r), (-length, r)], seg, "z", kind=METAL, col=col)
	b = lathe([(.0, r - wall), (-.05, r - wall), (-length * .9, r - wall)], seg, "z", kind=METAL, col=0x35302c)
	for q in (a, b):
		if ((q.N * q.P * [1, 1, 0]).sum(1).mean() < 0) == (q is a):
			q.flip()
		C = np.tile(q.col, (len(q.P), 1))
		k = np.clip((.10 + q.P[:, 2]) / .10, 0, 1)[:, None]
		q.C = C * (1 - k * blue) + k * blue * lin(0x5b4a6b)
		if slant:
			q.P[:, 2] += slant * q.P[:, 1] * np.clip(1 + q.P[:, 2] / .05, 0, 1)
		m.add(q.set(name=name).xf(F, p))
	m.add(cyl(r - wall, .003, 22, 0, "z", kind=MATTE, col=BLACK, name="exhaust.dark").move(0, 0, -length * .8).xf(F, p))


def lie(s, uv, ahead=(0, 0, 1)):
	"""A frame lying on the skin at uv: z out of it, y along `ahead`; and the point."""
	n = s.nor(uv)
	y = norm(np.asarray(ahead, float) - n * (np.asarray(ahead, float) @ n))
	return np.stack([np.cross(y, n), y, n], 1), s.ev(uv)


def badge(m, s, uv, w, h, region, lift=.0012, ahead=(0, 1, 0), kind=GLOSS, col=0x0b0c10, r=.3, name="small.badge", flip=False):
	"""A printed plate on the skin, its picture from the atlas."""
	from cockpit import uvbox
	F, p = lie(s, uv, ahead)
	q = prism(rrect(w, h, min(w, h) * r, 5), .003, .001, bottom=False, kind=kind, col=col, name=name)
	uvbox(q, region, flip=(-1 if flip else 1, 1))
	m.add(q.xf(F, p + F[:, 2] * lift))


def pin(m, p, n, r=.011, name="small.pin"):
	"""A bonnet pin: a plate, the post, its clip."""
	F = frame(n)
	for q in (prism(ellipse(r * 1.9, r * 1.9, 20), .0022, .0008, seg=1, bottom=False, kind=METAL, col=0x9a9da3, name=name), cyl(r * .55, .013, 12, .003, "z", kind=METAL, col=0xc9ccd2, name=name, caps=(False, True)).move(0, 0, .006),
			tube([(-r * 1.5, 0, .0075), (r * 1.6, 0, .0075), (r * 2.1, r * .7, .0065), (r * 1.4, r * 1.1, .006), (-r * .6, r * .35, .009)], .0013, 5, kind=METAL, col=0xc9ccd2, name=name)):
		m.add(q.xf(F, p), lod=1)


# ---- the light model (low graphics): made part by part, for the simplifier of the engine turns wheels into pentagons

LOW_SKIP = ("small", "wing.bolt", "wing.foot", "wing.gurney", "window.seal", "window.catch", "window.slider", "window.scoop", "window.rear.seal", "screen.seal", "shell.gap", "arm", "hub", "wheel.bobbin", "wheel.piston", "wheel.valve", "wheel.pin",
	"wheel.barrel", "wheel.bell", "lamp.barrel", "lamp.unit", "lamp.drlback", "tail.bladeback", "tail.block", "exhaust.ring", "exhaust.dark", "wiper", "swheel.ridge", "swheel.bolt", "swheel.button", "swheel.knob", "swheel.release", "swheel.labels", "switch", "dash.vent",
	"dash.loom", "dash.lamp", "dash.leg", "kit.cable", "kit.pipe", "kit.plug", "kit.strap", "kit.valve", "driver.adjuster", "driver.tether", "helmet.pivot", "helmet.vent", "helmet.post", "helmet.scoop", "helmet.spoiler", "helmet.seal", "driver.buckle",
	"floor.stay", "body.gill", "body.louvre", "cabin.rib", "cage.pad", "cage.foot", "front.blade", "mirror.arm", "mirror.foot", "tail.fin", "pedal", "seat.mount", "seat.pad", "engine.bolt", "engine.small")
LOW = {"wheel.face": 1500, "wheel.rim": 700, "wheel.nut": 240, "wheel.disc": 300, "wheel.caliper": 320, "driver": 300, "helmet.shell": 300, "helmet": 90, "swheel": 260, "seat": 220, "cage.tube": 560, "exhaust": 420, "wing.neck": 120, "wing": 90, "floor": 130,
	"diffuser": 70, "lamp.drl": 260, "tail.blade": 420, "well": 260, "dash": 160, "kit": 90, "cabin": 160, "door": 60, "mirror": 120, "mirror.glass": 400, "mirror.inside.glass": 100, "front": 90, "tail": 90, "lamp": 90, "shell": 160}


def low_model(m, s, holes, gaps, budgets=None, skip=(), only=None):
	"""A light Model of a car: its skins cut again coarsely, light tyres, everything else thinned to its budget (triangles a name; prefixes)."""
	b = {**LOW, **(budgets or {})}
	keys = sorted(b, key=len, reverse=True)
	out = Model()
	sk = only if only else [(s, holes, gaps)]
	for sn, h, g in sk:
		for p in surf.trim(sn, holes=h, gaps=g, kind=PAINT, name="body.skin", tol=.005, hmin=.05, hmax=.30, edge_tol=.0025, edge_hmax=.20, flange=.014, r=.0018):
			out.add(p)
	by = {}
	for p in m.parts:
		if p.name.startswith(LOW_SKIP + tuple(skip)) or p.name in ("body.skin",) or p.w2 is not None and not p.name.startswith("driver") or p.kind in (SCREEN, LENS):
			continue
		by.setdefault((p.name, p.kind, p.bone, p.w2 is not None), []).append(p)
	per = {}
	for k in by:
		per.setdefault(k[0], []).append(k)
	for (name, kind, bone, bl), ps in by.items():
		if name == "wheel.tyre":
			continue
		if name.endswith(("display", "led", "tyre", "name", "label", "boxlabel")) or bl:
			if not bl or sum(len(p.T) for p in ps) < 200:
				for p in ps:
					out.parts.append(p.copy())
			continue
		k = next((q for q in keys if name.startswith(q)), None)
		n = (b[k] if k else 60) / (len(per[name]) if name.startswith(("wheel", "exhaust")) else 1)
		q = merge([p.copy() for p in ps])
		if q.C is not None: # (one colour: the thinner forgets the vertices')
			q.col = np.median(q.C, 0)
		if len(q.T) > n:
			q = decimate(q, int(n), 50.0)
			q.kind, q.bone, q.name = kind, bone, name
			q.C = None
		out.parts.append(q)
	return out


def low_tyre(m, wheels_, seg=26):
	"""Light tyres with their lettering: the outside and the tread."""
	for i, (c, R, W, f) in enumerate(wheels_):
		sx = 1 if c[0] > 0 else -1
		for q in wheels.tyre(R, W, R * .68, seg):
			x = q.P[q.T][:, :, 0].mean(1)
			q.T = q.T[x > -W * .42]
			m.add(q.xf(np.diag([sx, 1.0, sx]), c), bone=SPIN0 + i)


def elbows(rg, *poles):
	"""The rig with other directions for the elbows (left, right): (a closed cabin has no room beside the driver)."""
	from rig import ik, UPPER_ARM, FOREARM
	rg["poles"] = [norm(np.array(p, float)) for p in poles]
	rg["elbows"] = [ik(rg["shoulders"][i], rg["hands"][i], UPPER_ARM, FOREARM, rg["poles"][i]) for i in range(2)]
	return rg


def fair_net(N, l=.055, ends=.015, nose=6, tail=8):
	"""The net's long lines made fair (what bends faster than about 6 l is taken out; less at the nose's and the tail's folds), so that
	Skin(net, 0) can go right through it: no bulges between its lines, the same on both sides."""
	N = np.asarray(N, float)
	n = len(N)
	u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(N, axis=0), axis=2).mean(1))]
	h = np.diff(u)
	w = np.r_[h[0] / 2, (h[1:] + h[:-1]) / 2, h[-1] / 2]
	L = np.full(n, l)
	L[:nose] = ends
	L[-tail:] = ends
	D = np.zeros((n - 2, n))
	for i in range(1, n - 1):
		a, b = h[i - 1], h[i]
		D[i - 1, i - 1:i + 2] = 2 / (a * (a + b)), -2 / (a * b), 2 / (b * (a + b))
	K = D.T @ np.diag(L[1:-1] ** 4 * w[1:-1]) @ D
	M = np.diag(w)
	M[0, 0] = M[-1, -1] = 1e3
	return np.linalg.solve(M + K, (M @ N.reshape(n, -1))).reshape(N.shape)

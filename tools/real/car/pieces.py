"""pieces.py: the parts a racing car is put together from, each a function of its sizes: louvres, lamps, wings, mirrors,
splitters, diffusers, hooks, fillers, latches. The Racer (racer.py) uses them; the other cars can too."""
import math
import numpy as np
from lib import *
import surf

BLACK = 0x050506      # the dark inside of things
CF = 0x17181b         # carbon fibre (the shader weaves it)
ALU = 0xa9adb3
STEEL = 0xb9bdc4
DARK_ALU = 0x3b3d42


def plate(outline, t, r=0.0015, seg=1, **kw):
	"""A thin plate standing along the car: its outline in (z, y), its thickness along x."""
	return prism(outline, t, r, axis="x", seg=seg, **kw)


def lay(outline, t, r=0.0015, seg=1, **kw):
	"""A thin plate lying down: its outline in (x, z), its thickness along y."""
	return prism(outline, t, r, axis="y", seg=seg, **kw)


def strip(a, b, thick, n=None, **kw):
	"""A closed thin sheet between two curves a and b (same count), `thick` thick (both sides and the edges)."""
	a, b = np.asarray(a, float), np.asarray(b, float)
	t = norm(np.gradient(a, axis=0))
	m = norm(np.cross(t, b - a))
	# (degenerate where the curves meet)
	h = thick / 2
	rows = np.stack([a + m * h, b + m * h, b - m * h, a - m * h], 1)
	k = len(a)
	T = grid_tris(k, 4, False, True)
	V = rows.reshape(-1, 3)
	caps = [[0, 1, 2], [0, 2, 3]]
	e = (k - 1) * 4
	T = np.concatenate([T, np.array(caps)[:, ::-1], np.array(caps) + e])
	c = V[T].mean(1)
	p = Part(V, T, angle=40.0, **kw)
	return outward(p)


def outward(p):
	"""Turns a closed mesh the right way round (its volume positive)."""
	a, b, c = p.P[p.T[:, 0]], p.P[p.T[:, 1]], p.P[p.T[:, 2]]
	if (a * np.cross(b, c)).sum() < 0:
		p.flip()
	return p


def louvres(s, sx, x0, x1, z0, z1, n, lift=0.004, depth=0.030, over=0.55, thick=0.003, shear=0.0, m=10, **kw):
	"""Blades across an opening of the skin seen from above: each starts flush at its front and dips under the next one."""
	out = []
	zs = np.linspace(z1, z0, n + 1)
	kw.setdefault("kind", PAINT)
	for i in range(n):
		za = zs[i] - 0.002
		zb = zs[i] - (z1 - z0) / n * (1 + over)
		xs = np.linspace(x0 - .006, x1 + .006, m)
		xm = (x0 + x1) / 2
		a = s.top([(sx * x, za - shear * (x - xm)) for x in xs])
		zc = max(zb, z0 - .012)
		b = s.top([(sx * x, zc - shear * (x - xm)) for x in xs])
		if len(a) != m or len(b) != m:
			continue
		na, nb = s.nor(a), s.nor(b)
		k = (za - zc) / (za - zb)
		pa, pb = s.ev(a) - na * .0015, s.ev(b) - nb * depth * k
		mid = (pa + pb) / 2 + (na + nb) / 2 * depth * .16
		rows = [pa, pa * .55 + mid * .5 - pb * .05, mid, pb * .55 + mid * .5 - pa * .05, pb]
		G = np.stack(rows, 0)
		top = sheet(G, angle=60)
		nn = np.cross(G[1:, :-1] - G[:-1, :-1], G[:-1, 1:] - G[:-1, :-1])
		N0 = na.mean(0)
		if top.N.mean(0) @ N0 < 0:
			top.flip()
		bot = top.copy()
		bot.P = bot.P - bot.N * thick
		bot.flip()
		edge = sheet(np.stack([pb, pb - nb * thick], 0), angle=60)
		if edge.N.mean(0) @ np.array([0, 0, -1.0]) < 0:
			edge.flip()
		out.append(merge([top, bot, edge]).set(**kw))
	return out


def bucket(s, uv, depth, back=None, wall=0.004, cone=0.8, **kw):
	"""The housing behind an opening of the skin: walls down from its edge and a bottom, seen from outside."""
	c = surf.tidy(s, uv, .0003, .03)
	if not surf._ccw(c):
		c = c[::-1]
	c = s.offset(c, wall)
	P, N = s.ev(c), s.nor(c)
	n = norm(N.mean(0))
	mid = P.mean(0)
	d = np.asarray(back, float) if back is not None else -n
	rows = [P - N * .010]
	for k, f in ((.35, .97), (.8, .9), (1.0, cone)):
		q = P + d * depth * k
		q = mid + d * depth * k + (q - (mid + d * depth * k)) * f
		rows.append(q)
	G = np.stack(rows, 0)
	p = sheet(G, closed_v=True, angle=50)
	base = rows[-1]
	cc = base.mean(0)
	m = len(base)
	V = np.concatenate([base, cc[None]])
	T = np.stack([np.arange(m), (np.arange(m) + 1) % m, np.full(m, m)], 1)
	q = Part(V, T, angle=60)
	if q.N.mean(0) @ n < 0:
		q.flip()
	if ((mid - p.P) * p.N).sum(1).mean() < 0:
		p.flip()
	return merge([p, q]).set(**kw)


def lens(s, uv, gap=0.003, sink=0.0, **kw):
	"""The clear cover that closes an opening flush."""
	kw.setdefault("kind", LENS)
	kw.setdefault("name", "lens")
	return surf.trim(s, only=uv, inset=gap, r=.0012, flange=.005, tol=.0006, hmin=.02, hmax=.05, offset=-sink, **kw)


def projector(p, d, r, **kw):
	"""A round lamp facing d: a bezel, a chrome bowl, the bright middle under a glass ball."""
	F = frame(d)
	out = []
	seg = 32
	bez = lathe([(r * .10, r * 1.00), (r * .16, r * 1.06), (r * .10, r * 1.14), (-r * .5, r * 1.16)], seg, "z", kind=METAL, col=0x55585e)
	bowl = lathe([(-r * .75, 0.0), (-r * .72, r * .25), (-r * .55, r * .55), (-r * .25, r * .82), (r * .10, r * 1.00)], seg, "z", kind=REFLECTOR, col=0xe9ecf0)
	ball = lathe([(r * .05, 0), (r * .03, r * .22), (-r * .05, r * .40), (-r * .2, r * .50), (-r * .5, r * .52)], 24, "z", kind=HEAD, col=0xffffff, angle=70)
	ring = lathe([(-r * .02, r * .50), (r * .05, r * .54), (-r * .02, r * .60), (-r * .5, r * .60)], 24, "z", kind=METAL, col=0x2b2d31)
	for q in (bez, bowl, ball, ring):
		if q is bowl and (q.N * -q.P * [1, 1, 0]).sum(1).mean() < 0:
			q.flip()
		if q is not bowl and q is not ball and (q.N * q.P * [1, 1, 0]).sum(1).mean() < 0:
			q.flip()
		if q is ball and q.N[:, 2].mean() < 0:
			q.flip()
		out.append(q.xf(F, p))
	for q in out:
		for k, v in kw.items():
			setattr(q, k, v)
	return out


def wing(span, chord, thick, camber=.07, n=16, rib=0, r=.0, **kw):
	"""An inverted wing: its leading edge along x through the origin, going back (-z)."""
	a = airfoil(chord, thick, camber, n)
	kw.setdefault("angle", 50.0)
	p = prism(np.c_[-a[:, 0], a[:, 1]], span, .0008, axis="x", seg=1, **kw)
	return p


def tie(a, b, r=.004, ends=True, **kw):
	"""A thin stay with fork ends."""
	a, b = np.asarray(a, float), np.asarray(b, float)
	d = norm(b - a)
	kw.setdefault("kind", METAL)
	kw.setdefault("col", 0x2b2d31)
	out = [tube([a, b], r, 8, **kw)]
	if ends:
		for p, s in ((a, 1), (b, -1)):
			out.append(tube([p, p + d * s * r * 5], r * 1.7, 8, **kw))
	return out


def dzus(p, n, r=.0075, **kw):
	"""A quarter-turn fastener flush in a panel: a dished disc with a slot."""
	F = frame(n)
	c = lathe([(.0002, 0.0), (.0004, r * .55), (.0013, r * .85), (.0009, r), (-.001, r)][:], 14, "z", kind=METAL, col=0x9a9da3, angle=60)
	if c.N[:, 2].mean() < 0:
		c.flip()
	slot = prism(rrect(r * 1.15, r * .28, r * .13, 2), .0004, 0, kind=MATTE, col=BLACK, bottom=False).move(0, 0, .0008)
	for q in (c, slot):
		q.xf(F, p)
		for k, v in kw.items():
			setattr(q, k, v)
	return [c, slot]


def latch(p, n, along, l=.055, w=.022, **kw):
	"""A flush push latch: a rounded plate with its button."""
	F = np.stack([norm(np.cross(along, n)), norm(along - np.dot(along, n) * np.asarray(n)), norm(n)], 1)
	if np.linalg.det(F) < 0:
		F[:, 0] *= -1
	a = prism(rrect(w, l, w * .3, 4), .003, .001, kind=METAL, col=0x7f8288, bottom=False)
	b = prism(rrect(w * .62, l * .42, w * .2, 3), .003, .001, kind=METAL, col=0xb4b7bd, bottom=False).move(0, l * .20, .0012)
	c = prism(rrect(w * .62, l * .30, w * .2, 3), .0006, 0, kind=MATTE, col=BLACK, bottom=False).move(0, -l * .22, .0016)
	out = [q.xf(F, p) for q in (a, b, c)]
	for q in out:
		for k, v in kw.items():
			setattr(q, k, v)
	return out


def tow_loop(p, d, w=.05, l=.075, col=0xd21f1f, **kw):
	"""A webbing tow loop sticking out along d."""
	d = norm(np.asarray(d, float))
	x = np.array([1.0, 0, 0])
	p = np.asarray(p, float)
	path = spline([p - x * w * .32 - d * .03, p - x * w * .36 + d * l * .4, p - x * w * .20 + d * l * .92, p + x * w * .20 + d * l * .92, p + x * w * .36 + d * l * .4, p + x * w * .32 - d * .03], 22)
	q = tube(path, .0125, 8, up=norm(np.cross(d, x)), kind=FABRIC, col=col)
	# flat webbing: thin across the loop's plane normal's in-plane direction
	c = path
	k = np.repeat(np.arange(len(c)), 8)
	off = q.P[:len(k)] - c[k]
	up = norm(np.cross(d, x))
	al = (off @ up)[:, None] * up
	q.P[:len(k)] = c[k] + al + (off - al) * .22
	q.shade(60)
	for kk, v in kw.items():
		setattr(q, kk, v)
	return q


def filler(p, n, r=.045, col=0xb9bdc4, **kw):
	"""A dry-break fuel coupling: a dished collar with a sprung plug."""
	F = frame(n)
	a = lathe([(-.012, r * .62), (-.010, r * .70), (.004, r * .80), (.007, r * .90), (.004, r * 1.06), (.0, r * 1.12), (-.004, r * 1.12)], 40, "z", kind=METAL, col=col)
	b = lathe([(-.004, 0), (-.004, r * .22), (-.009, r * .30), (-.009, r * .62)], 40, "z", kind=BRUSHED, col=0xd0a94a)
	for q in (a, b):
		if q.N[:, 2].mean() < 0:
			q.flip()
	out = [q.xf(F, p) for q in (a, b)]
	for i in range(8):
		t = i * math.pi / 4
		out += [q for q in bolt(np.asarray(p) + F @ np.array([math.cos(t), math.sin(t), 0]) * r * .98 + np.asarray(n) * .005, n, .007, .003, 8, False)]
	for q in out:
		for k, v in kw.items():
			setattr(q, k, v)
	return out


def mesh_panel(outline, z, cell=.02, **kw):
	"""A flat grille (GRILLE: the shader cuts its holes) facing back or ahead; UV in cells."""
	v, f = tri2d(outline)
	p = Part(np.c_[v, np.full(len(v), z)], f, uv=v / cell, angle=40, **kw)
	return p


def follow(s, zy0, zy1, sx, n=24):
	"""uv along a straight side-view line on the skin."""
	a, b = np.array(zy0, float), np.array(zy1, float)
	return s.side([a + (b - a) * t for t in np.linspace(0, 1, n)], sx)


def canard(s, sx, a, b, width, thick=.004, up=.25, n=20, **kw):
	"""A dive plane: its root lies on the skin from a to b (side view z, y), its edge stands out up to `width`."""
	uv = follow(s, a, b, sx, n)
	P, N = s.ev(uv), s.nor(uv)
	N = norm(N * [1, 0, 1] + [0, up, 0])
	t = np.linspace(0, 1, len(P))
	w = width * np.clip(np.sin(np.clip(t * 1.25, 0, 1) * math.pi / 2) ** .8, 0.02, 1) * (1 - .12 * t)
	e = P + N * w[:, None]
	kw.setdefault("kind", CARBON)
	kw.setdefault("col", CF)
	return strip(P - N * .008, e, thick, **kw)

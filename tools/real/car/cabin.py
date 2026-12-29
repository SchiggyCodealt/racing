"""cabin.py: closed cabins: windows with their black edges and seals, the lining and the pillars' insides, a roll cage, a
dashboard, wipers, the mirror inside. The glass is cut out of the car's own skin (or out of a skin of its own for the
greenhouse), so it follows the body exactly:

	win = [s.top([...]), s.side([...], 1), ...]            # closed curves on the skin, one a window
	panels = trim(s, holes=win + ..., flange=.022, ...)   # the body: the deep edges are the pillars' sides
	for uv in win: window(m, s, uv)
	lining(m, s, win, region, .022)                        # what is seen of the pillars and the roof from inside
	cage(m, [[(x, y, z), ...], ...])"""
import math
import numpy as np
from lib import *
import surf


def window(m, s, uv, band=.026, seal=.0042, sink=.0022, kind=SCREEN, name="window", tint=0x0b0d10):
	"""One pane in the opening uv: the glass a little below the paint, the black printed edge under it, a rubber seal round it."""
	g = surf.trim(s, only=uv, inset=.0015, offset=-sink, r=.0010, flange=.004, tol=.0006, hmin=.012, hmax=.09, edge_tol=.0004, edge_hmax=.05, kind=kind, col=tint, name=name + ".glass")
	for p in g:
		m.add(p)
	if band:
		c = surf.tidy(s, uv, .0004, .04)
		c = c if surf._ccw(c) else c[::-1]
		inner = s.offset(c, -band)
		for off, back in ((-sink - .0035, False), (-sink - .0050, True)): # (its outside, and its inside for the driver)
			for p in surf.trim(s, only=uv, holes=[inner], inset=.0010, offset=off, flange=None, tol=.0008, hmin=.015, hmax=.09, edge_tol=.0004, edge_hmax=.05, kind=SATIN, col=0x08080a, name=name + ".band"):
				if back:
					p.flip()
				m.add(p, lod=2)
	if seal:
		c = surf.tidy(s, uv, .0005, .045)
		P, N = s.ev(c), s.nor(c)
		m.add(tube(P - N * (seal * .45), seal, 6, closed=True, kind=MATTE, col=0x0b0b0c, name=name + ".seal"), lod=2)


def lining(m, s, holes, region=None, depth=.022, kind=FABRIC, col=0x1a1b1e, name="cabin.lining"):
	"""The skin seen from inside: `depth` below the paint, with the same openings; region: the closed curve on the skin it ends at."""
	for p in surf.trim(s, only=region, holes=holes, offset=-depth, flange=None, tol=.0015, hmin=.025, hmax=.12, edge_tol=.0006, edge_hmax=.06, kind=kind, col=col, name=name):
		p.flip()
		m.add(p, lod=2)


def cage(m, paths, r=.019, col=0x2b2d31, kind=SATIN, bend=.06, seg=10, name="cage.tube"):
	"""Steel tubes through the points of each path, their corners rounded with radius `bend`; a sleeve where a path starts on another tube."""
	for q in paths:
		q = [np.array(p, float) for p in q]
		o = [q[0]]
		for a, b, c in zip(q[:-2], q[1:-1], q[2:]):
			u, v = norm(a - b), norm(c - b)
			k = min(bend, .45 * np.linalg.norm(a - b), .45 * np.linalg.norm(c - b))
			o += [b + u * k * (1 - t) ** 2 + v * k * t * t for t in np.linspace(0, 1, 6)]
		o.append(q[-1])
		m.add(tube(np.array(o), r, seg, kind=kind, col=col, name=name))


def pad(m, a, b, r=.032, cut=.20, col=0x121214, name="cage.pad"):
	"""A foam sleeve on a tube between a and b."""
	a, b = np.array(a, float), np.array(b, float)
	m.add(tube([a, b], r, 12, kind=MATTE, col=col, name=name), lod=2)


def sweep(m, prof, xs, z_of=None, y_of=None, kind=MATTE, col=0x17181b, name="dash.board", up=True, angle=55):
	"""A dashboard, a shelf, a sill: the profile [(z, y), ...] pushed along x; z_of(x), y_of(x) bend it."""
	xs = np.asarray(xs, float)
	dz = np.zeros(len(xs)) if z_of is None else np.array([z_of(x) for x in xs])
	dy = np.zeros(len(xs)) if y_of is None else np.array([y_of(x) for x in xs])
	G = np.array([[(x, y + b, z + a) for z, y in prof] for x, a, b in zip(xs, dz, dy)])
	p = sheet(G, angle=angle, kind=kind, col=col, name=name)
	c = p.P.mean(0) + np.array([0, -.3 if up else .3, .25])
	if ((p.P - c) * p.N).sum() < 0:
		p.flip()
	m.add(p)
	return p


def wiper(m, s, pivot, tip, blade=.42, lift=.012, name="wiper"):
	"""A wiper lying on the windscreen: pivot and tip as (x, z) from above."""
	uv = s.top([np.array(pivot) * (1 - t) + np.array(tip) * t for t in np.linspace(0, 1, 8)])
	P, N = s.ev(uv), s.nor(uv)
	arm = P + N * lift * np.linspace(1.6, 1.0, len(P))[:, None]
	m.add(tube(arm, np.linspace(.0065, .0035, len(arm)), 6, kind=SATIN, col=0x0d0d0e, name=name + ".arm", flat=.6), lod=2)
	d = norm(P[-1] - P[-2])
	mid = uv[-2]
	uv2 = s.proj([P[-2] + d * (t * blade) for t in np.linspace(-.5, .5, 9)], -N[-2])
	if len(uv2) > 3:
		B, M_ = s.ev(uv2), s.nor(uv2)
		m.add(tube(B + M_ * .004, .0038, 5, kind=MATTE, col=0x0a0a0b, name=name + ".blade"), lod=2)
	m.add(cyl(.013, .020, 14, .003, "z", kind=SATIN, col=0x151517, name=name + ".pivot").xf(frame(N[0]), P[0] + N[0] * .006))


def inside_mirror(m, c, w=.22, h=.055, tilt=.10, stem=(0, .06, .05), name="mirror.inside"):
	"""The mirror above the dash at c, turned to the driver; its stem runs to c + stem."""
	F = rot("x", tilt) @ np.array([[-1.0, 0, 0], [0, 1, 0], [0, 0, -1]])
	c = np.array(c, float)
	m.add(prism(rrect(w, h, h * .35, 5), .018, .006, seg=2, kind=SATIN, col=0x0f1012, name=name).xf(F, c + F @ np.array([0, 0, -.010])), lod=2)
	m.add(prism(rrect(w - .012, h - .012, h * .28, 5), .001, 0, bottom=False, kind=MIRROR, col=0x9aa4ad, name=name + ".glass").xf(F, c + F @ np.array([0, 0, .0006])))
	m.add(tube([c + F @ np.array([0, 0, -.018]), c + np.array(stem, float)], .006, 8, kind=SATIN, col=0x0f1012, name=name), lod=2)

"""upgrades.py: the pieces a car's upgrades (sim/upgrades.gd) bolt on, modelled like the cars themselves. Every level of every piece is a
mesh of its own in its own frame, in metres at the size of the Racer's; world/car_parts.gd scales them and puts them on the cars.

	/opt/bpyenv/bin/python tools/real/car/upgrades.py /tmp/car/upgrades [names]          (a few seconds; names: only these, with a picture's numbers)
	godot --headless --path . --script res://tools/real/car/pack_upgrades.gd -- in=/tmp/car/upgrades    -> assets/real/cars/upgrades.res

Lettering comes from the cars' own atlas (atlas.py: WORDMARK, TYRES, WARN and the digits' strip, where every car has them), so a piece
fits every car. Frames (x = left or outwards, y = up, z = forward):

	tip       a tail pipe's end: along z, its mouth at z = 0 looking back, for a pipe of radius .05
	collar    the nitro's injector ring on such a tip, the tip's radius being .05
	flap      a mud flap hanging from y = 0, its back to -z, .33 wide
	cover     a wheel's hub cover: facing +x, x = 0 the face of the spokes (car_parts.gd bends it over them), for a rim of radius .2516
	disc      a brake disc facing +x, its face at x = 0, of radius .2
	caliper   the outer half of the caliper on that disc, at the top (y) of it
	coil      a coil-over standing on y = 0, .40 long
	roots     a supercharger for an engine under the bonnet or in the open: its foot at y = 0, .30 to .45 long
	airbox    a sealed intake for cars with their engine behind the driver, the left one (..r: the right one); airbox1: one in the middle
	skirt     a blade along the left sill, 1 long (stretched), x = 0 the sill's edge
	fin       one of the fins that stand on it
	wing      the added wing's section, its leading edge at the origin, chord 1, span 1 (stretched)
	plate     its end plate: 1 long (back from z = 0), 1 high; pylon: a support, 1 high
	bottle    a nitro bottle lying along z on y = 0, its valve in front
"""
import json
import math
import os
import sys
import numpy as np
from lib import *
from pieces import BLACK, CF, plate, tie, outward
import atlas

TI, STEEL, DARK = 0x9a948c, 0xc9cdd3, 0x1b1d21
ANO = 0x1a56d6       # blue anodising: everything that carries nitro
BLUE = 0x1552d8      # the bottles' lacquer
ANO_RED = 0xc3202a
BRASS = 0xc79a4a
RED = 0xd3150f       # the calipers
GRAPHITE = 0x33373e  # the coil-overs
RUBBER = 0x0f1012
BRAID = 0x8e9299


LIGHT = False # the light models ("low" graphics): half the corners round everything, no screws, nothing drilled


def _n(seg):
	return max(6, seg // 2) if LIGHT else seg


def ring(section, seg=28, axis="z", **kw):
	"""A closed section [(along, radius)] turned about an axis."""
	s = np.asarray(section, float)
	return outward(lathe(np.concatenate([s, s[:1]]), _n(seg), axis, **kw))


def shell(profile, seg=28, axis="z", **kw):
	"""A solid of revolution; the profile runs from radius 0 to radius 0."""
	return outward(lathe(profile, _n(seg), axis, **kw))


def skin(profile, seg=24, axis="z", **kw):
	"""An open surface of revolution seen from outside; the profile runs from the axis' + end to its - end."""
	return lathe(profile, _n(seg), axis, **kw)


def slab(w, h, l, r=.003, seg=1, **kw):
	return box(w, h, l, **kw) if LIGHT else rbox(w, h, l, r, seg, **kw)


def pipe(path, r, seg=10, **kw):
	"""A tube without ends."""
	path, r = np.asarray(path, float), np.asarray(r, float)
	if LIGHT and len(path) > 5:
		k = np.unique(np.r_[np.arange(0, len(path), 2), len(path) - 1])
		path, r = path[k], r[k] if r.ndim else r
	return tube(path, r, max(4, seg // 2) if LIGHT else seg, caps=kw.pop("caps", False), **kw)


def box(w, h, l, **kw):
	"""Twelve triangles, for what is small or dark."""
	return prism([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], l, 0, **kw)


def stud(p, n, d=.009, h=.004, seg=6, col=0x8d9096, **kw):
	"""A small screw's head: its foot at p, along n."""
	if LIGHT:
		return None
	kw.setdefault("kind", METAL)
	return lathe([(h, 0), (h, d * .5), (-.001, d * .5)], seg, "z", col=col, **kw).xf(frame(n), p)


def patch(region, w, h, n=1, m=1, **kw):
	"""A flat piece of the atlas, w x h, facing +z, reading along +x (its grid n x m, to be bent)."""
	u0, u1, v0, v1 = region
	x, y = np.linspace(-w / 2, w / 2, n + 1), np.linspace(-h / 2, h / 2, m + 1)
	X, Y = np.meshgrid(x, y, indexing="ij")
	U, V = np.meshgrid(np.linspace(u0, u1, n + 1), np.linspace(v1, v0, m + 1), indexing="ij")
	p = sheet(np.stack([X, Y, 0 * X], -1), uv=np.stack([U, V], -1), angle=80, **kw)
	p.tex = True
	return p


def face_to(p, d, up=(0, 1, 0)):
	"""Turns a part that faces +z (reading along +x) to face d."""
	return p.xf(frame(d, up))


def heat(d, base=TI, hot=1.0):
	"""The colours a titanium pipe burns to, d metres from its hot end."""
	c = np.stack([lin(q) for q in (0x3c4f86, 0x54427f, 0x7d4a63, 0xa87b45, 0xb59d74, base)])
	x = np.array([0, .012, .024, .038, .058, .085])
	q = np.stack([np.interp(np.asarray(d) / max(hot, .05), x, c[:, k]) for k in range(3)], -1)
	return q


def braided(path, r=.005, seg=7, col=BRAID, **kw):
	return pipe(path, r, seg, kind=BRUSHED, col=col, **kw)


def an(p, d, r=.008, l=.018, a=ANO, b=ANO_RED, seg=8):
	"""A hose's end: a red nut and a blue collar, its foot at p, along d."""
	if LIGHT:
		return []
	F = frame(d)
	return [skin([(l * .5, r * .8), (l * .5, r), (0, r)], 6, kind=METAL, col=a).xf(F, p), skin([(l, r * .5), (l, r * .86), (l * .5, r * .86)], seg, kind=METAL, col=b).xf(F, p)]


# =============================================================================
# engine: exhaust tips; nitro: injector collars
# =============================================================================

def tip_radius(k):
	return .05 * (1.12 + .1 * min(k, 3) + .03 * max(k - 3, 0)) # (car_parts.gd _tip has the same)


def tip(k):
	"""1-3 polished steel with a rolled edge, a weld more each; 4-6 titanium, burnt blue, double walled; 7-10 a carbon sleeve, too."""
	r = tip_radius(k)
	seg = 24
	l = .19
	out = []
	t = .0035 if k < 4 else .0045
	roll = .0042 + .0004 * min(k, 6)
	a = np.radians([-60, 0, 60, 120, 180])
	lip = [(roll * .9 - roll * math.cos(q) , r - t * .2 + roll * math.sin(q)) for q in np.radians([-60, 90] if LIGHT else [-60, 15, 90])]
	sec = [(l, r - t), (.012, r - t)] + lip + [(.013, r), (l, r), (l + .014, .0515)] # (its end closes on the car's own pipe)
	body = ring(sec, seg, kind=METAL, col=STEEL, angle=50)
	inner = np.hypot(body.P[:, 0], body.P[:, 1]) < r - t * .55
	z = np.clip(body.P[:, 2], 0, None)
	if k < 4:
		C = heat(z + .050 - .010 * k, 0xc6c4c0)
	else:
		C = heat(z, TI, 1.0 + .13 * (k - 4))
	C[inner] = C[inner] * .35 + lin(0x2a2522) * .4
	body.C = C
	out.append(body)
	out.append(_facing(Part(*_fan(ellipse(r - t * .5, r - t * .5, _n(18)), .10), kind=MATTE, col=BLACK), 2, -1))
	if k >= 4: # the inner pipe: perforated, set back from the lip
		q = r * .74
		core = ring([(.095, q), (.008, q - .002), (.008, q + .002)], 20, kind=GRILLE, col=0x8d8378)
		an_ = np.arctan2(core.P[:, 1], core.P[:, 0])
		core.UV = np.stack([an_ / (2 * math.pi) * 26, core.P[:, 2] / .012], 1)
		out.append(core)
		for i in range(0 if LIGHT else 3): # the vanes that hold it
			b = i / 3 * 2 * math.pi + math.pi / 2
			out.append(box(.003, r - t - q, .05, kind=METAL, col=0x6d5c55).move(0, (r - t + q) / 2, .045).rot("z", b - math.pi / 2))
	beads = k if k < 4 else k - 3 if k < 7 else 1
	for i in range(0 if LIGHT else min(beads, 3)): # welds
		zz = .052 + .013 * i if k < 7 else .030
		out.append(skin([(zz + .0024, r - .0002), (zz, r + .0018), (zz - .0024, r - .0002)], 28, kind=METAL, col=0xa88f6a if k < 7 else 0x5a4a7c))
	if k >= 7: # the sleeve and its rivets
		s = r + .0035
		out.append(skin([(l, s), (.0400, s), (.0388, s - .001), (.0388, r - .001)], 28, kind=CARBON, col=CF))
		n = 3 + (k - 7) * 2
		for i in range(0 if LIGHT else n):
			b = (i + .5) / n * 2 * math.pi
			out.append(stud((s * math.cos(b) * .998, s * math.sin(b) * .998, .050), (math.cos(b), math.sin(b), 0), .007, .0028, col=BRASS if k == 10 else 0xb8bcc3))
	if k == 10 and not LIGHT: # a machined ring at the lip
		out.append(skin([(.033, r - .001), (.032, r + .0055), (.019, r + .0055), (.018, r - .001)], 26, kind=METAL, col=BRASS))
	elif k in (3, 6, 9) and not LIGHT: # a clamp with its screw
		zz = .100 if k < 7 else .062
		s = r + (.0036 if k >= 7 else .0)
		out.append(skin([(zz + .007, s - .001), (zz + .007, s + .0016), (zz - .007, s + .0016), (zz - .007, s - .001)], 24, kind=METAL, col=STEEL))
		out.append(cyl(.004, .022, 6, 0, "x", kind=METAL, col=0x8d9096).move(0, s + .005, zz))
	return out


def collar(k):
	"""A blue ring round the tip with an injector more each level, each fed by a braided line out of the car; from 5 on a second ring."""
	r = .05
	w = .015 + .0022 * k
	t = .0055 + .0004 * k
	z0 = .038
	out = [skin([(z0 + w, r - .001), (z0 + w - .001, r + t), (z0 + .001, r + t), (z0, r - .001)], 24, kind=METAL, col=ANO)]
	if k >= 3 and not LIGHT: # grooves turned into it
		out.append(skin([(z0 + w * .66, r + t + .0002), (z0 + w * .34, r + t + .0002)], 24, kind=METAL, col=0x0c2c7a))
	n = [1, 2, 3, 4, 4, 5, 5, 6, 6, 6][k - 1]
	zi = z0 + w / 2
	if k >= 5:
		z1 = z0 + w + .012
		w1 = .008 + .001 * (k - 5)
		out.append(skin([(z1 + w1, r - .001), (z1 + w1, r + t), (z1, r + t), (z1, r - .001)], 24, kind=METAL, col=STEEL if k < 9 else ANO))
	for i in range(n):
		a = math.pi / 2 + (i - (n - 1) / 2) * (2 * math.pi / n if n > 2 else math.radians(70))
		d = np.array([math.cos(a), math.sin(a), 0])
		f = d * (r + t - .001) + np.array([0, 0, zi])
		out.append(stud(f, d, .0125, .0115, 6, BRASS))
		p = f + d * .011
		if LIGHT:
			out.append(pipe([p - d * .003, p - d * .012 + [0, 0, .150]], .0045, 6, kind=BRUSHED, col=BRAID))
			continue
		out.append(cyl(.0052, .010, 6, 0, "z", caps=(True, False), kind=METAL, col=ANO_RED).move(*(p + [0, 0, .001])))
		out.append(braided(spline([p + [0, 0, .004], p + [0, 0, .030], p + d * .002 + [0, 0, .060], p - d * .004 + [0, 0, .100], p - d * .012 + [0, 0, .150]], 3), .0040, 5))
	return out


# =============================================================================
# loose grip: mud flaps; tyres are painted by car_parts.gd
# =============================================================================

def flap(k):
	"""Rubber behind the wheel under an alloy bar: longer each level; printed from 3, a stripe from 5, a second bar and stays from 7."""
	w = .33
	h = .24 + .012 * k
	n = 5 if LIGHT else 9
	y = np.linspace(.012, -h, n)
	z = -.004 - .030 * (np.clip(-y, 0, None) / .36) ** 2
	th = np.interp(-y, [0, h - .03, h - .02, h], [.0050, .0050, .0085, .0085]) / 2
	x = np.array([-w / 2, -w / 2 + .004, w / 2 - .004, w / 2])
	# a lath: front and back, the corners at the foot cut
	def lay(s, inset):
		cut = np.interp(-y, [0, h - .035, h], [0, 0, .030])
		return np.stack([np.stack([np.sign(x) * (w / 2 - cut - (0 if abs(q) > 0 else 0)) if False else np.sign(q) * (abs(q) - cut), y, z + s * th * (0 if False else 1)], 1) for q in x], 0)
	f, b = lay(1, 0), lay(-1, 0)
	G = np.concatenate([f, b[::-1]], 0)
	body = outward(sheet(G, closed_u=True, angle=40, kind=SATIN, col=RUBBER))
	out = [body]
	bar = slab(w + .012, .030, .014, .003, 1, kind=BRUSHED, col=STEEL).move(0, -.006, -.004)
	out.append(bar)
	for i in range(4 if k < 7 else 6):
		q = (i + .5) / (4 if k < 7 else 6) - .5
		out.append(stud((q * w * .94, -.006, -.0108), (0, 0, -1), .010, .004))
	def back(yy):
		return np.interp(-yy, -y, z - th)
	def printed(p, y0, lift=.0008): # bends a patch that faces -z over the rubber's back
		p.P[:, 1] += y0
		p.P[:, 2] = back(p.P[:, 1]) - lift
		return p.shade(80)
	if k >= 3:
		ww = .22 + .006 * k
		ar = (atlas.TYRES[3] - atlas.TYRES[2]) * atlas.H / ((atlas.TYRES[1] - atlas.TYRES[0]) * atlas.W)
		out.append(printed(face_to(patch(atlas.TYRES, ww, ww * ar, 1, 2, kind=SATIN, col=RUBBER), (0, 0, -1)), -.10 - .003 * k))
	if k >= 5:
		m = .018 + .002 * (k - 5)
		s = sheet(np.array([[[sx * w * .485, yy, 0] for yy in np.linspace(-m, m, 3)] for sx in (1, -1)]), angle=80, kind=ACCENT, col=0xffffff)
		if s.N[:, 2].mean() > 0:
			s.flip()
		out.append(printed(s, -h * .70))
	if k >= 7: # a second bar low down and two stays
		yb = -h * .52
		out.append(box(w + .004, .018, .008, kind=BRUSHED, col=0x8f949c).move(0, yb, back(yb) - .003))
		for sx in (1, -1):
			out.append(pipe([(sx * w * .40, yb, back(yb) + .008), (sx * w * .36, .012, .105)], .0045, 5, kind=METAL, col=0x8f949c))
	if k >= 9: # brushes along the foot
		out.append(box(w - .07, .020, .013, kind=MATTE, col=0x2a2b2f).move(0, -h + .012, back(-h)))
	return out


# =============================================================================
# weight: hub covers
# =============================================================================

def cover_radius(k):
	return .37 * (.205 + .048 * min(k, 3) + .016 * max(k - 3, 0))


def cover(k):
	"""A carbon dish round the wheel nut: 1-3 a cap, 4-6 with windows, 7-10 a turbofan with more and more blades."""
	ro, ri = cover_radius(k), .0445
	t = .0045
	seg = 32
	n = 0 if k < 4 or LIGHT else 5 + (k - 4) if k < 7 else 8 + (k - 7)
	holes = []
	r0, r1 = ri + .022, ro - .014
	for i in range(n):
		a = np.linspace(0, 1, 5)
		half = math.pi / n * (.52 if k < 7 else .46)
		sw = .30 if k < 7 else .55 # (they lean back)
		m = i / n * 2 * math.pi
		q = np.array([[m - half, r0], [m + half, r0], [m + half + sw * .5, (r0 + r1) / 2], [m + half + sw, r1], [m - half + sw, r1], [m - half + sw * .5, (r0 + r1) / 2]])
		h = np.stack([q[:, 1] * np.cos(q[:, 0]), q[:, 1] * np.sin(q[:, 0])], 1)
		holes.append(h if k >= 7 else round_poly(h, [.006, .006, 0, .006, .006, 0], 1))
	dish = prism(ellipse(ro, ro, _n(seg)), t, 0, holes=[ellipse(ri, ri, _n(20))] + holes, bottom=False, axis="x", centre=False, kind=CARBON, col=CF)
	out = [dish]
	# the ring that clamps it, screws in it
	out.append(skin([(t + .006, ri - .002), (t + .006, ri + .009), (t - .001, ri + .0115)], 22, "x", kind=METAL, col=TI))
	for i in range(3 + (k + 1) // 3):
		a = i / (3 + (k + 1) // 3) * 2 * math.pi
		out.append(stud((t + .0055, (ri + .0045) * math.sin(a), (ri + .0045) * math.cos(a)), (1, 0, 0), .0066, .003, col=0x55585e))
	# its edge: rolled, from 5 on with a coloured line
	out.append(skin([(t - .0005, ro - .0045), (t + .002, ro - .0005), (-.004, ro + .0018)], seg, "x", kind=CARBON if k < 5 else ACCENT, col=CF if k < 5 else 0xffffff))
	if k >= 7:
		hgt = .0085 + .0015 * (k - 7)
		for i in range(n):
			m = (i - .5) / n * 2 * math.pi
			s = np.linspace(0, 1, 3)
			rr = r0 - .004 + (r1 + .006 - r0) * s
			aa = m + .55 * s * (rr[-1] > 0)
			base = np.stack([np.full(3, t - .001), rr * np.sin(aa), rr * np.cos(aa)], 1)
			lean = np.stack([np.zeros(3), np.cos(aa), -np.sin(aa)], 1) * -.004
			topp = base + np.array([1.0, 0, 0]) * (hgt * np.array([.35, 1, .5]))[:, None] + lean
			w = np.stack([np.zeros(3), np.cos(aa), -np.sin(aa)], 1) * .0011
			G = np.stack([base - w, topp - w * .6, topp + w * .6, base + w], 1)
			q = sheet(G, closed_v=False, angle=50, kind=CARBON, col=CF)
			out.append(_ends(q, G))
	return out


def _ends(q, G):
	"""A blade's sheet (rows of four round its section) closed at both ends and turned the right way."""
	k = len(G)
	V = G.reshape(-1, 3)
	T = np.concatenate([grid_tris(k, 4, False, True), [[0, 2, 1], [0, 3, 2]], np.array([[0, 1, 2], [0, 2, 3]]) + (k - 1) * 4])
	return outward(Part(V, T, angle=50, kind=q.kind, col=q.col))


# =============================================================================
# brakes
# =============================================================================

def disc(k):
	"""1 grooved steel; 2 drilled too; 3 floating on gold bobbins; 4 carbon-ceramic; 5 carbon on a gold bell."""
	r = .2
	ri = r * (.66 - .025 * k)
	hs = []
	if k >= 2 and not LIGHT:
		rows = [.80, .91] if k < 4 else [.76, .90]
		n = 15 if k < 4 else 18
		for j, q in enumerate(rows):
			for i in range(n):
				a = (i + j / len(rows)) / n * 2 * math.pi
				hs.append(ellipse(.0042, .0042, 5) + np.array([math.cos(a), math.sin(a)]) * r * q)
	col = 0xa4a6aa if k < 4 else 0x46474b if k == 4 else 0x2c2c2f
	v, f = tri2d(ellipse(r, r, _n(38)), [ellipse(ri, ri, _n(24))[::-1]] + [q[::-1] for q in hs])
	face = Part(np.c_[np.zeros(len(v)), v[:, 1], v[:, 0]], f, N=np.tile([1.0, 0, 0], (len(v), 1)), kind=DISC, col=col)
	nn = np.cross(face.P[face.T[:, 1]] - face.P[face.T[:, 0]], face.P[face.T[:, 2]] - face.P[face.T[:, 0]])
	face.T[nn[:, 0] < 0] = face.T[nn[:, 0] < 0][:, ::-1]
	out = [face]
	if hs:
		out.append(_facing(lathe([(-.003, r * .97), (-.003, ri + .004)], 24, "x", kind=MATTE, col=0x070707), 0))
	edge = lathe([(0, r), (-.012, r)], _n(38), "x", kind=DISC, col=0x6d6e72 if k < 4 else 0x2a2a2c)
	out.append(_radial(edge))
	# grooves: curved, dark
	g = 0 if LIGHT else [8, 10, 12, 0, 8][k - 1]
	for i in range(g):
		s = np.linspace(0, 1, 4)
		rr = ri + .006 + (r * .985 - ri - .006) * s
		a = i / g * 2 * math.pi + .34 * s ** 1.3
		c = np.stack([np.full(4, .0006), rr * np.sin(a), rr * np.cos(a)], 1)
		w = np.stack([np.zeros(4), np.cos(a), -np.sin(a)], 1) * .0014
		out.append(_facing(sheet(np.stack([c - w, c + w], 1), angle=80, kind=MATTE, col=0x141416), 0))
	# the bell
	gold = 0xb98a35
	bc = [0x2b2d31, 0x2b2d31, 0x2b2d31, gold, gold][k - 1]
	bell = _facing(lathe([(.0165, .040), (.0165, ri * .74), (.0030, ri * .90), (.0030, ri + .001)], _n(24), "x", kind=BRUSHED if k >= 4 else SATIN, col=bc, angle=30), 0)
	out.append(bell)
	n = [8, 8, 8, 10, 10][k - 1]
	for i in range(n):
		a = (i + .5) / n * 2 * math.pi
		out.append(stud((.0, math.sin(a) * (ri - .001), math.cos(a) * (ri - .001)), (1, 0, 0), .0125 + .0008 * k, .0085, 6, 0xb4b7bd if k < 3 else BRASS))
		if k >= 3 and not LIGHT: # windows in the bell
			q = ellipse(.0085, .0055, 6)
			p = Part(np.c_[np.full(6, .0171), q], [[0, j, j + 1] for j in range(1, 5)], N=np.tile([1.0, 0, 0], (6, 1)), kind=MATTE, col=0x060607)
			b = (i / n) * 2 * math.pi
			out.append(_facing(p.move(0, ri * .60, 0).rot("x", b), 0))
	return out


def _facing(p, ax, s=1):
	"""Turned so that it faces +ax (s = -1: -ax)."""
	return p.flip() if p.N[:, ax].mean() * s < 0 else p


def _radial(p):
	return p.flip() if (p.N * p.P * [0, 1, 1]).sum() < 0 else p


def caliper(k):
	"""The outer half of a monobloc: two pistons at 1, one more each level, so it reaches further round the disc."""
	r = .2
	ro, ri = .2240, .118
	span = math.radians([34, 37.5, 42, 47, 52][k - 1])
	x0, x1 = .0015, .0345
	n = 5 if LIGHT else 9
	a = np.linspace(-span, span, n)
	# the outline: scalloped inside between the pistons
	m = k + 1
	inner = ri + .008 * (.5 - .5 * np.cos((a + span) / (2 * span) * m * 2 * math.pi)) if False else np.full(n, ri)
	o = np.concatenate([np.stack([ro * np.sin(a), ro * np.cos(a)], 1), np.stack([inner * np.sin(a), inner * np.cos(a)], 1)[::-1]])
	o = round_poly(o, [.014] + [0] * (n - 2) + [.014, .020] + [0] * (n - 2) + [.020], 1 if LIGHT else 2)
	# (outline: across, radial) pushed along x
	b = prism(o, x1 - x0, 0 if LIGHT else .007, seg=1, bottom=False, centre=False, kind=GLOSS, col=RED, angle=45)
	M = np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]) # (outline x -> -z, y -> y, z -> x)
	out = [b.xf(M, (x0, 0, 0))]
	at = lambda ang, rad, x: np.array([x, rad * math.cos(ang), -rad * math.sin(ang)])
	pr = .172
	for i in range(m):
		q = (i + .5) / m * 2 - 1
		c = at(q * span * .92, pr, 0)
		rr = min(.0225, span * 1.84 * pr / m * .40)
		out.append(skin([(.0042, 0), (.0042, rr * .92), (-.0015, rr)], 12, "x", kind=GLOSS, col=RED).move(x1, c[1], c[2]))
		out.append(stud((x1 + .0040, c[1], c[2]), (1, 0, 0), rr * 1.24, .0032, 6, STEEL))
	for i in range(m + 1): # the bolts that hold the bridge, ribs between the pistons
		q = i / m * 2 - 1
		c = at(q * span * .90, ro - .0125, x1)
		out.append(stud(c - [.0005, 0, 0], (1, 0, 0), .010, .004, col=0x9a9da3))
	# cooling slots through the bridge, seen as dark cuts along the outer edge
	for i in range(0 if LIGHT else m):
		q = (i + .5) / m * 2 - 1
		c = at(q * span * .90, ro - .013, x1 + .0004)
		s = box(.0012, .006, span * 1.8 * ro / m * .42, kind=MATTE, col=0x070708)
		out.append(s.rot("x", -q * span * .90 * -1.0 if False else q * span * .90 * -1.0).move(*c))
	# the name, along the inner edge
	reg = atlas.WORDMARK
	ar = (reg[3] - reg[2]) * atlas.H / ((reg[1] - reg[0]) * atlas.W)
	w = min(.118, span * 2 * .130 * .78)
	p = patch(reg, w, w * ar * 1.05, 3 if LIGHT else 6, 1, kind=GLOSS, col=RED)
	ang = p.P[:, 0] / .134
	rad = .134 + p.P[:, 1] * 1.0
	p.P = np.stack([np.full(len(ang), x1 + .0006), rad * np.cos(ang), -rad * np.sin(ang)], 1)
	p.shade(80)
	out.append(_facing(p, 0))
	return out


# =============================================================================
# suspension: coil-overs, dark, inside the wheel houses
# =============================================================================

def coil(k):
	"""A coil-over: 1 a thin spring; 2 thicker; 3 a gas bottle; 4 a helper spring on top; 5 two adjusters and the thickest wire."""
	L = .40
	out = []
	r = .026 + .0032 * k
	wire = .0042 + .0009 * k
	dk = dict(kind=SATIN, col=0x15171a)
	out.append(skin([(L, .011), (L * .44, .011)], 9, "y", kind=METAL, col=0x7d8087)) # the rod
	out.append(skin([(L * .60, .010), (L * .595, .0195), (.045, .0195), (.03, .010)], 11, "y", **dk)) # the body
	for y0 in () if LIGHT else (.0, L): # the eyes
		out.append(skin([(.012, .004), (.012, .0180), (-.012, .0180), (-.012, .004)], 7, "x", kind=SATIN, col=GRAPHITE).move(0, y0, 0))
	out.append(None if LIGHT else cyl(.012, .035, 6, .0, "y", caps=(False, False), kind=SATIN, col=GRAPHITE).move(0, L - .025, 0))
	lo, hi = .115 - .006 * k, L - .045
	s = r + wire * .6
	out.append(skin([(hi + .014, .008), (hi + .006, s + .003), (hi, s + .003), (hi, .010)], 12, "y", kind=SATIN, col=GRAPHITE)) # the top plate
	for i in range(1 if LIGHT else 2): # the ring the spring stands on, with its lock ring
		y = lo - .004 - i * .011
		out.append(skin([(y, .018), (y - .001, s + .004 - i * .006), (y - .0085, s + .004 - i * .006), (y - .0085, .018)], 12, "y", kind=METAL, col=0x4a4e56 if i == 0 else 0x6a4a1c if k == 5 else 0x3a3d44))
	turns = 5.6 - .25 * k
	top = hi
	if k >= 4 and not LIGHT: # the helper spring: flat wire, on a ring
		top = hi - .050
		out.append(_spring(s * .97, .0026, top + .006, hi - .001, 3, 8, 3, 1.8))
		out.append(skin([(top + .003, .015), (top + .003, s + .003), (top - .004, s + .003), (top - .004, .015)], 12, "y", kind=METAL, col=0x4a4e56))
	out.append(_spring(r, wire, lo - .002 + wire * .5, top - wire * .5, turns, 8, 4))
	if k >= 3: # the gas bottle beside it, its hose
		b = .017 + .0015 * (k - 3)
		l = .115 + .012 * (k - 3)
		x = -(s + b + .008)
		out.append(shell([(L * .92, 0), (L * .91, b), (L * .92 - l, b), (L * .90 - l, 0)], 11, "y", kind=SATIN, col=0x24272c).move(0, 0, x))
		out.append(skin([(L * .92 - l * .3, b - .001), (L * .92 - l * .3, b + .0025), (L * .92 - l * .3 - .010, b - .001)], 10, "y", kind=METAL, col=0x55585e).move(0, 0, x))
		out.append(None if LIGHT else pipe(spline([(0, L * .97, x), (0, L * 1.02, x * .75), (0, L * 1.01, x * .35), (0, L * .955, -.008)], 5), .0045, 5, kind=SATIN, col=0x3d4046))
		out.append(box(.012, .010, abs(x), kind=SATIN, col=GRAPHITE).move(0, L * .90, x / 2))
	return out


def _spring(r, wire, y0, y1, turns, seg, sides, flat=1.0):
	if LIGHT:
		seg, sides, turns = 5, 3, turns * .7
	n = int(turns * seg)
	t = np.linspace(0, 1, n + 1)
	a = t * turns * 2 * math.pi
	c = np.stack([r * np.cos(a), y0 + (y1 - y0) * t, r * np.sin(a)], 1)
	v = np.linspace(0, 2 * math.pi, sides, endpoint=False)
	out = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
	G = c[:, None] + wire * (np.cos(v)[None, :, None] * out[:, None] + flat * np.sin(v)[None, :, None] * np.array([0, 1.0, 0]))
	return outward(sheet(G, closed_v=True, angle=90, kind=SATIN, col=GRAPHITE))


# =============================================================================
# supercharger
# =============================================================================

def _loop(w, h, r, n=5, y0=0.0, x0=0.0):
	return rrect(w, h, r, 1 if LIGHT else n) + [x0, y0]


def loft(sections, zs, **kw):
	"""A skin through closed outlines [(x, y)] at zs, closed at neither end."""
	G = np.stack([np.c_[s, np.full(len(s), z)] for s, z in zip(sections, zs)], 0)
	p = sheet(G, closed_v=True, angle=kw.pop("angle", 45), **kw)
	c = np.stack([np.r_[s.mean(0), z] for s, z in zip(sections, zs)])
	near = c[np.argmin(np.abs(p.P[:, 2:3] - np.asarray(zs)[None]), 1)]
	return p.flip() if ((p.P - near) * p.N * [1, 1, 0]).sum() < 0 else p


def pulley(r, w, teeth, **kw):
	a = np.arange(teeth * 4) / (teeth * 4) * 2 * math.pi
	q = r - .0025 * np.tile([0, 0, 1, 1], teeth)
	return prism(np.stack([q * np.cos(a), q * np.sin(a)], 1), w, 0, kind=BRUSHED, col=0x8c9097, **kw)


def roots(k):
	"""A roots blower: a ribbed twin-lobe case between two plates, its belt in front, a carbon intake with throttle plates on top."""
	w, h, l = .200 + .016 * k, .080 + .010 * k, .25 + .030 * k
	out = []
	alu, cast = 0xb9bdc4, 0x8d9199
	# the foot: a manifold down through the bonnet and its rubber seal
	out.append(slab(w + .045, .110, l + .030, .010, 1, kind=SATIN, col=0x24262a).move(0, -.045, 0))
	out.append(box(w + .064, .012, l + .050, kind=MATTE, col=RUBBER).move(0, -.004, 0))
	# the case: two lobes side by side
	def lobe(g=0.0, n=8):
		n = 4 if LIGHT else n
		R = h / 2 + g
		c = w / 2 - h / 2
		b = np.linspace(-math.pi / 2, math.pi * .62, n)
		right = np.stack([c + R * np.cos(b), h / 2 + R * np.sin(b)], 1)
		right[0, 1] = -g * .5
		o = np.concatenate([right, [(0, h * .86 + g)], (right * [-1, 1])[::-1]])
		return o + [0, .010]
	out.append(outward(prism(lobe(), l, 0, kind=BRUSHED, col=cast, angle=50)))
	ribs = 0 if LIGHT else 4 + k
	for i in range(ribs):
		z = -l / 2 + .030 + (l - .060) * i / (ribs - 1)
		out.append(prism(lobe(.006, 7), .0060, 0, kind=BRUSHED, col=alu, angle=50).move(0, 0, z))
	for sz in (1, -1): # the end plates and their screws
		out.append(prism(lobe(.011, 9), .016, 0 if LIGHT else .003, seg=1, kind=BRUSHED, col=alu, angle=40).move(0, 0, sz * l / 2))
		for i in range(0 if LIGHT else 6):
			b = [-.35, .35, 1.25][i % 3]
			s = 1 if i < 3 else -1
			c = np.array([s * (w / 2 - h / 2 + (h / 2 + .003) * math.cos(b)), .010 + h / 2 + (h / 2 + .003) * math.sin(b), sz * (l / 2 + .0078)])
			out.append(stud(c, (0, 0, sz), .009, .004))
	# the drive: a snout, a toothed pulley, the belt down into the car, a tensioner
	pr = .046 + .003 * k
	py = .010 + h * .55
	zf = l / 2 + .008
	out.append(shell([(zf + .052, 0), (zf + .052, .020), (zf + .030, .022), (zf + .012, .036), (zf - .004, .040), (zf - .004, 0)], 18, kind=BRUSHED, col=cast).move(0, py, 0))
	zp = zf + .040
	out.append(pulley(pr, .034, 6 if LIGHT else 16 + k).move(0, py, zp))
	out.append(skin([(zp + .0195, pr - .012), (zp + .0195, pr + .004), (zp + .0165, pr + .004)], 20, kind=BRUSHED, col=alu).move(0, py, 0))
	out.append(shell([(zp + .026, 0), (zp + .026, .012), (zp + .018, .018), (zp + .016, .018), (zp + .016, 0)], 12, kind=METAL, col=ANO_RED if k >= 4 else STEEL).move(0, py, 0))
	bl = []
	for q in np.linspace(0, math.pi, 11):
		bl.append((math.cos(q) * (pr + .003), py + math.sin(q) * (pr + .003)))
	bl = [(pr * .72, -.095)] + bl + [(-pr * .72, -.095)]
	bl = np.array(bl)
	nn = np.gradient(bl, axis=0)
	nn = norm(np.stack([nn[:, 1], -nn[:, 0]], 1)) * .0032
	o = np.concatenate([bl + nn, (bl - nn)[::-1]])
	out.append(prism(o, .028, .0, kind=MATTE, col=0x141416, angle=40).move(0, 0, zp))
	out.append(shell([(zp + .016, 0), (zp + .016, .017), (zp - .016, .017), (zp - .016, 0)], 14, kind=SATIN, col=0x2a2c30).move(pr * .72 + .017, -.012 + .02, 0))
	# the intake: a carbon hat open to the front
	iw, ih, il = .135 + .022 * k, .060 + .010 * k, l * .94
	y0 = .010 + h * .93
	zs = np.array([il / 2 + .030, il / 2 + .012, il * .22, -il * .10, -il * .36, -il / 2])
	hs = np.array([1.0, 1.0, .97, .84, .55, .22]) * ih
	ws = np.array([1.0, .99, .95, .90, .85, .80]) * iw
	st = [_loop(a, b, min(.020, b * .42), 4, y0 + b / 2) for a, b in zip(ws, hs)]
	hat = loft(st, zs, kind=CARBON, col=CF)
	out.append(hat)
	c = st[0].mean(0)
	inn = [c + (st[0] - c) * [q, p] for q, p in ((1, 1), (1.012, 1.03), (.985, .975), (.955, .92), (.95, .91))]
	out.append(_mouth(loft(inn, [zs[0], zs[0] + .004, zs[0] + .006, zs[0] + .002, zs[0] - .050], kind=CARBON, col=CF, angle=60)))
	back = c + (st[0] - c) * [.95, .91]
	out.append(_facing(Part(*_fan(back, zs[0] - .046), kind=MATTE, col=0x0a0a0b), 2))
	m = 1 if k < 2 else 2 if k < 4 else 3 # the throttle plates
	tr = min((iw * .90) / (2 * m), ih * .40) * .93
	for i in range(m):
		x = (i - (m - 1) / 2) * iw * .92 / m
		out.append(ring([(zs[0] - .045, tr - .004), (zs[0] - .036, tr + .002), (zs[0] - .036, tr - .004)], 14, kind=METAL, col=alu).move(x, c[1], 0))
		out.append(shell([(.0015, 0), (.0015, tr - .004), (-.0015, tr - .004), (-.0015, 0)], 14, kind=METAL, col=BRASS).rot("x", .38).move(x, c[1], zs[0] - .036))
	out.append(cyl(.0032, iw * .86, 6, 0, "x", kind=METAL, col=STEEL).move(0, c[1], zs[0] - .034))
	if k >= 3 and not LIGHT: # fuel rails with braided lines
		for sx in (1, -1):
			x = sx * (iw / 2 + .020)
			y = y0 + .010
			out.append(box(.018, .018, il * .82, kind=METAL, col=ANO).move(x, y, 0))
			for i in range(k):
				z = il * .32 * (2 * i / (k - 1) - 1)
				out.append(cyl(.006, .030, 6, 0, "y", caps=(False, False), kind=METAL, col=STEEL).move(x, y - .014, z))
			out += an((x, y, -il * .41), (0, 0, -1))
			out.append(braided(spline([(x, y, -il * .41 - .014), (x * 1.02, y - .002, -il * .41 - .05), (x * 1.05, y - .05, -il * .41 - .075), (x * 1.0, -.03, -il * .41 - .06)], 9), .0055, 7))
	if k >= 5:
		out.append(_text_on_top(atlas.WORDMARK, iw * .74, y0, zs, hs, il))
	return out


def _mouth(p):
	"""An intake's lip: the sections run outwards first and then in, so its own turning decides: faces forward at the lip."""
	f = p.P[:, 2] > p.P[:, 2].max() - .003
	return p.flip() if p.N[f, 2].mean() < 0 else p


def _fan(o, z):
	n = len(o)
	V = np.r_[np.c_[o, np.full(n, z)], [np.r_[o.mean(0), z]]]
	return V, [[n, i, (i + 1) % n] for i in range(n)]


def _text_on_top(region, w, y0, zs, hs, il):
	"""Lettering across the top of an intake, read from behind."""
	ar = (region[3] - region[2]) * atlas.H / ((region[1] - region[0]) * atlas.W)
	p = patch(region, w, w * ar, 1, 2, kind=CARBON, col=CF)
	x, v = -p.P[:, 0], p.P[:, 1]
	z = v + il * .10
	y = y0 + np.interp(z, np.asarray(zs)[::-1], np.asarray(hs)[::-1]) + .0010
	p.P = np.stack([x, y, z], 1)
	p.shade(80)
	return _facing(p, 1)


def airbox(k, sides=(1,), twin=True):
	"""Sealed carbon intakes with a filter in their mouths, clamped down; from 2 on charge pipes, from 3 on the supercharger's
	snail beside them; twin: the one on one side of a fin (its inner side at x = .046)."""
	out = []
	l = .30 + .035 * k
	h = .070 + .013 * k
	w = (.085 + .010 * k) if twin else (.17 + .018 * k)
	xc = .046 + w / 2 if twin else 0.0
	alu = 0xc2c6cc
	for sx in (sides if twin else (1,)):
		zs = np.array([.50, .44, .20, -.05, -.28, -.42, -.50]) * l
		hh = np.array([1.0, 1.0, 1.0, .93, .70, .40, .12]) * h
		ww = np.array([1.0, 1.0, .98, .95, .86, .72, .50]) * w
		st = [_loop(a, b + .05, min(.026, (b + .05) * .42, a * .42), 4, b / 2 - .025, sx * xc) for a, b in zip(ww, hh)]
		out.append(loft(st, zs, kind=CARBON, col=CF))
		out.append(_facing(Part(*_fan(st[-1], zs[-1]), angle=40, kind=CARBON, col=CF), 2, -1))
		c = np.array([sx * xc, h / 2 - .025])
		o = st[0]
		rg = [c + (o - c) * [a, b] for a, b in ((1.0, 1.0), (1.02, 1.015), (.96, .965), (.90, .92), (.88, .90))]
		out.append(_mouth(loft(rg, [zs[0], zs[0] + .006, zs[0] + .010, zs[0], zs[0] - .05], kind=GLOSS, col=0x101113, angle=60)))
		fl = Part(*_fan(c + (o - c) * [.89, .91], zs[0] - .022), kind=GRILLE, col=0x5a5e66)
		fl.UV = fl.P[:, :2] / .013
		out.append(_facing(fl, 2))
		# a seam with its band and two clips
		z = l * .10
		j = _loop(w * .97 + .006, h * .975 + .056, .028, 4, h * .975 / 2 - .025, sx * xc)
		jn = _loop(w * .97 - .004, h * .975 + .046, .024, 4, h * .975 / 2 - .025, sx * xc)
		if not LIGHT:
			out.append(loft([jn, j, j, jn], [z - .006, z - .0055, z + .0055, z + .006], kind=BRUSHED, col=alu))
		for q in ((-.28, .28) if w > .11 else (0,)):
			out.append(box(.016, .007, .036, kind=METAL, col=0x6f737a).move(sx * xc + q * w, h * .985 + .003, z))
		if k >= 5:
			ar = (atlas.WORDMARK[3] - atlas.WORDMARK[2]) * atlas.H / ((atlas.WORDMARK[1] - atlas.WORDMARK[0]) * atlas.W)
			ln = l * .36
			p = patch(atlas.WORDMARK, ln, ln * ar, 3, 1, kind=CARBON, col=CF)
			a, b = p.P[:, 0].copy(), p.P[:, 1].copy()
			# on the outer flank, read from the side: forward to the left on the left flank
			zz = -sx * a - l * .16
			hw = np.interp(zz, zs[::-1], ww[::-1]) / 2
			p.P = np.stack([sx * (xc + hw + .0008), np.interp(zz, zs[::-1], hh[::-1]) * .42 + b, zz], 1)
			p.shade(80)
			out.append(_facing(p, 0, sx))
	for sx in sides if twin else (1, -1):
		x0 = xc + w / 2 - .012
		if k >= 2: # the charge pipe: out of the box, down through the deck; blue hoses with clamps at both ends
			r = .020 + .0015 * k
			for i in range(1 if k < 4 else 2):
				z = -l * (.10 if i == 0 else .30)
				y = min(h * .52, h - r - .012) * (1.0 if i == 0 else .62)
				pa = spline([(sx * x0, y, z), (sx * (x0 + .050), y, z - .002), (sx * (x0 + .050 + r * 1.6), y - r * .7, z - .006), (sx * (x0 + .056 + r * 1.9), y - r * 2.4, z - .008), (sx * (x0 + .056 + r * 1.9), -.06, z - .008)], 9)
				out.append(pipe(pa, r, 12, kind=METAL, col=alu))
				for s0, s1 in ((0, 3), (6, 8)):
					pp = pa[s0:s1]
					out.append(pipe(pp, r + .003, 12, kind=SATIN, col=ANO))
					for e, d in () if LIGHT else ((pp[-1] * .85 + pp[-2] * .15, pp[-1] - pp[-2]),) if s0 == 0 else ((pp[0] * .85 + pp[1] * .15, pp[1] - pp[0]),):
						out.append(skin([(.004, r + .002), (.003, r + .0050), (-.003, r + .0050), (-.004, r + .002)], 10, kind=METAL, col=STEEL).xf(frame(d), e))
		if k >= 3: # the snail: a volute with its inlet and a pulley
			R = .034 + .006 * k
			c = np.array([sx * (x0 + .028 + R * .5), R * .92 + .004, l * .24])
			a = np.linspace(-.3, 1.62 * math.pi, 15)
			rr = np.linspace(R * .20, R * .47, 15)
			pa = np.stack([np.zeros(15), R * .80 * np.sin(a), R * .80 * np.cos(a)], 1)
			pa = np.concatenate([pa, [pa[-1] + [0, -.02, -.028], pa[-1] + [0, -.05, -.036], pa[-1] + [0, -.11, -.038]]])
			rr = np.r_[rr, [rr[-1]] * 3]
			v = pipe(pa, rr, 10, up=(1, 0, 0), kind=BRUSHED, col=alu)
			out.append(v.move(*c))
			ax = sx
			out.append(ring([(ax * .000, R * .30), (ax * .018, R * .34), (ax * .034, R * .46), (ax * .037, R * .50), (ax * .034, R * .54), (ax * .012, R * .50), (-ax * .010, R * .70)], 18, "x", kind=BRUSHED, col=0xd3d6db).move(*c))
			out.append(None if LIGHT else shell([(ax * .022, 0), (ax * .012, R * .12), (ax * .004, R * .34), (ax * -.002, R * .34), (ax * -.002, 0)][::1], 12, "x", kind=METAL, col=0x8d9096).move(*c))
			for i in range(0 if LIGHT else 6): # the wheel's blades
				b = i / 6 * 2 * math.pi
				out.append(box(.012, R * .24, .002, kind=METAL, col=0xa9adb3).rot("y", .5).move(ax * .006, R * .20, 0).rot("x", b).move(*c))
	return out


# =============================================================================
# aero: the skirt, its fins; the wing
# =============================================================================

def skirt(k):
	"""The blade along the left sill: flat on the inside, its outer edge turned up; tapered at both ends."""
	out_, up = .040 + .005 * k, .010 + .005 * k
	n = 9 if LIGHT else 17
	z = np.linspace(-.5, .5, n)
	t = np.minimum(z + .5, .5 - z) * 2
	f = np.clip(t / .16, 0, 1) ** .5 * .82 + .18
	rows = []
	th = .0032
	for zi, fi in zip(z, f):
		a = np.array([(-.030, 0), (out_ * fi * .55, 0), (out_ * fi * .85, up * fi * .28), (out_ * fi, up * fi)])
		d = np.gradient(a, axis=0)
		nn = norm(np.stack([-d[:, 1], d[:, 0]], 1)) * th
		o = np.concatenate([a + nn, (a - nn)[::-1]])
		rows.append(np.c_[o, np.full(len(o), zi)])
	G = np.array(rows)
	b = outward(Part(np.concatenate([G.reshape(-1, 3)]), np.concatenate([grid_tris(n, 8, False, True), _strip8(0), _strip8((n - 1) * 8)[:, ::-1]]), angle=50, kind=CARBON, col=CF))
	out = [b]
	# a bead of colour along the edge
	e = np.stack([out_ * f, up * f + th * .5, z], 1)
	out.append(pipe(e, .0030, 4, kind=ACCENT, col=0xffffff))
	return out


def _strip8(o):
	return np.array([[0, 7, 6], [0, 6, 1], [1, 6, 5], [1, 5, 2], [2, 5, 4], [2, 4, 3]]) + o


def fin(k):
	"""A swept fin standing on the skirt, its foot at the origin."""
	h = .070 + .009 * k
	o = round_poly([(.060, -.004), (.052, .012), (-.008, h), (-.062, h * 1.04), (-.074, h * .55), (-.080, -.004)], [0, .02, .02, .008, 0, 0], 2) if not LIGHT else np.array([(.060, -.004), (-.008, h), (-.062, h * 1.04), (-.080, -.004)])
	return [plate(o, .0050, 0, kind=CARBON, col=CF), plate([(-.012, h * .975), (-.060, h * 1.015), (-.0645, h * .86), (-.002, h * .82)], .0062, 0, kind=ACCENT, col=0xffffff),
		None if LIGHT else box(.022, .006, .070, kind=SATIN, col=0x222428).move(0, .0015, -.012)]


def _element(chord, at, a, thick, camber, n):
	"""One element of the wing: chord, its leading edge (z back, y), its angle."""
	o = airfoil(chord, thick, camber, n) # (back, up)
	c, s = math.cos(a), math.sin(a)
	q = np.stack([at[0] + o[:, 0] * c - o[:, 1] * s, at[1] + o[:, 0] * s + o[:, 1] * c], 1)
	return q


def wing_levels(k):
	a = .10 + .035 * k
	if k <= 2:
		return [(1.0, (0, 0), a, .105, .075)], a
	if k <= 4:
		f = .30 + .03 * (k - 3)
		m = 1.0 - f + .05
		end = (m * math.cos(a), m * math.sin(a))
		return [(m, (0, 0), a, .12, .075), (f, (end[0] - .035, end[1] + .035), a + .36 + .06 * (k - 3), .11, .06)], a
	m = .60
	e = (m * math.cos(a), m * math.sin(a))
	b = a + .32
	g = (e[0] - .035 + .27 * math.cos(b), e[1] + .035 + .27 * math.sin(b))
	return [(m, (0, 0), a, .13, .075), (.27, (e[0] - .035, e[1] + .035), b, .12, .06), (.22, (g[0] - .03, g[1] + .034), b + .34, .12, .06)], a


def wing(k):
	"""The section pushed across; 1 one plane, 2 with a gurney, 3 two elements, 4 a bigger flap, 5 three elements."""
	el, a = wing_levels(k)
	out = []
	for i, (c, at, an_, th, cam) in enumerate(el):
		q = _element(c, at, an_, th, cam, 6 if LIGHT else 13 if i == 0 else 10)
		o = np.stack([-q[:, 0], q[:, 1]], 1) # (z, y)
		out.append(prism(o, 1.0, 0, axis="x", kind=CARBON, col=CF, angle=38))
	if k >= 2:
		c, at, an_, th, cam = el[-1]
		z, y = -(at[0] + c * math.cos(an_)), at[1] + c * math.sin(an_)
		d = np.array([math.sin(an_), math.cos(an_)]) # (up from the surface: z, y)
		hh = .040 + .006 * k
		w = np.array([-math.cos(an_), math.sin(an_)]) * .012
		o = np.array([(z, y - .01), (z + d[0] * hh, y + d[1] * hh), (z + d[0] * hh + w[0], y + d[1] * hh + w[1]), (z + w[0], y - .01 + w[1])])
		out.append(prism(o, .998, 0, axis="x", kind=ACCENT, col=0xffffff, angle=30))
	return out


def wplate(k):
	"""An end plate, 1 long and 1 high: its front corner swept, louvres over its rear (more each level), a coloured edge, the name."""
	o = round_poly([(-.10, 0), (-.02, .36), (-.24, .98), (-.97, 1.0), (-1.0, .30), (-.93, 0)], [.05, .12, .10, .04, .05, .05], 1 if LIGHT else 3)
	n = 0 if LIGHT else 1 + k
	slots = [round_poly([(-.40 - i * .085, .93), (-.45 - i * .085, .93), (-.485 - i * .085, .76), (-.435 - i * .085, .76)], .012, 1) for i in range(n)]
	out = [plate(o, .0085, 0, holes=slots, kind=CARBON, col=CF)]
	return out


def wname():
	"""The name on an end plate, .5 long, facing +x (read from outside)."""
	ar = (atlas.WORDMARK[3] - atlas.WORDMARK[2]) * atlas.H / ((atlas.WORDMARK[1] - atlas.WORDMARK[0]) * atlas.W)
	return [_facing(face_to(patch(atlas.WORDMARK, .5, .5 * ar, 1, 1, kind=CARBON, col=CF), (1, 0, 0)), 0)]


def pylon():
	"""A support: a thin faired blade, 1 high, .12 long, with a foot and a head that are bolted on."""
	o = round_poly([(.055, 0), (.030, .5), (.045, 1), (-.055, 1), (-.045, .5), (-.075, 0)], 0, 1)
	return [plate(o, .0090, 0 if LIGHT else .003, 1, kind=CARBON, col=CF)]


def foot():
	"""The bolted plate at a support's end, lying on y = 0."""
	out = [box(.034, .008, .150, kind=BRUSHED, col=0x74787f).move(0, .003, -.006)]
	for z in (-.062, .050):
		out.append(stud((.0, .007, z), (0, 1, 0), .010, .0045))
	return out


def rod():
	"""A thin stay along y, 1 long (stretched), with a ball joint's look at both ends."""
	return [cyl(.0042, 1.0, 7, 0, "y", caps=(False, False), kind=METAL, col=0x9a9da3)]


def joint():
	return [ring([(-.005, .003), (-.005, .008), (-.003, .0095), (.003, .0095), (.005, .008), (.005, .003)], 10, "x", kind=METAL, col=0x7e8288), cyl(.0052, .016, 6, .001, "x", bseg=1, kind=METAL, col=ANO)]


# =============================================================================
# nitro tune: bottles
# =============================================================================

def bottle(k):
	"""A lacquered steel cylinder in two clamped brackets: its neck, valve with a hand wheel, gauge, relief nut, a braided hose; N2O on it."""
	r = .036 + .0055 * k
	l = .200 + .045 * k
	B = l / 2
	seg = 18
	out = []
	cy = r + .008
	sh = r * .95
	pr = [(-B + .002, 0), (-B, r * .70), (-B + .010, r * .95), (-B + .022, r), (B - sh, r), (B - sh * .62, r * .95), (B - sh * .30, r * .78), (B - sh * .08, r * .50), (B + .004, r * .34), (B + .016, r * .33), (B + .016, 0)]
	if LIGHT:
		pr = [pr[i] for i in (0, 1, 3, 4, 5, 7, 10)]
	b = shell(pr, seg, kind=GLOSS, col=BLUE, angle=50)
	out.append(b.move(0, cy, 0))
	# its foot ring, a white band behind the label
	out.append(skin([(-B + .008, r * .97), (-B - .006, r * .84), (-B - .006, r * .5)], 18, kind=SATIN, col=0x15171a).move(0, cy, 0))
	def wrap(p, z0, turn, lift=.0007): # a patch round the cylinder: its x along the bottle, its y round it
		zz, a = p.P[:, 0].copy(), p.P[:, 1] / r + turn
		q = r + lift
		p.P = np.stack([-np.cos(a) * q * -1.0, np.sin(a) * q + cy, -zz + z0], 1)
		p.shade(80)
		if ((p.P - [0, cy, 0]) * p.N * [1, 1, 0]).sum() < 0:
			p.flip()
		return p
	digit = lambda n: ((n * 100 + 4) / atlas.W, (n * 100 + 96) / atlas.W, 856 / atlas.H, 1016 / atlas.H)
	rr = .0050 + .0006 * k
	hh = min(r * 1.35, .080)
	ww = hh * .62
	z0 = -.012
	for side in (0, 1):
		# (reads along the bottle from both sides, a little above its middle)
		for i, (n, s, dy) in enumerate(((10, 1.0, 0), (2, .58, -.24), (0, 1.0, 0))):
			q = patch(digit(n), ww * s, hh * s, 1, 2 if LIGHT or s < 1 else 4, kind=GLOSS, col=BLUE)
			q.P[:, 0] += (-.86, 0.0, .86)[i] * ww
			q.P[:, 1] += dy * hh
			q = wrap(q, 0, .62)
			if side:
				q.xf(np.diag([-1.0, 1, -1]))
			out.append(q.move(0, 0, z0))
	bandz = -B + .040
	out.append(None if LIGHT else skin([(bandz + .012, r + .0006), (bandz, r + .0006)], seg, kind=GLOSS, col=0xf2f2ee).move(0, cy, 0))
	if k >= 2 and not LIGHT:
		out.append(skin([(B - sh - .006, r + .0006), (B - sh - .016, r + .0006)], seg, kind=GLOSS, col=0xf2f2ee).move(0, cy, 0))
	# two brackets: a strap over it, feet, the clamp's lever
	for z in (-B + .062 + .004 * k, B - sh - .032):
		a = np.linspace(-.42, math.pi + .42, 5 if LIGHT else 10)
		s0, s1 = r + .0002, r + .0036
		o = np.concatenate([np.stack([np.cos(a) * s1, np.sin(a) * s1], 1), np.stack([np.cos(a) * s0, np.sin(a) * s0], 1)[::-1]])
		out.append(prism(o, .017, .0, kind=BRUSHED, col=0xb4b8bf, angle=30).move(0, cy, z))
		out.append(None if LIGHT else box(r * 1.9, r * .62, .026, kind=SATIN, col=0x1a1c20).move(0, r * .24, z))
		out.append(box(r * 2 + .036, .007, .030, kind=SATIN, col=0x1a1c20).move(0, .0015, z))
		for sx in (1, -1):
			out.append(stud((sx * (r + .010), .0045, z), (0, 1, 0), .009, .004))
		if LIGHT:
			continue
		out.append(box(.007, .030, .013, kind=METAL, col=ANO_RED).rot("z", -.25).move(r * .93 + .006, cy + r * .42, z))
		out.append(cyl(.0042, .024, 6, 0, "z", kind=METAL, col=STEEL).move(r + .006, cy - r * .02, z))
	v = B + .030
	if LIGHT:
		return out + [box(.026, .040, .034, kind=BRUSHED, col=BRASS).move(0, cy + .008, v), pipe([(.010, cy, v), (.050, cy, v), (.075, -.035, v + .034)], rr + .001, 8, kind=BRUSHED, col=BRAID)]
	# the valve
	out.append(box(.026, .026, .030, kind=BRUSHED, col=BRASS).move(0, cy, v))
	out.append(cyl(.0075, .022, 8, 0, "y", caps=(False, False), kind=METAL, col=BRASS).move(0, cy + .022, v))
	wh = prism(np.stack([(.0165 + .0022 * np.cos(np.arange(12) / 12 * 2 * math.pi * 6 + .001)) * f(np.arange(12) / 12 * 2 * math.pi) for f in (np.cos, np.sin)], 1), .009, 0, axis="y", kind=GLOSS, col=ANO if k < 4 else ANO_RED)
	out.append(wh.move(0, cy + .036, v))
	out.append(cyl(.0055, .014, 6, 0, "z", kind=METAL, col=STEEL).move(0, cy, v + .021)) # the relief nut
	if k >= 2: # the gauge, turned up to the eye
		g = [skin([(.007, .0130), (.009, .0165), (-.006, .0165), (-.008, 0)], 12, kind=METAL, col=0x9a9da3)]
		f = _facing(Part(*_fan(ellipse(.0142, .0142, 12), .0074), angle=60, kind=GLOSS, col=0xf4f4ee), 2)
		g.append(f)
		g.append(_facing(Part([(-.0012, -.002, .0079), (.0012, -.002, .0079), (.0078, .0092, .0079)], [[0, 1, 2]], angle=60, kind=GLOSS, col=0xc01818), 2))
		for q in g:
			out.append(q.xf(frame((0, .85, -.52)), (-.026, cy + .019, v + .004)))
		out.append(pipe([(-.010, cy + .004, v), (-.026, cy + .006, v + .002), (-.026, cy + .014, v + .003)], .0035, 6, kind=METAL, col=BRASS))
	# the hose: out of the valve's side, round and down into the car
	x = .013
	out += an((x, cy, v), (1, 0, 0), .0085 + .0004 * k, .022)
	out.append(braided(spline([(x + .018, cy, v), (x + .040, cy + .003, v + .002), (x + .062, cy - .010, v + .016), (x + .068, cy * .45, v + .030), (x + .064, -.035, v + .034)], 4), rr, 6))
	out.append(skin([(.003, rr - .001), (.003, rr + .007), (-.003, rr + .007)], 10, "y", kind=SATIN, col=RUBBER).move(x + .066, .003, v + .033))
	if k >= 4: # a heater blanket's plug and wire: the serious ones
		out.append(pipe(spline([(-r * .5, cy + r * .82, -B + .05), (-r * .9, cy + r * .72, -B + .015), (-r * 1.0, cy * .4, -B - .012), (-r * .9, -.02, -B - .010)], 6), .0032, 4, kind=SATIN, col=0x9c1c14))
	return out


# =============================================================================
# all of them
# =============================================================================

def pieces():
	d = {}
	for k in range(1, 11):
		d["tip%d" % k] = lambda k=k: tip(k)
		d["collar%d" % k] = lambda k=k: collar(k)
		d["flap%d" % k] = lambda k=k: flap(k)
		d["cover%d" % k] = lambda k=k: cover(k)
	for k in range(1, 6):
		d["disc%d" % k] = lambda k=k: disc(k)
		d["caliper%d" % k] = lambda k=k: caliper(k)
		d["coil%d" % k] = lambda k=k: coil(k)
		d["roots%d" % k] = lambda k=k: roots(k)
		d["airbox%d" % k] = lambda k=k: airbox(k)
		d["airbox%dr" % k] = lambda k=k: airbox(k, (-1,))
		d["airbox1_%d" % k] = lambda k=k: airbox(k, twin=False)
		d["skirt%d" % k] = lambda k=k: skirt(k)
		d["skirt%dr" % k] = lambda k=k: [p.mirrored() for p in skirt(k)]
		d["fin%d" % k] = lambda k=k: fin(k)
		d["wing%d" % k] = lambda k=k: wing(k)
		d["plate%d" % k] = lambda k=k: wplate(k)
		d["bottle%d" % k] = lambda k=k: bottle(k)
	d["wname"], d["pylon"], d["foot"], d["rod"], d["joint"] = wname, pylon, foot, rod, joint
	return d


def save(out, names):
	import bake
	os.makedirs(out, exist_ok=True)
	f = open(os.path.join(out, "parts.bin"), "wb")
	head = {}

	def put(a, t):
		at = f.tell()
		f.write(np.ascontiguousarray(a, t).tobytes())
		return [at, int(np.asarray(a).size)]
	global LIGHT
	total = 0
	for name, make, light in [(n + e, q, bool(e)) for n, q in pieces().items() for e in ("", ".low")]:
		if names and not any(name.startswith(n) for n in names):
			continue
		LIGHT = light
		parts = [p for p in make() if p is not None and len(p.T)]
		P, N, C, K, UV, B, W, T, L = bake.dedupe(bake.join(parts))
		a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
		n = np.cross(b - a, c - a)
		bad = ((n * (N[T[:, 0]] + N[T[:, 1]] + N[T[:, 2]])).sum(1) <= 0) & (np.linalg.norm(n, axis=1) > 1e-9)
		ao = bake.occlusion(P, N, parts, 40, .16) if name not in ("wing", "rod") else np.ones(len(P))
		head[name] = {"n": len(P), "pos": put(P, "f4"), "nor": put(N, "f4"), "col": put(np.clip(np.c_[C, .15 + .85 * ao], 0, 1), "f4"), "kind": put(K, "f4"), "uv": put(UV, "f4"), "idx": put(T, "i4")}
		total += len(T)
		print("%-14s %5d triangles %5d vertices%s  %s .. %s" % (name, len(T), len(P), "  %d INSIDE OUT" % bad.sum() if bad.any() else "", np.round(P.min(0), 3), np.round(P.max(0), 3)))
	f.close()
	json.dump(head, open(os.path.join(out, "parts.json"), "w"))
	print(total, "triangles")


if __name__ == "__main__":
	save(sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/upgrades", sys.argv[2:])

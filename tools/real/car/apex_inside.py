"""apex_inside.py: the Apex's cockpit: the narrow carbon tub, its footwell, the dash behind the wheel, the padding round the head."""
import math
import numpy as np
from lib import *
import atlas
import cockpit
import apex_body as ab
from aero import *
from pieces import *


def inside(m, t, rg, k):
	_tub(m, t)
	_dash(m, t, rg)
	cockpit.steering_wheel(m, rg)
	n = len(m.parts)
	cockpit.seat(m, rg)
	for p in m.parts[n:]: # (its lower end lies in the tub's floor)
		p.P[:, 1] = np.maximum(p.P[:, 1], .136)
	n = len(m.parts)
	cockpit.pedals(m, rg)
	for p in m.parts[n:]:
		p.scale(.86, 1, 1)
	_padding(m, t, rg)


def _at(z, k):
	return np.interp(-np.asarray(z), [-q[0] for q in ab.TUB], [q[k] for q in ab.TUB])


def _tub(m, t):
	uv = ab.cockpit(t)[::2]
	P, N = t.ev(uv), t.nor(uv)
	n = len(P)
	a = np.arctan2(P[:, 0] / .24, (P[:, 2] + .10) / .53)
	S = lambda w, z0, z1, y, e: np.stack([w * np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e, np.broadcast_to(y, (n,)), (z0 + z1) / 2 + (z1 - z0) / 2 * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e], 1)
	o = norm(P * [1, 0, 1] + [0, 0, .10])
	rows = [P - N * .010 - o * .004, P - N * .030 - o * .006, P - [0, .055, 0] + o * .016, S(.288, -.64, .47, .575, .62), S(.290, -.62, .47, .42, .62), S(.255, -.56, .46, .24, .62), S(.215, -.50, .44, .158, .62), S(.12, -.4, .34, .150, .7)]
	w = sheet(np.stack(rows, 0), closed_v=True, angle=60, kind=SATIN, col=0x141518, name="tub.wall")
	if ((np.array([0, .45, -.1]) - w.P) * w.N * [1, 0, 1]).sum() < 0:
		w.flip()
	# (open towards the footwell: whole columns and rows of it, so the edge is straight)
	q = w.UV[w.T].mean(1) * [len(rows) - 1, n]
	front = np.cos(a) > .73
	j = np.floor(q[:, 1] * (n - 1) / n + 1e-6).astype(int) % n
	w.T = w.T[~(front[j] & front[(j + 1) % n] & (q[:, 0] > 3) & (q[:, 0] < 6))]
	m.add(w)
	m.add(lay(rrect(.46, 1.0, .10, 4), .005, 0, kind=SATIN, col=0x101113, name="tub.floor").move(0, .148, -.06))
	G = []
	for z in (.20, .34, .50, .70, .92, 1.14, 1.26):
		zz = max(z, .34)
		w_, yt, yb = _at(zz, 5) - .032, _at(zz, 2) - .028, _at(zz, 1) + .022
		wt = _at(zz, 7) - .010
		G.append(np.c_[round_poly([(w_ * .80, yb), (w_, (yb + yt) * .52), (wt, yt), (-wt, yt), (-w_, (yb + yt) * .52), (-w_ * .80, yb)], [.05, .10, .05, .05, .10, .05], 5), np.full(36, z)])
	f = sheet(np.array(G), closed_v=True, angle=60, kind=SATIN, col=0x101113, name="tub.footwell")
	if (f.N * ([0, .42, 0] - f.P) * [1, 1, 0]).sum() < 0:
		f.flip()
	# (its first ring only fills the corner beside the wheel: open above the thighs)
	mid = f.P[f.T].mean(1)
	f.T = f.T[~((mid[:, 2] < .34) & (mid[:, 1] > .50))]
	m.add(f)
	m.add(prism(G[-1][:, :2], .004, 0, kind=MATTE, col=0x1f2023, name="tub.bulkhead").move(0, 0, 1.262))


def _dash(m, t, rg):
	"""An arch under the scuttle: the wheel's column goes through it; labels, two knobs, the loom."""
	z = .392
	yt = _at(z, 2) - .018
	o = round_poly([(.252, .500), (.262, .600), (.236, yt - .012), (.12, yt - .002), (-.12, yt - .002), (-.236, yt - .012), (-.262, .600), (-.252, .500), (-.170, .500), (-.120, .575), (.120, .575), (.170, .500)],
		[.01, .05, .03, .05, .05, .03, .05, .01, .02, .03, .03, .02], 4)
	m.add(prism(o, .010, .003, kind=CARBON, col=CF, name="dash.panel").move(0, 0, z))
	F = np.diag([-1.0, 1, -1])
	def put(q, x, y, d=.0):
		m.add(q.xf(F, (x, y, z - .0052 - d)))
	put(cockpit.label(.026, .026, atlas.ESTOP, name="dash.label"), .205, .645)
	put(cockpit.label(.026, .026, atlas.KILL, name="dash.label"), -.205, .645)
	for x, col in ((.165, 0xd02a1e), (-.165, 0x2b4fa0)):
		put(cyl(.012, .003, 18, .0008, "z", kind=METAL, col=0x7b7e84, name="dash.button", bseg=1).move(0, 0, .001), x, .628)
		put(cyl(.0085, .012, 16, .0025, "z", kind=GLOSS, col=col, name="dash.button").move(0, 0, .005), x, .628)
	for x in (-.236, -.12, .12, .236):
		for q in bolt((0, 0, 0), (0, 0, 1), .007, .0025, 8, name="dash.bolt"):
			q.lod = 1
			put(q, x, .655 if abs(x) < .2 else .600)
	# the column's bearing
	B, c = rg["wheel_basis"], rg["wheel_c"]
	m.add(cyl(.050, .020, 28, .005, "z", kind=METAL, col=0x3b3d42, name="dash.bearing").xf(B, c + B[:, 2] * .118))
	# cables along the wall
	for sx in (1, -1):
		for i in range(2):
			a = np.array([sx * (.268 - .010 * i), .50 - .016 * i, .05])
			m.add(tube(spline([a, a + [sx * .004, .012, .12], a + [-sx * .010, .03, .26], a + [-sx * .03, .05, .345]], 10), .0045 - .001 * i, 6, kind=MATTE, col=(0x111113, 0x8f1f17)[i] if sx > 0 else 0x1c1d20, name="dash.loom"), lod=1)
	# the drink's tube and the radio's plug on the right
	m.add(tube(spline([(-.262, .42, -.20), (-.256, .58, -.23), (-.232, .70, -.27), (-.200, .745, -.30)], 10), .0045, 6, kind=MATTE, col=0x2c5aa8, name="dash.tube"), lod=1)


def _padding(m, t, rg):
	"""The horseshoe round the helmet: foam in cloth, held by two pins; its ends taper off beside the driver's chin."""
	half = [(.213, .742, -.02), (.214, .756, -.16), (.206, .775, -.32), (.186, .792, -.455), (.120, .806, -.550), (0, .812, -.580)]
	p = spline(np.array(half + [(-x, y, z) for x, y, z in half[-2::-1]]), 40)
	T = norm(np.gradient(p, axis=0))
	G = []
	for i, (q, d) in enumerate(zip(p, T)):
		o = norm(np.cross(UP, d))
		f = min(i, 39 - i)
		w, h = np.interp(f, [0, 1, 4, 14, 20], [.012, .030, .046, .056, .060]), np.interp(f, [0, 1, 5, 14, 20], [.030, .060, .092, .118, .125])
		s = rrect(w, h, min(w, h) * .38, 3)
		G.append(q + s[:, :1] * o + s[:, 1:] * UP - UP * (h * .5 - .046))
	m.add(outward(loft(np.array(G), True, 75, kind=FABRIC, col=0x1c1d21, name="seat.headrest")))
	for sx in (1, -1): # a strap to pull it out by, the pins
		m.add(cyl(.009, .006, 14, .002, "y", kind=METAL, col=0xb4b7bd, name="seat.pin").move(sx * .208, .806, -.19))
		m.add(rbox(.020, .004, .055, .0015, 1, kind=FABRIC, col=0xc41c1f, name="seat.strap").rot("x", .08).move(sx * .198, .822, -.36))

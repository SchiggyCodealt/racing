"""racer_body.py: the Racer's own shape: the net of its skin (cross-sections along the car) and the curves that cut it."""
import math
import numpy as np
from lib import *
from surf import Skin, trim

# Cross-sections of the left half from the middle line to the sill: (z, x, y), z one number or one a column.
# Columns: 0-1 the middle body, 2-3 its edge, 4 the valley, 5 the fender's foot, 6 its inner wall, 7-8 its crest, 9-10 the shoulder,
# 11-13 the side, 14 the sill's edge.
SECT = [
	([2.43, 2.43, 2.42, 2.40, 2.375, 2.355, 2.345, 2.335, 2.315, 2.275, 2.235, 2.195, 2.17, 2.155, 2.145],
		[0, .17, .32, .39, .48, .56, .615, .68, .765, .86, .905, .935, .945, .94, .90],
		[.18, .18, .18, .18, .18, .18, .18, .18, .18, .18, .18, .178, .175, .172, .165]),
	([2.455, 2.455, 2.445, 2.42, 2.39, 2.365, 2.355, 2.345, 2.325, 2.28, 2.235, 2.19, 2.165, 2.15, 2.14],
		[0, .17, .32, .39, .48, .56, .615, .68, .77, .87, .918, .95, .96, .952, .905],
		[.235, .235, .233, .23, .228, .235, .245, .255, .26, .255, .245, .23, .215, .198, .168]),
	([2.44, 2.44, 2.43, 2.395, 2.355, 2.325, 2.32, 2.315, 2.295, 2.245, 2.20, 2.155, 2.13, 2.115, 2.105],
		[0, .17, .32, .39, .48, .56, .612, .685, .78, .885, .935, .967, .976, .967, .915],
		[.28, .28, .275, .262, .258, .285, .33, .365, .378, .368, .345, .30, .265, .225, .17]),
	([2.34, 2.34, 2.33, 2.30, 2.26, 2.235, 2.23, 2.225, 2.205, 2.16, 2.115, 2.075, 2.05, 2.04, 2.03],
		[0, .17, .318, .385, .475, .555, .61, .69, .79, .905, .96, .99, .998, .985, .93],
		[.325, .324, .316, .288, .275, .322, .42, .488, .515, .505, .465, .395, .325, .255, .172]),
	([2.12, 2.12, 2.115, 2.11, 2.10, 2.09, 2.09, 2.085, 2.07, 2.04, 2.005, 1.975, 1.96, 1.95, 1.945],
		[0, .17, .317, .382, .472, .553, .607, .69, .795, .925, .985, 1.018, 1.024, 1.01, .948],
		[.372, .371, .36, .32, .302, .352, .475, .575, .615, .607, .56, .47, .375, .275, .174]),
	(1.80, [0, .17, .316, .378, .47, .55, .605, .688, .797, .94, 1.01, 1.045, 1.05, 1.034, .968],
		[.43, .429, .414, .368, .343, .375, .535, .68, .732, .725, .668, .55, .42, .29, .175]),
	(1.45, [0, .17, .315, .375, .47, .55, .605, .69, .80, .945, 1.025, 1.06, 1.066, 1.05, .985],
		[.50, .498, .478, .432, .40, .425, .60, .762, .818, .812, .752, .615, .46, .305, .175]),
	(1.10, [0, .17, .32, .385, .475, .555, .615, .70, .81, .945, 1.015, 1.045, 1.045, 1.025, .955],
		[.57, .568, .548, .50, .46, .47, .60, .742, .797, .79, .733, .605, .455, .305, .175]),
	(.78, [0, .17, .33, .405, .50, .585, .65, .735, .83, .935, .985, 1.0, .985, .95, .895],
		[.636, .635, .617, .575, .535, .53, .585, .66, .702, .70, .645, .535, .41, .285, .175]),
	(.46, [0, .18, .375, .45, .545, .63, .70, .78, .855, .925, .96, .962, .93, .89, .85],
		[.69, .689, .675, .642, .605, .585, .60, .625, .64, .637, .59, .50, .385, .275, .175]),
	(.10, [0, .19, .40, .48, .575, .66, .725, .795, .86, .92, .95, .95, .915, .875, .84],
		[.725, .725, .714, .69, .655, .628, .622, .622, .622, .612, .57, .485, .38, .275, .175]),
	(-.26, [0, .19, .405, .485, .58, .665, .73, .80, .867, .932, .966, .966, .93, .885, .845],
		[.75, .75, .74, .717, .682, .655, .648, .65, .652, .64, .595, .505, .395, .28, .175]),
	(-.62, [0, .185, .39, .47, .565, .645, .71, .787, .867, .95, 1.0, 1.008, .985, .94, .88],
		[.772, .772, .76, .736, .705, .69, .70, .722, .735, .722, .67, .565, .435, .30, .178]),
	(-1.0, [0, .17, .345, .425, .52, .60, .662, .74, .835, .965, 1.045, 1.075, 1.072, 1.045, .965],
		[.782, .782, .768, .738, .715, .722, .765, .825, .852, .84, .785, .665, .51, .34, .18]),
	(-1.42, [0, .17, .34, .41, .50, .575, .632, .715, .82, .975, 1.07, 1.108, 1.11, 1.09, 1.0],
		[.775, .775, .76, .728, .706, .72, .79, .868, .892, .885, .83, .70, .53, .35, .185]),
	(-1.84, [0, .17, .335, .405, .495, .572, .63, .713, .82, .97, 1.062, 1.098, 1.1, 1.08, .99],
		[.755, .755, .74, .71, .692, .712, .785, .862, .886, .88, .825, .695, .53, .36, .21]),
	(-2.16, [0, .17, .33, .40, .49, .57, .628, .712, .818, .955, 1.04, 1.073, 1.074, 1.052, .97],
		[.735, .735, .722, .696, .682, .70, .765, .838, .862, .857, .803, .68, .53, .375, .25]),
	(-2.38, [0, .17, .328, .397, .486, .567, .626, .71, .815, .935, 1.012, 1.042, 1.043, 1.02, .95],
		[.72, .72, .709, .688, .676, .692, .748, .815, .84, .835, .782, .665, .525, .385, .28]),
]


def net():
	rows = []
	for z, xs, ys in SECT:
		zz = z if isinstance(z, list) else [z] * len(xs)
		half = list(zip(xs, ys, zz))
		rows.append(half[::-1] + [(-x, y, w) for x, y, w in half[1:]])
	return np.array(rows)


def skin():
	# i runs from the nose to the tail, j from the left sill over the middle to the right one: du x dv points out
	return Skin(net())


# =============================================================================
# the curves that cut it (side views as (z, y), views from above as (x, z), from the front as (x, y))
# =============================================================================

FRONT = (1.45, 0.37)
REAR = (-1.42, 0.40)


def arc(c, r, a0, a1, n=40, ry=None):
	"""(z, y) points of a circle (or an ellipse: its height ry) seen from the left, degrees from straight ahead over the top (90)."""
	a = np.radians(np.linspace(a0, a1, n))
	return np.stack([c[0] + r * np.cos(a), c[1] + (r if ry is None else np.where(np.sin(a) > 0, ry, r)) * np.sin(a)], 1)


def curve(pts, n=80):
	return spline(pts, n)


def both(f):
	return [f(1), f(-1)]


def out_v(s, sx, d=0.06):
	return -d if sx > 0 else s.V + d


def front_arch(s, sx, grow=0.0):
	"""The front wheel's opening: over the wheel, then back along the side as the tall outlet behind it."""
	up = arc(FRONT, 0.432 + grow, -27, 100, 60, 0.357 + grow)
	back = round_poly([up[-1], (1.10, 0.665 + grow), (.60, .51 + grow), (.505 - grow, .175)], [0, .12, .085, 0], 10)[1:]
	pts = np.concatenate([up, resample(back, 60)])
	pts = pts[pts[:, 1] > 0.18]
	uv = s.side(pts, sx)
	v = out_v(s, sx)
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def rear_arch(s, sx, grow=0.0):
	"""The rear wheel's opening; behind it the side ends high, so the tyre shows from the back."""
	up = arc(REAR, 0.462 + grow, -32, 160, 70, 0.392 + grow)
	back = round_poly([up[-1], (-1.93, .45 + grow), (-2.375, .435 + grow)], [0, .07, 0], 8)[1:]
	pts = np.concatenate([up, resample(back, 30)])
	pts = pts[pts[:, 1] > 0.19]
	uv = s.side(pts, sx)
	v = out_v(s, sx)
	return uv, [(s.U + .06, uv[-1, 1]), (s.U + .06, v), (uv[0, 0], v)]


def cockpit(s, grow=0.0):
	g = grow
	h = [(0, .40 + g), (.17, .392 + g), (.30, .345 + g), (.385 + g, .22 + g * .7), (.418 + g, .02), (.422 + g, -.22), (.405 + g, -.45), (.35 + g * .8, -.60 - g * .6), (.22, -.665 - g), (0, -.68 - g)]
	h = np.array(h)
	c = np.concatenate([h, h[-2:0:-1] * [-1, 1]])
	return s.top(spline(c, 160, closed=True)[:-1])


def patch_top(s, sx, x0, x1, z0, z1, r=.03, shear=0.0):
	"""A rounded rectangle seen from above (x0..x1, z0..z1); shear leans its ends."""
	xm = (x0 + x1) / 2
	p = [(x1, z1 - shear * (x1 - xm)), (x0, z1 - shear * (x0 - xm)), (x0, z0 - shear * (x0 - xm)), (x1, z0 - shear * (x1 - xm))]
	q = np.array(round_poly(p, r, 5))
	q[:, 0] *= sx
	return s.top(densify(q))


def densify(q, h=0.02, closed=True):
	o = []
	n = len(q)
	for i in range(n if closed else n - 1):
		a, b = q[i], q[(i + 1) % n]
		k = max(1, int(np.ceil(np.linalg.norm(b - a) / h)))
		o += [a + (b - a) * j / k for j in range(k)]
	if not closed:
		o.append(q[-1])
	return np.array(o)


def headlamp(s, sx):
	p = round_poly([(.632, .372), (.90, .338), (.968, .372), (.945, .47), (.80, .518), (.655, .492)], [.03, .05, .03, .05, .10, .035], 6)
	return s.front(densify(p * [sx, 1], .015))


def brake_duct(s, sx):
	p = round_poly([(.655, .212), (.852, .212), (.862, .283), (.665, .300)], .022, 5)
	return s.front(densify(p * [sx, 1], .015))


def nose_inlet(s):
	p = round_poly([(-.43, .200), (.43, .200), (.395, .256), (-.395, .256)], .02, 5)
	return s.front(densify(p, .02))


def across(s, z, z_side=None, side=None):
	"""A line across the whole car at z (over the fenders at z_side), from edge to edge."""
	u = lambda x: np.interp(-x, -np.array([q[0] if isinstance(q[0], (int, float)) else q[0][0] for q in SECT]), s.u)
	v = np.linspace(-.05, s.V + .05, 160)
	k = np.abs(v - s.V / 2) / (s.V / 2)
	zz = z + ((z_side if z_side is not None else z) - z) * np.clip((k - .35) / .25, 0, 1) ** 2 * (3 - 2 * np.clip((k - .35) / .25, 0, 1))
	return np.stack([u(zz), v], 1)


def along(s, col, z0, z1, sx, n=60):
	"""A line along the car between two columns' numbers (2.5: between 2 and 3), from z0 to z1."""
	j = 14 - col if sx > 0 else 14 + col
	v = np.interp(j, np.arange(len(s.v)), s.v)
	zz = np.array([q[0] if isinstance(q[0], (int, float)) else q[0][0] for q in SECT])
	u = np.interp(-np.linspace(z0, z1, n), -zz, s.u)
	return np.stack([u, np.full(n, v)], 1)


class Cuts:
	"""Every opening and gap of the Racer's skin, once."""

	def __init__(self, s):
		self.arch_f = both(lambda x: front_arch(s, x))
		self.arch_r = both(lambda x: rear_arch(s, x))
		self.cockpit = cockpit(s)
		self.lamp = both(lambda x: headlamp(s, x))
		self.duct = both(lambda x: brake_duct(s, x))
		self.nose = nose_inlet(s)
		self.louvre_f = both(lambda x: patch_top(s, x, .735, .945, 1.27, 1.65, .028))
		self.louvre_r = both(lambda x: patch_top(s, x, .745, .96, -1.63, -1.24, .028))
		self.louvre_pod = both(lambda x: patch_top(s, x, .70, .885, -.47, -.05, .028, .25))
		self.louvre_deck = both(lambda x: patch_top(s, x, .075, .285, -2.08, -1.74, .024))
		self.gaps = [
			(across(s, .74, .69), .0035, False),   # the nose section
			(across(s, -.84, -.80), .0035, False), # the engine cover
		]
		for sx in (1, -1):
			self.gaps.append((along(s, 3.1, .74, 2.40, sx), .003, False))
			self.gaps.append((along(s, 10.6, .62, -.81, sx), .003, False))

	def holes(self):
		return self.arch_f + self.arch_r + [self.cockpit, self.nose] + self.lamp + self.duct + self.louvre_f + self.louvre_r + self.louvre_pod + self.louvre_deck


def panels(s, c, **kw):
	return trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", **{**dict(tol=.0008, hmin=.014, hmax=.085, edge_tol=.0004, edge_hmax=.05), **kw})

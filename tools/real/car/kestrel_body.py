"""kestrel_body.py: the Kestrel's own shape: the net of its skin and the curves that cut it. A small open two-seater: round
wings, a bonnet sunk a little between them, a wrap-over nose, a ducktail. The skin runs from the lower lip of the nose over
the whole car to the rear valance, so its corners are one surface."""
import math
import numpy as np
from scipy.interpolate import PchipInterpolator
from lib import *
from surf import Skin, trim
from racer_body import arc, both, densify, out_v, patch_top

FRONT = (1.276, .34)
REAR = (-1.221, .355)

# along the car (z): the middle line's height, the valley between bonnet and wing, the wing's crest, the half width
ZS = [1.75, 1.52, 1.28, 1.0, .7, .4, .1, -.2, -.5, -.8, -1.0, -1.22, -1.48, -1.72]
MID = [.622, .664, .696, .728, .755, .771, .776, .778, .787, .797, .799, .795, .783, .771]
VAL = [.597, .642, .675, .704, .721, .722, .713, .709, .723, .753, .769, .777, .769, .759]
CREST = [.688, .752, .781, .772, .744, .718, .701, .698, .717, .764, .796, .812, .801, .771]
WIDE = [.942, .951, .953, .948, .932, .919, .915, .918, .930, .950, .964, .970, .966, .952]

# the nose, from its lower lip upwards: rows of (x, y, z) for the 15 columns, as three lists
NOSE = [
	([0, .17, .33, .43, .50, .565, .63, .70, .775, .84, .885, .915, .925, .92, .895],
		[.165, .165, .165, .165, .165, .165, .165, .165, .165, .165, .165, .165, .165, .165, .165],
		[2.085, 2.083, 2.07, 2.055, 2.04, 2.02, 1.996, 1.963, 1.913, 1.855, 1.8, 1.755, 1.72, 1.7, 1.68]),
	([0, .17, .33, .43, .50, .57, .635, .705, .782, .85, .898, .928, .938, .932, .903],
		[.225, .225, .225, .226, .227, .228, .23, .23, .23, .228, .224, .216, .205, .192, .172],
		[2.142, 2.139, 2.124, 2.107, 2.09, 2.067, 2.04, 2.003, 1.95, 1.888, 1.828, 1.775, 1.725, 1.7, 1.677]),
	([0, .17, .33, .43, .50, .57, .64, .712, .79, .86, .908, .937, .945, .938, .906],
		[.32, .32, .32, .322, .324, .328, .333, .336, .336, .33, .318, .30, .268, .228, .174],
		[2.17, 2.167, 2.15, 2.131, 2.112, 2.088, 2.058, 2.018, 1.962, 1.895, 1.833, 1.777, 1.724, 1.698, 1.673]),
	([0, .17, .33, .43, .50, .57, .642, .716, .795, .866, .913, .941, .948, .94, .907],
		[.42, .42, .419, .419, .420, .427, .438, .446, .447, .437, .415, .38, .325, .26, .174],
		[2.162, 2.158, 2.138, 2.116, 2.094, 2.067, 2.034, 1.99, 1.93, 1.868, 1.812, 1.758, 1.713, 1.688, 1.667]),
	([0, .17, .33, .43, .50, .57, .643, .718, .796, .868, .915, .943, .95, .942, .907],
		[.50, .499, .495, .491, .490, .503, .524, .539, .541, .526, .494, .44, .365, .28, .175],
		[2.105, 2.1, 2.078, 2.055, 2.034, 2.012, 1.984, 1.942, 1.885, 1.832, 1.785, 1.735, 1.699, 1.676, 1.659]),
	([0, .17, .33, .43, .50, .57, .643, .718, .796, .868, .916, .945, .953, .944, .907],
		[.553, .551, .544, .536, .533, .551, .582, .606, .612, .596, .557, .49, .40, .295, .175],
		[2, 1.995, 1.975, 1.957, 1.943, 1.93, 1.912, 1.88, 1.835, 1.795, 1.752, 1.71, 1.68, 1.661, 1.649]),
	([0, .17, .33, .43, .50, .57, .643, .718, .796, .868, .917, .947, .956, .946, .907],
		[.590, .588, .579, .567, .561, .582, .619, .650, .658, .643, .60, .525, .42, .305, .175],
		[1.875, 1.872, 1.86, 1.85, 1.842, 1.835, 1.824, 1.8, 1.785, 1.752, 1.717, 1.682, 1.657, 1.643, 1.635]),
]
# the tail, from the deck over the lip down to the valance
TAIL_ = [
	([0, .17, .33, .43, .50, .565, .63, .70, .78, .86, .915, .945, .952, .934, .885],
		[.770, .769, .766, .763, .761, .762, .762, .760, .750, .727, .682, .60, .48, .36, .27],
		[-1.90, -1.90, -1.897, -1.893, -1.89, -1.886, -1.882, -1.872, -1.852, -1.822, -1.79, -1.76, -1.735, -1.715, -1.70]),
	([0, .17, .33, .43, .50, .565, .63, .70, .775, .85, .90, .928, .936, .92, .877],
		[.786, .785, .781, .776, .773, .770, .762, .752, .734, .706, .661, .578, .47, .36, .28],
		[-2.0, -2.0, -1.996, -1.990, -1.984, -1.977, -1.967, -1.95, -1.92, -1.88, -1.838, -1.802, -1.772, -1.748, -1.73]),
	([0, .17, .33, .43, .50, .565, .63, .70, .77, .838, .885, .912, .92, .907, .869],
		[.808, .807, .802, .796, .791, .785, .774, .757, .731, .694, .642, .56, .46, .362, .29],
		[-2.072, -2.071, -2.066, -2.059, -2.051, -2.042, -2.030, -2.010, -1.977, -1.932, -1.884, -1.842, -1.808, -1.78, -1.758]),
	([0, .17, .33, .43, .50, .565, .63, .70, .765, .83, .876, .902, .910, .898, .864],
		[.800, .799, .794, .788, .783, .777, .765, .746, .717, .676, .624, .546, .452, .362, .296],
		[-2.092, -2.091, -2.086, -2.079, -2.071, -2.062, -2.050, -2.029, -1.996, -1.95, -1.90, -1.858, -1.823, -1.794, -1.771]),
	([0, .17, .33, .43, .50, .565, .63, .70, .765, .826, .870, .895, .902, .891, .860],
		[.772, .771, .767, .761, .756, .75, .741, .726, .70, .66, .607, .535, .442, .361, .302],
		[-2.080, -2.079, -2.074, -2.067, -2.060, -2.052, -2.041, -2.022, -1.993, -1.952, -1.906, -1.866, -1.833, -1.804, -1.781]),
	([0, .17, .33, .43, .50, .565, .63, .70, .765, .824, .866, .889, .896, .885, .857],
		[.69, .69, .687, .683, .679, .674, .666, .652, .629, .596, .552, .498, .425, .36, .308],
		[-2.072, -2.071, -2.067, -2.061, -2.055, -2.048, -2.038, -2.021, -1.995, -1.957, -1.914, -1.876, -1.844, -1.815, -1.792]),
	([0, .17, .33, .43, .50, .565, .63, .70, .765, .822, .862, .884, .890, .880, .855],
		[.56, .56, .559, .557, .555, .552, .547, .539, .525, .505, .479, .446, .40, .354, .314],
		[-2.080, -2.079, -2.075, -2.069, -2.063, -2.055, -2.045, -2.028, -2.001, -1.962, -1.92, -1.883, -1.852, -1.824, -1.802]),
	([0, .17, .33, .43, .50, .565, .63, .70, .762, .818, .857, .878, .884, .875, .853],
		[.44, .44, .44, .44, .439, .438, .437, .434, .429, .421, .41, .396, .374, .347, .319],
		[-2.066, -2.065, -2.061, -2.055, -2.049, -2.042, -2.032, -2.016, -1.99, -1.953, -1.913, -1.879, -1.851, -1.826, -1.808]),
	([0, .17, .33, .43, .50, .56, .62, .69, .752, .808, .846, .868, .875, .868, .85],
		[.355, .355, .355, .355, .355, .355, .355, .354, .353, .351, .349, .346, .342, .334, .323],
		[-2.030, -2.029, -2.025, -2.02, -2.014, -2.007, -1.998, -1.982, -1.957, -1.922, -1.887, -1.858, -1.835, -1.818, -1.806]),
]


def _main():
	rows = []
	# (the side's columns 9-14 between crest and sill; the wheel openings make their own edge)
	for z, m, v, c, w in zip(ZS, MID, VAL, CREST, WIDE):
		d = c - v
		x = [0, .17, .33, .43, .50, .565, .635, .71, .79, .868, .868 + (w - .868) * .62, w - .010, w, w - .022, w - .068]
		y = [m, m - .003, m - .013, v + (m - v) * .42 + .001, v, v + d * .22, v + d * .60, v + d * .90, c, c - .014, c - .062, c - .155, .43, .29, .176]
		y[12:] = [np.interp(-z, [1.2, 1.48, 1.72], q) for q in ((.43, .445, .472), (.29, .315, .352), (.176, .215, .262))] # (short behind the rear wheel)
		zz = np.full(15, z)
		k = np.interp(z, [-1.72, -1.48, -1.22, 1.28, 1.52, 1.75], [.06, .02, 0, 0, -.06, -.15]) # (at both ends the side's lines bunch up towards the wheel)
		zz[8:] += k * np.array([.13, .33, .57, .76, .90, .96, 1.0])
		rows.append((x, y, list(zz)))
	return rows


def net():
	rows = []
	for xs, ys, zs in NOSE + _main() + TAIL_:
		half = list(zip(xs, ys, zs))
		rows.append(half[::-1] + [(-x, y, w) for x, y, w in half[1:]])
	return np.array(rows)


def skin():
	return Skin(net())


# =============================================================================
# the curves that cut it
# =============================================================================


def at_z(s, z, v):
	"""uv of the skin at height v across it where it lies at z (z: a number or one a v)."""
	v = np.atleast_1d(np.asarray(v, float))
	z = np.broadcast_to(np.asarray(z, float), v.shape)
	u = np.linspace(s.u[2], s.u[-3], 200)
	out = []
	for zz, vv in zip(z, v):
		w = s.ev(np.stack([u, np.full(200, vv)], 1))[:, 2]
		out.append((np.interp(-zz, -w, u), vv))
	return np.array(out)


def vof(s, col, sx=1):
	"""v of a column (0 the middle .. 14 the sill) on the side sx."""
	j = 14 - col if sx > 0 else 14 + col
	return np.interp(j, np.arange(len(s.v)), s.v)


def opening(c, r):
	"""A wheel's opening: round over it, then nearly straight down to the sill."""
	a = arc(c, r, -14, 194, 84)
	d = np.array([-.0, -.30])
	return np.concatenate([[a[0] + d * [1, k] for k in (1, .75, .5, .25)], a, [a[-1] + d * [1, k] for k in (.25, .5, .75, 1)]])


def front_arch(s, sx, grow=0.0):
	r = .383 + grow
	pts = opening(FRONT, r)
	pts = pts[pts[:, 1] > .10]
	uv = s.side(pts, sx)
	v = out_v(s, sx)
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def rear_arch(s, sx, grow=0.0):
	r = .398 + grow
	pts = opening(REAR, r)
	uv = s.side(pts[pts[:, 1] > .10], sx)
	v = out_v(s, sx)
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def cockpit(s, grow=0.0):
	g = grow
	h = [(0, .43 + g), (.20, .425 + g), (.40, .39 + g), (.53 + g * .7, .30 + g * .7), (.605 + g, .13), (.622 + g, -.08), (.618 + g, -.30), (.585 + g, -.49), (.50 + g * .7, -.60 - g * .7), (.36, -.645 - g), (.18, -.655 - g), (0, -.656 - g)]
	h = np.array(h)
	c = np.concatenate([h, h[-2:0:-1] * [-1, 1]])
	return s.top(spline(c, 170, closed=True)[:-1])


def oval(s, c, rx, ry, a, d, n=48, e=2.0, dz=0.0):
	"""An oval laid on the skin along d: its middle c (x, y), half sizes, leaning by a; e > 2: squarer."""
	d = norm(np.array(d, float))
	F = frame(-d)
	t = np.linspace(0, 2 * math.pi, n, endpoint=False)
	p = np.stack([rx * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / e), ry * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / e)], 1)
	p = p @ np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]])
	o = np.array([c[0], c[1], dz])
	return s.proj(o + p[:, :1] * F[:, 0] + p[:, 1:] * F[:, 1], d)


HEAD_D = lambda sx: (-sx * .16, -.22, -1.0)  # the way one looks at a headlamp
TAIL_D = lambda sx: (-sx * .22, -.10, 1.0)


def headlamp(s, sx, grow=0.0):
	return oval(s, (sx * .700, .545), .118 + grow, .080 + grow, sx * .30, HEAD_D(sx), dz=1.9)


def taillamp(s, sx, grow=0.0):
	return oval(s, (sx * .672, .600), .098 + grow, .054 + grow, -sx * .10, TAIL_D(sx), dz=-2.0)


def mouth(s, grow=0.0):
	return oval(s, (0, .318), .335 + grow, .066 + grow, 0, (0, 0, -1), 64, 2.5, 1.5)


def duct(s, sx, grow=0.0):
	return oval(s, (sx * .600, .272), .056 + grow, .040 + grow, sx * .1, (0, 0, -1), 32, dz=1.5)


def pipes(s, grow=0.0):
	"""The notch in the tail's lower edge for the two pipes."""
	p = np.array(round_poly([(.135 + grow, .30), (.135 + grow, .405 + grow), (-.135 - grow, .405 + grow), (-.135 - grow, .30)], [0, .045, .045, 0], 6))
	q = resample(p, 40)
	q = q[q[:, 1] > .362]
	uv = s.front(q, back=True)
	return uv, [(s.U + .06, uv[-1, 1]), (s.U + .06, uv[0, 1])]


def door(s, sx):
	v = lambda c: vof(s, c, sx)
	p = round_poly([(.500, v(5.2)), (.520, v(13.15)), (-.455, v(13.15)), (-.44, v(5.2))], [0, .07, .09, 0], 7)
	p = densify(p, .03, False)
	return at_z(s, p[:, 0], p[:, 1])


def loop_top(s, pts, r):
	return s.top(densify(round_poly(pts, r, 6), .03))


def bonnet(s):
	return loop_top(s, [(.545, .60), (.47, 1.905), (-.47, 1.905), (-.545, .60)], [.05, .16, .16, .05])


def boot(s):
	return loop_top(s, [(.50, -1.30), (.40, -1.30 + .01), (-.40, -1.30 + .01), (-.50, -1.30), (-.52, -1.93), (.52, -1.93)], [.06, .5, .5, .06, .10, .10])


def seam(s, a, b, sx, n=24):
	"""A joint on the flank between two places of the side view, as a soft line."""
	return s.side(spline([a, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + .004), b], n), sx)


class Cuts:
	"""Every opening and gap of the skin, once."""

	def __init__(self, s):
		self.arch_f = both(lambda x: front_arch(s, x))
		self.arch_r = both(lambda x: rear_arch(s, x))
		self.cockpit = cockpit(s)
		self.lamp = both(lambda x: headlamp(s, x))
		self.tail = both(lambda x: taillamp(s, x))
		self.mouth = mouth(s)
		self.duct = both(lambda x: duct(s, x))
		self.pipes = pipes(s)
		self.louvre = both(lambda x: patch_top(s, x, .150, .335, .82, 1.10, .028))
		self.gaps = [(bonnet(s), .0036, True), (boot(s), .0032, True)]
		for sx in (1, -1):
			self.gaps.append((door(s, sx), .0036, False))
			self.gaps.append((seam(s, (1.63, .475), (1.90, .445), sx), .0026, False)) # the nose's cover, from the arch to the lamp
			self.gaps.append((seam(s, (-1.575, .52), (-1.93, .50), sx), .0026, False))

	def openings(self):
		return self.lamp + self.tail + self.duct + self.louvre + [self.mouth, self.pipes]

	def holes(self):
		return self.arch_f + self.arch_r + [self.cockpit] + self.openings()


def panels(s, c, **kw):
	return trim(s, holes=c.holes(), gaps=c.gaps, kind=PAINT, name="body.skin", **{**dict(tol=.0007, hmin=.014, hmax=.085, edge_tol=.0004, edge_hmax=.05), **kw})

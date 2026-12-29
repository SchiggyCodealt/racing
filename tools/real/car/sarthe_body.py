"""sarthe_body.py: the Sarthe's skins and the curves that cut them: the body (tall wings, the nose sunk between them, channels
beside the cabin, the deck) and the cabin (a narrow bubble that runs back into the engine cover's spine)."""
import math
import numpy as np
from lib import *
from surf import trim
from racer_body import densify, arc
from aero import skin

FRONT = (1.595, 0.36)
REAR = (-1.619, 0.37)

# The body's left half from the middle line to the sill: (z, x, y), z one number or one a column. Columns: 0-1 the middle, 2-3 its
# edge, 4 the channel, 5 the wing's foot, 6 its inner wall, 7-8 its crest, 9-10 the shoulder, 11-13 the side, 14 the sill's edge.
SECT = [
	([2.660, 2.655, 2.625, 2.60, 2.57, 2.54, 2.52, 2.505, 2.48, 2.44, 2.40, 2.36, 2.33, 2.31, 2.30],
		[0, .17, .32, .40, .50, .585, .64, .71, .80, .90, .955, .99, 1.002, .994, .95], [.17] * 11 + [.168, .166, .164, .16]),
	([2.685, 2.68, 2.65, 2.62, 2.585, 2.555, 2.535, 2.515, 2.488, 2.445, 2.40, 2.355, 2.325, 2.305, 2.295],
		[0, .17, .32, .40, .50, .585, .64, .71, .805, .91, .968, 1.004, 1.016, 1.006, .955], [.222, .222, .221, .219, .220, .232, .250, .262, .268, .264, .254, .236, .218, .20, .163]),
	([2.670, 2.665, 2.635, 2.60, 2.555, 2.52, 2.50, 2.485, 2.462, 2.42, 2.375, 2.325, 2.295, 2.275, 2.265],
		[0, .17, .32, .40, .50, .582, .632, .705, .805, .915, .98, 1.020, 1.032, 1.020, .963], [.270, .270, .266, .254, .250, .285, .350, .395, .415, .408, .385, .338, .282, .232, .165]),
	([2.56, 2.56, 2.55, 2.515, 2.475, 2.445, 2.435, 2.425, 2.405, 2.365, 2.322, 2.275, 2.245, 2.225, 2.215],
		[0, .17, .318, .39, .48, .562, .616, .695, .80, .92, .992, 1.036, 1.048, 1.034, .973], [.320, .319, .310, .280, .268, .330, .470, .555, .585, .578, .542, .460, .365, .275, .168]),
	([2.32, 2.32, 2.315, 2.305, 2.29, 2.275, 2.27, 2.262, 2.248, 2.22, 2.185, 2.15, 2.13, 2.12, 2.11],
		[0, .17, .315, .38, .47, .552, .605, .69, .80, .932, 1.010, 1.056, 1.068, 1.052, .985], [.372, .371, .358, .312, .290, .358, .535, .652, .692, .686, .640, .536, .412, .298, .170]),
	(1.98, [0, .17, .313, .375, .465, .546, .60, .688, .80, .944, 1.030, 1.076, 1.087, 1.070, 1.0],
		[.432, .431, .415, .360, .330, .380, .580, .732, .782, .776, .722, .598, .452, .312, .172]),
	(1.60, [0, .17, .313, .373, .465, .545, .60, .69, .803, .950, 1.042, 1.088, 1.098, 1.082, 1.012],
		[.494, .492, .472, .416, .378, .412, .612, .772, .826, .820, .762, .630, .474, .318, .175]),
	(1.22, [0, .17, .318, .38, .47, .55, .61, .70, .812, .946, 1.030, 1.072, 1.078, 1.058, .988],
		[.552, .550, .528, .474, .428, .440, .598, .742, .794, .788, .730, .606, .462, .315, .175]),
	(.88, [0, .18, .335, .40, .49, .57, .635, .722, .825, .935, .998, 1.026, 1.022, .992, .935],
		[.596, .594, .574, .522, .472, .470, .552, .650, .700, .696, .646, .546, .428, .302, .175]),
	(.50, [0, .19, .37, .44, .53, .615, .685, .765, .848, .930, .975, .990, .970, .935, .888],
		[.630, .629, .610, .566, .522, .512, .545, .590, .618, .614, .574, .496, .394, .286, .175]),
	(.10, [0, .19, .39, .465, .555, .64, .71, .785, .855, .925, .964, .974, .950, .910, .868],
		[.650, .649, .634, .596, .558, .542, .554, .575, .588, .582, .547, .478, .382, .280, .175]),
	(-.30, [0, .19, .40, .475, .57, .655, .725, .795, .865, .935, .977, .988, .960, .915, .870],
		[.665, .664, .650, .616, .580, .566, .577, .597, .610, .603, .565, .490, .392, .284, .175]),
	(-.70, [0, .185, .385, .46, .55, .635, .705, .785, .867, .958, 1.012, 1.028, 1.006, .960, .900],
		[.672, .671, .656, .622, .590, .584, .612, .652, .676, .668, .624, .534, .420, .300, .178]),
	(-1.12, [0, .17, .345, .425, .52, .605, .665, .748, .843, .972, 1.058, 1.093, 1.092, 1.066, .985],
		[.668, .667, .650, .614, .590, .610, .700, .790, .824, .816, .760, .640, .488, .332, .18]),
	(-1.62, [0, .17, .34, .41, .50, .58, .637, .722, .828, .978, 1.072, 1.108, 1.112, 1.096, 1.010],
		[.648, .647, .630, .592, .566, .595, .716, .836, .872, .866, .808, .678, .510, .342, .185]),
	(-2.05, [0, .17, .335, .405, .495, .575, .632, .717, .824, .972, 1.066, 1.102, 1.106, 1.089, 1.0],
		[.628, .627, .610, .574, .550, .578, .705, .828, .866, .861, .806, .680, .516, .358, .22]),
	(-2.38, [0, .17, .33, .40, .49, .572, .630, .714, .819, .957, 1.046, 1.080, 1.083, 1.063, .982],
		[.612, .611, .596, .562, .540, .562, .682, .802, .840, .835, .782, .662, .514, .374, .26]),
	(-2.60, [0, .17, .328, .396, .485, .566, .626, .710, .814, .937, 1.020, 1.052, 1.054, 1.034, .960],
		[.602, .601, .588, .558, .538, .556, .664, .780, .816, .812, .762, .650, .512, .388, .29]),
]

# The cabin's left half: (z, top, half width of the roof, of the widest place, height of the roof's edge, of the widest place, the foot's half width)
CAB = [
	(1.085, .560, .150, .300, .550, .515, .330),
	(.98, .614, .200, .378, .598, .545, .405),
	(.80, .714, .262, .455, .682, .570, .480),
	(.55, .842, .318, .515, .790, .590, .540),
	(.30, .944, .345, .545, .880, .610, .575),
	(.05, 1.012, .355, .556, .942, .625, .590),
	(-.22, 1.042, .350, .552, .972, .635, .590),
	(-.52, 1.040, .325, .528, .970, .640, .570),
	(-.82, 1.012, .282, .480, .938, .640, .530),
	(-1.12, .964, .228, .412, .886, .630, .470),
	(-1.45, .895, .170, .328, .816, .610, .385),
	(-1.80, .814, .115, .235, .742, .585, .285),
	(-2.12, .738, .070, .150, .682, .565, .190),
	(-2.40, .672, .035, .080, .636, .555, .105),
]


def net():
	rows = []
	for z, xs, ys in SECT:
		zz = z if isinstance(z, list) else [z] * len(xs)
		half = list(zip(xs, ys, zz))
		rows.append(half[::-1] + [(-x, y, w) for x, y, w in half[1:]])
	return np.array(rows)


def _cab_half(z, yt, wr, wm, ye, ym, wf):
	k, h = wm - wr, ye - ym
	return [(0, yt), (.40 * wr, yt - (yt - ye) * .10), (.76 * wr, yt - (yt - ye) * .42), (wr, ye), (wr + .34 * k, ye - h * .24), (wr + .64 * k, ye - h * .52), (wr + .87 * k, ym + h * .20), (wm, ym), (wf, ym - .070), (wf + .01, ym - .16)]


def cab_net():
	rows = []
	for q in CAB:
		half = [(x, y, q[0]) for x, y in _cab_half(*q)]
		rows.append(half[::-1] + [(-x, y, z) for x, y, z in half[1:]])
	return np.array(rows)


def body():
	return skin(net(), .002)


def cab():
	return skin(cab_net(), .0015)


Z0 = [q[0] if isinstance(q[0], (int, float)) else q[0][0] for q in SECT]


def both(f):
	return [f(1), f(-1)]


def out_v(s, sx, d=.06):
	return -d if sx > 0 else s.V + d


def front_arch(s, sx, grow=0.0):
	"""The front wheel's opening: over the wheel, then back along the side as the channel's tall outlet."""
	up = arc(FRONT, .420 + grow, -28, 100, 60, .350 + grow)
	back = round_poly([up[-1], (1.235, .665 + grow), (.70, .515 + grow), (.585 - grow, .16)], [0, .12, .09, 0], 10)[1:]
	pts = np.concatenate([up, resample(back, 60)])
	pts = pts[pts[:, 1] > .185]
	uv = s.side(pts, sx)
	v = out_v(s, sx)
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def rear_arch(s, sx, grow=0.0):
	up = arc(REAR, .430 + grow, -30, 162, 70, .352 + grow)
	back = round_poly([up[-1], (-2.13, .43 + grow), (-2.61, .42 + grow)], [0, .07, 0], 8)[1:]
	pts = np.concatenate([up, resample(back, 30)])
	pts = pts[pts[:, 1] > .20]
	uv = s.side(pts, sx)
	v = out_v(s, sx)
	return uv, [(s.U + .06, uv[-1, 1]), (s.U + .06, v), (uv[0, 0], v)]


def cab_hole(s, g=0.0):
	"""Where the cabin stands: open below it."""
	h = [(0, .90 + g), (.16, .885 + g), (.29, .80 + g), (.385 + g, .62), (.435 + g, .35), (.455 + g, .05), (.452 + g, -.25), (.42 + g, -.52), (.36 + g, -.70), (.24, -.78 - g), (0, -.79 - g)]
	h = np.array(h)
	return s.top(spline(np.concatenate([h, h[-2:0:-1] * [-1, 1]]), 150, closed=True)[:-1])


def patch(s, sx, x0, x1, z0, z1, r=.028, shear=0.0):
	xm = (x0 + x1) / 2
	p = [(x1, z1 - shear * (x1 - xm)), (x0, z1 - shear * (x0 - xm)), (x0, z0 - shear * (x0 - xm)), (x1, z0 - shear * (x1 - xm))]
	q = np.array(round_poly(p, r, 5))
	q[:, 0] *= sx
	return s.top(densify(q))


def lamp(s, sx):
	"""A tall lamp on the front wing's face, leaning outwards."""
	p = round_poly([(.665, .335), (.905, .318), (.975, .352), (.948, .560), (.865, .632), (.735, .622), (.650, .520)], [.03, .04, .04, .06, .06, .06, .05], 6)
	return s.front(densify(p * [sx, 1], .015))


def duct(s, sx):
	p = round_poly([(.640, .196), (.880, .196), (.895, .258), (.655, .272)], .02, 5)
	return s.front(densify(p * [sx, 1], .015))


def nose_inlet(s):
	p = round_poly([(-.40, .188), (.40, .188), (.35, .236), (-.35, .236)], .018, 5)
	return s.front(densify(p, .02))


def windscreen(s, g=0.0):
	"""From above: its foot swept round, its top edge well back over the driver."""
	h = [(0, .955 + g), (.15, .928 + g), (.29, .845 + g), (.395 + g, .70), (.447 + g, .55), (.450 + g, .41), (.418 + g, .26), (.366 + g, .075), (.320, -.005 - g), (.16, -.055 - g), (0, -.066 - g)]
	h = np.array(h)
	q = np.concatenate([h, h[-2:0:-1] * [-1, 1]])
	return s.top(spline(q, 150, closed=True)[:-1])


def side_window(s, sx, g=0.0):
	p = round_poly([(.40, .718), (.19, .858), (.01, .918), (-.34, .934), (-.46, .885), (-.42, .715), (.10, .688)], [.03, .12, .10, .06, .05, .05, .2], 6)
	return s.side(densify(p, .02), sx)


def door(s, sx):
	p = round_poly([(.60, .640), (.245, .900), (.05, .990), (-.44, 1.003), (-.55, .93), (-.50, .60), (.20, .575)], [.05, .10, .10, .06, .06, .05, .3], 6)
	return s.side(densify(p, .02), sx)


class Cuts:
	def __init__(self, s, c):
		self.arch_f = both(lambda x: front_arch(s, x))
		self.arch_r = both(lambda x: rear_arch(s, x))
		self.cab = cab_hole(s)
		self.lamp = both(lambda x: lamp(s, x))
		self.duct = both(lambda x: duct(s, x))
		self.nose = nose_inlet(s)
		self.lv_f = (.735, .950, 1.42, 1.86)
		self.lv_r = (.745, .965, -1.84, -1.42)
		self.lv_d = (.085, .285, -2.36, -1.98)
		self.louvre = [patch(s, x, *q) for q in (self.lv_f, self.lv_r) for x in (1, -1)]
		self.scoop = both(lambda x: patch(s, x, .665, .830, .06, .40, .04, .55)) # the radiators' second mouth on the pod's top
		self.screen = windscreen(c)
		self.side = both(lambda x: side_window(c, x))
		self.door = both(lambda x: door(c, x))
		u = lambda z: np.interp(-np.asarray(z, float), -np.array(Z0), s.u)
		def across(z, zs):
			v = np.linspace(-.05, s.V + .05, 160)
			k = np.clip((np.abs(v - s.V / 2) / (s.V / 2) - .35) / .25, 0, 1)
			return np.stack([u(z + (zs - z) * k * k * (3 - 2 * k)), v], 1)
		def along(col, z0, z1, sx, n=60):
			j = 14 - col if sx > 0 else 14 + col
			return np.stack([u(np.linspace(z0, z1, n)), np.full(n, np.interp(j, np.arange(len(s.v)), s.v))], 1)
		self.gaps = [(across(1.02, .80), .0035, False), (across(-.90, -.86), .0035, False)]
		for sx in (1, -1):
			self.gaps.append((along(3.1, 1.02, 2.60, sx), .003, False))
			self.gaps.append((along(10.6, .70, -.87, sx), .003, False))
		uc = lambda z: np.interp(-z, [-q[0] for q in CAB], c.u)
		self.cab_gaps = [(q, .003, True) for q in self.door] + [(np.stack([np.full(120, uc(-.93)), np.linspace(-.03, c.V + .03, 120)], 1), .003, False)]

	def holes(self):
		return self.arch_f + self.arch_r + [self.cab, self.nose] + self.lamp + self.duct + self.louvre + self.scoop


SK = dict(tol=.0010, hmin=.015, hmax=.095, edge_tol=.0004, edge_hmax=.05)


def panels(s, k, **kw):
	return trim(s, holes=k.holes(), gaps=k.gaps, kind=PAINT, name="body.skin", **{**SK, **kw})


def cab_panels(c, k, **kw):
	return trim(c, holes=[k.screen] + k.side, gaps=k.cab_gaps, kind=PAINT, name="cab.skin", **{**SK, "flange": .022, "tol": .0012, "hmin": .018, **kw})

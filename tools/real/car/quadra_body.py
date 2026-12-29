"""quadra_body.py: the Quadra's own shape: a square coupe of the early eighties. One skin from the bonnet's front edge over
the cabin to the boot, bands round the nose and the tail, box arches."""
import math
import numpy as np
from lib import *
import surf
import rally
from rally import Body, Flare, half, path_round, band, densify

FRONT, REAR = (1.276, .350), (-1.221, .350)
FACE = .998   # how far out the box arches stand

# feature lines: the sill's inner edge, the sill, the waist, the shoulder, the belt (the greenhouse's foot; on the bonnet the
# foot of the raised middle), the roof's edge (on the bonnet: the raised middle's edge), the middle: (x, y, z, radius)
SI, SC, WA, SH, BE, RC, CE = range(7)


def _st(ce, rc, be, sh, wa, sc):
	(cy, cz), (rx, ry, rz, rr), (bx, by, bz, br), (sx, sy, sz), (wx, wz), (qx, qy, qz) = ce, rc, be, sh, wa, sc
	return [(qx - .10, qy - .008, qz, .01), (qx, qy, qz, .022), (wx, .50, wz, .30), (sx, sy, sz, .024), (bx, by, bz, br), (rx, ry, rz, rr), (0, cy, cz, .01)]


STATIONS = [
	_st((.786, 2.090), (.560, .780, 2.066, .016), (.592, .762, 2.060, .014), (.782, .744, 2.008), (.797, 1.985), (.777, .222, 1.985)),
	_st((.809, 1.900), (.572, .803, 1.880, .016), (.604, .786, 1.876, .014), (.800, .769, 1.860), (.822, 1.850), (.796, .218, 1.850)),
	_st((.863, 1.300), (.612, .857, 1.290, .016), (.644, .840, 1.290, .014), (.832, .822, 1.290), (.852, 1.290), (.826, .215, 1.290)),
	_st((.914, .800), (.650, .908, .740, .016), (.682, .890, .736, .014), (.851, .868, .730), (.870, .730), (.844, .215, .730)),
	_st((.926, .742), (.700, .912, .668, .030), (.796, .893, .660, .028), (.852, .872, .655), (.872, .655), (.846, .215, .655)),
	_st((1.352, .215), (.628, 1.300, .140, .050), (.799, .899, .130, .030), (.854, .876, .130), (.875, .130), (.850, .215, .130)),
	_st((1.387, -.380), (.640, 1.327, -.400, .050), (.800, .903, -.400, .030), (.856, .880, -.400), (.877, -.400), (.851, .215, -.400)),
	_st((1.360, -.985), (.630, 1.303, -1.035, .050), (.799, .907, -1.040, .030), (.855, .884, -1.040), (.874, -1.040), (.848, .215, -1.040)),
	_st((.986, -1.500), (.662, .972, -1.455, .040), (.786, .927, -1.450, .034), (.848, .889, -1.450), (.864, -1.450), (.840, .222, -1.450)),
	_st((.976, -1.560), (.668, .966, -1.540, .030), (.770, .934, -1.530, .022), (.844, .889, -1.530), (.860, -1.530), (.836, .226, -1.530)),
	_st((.966, -2.035), (.650, .958, -2.020, .030), (.745, .934, -2.010, .022), (.803, .884, -1.985), (.822, -1.965), (.800, .250, -1.965)),
]
SOFT = [0, .25, .3, .02, .035, .085, .4, .10, .05, .03, 0]




# ---- the nose and the tail seen from above, from the left side round to the right one: (x, z)
NOSE = path_round(half([(.802, 1.985), (.791, 2.050), (.60, 2.090), (0, 2.118)]), [0, .055, .6, .6, .6, .055, 0])
TAIL = path_round(half([(.822, -1.968), (.808, -2.040), (.60, -2.062), (0, -2.078)]), [0, .045, .5, .5, .5, .045, 0])


_top = {}


def skin():
	def fit(n):
		n = rally.fit_end(n, 0, rally.inner_edge(NOSE, .0475), 1.9815)
		return rally.fit_end(n, -1, rally.inner_edge(TAIL, .0315), -1.9645)
	s = Body(STATIONS, SOFT, bulge=[0, .004, .004, .001, .003, 0], na=6, nf=[2, 4, 4, 1, 4, 6], fit=fit)
	for k in (0, -1):
		r = s.net[k][len(s.net[k]) // 2:]
		r = r[np.argsort(-r[:, 0])]
		i = r[:, 1] > r[:, 1].min() + .3
		_top[k] = (-r[i, 0], r[i, 1])
	return s


def edge_y(k, x):
	"""How high the skin's front (0) or rear (-1) edge is at x, up to the shoulder: the nose and the tail end there."""
	if not _top:
		skin()
	return np.interp(min(abs(x), .772), *_top[k])


def nose_skin():
	"""Between the bumper and the bonnet: leans back a little, rolls over into the bonnet."""
	def prof(x, z, t):
		y1 = edge_y(0, x) - .0005
		y0 = .545
		l = lambda y: -.018 * (y - y0) / .24
		return [(l(y), y) for y in np.linspace(y0, y1 - .030, 7)] + [(l(y1 - .018) - .0010, y1 - .018), (l(y1) - .0055, y1 - .0085), (l(y1) - .014, y1 - .0018), (l(y1) - .026, y1 + .0008)]
	return band(NOSE, prof)


DAM = path_round(half([(.835, 1.840), (.822, 1.990), (.800, 2.085), (.58, 2.135), (0, 2.160)]), [0, .3, .075, .6, .6, .6, .075, .3, 0])


def dam_skin():
	"""The air dam under the bumper: comes forward towards its foot."""
	def prof(x, z, t):
		return [(-.012, .450), (-.010, .415), (-.004, .37), (.004, .32), (.012, .27), (.020, .225), (.026, .195), (.028, .180), (.022, .170), (.006, .165)][::-1]
	return band(DAM, prof)


def tail_skin():
	def prof(x, z, t):
		y1 = edge_y(-1, x) - .0016
		return [(0, .40), (.004, .50), (.006, .60), (.004, .70), (.000, y1 - .10), (-.004, y1 - .030), (-.0055, y1 - .016), (-.0095, y1 - .0065), (-.017, y1 - .0008), (-.028, y1 + .0016)]
	return band(TAIL, prof)


VALANCE = path_round(half([(.838, -1.790), (.830, -1.95), (.806, -2.055), (.58, -2.092), (0, -2.105)]), [0, .2, .06, .5, .5, .5, .06, .2, 0])


def valance_skin():
	def prof(x, z, t):
		return [(-.075, .232), (-.060, .240), (-.040, .262), (-.022, .30), (-.010, .35), (-.004, .40), (-.004, .47)]
	return band(VALANCE, prof)


def flares(s):
	f = Flare(s, FRONT, [(1.836, .222), (1.800, .800), (.800, .815), (.690, .222)], FACE, .424, .402, ro=[.07, .07], slope=.026, lean=.03)
	r = Flare(s, REAR, [(-.640, .222), (-.700, .838), (-1.720, .842), (-1.800, .236)], FACE, .424, .402, ro=[.07, .09], slope=.028, lean=.03)
	return f, r


# ---- windows, seen from the side as (z, y) and from above as (x, z)
def windscreen(s):
	p = [(.640, .628), (.590, .175), (-.590, .175), (-.640, .628)]
	n = 12
	q = np.array(round_poly(p, [.05, .055, .055, .05], 5))
	bow = lambda x: .072 * (1 - (abs(x) / .65) ** 2)
	q[:, 1] += np.array([bow(x) for x in q[:, 0]]) * np.where(q[:, 1] > .4, 1, .95)
	q = densify(q, .02)
	k = np.abs(np.gradient(q[:, 1])) < .012
	return s.top(_bowed(p, bow, [.05, .055, .055, .05]))


def _bowed(p, bow, r):
	"""A trapezium with rounded corners whose front and rear edges are bowed: (x, z + bow(x))."""
	q = densify(round_poly(p, r, 6), .02)
	return np.c_[q[:, 0], q[:, 1] + np.array([bow(x) for x in q[:, 0]])]


def rear_window(s):
	bow = lambda x: -.045 * (1 - (abs(x) / .62) ** 2)
	return s.top(_bowed([(.560, -1.075), (-.560, -1.075), (-.585, -1.385), (.585, -1.385)], bow, [.05, .05, .04, .04]))


DOOR = round_poly([(.508, .944), (.128, 1.262), (.075, 1.286), (-.505, 1.292), (-.525, .944)], [.018, .05, .03, .022, .022], 5)
QUARTER = round_poly([(-.605, .944), (-.590, 1.292), (-.810, 1.288), (-.980, .944)], [.022, .022, .040, .030], 5)


def side_windows(s, sx):
	return [s.side(densify(DOOR), sx), s.side(densify(QUARTER), sx)]


class Cuts:
	"""Every opening and gap of the Quadra's body, once."""

	def __init__(self, s):
		both = lambda f: [f(1), f(-1)]
		self.arch_f = both(lambda x: rally.arch_hole(s, x, FRONT, .452, .425, .2235))
		self.arch_r = both(lambda x: rally.arch_hole(s, x, REAR, .452, .425, .2235))
		self.screen, self.rear = windscreen(s), rear_window(s)
		self.sides = sum([side_windows(s, x) for x in (1, -1)], [])
		# the black panel before the windscreen, the bonnet's vents
		cow = _bowed([(.690, .690), (.690, .742), (-.690, .742), (-.690, .690)], lambda x: .062 * (1 - (abs(x) / .69) ** 2), .010)
		self.cowl = s.top(cow)
		self.vents = both(lambda x: s.top(densify(round_poly(np.array([(.150, 1.04), (.470, 1.02), (.455, 1.30), (.150, 1.32)]) * [x, 1], .014, 4))))
		self.pillar = both(lambda x: s.side(densify(round_poly([(-1.060, 1.150), (-1.150, 1.150), (-1.245, .985), (-1.130, .985)], .012, 4)), x))
		g = .0035
		self.gaps = [(s.across(lambda k: .800 - .055 * min(k * 1.45, 1) ** 2, .0), g, False)] # (the bonnet's rear edge, across to the doors' line)
		cut = lambda uv, v0, v1: uv[(uv[:, 1] > v0) & (uv[:, 1] < v1)]
		self.gaps[0] = (cut(self.gaps[0][0], s.col[SH] + .03, s.V - s.col[SH] - .03), g, False)
		for sx in (1, -1):
			self.gaps.append((s.line(SH, .742, 2.10, sx, dv=.032), .003, False)) # the bonnet's sides
			# the door: down at its front, along the sill, up at its back
			vb, vs = s.col[BE] - .004, s.v_at(0, .300)
			dn, up = s.girth(.590, vb, vs, sx), s.girth(-.548, vs, vb, sx)
			lo = np.stack([np.linspace(dn[-1, 0], up[0, 0], 60), np.full(60, vs if sx > 0 else s.V - vs)], 1)
			self.gaps.append((rally.joint([dn, lo, up], .035), g, False))
			# the boot lid's side
			self.gaps.append((s.line(BE, -1.535, -2.06, sx, dv=.060), .003, False))
		a = s.across(lambda k: -1.545 - .0 * k, .0)
		self.gaps.append((cut(a, s.col[BE] + .058, s.V - s.col[BE] - .058), .003, False))
		fl = densify(round_poly([(-1.36, .895 - .02), (-1.36, .845)], 0, 1), .02, False)

	def holes(self):
		return self.arch_f + self.arch_r + [self.screen, self.rear, self.cowl] + self.sides + self.vents + self.pillar

	def windows(self):
		return [self.screen, self.rear] + self.sides

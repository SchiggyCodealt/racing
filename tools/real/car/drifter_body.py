"""drifter_body.py: the Drifter's own shape: a modern rally hatchback. One skin from the bonnet's front edge over the tall cabin
down the tailgate's glass, bands round the nose and the tail, faceted box arches."""
import math
import numpy as np
from lib import *
import surf
import rally
from rally import Body, Flare, half, path_round, band, densify

FRONT, REAR = (1.305, .370), (-1.250, .370)
FACE = .996   # how far out the arches stand

# feature lines (quadra_body.py): sill inside, sill, waist, shoulder, belt, roof edge (on the bonnet: the raised middle), middle
SI, SC, WA, SH, BE, RC, CE = range(7)


def _st(ce, rc, be, sh, wa, sc):
	(cy, cz), (rx, ry, rz, rr), (bx, by, bz, br), (sx, sy, sz), (wx, wy, wz), (qx, qy, qz) = ce, rc, be, sh, wa, sc
	return [(qx - .10, qy - .008, qz, .01), (qx, qy, qz, .030), (wx, wy, wz, .30), (sx, sy, sz, .016), (bx, by, bz, br), (rx, ry, rz, rr), (0, cy, cz, .01)]


STATIONS = [
	_st((.812, 2.070), (.440, .800, 2.050, .022), (.650, .784, 1.985, .06), (.788, .742, 1.880), (.836, .50, 1.862), (.814, .212, 1.862)),
	_st((.872, 1.780), (.478, .860, 1.765, .022), (.696, .838, 1.745, .06), (.822, .784, 1.720), (.858, .50, 1.720), (.834, .205, 1.720)),
	_st((.930, 1.340), (.515, .918, 1.330, .022), (.736, .891, 1.320, .06), (.848, .826, 1.310), (.874, .51, 1.310), (.844, .200, 1.310)),
	_st((.972, 1.040), (.545, .960, .990, .022), (.752, .924, .970, .05), (.858, .852, .960), (.880, .52, .960), (.848, .200, .960)),
	_st((.990, .975), (.660, .966, .860, .034), (.788, .934, .830, .034), (.863, .864, .820), (.882, .52, .820), (.849, .200, .820)),
	_st((1.368, .215), (.588, 1.312, .110, .065), (.796, .958, .100, .030), (.870, .886, .100), (.887, .53, .100), (.852, .200, .100)),
	_st((1.408, -.420), (.602, 1.350, -.440, .065), (.800, .982, -.440, .030), (.874, .908, -.440), (.890, .53, -.440), (.853, .200, -.440)),
	_st((1.380, -1.480), (.572, 1.328, -1.470, .065), (.796, 1.014, -1.460, .030), (.872, .938, -1.460), (.887, .53, -1.460), (.849, .205, -1.460)),
	_st((1.352, -1.630), (.560, 1.308, -1.590, .065), (.792, 1.018, -1.550, .030), (.868, .942, -1.540), (.884, .53, -1.540), (.847, .210, -1.540)),
	_st((1.040, -1.985), (.610, 1.024, -1.950, .050), (.752, .990, -1.880, .040), (.842, .924, -1.850), (.866, .53, -1.835), (.834, .235, -1.835)),
]
SOFT = [0, .3, .3, .06, .045, .11, .45, .30, .055, 0]

# ---- the nose and the tail seen from above, from the left side round to the right one: (x, z)
NOSE = path_round(half([(.832, 1.866), (.812, 1.990), (.560, 2.108), (0, 2.150)]), [0, .13, .45, .9, .45, .13, 0], n=9)
TAIL = path_round(half([(.862, -1.840), (.846, -1.975), (.600, -2.042), (0, -2.066)]), [0, .10, .5, .9, .5, .10, 0], n=9)

# ---- the bands' profiles, (out, height 0..1). The face: a lip, the bumper's body, its upper edge, the mask with the lamps leaning
# back, the roll into the bonnet. The back: the diffuser's edge, the bumper, a ledge, the tailgate, the roll under its glass.
FACE_PROF = [(-.030, 0), (.000, .012), (.022, .05), (.030, .11), (.031, .20), (.034, .32), (.036, .44), (.034, .52), (.026, .575), (.008, .625), (-.010, .68), (-.028, .76), (-.046, .84), (-.062, .905), (-.072, .945), (-.082, .975), (-.094, .993), (-.106, 1.0)]
BACK_PROF = [(-.050, 0), (-.018, .02), (.012, .07), (.030, .14), (.040, .24), (.043, .34), (.040, .42), (.030, .465), (.012, .495), (.004, .52), (.002, .60), (.000, .70), (-.006, .80), (-.018, .87), (-.026, .93), (-.034, .968), (-.046, .990), (-.062, 1.0)]


class _End:
	"""One end of the car: a band whose ends carry on the hull's side and whose top edge is the hull's own edge."""

	def __init__(self, path, prof, y0, k, turn, w):
		self.path, self.prof, self.y0, self.k = path, np.array(prof, float), y0, k
		self.x0 = path[0, 0]
		t = norm(np.gradient(path, axis=0))
		n = np.stack([t[:, 1], -t[:, 0]], 1)
		if (n * (path - path.mean(0))).sum() < 0:
			n = -n
		d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
		self.t = d / d[-1]
		q = np.clip(np.minimum(self.t, 1 - self.t) / w, 0, 1)
		self.q = q * q * (3 - 2 * q)       # 0 at the ends, 1 over the middle
		self.top = path + n * (self.prof[-1, 0] * self.q + (turn - self.x0) * (1 - self.q))[:, None] # its upper edge from above
		self.turn = turn

	def fit(self, net):
		"""The hull's edge brought to the band's upper one."""
		T = self.top[self.top[:, 0] >= -1e-9][::-1] # from the middle to the left
		x = np.maximum.accumulate(T[:, 0])
		net = rally.fit_end(net, self.k, lambda a: np.interp(np.abs(a), x, T[:, 1]), self.path[0, 1], reach=.22 if self.k == 0 else .12)
		r = net[self.k][len(net[0]) // 2:]
		x = np.maximum.accumulate(-r[:, 0])
		i = int(np.argmax(x >= self.turn)) + 1
		self.xy = (x[:i], r[:i, 1])                   # height over x along the edge, from the middle out
		up = net[self.k][len(net[0]) // 2:][::-1]      # (from the right sill up)
		j = int(np.argmax(-up[:, 0]))
		e = j + int(np.argmax(-up[j:, 0] < self.turn - .02))
		self.side = (np.maximum.accumulate(up[:e + 1, 1]), -up[:e + 1, 0])
		return net

	def skin(self):
		def prof(x, z, t):
			q = np.interp(t, self.t, self.q)
			y1 = np.interp(abs(np.interp(t, self.t, self.top[:, 0])), *self.xy) - .0008
			ys = self.y0 + (y1 - self.y0) * self.prof[:, 1]
			return np.c_[self.prof[:, 0] * q + (np.interp(ys, *self.side) - self.x0) * (1 - q), ys]
		return band(self.path, prof)


NOSE_END = _End(NOSE, FACE_PROF, .190, 0, .806, .17)
TAIL_END = _End(TAIL, BACK_PROF, .245, -1, .836, .13)
_ready = []


def skin():
	s = Body(STATIONS, SOFT, bulge=[0, .006, .010, .004, .004, 0], na=6, nf=[2, 5, 5, 2, 4, 6], fit=lambda n: TAIL_END.fit(NOSE_END.fit(n)))
	_ready.append(1)
	return s


def nose_skin():
	if not _ready:
		skin()
	return NOSE_END.skin()


def tail_skin():
	if not _ready:
		skin()
	return TAIL_END.skin()


def flares(s, n=54):
	f = Flare(s, FRONT, [(1.830, .205), (1.808, .560), (1.640, .802), (.985, .812), (.800, .560), (.725, .205)], FACE, .446, .426, ro=[.10, .09, .09, .10], slope=.034, lean=.05, rb=.020, n=n)
	r = Flare(s, REAR, [(-.650, .205), (-.735, .590), (-.910, .862), (-1.570, .872), (-1.752, .640), (-1.800, .245)], FACE, .446, .426, ro=[.10, .09, .09, .10], slope=.036, lean=.05, rb=.020, n=n)
	return f, r


def _bowed(p, bow, r):
	q = densify(round_poly(p, r, 6), .02)
	return np.c_[q[:, 0], q[:, 1] + np.array([bow(x) for x in q[:, 0]])]


SCREEN_BOW = lambda x: .105 * (1 - (abs(x) / .64) ** 2)


def windscreen(s):
	return s.top(_bowed([(.640, .800), (.545, .150), (-.545, .150), (-.640, .800)], SCREEN_BOW, [.06, .07, .07, .06]))


def rear_window(s):
	bow = lambda x: -.050 * (1 - (abs(x) / .56) ** 2)
	return s.top(_bowed([(.475, -1.655), (-.475, -1.655), (-.555, -1.880), (.555, -1.880)], bow, [.05, .05, .06, .06]))


DOOR = round_poly([(.640, .972), (.110, 1.300), (.050, 1.324), (-.470, 1.336), (-.490, 1.020)], [.018, .06, .03, .024, .024], 5)
QUARTER = round_poly([(-.575, 1.026), (-.556, 1.336), (-1.080, 1.318), (-1.290, 1.052)], [.024, .024, .070, .040], 6)


def side_windows(s, sx):
	return [s.side(densify(DOOR), sx), s.side(densify(QUARTER), sx)]


class Cuts:
	"""Every opening and gap of the Drifter's body, once."""

	def __init__(self, s):
		both = lambda f: [f(1), f(-1)]
		self.arch_f = both(lambda x: rally.arch_hole(s, x, FRONT, .474, .450, .2065))
		self.arch_r = both(lambda x: rally.arch_hole(s, x, REAR, .474, .450, .2065))
		self.screen, self.rear = windscreen(s), rear_window(s)
		self.sides = sum([side_windows(s, x) for x in (1, -1)], [])
		cow = _bowed([(.690, .845), (.700, .885), (-.700, .885), (-.690, .845)], lambda x: .098 * (1 - (abs(x) / .70) ** 2), .010)
		self.cowl = s.top(cow)
		# the bonnet's vents: a pair of swept openings behind the radiator
		self.vents = both(lambda x: s.top(densify(round_poly(np.array([(.120, 1.300), (.455, 1.215), (.430, 1.395), (.120, 1.500)]) * [x, 1], [.02, .03, .03, .02], 5))))
		g = .0035
		cut = lambda uv, v0, v1: uv[(uv[:, 1] > v0) & (uv[:, 1] < v1)]
		b = s.col[SH] + .055
		a = s.across(lambda k: .985 - .100 * min(k * 1.40, 1) ** 2, .0)
		self.gaps = [(cut(a, b, s.V - b), g, False)]
		for sx in (1, -1):
			uv = s.line(SH, .905, 1.850, sx, dv=.052) # the bonnet's sides
			self.gaps.append((uv, .003, False))
			vb, vs = s.col[BE] - .004, s.v_at(0, .290)
			dn, up = s.girth(.690, vb, vs, sx), s.girth(-.524, vs, vb, sx)
			lo = np.stack([np.linspace(dn[-1, 0], up[0, 0], 60), np.full(60, vs if sx > 0 else s.V - vs)], 1)
			self.gaps.append((rally.joint([dn, lo, up], .045), g, False))
			# the tailgate: down beside its glass
			self.gaps.append((s.line(RC, -1.60, -1.96, sx, dv=-.030), .003, False))
		a = s.across(lambda k: -1.598 + .010 * k, .0)
		b = s.col[RC] - .030
		self.gaps.append((cut(a, b, s.V - b), .003, False))

	def holes(self):
		return self.arch_f + self.arch_r + [self.screen, self.rear, self.cowl] + self.sides + self.vents

	def windows(self):
		return [self.screen, self.rear] + self.sides


# ---- openings of the nose and the tail
def wrap(b, front, side, back=False, r=.012):
	"""An opening of a band that runs round its left corner: its points seen from the front (x, y), then those seen from the side
	(z, y), in order round it. Returns it on both sides."""
	out = []
	for sx in (1, -1):
		p = [b.front([(sx * x, y)], back=back)[0] if len(q) == 2 else None for q in front for x, y in [q]]
		p = p + [b.side([q], sx)[0] for q in side]
		o = round_poly(np.array(p), r, 5)
		out.append(densify(o if surf._ccw(o) else o[::-1], .012))
	return out


def lamps(b):
	return wrap(b, [(.725, .622), (.560, .630), (.420, .668), (.385, .706), (.560, .716), (.725, .712)], [(1.972, .708), (1.925, .694), (1.940, .650), (1.980, .628)])


def tail_lamps(b):
	return wrap(b, [(.700, .808), (.560, .820), (.450, .872), (.445, .925), (.560, .938), (.700, .930)], [(-1.965, .926), (-1.890, .915), (-1.905, .850), (-1.965, .812)], back=True)

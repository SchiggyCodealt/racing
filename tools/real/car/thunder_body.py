"""thunder_body.py: the Thunder's shape: a front-engined GT racer. Its skin is one surface from the splitter over bonnet, roof and tail
down to the diffuser; it is drawn by its long lines (the bonnet's edge, the belt, the fenders' crest, the sill), not by sections:
LINES gives each line's x and y along the car, the net's rows only sample them. Then the curves that cut it."""
import math
import numpy as np
from lib import *
from surf import Skin, trim
from racer_body import arc, both, densify

# The left half's lines from the middle to the sill: (z, x, y), from the nose back.
LINES = [
	None, # 0 the middle (MID), 1 and 2 follow it
	None,
	None,
	# 3 the bonnet's edge, the roof's edge
	[(2.295, .51, .612), (2.0, .505, .668), (1.5, .50, .727), (1.0, .50, .768), (.6, .50, .792), (.36, .50, .806), (.28, .50, .826), (.15, .50, .893), (-.02, .495, .982), (-.18, .49, 1.062), (-.33, .487, 1.123),
		(-.5, .485, 1.155), (-.75, .475, 1.156), (-1.0, .457, 1.122), (-1.25, .445, 1.050), (-1.5, .455, .972), (-1.75, .50, .921), (-2.0, .51, .905), (-2.3, .51, .921)],
	# 4 the valley beside the bonnet; the cant rail
	[(2.285, .585, .603), (2.0, .575, .658), (1.5, .565, .713), (1.0, .565, .754), (.6, .57, .779), (.30, .575, .794), (.20, .575, .817), (.05, .572, .887), (-.12, .568, .976), (-.28, .562, 1.052), (-.42, .557, 1.095),
		(-.55, .553, 1.112), (-.75, .545, 1.112), (-1.0, .53, 1.076), (-1.25, .52, 1.004), (-1.5, .53, .945), (-1.75, .565, .913), (-2.0, .58, .902), (-2.3, .58, .916)],
	# 5 the side windows' middle
	[(2.27, .65, .604), (2.0, .635, .664), (1.5, .625, .724), (1.0, .63, .760), (.6, .635, .783), (.25, .645, .798), (.12, .648, .818), (-.05, .647, .880), (-.22, .643, .950), (-.38, .64, .988),
		(-.55, .638, 1.003), (-.75, .63, 1.0), (-1.0, .615, .968), (-1.25, .605, .926), (-1.5, .61, .908), (-1.75, .635, .902), (-2.0, .655, .897), (-2.3, .655, .906)],
	# 6 the belt
	[(2.25, .715, .610), (2.0, .695, .684), (1.5, .685, .755), (1.0, .692, .782), (.6, .705, .791), (.2, .72, .800), (.0, .725, .820), (-.2, .727, .848), (-.4, .727, .862),
		(-.6, .725, .868), (-.9, .715, .870), (-1.2, .70, .878), (-1.5, .70, .892), (-1.75, .71, .896), (-2.0, .73, .890), (-2.3, .725, .890)],
	# 7 the shoulder inside
	[(2.22, .775, .612), (2.0, .752, .706), (1.5, .745, .790), (1.0, .752, .802), (.6, .765, .799), (.2, .775, .802), (-.2, .78, .816), (-.6, .78, .831), (-.9, .772, .850), (-1.2, .77, .886),
		(-1.5, .775, .908), (-1.75, .785, .907), (-2.0, .80, .890), (-2.28, .79, .872)],
	# 8, 9 the fenders' crest
	[(2.18, .835, .604), (2.0, .82, .706), (1.5, .82, .820), (1.0, .825, .815), (.6, .838, .798), (.2, .845, .796), (-.2, .848, .807), (-.6, .845, .823), (-.9, .848, .856), (-1.2, .862, .909),
		(-1.5, .87, .930), (-1.75, .87, .920), (-2.0, .868, .890), (-2.27, .848, .851)],
	[(2.13, .895, .590), (2.0, .895, .672), (1.5, .912, .834), (1.0, .90, .806), (.6, .91, .780), (.2, .917, .778), (-.2, .918, .790), (-.6, .92, .809), (-.9, .935, .846), (-1.2, .96, .902),
		(-1.5, .985, .928), (-1.75, .978, .912), (-2.0, .95, .872), (-2.26, .905, .818)],
	# 10 the shoulder outside, 11-13 the side, 14 the sill
	[(2.06, .95, .545), (1.9, .977, .640), (1.75, 1.005, .728), (1.5, 1.022, .786), (1.0, .985, .748), (.6, .978, .725), (.2, .975, .724), (-.2, .978, .738), (-.6, .988, .758), (-.9, 1.015, .790), (-1.2, 1.066, .838),
		(-1.5, 1.084, .857), (-1.75, 1.070, .838), (-2.0, 1.025, .797), (-2.25, .955, .752)],
	[(1.99, .990, .440), (1.85, 1.028, .530), (1.7, 1.058, .605), (1.5, 1.071, .655), (1.2, 1.048, .640), (.9, 1.018, .617), (.5, 1.0, .607), (.1, 1.0, .608), (-.3, 1.005, .620), (-.6, 1.025, .640), (-.9, 1.06, .668),
		(-1.2, 1.108, .704), (-1.5, 1.119, .718), (-1.75, 1.103, .702), (-2.0, 1.06, .672), (-2.245, .990, .640)],
	[(1.95, 1.012, .310), (1.8, 1.052, .375), (1.5, 1.078, .440), (1.2, 1.058, .452), (.9, 1.02, .452), (.5, .995, .452), (.1, .99, .452), (-.3, 1.0, .460), (-.6, 1.025, .472), (-.9, 1.07, .488), (-1.2, 1.112, .505),
		(-1.5, 1.118, .517), (-1.75, 1.112, .522), (-2.0, 1.075, .520), (-2.24, 1.008, .510)],
	[(1.93, 1.018, .222), (1.8, 1.050, .255), (1.5, 1.074, .290), (1.2, 1.06, .295), (.9, 1.035, .295), (.5, 1.015, .295), (.1, 1.01, .295), (-.3, 1.015, .297), (-.6, 1.04, .303), (-.9, 1.075, .315), (-1.2, 1.106, .332),
		(-1.5, 1.113, .350), (-1.75, 1.108, .365), (-2.0, 1.075, .380), (-2.235, 1.015, .392)],
	[(1.90, 1.010, .165), (1.5, 1.045, .165), (.9, 1.035, .165), (.5, 1.03, .165), (.0, 1.025, .165), (-.6, 1.045, .170), (-.9, 1.065, .178), (-1.2, 1.085, .190), (-1.5, 1.09, .212), (-1.75, 1.08, .238), (-2.0, 1.05, .270), (-2.23, .995, .300)],
]
MID = [(2.30, .633), (2.0, .698), (1.5, .764), (1.0, .802), (.6, .823), (.44, .830), (.38, .847), (.30, .890), (.10, 1.008), (-.05, 1.084), (-.20, 1.147), (-.35, 1.188), (-.5, 1.206), (-.75, 1.206), (-1.0, 1.176), (-1.2, 1.126),
	(-1.45, 1.044), (-1.7, .960), (-1.85, .925), (-2.0, .912), (-2.2, .918), (-2.31, .934)]
# rows: the middle's z; the greenhouse's rows bend back at the sides (BOW), the tail window's forward
ROWS = [2.30, 2.18, 2.0, 1.78, 1.5, 1.2, .9, .68, .54, .45, .39, .32, .20, .04, -.12, -.26, -.42, -.62, -.84, -1.04, -1.22, -1.42, -1.60, -1.74, -1.88, -2.02, -2.16, -2.26, -2.315]
BOW = [(2.3, 0), (1.1, 0), (.68, .55), (.42, 1), (.0, 1), (-.45, .5), (-.75, 0), (-1.1, -.4), (-1.6, -1), (-1.85, -.8), (-2.1, 0), (-2.4, 0)]
SIDE = [0, .014, .055, .098, .140, .180, .20, .20, .20, .20, .20, .20, .20, .20, .20]
# the nose's lower edge (x, z) of every line, the tail's (x, y, z)
CHIN = [(0, 2.455), (.20, 2.450), (.40, 2.430), (.52, 2.405), (.605, 2.378), (.675, 2.348), (.735, 2.318), (.795, 2.280), (.852, 2.236), (.905, 2.188), (.952, 2.130), (.986, 2.070), (1.006, 2.030), (1.014, 2.005), (1.0, 1.985)]
HEM = [(0, .365, -2.350), (.19, .365, -2.350), (.38, .365, -2.348), (.50, .365, -2.345), (.575, .365, -2.342), (.65, .365, -2.338), (.72, .364, -2.334), (.785, .362, -2.328), (.845, .360, -2.322), (.90, .357, -2.314), (.952, .353, -2.303),
	(.985, .348, -2.290), (1.002, .342, -2.278), (1.006, .335, -2.266), (.988, .325, -2.255)]


def _line(j):
	"""x(z), y(z) of a line."""
	from scipy.interpolate import PchipInterpolator, CubicSpline
	if j > 2:
		q = np.array(LINES[j])[::-1]
		return PchipInterpolator(q[:, 0], q[:, 1], extrapolate=True), PchipInterpolator(q[:, 0], q[:, 2], extrapolate=True), q[-1, 0], q[0, 0]
	q = np.array(MID)[::-1]
	y0 = PchipInterpolator(q[:, 0], q[:, 1], extrapolate=True)
	k = j / 2
	x = [0, .19, .37][j]
	def y(z):
		z = np.asarray(z, float)
		s = np.interp(-z, [-2.3, -.75, -.42, 0, .45, .75, 1.1, 1.6, 1.9, 2.2], [0, .2, 1, 1, .5, 0, -.3, -1, -.6, 0]) * [0, .014, .055][j]
		d = np.interp(-z, [-2.3, -.5, .0, .45, 1.0, 1.7, 2.3], [.011, .012, .015, .022, .024, .020, .008]) * k * k
		return y0(z + s) - d
	return (lambda z: np.full(np.shape(z), x)), y, 2.30, -2.31


def net():
	L = [_line(j) for j in range(15)]
	rows = []
	for z0 in ROWS:
		b = np.interp(-z0, [-q[0] for q in BOW], [q[1] for q in BOW])
		r = []
		for j, (fx, fy, za, ze) in enumerate(L):
			z = z0 - b * SIDE[j]
			if z0 > 1.5:
				z = 1.5 + (z0 - 1.5) * (za - 1.5) / .80
			elif z0 < -1.6:
				t = (z0 + 1.6) / (-2.315 + 1.6)
				z = z * (1 - t) + ze * t
			r.append((float(fx(z)), float(fy(z)), z))
		rows.append(r)
	F, E = rows[0], rows[-1]
	nose = []
	for e, dz in ((0, 0), (.14, .012), (.36, .012), (.62, .002), (.84, -.022), (.955, -.068)): # from the chin up the face
		r = []
		for j in range(15):
			xb, zb = CHIN[j]
			xf, yf, zf = F[j]
			k = (zb - zf) / .155
			r.append((xb + (xf - xb) * e ** 1.5, .165 + (yf - .165) * e, zb + dz * k))
		nose.append(r)
	tail = []
	for e, dz in ((.0, -.036), (.018, -.046), (.060, -.036), (.13, -.016), (.32, -.004), (.60, -.012), (.85, -.014), (1.0, 0)): # over the lip and down
		r = []
		for j in range(15):
			xh, yh, zh = HEM[j]
			xe, ye, ze = E[j]
			w = np.interp(j, [0, 9, 14], [1, 1, .35])
			t = min(1, e * 1.3)
			r.append((xe + (xh - xe) * t, ye + (yh - ye) * e + (.004 if e == 0 else 0) * w, ze + (zh - ze) * min(1, e * 2.2 + .0) + dz * w))
		tail.append(r)
	rows = nose + rows + tail
	return np.array([r[::-1] + [(-x, y, z) for x, y, z in r[1:]] for r in rows])


def skin():
	from thunder_kit import fair_net
	return Skin(fair_net(net()), 0)


# =============================================================================
# the curves that cut it (side views as (z, y), views from above as (x, z), from the front as (x, y))
# =============================================================================

FRONT = (1.537, .38)
REAR = (-1.448, .42)
WHEELS = [((.886, .38, 1.537), .38, .32, True), ((-.886, .38, 1.537), .38, .32, True), ((.886, .42, -1.448), .42, .46, False), ((-.886, .42, -1.448), .42, .46, False)]


def closed_side(s, sx, pts, r=.03, h=.02):
	"""A rounded polygon seen from the side, on the skin."""
	return s.side(densify(round_poly(pts, r, 6), h), sx)


def closed_top(s, pts, r=.03, h=.02, sx=1):
	return s.top(densify(round_poly(np.array(pts, float) * [sx, 1], r, 6), h))


def closed_front(s, pts, r=.02, sx=1, back=False, h=.015):
	return s.front(densify(round_poly(np.array(pts, float) * [sx, 1], r, 6), h), back=back)


def mirrored(pts):
	"""A symmetric polygon of its left half (from the middle to the middle)."""
	pts = list(pts)
	return pts + [(-x, z) for x, z in pts[::-1] if abs(x) > 1e-9]


def arch(s, sx, c, r, ry, low):
	"""A wheel's opening, open at the sill."""
	p = arc(c, r, -40, 220, 90, ry)
	p = p[p[:, 1] > low]
	uv = s.side(p, sx)
	v = -.06 if sx > 0 else s.V + .06
	return uv, [(uv[-1, 0], v), (uv[0, 0], v)]


def arch_f(s, sx, grow=0.0):
	return arch(s, sx, FRONT, .432 + grow, .418 + grow, .19)


def arch_r(s, sx, grow=0.0):
	return arch(s, sx, REAR, .466 + grow, .448 + grow, .23)


# the windows, each edge a curve (thunder_kit.shape rounds the corners)
WINDSCREEN = [[(0, .372), (.15, .361), (.30, .332), (.48, .236), (.576, .112)], [(.576, .112), (.550, .0), (.515, -.150), (.464, -.275)], [(.464, -.275), (.25, -.301), (0, -.308)]]
DOORGLASS = [[(-.015, .866), (-.20, .968), (-.36, 1.046), (-.50, 1.081), (-.755, 1.087)], [(-.755, 1.087), (-.785, 1.0), (-.815, .896)], [(-.815, .896), (-.40, .889), (-.015, .866)]]
QUARTER = [[(-.876, .901), (-.845, 1.0), (-.818, 1.082)], [(-.818, 1.082), (-.98, 1.052), (-1.18, .986), (-1.39, .917)], [(-1.39, .917), (-1.12, .904), (-.876, .901)]]
REARGLASS = [[(0, -1.035), (.20, -1.042), (.385, -1.07)], [(.385, -1.07), (.392, -1.28), (.412, -1.48)], [(.412, -1.48), (.25, -1.60), (0, -1.648)]]
GRILLE_F = [(.545, .222), (.585, .300), (.52, .432), (-.52, .432), (-.585, .300), (-.545, .222)]
CORNER = [(.675, .222), (.925, .222), (.955, .33), (.905, .425), (.735, .385)]
LAMP = [(.545, .515), (.70, .487), (.925, .455), (.957, .505), (.905, .560), (.78, .583), (.60, .568)]
GILL = [(1.065, .355), (.985, .640), (.80, .610), (.865, .325)]
TAILLAMP = [(.44, .815), (.88, .795), (.975, .745), (.950, .672), (.80, .690), (.47, .738)]
TAILMESH = [(.375, .545), (.415, .665), (-.415, .665), (-.375, .545)]
PIPES = [(.425, .368), (.385, .482), (-.385, .482), (-.425, .368)]
BUMPER = [(.625, .420), (.885, .408), (.930, .575), (.665, .590)]
SLOT = [(-2.005, .415), (-2.135, .43), (-2.165, .63), (-2.085, .655), (-2.02, .57)]
DOOR = [[(.120, .205), (.168, .50), (.150, .73), (.075, .832)], [(.075, .832), (-.02, .893), (-.20, .994), (-.36, 1.071), (-.50, 1.104), (-.775, 1.110)], [(-.775, 1.110), (-.852, .885), (-.905, .640), (-.890, .40), (-.850, .205)],
	[(-.850, .205), (.120, .205)]]


class Cuts:
	"""Every opening and gap of the Thunder's skin, once."""

	def __init__(self, s):
		self.s = s
		self.arch_f = both(lambda x: arch_f(s, x))
		self.arch_r = both(lambda x: arch_r(s, x))
		from thunder_kit import shape, mirrored_loop
		self.screen = s.top(shape(mirrored_loop(WINDSCREEN), .050))
		self.door = both(lambda x: s.side(shape(DOORGLASS, .020), x))
		self.quarter = both(lambda x: s.side(shape(QUARTER, .014), x))
		self.rear = s.top(shape(mirrored_loop(REARGLASS), .055))
		self.grille = closed_front(s, GRILLE_F, [.03, .02, .03, .03, .02, .03])
		self.corner = both(lambda x: closed_front(s, CORNER, .022, x))
		self.lamp = both(lambda x: closed_front(s, LAMP, [.018, .04, .012, .02, .03, .03, .02], x))
		self.gill = both(lambda x: closed_side(s, x, GILL, .028))
		self.taillamp = both(lambda x: closed_front(s, TAILLAMP, [.012, .03, .03, .02, .03, .012], x, True))
		self.tailmesh = closed_front(s, TAILMESH, .018, 1, True)
		self.pipes = closed_front(s, PIPES, .03, 1, True)
		self.bumper = both(lambda x: closed_front(s, BUMPER, .022, x, True))
		self.slot = both(lambda x: closed_side(s, x, SLOT, .02))
		self.vent = both(lambda x: closed_top(s, [(.135, 1.72), (.395, 1.66), (.375, 1.17), (.165, 1.23)], .022, .02, x))
		self.vent2 = both(lambda x: closed_top(s, [(.18, .90), (.40, .87), (.39, .69), (.19, .71)], .02, .02, x))
		self.fender = both(lambda x: closed_top(s, [(.785, 1.71), (.945, 1.69), (.955, 1.37), (.785, 1.37)], .022, .02, x))
		self.doorgap = both(lambda x: s.side(shape(DOOR, .035), x))
		bonnet = [(0, 2.13), (.35, 2.115), (.525, 2.03), (.535, 1.5), (.535, .9), (.545, .52), (.44, .455), (.25, .49), (0, .505)]
		self.bonnet = closed_top(s, mirrored(bonnet), [0, .1, .06, 0, 0, .05, .05, 0, 0, 0, .05, .05, 0, 0, .06, .1])
		boot = [(0, -1.735), (.33, -1.705), (.505, -1.63), (.545, -1.80), (.56, -2.225), (0, -2.235)]
		self.boot = closed_top(s, mirrored(boot), [0, .1, .05, 0, .04, 0, .04, 0, .05, .1])
		self.filler = closed_side(s, 1, [(-1.13 + .062 * math.cos(a), .795 + .052 * math.sin(a)) for a in np.arange(20) / 20 * 2 * math.pi], 0)
		self.gaps = [(self.bonnet, .0035, True), (self.boot, .0035, True), (self.filler, .003, True)] + [(q, .0035, True) for q in self.doorgap]
		# the front and the rear bumpers' joints with the fenders
		for x in (1, -1):
			self.gaps.append((s.side(densify(np.array([(2.135, .585), (2.03, .56), (1.945, .50)]), .02, False), x), .003, False))
			self.gaps.append((s.side(densify(np.array([(-1.895, .50), (-1.99, .69), (-2.25, .70)]), .02, False), x), .003, False))

	def windows(self):
		return [self.screen] + self.door + self.quarter + [self.rear]

	def holes(self):
		return self.arch_f + self.arch_r + self.windows() + [self.grille, self.tailmesh, self.pipes] + self.corner + self.lamp + self.gill + self.taillamp + self.slot + self.bumper + self.vent + self.vent2 + self.fender

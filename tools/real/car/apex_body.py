"""apex_body.py: the Apex's two skins and the curves that cut them: the tub (nose, survival cell, cockpit's rim) and the
cover (airbox, engine cover, undercut side pods in one piece)."""
import math
import numpy as np
from lib import *
from surf import trim
from racer_body import densify
from aero import skin

FRONT = (1.45, 0.34)
REAR = (-1.42, 0.35)

# The tub: (z, bottom, top's edge, crown, half width of the bottom, of the widest place, its height, half width of the top)
TUB = [
	(2.560, .205, .213, .001, .008, .013, .209, .008),
	(2.550, .188, .228, .003, .046, .064, .209, .046),
	(2.515, .177, .241, .006, .072, .094, .210, .072),
	(2.42, .172, .260, .010, .084, .110, .216, .086),
	(2.25, .177, .300, .013, .089, .119, .236, .092),
	(2.00, .191, .359, .015, .096, .131, .272, .101),
	(1.72, .211, .424, .016, .106, .148, .318, .115),
	(1.45, .229, .492, .016, .122, .172, .365, .135),
	(1.18, .240, .556, .015, .142, .200, .405, .162),
	(.90, .222, .612, .014, .166, .235, .425, .196),
	(.62, .176, .655, .011, .194, .273, .440, .232),
	(.34, .138, .690, .006, .216, .303, .455, .258),
	(.06, .124, .722, .002, .230, .322, .470, .272),
	(-.22, .122, .752, .0, .236, .330, .485, .272),
	(-.48, .122, .776, .0, .236, .326, .495, .256),
	(-.72, .122, .784, .0, .228, .304, .500, .228),
	(-.90, .124, .740, .0, .200, .250, .480, .180),
]


def _tub_half(z, yb, yt, crown, wb, wm, ym, wt):
	k = wm - wt
	return [(0, yb), (.55 * wb, yb), (.92 * wb, yb + .003), (wb + .45 * (wm - wb), yb + (ym - yb) * .16), (wb + .86 * (wm - wb), yb + (ym - yb) * .52), (wm, ym),
		(wm - .16 * k, ym + (yt - ym) * .48), (wm - .48 * k, ym + (yt - ym) * .80), (wm - .86 * k, yt - (yt - ym) * .055), (wt * .84, yt + crown * .30), (wt * .45, yt + crown * .84), (0, yt + crown)]


def tub_net():
	rows = []
	for q in TUB:
		h = _tub_half(*q)
		row = [(x, y, q[0]) for x, y in h]                  # the left half from the bottom to the top
		rows.append(row + [(-x, y, z) for x, y, z in row[-2::-1]])
	return np.array(rows)


# The cover's left half from the middle to the floor: 0 the spine, 1-4 the airbox's side, 5 the valley, 6-7 the pod's top, 8 its shoulder,
# 9 its widest place, 10-11 the undercut, 12 the foot. Ahead of the airbox's mouth its middle is cut away.
_MID = [(0, 1.118), (.066, 1.110), (.112, 1.074), (.128, .992), (.200, .828)]
COVER = [
	(.62, _MID + [(.262, .640), (.40, .654), (.56, .646), (.668, .612), (.712, .548), (.640, .470), (.47, .440), (.27, .432)]),
	(.50, _MID + [(.268, .650), (.405, .657), (.57, .648), (.680, .612), (.725, .540), (.655, .440), (.48, .385), (.30, .352)]),
	(.30, _MID + [(.278, .660), (.415, .658), (.582, .644), (.690, .605), (.733, .522), (.664, .400), (.52, .290), (.43, .200)]),
	(.05, _MID + [(.286, .668), (.42, .652), (.585, .629), (.688, .588), (.729, .500), (.668, .372), (.562, .232), (.518, .118)]),
	(-.22, _MID + [(.288, .666), (.415, .636), (.572, .600), (.672, .556), (.713, .466), (.662, .345), (.584, .216), (.548, .115)]),
	(-.50, _MID + [(.276, .646), (.395, .600), (.545, .550), (.642, .503), (.684, .418), (.648, .315), (.594, .203), (.562, .114)]),
	(-.668, _MID + [(.318, .640), (.400, .572), (.517, .512), (.612, .465), (.654, .385), (.630, .293), (.586, .194), (.556, .114)]),
	(-.86, [(0, 1.106), (.062, 1.096), (.102, 1.052), (.121, .960), (.192, .778), (.292, .590), (.366, .526), (.467, .462), (.556, .415), (.598, .345), (.588, .268), (.557, .184), (.530, .115)]),
	(-1.06, [(0, 1.058), (.050, 1.043), (.083, .990), (.105, .888), (.158, .712), (.232, .530), (.306, .474), (.405, .412), (.480, .366), (.520, .305), (.520, .242), (.498, .174), (.474, .116)]),
	(-1.34, [(0, .945), (.034, .926), (.058, .872), (.084, .778), (.120, .645), (.168, .482), (.236, .426), (.319, .361), (.380, .317), (.417, .267), (.424, .219), (.410, .168), (.392, .119)]),
	(-1.64, [(0, .815), (.024, .798), (.044, .752), (.070, .682), (.104, .580), (.140, .456), (.190, .401), (.246, .338), (.288, .295), (.314, .254), (.323, .216), (.318, .176), (.308, .138)]),
	(-1.90, [(0, .702), (.026, .689), (.047, .655), (.071, .604), (.098, .533), (.120, .450), (.155, .407), (.194, .354), (.222, .317), (.240, .284), (.248, .254), (.248, .224), (.242, .198)]),
	(-2.12, [(0, .628), (.030, .619), (.053, .594), (.074, .557), (.092, .508), (.106, .450), (.128, .420), (.152, .381), (.170, .352), (.182, .326), (.188, .300), (.190, .276), (.186, .254)]),
]


def cover_net():
	rows = []
	for z, h in COVER:
		half = [(x, y, z) for x, y in h]
		rows.append(half[::-1] + [(-x, y, w) for x, y, w in half[1:]])
	return np.array(rows)


def tub():
	return skin(tub_net(), .0015)


def cover():
	return skin(cover_net(), .002)


def u_at(s, stations, z):
	return np.interp(-np.asarray(z, float), -np.array([q[0] for q in stations]), s.u)


def v_at(s, col, sx, mid):
	"""v of a column number (of the left half, counted from the middle), on the left (1) or the right."""
	return np.interp(mid - col if sx > 0 else mid + col, np.arange(len(s.v)), s.v)


def cv(s, z, col, sx=1):
	"""uv on the cover: z along the car, col from the middle (0) to the floor (12)."""
	return np.array([u_at(s, COVER, z), v_at(s, col, sx, 12)])


def cockpit(s, g=0.0):
	h = [(0, .425 + g), (.10, .412 + g), (.175 + g * .7, .345 + g * .7), (.222 + g, .20), (.238 + g, .0), (.240 + g, -.20), (.226 + g, -.40), (.195 + g, -.545), (.13, -.615 - g), (0, -.63 - g)]
	h = np.array(h)
	return s.top(spline(np.concatenate([h, h[-2:0:-1] * [-1, 1]]), 150, closed=True)[:-1])


def middle_cut(s, g=0.0):
	"""What the cover leaves open ahead of the airbox: the mouth's edge across the hump, then forward beside the cockpit."""
	z0 = -.668 - g
	fwd = [(z, np.interp(z, [-.668, -.60, -.45, .10, .62], [4.15, 4.75, 5.0, 5.0, 5.0])) for z in np.linspace(z0, .60, 26)]
	L = [cv(s, z, c, 1) for z, c in fwd[::-1]]
	M = [cv(s, z0, c, 1) for c in np.linspace(4.0, .2, 14)] + [cv(s, z0, c, -1) for c in np.linspace(0, 4.0, 15)]
	R = [cv(s, z, c, -1) for z, c in fwd]
	c = np.array(L + M + R)
	return c, [(-.08, c[-1, 1]), (-.08, c[0, 1])]


def patch(s, sx, x0, x1, z0, z1, r=.02, shear=0.0):
	"""A rounded rectangle seen from above (x0..x1, z0..z1); shear leans its ends."""
	xm = (x0 + x1) / 2
	p = [(x1, z1 - shear * (x1 - xm)), (x0, z1 - shear * (x0 - xm)), (x0, z0 - shear * (x0 - xm)), (x1, z0 - shear * (x1 - xm))]
	q = np.array(round_poly(p, r, 5))
	q[:, 0] *= sx
	return s.top(densify(q))


GILLS = (.40, .585, -.60, -.16, .35) # the cooling louvres on the pods' tops: x0, x1, z0, z1, shear


class Cuts:
	def __init__(self, t, c):
		self.cockpit = cockpit(t)
		self.middle = middle_cut(c)
		self.gills = [patch(c, sx, *GILLS[:4], .022, GILLS[4]) for sx in (1, -1)]
		line = lambda s, pts, sx: np.array([cv(s, z, q, sx) for z, q in pts])
		# the tub: the nose's joint, a hatch; the cover: the airbox against the engine cover, the pods' split line
		ring = lambda z: np.stack([np.full(120, u_at(t, TUB, z)), np.linspace(-.03, t.V + .03, 120)], 1)
		self.tub_gaps = [(ring(1.60), .003, False)]
		self.hatch = t.top(densify(np.array(round_poly([(.10, 1.36), (-.10, 1.36), (-.125, 1.02), (.125, 1.02)], .025, 5))))
		self.tub_gaps.append((self.hatch, .0025, True))
		self.cover_gaps = []
		for sx in (1, -1):
			self.cover_gaps.append((line(c, [(z, 7.62 - .5 * max(0, -z - .5)) for z in np.linspace(.70, -2.2, 60)], sx), .003, False))
		self.cover_gaps.append((np.stack([np.full(160, u_at(c, COVER, -.985)), np.linspace(v_at(c, 7.4, 1, 12), v_at(c, 7.4, -1, 12), 160)], 1), .003, False))


SK = dict(tol=.0008, hmin=.014, hmax=.085, edge_tol=.0004, edge_hmax=.05)


def tub_panels(t, k, **kw):
	return trim(t, holes=[k.cockpit], gaps=k.tub_gaps, kind=PAINT, name="body.tub", **{**SK, "hmin": .010, "hmax": .07, **kw})


def cover_panels(c, k, **kw):
	return trim(c, holes=[k.middle] + k.gills, gaps=k.cover_gaps, kind=PAINT, name="body.cover", **{**SK, **kw})

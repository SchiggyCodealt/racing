"""dune_body.py: the Dune's shape: a sand buggy whose bent-tube frame is the car. The frame's tubes (left half; mirrored or
right across), and the thin painted panels hung between them: nose, flanks, roof, tail lid."""
import math
import numpy as np
from lib import *
from surf import Skin, trim
from racer_body import both, densify

R1, R2, R3 = .0225, .0175, .013 # main tubes, braces, light bars
M = lambda p: [(-x, y, z) for x, y, z in p][::-1]


def across(p):
	"""A path from the left over the middle to the right."""
	return list(p) + M(p)


# where tubes meet
NOSE_T, NOSE_B = (.165, .640, 1.70), (.165, .400, 1.70)
A_FOOT, A_TOP = (.452, .905, .600), (.398, 1.530, .045)
B_LOW, B_WAIST, B_TOP = (.475, .330, -.660), (.545, .930, -.665), (.405, 1.590, -.705)
TAIL_T, TAIL_B = (.300, .800, -1.930), (.290, .400, -1.880)
TOWER = (.345, .890, 1.080)   # the front dampers' upper ends
WAIST = [A_FOOT, (.512, .900, .26), (.545, .900, -.20), B_WAIST]

SIDES = [ # (path, radius, bend) on both sides
	([NOSE_T, (.252, .695, 1.50), (.318, .770, 1.20), (.386, .838, .90), A_FOOT], R1, .2),
	([NOSE_B, (.250, .350, 1.50), (.372, .330, .90), (.462, .330, .50), (.480, .330, -.35), B_LOW], R1, .2),
	(WAIST, R1, .2),
	([A_FOOT, (.420, 1.455, .135), (.392, 1.552, .010), B_TOP], R1, .14),               # the pillar and the roof rail
	([B_WAIST, (.440, .905, -1.06), (.335, .860, -1.55), TAIL_T], R1, .2),
	([B_LOW, (.345, .355, -1.16), TAIL_B], R1, .2),
	([(.415, 1.560, -.712), (.345, 1.010, -1.52), TAIL_T], R2, .25),                      # the long stay from the roof to the tail
	([TAIL_B, TAIL_T], R2, .02),
	([(.462, .330, .500), (.476, .900, .465)], R2, .02),
	([(.318, .770, 1.20), TOWER, (.386, .838, .90)], R2, .05),
	([(.450, .340, -.30), (.512, .890, -.20)], R2, .02),
	([(.250, .350, 1.50), (.318, .770, 1.20)], R2, .02),
	([(.345, .355, -1.16), (.440, .905, -1.06)], R2, .02),
	([NOSE_T, NOSE_B], R2, .02),
]
OVER = [ # right across the car
	(across([B_LOW, B_WAIST, (.500, 1.420, -.690), (.405, 1.590, -.705)]), R1, .13),      # the main hoop
	(across([A_TOP]), R1, .02),
	(across([(.452, .905, .600)]), R1, .02),
	(across([TOWER]), R2, .02),
	(across([NOSE_T]), R2, .02),
	(across([NOSE_B]), R2, .02),
	(across([TAIL_T]), R1, .02),
	(across([TAIL_B]), R2, .02),
	(across([(.545, .930, -.665)]), R2, .02), # the belts' bar
	([(.488, 1.44, -.692), (-.545, .930, -.668)], R2, .02), ([(-.488, 1.44, -.692), (.545, .930, -.668)], R2, .02), # the cross behind the seat
	([(.400, 1.586, -.68), (0, 1.532, .045)], R3, .02), ([(-.400, 1.586, -.68), (0, 1.532, .045)], R3, .02),
	(across([(.180, .395, 1.72), (.205, .385, 1.96), (.215, .640, 2.035)]), R1, .08),      # the nudge bar
	([(.213, .60, 2.02), (.168, .632, 1.72)], R2, .02), ([(-.213, .60, 2.02), (-.168, .632, 1.72)], R2, .02),
	(across([(.298, .56, -1.90), (.250, .56, -2.005)]), R2, .07),                          # the bumper behind
]


def round_path(q, bend):
	"""A path with its corners rounded (as cabin.cage)."""
	q = [np.array(p, float) for p in q]
	o = [q[0]]
	for a, b, c in zip(q[:-2], q[1:-1], q[2:]):
		u, v = norm(a - b), norm(c - b)
		sharp = math.acos(np.clip(-u @ v, -1, 1))
		k = min(bend, .45 * np.linalg.norm(a - b), .45 * np.linalg.norm(c - b))
		n = 2 + int(math.ceil(sharp / .22))
		o += [b + u * k * (1 - t) ** 2 + v * k * t * t for t in np.linspace(0, 1, n)]
	o.append(q[-1])
	return np.array(o)


# ---- the nose: a cowl between the upper and the lower rails: (z, half width, top, foot)
NOSE = [(1.765, .060, .560, .470), (1.755, .110, .600, .435), (1.72, .145, .632, .410), (1.64, .178, .662, .392), (1.50, .222, .706, .374), (1.32, .264, .756, .364), (1.10, .312, .812, .357), (.88, .360, .866, .352), (.68, .404, .910, .350), (.50, .436, .945, .350), (.40, .450, .958, .350)]


def nose():
	rows = []
	for z, w, t, b in NOSE:
		h = t - b
		half = [(0, t), (.30 * w, t - .004 * h / .3), (.58 * w, t - .020 * h / .3), (.80 * w, t - .052 * h / .3), (.93 * w, t - .100 * h / .3), (w, t - .52 * h), (w * .99, b + .18 * h), (w * .955, b)]
		zz = z
		rows.append([(x, y, zz) for x, y in half][::-1] + [(-x, y, zz) for x, y in half[1:]])
	return Skin(np.array(rows), fair=.002)


# ---- the flanks: from the lower rail to the waist: (z, x and y of its foot, of its top)
FLANK = [(.475, .458, .352, .468, .884), (.26, .478, .352, .498, .882), (.0, .490, .352, .526, .880), (-.26, .492, .352, .535, .884), (-.46, .488, .352, .535, .894), (-.635, .484, .352, .533, .908)]


def flank(sx):
	rows = []
	for z, x0, y0, x1, y1 in FLANK:
		bow = .020 * math.sin(math.pi * (z + .66) / 1.16) + .008
		half = [(x0 + (x1 - x0) * t + bow * math.sin(math.pi * t), y0 + (y1 - y0) * t, z) for t in np.linspace(0, 1, 7)]
		rows.append(half if sx > 0 else [(-x, y, w) for x, y, w in half[::-1]])
	return Skin(np.array(rows), fair=.001)


def roof():
	rows = []
	for z, w, y in ((.045, .372, 1.556), (-.12, .368, 1.584), (-.32, .372, 1.602), (-.52, .378, 1.610), (-.70, .384, 1.612)):
		rows.append([(w * t, y + .018 * (1 - t * t), z) for t in np.linspace(1, -1, 9)])
	return Skin(np.array(rows), fair=.001)


def lid():
	"""The tail's lid: over the engine's back, turned up at its end."""
	rows = []
	for z, w, y in ((-1.60, .262, 1.020), (-1.68, .264, 1.008), (-1.78, .262, .976), (-1.88, .256, .944), (-1.965, .250, .938), (-2.015, .246, .952)):
		rows.append([(w * t, y - .060 * max(0, abs(t) - .55) ** 1.5 / .30, z) for t in np.linspace(1, -1, 11)])
	return Skin(np.array(rows), fair=.001)


def loop(s, m0, m1, r=.03):
	"""A whole panel's outline: the skin's own, with its corners rounded (m0, m1: how far its ends stay from the skin's)."""
	p = round_poly([(m0, m1), (s.U - m0, m1), (s.U - m0, s.V - m1), (m0, s.V - m1)], r, 6)
	return densify(np.array(p), .03)

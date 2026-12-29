"""driver.py: the driver: a race suit with folds, gloves round the wheel, boots, a full-face helmet with its visor, the
neck restraint, a six-point harness. Bones: torso, head, upper arm and forearm (with the hand) each side; the legs sit still."""
import math
import numpy as np
from lib import *
import atlas
import surf
from pieces import *

# the driver's clothes (rg["look"] of a car changes any of them); the helmet's colours are the car's atlas' (atlas.py)
LOOK = {"suit": 0xdadbdf, "suit2": 0xb71c2b, "trim": 0x1b1c20, "boots": 0xb71c2b, "gloves": 0xc01f33, "palms": 0x17181b, "belts": 0xc4161f, "sunstrip": 0xd7263d,
	"helmet_dark": 0x17181b}
# where the knees and the ankles are, from the hip (the left ones): rg["knee"], rg["ankle"]
KNEE, ANKLE = (.150, .195, .455), (.110, -.010, .940)


def look(rg):
	return {**LOOK, **rg.get("look", {})}


def _noise(p, k, seed=0):
	"""Cheap smooth 3D noise in about -1..1."""
	r = np.random.RandomState(seed)
	o = 0
	for i in range(5):
		d = norm(r.normal(size=3))
		o = o + np.sin(p @ d * k * (1 + .35 * i) + r.uniform(0, 6.28) + 1.3 * np.sin(p @ norm(r.normal(size=3)) * k * .6 + r.uniform(0, 6.28)))
	return o / 3.0


def _folds(p, axis, k, amp, seed=0, sharp=3.0):
	"""Creases lying across `axis` (they pull the cloth in between soft rolls)."""
	s = p @ norm(np.asarray(axis, float))
	w = _noise(p, 14, seed) * 1.5 + _noise(p, 34, seed + 7) * .5
	c = .5 + .5 * np.cos(s * k + w)
	return 1.7 * amp * (c ** sharp - .4)


def driver(m, rg):
	hip, u, f = rg["hip"], rg["u"], rg["f"]
	SUIT, SUIT2, TRIM_ = (look(rg)[k] for k in ("suit", "suit2", "trim"))
	X = np.array([1.0, 0, 0])
	at = lambda a, b=0.0, x=0.0: hip + u * a + f * b + X * x
	# ---- torso
	def body(q):
		d = sd_ellipsoid(q, at(.02, .0), (.165, .125, .125))
		d = smin(d, sd_capsule(q, at(.08, .012, .055), at(.08, .012, -.055), .110), .05)
		d = smin(d, sd_capsule(q, at(.21, .012, .062), at(.21, .012, -.062), .110), .06)
		d = smin(d, sd_capsule(q, at(.35, .012, .085), at(.35, .012, -.085), .112), .06)
		d = smin(d, sd_capsule(q, at(.455, -.012, .150), at(.455, -.012, -.150), .070), .06)
		d = smin(d, sd_capsule(q, at(.47, -.02), at(.56, -.012), .062, .058), .035)
		return d
	B = np.stack([X, u, f], 1)
	def suit(q):
		l = (q - hip) @ B
		belly = np.clip(1 - np.abs(l[:, 1] - .14) / .16, 0, 1)
		arm = np.clip(1 - np.linalg.norm(np.stack([np.abs(l[:, 0]) - .16, l[:, 1] - .38], 1), axis=1) / .13, 0, 1)
		d = body(q)
		d = d + _folds(q, u, 95, .0052, 3) * (.35 + .65 * belly)
		d = d + _folds(q, norm(X * np.sign(l[:, :1]).mean() + u), 80, .0045, 5) * arm
		return d
	t = mesh_sdf(suit, hip + [-.30, -.18, -.45], hip + [.30, .62, .25], .0095, 2300, kind=FABRIC, col=SUIT, name="driver.torso", bone=TORSO)
	l = lambda P: (P - hip) @ B
	edge = lambda q: np.abs(q[:, 0]) - (.135 + .02 * np.cos(q[:, 1] * 9))
	m.add(colour(t, [
		(lambda P: np.minimum(edge(l(P)) + .005, .415 - l(P)[:, 1]), TRIM_),
		(lambda P: np.minimum(edge(l(P)), .410 - l(P)[:, 1]), SUIT2),
		band(lambda P: l(P)[:, 0], 0, .0035, 0x55585e, lambda P: l(P)[:, 2]),
		(lambda P: l(P)[:, 1] - .522, TRIM_), (lambda P: l(P)[:, 1] - .528, SUIT2)]))
	# ---- legs (they don't move)
	for sx in (1, -1):
		h = hip + X * sx * .095 + [0, .0, .03]
		knee = hip + np.array(rg.get("knee", KNEE)) * [sx, 1, 1]
		ankle = hip + np.array(rg.get("ankle", ANKLE)) * [sx, 1, 1]
		ax1, ax2 = norm(knee - h), norm(ankle - knee)
		def leg(q):
			d = sd_capsule(q, h, knee, .088, .062)
			d = smin(d, sd_capsule(q, knee, ankle, .062, .044), .03)
			d = smin(d, sd_ellipsoid(q, knee + [0, .012, .0], (.062, .058, .066)), .03)
			nk = np.exp(-(np.linalg.norm(q - knee, axis=1) / .13) ** 2)
			nh = np.exp(-(np.linalg.norm(q - h, axis=1) / .16) ** 2)
			return d + _folds(q, ax1, 85, .0048, 11 + sx) * (.4 + .6 * nh) + _folds(q, ax2, 100, .0052, 17 + sx) * (.3 + .7 * nk)
		p = mesh_sdf(leg, np.minimum(np.minimum(h, knee), ankle) - .12, np.maximum(np.maximum(h, knee), ankle) + .12, .012, 850, kind=FABRIC, col=SUIT, name="driver.leg")
		k = lambda P, sx=sx: (P[:, 0] - hip[0]) * sx - (.172 - .05 * (P[:, 2] - hip[2] - .42))
		m.add(colour(p, [(lambda P: k(P) + .006, TRIM_), (k, SUIT2)]))
		def boot(q):
			a = ankle + [0, -.01, .02]
			d = sd_capsule(q, a + [0, .06, -.03], a, .046, .042)
			d = smin(d, sd_capsule(q, a + [0, -.03, .015], a + [0, .045, .175], .040, .033), .03)
			sole = (q - (a + [0, -.072, .0])) @ norm(np.array([0, 1.0, -.42]))
			return np.maximum(d, -sole)
		b = mesh_sdf(boot, ankle - [.09, .14, .10], ankle + [.09, .15, .28], .010, 440, kind=SATIN, col=look(rg)["boots"], name="driver.boot")
		m.add(colour(b, [(lambda P, a=ankle: .014 - (P - (a + [0, -.082, .0])) @ norm(np.array([0, 1.0, -.42])), 0x111113), (lambda P, a=ankle: P[:, 1] - a[1] - .055, 0x111113),
			(lambda P, a=ankle: .006 - np.abs((P - a) @ norm(np.array([0, -.3, 1.0])) - .085), 0xe8e8e8, [lambda P, a=ankle: (P - a) @ norm(np.array([0, -.3, 1.0])) - .091, lambda P, a=ankle: (P - a) @ norm(np.array([0, -.3, 1.0])) - .079])]))
	# ---- arms
	for i, sx in ((0, 1), (1, -1)):
		S, E, H = rg["shoulders"][i], rg["elbows"][i], rg["hands"][i]
		up, fo = norm(E - S), norm(H - E)
		wrist = H - fo * .080
		bu, bf = (ARM_UL, ARM_FL) if i == 0 else (ARM_UR, ARM_FR)
		def upper(q):
			d = smin(sd_capsule(q, S - up * .01, S + up * .06, .066, .062), sd_capsule(q, S, E, .058, .050), .03)
			d = smin(d, np.linalg.norm(q - E, axis=1) - .050, .02)
			n = np.exp(-(np.linalg.norm(q - E, axis=1) / .10) ** 2) + np.exp(-(np.linalg.norm(q - S, axis=1) / .10) ** 2)
			return d + _folds(q, up, 105, .0050, 23 + sx) * (.4 + .6 * np.clip(n, 0, 1))
		def lower(q):
			d = sd_capsule(q, E, wrist, .049, .0310)
			n = np.exp(-(np.linalg.norm(q - E, axis=1) / .10) ** 2)
			s = (q - E) @ fo
			return d + _folds(q, fo, 120, .0046, 31 + sx) * (.35 + .65 * n) * np.clip((.19 - s) / .05, .15, 1)
		lo, hi = np.minimum(S, E) - .10, np.maximum(S, E) + .10
		p = mesh_sdf(upper, lo, hi, .0075, 1200, kind=FABRIC, col=SUIT, name="driver.upper", bone=bu)
		al = lambda P, S=S, up=up: (P - S) @ up
		m.add(colour(p, [band(al, .100, .031, TRIM_), band(al, .100, .026, SUIT2)]))
		lo, hi = np.minimum(E, wrist) - .08, np.maximum(E, wrist) + .08
		p = mesh_sdf(lower, lo, hi, .0065, 1200, kind=FABRIC, col=SUIT, name="driver.lower", bone=bf)
		def side(P, E=E, fo=fo, sx=sx):
			o = (P - E) - ((P - E) @ fo)[:, None] * fo
			return o[:, 0] * sx - .020
		m.add(colour(p, [(lambda P: side(P) + .005, TRIM_), (side, SUIT2)]))
		m.add(glove(rg, i, sx, E, H, wrist, bf))
	helmet(m, rg)
	hans(m, rg, body, at)
	belts(m, rg, suit, at)


def glove(rg, i, sx, E, H, wrist, bone):
	"""A fist round the wheel's grip: the palm outside, four fingers round the back of it, the thumb on the face."""
	WB = rg["wheel_basis"]
	F = np.stack([WB[:, 0] * sx, WB[:, 1], WB[:, 2]], 1) # out, up the grip, away from the driver
	L = lambda x, y, z: H + F @ np.array([x, y, z])
	fo = norm(H - E)
	seams = []
	fingers = []
	for k in range(4):
		y = .0295 - k * .0205
		r = (.0106, .0112, .0108, .0096)[k]
		kn = L(.030 - .002 * abs(k - 1), y + .001, .006)
		pts = [kn, L(.0265, y, .0275), L(.004, y, .0355), L(-.0185, y, .0235), L(-.0215, y + .001, .0045)]
		fingers.append((pts, r))
	thumb = [L(.024, .018, -.022), L(.006, .036, -.0265), L(-.014, .048, -.0245), L(-.026, .053, -.0190)]
	heel = wrist + fo * .030
	def sd(q):
		d = np.maximum(sd_capsule(q, wrist - fo * .030, wrist + fo * .012, .0435, .0345), -((q - wrist) @ fo) - .022) # (its cuff goes over the sleeve)
		palm = sd_capsule(q, heel, L(.0255, .012, -.004), .0300, .0225)
		palm = smin(palm, sd_capsule(q, heel, L(.0265, -.018, -.004), .0270, .0205), .02)
		palm = smin(palm, sd_capsule(q, L(.0275, .030, .000), L(.0275, -.030, .000), .0170), .014)
		d = smin(d, palm, .018)
		for pts, r in fingers:
			e = 1e9
			for a, b, ra, rb_ in zip(pts[:-1], pts[1:], (1.12, 1.05, 1.0, .97), (1.05, 1.0, .97, .90)):
				e = np.minimum(e, sd_capsule(q, a, b, r * ra, r * rb_))
			d = smin(d, e, .0055)
		e = 1e9
		for a, b, ra, rb_ in zip(thumb[:-1], thumb[1:], (.0155, .0130, .0122), (.0130, .0122, .0108)):
			e = np.minimum(e, sd_capsule(q, a, b, ra, rb_))
		d = smin(d, e, .010)
		s = (q - wrist) @ fo
		return d + _folds(q, fo, 190, .0016, 41 + sx) * np.exp(-((s - .0) / .035) ** 2) + _noise(q, 160, 5) * .00025
	p = mesh_sdf(sd, H - .115, H + .115, .0034, 2100, kind=SATIN, col=0xd7263d, name="driver.glove", bone=bone)
	l = lambda P: (P - H) @ F
	s_ = lambda P: (P - wrist) @ fo
	palm_ = lambda P: .019 - l(P)[:, 0]
	hand = lambda P: s_(P) - .016
	lay_ = [(lambda P: np.minimum(palm_(P), hand(P)), look(rg)["palms"], [palm_, hand]), band(s_, .004, .0105, 0xd9d9d9), band(s_, .004, .0078, 0x17181b)]
	return colour(p, lay_, look(rg)["gloves"])


HR = np.array([.1255, .1330, .1500])


def _helmet_sd(q):
	"""The helmet about its middle (x left, y up, z ahead)."""
	d = sd_ellipsoid(q, (0, .004, -.008), HR)
	c = sd_ellipsoid(q, (0, -.062, .040), (.1010, .0740, .1235))
	d = smin(d, c, .055)
	d = smin(d, sd_box(q, (0, -.050, -.045), (.104, .075, .085), .05), .04)
	cut = q[:, 1] + .137 + .018 * np.clip(q[:, 2] / .12, -1, 1)
	return -smin(-d, cut, .014) if False else np.maximum(d, -cut)


def _radial(f, dirs, r0=.02, r1=.30):
	lo, hi = np.full(len(dirs), r0), np.full(len(dirs), r1)
	for _ in range(34):
		mid = (lo + hi) / 2
		k = f(dirs * mid[:, None]) < 0
		lo, hi = np.where(k, mid, lo), np.where(k, hi, mid)
	return dirs * lo[:, None]


def helmet(m, rg):
	c = rg["head"]
	H = Model()
	# the shell on a grid of longitudes and latitudes; the atlas' helmet picture wraps round it (its middle ahead)
	nu, nv = 60, 34
	th = np.linspace(-math.pi, math.pi, nu + 1)
	ph = np.radians(np.concatenate([np.linspace(88, 40, 11), np.linspace(33, -48, 17), np.linspace(-53, -72, 6)]))
	T, P_ = np.meshgrid(th, ph, indexing="ij")
	D = np.stack([np.cos(P_) * np.sin(T), np.sin(P_), np.cos(P_) * np.cos(T)], -1)
	G = _radial(_helmet_sd, D.reshape(-1, 3)).reshape(D.shape)
	u0, u1, v0, v1 = atlas.HELMET
	uv = np.stack([u0 + (u1 - u0) * (.5 + T / (2 * math.pi)), v0 + (v1 - v0) * (.5 - np.degrees(P_) / 180.0)], -1)
	sh = sheet(G, uv=uv, angle=75, kind=GLOSS, col=0xf2f2f2, name="helmet.shell")
	if (sh.N * sh.P).sum() < 0:
		sh.flip()
	# (one smooth surface over the seam and the pole)
	e = .002
	g = np.stack([_helmet_sd(sh.P + e * np.eye(3)[k]) - _helmet_sd(sh.P - e * np.eye(3)[k]) for k in range(3)], -1)
	k = sh.P[:, 1] > -.118
	sh.N[k] = norm(g[k])
	sh.tex = True
	H.add(sh)
	# the visor and the trim round the opening: patches of the shell's own surface, moved out
	a, b = np.radians(np.linspace(-118, 118, 33)), np.radians(np.linspace(-44, 58, 19))
	A, B_ = np.meshgrid(b, a, indexing="ij") # rows up, columns from right to left
	D = np.stack([np.cos(A) * np.sin(B_), np.sin(A), np.cos(A) * np.cos(B_)], -1)
	net = _radial(_helmet_sd, D.reshape(-1, 3)).reshape(D.shape)
	net = net[::-1, ::-1] # u down the face, v from left to right: outwards
	sk = surf.Skin(net, .0004)
	flip = (sk.nor(np.array([[sk.U / 2, sk.V / 2]])) * sk.ev(np.array([[sk.U / 2, sk.V / 2]]))).sum() < 0
	if flip:
		sk = surf.Skin(net[::-1], .0004)
	def ang(t, p):
		t, p = np.radians(t), np.radians(p)
		d = np.array([math.cos(p) * math.sin(t), math.sin(p), math.cos(p) * math.cos(t)])
		return sk.ray(d * 1.0, -d)
	def loop(pts, r):
		q = round_poly(pts, r, 6)
		o = []
		for i in range(len(q)):
			x, y = q[i], q[(i + 1) % len(q)]
			n = max(1, int(np.abs(y - x).max() / 3))
			o += [ang(*(x + (y - x) * j / n)) for j in range(n)]
		return np.array(o)
	opening = loop([(-84, 27), (0, 31), (84, 27), (96, 14), (92, -2), (70, -9), (0, -13), (-70, -9), (-92, -2), (-96, 14)], [9, 0, 9, 6, 6, 8, 0, 8, 6, 6])
	seal = loop([(-86, 30), (0, 34), (86, 30), (99, 15), (95, -4), (71, -11.5), (0, -15.5), (-71, -11.5), (-95, -4), (-99, 15)], [9, 0, 9, 6, 6, 8, 0, 8, 6, 6])
	H.add(surf.trim(sk, only=seal, r=.0008, flange=.004, tol=.0004, hmin=.008, hmax=.02, offset=.0008, kind=MATTE, col=0x0c0c0e, name="helmet.seal"))
	H.add(surf.trim(sk, only=opening, r=.0012, flange=.003, tol=.0003, hmin=.008, hmax=.018, offset=.0034, kind=VISOR, col=0x10161f, name="helmet.visor"))
	# pivots, a tab, the brow's sun strip, vents
	for sx in (1, -1):
		uv = ang(sx * 92, 6)
		p, n = sk.ev(uv[None])[0], sk.nor(uv[None])[0]
		n = n if n @ p > 0 else -n
		Fm = frame(n)
		H.add(cyl(.0125, .005, 22, .0014, "z", kind=SATIN, col=0x1b1c20, name="helmet.pivot").xf(Fm, p + n * .0045))
		H.add(cyl(.0050, .002, 10, .0005, "z", kind=METAL, col=0x9a9da3, name="helmet.pivot").xf(Fm, p + n * .0078))
		# chin vents
		uv = ang(sx * 20, -33)
		p, n = sk.ev(uv[None])[0], sk.nor(uv[None])[0]
		n = n if n @ p > 0 else -n
		H.add(prism(rrect(.030, .011, .0045, 3), .004, .001, kind=SATIN, col=0x0e0e10, name="helmet.vent").xf(frame(n), p + n * .0004))
		# the tethers' posts
		uv = ang(sx * 112, -28)
		p, n = sk.ev(uv[None])[0], sk.nor(uv[None])[0]
		n = n if n @ p > 0 else -n
		H.add(cyl(.0085, .006, 14, .0014, "z", kind=METAL, col=0x7b7e84, name="helmet.post").xf(frame(n), p + n * .002))
	strip_ = loop([(-80, 27), (0, 31), (80, 27), (76, 20), (0, 23.5), (-76, 20)], [2, 0, 2, 2, 0, 2])
	H.add(surf.trim(sk, only=strip_, r=.0004, flange=None, tol=.0004, hmin=.008, hmax=.02, offset=.0040, kind=GLOSS, col=look(rg)["sunstrip"], name="helmet.sunstrip"))
	# a lip spoiler at the back and the air inlets on top
	def lip(q):
		w = np.interp(np.abs(q[:, 0]), [0, .07, .10], [1, 1, .3])
		d = sd_box(q, (0, .055, -.142), (.078, .0045, .030), .004, rot("x", -.42))
		return smin(d, _helmet_sd(q) + .002, .010)
	sp = mesh_sdf(lambda q: np.maximum(lip(q), -(_helmet_sd(q) - .0006)), (-.10, -.02, -.20), (.10, .11, -.08), .0045, 420, kind=GLOSS, col=look(rg)["helmet_dark"], name="helmet.spoiler")
	H.add(sp)
	for sx in (1, -1):
		n = norm(np.array([sx * .30, .93, .28]))
		p = _radial(_helmet_sd, n[None])[0]
		B2 = frame(n, (0, 0, 1))
		q = mesh_sdf(lambda q: np.maximum(sd_ellipsoid(q, (0, 0, 0), (.0115, .030, .0085)), -sd_box(q, (0, .028, .004), (.0085, .012, .0035), .001)), (-.02, -.04, -.012), (.02, .04, .014), .0028, 220, kind=GLOSS, col=0x17181b, name="helmet.scoop")
		H.add(q.xf(B2, p - n * .001))
	# the balaclava under it
	nk = sheet(np.stack([np.stack([.070 * np.sin(t), np.full(18, y), -.018 + .078 * np.cos(t)], 1) for t in [np.linspace(0, 2 * math.pi, 18, endpoint=False)] for y in (-.105, -.130, -.150, -.175)], 0), closed_v=True, angle=80, kind=FABRIC, col=0xe8e8e8, name="helmet.neck")
	if (nk.N * nk.P * [1, 0, 1]).sum() < 0:
		nk.flip()
	H.add(nk)
	# (looking down the back's lean a little less than upright: the driver looks ahead)
	for p in H.parts:
		m.add(p.move(*c), bone=HEAD_BONE)


def hans(m, rg, body, at):
	"""The neck restraint: a carbon yoke on the shoulders with a collar behind the helmet, tethers to its posts."""
	u, f = rg["u"], rg["f"]
	X = np.array([1.0, 0, 0])
	def sd(q):
		d = 1e9
		for sx in (1, -1):
			pts = [at(.40, .125, sx * .072), at(.50, .060, sx * .078), at(.545, -.030, sx * .080), at(.555, -.088, sx * .055)]
			for a, b in zip(pts[:-1], pts[1:]):
				d = np.minimum(d, sd_capsule(q, a, b, .021))
		d = smin(d, sd_capsule(q, at(.575, -.100, .06), at(.575, -.100, -.06), .020), .02)
		col = sd_box(q, at(.645, -.128), (.085, .062, .009), .008, np.stack([X, norm(u + f * -.12), norm(np.cross(X, u + f * -.12))], 1))
		d = smin(d, col + .02 * np.clip(np.abs(q[:, 0]) - .06, 0, 1) * 0, .03)
		return np.maximum(d, -(body(q) - .004))
	p = mesh_sdf(sd, at(.36, -.02) - [.16, .10, .16], at(.70, -.02) + [.16, .10, .20], .0075, 1100, kind=CARBON, col=0x1a1b1f, name="driver.hans", bone=TORSO)
	m.add(p)
	for sx in (1, -1):
		a, b = at(.62, -.112, sx * .080), rg["head"] + np.array([sx * .118, -.070, -.050])
		q = tube(spline([a, (a + b) / 2 + X * sx * .006, b], 7), .007, 6, kind=FABRIC, col=0x111113, name="driver.tether")
		q.bone = TORSO
		q.blend(HEAD_BONE, a, b)
		m.add(q)


def belts(m, rg, suit, at):
	"""Six points: over the restraint, round the hips, between the legs, to the buckle."""
	u, f = rg["u"], rg["f"]
	X = np.array([1.0, 0, 0])
	def on(p, off, up):
		"""A point let down onto the suit along its slope, off above it."""
		q = p.copy()
		for _ in range(12):
			e = .004
			d = suit(q[None])[0]
			g = norm(np.array([suit((q + e * np.eye(3)[k])[None])[0] - suit((q - e * np.eye(3)[k])[None])[0] for k in range(3)]))
			q = q - g * (d - off) * .8
		return q, g
	def strap(pts, w, col, up, off=.006, n=18, free=()):
		c = spline(pts, n)
		L, R, N = [], [], []
		for i, p in enumerate(c):
			t = norm(c[min(i + 1, n - 1)] - c[max(i - 1, 0)])
			q, g = on(p, off, up) if i not in free else (p, up)
			b = norm(np.cross(t, g))
			l, _ = on(q + b * w / 2, off, up) if i not in free else (q + b * w / 2, g)
			r, _ = on(q - b * w / 2, off, up) if i not in free else (q - b * w / 2, g)
			# (stiff webbing: half way back to flat)
			L.append(l * .6 + (q + b * w / 2) * .4)
			R.append(r * .6 + (q - b * w / 2) * .4)
			N.append(g)
		s = strip(np.array(L), np.array(R), .0032, kind=FABRIC, col=col, name="driver.belt")
		if False:
			s.flip()
		return s
	RED = look(rg)["belts"]
	bk = at(.115, .135)
	bk, bn = on(bk, .010, f)
	for sx in (1, -1):
		m.add(strap([at(.52, .080, sx * .080), at(.44, .150, sx * .078), at(.33, .160, sx * .066), at(.22, .155, sx * .042), at(.135, .150, sx * .020)], .048, RED, f, .008), bone=TORSO)
		m.add(strap([at(.03, .02, sx * .185), at(.035, .080, sx * .155), at(.065, .125, sx * .10), at(.10, .14, sx * .035)], .046, RED, f, .007, 14), bone=TORSO)
		# adjusters
		q, n = on(at(.36, .16, sx * .070), .013, f)
		B = frame(n, u)
		m.add(prism(rrect(.058, .030, .005, 3), .007, .0018, holes=[rrect(.046, .007, .002, 2) + [0, .006], rrect(.046, .005, .002, 2) + [0, -.007]], seg=1, kind=METAL, col=0x9a9da3, name="driver.adjuster").xf(B, q), bone=TORSO)
	m.add(strap([at(.09, .14), at(.02, .14), at(-.05, .10)], .044, RED, f, .007, 9), bone=TORSO)
	B = frame(bn, u)
	m.add(cyl(.034, .014, 28, .004, "z", kind=METAL, col=0xb4b7bd, name="driver.buckle").xf(B, bk + bn * .008), bone=TORSO)
	m.add(cyl(.022, .006, 24, .002, "z", kind=GLOSS, col=0xc4161f, name="driver.buckle").xf(B, bk + bn * .017), bone=TORSO)
	m.add(rbox(.052, .009, .005, .002, 1, kind=METAL, col=0xe2e4e8, name="driver.buckle").xf(B, bk + bn * .021), bone=TORSO)


def label(w, h, region, **kw):
	from cockpit import label as l
	return l(w, h, region, **kw)

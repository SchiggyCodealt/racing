"""kestrel.py: builds the Kestrel, a small open two-seater.   /opt/bpyenv/bin/python tools/real/car/kestrel.py [out folder]
See README.md in this folder for the way from here to assets/real/cars/kestrel.res."""
import sys
import numpy as np
from lib import *
import kestrel_body as kb
import kestrel_ext
import kestrel_wheels
import rig
import driver

# the wheels: centre, radius, width, front (world/car_shapes.gd WHEELS)
WHEELS = [((.784, .34, 1.276), .34, .26, True), ((-.784, .34, 1.276), .34, .26, True), ((.784, .355, -1.221), .355, .29, False), ((-.784, .355, -1.221), .355, .29, False)]
NOZZLES = [((.062, .338, -2.115), .042), ((-.062, .338, -2.115), .042)]
LAMPS = [(.70, .545, 1.95), (-.70, .545, 1.95)]
BONNET = (0, .83, .60)
MOUNTS = {"blower": [.722, 1.0, .9, 0.0], "bottles": [[.50, .825, -1.02, 0.0, 0.0], [.30, .832, -1.62, 0.0, 0.0]], "skirt": [.845, .178, -.78, .86],
	"wing": {"at": [1.06, -1.80], "span": 1.40, "chord": .28, "side": [.71, 1.05, -2.10, -1.76], "posts": [[.40, .775, -1.86]]},
	"coils": [[.605, .66, 1.21, .628, .30, 1.23], [.595, .685, -1.15, .612, .31, -1.17]]}

# what only the driver sees: not in the lighter meshes (the triangles go to what shows from outside)
INSIDE = ("pedal", "kit", "switch", "cabin.mat", "cabin.pocket", "cabin.pull", "cabin.latch", "cabin.gate", "cabin.boot", "cabin.brake", "cabin.bulkhead", "cabin.footwell", "dash.ring", "dash.lamp", "dash.starter",
	"dash.trim", "dash.stalk", "dash.column", "seat.rail", "seat.loop", "seat.slot", "seat.buckle", "wheel.valve", "lamp.drlback", "driver.leg", "driver.boot", "driver.adjuster", "driver.tether", "exhaust.dark", "floor.stay",
	"hub.snout", "arm.ball", "wheel.piston", "wheel.bobbin", "wheel.bell", "shell.inner", "swheel.spoke", "swheel.boss", "swheel.button", "front.radiator")
# parts whose triangles pack_car.gd may halve (soft, dark or tiny things)
THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"tail", "roll", "small", "switch", "kit", "pedal", "seat", "dash.p", "dash.f", "dash.h", "dash.r", "lamp", "mirror", "chassis", "floor", "diffuser", "front", "exhaust", "body.lip", "well", "cabin")
LOOK = {"suit": 0x2c4a9a, "suit2": 0xf2c14e, "trim": 0x14151a, "boots": 0x17181c, "gloves": 0xf2c14e, "belts": 0x1c1d22, "sunstrip": 0x2b2d42, "helmet_dark": 0x1a1c2b}


def _extra(k):
	"""The dials' faces and the car's name, in the atlas' free region (kestrel_inside.DIAL, NAME)."""
	import math
	d, S, text = k["draw"], k["S"], k["text"]
	for i, (what, unit, marks, at) in enumerate((("FUEL", "L", "E  F", .72), ("WATER", "°C", "40  120", .55), ("OIL", "°C", "50  150", .50), ("OIL", "BAR", "0  8", .62))):
		cx, cy, r = 1024 + 172 * i + 86, 542, 84
		d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=(17, 18, 21, 255))
		for j in range(25):
			a = math.radians(-125 + j * 250 / 24)
			r0 = 58 if j % 4 == 0 else 66
			col = (226, 40, 34, 255) if (j > 20 if i in (1, 2) else j < 3) else (236, 232, 220, 255)
			d.line([((cx + math.sin(a) * r0) * S, (cy - math.cos(a) * r0) * S), ((cx + math.sin(a) * 76) * S, (cy - math.cos(a) * 76) * S)], fill=col, width=(4 if j % 4 == 0 else 2) * S)
		text(cx, cy - 28, what, k["bold"](26), (236, 232, 220))
		text(cx, cy + 34, unit, k["semi"](20), (170, 168, 160))
		a = math.radians(-125 + 250 * at)
		x, y = math.sin(a), -math.cos(a)
		d.polygon([((cx + p) * S, (cy + q) * S) for p, q in ((x * 70, y * 70), (-y * 5 - x * 16, x * 5 - y * 16), (y * 5 - x * 16, -x * 5 - y * 16))], fill=(242, 120, 30, 255))
		d.ellipse([(cx - 11) * S, (cy - 11) * S, (cx + 11) * S, (cy + 11) * S], fill=(60, 62, 68, 255))
	k["under"]((1724 / 2048, 2040 / 2048, 462 / 1024, 542 / 1024), (232, 234, 238))
	text(1882, 502, "KESTREL", k["bold"](66), (232, 234, 238), skew=.18, stretch=1.35)


ATLAS = {"number": "7", "tyre": "CLUB SPORT", "size": "225/50 R16   MEDIUM", "disc": (247, 244, 234), "digits": (32, 34, 52),
	"shell": (34, 37, 62), "lower": (20, 21, 30), "band": (242, 193, 78), "line": (240, 238, 230), "pattern": "halves", "letters": (240, 238, 230), "extra": _extra}


def build(parts=("ext", "wheels", "cockpit", "driver")):
	m = Model()
	s = kb.skin()
	c = kb.Cuts(s)
	if "ext" in parts:
		kestrel_ext.exterior(m, s, c)
		name_plate(m, s)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			kestrel_wheels.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((.29, .275, -.17), .34, (.29, .690, .10), .32, WHEELS, look=LOOK, knee=(.150, .225, .440), ankle=(.110, -.010, .900))
	rg["poles"] = [norm(np.array([.22, -.95, -.12])), norm(np.array([-.30, -.92, -.12]))] # (elbows in: the door is close)
	rg["elbows"] = [rig.ik(rg["shoulders"][i], rg["hands"][i], rig.UPPER_ARM, rig.FOREARM, rg["poles"][i]) for i in range(2)]
	if "cockpit" in parts:
		import kestrel_inside
		kestrel_inside.cockpit(m, s, rg)
	if "driver" in parts:
		driver.driver(m, rg)
		for p in [q for q in m.parts if q.name.startswith("helmet.")]:
			if p.name in ("helmet.shell", "helmet.visor"):
				stand_in(m, p, 420 if p.name == "helmet.shell" else 90)
				if p.name == "helmet.shell": # (without the atlas: one colour)
					m.parts[-1].tex, m.parts[-1].col = False, lin(0x22253e)
			else:
				p.lod |= 1
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL and p.name != "dash.ring":
			p.lod |= 2
		if p.name.startswith(INSIDE):
			p.lod |= 1
	return m, s, c, rg


def name_plate(m, s):
	"""The car's name across the tail: an enamel plate in a bright frame."""
	from kestrel_inside import NAME
	from cockpit import label
	uv = s.front([(0, .600)], back=True)
	p, n = s.ev(uv)[0], s.nor(uv)[0]
	F = np.stack([[-1.0, 0, 0], norm(np.array([0, 1.0, 0]) - n * n[1]), n], 1)
	m.add(prism(rrect(.372, .098, .020, 5), .012, .003, kind=METAL, col=0xc4c8ce, name="body.plate").xf(F, p + n * .001))
	m.add(prism(rrect(.360, .086, .015, 5), .003, .001, kind=GLOSS, col=0x15161c, name="body.plate").xf(F, p + n * .0068))
	q = label(.316, .080, NAME, name="body.name")
	q.kind, q.col = GLOSS, lin(0x15161c)
	m.add(q.xf(F, p + n * .0086))


def decals():
	"""What is printed on the paint (racer.py)."""
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, .035, .462, .335, a.ROUNDEL, .7), d(1, 0, 1.43, .29, a.ROUNDEL, .2, .8),
		d(0, .625, .452, .26, a.TYRES, .7), d(0, .625, .392, .20, a.OIL, .7), d(0, -.62, .335, .30, a.WORDMARK_DARK, .7),
		d(2, .705, -1.115, .085, a.FUEL, .5), d(2, -.62, .50, .05, a.KILL, .5), d(0, -.60, .60, .075, a.CHECK, .7)]


def side_view(m):
	"""The silhouette's parts, far to near: {mat, pts, color} as world/car_shapes.gd profile()."""
	import bake
	out = []
	def add(mat, col=None, eps=.006, **kw):
		for q in bake.silhouette(m, eps=eps, **kw):
			e = {"mat": mat, "pts": q}
			if col is not None:
				e["color"] = col
			out.append(e)
	add("carbon", names=["roll.hoop.stand"])
	add("helmet", 0x2c4a9a, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0x22253e, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("glass", names=["screen.glass"])
	add("metal", names=["screen.edge"], eps=.004)
	add("paint", names=["roll.fairing"])
	add("carbon", names=["floor", "diffuser", "chassis", "tail.valance"], eps=.008)
	add("paint", names=["body.skin", "body.louvre"], eps=.005)
	add("paint", names=["mirror.shell"])
	add("head", names=["lamp.lens"])
	add("metal", 0xb01010, names=["tail.ring", "tail.block"])
	add("metal", names=["exhaust.pipe"])
	return out


def fleet(m, s):
	"""The AI fleet's thousand triangles: a coarse skin and the dark rest (world/car_build.gd adds the wheels)."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names) and not p.name.endswith(".stand")])
	hold = [kb.front_arch(s, x, 0) for x in (1, -1)] + [kb.rear_arch(s, x, 0) for x in (1, -1)] + [kb.cockpit(s)]
	sk = surf.trim(s, holes=hold, flange=None, tol=.006, hmin=.08, hmax=.35, edge_tol=.006, edge_hmax=.2, kind=PAINT)
	paint = merge(sk + [decimate(p, 40) for p in m.parts if p.name == "roll.fairing"])
	dark = [decimate(keep([n]), k) for n, k in (("floor.splitter", 40), ("floor.main", 40), ("tail.valance", 40), ("front.inlet", 40), ("roll.hoop", 80),
		("helmet.shell", 90), ("driver.torso", 60), ("driver.upper", 50), ("cabin.floor", 12), ("cabin.wall", 60), ("seat.shell", 60), ("dash.roll", 30))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/kestrel"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": 0x24262b}
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": True, "stripe": .11, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi]}, fleet(m, s))
	print("%.0f s" % (time.time() - t))

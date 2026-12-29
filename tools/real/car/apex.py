"""apex.py: builds the Apex, a single-seater with a halo.   /opt/bpyenv/bin/python tools/real/car/apex.py [out folder]
See README.md in this folder for the way from here to assets/real/cars/apex.res, docs/3d-cars.md for what a car needs."""
import sys
import numpy as np
from lib import *
import apex_body as ab
import apex_ext
import rig

# the wheels: centre, radius, width, front (world/car_shapes.gd)
WHEELS = [((.834, .34, 1.45), .34, .33, True), ((-.834, .34, 1.45), .34, .33, True), ((.834, .35, -1.42), .35, .44, False), ((-.834, .35, -1.42), .35, .44, False)]
NOZZLES = [((0, .535, -2.24), .052)]
LAMPS = [(.14, .26, 2.36), (-.14, .26, 2.36)]
BONNET = (0, .730, .84)
MOUNTS = {"blower": [.955, -1.25, .60, .36], "bottles": [[.42, .715, -.02, 0.0, .02], [.56, .70, -.02, 0.0, .04]], "skirt": [.80, .115, -.95, .60],
	"wing": {"at": [1.13, -1.96], "span": 1.16, "chord": .30, "side": [.585, 1.10, -2.33, -1.92]},
	"coils": [[.15, .455, 1.40, .55, .27, 1.44], [.13, .47, -1.36, .52, .275, -1.41]], "exhaust": "one round pipe on the middle line, blued, 10 cm across, out of the engine cover's open end above the rain light"}

LOOK = {"suit": 0xc41c1f, "suit2": 0x17181b, "trim": 0xf1f1ef, "boots": 0x17181b, "gloves": 0x1b1c20, "palms": 0x2a2b2f, "belts": 0x1d1e22, "sunstrip": 0x17181b, "helmet_dark": 0x17181b}

# what atlas.py puts on this car's texture
ATLAS = {"number": "4", "tyre": "GP SLICK", "size": "270/68 R18   SOFT", "disc": (17, 17, 19), "digits": (244, 244, 242),
	"shell": (240, 178, 32), "lower": (22, 23, 27), "band": (22, 23, 27), "line": (243, 243, 243), "pattern": "arrow", "letters": (240, 178, 32),
	"tyre_band": (226, 30, 24), "tyres_ink": (17, 17, 19), "oil_ink": (196, 24, 34)}

THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"tail", "wing.neck", "small", "tub", "pedal", "seat", "swheel.button", "mirror", "pod", "floor", "diffuser", "exhaust", "body.lip", "nose.camera", "nose.stalk", "nose.lampback", "nose.pitot", "airbox")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	t, c = ab.tub(), ab.cover()
	k = ab.Cuts(t, c)
	if "ext" in parts:
		apex_ext.exterior(m, t, c, k)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			apex_ext.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((0, .255, -.005), .60, (0, .600, .275), .20, WHEELS, knee=(.105, .235, .43), ankle=(.080, .115, .885), look=LOOK)
	if "inside" in parts:
		import apex_inside
		apex_inside.inside(m, t, rg, k)
	if "driver" in parts:
		import driver
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, (t, c), k, rg


def decals():
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(1, 0, 1.93, .165, a.ROUNDEL, .2, .6), d(0, -.835, .945, .20, a.ROUNDEL, .03, .3),
		d(0, -.02, .512, .72, a.WORDMARK_DARK, .55), d(0, 1.02, .470, .30, a.TYRES, .1, .4), d(0, 1.02, .405, .22, a.OIL, .1, .4),
		d(2, .425, -.865, .080, a.FUEL, .4), d(1, .185, .585, .042, a.ESTOP, .5), d(1, -.185, .585, .042, a.KILL, .5),
		d(0, .47, .565, .075, a.CHECK, .6), d(2, .50, .30, .13, a.WARN, .5), d(2, -.50, .30, .13, a.WARN, .5)]


def side_view(m):
	import bake
	out = []
	def add(mat, col=None, eps=.006, **kw):
		for q in bake.silhouette(m, eps=eps, **kw):
			e = {"mat": mat, "pts": q}
			if col is not None:
				e["color"] = col
			out.append(e)
	add("carbon", names=["wing.neck", "wing.main", "wing.beam", "floor", "diffuser", "tail.crash", "arm"], eps=.008)
	add("helmet", 0xc41c1f, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0xf0b220, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("paint", names=["body.tub", "body.cover"], eps=.005)
	add("accent", names=["body.accent", "body.fin", "airbox.lip", "airbox.camera"], eps=.005)
	add("carbon", names=["body.lower", "halo", "front.wing", "front.pylon"], eps=.006)
	add("accent", names=["wing.end", "front.end", "mirror.shell"])
	add("metal", 0xb01010, names=["tail.rain", "wing.lamp"])
	return out


def fleet(m, sk):
	"""The AI fleet's thousand triangles: coarse skins, wings, the dark rest."""
	import surf
	t, c = sk
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	kw = dict(flange=None, tol=.006, hmin=.13, hmax=.55, edge_tol=.010, edge_hmax=.30, kind=PAINT)
	paint = merge(surf.trim(t, holes=[ab.cockpit(t)], **kw) + surf.trim(c, holes=[ab.middle_cut(c)], **kw))
	dark = [decimate(keep([n]), k) for n, k in (("front.wing", 40), ("front.flap", 60), ("front.end", 40), ("floor.main", 40), ("floor.keel", 30), ("diffuser.main", 24), ("tail.crash", 24), ("wing.main", 28), ("wing.flap", 24),
		("wing.end", 40), ("wing.neck", 30), ("halo.hoop", 80), ("halo.pillar", 20), ("helmet.shell", 90), ("driver.torso", 50), ("driver.upper", 40), ("tub.floor", 12), ("arm", 60))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t0 = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/apex"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t0), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": 0x1b1c20}
	fl = fleet(m, s)
	bake.coarse(m, lambda bit, kw: apex_ext.far_skins(s, c, kw), given=("body.tub", "body.cover", "body.accent", "body.lower"), weight={"wing": 1.3, "front": 1.3, "halo": 1.1})
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": True, "stripe": 0.0, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi], "small": True}, fl, grain=128, even=3)
	print("%.0f s" % (time.time() - t0))

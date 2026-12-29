"""sarthe.py: builds the Sarthe, a closed Le Mans prototype.   /opt/bpyenv/bin/python tools/real/car/sarthe.py [out folder]
See README.md in this folder for the way from here to assets/real/cars/sarthe.res, docs/3d-cars.md for what a car needs."""
import sys
import numpy as np
from lib import *
import sarthe_body as sb
import sarthe_ext
import rig

# the wheels: centre, radius, width, front (world/car_shapes.gd)
WHEELS = [((.912, .36, 1.595), .36, .31, True), ((-.912, .36, 1.595), .36, .31, True), ((.912, .37, -1.619), .37, .36, False), ((-.912, .37, -1.619), .37, .36, False)]
NOZZLES = [((0, .466, -2.64), .058)]
LAMPS = [(.78, .46, 2.40), (-.78, .46, 2.40)]
BONNET = (0, .665, 1.10)
MOUNTS = {"blower": [.80, -1.75, .80, .24], "bottles": [[.47, .665, -1.45, 0.0, 0.0], [.47, .65, -2.12, 0.0, 0.0]], "skirt": [1.03, .118, -.90, .95],
	"wing": {"at": [1.215, -2.24], "span": 1.98, "chord": .36, "side": [.991, 1.18, -2.69, -2.14]},
	"coils": [[.40, .60, 1.50, .66, .34, 1.55], [.40, .66, -1.50, .64, .35, -1.56]], "exhaust": "one wide round pipe on the middle line, 12 cm across, blued, in the tail's mesh under the deck, with a steel ring round it"}

LOOK = {"suit": 0x26292f, "suit2": 0xb8e62a, "trim": 0xe8e8e6, "boots": 0x17181b, "gloves": 0xb8e62a, "palms": 0x17181b, "belts": 0xb8e62a, "sunstrip": 0x17181b, "helmet_dark": 0x17181b}


def _extra(t):
	"""The lit number plate."""
	S, W, H = t["S"], 2048, 1024
	x0, y0 = t["region"][0] * W, t["region"][2] * H
	t["draw"].rounded_rectangle((x0 * S, y0 * S, (x0 + 270) * S, (y0 + 180) * S), 0, fill=(246, 247, 240, 255))
	t["text"](x0 + 135, y0 + 92, "24", t["bold"](190), (14, 15, 17), stretch=1.12)


ATLAS = {"number": "24", "tyre": "ENDURO 24", "size": "310/71 R18   MEDIUM", "disc": (198, 244, 50), "digits": (17, 17, 19),
	"shell": (198, 244, 50), "lower": (28, 30, 35), "band": (28, 30, 35), "line": (243, 243, 243), "pattern": "halves", "letters": (198, 244, 50),
	"tyre_band": (242, 196, 40), "tyres_ink": (236, 238, 240), "oil_ink": (198, 244, 50), "extra": _extra}

THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"tail", "wing.neck", "small", "switch", "kit", "tub", "pedal", "seat", "dash", "lamp", "swheel.button", "mirror", "chassis", "pod", "floor", "diffuser", "front", "exhaust", "cabin", "wiper", "well", "roof.scoop", "wheel.cover", "wheel.rim", "wing.bolt")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s, c = sb.body(), sb.cab()
	k = sb.Cuts(s, c)
	if "ext" in parts:
		sarthe_ext.exterior(m, s, c, k)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			sarthe_ext.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((0, .235, -.11), .62, (0, .602, .140), .24, WHEELS, knee=(.110, .225, .43), ankle=(.090, .090, .890), look=LOOK)
	if "inside" in parts:
		import sarthe_inside
		sarthe_inside.inside(m, s, c, rg, k)
	if "driver" in parts:
		import driver
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, (s, c), k, rg


def decals():
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(1, 0, 1.86, .26, a.ROUNDEL, .2, .8), d(0, -.74, .452, .50, a.WORDMARK, .7), d(0, .26, .462, .32, a.TYRES, .7), d(0, .26, .395, .24, a.OIL, .7),
		d(0, -1.66, .985, .72, a.WORDMARK_DARK, 0, .03), d(2, .50, -1.235, .10, a.FUEL, .5), d(1, .45, 2.45, .10, a.TOW, .2),
		d(2, -.56, -.965, .055, a.ESTOP, .5), d(2, -.485, -.965, .055, a.KILL, .5), d(0, -1.05, .325, .10, a.CHECK, .7), d(2, .84, -1.27, .16, a.WARN, .5), d(2, -.84, -1.27, .16, a.WARN, .5)]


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
	add("carbon", names=["wing.neck", "wing.main", "wing.flap"])
	add("carbon", names=["floor.main", "floor.splitter", "floor.sill", "diffuser", "chassis", "front.canard", "tail"], eps=.008)
	add("accent", names=["roof.fin", "roof.lip"], eps=.005)
	add("paint", names=["body.skin", "body.line", "body.lower", "body.louvre", "cab.skin", "roof.scoop"], eps=.005)
	add("glass", names=["window.glass", "window.side.glass"])
	add("carbon", names=["body.lower"], eps=.006)
	add("accent", names=["wing.end", "mirror.shell", "floor.fence", "body.line"])
	add("head", names=["lamp.lens", "number.plate"])
	add("metal", 0xb01010, names=["tail.blade", "tail.block"])
	return out


def fleet(m, sk):
	"""The AI fleet's thousand triangles: coarse skins, the glass, the dark rest."""
	import surf
	s, c = sk
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	hold = sb.both(lambda x: sb.front_arch(s, x)) + sb.both(lambda x: sb.rear_arch(s, x))
	kw = dict(flange=None, tol=.014, hmin=.15, hmax=.55, edge_tol=.012, edge_hmax=.32, kind=PAINT)
	win = [sb.windscreen(c)] + sb.both(lambda x: sb.side_window(c, x))
	fin = decimate(keep(["roof.fin"]), 24)
	ends = merge([decimate(q, 24) for q in m.parts if q.name == "wing.end"])
	paint = merge(surf.trim(s, holes=hold, **kw) + surf.trim(c, holes=win, **kw) + [fin, ends])
	glass = [q for w in win for q in surf.trim(c, only=w, **{**kw, "kind": DARK_GLASS})]
	dark = glass + [decimate(keep([n]), k) for n, k in (("floor.splitter", 60), ("floor.main", 50), ("diffuser.main", 24), ("chassis.tub", 60), ("tail.panel", 40), ("wing.main", 28), ("wing.flap", 20), ("wing.neck", 40), ("roof.scoop", 40))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t0 = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/sarthe"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t0), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": 0x1b1c20}
	fl = fleet(m, s)
	bake.coarse(m, lambda bit, kw: sarthe_ext.far_skins(s, c, kw), (WHEELS, dict(col=0x2a2d33, spokes=10)), given=("body.skin", "body.line", "body.lower", "cab.skin"))
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": False, "stripe": .055, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi], "small": True}, fl, grain=112, even=2)
	print("%.0f s" % (time.time() - t0))

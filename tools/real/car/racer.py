"""racer.py: builds the Racer.   /opt/bpyenv/bin/python tools/real/car/racer.py [out folder]
See README.md in this folder for the whole way from here to assets/real/cars/racer.res."""
import sys
import numpy as np
from lib import *
import racer_body as rb
import racer_ext
import wheels
import rig
import cockpit
import driver

# the wheels: centre, radius, width, front (world/car_shapes.gd WHEELS)
WHEELS = [((.86, .37, 1.45), .37, .30, True), ((-.86, .37, 1.45), .37, .30, True), ((.86, .40, -1.42), .40, .36, False), ((-.86, .40, -1.42), .40, .36, False)]
NOZZLES = [((.22, .38, -2.42), .05), ((-.22, .38, -2.42), .05)]
LAMPS = [(.79, .42, 2.20), (-.79, .42, 2.20)] # where the headlights' light starts


def build(parts=("ext", "wheels", "cockpit", "driver")):
	m = Model()
	s = rb.skin()
	c = rb.Cuts(s)
	if "ext" in parts:
		racer_ext.exterior(m, s, c)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			wheels.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((0, .26, -.22), .45, (0, .70, .03), .30, WHEELS)
	if "cockpit" in parts:
		cockpit.cockpit(m, s, rg, rb)
	if "driver" in parts:
		driver.driver(m, rg)
	return m, s, c, rg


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
	add("dark", names=["wing.neck", "wing.main", "wing.flap", "roll.hoop", "roll.stay", "roll.plate"])
	add("white", names=["driver.upper", "driver.torso"], eps=.012)
	add("white", names=["helmet.shell"], eps=.006)
	add("glass", names=["helmet.visor"])
	add("glass", names=["screen.glass"])
	add("paint", names=["roll.fairing"])
	add("dark", names=["floor", "diffuser", "chassis", "front.canard", "tail"], eps=.008)
	add("paint", names=["body.skin", "body.louvre"], eps=.005)
	add("paint", names=["wing.end", "mirror.shell"])
	add("light", names=["lamp.lens"])
	add("tail", names=["tail.blade", "tail.block"])
	return out


def fleet(m, s):
	"""The AI fleet's thousand triangles: a coarse skin and the dark rest (the wheels are the fleet's own)."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	hold = [rb.front_arch(s, x, 0) for x in (1, -1)] + [rb.rear_arch(s, x, 0) for x in (1, -1)] + [rb.cockpit(s)]
	sk = surf.trim(s, holes=hold, flange=None, tol=.006, hmin=.08, hmax=.35, edge_tol=.006, edge_hmax=.2, kind=PAINT)
	fair = decimate(keep(["roll.fairing"]), 60)
	ends = merge([lay for lay in [decimate(q, 24) for q in m.parts if q.name == "wing.end"]])
	paint = merge(sk + [fair, ends])
	dark = [decimate(keep([n]), k) for n, k in (("floor.splitter", 60), ("floor.main", 50), ("diffuser.under", 16), ("chassis.tub", 60), ("tail.panel", 40), ("wing.main", 20), ("wing.flap", 12), ("wing.neck", 40),
		("helmet.shell", 90), ("driver.torso", 60), ("driver.upper", 50), ("roll.hoop", 60), ("tub.floor", 12))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/racer"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": .68, "open": True}
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": True}, {"profile": pr, "box": [lo, hi]}, fleet(m, s))
	print("%.0f s" % (time.time() - t))

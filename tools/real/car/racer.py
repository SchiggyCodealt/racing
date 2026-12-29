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
BONNET = (0, .93, .62) # the bonnet camera's place
# where the upgrades' pieces go (docs/3d-cars.md "Mounts")
MOUNTS = {"blower": [.80, -1.44, 1.0, 0.0], "bottles": [[.47, .79, -1.48, 0.0, 0.0], [.47, .76, -2.1, 0.0, 0.0]], "skirt": [.9, .23, -.95, 1.0],
	"wing": {"at": [1.3, -2.02], "span": 1.9, "chord": .34, "side": [.97, 1.28, -2.42, -1.98]},
	"coils": [[.40, .62, 1.33, .60, .33, 1.38], [.40, .68, -1.30, .60, .36, -1.36]]}


# parts whose triangles pack_car.gd may halve (soft, dark or tiny things)
THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"tail", "roll", "wing", "small", "switch", "kit", "pedal", "seat", "dash", "lamp", "swheel.button", "mirror", "chassis", "pod", "floor", "diffuser", "front", "exhaust", "body.lip")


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
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, s, c, rg


def decals():
	"""What is printed on the paint, for car_real.gdshader: [centre and half size, the atlas' region, where]. The sides: (z, y);
	from above: (x, z), read from the front (1) or from behind (2)."""
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, -.13, .410, .31, a.ROUNDEL, .7), d(1, 0, 1.78, .25, a.ROUNDEL, .2, .8),
		d(0, .265, .455, .30, a.TYRES, .7), d(0, .265, .385, .24, a.OIL, .7), d(0, -.52, .375, .40, a.WORDMARK, .7),
		d(0, -2.14, 1.03, .46, a.WORDMARK, .9), d(2, .60, -1.12, .10, a.FUEL, .5), d(1, .45, 2.28, .10, a.TOW, .2),
		d(2, -.56, -.70, .055, a.ESTOP, .5), d(2, -.485, -.70, .055, a.KILL, .5), d(0, -1.02, .30, .10, a.CHECK, .7),
		d(2, .56, -2.24, .16, a.WARN, .5)]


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
	add("carbon", names=["wing.neck", "wing.main", "wing.flap", "roll.hoop", "roll.stay", "roll.plate"])
	add("helmet", 0xdadbdf, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0xf2f2f2, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("glass", names=["screen.glass"])
	add("paint", names=["roll.fairing"])
	add("carbon", names=["floor", "diffuser", "chassis", "front.canard", "tail"], eps=.008)
	add("paint", names=["body.skin", "body.louvre"], eps=.005)
	add("paint", names=["wing.end", "mirror.shell"])
	add("head", names=["lamp.lens"])
	add("metal", 0xb01010, names=["tail.blade", "tail.block"])
	return out


def fleet(m, s):
	"""The AI fleet's thousand triangles: a coarse skin and the dark rest (world/car_build.gd adds the wheels)."""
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
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": 0xc3c7cf}
	fl = fleet(m, s)
	import surf
	bake.coarse(m, lambda bit, kw: surf.trim(s, holes=c.holes(), kind=PAINT, name="body.far", **kw), (WHEELS, dict(col=0xc3c7cf, spokes=10)))
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": True, "stripe": .13, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi], "small": True}, fl)
	print("%.0f s" % (time.time() - t))

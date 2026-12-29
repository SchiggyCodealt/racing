"""thunder.py: builds the Thunder.   /opt/bpyenv/bin/python tools/real/car/thunder.py [out folder]   (docs/3d-cars.md, README.md)"""
import sys
import numpy as np
from lib import *
import thunder_body as tb
import thunder_ext
import thunder_kit as kit
import rig
import driver

WHEELS = tb.WHEELS
NOZZLES = [((x, .425, -2.425), .044) for x in (.16, .30, -.16, -.30)]
LAMPS = [(.76, .52, 2.30), (-.76, .52, 2.30)]
BONNET = (0, .895, .50)


def draw_signs(t):
	"""The Thunder's own signs in the atlas' free region (thunder_ext.atlas_sign): the bolt, its name, a row of slanted bars, V8, the driver's name."""
	S, d, text = t["S"], t["draw"], t["text"]
	x0, y0 = 1024, 456
	bold = t["bold"]
	white, ink, yellow = (244, 244, 242), (17, 17, 19), (255, 200, 61)
	t["under"](t["region"], white)
	cx, cy = x0 + 90, y0 + 90
	d.ellipse([(cx - 84) * S, (cy - 84) * S, (cx + 84) * S, (cy + 84) * S], fill=ink + (255,), outline=(170, 174, 182, 255), width=6 * S)
	d.polygon([((cx + a) * S, (cy + b) * S) for a, b in ((14, -66), (-44, 12), (-8, 12), (-20, 66), (44, -18), (6, -18), (30, -66))], fill=yellow + (255,))
	text(x0 + 412, y0 + 48, "THUNDER", bold(92), white, skew=.18, stretch=1.40)
	for i in range(12):
		a = x0 + 196 + i * 36
		w = 26 - i * 1.7
		d.polygon([((a + p) * S, (y0 + q) * S) for p, q in ((26, 100), (26 + w, 100), (w, 172), (0, 172))], fill=white + (255,))
	text(x0 + 736, y0 + 48, "V8", bold(92), yellow, skew=.18, stretch=1.35)
	text(x0 + 832, y0 + 116, "TRACK RUSH RACING", bold(34), white, stretch=1.2)


ATLAS = {"number": "3", "tyre": "GT SLICK", "size": "345/70 R20   MEDIUM", "shell": (238, 242, 248), "lower": (24, 34, 64), "band": (58, 134, 255), "line": (255, 200, 61), "pattern": "halves",
	"letters": (243, 243, 243), "extra": draw_signs}
LOOK = {"suit": 0x2454a8, "suit2": 0xeef2f8, "trim": 0x101424, "boots": 0x17181b, "gloves": 0xeef2f8, "palms": 0x17181b, "belts": 0x15161a, "sunstrip": 0xffc21a, "helmet_dark": 0x17181b}

THIN = ("driver", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston", "tail", "wing", "small", "switch", "kit", "pedal", "seat", "dash", "lamp", "swheel.button", "mirror", "well",
	"floor", "diffuser", "front", "exhaust", "cage", "cabin", "door", "window.scoop", "window.slider", "tail.blade", "wiper", "door", "body.gill", "wheel.rim", "wheel.nut", "body.louvre", "body.gill")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s = tb.skin()
	c = tb.Cuts(s)
	if "ext" in parts:
		thunder_ext.exterior(m, s, c)
	if "wheels" in parts:
		thunder_ext.car_wheels(m)
	rg = rig.make((.34, .328, -.50), .43, (.34, .760, -.245), .30, WHEELS, look=LOOK)
	kit.elbows(rg, (.22, -.95, -.05), (-.50, -.82, -.1))
	if "inside" in parts:
		import thunder_inside
		thunder_inside.inside(m, s, c, rg)
	if "driver" in parts:
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, s, c, rg


# where the upgrades' pieces go (docs/3d-cars.md "Mounts")
MOUNTS = {"blower": [.775, 1.02, 1.05, 0.0], "bottles": [[.36, .815, -1.40, 0.0, 0.0], [-.30, .18, -.62, 0.0, 0.0]], "skirt": [1.09, .112, -1.0, 1.06],
	"wing": {"at": [1.400, -2.02], "span": 1.93, "chord": .34, "side": [.976, 1.39, -2.50, -1.99]},
	"coils": [[.60, .70, 1.46, .69, .36, 1.50], [.60, .74, -1.37, .66, .38, -1.41]],
	"exhaust": "four round pipes in pairs in the tail's lower recess, radius .048 at (+-.16/.30, .425, -2.425), blued, their mouths cut at a slant"}


def decals():
	"""What is printed on the paint (racer.decals): [centre and half size, the atlas' region, where]."""
	import atlas as a
	from thunder_ext import atlas_sign
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, -.38, .520, .36, a.ROUNDEL, .85), d(1, 0, 1.47, .235, a.ROUNDEL, .2, .95), d(2, 0, -.74, .25, a.ROUNDEL, 1.0),
		d(0, .475, .500, .50, a.WORDMARK, .85), d(0, .475, .405, .50, atlas_sign("bars"), .85), d(0, -.38, .255, .34, a.TYRES, .85), d(0, .47, .255, .28, a.OIL, .85),
		d(0, -.42, .792, .30, atlas_sign("driver"), .7), d(0, -2.24, 1.215, .40, a.WORDMARK, .95),
		d(2, -.615, .42, .055, a.ESTOP, .5), d(2, -.615, .34, .055, a.KILL, .5), d(0, -.965, .700, .085, a.FUEL, .85), d(0, .655, .690, .10, a.CHECK, .8)]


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
	add("carbon", names=["floor", "diffuser", "front.canard"], eps=.008)
	add("glass", names=["window.glass", "window.rear.glass", "screen.glass"])
	add("paint", names=["body.skin"], eps=.005)
	add("glass", names=["window.glass"])
	add("carbon", names=["body.gill", "mirror"])
	add("paint", names=["wing.end"])
	add("head", names=["lamp.lens"])
	add("metal", 0xb01010, names=["tail.blade", "tail.block"])
	return out


def fleet(m, s, c):
	"""The AI fleet's thousand triangles: a coarse skin, the glass and the dark rest."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	arches = [f(s, x) for f in (tb.arch_f, tb.arch_r) for x in (1, -1)]
	win = c.windows()
	sk = surf.trim(s, holes=arches + win, flange=None, tol=.007, hmin=.09, hmax=.40, edge_tol=.007, edge_hmax=.25, kind=PAINT)
	gl = [q for w in win for q in surf.trim(s, only=w, flange=None, tol=.02, hmin=.2, hmax=.5, edge_tol=.007, edge_hmax=.25, kind=GLOSS, offset=-.004)]
	ends = [decimate(q, 24) for q in m.parts if q.name == "wing.end"]
	dark = [decimate(keep([n]), k) for n, k in (("floor.splitter", 50), ("floor.main", 24), ("floor.skirt", 40), ("floor.valance", 40), ("diffuser.under", 16), ("wing.main", 20), ("wing.flap", 12), ("wing.neck", 40), ("front.throat", 24), ("tail.valance", 16))]
	return {"fleet_paint": merge(sk + ends), "fleet_dark": merge(gl + dark)}


def light(m, s, c):
	"""The model for low graphics."""
	q = kit.low_model(m, s, c.holes(), [])
	kit.low_tyre(q, WHEELS)
	print("low:", q.report())
	return q


def main(car, name, out, rig_more):
	"""Builds car (a module like this one) and writes car.bin and car.json."""
	import bake
	import time
	t = time.time()
	m, s, c, rg = car.build()
	for p in m.parts: # (triangles without a surface confuse the pictures' tools)
		T = p.T
		p.T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	print("box", lo.round(3), hi.round(3))
	pr = {"parts": car.side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in car.WHEELS[::2]], "rim": car.RIM}
	import surf
	fl, low = car.fleet(m, s, c), car.light(m, s, c)
	bake.coarse(m, lambda bit, kw: surf.trim(s, holes=c.holes(), kind=PAINT, name="body.far", **kw), (car.WHEELS, car.FAR_WHEEL), source=low.parts)
	bake.save(m, out, {**rg, "nozzles": car.NOZZLES, "lamps": car.LAMPS, "bonnet": car.BONNET, "mounts": car.MOUNTS, **rig_more}, {"profile": pr, "decals": car.decals(), "box": [lo, hi], "small": True}, fl, low)
	print("%.0f s" % (time.time() - t))


RIM = 0x5a5f69
FAR_WHEEL = dict(col=RIM, spokes=10)

if __name__ == "__main__":
	main(__import__("thunder"), "thunder", sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/thunder", {"open": False, "stripe": 0, "roof": 1.206})

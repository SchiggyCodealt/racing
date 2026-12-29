"""dune.py: builds the Dune, a sand buggy.   /opt/bpyenv/bin/python tools/real/car/dune.py [out folder]
See README.md in this folder for the way from here to assets/real/cars/dune.res (packed with marks=1)."""
import sys
import numpy as np
from lib import *
import dune_body as db
import dune_ext
import dune_wheels
import rig
import driver

# the wheels: centre, radius, width, front (world/car_shapes.gd WHEELS)
WHEELS = [((.973, .43, 1.218), .43, .32, True), ((-.973, .43, 1.218), .43, .32, True), ((.973, .45, -1.221), .45, .40, False), ((-.973, .45, -1.221), .45, .40, False)]
NOZZLES = [((.206, .890, -2.070), .042), ((-.206, .890, -2.070), .042)]
LAMPS = [(.305, .655, 1.68), (-.305, .655, 1.68)]
BONNET = (0, 1.03, .48)
MOUNTS = {"blower": [1.035, -1.50, .95, 0.0], "bottles": [[.470, 1.300, -1.10, 0.0, .59], [.612, .905, .03, 0.0, 0.0]], "skirt": [.500, .345, -.62, .46],
	"wing": {"at": [1.76, -.14], "span": 1.10, "chord": .58, "side": [.55, 1.74, -.78, -.10], "posts": [[.385, 1.600, -.22], [.385, 1.610, -.66]]}, "coils": []}

THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston", "coil",
	"tail", "small", "switch", "kit", "pedal", "seat", "dash.p", "lamp", "mirror", "floor", "engine", "exhaust", "tank", "can", "cage.gusset", "cabin", "body.panelback")
INSIDE = ("pedal", "kit", "switch", "dash.lamp", "dash.column", "seat.rail", "seat.loop", "seat.slot", "driver.boot", "driver.adjuster", "driver.tether", "hub.snout", "arm.ball", "wheel.piston", "wheel.bobbin", "wheel.bell", "swheel.spoke", "swheel.boss", "swheel.button", "cabin.lever")
LOOK = {"suit": 0x6b6a4e, "suit2": 0x8cc63f, "trim": 0x1b1c1a, "boots": 0x4a3a28, "gloves": 0xb08a5a, "belts": 0x8cc63f, "sunstrip": 0x2b2e33, "helmet_dark": 0x1b1c20}


def _extra(k):
	"""The dials' faces and the car's name in the atlas' free region (as the Kestrel's)."""
	import kestrel
	k2 = dict(k)
	text = k["text"]
	k2["text"] = lambda x, y, s, *a, **q: text(x, y, "DUNE" if s == "KESTREL" else s, *a, **q)
	kestrel._extra(k2)


ATLAS = {"number": "9", "tyre": "SAND GRIP", "size": "33/12.5 R15   SOFT", "disc": (243, 243, 236), "digits": (24, 26, 28),
	"shell": (240, 240, 236), "lower": (30, 32, 36), "band": (140, 198, 63), "line": (30, 32, 36), "pattern": "arrow", "letters": (240, 240, 236), "extra": _extra}


def skins():
	return {"nose": db.nose(), "flank": [db.flank(1), db.flank(-1)], "roof": db.roof(), "lid": db.lid()}


def build(parts=("ext", "wheels", "cockpit", "driver")):
	m = Model()
	s = skins()
	if "ext" in parts:
		dune_ext.exterior(m, s)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			dune_wheels.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((0, .56, -.28), .28, (0, .968, -.005), .36, WHEELS, look=LOOK, knee=(.150, .200, .430), ankle=(.110, -.130, .800))
	if "cockpit" in parts:
		import dune_inside
		dune_inside.cockpit(m, s, rg)
	if "driver" in parts:
		driver.driver(m, rg)
		for p in [q for q in m.parts if q.name.startswith("helmet.")]:
			if p.name in ("helmet.shell", "helmet.visor"):
				stand_in(m, p, 420 if p.name == "helmet.shell" else 90)
				if p.name == "helmet.shell": # (without the atlas: one colour)
					m.parts[-1].tex, m.parts[-1].col = False, lin(0xf0f0ec)
			else:
				p.lod |= 1
	for p in m.parts:
		if p.lod & 4:
			continue
		if p.name.startswith(THIN) and p.kind != TAIL and p.name not in ("engine.box", "engine.filter"):
			p.lod |= 2
		if p.name.startswith(INSIDE):
			p.lod |= 1
	return m, s, None, rg


def decals():
	"""What is printed on the paint (racer.py)."""
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, .10, .622, .335, a.ROUNDEL, .4), d(1, 0, 1.12, .23, a.ROUNDEL, .6, .95), d(2, 0, -.33, .44, a.ROUNDEL, 1.4),
		d(0, -.40, .440, .24, a.TYRES, .4), d(0, .385, .395, .13, a.OIL, .4), d(0, -.40, .800, .30, a.WORDMARK_DARK, .4),
		d(0, .80, .560, .30, a.WORDMARK_DARK, .2, .45), d(0, .39, .82, .07, a.CHECK, .4), d(2, 0, -1.92, .22, a.WORDMARK_DARK, .8, 1.2)]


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
	add("metal", 0xb9bdc4, names=["tank.shell"])
	add("carbon", names=["engine.case", "engine.head", "engine.shroud", "engine.box", "engine.sump", "engine.alternator"], eps=.010)
	add("metal", 0xb3261e, names=["engine.filter"])
	add("helmet", 0x6b6a4e, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0xf0f0ec, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("paint", names=["body.nose", "body.flank", "body.roof", "body.lid"], eps=.005)
	add("carbon", names=["floor.pan", "arm.trail.stand", "lamp.bowl"], eps=.005)
	for p in m.parts: # (tube by tube: together their outline would close the gaps between them)
		if p.name == "cage.tube.stand" and p.P[:, 0].mean() > -.01 and np.ptp(p.P[:, 2]) + np.ptp(p.P[:, 1]) > .25:
			one = Model()
			one.add(p)
			for q in bake.silhouette(one, eps=.008):
				out.append({"mat": "carbon", "pts": q})
	add("metal", 0x8cc63f, names=["coil.spring.stand"])
	add("head", names=["lamp.lens"], eps=.004)
	add("metal", 0xb01010, names=["tail.light"])
	w = max((p for p in m.parts if p.name == "small.whip"), key=lambda p: np.ptp(p.P[:, 1])).P
	c = np.array([w[(w[:, 1] >= a) & (w[:, 1] <= b)].mean(0)[[2, 1]] for a, b in zip(np.linspace(w[:, 1].min(), w[:, 1].max(), 7)[:-1], np.linspace(w[:, 1].min(), w[:, 1].max(), 7)[1:])])
	c = np.r_[[w[w[:, 1].argmin(), [2, 1]]], c, [w[w[:, 1].argmax(), [2, 1]]]]
	out.append({"mat": "carbon", "pts": np.round(np.r_[c - [.007, 0], c[::-1] + [.007, 0]], 3)}) # (thinner than silhouette() keeps)
	add("metal", 0xf0641e, names=["small.flag"])
	return out


def fleet(m, s):
	"""The AI fleet's thousand triangles: the panels, the frame's main tubes and the dark rest (world/car_build.gd adds the wheels)."""
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names) and not p.name.endswith((".stand", "back"))])
	import surf
	sk = [q for k in (s["nose"], *s["flank"], s["roof"], s["lid"]) for q in surf.trim(k, flange=None, tol=.004, hmin=.07, hmax=.35, edge_tol=.004, edge_hmax=.3, kind=PAINT)]
	paint = merge(sk + [p for p in m.parts if p.name == "front.wall"])
	tubes = [p for p in m.parts if p.name == "cage.tube.stand"]
	big = sorted(tubes, key=lambda p: -np.linalg.norm(p.P.max(0) - p.P.min(0)))[:22]
	dark = [decimate(p, 24) for p in big]
	dark += [decimate(keep([n]), k) for n, k in (("engine.case", 12), ("engine.head", 24), ("engine.shroud", 40), ("tank.shell", 40), ("floor.pan", 20), ("helmet.shell", 90), ("driver.torso", 60), ("driver.upper", 50), ("seat.shell", 60), ("arm.trail", 24))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/dune"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	b = [p for p in m.parts if p.name not in ("small.whip", "small.flag")]
	lo = np.min([p.P.min(0) for p in b], 0)
	hi = np.max([p.P.max(0) for p in b], 0)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": 0x2a2c30}
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": True, "stripe": .085, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi]}, fleet(m, s))
	print("%.0f s" % (time.time() - t))

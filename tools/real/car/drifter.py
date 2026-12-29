"""drifter.py: builds the Drifter, a modern rally hatchback.   /opt/bpyenv/bin/python tools/real/car/drifter.py [out folder]
README.md in this folder has the whole way from here to assets/real/cars/drifter.res."""
import math
import sys
import numpy as np
from lib import *
import drifter_body as qb
import drifter_ext
import drifter_inside
import rally
import driver
import quadra
from rally import densify

WHEELS = [((.834, .37, 1.305), .37, .27, True), ((-.834, .37, 1.305), .37, .27, True), ((.834, .37, -1.250), .37, .27, False), ((-.834, .37, -1.250), .37, .27, False)]
NOZZLES = [((-.390, .306, -2.105), .050)]
LAMPS = [(.62, .670, 2.05), (-.62, .670, 2.05)] # where the headlights' light starts
BONNET = (0, 1.080, 1.000) # the bonnet camera's place
# where the upgrades' pieces go (docs/3d-cars.md "Mounts")
MOUNTS = {"blower": [.945, 1.30, .92, .13], "bottles": [[.42, .500, -1.12, 0.0, 0.0], [.42, .500, -1.52, 0.0, 0.0]], "skirt": [.880, .225, -.60, .68],
	"wing": {"at": [1.476, -1.790], "span": 1.34, "chord": .285, "side": [.690, 1.560, -2.120, -1.730]},
	"coils": [[.60, .73, 1.285, .69, .42, 1.305], [.62, .73, -1.270, .69, .42, -1.250]], "exhaust": "one wide oval pipe on the right in the diffuser, burnt steel"}
GOLD = 0xd6a940

# parts whose triangles pack_car.gd may halve (soft, dark or tiny things)
THIN = quadra.THIN + ("spare", "pod.lamp", "wheel.lug", "wing.post", "wing.stay")
# the little things that the coarser levels leave out
SMALL = quadra.SMALL + ("spare.strap", "spare.nut", "pod.latch", "dam.blade", "nose.line", "swheel.button", "swheel.paddle", "dash.seam", "tail.slat")


def _extra(k):
	"""The Drifter's own signs in the atlas' free region: the instrument faces (the Quadra's), its plate and its name."""
	quadra._extra(k)
	d, S, text, bold = (k[q] for q in ("draw", "S", "text", "bold"))
	x0, y0, x1, y1 = 1780, 458, 2040, 514
	d.rectangle((x0 * S, y0 * S, x1 * S, y1 * S), fill=(236, 236, 230, 255))
	d.rectangle(((x0 + 3) * S, (y0 + 3) * S, (x1 - 3) * S, (y1 - 3) * S), outline=(20, 20, 22, 255), width=2 * S)
	text((x0 + x1) / 2, (y0 + y1) / 2, "TR 05 DRF", bold(48), (20, 20, 22), stretch=1.05)
	d.rectangle((x0 * S, 516 * S, x1 * S, 576 * S), fill=(0, 0, 0, 0))
	k["under"]((1780 / 2048, 2040 / 2048, 518 / 1024, 574 / 1024), (236, 236, 230))
	text((x0 + x1) / 2, 546, "DRIFTER", bold(54), (236, 236, 230), stretch=1.36)


ATLAS = {"number": "5", "tyre": "GRAVEL 90", "size": "215/60 R17   SOFT", "shell": (255, 159, 28), "lower": (24, 26, 30), "band": (244, 244, 242), "line": (24, 26, 30), "pattern": "halves", "letters": (244, 244, 242), "extra": _extra}
LOOK = {"suit": 0x1f6f69, "suit2": 0xff9f1c, "trim": 0xf4f4f2, "boots": 0x1b1c20, "gloves": 0xff9f1c, "palms": 0x17181b, "belts": 0xd2371f, "sunstrip": 0xf4f4f2, "helmet_dark": 0x202226}


def rim(W, rr, side):
	"""Gold wheels with twelve slim spokes, a deep middle, five nuts."""
	f = lambda r: np.interp(r, [0, .034, .056, .072, .110, .165, rr - .010], [-.070, -.070, -.068, -.060, -.042, -.032, -.036])
	win = [rally.ring_window(.074, rr - .031, (i + .5) / 12 * 2 * math.pi, .0105, .0365, .009, 3) for i in range(12)]
	out = rally.window_rim(W, rr, GOLD, win, f, seg=50)
	x = W / 2
	out += rally.lugs(x - .0675, .0445, 5, 0x3b3d42)
	cap = lathe([(x - .050, 0), (x - .050, .018), (x - .053, .024), (x - .070, .026)], 20, "x", kind=SATIN, col=0x141517, name="wheel.cap", angle=50)
	if cap.N[:, 0].mean() < 0:
		cap.flip()
	return out + [cap]


def rigged():
	return rally.rig((.29, .450, -.26), .24, (.29, .830, .120), .34, WHEELS, .168, look=LOOK)


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s = qb.skin()
	c = qb.Cuts(s)
	rg = rigged()
	if "ext" in parts:
		drifter_ext.exterior(m, s, c)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			rally.wheel(m, np.array(q), r, w, f, i, rim, r * .585, 0xd8322b)
	if "inside" in parts:
		drifter_inside.inside(m, s, c, rg)
	if "driver" in parts:
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
		if p.name.startswith(SMALL):
			p.lod |= 1
	return m, s, c, rg


def decals():
	"""What is printed on the paint (racer.py decals)."""
	import atlas as a
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, .175, .705, .300, a.ROUNDEL, .7, .93), d(1, 0, 1.600, .25, a.ROUNDEL, .5, 1.0), d(2, 0, -.98, .36, a.ROUNDEL, 1.2),
		d(0, 1.305, .7600, .19, a.WORDMARK_DARK, .9), d(0, -1.250, .8300, .19, a.WORDMARK_DARK, .9),
		d(0, -.30, .400, .20, a.TYRES, .7, .93), d(0, .47, .800, .17, a.OIL, .7, .93),
		d(1, -.60, 1.18, .07, a.ESTOP, .5, 1.05), d(1, -.52, 1.18, .07, a.KILL, .5, 1.05),
		d(1, .47, 1.72, .09, a.TOW, .5, 1.0), d(0, .56, .895, .07, a.CHECK, .7, .93), d(0, -1.640, 1.075, .08, a.FUEL, .5, .93)]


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
	add("carbon", names=["wing.post", "wing.main", "wing.upper", "under.floor", "dam.lip", "tail.tray", "tail.fin", "trim.skirt"], eps=.008)
	add("accent", names=["flap.flap", "roof.vent"])
	add("carbon", names=["pod.face"])
	add("paint", names=["body.skin", "body.nose", "body.tail", "pod.cowl"], eps=.005)
	add("carbon", names=["cage.tube"])
	add("helmet", 0x1f6f69, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0xff9f1c, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("glass", names=["window.side.glass", "window.screen.glass", "window.rear.glass"])
	add("paint", names=["body.flare", "wing.end", "mirror.shell"])
	add("accent", names=["trim.stripe"])
	add("head", names=["pod.lamp.shell"])
	add("metal", 0xb01010, names=["tail.glass"])
	return out


FAR_SKIP = ("wheel", "nose.slat", "nose.box", "nose.housing", "nose.unit", "nose.line", "dam.duct", "dam.bar", "dam.blade", "dam.mesh", "dam.core", "dam.tow", "tail.lamp", "tail.glass", "tail.middle", "tail.box", "tail.slat", "tail.tow", "tail.fin",
	"shell", "cowl", "cabin.head", "window", "dash.dial", "dash.trip", "dash.vent", "mirror.inside", "wing.bolt", "hub", "arm", "pod.lamp.leg", "pod.lamp.rib", "under.guard", "small", "flap.bolt", "spare", "flare")


def coarse(m, s):
	"""The car from 15 m on (bake.py far): its big skins cut again with fewer triangles, all the rest thinned part by part."""
	import bake
	import surf
	c = qb.Cuts(s)
	nose, tail = qb.nose_skin(), qb.tail_skin()
	F = lambda b, o, back=False: b.front(densify(o, .1), back=back)
	for bit, k in ((bake.FAR, 1.0), (bake.FARTHER, 2.6)):
		kw = dict(flange=None, tol=.0025 * k, hmin=.03 * k, hmax=.24 * k, edge_tol=.002 * k, edge_hmax=.14 * k, kind=PAINT)
		for p in surf.trim(s, holes=c.arch_f + c.arch_r + c.windows() + [c.cowl], name="body.far", **kw) + sum([surf.trim(b, name="body.far", **kw) for b in (nose, tail)], []):
			m.add(p, lod=bit)
		def patch(b, uv, kind, col, lift, name):
			m.add(surf.trim(b, only=uv, offset=lift, **{**kw, "kind": kind, "col": col}, name=name), lod=bit)
		for f in qb.flares(s, 16 if bit == bake.FAR else 10):
			for sx in (1, -1):
				m.add(f.part(sx, coarse=True, name="body.far"), lod=bit)
		patch(s, c.cowl, SATIN, 0x0e0f11, -.002, "cowl.far")
		for v in c.vents:
			patch(s, v, SATIN, 0x0e0f11, .003, "cowl.far")
		patch(nose, F(nose, [(-.405, .262), (.405, .262), (.462, .505), (-.462, .505)]), MATTE, 0x0c0d0f, .003, "nose.far")
		patch(nose, F(nose, [(-.352, .700), (-.330, .640), (.330, .640), (.352, .700)]), MATTE, 0x0c0d0f, .003, "nose.far")
		for sx in (1, -1):
			patch(nose, F(nose, [(sx * .565, .285), (sx * .715, .310), (sx * .735, .480), (sx * .545, .505)]), MATTE, 0x0c0d0f, .003, "nose.far")
		for q in qb.lamps(nose):
			patch(nose, q, HEAD, 0xdfe4ea, .003, "nose.far")
		patch(tail, F(tail, [(-.432, .860), (.432, .860), (.427, .925), (-.427, .925)], True), GLOSS, 0x0c0d0f, .003, "tail.far")
		for q in qb.tail_lamps(tail):
			patch(tail, q, TAIL, 0x500404, .004, "tail.far")
		for i, (q, r, w, f) in enumerate(WHEELS):
			rally.far_wheel(m, np.array(q), r, w, i, r * .585, bit, 12, GOLD, 20 if bit == bake.FAR else 14, wide=.42, hub=.30)
	inside = dict.fromkeys(("dash", "seat", "cabin", "door", "swheel", "driver", "under", "well"), .30)
	bake.far(m, 9500, 3700, skip=FAR_SKIP, given=("body.skin", "body.nose", "body.tail", "body.flare"), weight={**inside, "pod": 1.2, "helmet": .6, "cage": .5, "tail": .8})


def fleet(m, s):
	"""The AI fleet's thousand triangles (racer.py fleet)."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	hold = [rally.arch_hole(s, x, q, .45, .43, .2065) for x in (1, -1) for q in (qb.FRONT, qb.REAR)]
	c = qb.Cuts(s)
	sk = surf.trim(s, holes=hold + [c.screen, c.rear] + c.sides, flange=None, tol=.008, hmin=.10, hmax=.40, edge_tol=.010, edge_hmax=.3, kind=PAINT)
	fl = [decimate(p, 40) for p in m.parts if p.name == "body.flare"]
	paint = merge(sk + fl + [decimate(keep([n]), k) for n, k in (("body.nose", 60), ("body.tail", 50), ("pod.cowl", 24), ("wing.main", 12), ("wing.end", 24))])
	glass = [surf.trim(s, only=w, flange=None, tol=.01, hmin=.15, hmax=.5, edge_tol=.01, edge_hmax=.3, kind=MATTE)[0] for w in c.windows()]
	dark = glass + [decimate(keep([n]), k) for n, k in (("under.floor", 12), ("pod.lamp.shell", 56), ("pod.face", 10), ("dam.lip", 16), ("wing.upper", 12), ("tail.tray", 16), ("well.liner", 60), ("mirror.arm", 12), ("flap.", 24))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/drifter"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	print("box", lo.round(3), hi.round(3))
	fl = fleet(m, s)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": GOLD}
	coarse(m, s)
	print("far", [sum(len(p.T) for p in m.parts if p.lod & b) for b in (4, 8)], "%.0f s" % (time.time() - t), flush=True)
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": False, "stripe": 0.0, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi], "small": True}, fl)
	print("%.0f s" % (time.time() - t))

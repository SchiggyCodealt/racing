"""quadra.py: builds the Quadra, a square rally coupe.   /opt/bpyenv/bin/python tools/real/car/quadra.py [out folder]
README.md in this folder has the whole way from here to assets/real/cars/quadra.res."""
import math
import sys
import numpy as np
from lib import *
import quadra_body as qb
import quadra_ext
import quadra_inside
import rally
import driver
from rally import densify

WHEELS = [((.843, .35, 1.276), .35, .27, True), ((-.843, .35, 1.276), .35, .27, True), ((.843, .35, -1.221), .35, .27, False), ((-.843, .35, -1.221), .35, .27, False)]
NOZZLES = [((.48, .292, -2.185), .042)]
LAMPS = [(.626, .658, 2.10), (-.626, .658, 2.10)] # where the headlights' light starts
BONNET = (0, 1.000, .830) # the bonnet camera's place
# where the upgrades' pieces go (docs/3d-cars.md "Mounts")
MOUNTS = {"blower": [.858, 1.52, 1.0, .11], "bottles": [[.30, .975, -1.30, 0.0, 0.0], [.14, .975, -1.30, 0.0, 0.0]], "skirt": [.865, .235, -.62, .66],
	"wing": {"at": [1.290, -1.86], "span": 1.38, "chord": .28, "side": [.700, 1.165, -2.12, -1.84]},
	"coils": [[.60, .70, 1.256, .70, .40, 1.276], [.62, .70, -1.241, .70, .40, -1.221]], "exhaust": "one round pipe, 9 cm wide, on the left under the bumper, burnt steel"}
WHITE = 0xf2f2ee

# parts whose triangles pack_car.gd may halve (soft, dark or tiny things)
THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"wheel.window", "tail.", "small", "switch", "kit", "pedal", "seat", "dash", "lamp", "mirror", "under", "well", "cabin", "door", "cage", "window.wire", "wiper", "flap", "exhaust", "cowl", "lever", "nose", "dam", "bumper")

# the little things that the coarser levels leave out
SMALL = ("switch", "pedal", "kit", "lever", "dash.vent", "dash.fuse", "dash.knob", "dash.kill", "dash.lamp", "dash.stalk", "seat.mount", "seat.slot", "under.exhaust", "under.axle", "under.silencer", "wheel.bobbin", "wheel.piston",
	"wheel.valve", "wheel.barrel", "small.pin", "small.lock", "driver.adjuster", "driver.buckle", "helmet.vent", "helmet.pivot", "helmet.post", "helmet.scoop", "swheel.bolt", "swheel.hole", "arm.boot", "arm.ball", "hub.snout",
	"cage.pad", "door.latch", "door.pull", "door.pocket", "nose.bar", "dam.hosemesh", "trim.gutter", "trim.belt", "window.side.seal", "window.wire", "flap.strip", "tail.lock", "tail.platelamp")


def _extra(k):
	"""The Quadra's own signs in the atlas' free region: five instrument faces, the plates, the counter."""
	d, S, text, bold, semi = (k[q] for q in ("draw", "S", "text", "bold", "semi"))
	WH, RED, GREY = (236, 236, 230), (214, 40, 30), (150, 152, 156)
	def face(i, name, unit, marks, red=None, minor=4, size=20):
		cx, cy, R = 1024 + 79 + i * 150, 546, 74
		d.rectangle(((cx - 75) * S, (cy - 90) * S, (cx + 75) * S, (cy + 90) * S), fill=(11, 12, 14, 255))
		n = len(marks) - 1
		if red is not None: # the red field
			d.arc(((cx - R + 5) * S, (cy - R + 5) * S, (cx + R - 5) * S, (cy + R - 5) * S), -225 + 270 * red, 45, fill=RED + (255,), width=6 * S)
		for j in range(n * minor + 1):
			a = math.radians(-135 + 270 * j / (n * minor))
			big = j % minor == 0
			r0, r1 = R - (17 if big else 11), R - 5
			d.line([((cx + math.sin(a) * r0) * S, (cy - math.cos(a) * r0) * S), ((cx + math.sin(a) * r1) * S, (cy - math.cos(a) * r1) * S)], fill=WH + (255,), width=int((3 if big else 1.6) * S))
			if big:
				text(cx + math.sin(a) * (R - 29), cy - math.cos(a) * (R - 29), marks[j // minor], bold(size), WH)
		text(cx, cy + 26, name, bold(15), WH)
		text(cx, cy + 41, unit, semi(9), GREY)
	face(0, "REVS", "x 1000", [str(q) for q in range(10)], .84, 2, 22)
	face(1, "KM/H", "TRACK RUSH", [str(q) for q in range(0, 261, 20)], None, 2, 14)
	face(2, "BOOST", "bar", ["-1", "0", "1", "2"], .80, 4, 26)
	face(3, "OIL", "bar", ["0", "2", "4", "6", "8"], None, 2, 26)
	face(4, "WATER", "°C", ["40", "60", "80", "100", "120"], .80, 2, 22)
	x0, y0, x1, y1 = 1780, 458, 2040, 514 # the plate
	d.rectangle((x0 * S, y0 * S, x1 * S, y1 * S), fill=(236, 236, 230, 255))
	d.rectangle(((x0 + 3) * S, (y0 + 3) * S, (x1 - 3) * S, (y1 - 3) * S), outline=(20, 20, 22, 255), width=2 * S)
	text((x0 + x1) / 2, (y0 + y1) / 2, "TR 08 QDR", bold(48), (20, 20, 22), stretch=1.05)
	k["under"]((1780 / 2048, 2040 / 2048, 518 / 1024, 574 / 1024), WH)
	text((x0 + x1) / 2, 546, "QUADRA", bold(56), WH, stretch=1.45)
	y0 = 578 # the co-driver's counter
	d.rectangle((x0 * S, y0 * S, x1 * S, (y0 + 56) * S), fill=(14, 15, 17, 255))
	for i, (s, n) in enumerate((("012.84", "TOTAL"), ("03.61", "STAGE"))):
		d.rectangle(((x0 + 8 + i * 126) * S, (y0 + 16) * S, (x0 + 126 + i * 126) * S, (y0 + 50) * S), fill=(44, 8, 6, 255))
		text(x0 + 67 + i * 126, y0 + 33, s, bold(34), (255, 74, 40), stretch=1.05)
		text(x0 + 67 + i * 126, y0 + 8, n, semi(10), GREY)


ATLAS = {"number": "8", "tyre": "GRAVEL 80", "size": "205/65 R15   MEDIUM", "shell": (244, 244, 240), "lower": (32, 34, 38), "band": (242, 183, 5), "line": (32, 34, 38), "pattern": "halves", "letters": (244, 244, 240), "extra": _extra}
LOOK = {"suit": 0xeeeeea, "suit2": 0xf2b705, "trim": 0x1b1c20, "boots": 0x1b1c20, "gloves": 0x26282c, "palms": 0x101113, "belts": 0xd9a406, "sunstrip": 0xf2b705, "helmet_dark": 0x202226}


def rim(W, rr, side):
	"""White cast wheels: eight windows, a dished middle, five nuts."""
	f = lambda r: np.interp(r, [0, .034, .060, .078, .105, .165, rr - .010], [-.062, -.062, -.060, -.050, -.034, -.030, -.040])
	win = [rally.ring_window(.098, .171, (i + .5) / 8 * 2 * math.pi, .017, .033, .010) for i in range(8)]
	out = rally.window_rim(W, rr, WHITE, win, f)
	x = W / 2
	out += rally.lugs(x - .0595, .0465, 5)
	cap = lathe([(x - .040, 0), (x - .040, .018), (x - .043, .024), (x - .062, .026)], 24, "x", kind=SATIN, col=0x141517, name="wheel.cap", angle=50)
	if cap.N[:, 0].mean() < 0:
		cap.flip()
	out.append(cap)
	a = 1.2
	out.append(tube([(x - .040, math.sin(a) * (rr - .016), math.cos(a) * (rr - .016)), (x - .020, math.sin(a) * (rr - .034), math.cos(a) * (rr - .034))], .0035, 6, kind=METAL, col=0x9a9da3, name="wheel.valve"))
	return out


def rigged():
	return rally.rig((.29, .440, -.24), .24, (.29, .815, .135), .36, WHEELS, .170, look=LOOK)


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s = qb.skin()
	c = qb.Cuts(s)
	rg = rigged()
	if "ext" in parts:
		quadra_ext.exterior(m, s, c)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			rally.wheel(m, np.array(q), r, w, f, i, rim, r * .59, 0x26282d)
	if "inside" in parts:
		quadra_inside.inside(m, s, c, rg)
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
		d(0, .02, .712, .295, a.ROUNDEL, .7, .93), d(1, 0, 1.60, .30, a.ROUNDEL, .5, 1.0), d(2, 0, -.72, .34, a.ROUNDEL, 1.2),
		d(0, 1.276, .7665, .16, a.WORDMARK_DARK, .9), d(0, -1.221, .7765, .16, a.WORDMARK_DARK, .9),
		d(0, .425, .640, .20, a.TYRES, .7, .93), d(0, -.385, .640, .20, a.OIL, .7, .93),
		d(1, -.52, .98, .07, a.ESTOP, .5, 1.0), d(1, -.44, .98, .07, a.KILL, .5, 1.0), d(2, .33, -1.92, .28, a.WORDMARK_DARK, .9, 1.02),
		d(1, .40, 2.00, .09, a.TOW, .5, 1.0), d(0, .52, .865, .07, a.CHECK, .7, .93), d(0, -1.900, .800, .09, a.FUEL, .7, .93)]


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
	add("carbon", names=["wing.post", "wing.main", "wing.lip", "under.floor", "dam.lip", "bumper"], eps=.008)
	add("accent", names=["flap.flap", "roof.vent"])
	add("paint", names=["body.skin", "body.nose", "body.dam", "body.tail", "body.valance"], eps=.005)
	add("carbon", names=["cage.tube"])
	add("helmet", 0xeeeeea, names=["driver.upper", "driver.torso"], eps=.012)
	add("helmet", 0xf4f4f0, names=["helmet.shell"])
	add("helmet", 0x10161f, names=["helmet.visor"])
	add("glass", names=["window.side.glass", "window.screen.glass", "window.rear.glass"])
	add("paint", names=["body.flare", "wing.end"])
	add("accent", names=["trim.stripe"])
	add("carbon", names=["trim.rub", "mirror.shell"])
	add("head", names=["lamp.rally.shell"])
	add("metal", 0xb01010, names=["tail.lamp"])
	return out


def coarse(m, s):
	"""The car from 15 m on (bake.py far): its big skins cut again with fewer triangles, all the rest thinned part by part."""
	import bake
	import surf
	import quadra_ext as qe
	c = qb.Cuts(s)
	for bit, k in ((bake.FAR, 1.0), (bake.FARTHER, 2.6)):
		kw = dict(flange=None, tol=.0025 * k, hmin=.03 * k, hmax=.24 * k, edge_tol=.002 * k, edge_hmax=.14 * k, kind=PAINT)
		for p in surf.trim(s, holes=c.arch_f + c.arch_r + c.windows() + [c.cowl], name="body.far", **kw) + sum([surf.trim(b, name="body.far", **kw) for b in (qb.nose_skin(), qb.tail_skin(), qb.dam_skin(), qb.valance_skin())], []):
			p.lod = bit
			m.add(p)
		q = surf.trim(s, only=c.cowl, offset=-.002, **{**kw, "kind": SATIN, "col": 0x0e0f11}, name="cowl.far")
		m.add(q, lod=bit)
		# (the grille and the tail's panel lie on the uncut skins)
		b = qb.nose_skin()
		h = b.front(densify([(-.735, .594), (.735, .594), (.735, .722), (-.735, .722)], .1))
		m.add(surf.trim(b, only=h, offset=.002, **{**kw, "kind": MATTE, "col": 0x0c0d0f}, name="nose.far"), lod=bit)
		b = qb.tail_skin()
		h = b.front(densify([(-.735, .640), (.735, .640), (.735, .800), (-.735, .800)], .1), back=True)
		m.add(surf.trim(b, only=h, offset=.002, **{**kw, "kind": SATIN, "col": 0x0f1012}, name="tail.far"), lod=bit)
		for sx in (1, -1):
			for x, w, kind, col in ((.662, .118, GLOSS, 0xd9660a), (.465, .240, TAIL, 0x500404), (.309, .072, GLOSS, 0xe6e4de)):
				x *= sx
				h = b.front([(x - w / 2, .653), (x + w / 2, .653), (x + w / 2, .787), (x - w / 2, .787)], back=True)
				m.add(surf.trim(b, only=h, offset=.008, **{**kw, "kind": kind, "col": col}, name="tail.far"), lod=bit)
		for i, (q, r, w, f) in enumerate(WHEELS):
			rally.far_wheel(m, np.array(q), r, w, i, r * .59, bit, 8, WHITE, 20 if bit == bake.FAR else 14)
	inside = dict.fromkeys(("dash", "seat", "cabin", "door", "swheel", "driver", "under", "well", "arm", "hub"), .30)
	bake.far(m, 9500, 3600, skip=("wheel", "nose.slat", "nose.bar", "nose.box", "tail.box", "tail.lamp", "tail.amber", "tail.white", "tail.tow", "dam.tow", "shell", "cowl", "dam.duct", "dam.hose", "cabin.head", "window", "body.slat",
		"dash.dial", "dash.trip", "mirror.inside", "wing.bolt", "hub", "arm", "lamp.rally.leg", "under.guard", "small", "flap.bolt"), given=("body.skin", "body.nose", "body.tail", "body.dam", "body.valance"),
		weight={**inside, "lamp": 1.2, "helmet": .6, "cage": .5, "body.flare": 1.2, "tail": .8})


def fleet(m, s):
	"""The AI fleet's thousand triangles (racer.py fleet)."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	hold = [surf_hole for x in (1, -1) for surf_hole in (rally.arch_hole(s, x, qb.FRONT, .43, .41, .2235), rally.arch_hole(s, x, qb.REAR, .43, .41, .2235))]
	c = qb.Cuts(s)
	sk = surf.trim(s, holes=hold + [c.screen, c.rear] + c.sides, flange=None, tol=.008, hmin=.10, hmax=.40, edge_tol=.010, edge_hmax=.3, kind=PAINT)
	fl = [decimate(p, 40) for p in m.parts if p.name == "body.flare"]
	paint = merge(sk + fl + [decimate(keep([n]), k) for n, k in (("body.nose", 40), ("body.dam", 40), ("body.tail", 30), ("body.valance", 24), ("wing.main", 12), ("wing.end", 24))])
	glass = [surf.trim(s, only=w, flange=None, tol=.01, hmin=.15, hmax=.5, edge_tol=.01, edge_hmax=.3, kind=MATTE)[0] for w in c.windows()]
	dark = glass + [decimate(keep([n]), k) for n, k in (("bumper.front", 40), ("bumper.rear", 36), ("under.floor", 12), ("nose.box", 12), ("lamp.rally.shell", 64), ("dam.lip", 16), ("well.liner", 60), ("mirror.shell", 30), ("flap.", 24))]
	return {"fleet_paint": paint, "fleet_dark": merge(dark)}


if __name__ == "__main__":
	import bake
	import time
	t = time.time()
	out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/quadra"
	m, s, c, rg = build()
	print(m.report(), "%.0f s" % (time.time() - t), flush=True)
	lo = np.min([p.P.min(0) for p in m.parts], 0)
	hi = np.max([p.P.max(0) for p in m.parts], 0)
	print("box", lo.round(3), hi.round(3))
	fl = fleet(m, s)
	pr = {"parts": side_view(m), "wheels": [{"z": q[2], "y": q[1], "r": r} for q, r, w, f in WHEELS[::2]], "rim": WHITE}
	coarse(m, s)
	print("far", [sum(len(p.T) for p in m.parts if p.lod & b) for b in (4, 8)], "%.0f s" % (time.time() - t), flush=True)
	bake.save(m, out, {**rg, "nozzles": NOZZLES, "lamps": LAMPS, "open": False, "stripe": 0.0, "bonnet": BONNET, "mounts": MOUNTS}, {"profile": pr, "decals": decals(), "box": [lo, hi], "small": True}, fl)
	print("%.0f s" % (time.time() - t))

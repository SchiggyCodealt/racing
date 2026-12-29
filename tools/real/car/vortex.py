"""vortex.py: builds the Vortex.   /opt/bpyenv/bin/python tools/real/car/vortex.py [out folder]   (docs/3d-cars.md, README.md)"""
import math
import sys
import numpy as np
from lib import *
import vortex_body as vb
import vortex_ext
import thunder_kit as kit
import rig
import driver

WHEELS = vb.WHEELS
NOZZLES = [((.105, .565, -2.555), .056), ((-.105, .565, -2.555), .056)]
LAMPS = [(.79, .45, 2.13), (-.79, .45, 2.13)]
BONNET = (0, .720, 1.05)
RIM = 0x1d1f23
FAR_WHEEL = dict(col=0x33363c, spokes=10)


def draw_signs(t):
	"""The Vortex's own signs in the atlas' free region (vortex_ext.atlas_sign): the swirl, its name, a row of arrows, V12, the driver's name."""
	S, d, text, bold = t["S"], t["draw"], t["text"], t["bold"]
	x0, y0 = 1024, 456
	white, ink, orange = (244, 244, 242), (17, 17, 19), (255, 120, 30)
	t["under"](t["region"], white)
	cx, cy = x0 + 90, y0 + 90
	d.ellipse([(cx - 84) * S, (cy - 84) * S, (cx + 84) * S, (cy + 84) * S], fill=ink + (255,), outline=(170, 174, 182, 255), width=6 * S)
	for k in range(3): # three arms that wind in
		a, b = [], []
		for i in range(40):
			u = i / 39
			g = k * 2 * math.pi / 3 + u * 3.4
			r = 70 * (1 - u) ** .8 + 5
			w = 15 * math.sin(min(1, u * 1.25 + .06) * math.pi) + 1.5
			a.append(((cx + (r + w / 2) * math.cos(g)) * S, (cy + (r + w / 2) * math.sin(g)) * S))
			b.append(((cx + (r - w / 2) * math.cos(g)) * S, (cy + (r - w / 2) * math.sin(g)) * S))
		d.polygon(a + b[::-1], fill=orange + (255,))
	text(x0 + 412, y0 + 48, "VORTEX", bold(92), white, skew=.18, stretch=1.62)
	for i in range(9):
		a = x0 + 196 + i * 48
		w = 30 - i * 2.4
		d.polygon([((a + p) * S, (y0 + q) * S) for p, q in ((0, 100), (w, 100), (w + 22, 136), (w, 172), (0, 172), (22, 136))], fill=white + (255,))
	text(x0 + 736, y0 + 48, "V12", bold(92), orange, skew=.18, stretch=1.25)
	text(x0 + 832, y0 + 116, "TRACK RUSH RACING", bold(34), white, stretch=1.2)


ATLAS = {"number": "6", "tyre": "HYPER SLICK", "size": "330/65 R19   SOFT", "shell": (20, 21, 26), "lower": (255, 107, 26), "band": (244, 244, 242), "line": (255, 107, 26), "pattern": "arrow",
	"letters": (17, 17, 19), "disc": (17, 17, 19), "digits": (244, 244, 242), "extra": draw_signs}
LOOK = {"suit": 0x34363e, "suit2": 0xff6b1a, "trim": 0x111216, "boots": 0x17181b, "gloves": 0xff6b1a, "palms": 0x17181b, "belts": 0xff6b1a, "sunstrip": 0xff6b1a, "helmet_dark": 0x17181b}

THIN = ("driver", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston", "wheel.nut", "wheel.rim", "tail", "wing", "small", "switch", "kit", "pedal", "seat", "dash", "lamp", "swheel.button", "mirror", "well",
	"floor", "diffuser", "front", "flank", "exhaust", "cage", "cabin", "door", "engine", "body.louvre", "body.gill", "wiper", "cover.edge", "roof")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s = vb.skin()
	c = vb.Cuts(s)
	if "ext" in parts:
		vortex_ext.exterior(m, s, c)
	if "wheels" in parts:
		vortex_ext.car_wheels(m)
	rg = rig.make((0, .225, .06), .60, (0, .628, .235), .36, WHEELS, look=LOOK)
	kit.elbows(rg, (.35, -.92, -.05), (-.35, -.92, -.05))
	if "inside" in parts:
		import vortex_inside
		vortex_inside.inside(m, s, c, rg)
	if "driver" in parts:
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, s, c, rg


# where the upgrades' pieces go (docs/3d-cars.md "Mounts")
MOUNTS = {"blower": [.800, -1.05, 1.0, 0.0], "bottles": [[.46, .735, -1.50, 0.0, 0.0], [.44, .735, -1.95, 0.0, 0.0]], "skirt": [1.075, .098, -1.05, 1.06],
	"wing": {"at": [1.165, -2.16], "span": 1.90, "chord": .30, "side": [.957, 1.155, -2.545, -2.12], "bone": 16, "posts": [[.62, 1.08, -2.24]]},
	"coils": [[.60, .60, 1.45, .70, .32, 1.49], [.645, .68, -1.48, .69, .36, -1.52]],
	"exhaust": "two big round pipes side by side in a carbon plate high in the middle of the tail, radius .062 at (+-.105, .565, -2.555), blued"}


def decals():
	"""What is printed on the paint (racer.decals): [centre and half size, the atlas' region, where]."""
	import atlas as a
	from vortex_ext import atlas_sign
	def d(mode, c, d_, w, region, lo=0.0, hi=9.0):
		h = w * (region[3] - region[2]) * a.H / ((region[1] - region[0]) * a.W)
		return [[c, d_, w / 2, h / 2], list(region), [mode, lo, hi, 0]]
	return [
		d(0, .085, .440, .27, a.ROUNDEL, .7), d(1, 0, 1.98, .27, a.ROUNDEL, .2, .7),
		d(0, .545, .440, .42, a.WORDMARK, .7), d(0, .545, .375, .36, atlas_sign("arrows"), .7), d(0, -.29, .400, .24, a.TYRES, .7), d(0, 1.03, .455, .15, a.OIL, .8),
	 d(0, -.28, .345, .26, atlas_sign("driver"), .7),
		d(2, .565, -1.12, .085, a.FUEL, .5), d(2, -.60, .86, .055, a.ESTOP, .4), d(2, -.60, .78, .055, a.KILL, .4), d(0, -.445, .575, .09, a.CHECK, .7)]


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
	add("carbon", names=["wing.pylon", "wing.main"])
	add("carbon", names=["floor", "diffuser", "front.canard"], eps=.008)
	add("paint", names=["roof.fin"])
	add("accent", names=["roof.scoop"])
	add("glass", names=["window.glass", "screen.glass"])
	add("paint", names=["body.skin"], eps=.005)
	add("glass", names=["window.glass"])
	add("carbon", names=["body.gill", "flank.duct", "flank.blade", "mirror"])
	add("accent", names=["wing.end"])
	add("head", names=["lamp.lens"])
	add("metal", 0xb01010, names=["tail.blade", "tail.block"])
	return out


def fleet(m, s, c):
	"""The AI fleet's thousand triangles: a coarse skin, the glass and the dark rest."""
	import surf
	keep = lambda names: merge([p for p in m.parts if any(p.name.startswith(n) for n in names)])
	arches = [f(s, x) for f in (vb.arch_f, vb.arch_r) for x in (1, -1)]
	win = c.windows() + [c.engine] + c.intake
	sk = surf.trim(s, holes=arches + win, flange=None, tol=.008, hmin=.10, hmax=.40, edge_tol=.008, edge_hmax=.25, kind=PAINT)
	gl = [q for w in win for q in surf.trim(s, only=w, flange=None, tol=.02, hmin=.2, hmax=.5, edge_tol=.008, edge_hmax=.25, kind=GLOSS, offset=-.004)]
	fin = [decimate(keep(["roof.fin"]), 30)]
	dark = [decimate(keep([n]), k) for n, k in (("floor.splitter", 50), ("floor.main", 24), ("floor.skirt", 36), ("floor.valance", 36), ("diffuser.under", 16), ("wing.main", 20), ("wing.end", 24), ("wing.pylon", 40), ("roof.scoop", 50), ("flank.blade", 24), ("tail.valance", 16))]
	return {"fleet_paint": merge(sk + fin), "fleet_dark": merge(gl + dark)}


def light(m, s, c):
	"""The model for low graphics."""
	q = kit.low_model(m, s, c.holes(), [], {"engine": 90, "roof": 160, "flank": 120, "door": 50, "cover": 100})
	kit.low_tyre(q, WHEELS)
	print("low:", q.report())
	return q


if __name__ == "__main__":
	import thunder
	thunder.main(__import__("vortex"), "vortex", sys.argv[1] if len(sys.argv) > 1 else "/tmp/car/vortex", {"open": False, "stripe": 0, "roof": 1.042, "flap": vortex_ext.PIVOT})

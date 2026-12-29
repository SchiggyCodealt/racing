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
BONNET = (0, .915, .47)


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
	"floor", "diffuser", "front", "exhaust", "cage", "cabin", "door", "window.scoop")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s = tb.skin()
	c = tb.Cuts(s)
	if "ext" in parts:
		thunder_ext.exterior(m, s, c)
	if "wheels" in parts:
		thunder_ext.car_wheels(m)
	rg = rig.make((.34, .30, -.50), .43, (.34, .735, -.245), .30, WHEELS, look=LOOK)
	if "inside" in parts:
		import thunder_inside
		thunder_inside.inside(m, s, c, rg)
	if "driver" in parts:
		driver.driver(m, rg)
	for p in m.parts:
		if p.name.startswith(THIN) and p.kind != TAIL:
			p.lod |= 2
	return m, s, c, rg

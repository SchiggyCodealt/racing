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


ATLAS = {"number": "24", "tyre": "LE MANS 24", "size": "310/71 R18   MEDIUM", "disc": (198, 244, 50), "digits": (17, 17, 19),
	"shell": (198, 244, 50), "lower": (28, 30, 35), "band": (28, 30, 35), "line": (243, 243, 243), "pattern": "halves", "letters": (198, 244, 50),
	"tyre_band": (242, 196, 40), "tyres_ink": (236, 238, 240), "oil_ink": (198, 244, 50), "extra": _extra}

THIN = ("driver.torso", "driver.leg", "driver.boot", "driver.lower", "driver.upper", "driver.hans", "shell", "arm", "hub", "wheel.disc", "wheel.barrel", "wheel.caliper", "wheel.bobbin", "wheel.piston",
	"tail", "wing.neck", "small", "switch", "kit", "tub", "pedal", "seat", "dash", "lamp", "swheel.button", "mirror", "chassis", "pod", "floor", "diffuser", "front", "exhaust", "cabin", "wiper", "well")


def build(parts=("ext", "wheels", "inside", "driver")):
	m = Model()
	s, c = sb.body(), sb.cab()
	k = sb.Cuts(s, c)
	if "ext" in parts:
		sarthe_ext.exterior(m, s, c, k)
	if "wheels" in parts:
		for i, (q, r, w, f) in enumerate(WHEELS):
			sarthe_ext.wheel(m, np.array(q), r, w, f, i)
	rg = rig.make((0, .235, -.11), .62, (0, .605, .170), .22, WHEELS, knee=(.110, .225, .43), ankle=(.090, .090, .890), look=LOOK)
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

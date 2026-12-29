"""quadra.py: builds the Quadra, a square rally coupe.   /opt/bpyenv/bin/python tools/real/car/quadra.py [out folder]
README.md in this folder has the whole way from here to assets/real/cars/quadra.res."""
import math
import sys
import numpy as np
from lib import *
import quadra_body as qb
import quadra_ext
import rally

WHEELS = [((.843, .35, 1.276), .35, .27, True), ((-.843, .35, 1.276), .35, .27, True), ((.843, .35, -1.221), .35, .27, False), ((-.843, .35, -1.221), .35, .27, False)]
WHITE = 0xf2f2ee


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
	return rally.rig((.29, .43, -.24), .24, (.29, .815, .135), .36, WHEELS, .170)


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
	return m, s, c, rg

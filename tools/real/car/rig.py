"""rig.py: where the driver and the moving parts of a car are (as world/car_build.gd _rig, saved with the car as JSON)."""
import math
import numpy as np
from lib import norm

UPPER_ARM, FOREARM, SHOULDER_UP, SHOULDER_W, HEAD_UP, WHEEL_R = .29, .30, .46, .20, .72, .135


def ik(s, t, a, b, pole):
	v = t - s
	dist = np.linalg.norm(v)
	d_ = v / dist
	d = np.clip(dist, abs(a - b) + 1e-3, a + b - 1e-3)
	x = (a * a - b * b + d * d) / (2 * d)
	h = math.sqrt(max(0, a * a - x * x))
	p = norm(pole - d_ * (pole @ d_))
	return s + d_ * x + p * h


def make(hip, lean, wheel_c, tilt, wheels, eye=(0, .02, .085), **more):
	hip, wc = np.array(hip, float), np.array(wheel_c, float)
	u = np.array([0, math.cos(lean), -math.sin(lean)])
	f = np.array([0, math.sin(lean), math.cos(lean)])
	X = np.array([1.0, 0, 0])
	wb = np.stack([X, [0, math.cos(tilt), math.sin(tilt)], [0, -math.sin(tilt), math.cos(tilt)]], 1)
	sh = [hip + u * SHOULDER_UP + X * SHOULDER_W, hip + u * SHOULDER_UP - X * SHOULDER_W]
	hd = [wc + wb[:, 0] * WHEEL_R, wc - wb[:, 0] * WHEEL_R]
	poles = [norm(np.array([.55, -.8, -.1])), norm(np.array([-.55, -.8, -.1]))]
	el = [ik(sh[i], hd[i], UPPER_ARM, FOREARM, poles[i]) for i in range(2)]
	head = hip + u * HEAD_UP + f * .03
	return {"hip": hip, "u": u, "f": f, "lean": lean, "neck": hip + u * .58, "head": head, "shoulders": sh, "elbows": el, "hands": hd, "poles": poles,
		"wheel_c": wc, "wheel_basis": wb, "eye": head + np.array(eye), "wheels": [{"c": np.array(c, float), "r": r, "w": w, "front": fr} for c, r, w, fr in wheels], **more}

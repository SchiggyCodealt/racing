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


def build(parts=("ext",)):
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
	return m, s, c

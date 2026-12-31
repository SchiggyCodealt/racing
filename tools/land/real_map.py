"""real_map.py (v8.4): what the tools of the real circuits (real.py, real_edges.py) share: the trimmed map (tools/site/raw/, made by tools/site/extract.py), the
height model, and shapes painted on a grid. Everything is in the site's frame: x east, z south (m), heights in m above the sea less the site's `zero`.
"""
import gzip
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

import lib

sys.path.insert(0, os.path.join(lib.ROOT, "tools", "site"))
from circuits import Dem  # noqa: E402

REAL = lib.REAL
_raw = {}

GRASS = {"managed/grass", "agriculture/meadow", "agriculture/farmland", "park/park", "golf/rough", "golf/fairway", "golf/green", "golf/tee", "golf/golf_course", "grass/grass", "grass/grassland",
         "recreation/recreation_ground", "park/village_green", "horticulture/garden", "recreation/pitch", "horticulture/allotments"}
WOODS = {"forest/wood", "forest/forest"}
SCRUB = {"shrub/scrub", "shrub/heath", "shrub/shrub"}
STONES = {"sand/sand", "rock/shingle"}


def raw(tid):
    if tid not in _raw:
        with gzip.open(os.path.join(lib.ROOT, "tools", "site", "raw", tid + ".json.gz")) as f:
            _raw[tid] = json.loads(f.read())
    return _raw[tid]


def info(tid):
    """road.json: origin, zero, corners"""
    return lib.read(lib.site(tid, "road.json"))


def gravel(tid):
    """the gravel traps: rings"""
    r = raw(tid)
    a = [o["line"] for o in r["osm"] if o["tags"].get("natural") in ("sand", "shingle") and len(o["line"]) > 3]
    return a + [o["ring"] for o in r["land"] if o["k"] in STONES and "ring" in o]


def area(ring):
    a = np.asarray(ring, float)
    return abs(np.dot(a[:, 0], np.roll(a[:, 1], 1)) - np.dot(a[:, 1], np.roll(a[:, 0], 1))) / 2


class Paint:
    """shapes on a grid of `res` m from (x0, z0), w x h pixels: 0 .. 255 where a shape lies"""

    def __init__(self, x0, z0, x1, z1, res):
        self.x0, self.z0, self.res = x0, z0, res
        self.w, self.h = int(np.ceil((x1 - x0) / res)) + 1, int(np.ceil((z1 - z0) / res)) + 1

    def px(self, line):
        return [((a[0] - self.x0) / self.res, (a[1] - self.z0) / self.res) for a in line]

    def blank(self):
        im = Image.new("L", (self.w, self.h), 0)
        return im, ImageDraw.Draw(im)

    def fill(self, rings, holes=(), into=None, value=255):
        im, d = into or self.blank()
        for r in rings:
            if len(r) > 2:
                d.polygon(self.px(r), fill=value)
        for r in holes:
            if len(r) > 2:
                d.polygon(self.px(r), fill=0)
        return im, d

    def lines(self, lines, width, into=None, value=255):
        """width: m, one for all or one each"""
        im, d = into or self.blank()
        for k, l in enumerate(lines):
            w = width[k] if isinstance(width, (list, tuple, np.ndarray)) else width
            p = self.px(l)
            q = max(1, int(round(w / self.res)))
            d.line(p, fill=value, width=q, joint="curve")
        return im, d

    def at(self, a, x, z):
        k = np.clip(np.rint((np.asarray(z) - self.z0) / self.res).astype(int), 0, self.h - 1)
        i = np.clip(np.rint((np.asarray(x) - self.x0) / self.res).astype(int), 0, self.w - 1)
        return a[k, i]


def soft(g, rings, holes=(), lines=(), width=1.0, by=4):
    """0 .. 1 on the ground's grid g: how much of each cell the shapes cover"""
    p = Paint(g.x0 - g.step / 2 + g.step / by / 2, g.z0 - g.step / 2 + g.step / by / 2, 0, 0, g.step / by)
    p.w, p.h = g.nx * by, g.nz * by
    into = p.fill(rings, holes)
    if len(lines):
        p.lines(lines, width, into)
    a = np.asarray(into[0], dtype=np.float32) / 255.0
    return a.reshape(g.nz, by, g.nx, by).mean((1, 3))


__all__ = ["Dem", "GRASS", "Paint", "REAL", "SCRUB", "STONES", "WOODS", "area", "gravel", "info", "raw", "soft"]

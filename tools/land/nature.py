"""nature.py (v8.4): what the map says about the land of the real circuits (docs/3d-circuits.md), for plants.py, look.py and far.py.

Reads tools/site/raw/<id>.json.gz (tools/site/extract.py: OpenStreetMap and Overture shapes in the site's own frame) and edges.json (the barriers).
  Real(scene)     the fields, meadows and lawns, the single trees and rows of trees, the hedges of the map; how far a place lies behind the barrier
  look(tid, g)    -> land_fields.bin: nx, nz (uint32), zlib: uint8 x4 every grid point: m into the field or lot (128 + 8 a metre), kind (0 asphalt, 1 the old
                  runways' concrete, 2 bare earth, 8 + number of the crop in world/wild/land_biomes.gd), the way across its rows (256 = half a turn), tone
Crops: 0 pasture, 1 lawn mown in stripes, 2 wheat, 3 maize (at Silverstone rape), 4 cut hay or stubble, 5 the young or bare field.
Where nothing is mapped the biome's open ground lies (grass)."""
import gzip
import json
import os
import struct
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import lib

PLACES = ("parkland", "styria", "sarthe")
OPEN = 28.0    # m from the road's edge that stay clear of trees where no barrier stands
# what is sown on the farmland: (crop, weight); hay: the share of meadows that are cut, in stripes
SOWN = {"parkland": ((2, .46), (3, .22), (4, .16), (0, .16)), "styria": ((2, .30), (3, .45), (4, .15), (5, .10)), "sarthe": ((2, .34), (3, .42), (4, .14), (5, .10))}
HAY = {"parkland": .12, "styria": .62, "sarthe": .22}
ROAD_W = {"motorway": 11, "trunk": 9, "primary": 7.5, "secondary": 6.8, "tertiary": 6.2, "residential": 5.4, "unclassified": 5.2, "living_street": 5, "service": 4.4, "track": 2.8, "pedestrian": 4}


def raw(tid):
    p = os.path.join(lib.ROOT, "tools/site/raw", tid + ".json.gz")
    if not os.path.exists(p):
        return None
    with gzip.open(p, "rt") as f:
        return json.load(f)


def signed(P, x, z):
    """m from points to the border of a polygon, > 0 inside"""
    P = np.asarray(P, float)
    if np.allclose(P[0], P[-1]):
        P = P[:-1]
    best, odd = np.full(x.shape, 1e12), np.zeros(x.shape, bool)
    for a, b in zip(P, np.roll(P, -1, 0)):
        e = b - a
        n = float(e @ e)
        if n < 1e-9:
            continue
        t = np.clip(((x - a[0]) * e[0] + (z - a[1]) * e[1]) / n, 0, 1)
        best = np.minimum(best, (x - a[0] - t * e[0]) ** 2 + (z - a[1] - t * e[1]) ** 2)
        c = (a[1] > z) != (b[1] > z)
        if c.any():
            odd ^= c & (x < a[0] + (z - a[1]) * e[0] / (e[1] if abs(e[1]) > 1e-9 else 1e-9))
    return np.where(odd, 1, -1) * np.sqrt(best)


def off_line(L, x, z):
    best = np.full(x.shape, 1e12)
    for a, b in zip(L[:-1], L[1:]):
        e = b - a
        t = np.clip(((x - a[0]) * e[0] + (z - a[1]) * e[1]) / max(float(e @ e), 1e-9), 0, 1)
        best = np.minimum(best, (x - a[0] - t * e[0]) ** 2 + (z - a[1] - t * e[1]) ** 2)
    return np.sqrt(best)


def area(P):
    P = np.asarray(P, float)
    return abs(np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1])) / 2


def along(P):
    """the direction (radians, x towards z) of a polygon's longest side, its short pieces taken together"""
    E = np.roll(P, -1, 0) - P
    l = np.hypot(*E.T)
    a = np.arctan2(E[:, 1], E[:, 0])
    best = [float(np.sum(l * np.maximum(np.cos(a - b) ** 2 - .9, 0))) for b in a]
    return float(a[int(np.argmax(best))])


def window(g, lo, hi, more=16.0):
    k0, k1 = [int(np.clip((v - g.z0) / g.step, 0, g.nz)) for v in (lo[1] - more, hi[1] + more + g.step)]
    i0, i1 = [int(np.clip((v - g.x0) / g.step, 0, g.nx)) for v in (lo[0] - more, hi[0] + more + g.step)]
    if k1 - k0 < 2 or i1 - i0 < 2:
        return None
    x, z = np.meshgrid(g.x0 + np.arange(i0, i1) * g.step, g.z0 + np.arange(k0, k1) * g.step)
    return (slice(k0, k1), slice(i0, i1)), x, z


def barrier(tid, road):
    """m from the road's edge to the barrier's face, per sample: (left, right); OPEN where there is none; None without edges.json"""
    e = lib.read(lib.site(tid, "edges.json"), {})
    if not e.get("wall"):
        return None
    k = np.clip(((np.arange(road.count) - road.start_line) % road.count * road.seg_len / e["step"]).astype(int), 0, len(e["wall"][0]) - 1)
    out = []
    for side in (0, 1):
        w = np.array(e["wall"][side], float)[k]
        out.append(np.where(w < 0, OPEN, w))
    return out


def grown(tid, road, q):
    """what lies beside the road at points (q = road.near()): (grass may grow there, m the kerb takes)"""
    e = lib.read(lib.site(tid, "edges.json"), {})
    ok, kerb = np.ones(q["d"].shape, bool), np.zeros(q["d"].shape)
    if not e.get("kind"):
        return ok, kerb
    n = len(e["kind"][0][0])
    k = np.clip(((q["i"] - road.start_line) % road.count * road.seg_len / e["step"]).astype(int), 0, n - 1)
    for side, at in ((0, q["side"] > 0), (1, q["side"] <= 0)):
        g1 = np.array([c == "g" for c in e["kind"][side][0]])[k]
        g2 = np.array([c == "g" for c in e["kind2"][side][0]])[k]
        to = np.array(e["to"][side], float)[k]
        wall = np.array(e["wall"][side], float)[k]
        kb = np.array(e["kerb"][side], float)[k]
        beyond = (wall >= 0) & (q["d"] > wall + .5)
        ok = np.where(at, np.where(beyond, True, np.where(q["d"] < to + kb, g1, g2)), ok)
        kerb = np.where(at, kb, kerb)
    return ok, kerb


def shapes(tid, biome):
    """the fields of the map, large ones first: [(ring, crop, direction, tone)]; the lots: [(ring or line, kind, half width)]"""
    r = raw(tid)
    if r is None:
        return [], []
    rng = np.random.default_rng(lib.seed(tid, "fields"))
    F, L = [], []
    w = SOWN[biome]
    for p in r["use"] + r["land"]:
        if "ring" not in p:
            continue
        P = np.array(p["ring"], float)
        if np.allclose(P[0], P[-1]):
            P = P[:-1]
        k = p["k"]
        if len(P) < 3 or area(P) < 60:
            continue
        a = along(P)
        if k == "agriculture/farmland":
            crop = int(rng.choice([c for c, _ in w], p=np.array([v for _, v in w])))
        elif k == "agriculture/meadow":
            crop = int(rng.choice([1, 4])) if rng.random() < HAY[biome] else 0
        elif k in ("managed/grass", "grass/grass", "golf/fairway", "golf/driving_range", "recreation/pitch", "park/park", "golf/tee", "golf/green", "park/village_green"):
            crop = 1
        elif k in ("grass/grassland", "golf/rough", "golf/golf_course", "campground/camp_site", "horticulture/orchard"):
            crop = 0
        else:
            if k in ("transit/parking", "pedestrian/pedestrian"):
                L.append((P, 0, None))
            continue
        F.append((P, crop, a, float(rng.random())))
    F.sort(key=lambda f: -area(f[0]))
    for p in r["infra"]:
        if p["k"] in ("transit/parking", "airport/apron") and "ring" in p:
            L.append((np.array(p["ring"], float), 0, None))
        elif p["k"] in ("airport/runway", "airport/taxiway") and "line" in p:
            q = p["k"].endswith("runway")
            L.append((np.array(p["line"], float), 1, (22.0 if q else 7.0) if biome == "parkland" else (15.0 if q else 5.0)))
    for p in r["roads"]:
        c = p["c"]
        if p.get("r") == "rail" or c not in ROAD_W:
            continue
        hw = float(p.get("w") or ROAD_W[c]) / 2
        loose = p.get("s") in ("unpaved", "gravel", "dirt") or c == "track"
        L.append((np.array(p["line"], float), 2 if loose else 0, hw))
    return F, L


def look(tid, g, road, biome):
    """land_fields.bin (see above)"""
    path = lib.site(tid, "land_fields.bin")
    if biome not in PLACES or raw(tid) is None:
        if os.path.exists(path):
            os.remove(path)
        return ""
    F, L = shapes(tid, biome)
    m = np.full((g.nz, g.nx), -16.0)
    kind, way, tone = np.zeros(m.shape, np.uint8), np.zeros(m.shape, np.uint8), np.full(m.shape, 128, np.uint8)

    def paint(w, d, k, a=0.0, t=.5, margin=0.0):
        """on top of what is there: inside it the new one, round it a strip of `margin` m of wild grass"""
        q = m[w]
        on = d > np.minimum(-margin / 2, 0) if margin else d > -1e-6
        kind[w][on], way[w][on], tone[w][on] = k, int(np.mod(a / np.pi, 1) * 256) % 256, int(t * 255)
        m[w] = np.where(d > 0, np.minimum(d, 15), np.maximum(np.minimum(q, -d - margin), np.where(q > 0, -16, d)))

    for P, crop, a, t in F:
        w = window(g, P.min(0), P.max(0))
        if w is None:
            continue
        # (the shader's rows run across `way`: x = p . (-sin, cos))
        paint(w[0], signed(P, w[1], w[2]) - (1.3 if crop != 1 else .2), 8 + crop, a, t)
    if biome == "parkland" and road.closed:    # the airfield: inside the circuit all that is no lawn is hard standing and old concrete
        im = Image.new("1", (g.nx, g.nz))
        ImageDraw.Draw(im).polygon([((a - g.x0) / g.step, (b - g.z0) / g.step) for a, b in zip(road.px, road.pz)], fill=1)
        x, z = g.mesh()
        out = np.asarray(im) & (road.near(x, z)["d"] > 32) & (m < -1.0)
        out = ndimage.binary_opening(out, iterations=2)
        d = (ndimage.distance_transform_edt(out) - ndimage.distance_transform_edt(~out)) * g.step - np.where(out, 2.0, -2.0)
        patch = lib.fbm(g, 260, 3, .5, 7) > .1
        on = d > 0
        kind[on] = np.where(patch, 1, 0)[on]
        m = np.where(on, np.minimum(d, 15), m)
    for P, k, hw in L:
        w = window(g, P.min(0), P.max(0), 16 + (hw or 0))
        if w is None:
            continue
        paint(w[0], signed(P, w[1], w[2]) if hw is None else hw - off_line(P, w[1], w[2]), k, margin=.6)
    blob = np.stack([np.round(np.clip(128 + 8 * m, 0, 255)).astype("u1"), kind, way, tone], -1).tobytes()
    with open(path, "wb") as f:
        f.write(struct.pack("<II", g.nx, g.nz) + zlib.compress(blob, 9))
    return ", %d fields, %d lots and lanes %d KB" % (len(F), len(L), os.path.getsize(path) // 1024)


class Real:
    """what plants.py asks: s is its Scene"""

    def __init__(self, s):
        self.s = s
        self.raw = raw(s.tid) or dict(use=[], land=[], infra=[], roads=[], osm=[])
        x, z = s.g.mesh()
        q = s.road.near(x, z)
        self.wall = barrier(s.tid, s.road)
        w = np.where(q["side"] > 0, *[a[q["i"]] for a in self.wall]) if self.wall else np.full(x.shape, 3.0)
        self.beyond = np.where(q["d"] < 90, q["d"] - w, q["d"])        # m behind the barrier
        self.grass, self.kerb = grown(s.tid, s.road, q)
        self.fields, self.lots = shapes(s.tid, s.biome)
        self.lines = []       # hedges already laid: [x, z] of their pieces

    def behind(self, x, z):
        """m behind the barrier at points, exactly (> 0 behind it)"""
        q = self.s.road.near(x, z)
        if self.wall is None:
            return q["d"] - 3.0
        w = np.maximum.reduce([np.where(q["side"] > 0, self.wall[0][i], self.wall[1][i]) for i in (q["i"], q["j"])])
        return np.where(q["d"] < 90, q["d"] - w, q["d"])

    def houses(self, clear):
        """the outlines of the real buildings (houses.json), taken out of the grid `clear` (m to what stands there, 30 at most)"""
        for h in lib.read(lib.site(self.s.tid, "houses.json"), {}).get("houses", []):
            P = np.array(h["poly"], float)
            w = window(self.s.g, P.min(0), P.max(0), 34)
            if w and len(P) > 2:
                clear[w[0]] = np.minimum(clear[w[0]], np.maximum(-signed(P, w[1], w[2]), -1))
        return clear

    def maps(self):
        """grid masks 0/1: hard (asphalt, concrete, lanes), lawn (mown), crop (sown fields)"""
        g = self.s.g
        look(self.s.tid, g, self.s.road, self.s.biome)
        hard, lawn, crop = [np.zeros((g.nz, g.nx), bool) for _ in range(3)]
        p = lib.site(self.s.tid, "land_fields.bin")
        if os.path.exists(p):
            with open(p, "rb") as f:
                nx, nz = struct.unpack("<II", f.read(8))
                a = np.frombuffer(zlib.decompress(f.read()), np.uint8).reshape(nz, nx, 4)
            if a.shape[:2] == hard.shape:
                on, k = a[..., 0] >= 124, a[..., 1]
                hard, lawn, crop = on & (k < 3), on & (k == 9), on & (k >= 10) & (k != 12)
        return hard, lawn, crop

    # ---- what stands in rows and alone ------------------------------------------------------------------
    def rows(self, add, plants):
        """hedges, tree rows and single trees of the map; hedges with trees round the fields -> (pieces, trees)"""
        s, b = self.s, self.s.b
        rng, n, trees = s.rng, 0, 0
        import fields
        q = b["real"]
        single = [np.array(p["at"], float).reshape(-1, 2)[0] for p in self.raw["land"] if p["k"] == "tree/tree" and "at" in p]
        if single and q.get("single"):
            X = np.array(single)
            trees += add(s, X[:, 0], X[:, 1], q["single"], gap=.35, room=.6)
        for p in self.raw["land"]:
            if p["k"] == "tree/tree_row" and "line" in p and q.get("row"):
                L = np.array(p["line"], float)
                X = walk(L, rng.uniform(7.5, 10.0), rng)
                k = np.full(len(X), int(rng.choice(len(q["row"]), p=np.array([o["w"] for o in q["row"]]) / sum(o["w"] for o in q["row"]))))
                trees += add(s, X[:, 0], X[:, 1], q["row"], k=k, gap=.3, room=.6)
        for v in b.get("rows", []):
            trees += fields.avenue(s, add, v)
        for a, c, _ in np.concatenate(s.trunks):
            fields.near(s, s.block, a, c, 2.0)
        for p in self.raw["infra"]:
            if p["k"] == "barrier/hedge":
                L = np.array(p.get("line") or p.get("ring"), float)
                n += self.hedge(L, clipped=rng.random() < .4)
        if q.get("borders"):
            for P, crop, _, _ in self.fields:
                if crop == 1 or area(P) < 4000:
                    continue
                a, c = self.border(np.concatenate([P, P[:1]]), add, q["borders"])
                n, trees = n + a, trees + c
        return n, trees

    def hedge(self, L, clipped=False, gaps=.03):
        import fields
        n = 0
        for a, b in zip(L[:-1], L[1:]):
            X = fields.hedge(self.s, a, b, "hedge_clipped" if clipped else "hedge", 0, dmin=3.0, gaps=gaps)
            n += len(X)
            if len(X):
                self.lines.append(X)
        return n

    def border(self, L, add, kinds):
        """along one field: a hedge with trees in it, a few bushes or nothing, unless the neighbour's hedge stands there"""
        s, rng = self.s, self.s.rng
        from scipy.spatial import cKDTree
        n, trees = 0, 0
        W = np.array([k["w"] for k in kinds], float)
        for a, b in zip(L[:-1], L[1:]):
            l = float(np.hypot(*(b - a)))
            if l < 14:
                continue
            mid = a + (b - a) * np.linspace(.1, .9, 6)[:, None]
            if self.lines and (cKDTree(np.concatenate(self.lines)).query(mid)[0] < 9).mean() > .4:
                continue
            q = kinds[int(rng.choice(len(W), p=W / W.sum()))]
            self.lines.append(mid)
            if s.at(s.d, mid[:, 0], mid[:, 1]).min() > 620:
                continue
            import fields
            trees += fields.border(s, add, a, b, q)
            n += int(l // 8) if q.get("hedge") else 0
        return n, trees

    def crops(self, plants):
        """the pieces of wheat and maize on the sown fields"""
        import fields
        s, n = self.s, 0
        names = s.b["real"].get("crops", {})
        s.bare = {}
        for P, crop, a, _ in self.fields:
            id = names.get(crop)
            if id is None or s.at(s.d, P[:, 0], P[:, 1]).min() > 420:
                continue
            was = s.crop.copy()
            turn = int(np.rint(-a / (2 * np.pi) * 256))
            n += fields.fill(s, P, id, turn, within=lambda x, z, inset, P=P: signed(P, x, z) > inset)
            s.bare[id] = np.maximum(s.bare.get(id, 0), s.crop * (was < .5))
        s.crop = np.maximum(s.crop, ndimage.grey_closing(s.crop, size=3))
        return n


def walk(L, every, rng):
    """points along a polyline"""
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(L, axis=0).T))]
    t = np.arange(every * .3, max(d[-1], every * .4), every)
    t = np.clip(t + rng.uniform(-.08, .08, t.size) * every, 0, d[-1])
    return np.stack([np.interp(t, d, L[:, 0]), np.interp(t, d, L[:, 1])], 1)

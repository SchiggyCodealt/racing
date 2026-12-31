"""town_real.py (v8.4): what is built at the three real circuits (docs/3d-circuits.md, area buildings) -> town.json (as town.py's) and built.bin/.json
(baked parts, tools/real/town/geo.py; drawn by world/wild/town_built.gd). Called by town.py for the themes parkland, styria, sarthe.

Everything stands where it really stands: the outlines of tools/site/raw/<id>.json.gz (OpenStreetMap, Overture: tools/site/extract.py). What they
are made of: tools/real/town/race.py. The barriers of edges.json (metres from the road's edge) are kept clear: GAP m behind them nothing begins.
Lists with metres along the lap or names say how a stand looks, which bridge is which; the coordinates come from the map.
"""
import gzip
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from shapely import contains_xy
from shapely.geometry import LineString, Point, Polygon

import lib

sys.path.insert(0, os.path.join(lib.ROOT, "tools", "real", "town"))
import geo  # noqa: E402
import race  # noqa: E402
from geo import Geo, hex  # noqa: E402

GAP = 1.6
PEOPLE = 5200         # who stands and walks about (life_crowd.gd draws them), beside the seats
MOST = 21000        # people on seats, each one a figure; the others are a picture on the rows
KIND = {
    # rise and depth of a row, seats, roof, what it stands on
    "open": dict(rise=.40, row=.80, seat="blue", under="scaffold"),
    "roofed": dict(rise=.44, row=.80, seat="blue", under="concrete", roof="cover"),
    "steep": dict(rise=.52, row=.80, seat="red", under="concrete", roof="curve", roofc=(.62, .64, .66)),
    "bank": dict(rise=.40, row=.85, seat="grey", under="concrete"),
}
STANDS = {
    "silverstone": {
        "Hamilton": ("roofed", dict(seat="navy")), "Abbey": ("roofed", dict(seat="blue")), "Woodcote B": ("roofed", dict(seat="blue")), "Luffield Corner": ("open", dict(seat="blue")),
        "Luffield": ("roofed", dict(seat="navy")), "National Pit": ("roofed", dict(seat="blue", glass=1)), "Becketts": ("roofed", dict(seat="navy")), "Club B": ("roofed", dict(seat="blue")),
        "Village B": ("open", dict(seat="grey")), "International": ("open", dict(seat="white")), "Copse": ("open", dict(seat="navy")), "": ("open", dict(seat="blue"))},
    "spielberg": {
        "Start/Ziel": ("steep", dict(seat="red")), "Steiermark": ("roofed", dict(seat="red")), "Mitte": ("open", dict(seat="grey", under="hill")), "Red Bull": ("open", dict(seat="navy", under="concrete")),
        "": ("open", dict(seat="navy"))},
    "le-mans": {
        "T18": ("roofed", dict(seat="navy", glass=1, rise=.5)), "Tribune 23": ("open", dict(seat="blue")), "T1 ": ("open", dict(seat="blue")), "Tribune 9": ("roofed", dict(seat="blue", glass=1)),
        "Tribune 1": ("roofed", dict(seat="blue", rise=.46)), "Tribune 2": ("roofed", dict(seat="blue", rise=.46)), "": ("open", dict(seat="blue"))},
}
ALSO_STANDS = ("Stowe A", "Stowe B", "Stowe C", "Vale", "Club A", "Club B", "Village A")
# walls (town_house.gdshader) and roofs of the ordinary houses: house, small, shed, barn, block; colours
STYLE = {
    "silverstone": dict(house=[(0, .72), (1, .28)], roofs=[3, 3, 4, 1, 0], pitch=36, barn=[(5, .5), (0, .5)], barnroof=[2, 4, 2], shedroof=[7, 2, 7], hip=.18,
                        wall={0: ["7a3b28", "8a4a32", "6e3a2c", "96604a", "a0725a"], 1: ["d9d4c6", "e6e2d6", "cfc4ac"], 4: ["8d979e", "a9b0b2", "5d6f7c", "c6cacb", "6f7a72"], 7: ["8d979e", "b5babd"]}),
    "spielberg": dict(house=[(2, .5), (6, .38), (1, .12)], roofs=[4, 0, 3, 4, 0], pitch=42, barn=[(5, .75), (2, .25)], barnroof=[4, 3, 2, 0], shedroof=[2, 7, 4], hip=.12,
                      wall={1: ["ece6d6", "e8dfc4", "f0ece2"], 2: ["ece6d6", "efe9dc", "e3d8bd"], 6: ["efe6cc", "ead9ae", "f0ece2", "e2cfa8", "d9e0d2"], 4: ["9aa2a5", "b8bdbd", "7b6f60"], 7: ["9aa2a5", "8e9599"]}),
    "le-mans": dict(house=[(6, .7), (1, .22), (3, .08)], roofs=[5, 1, 5, 1, 0, 3], pitch=40, barn=[(3, .5), (5, .25), (4, .25)], barnroof=[5, 1, 2], shedroof=[2, 7, 6], hip=.2,
                    wall={1: ["ddd3bb", "e6decb", "cfc0a0"], 3: ["c9b892", "bfa97e"], 6: ["e2d8c0", "d9caa6", "e9e3d4", "d2bf98", "e4d2b0", "cfc6b4"], 4: ["9ba3a6", "b9bdbb", "6d7f8c", "a38f78"], 7: ["9aa2a5", "c4c8c8"]}),
}
PAINTS = ["8a1f1a", "1f3f6c", "c9c9c4", "2a2d30", "d8d8d6", "e6e6e2", "5d6a70", "16181a", "a8abad", "2f5a48", "b05a1c", "3f6fa0", "7a1c2a", "ededea", "9fa4a8"]
TENTS = ["2f6a48", "c4541c", "2f5f9e", "b9a51f", "7a2f6a", "3f8f8c", "a8321f", "8a9098", "4c6b2f", "d07a1a", "31456b", "9a9a80"]


class Real:
    def __init__(s, t):
        s.t, s.id, s.r, s.g = t, t.id, t.road, t.g
        s.rng = np.random.default_rng(lib.seed(t.id, "real"))
        raw = os.path.join(lib.ROOT, "tools", "site", "raw", t.id + ".json.gz")
        s.raw = json.load(gzip.open(raw))
        s.zero = lib.read(lib.site(t.id, "road.json"))["zero"]
        s.style = STYLE[t.id]
        s.bake = geo.Bake()
        s.o = t.o
        s.o["light"] = "dusk" if t.id == "le-mans" else "day"
        s.o["rows"] = []
        s.houses, s.solid, s.done = [], [], set()
        s.placed = {}                                       # mesh -> rows for Bake.many
        s.things = Geo()                                     # small own parts
        s.im = Image.new("L", (t.g.nx * 4, t.g.nz * 4), 0)   # where something stands: 1 m a pixel; 1 a thing, 2 a public road
        s.pen = ImageDraw.Draw(s.im)
        s.pave = []                                          # (polygon, code) for paved.npy
        e = lib.read(lib.site(t.id, "edges.json"), {})
        n = len(e["wall"][0]) if e else 0
        s.wall = (np.array(e["wall"], float), float(e["step"])) if n else None
        s.trees()

    def trees(s):
        """the raw buildings as shapes, with where they are"""
        s.b = []
        for b in s.raw["buildings"]:
            if b.get("part") or len(b["ring"]) < 3:
                continue
            p = Polygon(b["ring"])
            if not p.is_valid:
                p = p.buffer(0)
            if p.is_empty or p.area < 5:
                continue
            if p.geom_type != "Polygon":
                p = max(p.geoms, key=lambda q: q.area)
            s.b.append((b, p))

    # ---- the ground, the barriers
    def h(s, x, z):
        return s.t.h(x, z)

    def near(s, x, z):
        return s.r.near(np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)))

    def limit(s, n):
        """metres from the road's edge from which on something may stand, for the result of near()"""
        if s.wall is None:
            return np.full(len(n["d"]), 13.0)
        w, step = s.wall
        k = np.round(s.r.s(n["i"]) / step).astype(int) % w.shape[1]
        v = np.where(n["side"] > 0, w[0][k], w[1][k])
        for a in (-2, 2):                                    # (its neighbours too)
            q = (k + a) % w.shape[1]
            v = np.maximum(v, np.where(n["side"] > 0, w[0][q], w[1][q]))
        return np.where(v < 0, 61.0, v + GAP)

    def out_by(s, x, z):
        """how far (m) points are behind the barrier's back (negative: inside)"""
        n = s.near(x, z)
        return n["d"] - s.limit(n)

    def pts(s, shape, step=6.0):
        """points in and round a polygon"""
        p = np.array(shape.exterior.coords)
        l = shape.exterior.length
        q = [shape.exterior.interpolate(a) for a in np.arange(0, l, step)]
        return np.r_[p, np.array([(a.x, a.y) for a in q])]

    def _px(s, shape):
        return [(x - s.g.x0, z - s.g.z0) for x, z in shape.exterior.coords]

    def take(s, shape, what=1):
        for q in getattr(shape, "geoms", [shape]):
            if q.geom_type == "Polygon" and not q.is_empty:
                s.pen.polygon(s._px(q), fill=what)

    def busy(s, x, z):
        """does something stand there?"""
        a, b = int(x - s.g.x0), int(z - s.g.z0)
        return not (0 <= a < s.im.width and 0 <= b < s.im.height) or s.im.getpixel((a, b)) > 0

    def meets(s, shape):
        """does the shape touch anything taken?"""
        if shape.geom_type != "Polygon":
            return any(s.meets(q) for q in shape.geoms)
        if shape.is_empty:
            return False
        x0, z0, x1, z1 = shape.bounds
        a, b = int(x0 - s.g.x0) - 1, int(z0 - s.g.z0) - 1
        w, h = int(x1 - x0) + 4, int(z1 - z0) + 4
        if a < 0 or b < 0 or a + w >= s.im.width or b + h >= s.im.height:
            return True
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).polygon([(x - a, z - b) for x, z in s._px(shape)], fill=1)
        return bool((np.asarray(m) * np.asarray(s.im.crop((a, b, a + w, b + h)))).any())

    def free(s, shape, gap=0.0):
        return not s.meets(shape) and s.out_by(*s.pts(shape, 4).T).min() >= gap

    def rect(s, x, z, yaw, w, d):
        return Polygon(s.t.rect(x, z, yaw, w, d))

    def area(s, x, z, r):
        s.t.area(x, z, r)

    def cover(s, shape, more=1.0):
        """nothing else stands there, no plants"""
        s.take(shape)
        r = shape.minimum_rotated_rectangle
        if r.geom_type != "Polygon":
            return
        c = np.array(r.exterior.coords)[:4]
        a, b = c[1] - c[0], c[2] - c[1]
        if np.hypot(*a) < np.hypot(*b):
            a, b, c = b, a, np.roll(c, -1, 0)
        la, lb = np.hypot(*a), np.hypot(*b)
        n = max(1, int(np.ceil(la / max(lb, 4.0))))
        for i in range(n):
            m = c[0] + a * (i + .5) / n + b / 2
            s.area(m[0], m[1], np.hypot(la / n, lb) / 2 + more)

    def many(s, mesh, x, z, yaw, paint="ffffff", scale=1.0, y=None):
        c = hex(paint) if isinstance(paint, str) else paint
        s.placed.setdefault(mesh, []).append([x, float(s.h(x, z)) if y is None else y, z, yaw, scale, c[0] / .75, c[1] / .75, c[2] / .75])

    def person(s, x, z, yaw, act, up=0.0, y=None):
        if y is None and up == 0.0 and s.out_by(np.array([float(x)]), np.array([float(z)]))[0] < -.4:
            return                                           # (nobody stands on the run-off)
        s.o["people"].append([round(float(x), 2), round(float(s.h(x, z)) + up if y is None else y, 2), round(float(z), 2), round(float(yaw), 2), act])

    def facing(s, x, z):
        """the way from (x, z) to the road nearest to it"""
        n = s.near(x, z)
        i = n["i"][0]
        return math.atan2(s.r.px[i] - x, s.r.pz[i] - z)

    # ---- the shape of a long building: its axis, its side to the road
    def oriented(s, p, road=True):
        """(front middle x, z, yaw with z away from the road, long, deep) of the rectangle round a polygon"""
        c = np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]
        best = None
        l0, l1 = np.hypot(*(c[1] - c[0])), np.hypot(*(c[2] - c[1]))
        for k in range(4):
            a, b = c[k], c[(k + 1) % 4]
            l, d = (l0, l1) if k % 2 == 0 else (l1, l0)
            if l < d * .8:
                continue
            q = a + (b - a) * np.linspace(0, 1, 9)[:, None]
            v = float(s.near(q[:, 0], q[:, 1])["d"].mean())
            if best is None or v < best[0]:
                m, o = (a + b) / 2, c.mean(0) - (a + b) / 2
                best = (v, m[0], m[1], math.atan2(o[0], o[1]), l, d)
        return best[1:]

    def pushed(s, x, z, yaw, L, D, least=5.0):
        """a rectangle moved away from the road until its front is behind the barrier: (x, z, depth left)"""
        u, n = np.array([math.cos(yaw), -math.sin(yaw)]), np.array([math.sin(yaw), math.cos(yaw)])
        q = np.array([x, z]) + np.linspace(-L / 2, L / 2, 15)[:, None] * u
        k = 0.0
        while s.out_by(*(q + n * k).T).min() < 0 and k < 45:
            k += .5
        return x + n[0] * k, z + n[1] * k, max(least, D - k)

    # ---- grandstands
    def stands(s):
        todo = []
        for b, p in s.b:
            nm = b.get("n", "")
            if b["k"].endswith("grandstand") or any(nm.startswith(q) for q in ALSO_STANDS):
                if id(p) not in s.done:
                    todo.append((nm, p))
        for w in s.raw["osm"]:
            if w["tags"].get("building") == "grandstand" and len(w["line"]) > 3:
                p = Polygon(w["line"]).buffer(0)
                if p.geom_type == "Polygon" and not any(p.intersection(q).area > .3 * p.area for _, q in todo) and not s.busy(p.centroid.x, p.centroid.y):
                    todo.append((w["tags"].get("name", ""), p))
        blocks = []
        for k, (nm, p) in enumerate(todo):
            s.done.add(id(p))
            kind, more = next(v for q, v in STANDS[s.id].items() if q in nm)
            o = dict(KIND[kind], **more)
            o["seat"] = race.SEATC[o["seat"]]
            o["tint"] = k % 5
            blocks += s.sections(nm, p, o)
        # the nearest rows get real people
        blocks.sort(key=lambda b: b["d"])
        seats = 0
        g = {}
        for b in blocks:
            o = b["o"]
            rows = int((b["deep"] - .8) / o["row"])
            per = np.hypot(*(b["line"][-1] - b["line"][0])) / .52
            live = 0
            for r in range(rows):
                if seats + per > MOST / .84 or r >= (24 if b["d"] < 45 else 14):
                    break
                seats += per
                live += 1
            q = race.stand(s.geo("stand"), b["line"], b["out"], b["deep"], b["y"], b["low"], dict(o, printed=live), b["first"], b["last"])
            li = race.shorter(b["line"], b["out"], .8)
            for y, v in q[:live]:
                for i in range(len(li) - 1):
                    e0, e1 = li[i] + b["out"][i] * v, li[i + 1] + b["out"][i + 1] * v
                    s.o["rows"].append([round(float(a), 2) for a in (e0[0], y + .44, e0[1], e1[0], e1[1], b["yaw"])])
        s.o["seats"] = int(seats)
        return "%d stands, %d seats" % (len(todo), seats)

    def geo(s, name):
        if not hasattr(s, "geos"):
            s.geos = {}
        return s.geos.setdefault(name, Geo())

    def sections(s, nm, p, o):
        """A stand's outline cut across into blocks of about 22 m, each with a front that follows the outline"""
        x, z, yaw, L, D = s.oriented(p)
        u, n = np.array([math.cos(yaw), -math.sin(yaw)]), np.array([math.sin(yaw), math.cos(yaw)])
        m = np.array([x, z])
        k = max(1, int(round(L / 22.0)))
        q = np.linspace(-L / 2, L / 2, k * 3 + 1)
        front, deep = [], []
        for a in q:
            a = np.clip(a, -L / 2 + .3, L / 2 - .3)
            c = p.intersection(LineString([m + u * a - n * 60, m + u * a + n * (D + 60)]))
            if c.is_empty:
                front.append(0.0)
                deep.append(D)
                continue
            v = [(np.array(e) - m) @ n for g_ in getattr(c, "geoms", [c]) for e in g_.coords]
            front.append(min(v))
            deep.append(max(v) - min(v))
        front, deep = np.array(front), np.array(deep)
        fit = np.polyval(np.polyfit(q, front, 1), q)
        if np.abs(front - fit).max() < 1.6:                  # a straight one: teeth of the outline smoothed away
            front = fit
        else:
            front = np.convolve(np.r_[front[0], front, front[-1]], [.25, .5, .25], "valid")
        P = m + u * q[:, None] + n * front[:, None]
        for j in range(len(P)):                              # behind the barrier
            i = 0
            while s.out_by(*P[j])[0] < 1.0 and i < 90:
                P[j] += n * .5
                deep[j] = max(5.0, deep[j] - .5)
                i += 1
        out = []
        t = np.gradient(P, axis=0)
        t /= np.hypot(*t.T)[:, None]
        N = np.stack([-t[:, 1], t[:, 0]], 1)
        N *= np.sign((N @ n))[:, None]
        for i in range(k):
            w = slice(i * 3, i * 3 + 4)
            line, ou, d = P[w], N[w], float(np.median(deep[w]))
            if d < 4:
                continue
            row, rise = o["row"], o["rise"]
            f = s.h(line[:, 0], line[:, 1])
            y = float(f.max()) + 1.15
            low = float(f.min())
            for v in np.arange(0, d + 1, 4.0):
                e = line + ou * v
                hh = s.h(e[:, 0], e[:, 1])
                y = max(y, float(hh.max()) + .25 - v / row * rise)
                low = min(low, float(hh.min()))
            straight = np.abs((line[1:-1] - line[0]) @ np.array([-(line[-1] - line[0])[1], (line[-1] - line[0])[0]])).max() / max(1, np.hypot(*(line[-1] - line[0]))) < .25
            if straight:
                line, ou = line[[0, -1]], np.tile(ou.mean(0) / np.hypot(*ou.mean(0)), (2, 1))
            yw = math.atan2(*ou.mean(0))
            out.append(dict(line=line, out=ou, deep=d, y=y, low=low - 1.0, o=o, yaw=yw, d=float(s.near(*line.mean(0))["d"][0])))
        for i, b in enumerate(out):                          # blocks of one stand on one level where the ground lets them
            if i and abs(b["y"] - out[i - 1]["y"]) < .6:
                b["y"] = max(b["y"], out[i - 1]["y"])
            b["first"] = i == 0 or abs(b["y"] - out[i - 1]["y"]) > .3 or b["deep"] > out[i - 1]["deep"] + 1.5
            if i:
                out[i - 1]["last"] = abs(b["y"] - out[i - 1]["y"]) > .3 or out[i - 1]["deep"] > b["deep"] + 1.5
        if out:
            out[-1]["last"] = True
            s.cover(Polygon(np.r_[P, (P + N * deep[:, None])[::-1]]).buffer(1.5), 2)
        return out

    # ---- houses
    def split(s, p, depth=0):
        """a polygon as a few rectangles [(x, z, yaw, w, d)], w >= d"""
        r = p.minimum_rotated_rectangle
        if r.geom_type != "Polygon":
            return []
        if p.area / r.area > .80 or depth > 2 or p.area < 45:
            c = np.array(r.exterior.coords)[:4]
            a, b = c[1] - c[0], c[2] - c[1]
            if np.hypot(*a) < np.hypot(*b):
                a, b = b, a
            k = math.sqrt(min(1.0, max(.75, p.area / r.area + .08)))
            m = c.mean(0)
            return [(m[0], m[1], math.atan2(-a[1], a[0]), np.hypot(*a) * k, np.hypot(*b) * k)]
        c = np.array(r.exterior.coords)[:4]
        u = (c[1] - c[0]) / np.hypot(*(c[1] - c[0]))
        v = np.array([-u[1], u[0]])
        q = np.array(p.exterior.coords)[:-1]
        best = None
        for e in (u, v):
            w = q @ e
            for cut in sorted(set(np.round(w, 1))):
                if cut - w.min() < 2.5 or w.max() - cut < 2.5:
                    continue
                f = np.array([-e[1], e[0]])
                o = e * cut
                half = Polygon([o - f * 999, o + f * 999, o + f * 999 + e * 999, o - f * 999 + e * 999])
                a, b = p.intersection(half), p.difference(half)
                parts = [g_ for h_ in (a, b) for g_ in getattr(h_, "geoms", [h_]) if g_.geom_type == "Polygon" and g_.area > 6]
                waste = sum(g_.minimum_rotated_rectangle.area - g_.area for g_ in parts)
                if best is None or waste < best[0]:
                    best = (waste, parts)
        if best is None:
            return s.split(p, 9)
        return [x for g_ in best[1] for x in s.split(g_, depth + 1)]

    def ordinary(s):
        """every other building: rectangles with a roof on (town_house.gdshader)"""
        st = s.style
        near, far = [], []
        pick = lambda a: a[int(s.rng.integers(0, len(a)))]
        n = 0
        for b, p in s.b:
            if id(p) in s.done:
                continue
            c = p.centroid
            q = np.array(p.exterior.coords)
            nr = s.near(q[:, 0], q[:, 1])
            d = float(nr["d"].min())
            if (nr["d"] - s.limit(nr)).min() < 0 or s.meets(p.buffer(-.6)):
                continue
            k, a = b["k"], p.area
            rects = s.split(p)
            if not rects:
                continue
            seed = int(s.rng.integers(0, 16))
            sub, cl = (k.split("/") + [""])[:2]
            fl, ht = b.get("f"), b.get("h")
            wide = min(r_[4] for r_ in rects)
            if cl in ("garage", "garages", "shed", "hut", "allotment_house", "service", "shelter") or (a < 42 and not fl):
                what = "small"
            elif sub == "agricultural" or cl in ("barn", "farm_auxiliary", "stable", "cowshed", "greenhouse"):
                what = "barn"
            elif cl in ("industrial", "warehouse", "hangar", "retail", "supermarket", "manufacture", "sports_centre", "sports_hall") or sub == "commercial" and a > 500 or a > 620:
                what = "shed"
            elif cl in ("office", "hotel", "hospital", "school", "apartments", "public", "civic", "parking") or (fl or 0) > 3 or a > 420:
                what = "block"
            elif not sub and s.id == "spielberg" and a > 230 and s.rng.random() < .55:
                what = "barn"
            else:
                what = "house"
            pitch = math.radians(st["pitch"] + s.rng.normal(0, 3))
            hip = 0
            if what == "house":
                w = int(s.rng.choice([v[0] for v in st["house"]], p=[v[1] for v in st["house"]]))
                H = (fl * 2.7 if fl else (np.clip(ht * .72, 2.6, 7.5) if ht else (5.2 if s.id != "le-mans" else (3.0 if s.rng.random() < .6 else 5.4)))) + (.2 if s.id != "spielberg" else .5)
                roof = pick(st["roofs"])
                hip = s.rng.random() < st["hip"]
            elif what == "small":
                w = 5 if s.id == "spielberg" and s.rng.random() < .6 else (1 if s.id != "silverstone" else 0)
                H, roof, pitch = 2.35, pick(st["roofs"]), pitch * .7
            elif what == "barn":
                w = int(s.rng.choice([v[0] for v in st["barn"]], p=[v[1] for v in st["barn"]]))
                H, roof, pitch = float(np.clip(wide * .42, 3.4, 6.5)), pick(st["barnroof"]), pitch * .85
            elif what == "shed":
                w, H, roof, pitch = 4, float(np.clip(ht or wide * .3, 4.6, 12.0)), pick(st["shedroof"]), math.radians(7)
                if s.rng.random() < .15:
                    w = 7
            else:
                w, H, roof, pitch = (7 if s.rng.random() < .5 else 1), (fl or max(2, round((ht or 7) / 3.1))) * 3.1, 6, 0.0
            col = hex(pick(st["wall"].get(w, ["b0a890"])))
            for x, z, yaw, L, D in rects:
                L, D = max(L, 2.4), max(D, 2.0)
                if L * D < 7:
                    continue
                R = D / 2 * math.tan(pitch)
                if roof == 6 or pitch == 0:
                    R = 0.0
                corner = np.array(s.t.rect(x, z, yaw, L, D))
                hh = s.h(corner[:, 0], corner[:, 1])
                y = max(float(hh.mean()), float(hh.max()) - .5)
                e = [x, y, z, yaw, 1.0, *col, L, -D if hip and D > 5 and R > .3 else D, H, R, w + 8 * roof + 128 * seed]
                (near if d < 170 else far).append(e)
                n += 1
                if d < 90:
                    s.solid.append([x, z, L / 2, D / 2, yaw, H])
                s.o.setdefault("built", []).append([round(x, 1), round(z, 1), round(L / 2, 1), round(D / 2, 1), round(yaw, 3)])
            if d < 420:
                s.take(p)
            if d < 60:
                s.dress(b, p, rects, what, H, d)
        s.bake.many("house", near, shadow=1, size=240, grow=22, reach=2600)
        s.bake.many("house", far, shadow=0, size=420, grow=22, reach=2600)
        return "%d house parts" % n

    def dress(s, b, p, rects, what, H, d):
        """what makes a house by the road one that is lived in: awnings and signs of the cafes and garages, a garden wall, a car in the yard"""
        g = s.geo("near")
        x, z, yaw, L, D = rects[0]
        to = s.facing(x, z)
        # the wall that looks at the road most
        best = max(((yaw + a) for a in (0, np.pi / 2, np.pi, -np.pi / 2)), key=lambda a: math.cos(a - to))
        side = D if abs(math.sin(best - yaw)) < .7 else L
        w = L if side == D else D
        n = np.array([math.sin(best), math.cos(best)])
        f = np.array([x, z]) + n * side / 2
        y = float(s.h(f[0], f[1]))
        g.frame(f[0], max(y, float(s.h(x, z)) - .2), f[1], best + np.pi)      # -z looks at the road
        shop = b.get("k", "").startswith("commercial") or (what == "house" and s.rng.random() < (.2 if s.id == "le-mans" else .05))
        if shop and w > 5:
            c = [hex(q) for q in ("8a1f1a", "1f4a3a", "24406c", "b0722a")][int(s.rng.integers(0, 4))]
            a = min(w - 1.0, 7.0)
            g.look(geo.CLOTH, c, .3, 0, .4)
            g.flat((a / 2, 2.95, -.02), (-a / 2, 2.95, -.02), (-a / 2, 2.35, -1.7), (a / 2, 2.35, -1.7), both=True)
            g.look(geo.GLASS, (.5, .5, .5), 0, 1.4, 1.5, .8)
            g.face((a / 2, .35, -.05), (-a, 0, 0), (0, 2.0, 0))
            g.look(geo.STEEL, c, .2)
            g.box((0, 3.05, -.12), (a, .55, .12), 0, "")
            for q in range(int(a / 2.2)):                    # tables under it
                g.look(geo.STEEL, (.6, .6, .58), .2)
                tx = -a / 2 + 1.1 + q * 2.2
                g.lathe((tx, 0, -2.4), [(.05, 0), (.05, .7), (.42, .72), (.001, .75)], 7)
                for e in (-.6, .6):
                    g.box((tx + e, 0, -2.4), (.38, .45, .38))
                    if s.rng.random() < .6:
                        m = f + n * 2.4 + np.array([math.cos(best + np.pi), -math.sin(best + np.pi)]) * (tx + e)
                        s.person(m[0], m[1], math.atan2(f[0] - m[0], f[1] - m[1]) + e, "sit", .02)
        elif what == "house" and s.rng.random() < .55:
            g.look(geo.STEEL, (.62, .61, .58), .2)           # a porch or a bench and tubs
            g.box((0, 0, -.55), (1.6, .16, 1.1))
            g.look(geo.TILES, (.27, .1, .055), .4)
            g.flat((1.0, 2.75, 0), (-1.0, 2.75, 0), (-1.0, 2.35, -1.2), (1.0, 2.35, -1.2), both=True)
        g.frame()

    # ---- cars, tents, lorries in rows over a field
    def lot(s, shape, mesh_of, along, row, fill, yaw=None, gap=0.0, most=9999, inside=.8):
        """Rows over a polygon; mesh_of() -> (mesh, paint, turned) for each place; returns how many"""
        r = shape.minimum_rotated_rectangle
        if r.geom_type != "Polygon":
            return 0
        c = np.array(r.exterior.coords)[:4]
        a, b = c[1] - c[0], c[2] - c[1]
        if np.hypot(*a) < np.hypot(*b):
            a, b, c = b, a, np.roll(c, -1, 0)
        la, lb = np.hypot(*a), np.hypot(*b)
        ua, ub = a / la, b / lb
        A, B = np.meshgrid(np.arange(along / 2, la, along), np.cumsum(np.r_[row[0] / 2, np.tile(row, int(lb / sum(row)) + 2)]))
        q = c[0] + A.ravel()[:, None] * ua + B.ravel()[:, None] * ub
        rows = np.repeat(np.arange(A.shape[0]), A.shape[1])
        q += s.rng.normal(0, .12, q.shape)
        inn = shape.buffer(-inside)
        ok = contains_xy(inn, q[:, 0], q[:, 1]) & (s.rng.random(len(q)) < fill)
        q, rows = q[ok], rows[ok]
        if not len(q):
            return 0
        ok = s.out_by(q[:, 0], q[:, 1]) > gap + 2.5
        a = np.asarray(s.im)
        for dx, dz in ((0, 0), (2, 0), (-2, 0), (0, 2), (0, -2)):
            ok &= a[np.clip((q[:, 1] + dz - s.g.z0).astype(int), 0, a.shape[0] - 1), np.clip((q[:, 0] + dx - s.g.x0).astype(int), 0, a.shape[1] - 1)] == 0
        q, rows = q[ok], rows[ok]
        if len(q) > most:
            w = np.sort(s.rng.choice(len(q), most, replace=False))
            q, rows = q[w], rows[w]
        base = math.atan2(-ub[1], ub[0]) if yaw is None else yaw
        for (x, z), k in zip(q, rows):
            m, paint, turn = mesh_of()
            s.many(m, x, z, base + (np.pi if k % 2 else 0) + turn + s.rng.normal(0, .035), paint)
        return len(q)

    def pick(s, a):
        return a[int(s.rng.integers(0, len(a)))]

    def carpark(s, shape, fill=.8, most=1200):
        k = s.lot(shape, lambda: ("car%d" % s.rng.integers(0, 3) if s.rng.random() < .93 else "van0", s.pick(PAINTS), 0.0), 2.6, (5.4, 11.6), fill, most=most)
        return k

    def camp(s, shape, most=700, fires=0, heavy=.24):
        def what():
            r = s.rng.random()
            if r < heavy * .4:
                return "van1", "e8e6df", s.rng.uniform(-.2, .2)
            if r < heavy * .75:
                return "van2", "ebe8e0", s.rng.uniform(-.2, .2)
            if r < heavy:
                return "van0", s.pick(PAINTS), 0
            if r < heavy + .2:
                return "car%d" % s.rng.integers(0, 3), s.pick(PAINTS), s.rng.uniform(-.3, .3)
            return "tent%d" % s.pick([0, 0, 0, 1, 1, 2, 3]), s.pick(TENTS), s.rng.uniform(-.7, .7)
        n = s.lot(shape, what, 4.9, (5.6, 8.4), .82, most=most)
        r = np.array(shape.exterior.coords)
        x0, z0, x1, z1 = shape.bounds
        k = 0
        for _ in range(int(n * .9)):
            x, z = s.rng.uniform(x0, x1), s.rng.uniform(z0, z1)
            if shape.contains(Point(x, z)) and k < n * .3 and s.near(x, z)["d"][0] < 200 and s.out_by(x, z)[0] > 3 and not s.busy(x, z):
                s.person(x, z, s.rng.uniform(0, 6.28), "talk")
                k += 1
        fire = s.o.setdefault("fires", [])
        for _ in range(fires * 6):
            x, z = s.rng.uniform(x0, x1), s.rng.uniform(z0, z1)
            if fires > 0 and shape.contains(Point(x, z)) and s.out_by(x, z)[0] > 6 and not s.busy(x, z):
                fires -= 1
                fire.append([round(x, 1), round(z, 1)])
                for a in s.rng.uniform(0, 6.28, 4):
                    s.person(x + math.sin(a) * 1.9, z + math.cos(a) * 1.9, a + np.pi, "talk")
        s.cover(shape, -2)
        return n

    # ---- people outside the bends, marshals, photographers
    def crowd(s, s0, s1, side, rows=3, per=1.1, first=1.2, act="fan", up=0.0, fill=.75):
        """people along the fence from s0 to s1 (m), rows deep"""
        r = s.r
        n = 0
        for m in np.arange(s0, s1, per):
            i = s.t.i(m)
            nr = dict(d=np.zeros(1), i=np.array([i]), side=np.array([side]))
            lim = float(s.limit(nr)[0])
            if lim > 58:
                continue
            for k in range(rows):
                if s.rng.random() > fill * (1 - k * .1):
                    continue
                e = s.t.edge(i, side, lim + first + k * 1.05 + s.rng.uniform(-.2, .3))
                e = e + np.array([r.tx[i], r.tz[i]]) * s.rng.uniform(-.4, .4)
                if s.out_by(e[0], e[1])[0] < .3 or s.busy(*e):
                    continue
                yaw = math.atan2(-r.nx[i] * side, -r.nz[i] * side) + s.rng.normal(0, .5)
                s.person(e[0], e[1], yaw, act if s.rng.random() < .86 else "talk", up)
                n += 1
        return n

    def marshals(s):
        r = s.r
        for c in lib.read(lib.site(s.id, "road.json"))["corners"]:
            for m, side in ((c["a"] - 25, -c["side"]), (c["b"] + 15, c["side"])):
                i = s.t.i(m)
                nr = dict(d=np.zeros(1), i=np.array([i]), side=np.array([side]))
                lim = float(s.limit(nr)[0])
                if lim > 58:
                    continue
                for k in range(3):
                    e = s.t.edge(i, side, lim + .9 + .5 * (k % 2)) + np.array([r.tx[i], r.tz[i]]) * (k * 1.1 - 1)
                    if s.out_by(e[0], e[1])[0] > 0 and not s.busy(*e):
                        s.person(e[0], e[1], s.facing(*e) + s.rng.normal(0, .3), "marshal" if k < 2 else "photo")

    # ---- bridges, screens
    def bridge(s, m, y=6.0, sign=10, roof=False, c=(.72, .73, .74), wide=3.4, turn=0.0):
        """a footbridge over the road at m metres from the line, from behind one barrier to behind the other"""
        i = s.t.i(m)
        r = s.r
        lim = [float(s.limit(dict(d=np.zeros(1), i=np.array([i]), side=np.array([sd])))[0]) for sd in (1.0, -1.0)]
        lim = [min(q, 34.0) for q in lim]
        a, b = s.t.edge(i, 1.0, lim[0] + 1.5), s.t.edge(i, -1.0, lim[1] + 1.5)
        c0 = (a + b) / 2
        u = (b - a) / np.hypot(*(b - a))
        yaw = math.atan2(-u[1], u[0]) + turn
        L = float(np.hypot(*(b - a)))
        base = float(r.py[i])
        feet = min(float(s.h(*a)), float(s.h(*b))) - base
        g = s.geo("near2")
        g.frame(c0[0], base, c0[1], yaw)
        race.bridge(g, L, y, wide, c, sign, roof, feet=feet)
        g.frame()
        for e in (a, b):
            s.cover(Point(*e).buffer(6.5), 1)
        v = np.array([math.cos(yaw), -math.sin(yaw)])
        for q in range(int(L / 2.2)):                        # people on it
            e = c0 + v * s.rng.uniform(-L / 2, L / 2) + np.array([math.sin(yaw), math.cos(yaw)]) * s.rng.uniform(-1.1, 1.1)
            s.person(e[0], e[1], math.atan2(-r.tx[i], -r.tz[i]) + s.rng.normal(0, .5), "fan", y=round(base + y + .02, 2))

    def screen(s, m, side, w=11.0, sign=10):
        i = s.t.i(m)
        nr = dict(d=np.zeros(1), i=np.array([i]), side=np.array([side]))
        lim = float(s.limit(nr)[0])
        r = s.r
        for o in (3, 6, 10, 15):
            e = s.t.edge(i, side, lim + o + w * .35)
            yaw = math.atan2(r.nx[i] * side, r.nz[i] * side) - side * .75
            p = s.rect(e[0], e[1], yaw, w + 1, 6)
            if lim < 58 and s.free(p):
                g = s.geo("near2").frame(e[0], float(s.h(*e)), e[1], yaw)
                race.screen(g, w, sign)
                g.frame()
                s.cover(p)
                return True
        return False

    # ---- pits
    def building(s, name):
        for b, p in s.b:
            if b.get("n", "").startswith(name):
                s.done.add(id(p))
                return p
        return None

    def pit(s, p, make, lane=13.0, back=0.0, cars="single", y=None, solid=True, crew=1.0):
        """A pit building on its outline: its frame, the lane before it, cars and crews. make(g, L, D)."""
        x, z, yaw, L, D = s.oriented(p) if isinstance(p, Polygon) else p
        u, n = np.array([math.cos(yaw), -math.sin(yaw)]), np.array([math.sin(yaw), math.cos(yaw)])
        q = np.linspace(-L / 2, L / 2, 9)[:, None] * u + np.array([x, z])
        f = s.near(q[:, 0], q[:, 1])
        y0 = max(float(s.h(q[:, 0], q[:, 1]).max()), float(s.h(*(q + n * D * .5).T).max())) + .06 if y is None else y
        g = s.geo("pits")
        g.frame(x, y0, z, yaw)
        res = make(g, L, D)
        g.look(geo.CONCRETE, (.4, .4, .39), .5)
        g.box((0, -4, D / 2), (L, 4.0, D), 0, "bt")
        g.frame()
        s.cover(s.rect(x + n[0] * D / 2, z + n[1] * D / 2, yaw, L + 4, D + 4), 2)
        # the lane: asphalt from the building to the pit wall, following the ground
        gg = s.geo("lane")
        ks = np.linspace(-L / 2 - 14, L / 2 + 14, int(L / 7) + 4)
        lanes = []
        for a in ks:
            e = np.array([x, z]) + u * a
            dd = np.arange(0, lane + 30, .5)
            pp = e - n * dd[:, None]
            ob = s.out_by(pp[:, 0], pp[:, 1])
            w = dd[np.flatnonzero(ob < -.4)[0]] if (ob < -.4).any() else lane
            lanes.append(min(max(3.0, w), lane + 6))
        lanes = np.minimum(np.convolve(np.r_[lanes[0], lanes, lanes[-1]], [.25, .5, .25], "valid"), lanes)
        for i in range(len(ks) - 1):
            for j in range(3):
                c = []
                for k, w in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)):
                    e = np.array([x, z]) + u * ks[k] - n * lanes[k] * w / 3
                    v = max(float(s.h(*e)) + .05, y0 - .02 if abs(ks[k]) < L / 2 + 2 and w == 0 else -99)
                    c.append(geo.V(e[0], v, e[1]))
                gg.look(geo.ASPHALT, (.15, .15, .155), .3)
                uv = [(ks[k], w * 4.0) for k, w in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
                gg.quad(*c[::-1], *uv[::-1])
        for w0, col in ((.62, (.7, .7, .68)), (.92, (.7, .7, .68))):   # painted lines along it
            gg.look(geo.STEEL, col, .3)
            for i in range(len(ks) - 1):
                c = []
                for k, o in ((i, 0), (i, .14), (i + 1, .14), (i + 1, 0)):
                    e = np.array([x, z]) + u * ks[k] - n * (lanes[k] * w0 + o)
                    c.append(geo.V(e[0], float(s.h(*e)) + .075, e[1]))
                gg.quad(*c[::-1])
        s.pave.append((s.rect(x - n[0] * 6, z - n[1] * 6, yaw, L + 30, 13), 2))
        width = float(np.median(lanes))
        s.take(s.rect(x - n[0] * width / 2, z - n[1] * width / 2, yaw, L + 20, width))
        # the teams' stands on the wall, cars before their garages, people
        w = np.array([x, z]) - n * (width - .9)
        if width > 8:
            g2 = s.geo("near2").frame(w[0], float(s.h(*w)) + .05, w[1], yaw)
            race.pitwall(g2, L * .94)
            g2.frame()
        kind = cars
        m = int(L / (11 if kind == "single" else 9))
        for k in range(m):
            a = -L / 2 + (k + .5) * L / m
            c = race.TEAMS[(k // 2 * 3 + 1) % len(race.TEAMS)]
            r_ = s.rng.random()
            if r_ < .72:
                off = 3.1 if width > 7 else 1.6
                e = np.array([x, z]) + u * a - n * (off if r_ < .5 else -2.8)
                s.many("racer_" + kind, e[0], e[1], yaw + (np.pi if s.id != "spielberg" else 0) + (s.rng.normal(0, .05) if r_ < .5 else np.pi / 2), c, y=max(float(s.h(*e)) + .06, y0 if r_ >= .5 else -99))
            for _ in range(int(s.rng.integers(3, 8) * crew)):
                e = np.array([x, z]) + u * (a + s.rng.uniform(-4.5, 4.5)) - n * s.rng.uniform(-3.5, min(6.5, width - 2))
                s.person(e[0], e[1], s.rng.uniform(0, 6.28), "mech", y=round(max(float(s.h(*e)) + .06, y0 - .3), 2))
        return dict(x=x, z=z, yaw=yaw, L=L, D=D, y=y0, u=u, n=n, res=res, lane=width)

    def guests(s, f, y, many, v=-2.2, spread=1.2):
        """people on a terrace of a pit building"""
        for _ in range(many):
            e = np.array([f["x"], f["z"]]) + f["u"] * s.rng.uniform(-f["L"] / 2 + 1, f["L"] / 2 - 1) + f["n"] * (v + s.rng.uniform(-spread / 2, spread / 2))
            s.person(e[0], e[1], f["yaw"] + np.pi + s.rng.normal(0, .6), "fan", y=round(f["y"] + y, 2))

    def paddock(s, f, back=8.0, deep=78.0, team=9):
        """behind the pits: lorries in a row, the teams' houses, tents, people"""
        o = lambda a, v: np.array([f["x"], f["z"]]) + f["u"] * a + f["n"] * (f["D"] + v)
        L = f["L"]
        put = 0
        for v, kind, w, d, step in ((back + 9, "lorry", 3.0, 17.5, 4.1), (back + 33, "house", 15.5, 10, 18.5), (back + 52, "house", 15.5, 10, 18.5), (back + 68, "pagoda", 5, 5, 6.4)):
            if v > deep:
                continue
            for a in np.arange(-L / 2 + step / 2, L / 2, step):
                k = int((a + L / 2) / 38) if kind == "lorry" else int((a + L / 2) / 37)
                if kind == "lorry" and int((a + L / 2) / step) % 6 == 5:
                    continue
                e = o(a, v)
                p = s.rect(e[0], e[1], f["yaw"], w, d)
                if not s.free(p, 1.0):
                    continue
                c = race.TEAMS[(k * 3 + 1) % len(race.TEAMS)]
                turn = {"lorry": np.pi / 2, "house": np.pi if v < 45 else 0.0, "pagoda": 0.0}[kind]
                s.many(dict(lorry="lorry", house="hospitality", pagoda="pagoda")[kind], e[0], e[1], f["yaw"] + turn, c if kind != "pagoda" or s.rng.random() < .3 else "e8e8e4")
                s.take(p)
                put += 1
        for _ in range(int(L * .9)):
            e = o(s.rng.uniform(-L / 2, L / 2), s.rng.uniform(back, back + 62))
            if s.out_by(e[0], e[1])[0] > 1 and not s.busy(*e):
                s.person(e[0], e[1], s.rng.uniform(0, 6.28), "mech" if s.rng.random() < .4 else "talk")
        s.pave.append((s.rect(*o(0, back + 34), f["yaw"], L + 20, 80), 2))
        m = o(0, back + 34)
        for a in np.arange(-L / 2, L / 2 + 1, 36):
            e = o(a, back + 34)
            s.area(e[0], e[1], 45)
        return put

    # ---- all of it
    def ways_(s):
        """public roads and service ways, which stay free"""
        w = dict(motorway=13, trunk=9, primary=8, secondary=7, tertiary=6.5, residential=6, unclassified=5.5, service=4)
        for q in s.raw["roads"]:
            if q.get("c") in w and len(q["line"]) > 1 and q["c"] != "service":
                s.take(LineString(q["line"]).buffer(w[q["c"]] / 2, cap_style=2), 2)

    def finish(s):
        import town
        meshes = dict(car0=lambda: race.car(0), car1=lambda: race.car(1), car2=lambda: race.car(2), van0=lambda: race.van(0), van1=lambda: race.van(1), van2=lambda: race.van(2),
                      tent0=lambda: race.tent(0), tent1=lambda: race.tent(1), tent2=lambda: race.tent(2), tent3=lambda: race.tent(3), pagoda=race.pagoda, hospitality=race.hospitality,
                      lorry=race.lorry, racer_single=race.single_seater, racer_proto=race.prototype, heli=race.helicopter, stall=race.stall, mast=race.mast)
        #        reach, shadow, patch, grow
        how = dict(car=(400, 1, 150, 3), van=(480, 1, 190, 4), tent=(400, 1, 170, 3), pagoda=(900, 1, 200, 5), hospitality=(1500, 1, 260, 12), lorry=(1000, 1, 200, 10), racer=(260, 1, 120, 4),
                   heli=(900, 1, 300, 9), stall=(500, 1, 160, 4), mast=(2500, 0, 500, 30))
        for m, rows in sorted(s.placed.items()):
            s.bake.mesh(m, meshes[m]())
            reach, sh, size, grow = next(v for k, v in how.items() if m.startswith(k))
            q = np.array([[r[0], r[2]] for r in rows], float)
            rows = [r for r, d in zip(rows, s.near(q[:, 0], q[:, 1])["d"]) if d < reach - 40]   # (nobody on the road ever sees the others)
            if not rows:
                continue
            s.bake.many(m, rows, reach=reach, shadow=sh, size=size, grow=grow)
        for name, reach, sh, size in (("stand", 0, 1, 170), ("pits", 0, 1, 230), ("near2", 900, 1, 230), ("near", 420, 1, 230), ("lane", 900, 0, 260), ("mark", 0, 1, 400)):
            if name in getattr(s, "geos", {}):
                s.bake.chunks(name, s.geos[name], size, reach=reach, shadow=sh)
        raw, z = s.bake.save(lib.site(s.id, "built"))
        # what lies under it, for the ground's look (look.py), as town.py's ground()
        pic = Image.new("L", (s.g.nx, s.g.nz), 0)
        d = ImageDraw.Draw(pic)
        for p, code in s.pave:
            d.polygon([((x - s.g.x0) / s.g.step, (z_ - s.g.z0) / s.g.step) for x, z_ in p.exterior.coords], fill=code)
        code = np.array(pic)
        code[s.t.D < 1.0] = 0
        np.save(lib.work(s.id, "paved.npy"), code)
        s.im.save(lib.work(s.id, "stands.png"))               # (for places_real.py)
        quads = sum(c["n"] for c in s.bake.d["chunks"])
        return "built.bin %.2f MB (%.1f raw), %d quads in %d chunks, %d patches of %s" % (z / 1e6, raw / 1e6, quads, len(s.bake.d["chunks"]), len(s.bake.d["many"]),
                                                                                        {k: len(v) for k, v in s.placed.items()})


def field(s, kinds, near=420.0):
    """polygons of the map's land use of some kinds near the road, the biggest first"""
    out = []
    for b in s.raw["use"] + s.raw["infra"]:
        if b["k"] in kinds and len(b.get("ring", [])) > 3:
            p = Polygon(b["ring"]).buffer(0)
            for q in getattr(p, "geoms", [p]):
                if q.geom_type == "Polygon" and q.area > 300 and s.near(q.centroid.x, q.centroid.y)["d"][0] < near:
                    out.append(q)
    return sorted(out, key=lambda q: -q.area)


def made_up(s, m, side, off, long, deep):
    """a field beside the road: a rectangle `off` m behind the barrier at m metres"""
    i = s.t.i(m)
    lim = float(s.limit(dict(d=np.zeros(1), i=np.array([i]), side=np.array([side])))[0])
    e = s.t.edge(i, side, min(lim, 34) + off + deep / 2)
    return s.rect(e[0], e[1], math.atan2(s.r.nx[i] * side, s.r.nz[i] * side), long, deep)


def banks(s, spans):
    """[(from m, to m, side, rows)]: people behind the fence"""
    return sum(s.crowd(a, b, sd, rows) for a, b, sd, rows in spans)


def corner_spans(s, most=170, rows=4, skip=()):
    """the outside of every corner, and a little of its inside"""
    out = []
    for c in lib.read(lib.site(s.id, "road.json"))["corners"]:
        if c["name"] in skip:
            continue
        a, b = c["a"] - 20, c["b"] + 50
        if b - a > most:
            m = (a + b) / 2
            a, b = m - most / 2, m + most / 2
        out.append((a, b, -float(c["side"]), rows))
        out.append((c["s"] - 25, c["s"] + 25, float(c["side"]), 2))
    return out


def silverstone(s):
    rng = s.rng
    f = s.pit(s.building("Silverstone Wing"), lambda g, L, D: race.wing(g, L, D, rng), 13.0)
    s.guests(f, 5.12, 190)
    print("   ", s.id, "paddock", s.paddock(f))
    # the old pits, on the old start straight: the map has them as two long rows of garages
    old = next((q for q in s.t.spots if q["kind"] == "mark:oldpits"), None)
    if old is not None:
        for b, p in s.b:
            if b["k"].endswith("garages") and math.hypot(p.centroid.x - old["x"], p.centroid.y - old["z"]) < 140:
                s.done.add(id(p))
        yaw, (hl, hd) = old["yaw"] + np.pi, old["long"]
        x, z = old["x"] - math.sin(yaw) * hd, old["z"] - math.cos(yaw) * hd
        o = s.pit((x, z, yaw, hl * 2, hd * 2), lambda g, L_, D_: race.plain_pits(g, L_, D_, rng, 2), 9.0, crew=.4)
        s.guests(o, 4.4, 60, -1.0, .8)
    print("   ", s.id, s.stands())
    for m in (5870, 4358, 1472):
        s.bridge(m, 6.2 if m != 5870 else 6.6, roof=m == 5870, wide=4.2 if m == 5870 else 3.4)
    for m, sd in ((150, 1), (700, -1), (2260, -1), (2960, -1), (3620, -1), (4860, -1), (5520, -1), (5650, -1)):
        s.screen(m, sd) or s.screen(m + 60, sd)
    print("   ", s.id, s.ordinary())
    n = camps(s, 600)
    for m, sd, off, l, d in ((3350, 1, 40, 170, 110), (4560, 1, 60, 230, 150), (5250, 1, 70, 190, 120), (4060, 1, 80, 160, 120), (1700, 1, 90, 120, 90)):
        n.append(s.camp(made_up(s, m, sd, off, l, d), 420))
    c = [s.carpark(p, .72) for p in field(s, ("transit/parking",), 480)[:26]]
    print("   ", s.id, "camps", n, "cars", c)
    print("   ", s.id, "people", banks(s, corner_spans(s, 190, 4) + [(4400, 4760, 1, 2), (1330, 1560, 1, 3), (5650, 5790, 1, 3)]))
    s.marshals()
    for b in s.raw["infra"]:
        if b["k"] == "airport/helipad":
            p = np.mean(b.get("ring") or [b["at"]], 0)
            for q in range(3):
                e = p + np.array([q * 17.0 - 17, (q % 2) * 9.0])
                if s.out_by(*e)[0] > 4:
                    s.many("heli", e[0], e[1], rng.uniform(0, 6), s.pick(["c9c9c4", "1f3f6c", "8a1f1a"]))
    s.food(((330, 1), (690, 1), (2230, 1), (2960, 1), (3880, 1), (4900, 1), (5560, 1)))


def spielberg(s):
    rng = s.rng
    f = s.pit(s.building("Box"), lambda g, L, D: race.styria_pits(g, L, D, rng, 1), 13.0)
    s.guests(f, 4.86, 130, -1.6, 1.6)
    print("   ", s.id, "paddock", s.paddock(f, 6.0, 64.0))
    print("   ", s.id, s.stands())
    # the sculpture, on the meadow inside, seen from the climb and from turn 3's way down
    sp = [p for p in s.t.spots if p["kind"] == "mark:sculpture"]
    x, z, yaw = (sp[0]["x"], sp[0]["z"], sp[0]["yaw"]) if sp else (-120.0, -20.0, .6)
    g = s.geo("mark").frame(x, float(s.h(x, z)) - .2, z, yaw)
    race.sculpture(g)
    g.frame()
    s.cover(Point(x, z).buffer(17), 1)
    s.castle()
    for m, sd in ((280, -1), (560, -1), (1330, -1), (2010, -1), (3060, 1), (3800, -1), (4150, 1)):
        s.screen(m, sd) or s.screen(m + 50, sd)
    print("   ", s.id, s.ordinary())
    n = camps(s, 400, heavy=.4)
    for m, sd, off, l, d in ((900, 1, 30, 170, 90), (1650, 1, 60, 200, 90), (2450, -1, 30, 120, 60), (560, 1, 95, 190, 90), (4000, 1, 95, 220, 90)):
        n.append(s.camp(made_up(s, m, sd, off, l, d), 420, heavy=.4))
    c = [s.carpark(p, .8) for p in field(s, ("transit/parking",), 480)[:12]]
    for m, sd, off, l, d in ((3820, 1, 50, 170, 90), (250, 1, 60, 130, 70), (2150, 1, 70, 130, 90)):
        c.append(s.carpark(made_up(s, m, sd, off, l, d), .85))
    print("   ", s.id, "camps", n, "cars", c)
    print("   ", s.id, "people", banks(s, corner_spans(s, 260, 7) + [(700, 1080, 1, 6), (1420, 1760, 1, 6), (2350, 2640, 1, 5), (3180, 3500, 1, 5)]))
    s.marshals()
    for b in s.raw["infra"]:
        if b["k"] == "airport/helipad":
            p = np.mean(b.get("ring") or [b["at"]], 0)
            s.many("heli", p[0], p[1], 1.0, "8a1f1a")
            s.many("heli", p[0] + 19, p[1] - 4, 1.4, "c9c9c4")
    s.food(((320, 1), (900, 1), (1380, 1), (2080, 1), (3060, 1), (4100, 1)))


def le_mans(s):
    rng = s.rng
    seat = dict(rise=.42, row=.8, seat=race.SEATC["blue"], under="concrete", roof=None, boards=False)
    mine = [p for b, p in s.b if b["k"].endswith("grandstand") and s.near(p.centroid.x, p.centroid.y)["side"][0] < 0 and s.near(p.centroid.x, p.centroid.y)["d"][0] < 30]
    f = None
    for p in sorted(mine, key=lambda q: -q.area):
        s.done.add(id(p))
        if p.area < 500 and f is not None:
            continue
        h = s.pit(p, lambda g, L, D: race.lemans_pits(g, L, D, rng, dict(seat)), 12.0, cars="proto")
        for a, b, y in h["res"]:
            e = [np.array([h["x"], h["z"]]) + h["u"] * q[0] + h["n"] * q[1] for q in (a, b)]
            s.o["rows"].append([round(float(v), 2) for v in (e[0][0], h["y"] + y + .44, e[0][1], e[1][0], e[1][1], h["yaw"])])
        s.guests(h, 5.4, int(h["L"] * .5), -1.9, .8)
        s.guests(h, 9.1, int(h["L"] * .4), -1.9, .8)
        f = f or h
    print("   ", s.id, "paddock", s.paddock(f, 44.0, 120.0))
    t = s.building("Direction de course")
    if t is not None:
        x, z, yaw, L, D = s.oriented(t)
        n = np.array([math.sin(yaw), math.cos(yaw)])
        g = s.geo("pits").frame(x + n[0] * 6, float(s.h(x, z)), z + n[1] * 6, yaw)
        race.tower(g, 21.0, 11.0, 2)
        g.frame()
        s.cover(Point(x + n[0] * 6, z + n[1] * 6).buffer(8))
    print("   ", s.id, s.stands())
    # the bridge like half a tyre
    m = 886.0
    i = s.t.i(m)
    lim = [min(20.0, float(s.limit(dict(d=np.zeros(1), i=np.array([i]), side=np.array([sd])))[0])) for sd in (1.0, -1.0)]
    a, b = s.t.edge(i, 1.0, lim[0] + 1), s.t.edge(i, -1.0, lim[1] + 1)
    c0, u = (a + b) / 2, (b - a) / np.hypot(*(b - a))
    inner = max(12.5, float(np.hypot(*(b - a))) / 2)
    g = s.geo("mark").frame(c0[0], float(s.r.py[i]) - .2, c0[1], math.atan2(-u[1], u[0]))
    race.tyre(g, inner + 5.0, inner, 7.0, 7.4)
    g.frame()
    for e in (a, b):
        s.cover(Point(*(e + (e - c0) / np.hypot(*(e - c0)) * 4)).buffer(9), 1)
    s.bridge(12822, 6.4, roof=True, c=(.70, .70, .68))
    for m, sd in ((60, -1), (330, -1), (700, -1), (1000, -1), (1440, -1), (7560, 1), (9330, 1), (13220, -1), (13400, 1)):
        s.screen(m, sd) or s.screen(m + 60, sd)
    s.fair()
    print("   ", s.id, s.ordinary())
    n = camps(s, 420, fires=5)
    for m, sd, off, l, d in ((560, 1, 95, 170, 90), (900, -1, 40, 120, 80), (1200, -1, 24, 130, 70), (1560, 1, 30, 130, 80), (7640, 1, 45, 150, 80), (9450, 1, 40, 130, 70), (11600, -1, 30, 150, 80), (12500, 1, 40, 180, 100),
                             (13250, 1, 60, 190, 100)):
        n.append(s.camp(made_up(s, m, sd, off, l, d), 330, fires=5))
    c = [s.carpark(p, .75, 700) for p in field(s, ("transit/parking",), 330)[:40]]
    print("   ", s.id, "camps", n, "cars", c)
    print("   ", s.id, "people", banks(s, corner_spans(s, 160, 4) + [(760, 1010, 1, 5), (1020, 1330, -1, 4), (12950, 13160, 1, 3), (1370, 1520, -1, 4)]))
    s.marshals()
    s.food(((330, 1), (640, 1), (840, -1), (1100, 1), (1440, 1), (7560, 1), (9350, 1), (13260, 1)))


def camps(s, most, fires=0, heavy=.24, reach=600):
    """the map's camp sites, then its spots for more"""
    n = []
    for p in field(s, ("campground/camp_site",), reach)[:9]:
        n.append(s.camp(p, most, fires=fires, heavy=heavy))
    for q in s.t.spots:
        if q["kind"] == "camp":
            n.append(s.camp(Point(q["x"], q["z"]).buffer(q["r"] * 1.6), most // 2, fires=fires, heavy=heavy))
    return n


def food(s, where):
    """stalls, pagodas, people behind the stands"""
    k = 0
    for m, sd in where:
        i = s.t.i(m)
        lim = min(40.0, float(s.limit(dict(d=np.zeros(1), i=np.array([i]), side=np.array([sd])))[0]))
        for off in (30, 44, 60, 76):
            for q in np.arange(-26, 27, 7.4):
                e = s.t.edge(i, sd, lim + off) + np.array([s.r.tx[i], s.r.tz[i]]) * q
                yaw = math.atan2(s.r.nx[i] * sd, s.r.nz[i] * sd)
                p = s.rect(e[0], e[1], yaw, 6.4, 6)
                if not s.free(p, 3.0):
                    continue
                s.many("stall" if (k * 7) % 5 < 3 else "pagoda", e[0], e[1], yaw + (np.pi if off in (44, 76) else 0) + s.rng.normal(0, .05), s.pick(["c9c9c4", "8a1f1a", "1f3f6c", "d89a1a", "e8e8e4", "2f6a48"]))
                s.take(p)
                k += 1
                for _ in range(4):
                    w = e + np.array([math.sin(yaw), math.cos(yaw)]) * s.rng.uniform(3.4, 7) * (1 if off in (44, 76) else -1) + np.array([s.r.tx[i], s.r.tz[i]]) * s.rng.uniform(-3, 3)
                    if s.out_by(*w)[0] > 1 and not s.busy(*w):
                        s.person(w[0], w[1], s.rng.uniform(0, 6.28), "talk")
    return k


def castle(s):
    """Schloss Spielberg: four wings round a yard, corner towers with onion roofs, on its own outline; and a chapel with an onion dome in the meadows"""
    p = s.building("Schloss Spielberg")
    g = s.geo("mark")
    white, roof = (.70, .67, .58), (.17, .085, .055)

    def onion(x, z, r, h):
        g.look(geo.WINDOWS, white, .3, .4, 2.6, 3.6)
        g.lathe((x, -2, z), [(r, 0), (r, h + 2)], 8, np.pi / 8)
        g.look(geo.SEAM, (.20, .27, .24), .4, 0, .5)
        g.lathe((x, h, z), [(r + .35, -.1), (r * .95, r * .35), (r * 1.12, r * .8), (r * 1.05, r * 1.25), (r * .6, r * 1.8), (r * .28, r * 2.2), (r * .36, r * 2.5), (r * .2, r * 2.8), (.03, r * 3.8)], 12)

    if p is not None:
        x, z, yaw, L, D = s.oriented(p)
        n = np.array([math.sin(yaw), math.cos(yaw)])
        c = np.array([x, z]) + n * D / 2
        y = float(s.h(*c))
        g.frame(c[0], y, c[1], yaw)
        L, D = max(L, 38), max(D, 34)
        for x0, z0, w, d, turn in ((0, -D / 2 + 5, L, 10, 0), (0, D / 2 - 5, L, 10, 0), (-L / 2 + 5, 0, D, 10, 1), (L / 2 - 5, 0, D, 10, 1)):
            s.houses.append(None)
            e = c + np.array([math.cos(yaw), -math.sin(yaw)]) * x0 + n * z0
            s.schloss = getattr(s, "schloss", []) + [[e[0], y, e[1], yaw + turn * np.pi / 2, 1.0, *white, w, d, 11.5, 6.0, 1 + 8 * 0 + 128 * 4]]
        for a in (-1, 1):
            for b in (-1, 1):
                onion(a * L / 2, b * D / 2, 3.4, 14.5)
        g.frame()
        s.bake.many("house", s.schloss, shadow=0, size=900, grow=40)
        s.cover(p.buffer(6))
    # the chapel: beside the climb, on the outside, where the cars see it against the hill
    for m, sd, off in ((1000, 1, 90), (1050, 1, 120), (820, 1, 110), (2300, 1, 90), (1560, 1, 100)):
        i = s.t.i(m)
        e = s.t.edge(i, sd, off)
        q = Point(*e).buffer(11)
        if s.free(q, 8):
            yaw = math.atan2(-s.r.nx[i] * sd, -s.r.nz[i] * sd)
            y = float(s.h(*e))
            s.bake.many("house", [[e[0], y, e[1], yaw + np.pi / 2, 1.0, .74, .71, .62, 12.5, 7.4, 6.2, 5.0, 1 + 8 * 4 + 128 * 2]], shadow=1, grow=14)
            g.frame(e[0], y, e[1], yaw)
            onion(0, -7.6, 2.0, 12.5)
            g.frame()
            s.cover(q)
            break


def fair(s):
    """the funfair inside the first bend, its big wheel seen from the start straight; the village of tents beside it"""
    sp = [p for p in s.t.spots if p["kind"] == "mark:funfair"]
    r = s.r
    if sp:
        c = np.array([sp[0]["x"], sp[0]["z"]])
    else:
        i = s.t.i(640)
        c = s.t.edge(i, -1, 95.0)
    i = int(np.argmin(np.hypot(r.px - c[0], r.pz - c[1])))
    yaw = math.atan2(r.px[i] - c[0], r.pz[i] - c[1])
    s.t.mask.paste(1, (0, 0), s.im.resize(s.t.mask.size).point(lambda v: 255 if v else 0))
    s.t.taken = None
    import town
    town.fair(s.t, c, yaw)
    f = s.o.get("fair", {})
    f.pop("coaster", None)
    s.cover(Point(*c).buffer(46), 1)
    u, n = np.array([math.cos(yaw), -math.sin(yaw)]), np.array([math.sin(yaw), math.cos(yaw)])
    sp = [p for p in s.t.spots if p["kind"] == "mark:village"]
    v = np.array([sp[0]["x"], sp[0]["z"]]) if sp else c - u * 105 - n * 10
    k = 0
    for a in np.arange(-45, 46, 7.5):
        for b in (-24, -12, 6, 18, 30):
            e = v + u * a + n * b
            p = s.rect(e[0], e[1], yaw, 6, 6)
            if s.free(p, 2.0):
                s.many("pagoda" if k % 4 else "stall", e[0], e[1], yaw + (np.pi if b in (6, -24) else 0), s.pick(["e8e8e4", "e8e8e4", "e8e8e4", "1f3f6c", "8a1f1a"]))
                s.take(p)
                k += 1
    for _ in range(260):
        e = v + u * s.rng.uniform(-48, 48) + n * s.rng.uniform(-28, 34)
        if s.out_by(*e)[0] > 1.5 and not s.busy(*e):
            s.person(e[0], e[1], s.rng.uniform(0, 6.28), "talk")
    s.pave.append((s.rect(v[0], v[1], yaw, 104, 72), 1))
    s.area(v[0], v[1], 50)


Real.food, Real.castle, Real.fair = food, castle, fair


def build(t):
    s = Real(t)
    s.ways_()
    {"silverstone": silverstone, "spielberg": spielberg, "le-mans": le_mans}[t.id](s)
    # those near the road, and all who work there; of the others as many as may be
    P = t.o["people"]
    d = s.near(np.array([q[0] for q in P]), np.array([q[2] for q in P]))["d"]
    rank = np.array([0 if q[4] in ("marshal", "photo", "mech") else 1 for q in P]) + d / 260 + s.rng.random(len(P)) * .8
    keep = np.sort(np.argsort(rank)[:PEOPLE])
    t.o["people"] = [P[i] for i in keep if d[i] < 330]
    return s.finish()

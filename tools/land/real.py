"""real.py (v8.4): the land of the three real circuits (docs/3d-circuits.md) from the map and the real heights -> data/sites/<id>/. Called by make.py as their "terrain".

Reads tools/site/raw/<id>.json.gz, <id>_dem.npz (tools/site/extract.py), road.json (tools/site/circuits.py) and the road as built (dump.gd). Heights in the game are
metres above the sea less road.json `zero`. Writes
  ground.bin/json  the real heights, true size (a grid every 4 m); within RIM m of the road level with its edge, further out the land as it is (gentle inside
                   the barriers); under houses level; ponds and streams cut in
  edges.json       real_edges.py
  cover.png        R woods and scrub, B water, A open ground (as everywhere); no woods inside the barriers
  site.json        {kind: "wild", real: true, biome, weather, origin {lon, lat, kx, ky}, zero, water: [...]}
  spots.json       as everywhere: [{kind, x, z, r, y, yaw (its front looks there), s, side, long: [half length across yaw, half depth], name}], here at the true places:
                   mark:* (docs/3d-circuits.md), "stand" (every real grandstand), "bridge" (footbridges over the road: side 0, yaw along the road, long[0] = half its
                   span), "camp", "farm", "village", "church", "helipad", "start", "lookout"
  houses.json      {houses: [{kind, h (m), est (1: h is a guess), name, d (m from the road's edge), y (the ground there), poly: [[x, z] ...], holes}]} the real outlines within
                   900 m, nearest first; kind: stand pits house garage shed hall works shop church farm hut roof school hotel hangar tower museum
  lines.json       {lines: [{kind, w (m), name, line: [[x, z] ...]}]} not the race's road: raceway (side tracks), pit (pit lanes), road, service, track, path, steps, rail, runway,
                   taxiway, hedge, fence, wall, trees (rows), stream, power, bridge
  fields.json      {areas: [{kind, name, poly, holes}], trees: [[x, z] ...], masts: [[x, z] ...]}: grass meadow wheat rape barley stubble pasture parking camp gravel (the traps) wood scrub
                   residential industrial farmyard fairway green tee bunker rough pitch apron helipad paved solar
Names: places and corners only; what carries a brand's name has none.
"""
import re

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

import lib
import real_edges
import real_map as rm
import terrain
from lib import fbm, smoothstep

MARGIN = {"silverstone": 900.0, "spielberg": 900.0, "le-mans": 700.0}
REACH = 900.0      # m: houses
RIM = 10.0         # m level beside the road
DROP = (0.28, 0.06)  # m the ground lies under the road, and beside it (the run-off is flush with the road; the other tracks have 0.25)
BLUR = {"silverstone": 5.0, "spielberg": 9.0, "le-mans": 34.0}
WEATHER = {"silverstone": "breezy", "spielberg": "after rain", "le-mans": "evening"}
CROPS = {"silverstone": ["wheat", "barley", "rape", "wheat", "stubble"], "spielberg": ["wheat", "maize", "meadow", "barley"], "le-mans": ["wheat", "maize", "stubble", "sunflower"]}
# by hand: landmarks that no outline gives: (kind, near x, z, radius, side it looks to: None = the road)
MARKS = {
    "silverstone": [("start", -250, 330, 24), ("mark:tower", 215, -640, 10), ("lookouts", 6)],
    "spielberg": [("mark:sculpture", -345, 60, 16), ("start", 60, 130, 22), ("lookouts", 7)],
    "le-mans": [("mark:funfair", -930, -1960, 45), ("mark:village", -1290, -1760, 45), ("start", -1060, -1560, 22), ("lookouts", 8)],
}
PITS = {"silverstone": ("Silverstone Wing", "mark:wing"), "spielberg": ("Box", "mark:pits"), "le-mans": ("Tribunes T34", "mark:pits")}
HEIGHTS = dict(stand=9.0, pits=11.0, house=6.5, garage=2.8, shed=2.6, hall=7.0, works=8.5, shop=6.5, church=12.0, farm=7.5, hut=3.0, roof=4.5, school=7.5, hotel=11.0, hangar=8.0, tower=20.0, museum=9.0)


def kind_of(b, size):
    k, n = b["k"], (b.get("n") or "")
    sub, cl = k.split("/")
    if cl == "grandstand" or "ribune" in n or "ribüne" in n:
        return "stand"
    table = dict(garage="garage", garages="garage", shed="shed", allotment_house="hut", hut="hut", cabin="hut", roof="roof", shelter="roof", carport="roof", church="church", chapel="church",
                 cathedral="church", school="school", hotel="hotel", hangar="hangar", barn="farm", cowshed="farm", farm="farm", farm_auxiliary="farm", stable="farm", greenhouse="shed",
                 industrial="works", warehouse="works", manufacture="works", retail="shop", supermarket="shop", commercial="hall", office="hall", museum="museum", service="shed",
                 house="house", detached="house", semidetached_house="house", terrace="house", residential="house", apartments="house", bungalow="house", farmhouse="house")
    if cl in table:
        return table[cl]
    if sub == "education":
        return "school"
    if sub == "agricultural":
        return "farm"
    if "Museum" in n or "Musée" in n:
        return "museum"
    return "shed" if size < 26 else "garage" if size < 55 else "house" if size < 320 else "hall" if size < 1500 else "works"


def plain(name, kind):
    """a name without a brand, or None"""
    if not name:
        return None
    if kind == "stand":
        m = re.match(r"(Tribunes? T?\d+)", name)
        if m:
            return re.sub(r"T(\d)", r"\1", m.group(1).replace("Tribunes", "Tribune"))
        if "Bull" in name:
            return "Tribüne West"
        if "Automobile club" in name:
            return "Tribune 18"
        return re.sub(r" ?\b(Jim|Six)\b ?", " ", name).strip()
    if kind in ("church", "school", "museum") and not re.search(r"Academy|UTC", name):
        return name
    return {"Silverstone Wing": "Wing", "Box": "Boxengasse"}.get(name)


def box_of(ring):
    """smallest rectangle round a ring: middle, half length, half depth, unit vector along it"""
    q = np.array(Polygon(ring).minimum_rotated_rectangle.exterior.coords)[:4]
    a, b = q[1] - q[0], q[2] - q[1]
    if np.hypot(*a) < np.hypot(*b):
        a, b = b, a
    return q.mean(0), np.hypot(*a) / 2, np.hypot(*b) / 2, a / np.hypot(*a)


def beside(road, g, x, z):
    q = road.near(np.array([float(x)]), np.array([float(z)]))
    return {k: v[0] for k, v in q.items()}


def spot(road, g, kind, x, z, r, **more):
    q = beside(road, g, x, z)
    i = int(q["i"])
    px, pz = road.px[i], road.pz[i]
    e = dict(kind=kind, x=round(float(x), 1), z=round(float(z), 1), r=round(float(r), 1), y=0.0, yaw=round(float(np.arctan2(px - x, pz - z)), 3), s=round(float(road.s(i) % road.length), 1),
             side=float(q["side"]), d=round(float(q["d"]), 1))
    e.update({k: v for k, v in more.items() if v is not None})
    return e


def outline_spot(road, g, kind, ring, **more):
    """a place on a real outline: its front is the long side towards the road"""
    c, a, b, u = box_of(ring)
    n = np.array([-u[1], u[0]])
    q = beside(road, g, *c)
    to = np.array([road.px[int(q["i"])], road.pz[int(q["i"])]]) - c
    n = n if n @ to > 0 else -n
    return spot(road, g, kind, c[0], c[1], np.hypot(a, b), **dict(dict(long=[round(float(a), 1), round(float(b), 1)], yaw=round(float(np.arctan2(n[0], n[1])), 3)), **more))


def build(tid):
    road = lib.Road(tid)
    head = real_edges.build(tid)
    edges = lib.read(lib.site(tid, "edges.json"))
    r, way = rm.raw(tid), rm.info(tid)
    zero = way["zero"]
    sd = lib.seed(tid)
    rng = np.random.default_rng(sd)
    g = lib.Ground.around(road, MARGIN[tid])
    x, z = g.mesh()
    q = road.near(x, z)
    d = q["d"]
    # how far beyond the road's edge the barrier stands, for every point of the grid
    n = len(edges["wall"][0])
    e = np.rint(((q["i"] + q["f"]) * road.seg_len) / edges["step"]).astype(int) % n
    wall = np.stack([np.where(np.array(w) < 0, 14.0, w) for w in edges["wall"]])
    wall = ndimage.maximum_filter1d(wall, 3, axis=1, mode="wrap")
    wall = wall[np.where(q["side"] > 0, 0, 1), e]
    # 1. the real heights
    dem = rm.Dem(tid)
    b = ndimage.gaussian_filter(dem.h, BLUR[tid] / dem.step)
    h = dem.at(x, z, a=b) - zero
    if tid == "le-mans":  # (the model is coarse there: small bumps, not beside the road)
        h = h + 0.35 * fbm(g, 60, 3, 0.5, sd + 1) * smoothstep(12, 45, d)
    # 2. water: ponds by their outlines, streams along their lines
    water, wet = [], np.zeros(h.shape)
    pools = [o for o in r["water"] if "ring" in o and not o["k"].startswith(("human_made", "river")) and rm.area(o["ring"]) > 90]
    for o in sorted(pools, key=lambda o: -rm.area(o["ring"])):
        a = np.array(o["ring"])
        if a[:, 0].max() < g.x0 + 12 or a[:, 1].max() < g.z0 + 12 or a[:, 0].min() > x[0, -1] - 12 or a[:, 1].min() > z[-1, 0] - 12:
            continue
        P = Polygon(a).buffer(0)
        P = P.intersection(Polygon([(g.x0, g.z0), (x[0, -1], g.z0), (x[0, -1], z[-1, 0]), (g.x0, z[-1, 0])]))
        P = max(getattr(P, "geoms", [P]), key=lambda s: s.area)
        if P.geom_type != "Polygon" or P.area < 90:
            continue
        ring = np.array(P.exterior.coords)[:-1]
        nearest = road.near(ring[:, 0], ring[:, 1])["d"].min()
        if nearest < 7.0:
            continue
        mask = rm.soft(g, [ring.tolist()])
        level = round(float(np.percentile(g.height(ring[:, 0], ring[:, 1], h), 15)) - 0.25, 2)
        k0, k1 = np.nonzero(mask.any(1))[0][[0, -1]]
        i0, i1 = np.nonzero(mask.any(0))[0][[0, -1]]
        c = (slice(max(k0 - 8, 0), k1 + 9), slice(max(i0 - 8, 0), i1 + 9))
        m = mask[c]
        into = ndimage.distance_transform_edt(m > 0.5) * g.step
        out = ndimage.distance_transform_edt(m <= 0.05) * g.step
        low = level - 0.35 - 1.7 * smoothstep(0, 14, into)
        bank = np.minimum(h[c], level + 0.35 + 0.3 * out)
        bank = np.where(out < 28, np.maximum(bank, level + 0.3 * smoothstep(0, 6, out) + 0.05), h[c])   # (no water hanging over the land below it)
        h[c] = np.where(m > 0.5, low, np.where(out < 28, bank, h[c]))
        wet[c] = np.maximum(wet[c], np.where(m > 0.3, 1.0, 0.6 * (1 - smoothstep(0, 10, out))))
        water.append(dict(kind="lake", level=level, poly=np.round(ring, 1).tolist()))
    def window(a, c, m):
        """the part of the grid within m of the points (a, c)"""
        k0, k1 = (int(np.clip((v - g.z0) // g.step, 0, g.nz)) for v in (np.min(c) - m, np.max(c) + m + g.step))
        i0, i1 = (int(np.clip((v - g.x0) // g.step, 0, g.nx)) for v in (np.min(a) - m, np.max(a) + m + g.step))
        return slice(k0, k1 + 1), slice(i0, i1 + 1)

    streams = []
    for o in r["water"]:
        if "line" not in o or o["k"] in ("spring/spring",) or len(o["line"]) < 2:
            continue
        L = LineString(o["line"])
        u = np.arange(0, L.length, 6.0)
        if len(u) < 8:
            continue
        p = np.array([L.interpolate(v).coords[0] for v in u])
        ok = (road.near(p[:, 0], p[:, 1])["d"] > 16) & (p[:, 0] > g.x0 + 5) & (p[:, 0] < x[0, -1] - 5) & (p[:, 1] > g.z0 + 5) & (p[:, 1] < z[-1, 0] - 5)
        for piece in np.split(np.arange(len(p)), np.nonzero(np.diff(ok.astype(int)))[0] + 1):
            if ok[piece[0]] and len(piece) > 12:
                streams.append((len(piece), 3.2 if "river" in o["k"] else 1.0, p[piece]))
    # (the longest dozen become water in the game; all of them are in lines.json)
    streams.sort(key=lambda s: -s[0] * s[1])
    for _, half, p in streams[:12]:
        y = g.height(p[:, 0], p[:, 1], h)
        if y[-1] > y[0]:
            p, y = p[::-1], y[::-1]
        y = ndimage.gaussian_filter1d(np.minimum.accumulate(ndimage.gaussian_filter1d(y, 5)), 5) - 0.5
        line = np.c_[p, y, np.full(len(p), half)]
        c = window(p[:, 0], p[:, 1], 24)
        rr, lev, hf = terrain.along(line, x[c], z[c])
        near = rr < half + 9
        h[c] = np.where(near, np.where(rr < half, np.minimum(h[c], lev - 0.45), np.minimum(h[c], lev + 0.1 + 0.55 * (rr - half))), h[c])
        wet[c] = np.maximum(wet[c], np.where(rr < half + 1.2, 0.95 if half > 2 else 0.8, 0.5 * (1 - smoothstep(half, half + 5, rr))))
        water.append(dict(kind="river", line=np.round(line[::2], 2).tolist()))
    # 3. the houses
    houses, stands = [], []
    course = unary_union([LineString(np.c_[road.px, road.pz][list(range(i, min(i + 41, road.count))) + ([0] if i + 41 > road.count else [])]) for i in range(0, road.count, 40)])
    seen = set()
    for o in sorted(r["buildings"], key=lambda o: ("part" in o, -rm.area(o["ring"]))):
        size = rm.area(o["ring"])
        if size < 12 or (tid == "le-mans" and size < 18):
            continue
        a = np.array(o["ring"])
        c = a.mean(0)
        near = road.near(a[:, 0], a[:, 1])["d"]
        if near.min() > REACH or near.min() < 1.0 or not (g.x0 + 8 < a[:, 0].min() and a[:, 0].max() < x[0, -1] - 8 and g.z0 + 8 < a[:, 1].min() and a[:, 1].max() < z[-1, 0] - 8):
            continue
        key = (round(c[0]), round(c[1]))
        if key in seen or ("part" in o and tid != "silverstone"):
            continue
        seen.add(key)
        kind = "pits" if o.get("n") == PITS[tid][0] else kind_of(o, size)
        e = dict(kind=kind, d=round(float(near.min()), 1), poly=np.round(a, 1).tolist())
        name = plain(o.get("n"), kind)
        if name:
            e["name"] = name
        high = o.get("h") or (o["f"] * 3.1 + 1.0 if o.get("f") else None)
        if kind == "pits":
            high = {"silverstone": 16.0, "spielberg": 13.0, "le-mans": 15.0}[tid]
        if high is None or not 2 < high < 45:
            v = HEIGHTS[kind] * (1 + 0.12 * rng.standard_normal())
            if kind == "stand":
                v = np.clip(4 + box_of(a)[2] * 0.62, 5, 17)
            if kind == "house" and size > 600:
                v = 9.0 + 3 * rng.random()
            high = round(float(v), 1)
            e["est"] = 1
        e["h"] = round(float(high), 1)
        if "part" in o:
            e["part"] = 1
        if o.get("holes"):
            e["holes"] = o["holes"]
        houses.append(e)
    houses.sort(key=lambda e: e["d"])
    # level under them (not the stands: they stand on their banks)
    label = np.zeros(h.shape, np.int32)
    flat = [e for e in houses if e["kind"] != "stand" and "part" not in e]
    big = rm.Paint(g.x0, g.z0, 0, 0, g.step)
    big.w, big.h = g.nx, g.nz
    im = Image.new("I", (g.nx, g.nz), 0)
    from PIL import ImageDraw
    dr = ImageDraw.Draw(im)
    for k, e in enumerate(flat):
        dr.polygon(big.px(e["poly"]), fill=k + 1, outline=k + 1)
    label = np.asarray(im)
    mean = np.bincount(label.ravel(), h.ravel(), len(flat) + 1) / np.maximum(np.bincount(label.ravel(), None, len(flat) + 1), 1)
    m = (label > 0).astype(float)
    t0 = ndimage.gaussian_filter(m, 1.2)
    want = ndimage.gaussian_filter(m * mean[label], 1.2) / np.maximum(t0, 1e-4)
    w = np.maximum(smoothstep(0.05, 0.45, t0), m)
    h = np.where(wet > 0.5, h, h * (1 - w) + np.where(label > 0, mean[label], want) * w)
    # 4. the places
    spots = []
    pit = next(e for e in r["buildings"] if e.get("n") == PITS[tid][0])
    spots.append(outline_spot(road, g, PITS[tid][1], pit["ring"]))
    for e in houses:
        if e["kind"] == "stand" and rm.area(e["poly"]) > 150 and "part" not in e:
            stands.append(outline_spot(road, g, "stand", e["poly"], name=e.get("name"), h=e["h"]))
        if e["kind"] == "church":
            spots.append(outline_spot(road, g, "church", e["poly"], name=e.get("name")))
    if tid == "silverstone":
        old = sorted((e for e in houses if -760 < np.mean([p[1] for p in e["poly"]]) < -640 and -60 < np.mean([p[0] for p in e["poly"]]) < 330), key=lambda e: -rm.area(e["poly"]))[:2]
        c = np.vstack([np.array(e["poly"]) for e in old])
        spots.append(outline_spot(road, g, "mark:oldpits", np.array(Polygon(c).convex_hull.exterior.coords)[:-1].tolist()))
    if tid == "spielberg":
        for s in stands:
            if s.get("name") == "Start/Ziel Tribüne":
                s["kind"] = "mark:grandstand"
    if tid == "le-mans":
        row = [np.array(e["poly"]) for e in houses if e["kind"] == "stand" and np.mean(np.array(e["poly"])[:, 0]) < -1150 and -2140 < np.mean(np.array(e["poly"])[:, 1]) < -1480]
        spots.append(outline_spot(road, g, "mark:grandstands", np.array(Polygon(np.vstack(row)).convex_hull.exterior.coords)[:-1].tolist()))
    spots += stands
    # bridges over the road
    spans = [(LineString(o["line"]), o.get("n") or "") for o in r["infra"] if o["k"].startswith("bridge/") and "line" in o]
    spans += [(LineString(np.array([box_of(o["line"])[0] - box_of(o["line"])[3] * box_of(o["line"])[1], box_of(o["line"])[0] + box_of(o["line"])[3] * box_of(o["line"])[1]])), o["tags"].get("name", ""))
              for o in r["osm"] if o["tags"].get("man_made") == "bridge" and len(o["line"]) > 4]
    got = []
    for L, name in spans:
        c = L.intersection(course)
        for p in [c] if c.geom_type == "Point" else [p for p in getattr(c, "geoms", []) if p.geom_type == "Point"]:
            i = int(cKDTree(np.c_[road.px, road.pz]).query((p.x, p.y))[1])
            if any(abs(i - j) * road.seg_len < 25 for j in got):
                continue
            a = np.array(L.coords)
            u = (a[-1] - a[0]) / max(np.hypot(*(a[-1] - a[0])), 1e-6)
            if abs(u @ np.array([road.tx[i], road.tz[i]])) > 0.75 or L.length < 2 * road.hw[i]:
                continue
            got.append(i)
            mark = {"silverstone": "mark:bridge", "le-mans": "mark:footbridge" if "Dunlop" in name or "Goodyear" in name else "bridge"}.get(tid, "bridge")
            spots.append(dict(kind=mark, x=round(float(p.x), 1), z=round(float(p.y), 1), r=round(float(L.length / 2), 1), y=round(float(road.py[i]), 2), yaw=round(float(np.arctan2(road.tx[i], road.tz[i])), 3),
                              s=round(float(road.s(i) % road.length), 1), side=0.0, long=[round(float(L.length / 2), 1), 2.0], d=0.0))
    # what stands in the way, and how much room there is anywhere
    inside = d < np.maximum(wall, 1.0) + 3.0
    side = rm.soft(g, [], lines=[o["line"] for o in r["osm"] if o["tags"].get("highway") == "raceway"] + [o["line"] for o in r["roads"] if "line" in o and o["c"] in
                                                                                                                     ("primary", "secondary", "tertiary", "residential", "unclassified", "motorway", "trunk")], width=9.0)
    built = rm.soft(g, [e["poly"] for e in houses])
    woods = rm.soft(g, [o["ring"] for o in r["land"] if o["k"] in rm.WOODS and "ring" in o], [hh for o in r["land"] if o["k"] in rm.WOODS for hh in o.get("holes", [])])
    block = inside | (side > 0.2) | (built > 0.02) | (wet > 0.5)
    block[0] = block[-1] = block[:, 0] = block[:, -1] = True
    room = ndimage.distance_transform_edt(~block) * g.step
    steep = ndimage.gaussian_filter(np.hypot(*np.gradient(h, g.step)), 3)

    def place(kind, px, pz, rad, far=1e9, trees=True, **more):
        """the free place nearest to (px, pz)"""
        c = window([px], [pz], min(far, 700.0) + 8)
        X, Z = x[c], z[c]
        if not X.size:
            return None   # (outside the land)
        cost = np.hypot(X - px, Z - pz) + 250 * steep[c] + (120 * woods[c] if trees else 0)
        for s in spots:
            if s["side"] != 0 and "long" not in s:
                cost = np.where(np.hypot(X - s["x"], Z - s["z"]) < rad + min(s["r"], 40) + 4, np.inf, cost)
        cost = np.where(room[c] < rad + 1, np.inf, cost)
        k = int(np.argmin(cost))
        if not np.isfinite(cost.flat[k]) or np.hypot(X.flat[k] - px, Z.flat[k] - pz) > far:
            return None
        s = spot(road, g, kind, X.flat[k], Z.flat[k], rad, **more)
        spots.append(s)
        return s

    for m_ in MARKS[tid]:
        if m_[0] != "lookouts":
            place(*m_)
    for o in r["infra"]:
        if o["k"] == "airport/helipad":
            p = o.get("at") or np.mean(o["ring"], 0)
            if road.near(np.array([p[0]]), np.array([p[1]]))["d"][0] < 700 and g.x0 + 40 < p[0] < x[0, -1] - 40 and g.z0 + 40 < p[1] < z[-1, 0] - 40:
                spots.append(spot(road, g, "helipad", p[0], p[1], 14.0))
    camps = 0
    for o in sorted((o for o in r["use"] if o["k"] == "campground/camp_site"), key=lambda o: -rm.area(o["ring"])):
        c = Polygon(o["ring"]).buffer(0).representative_point()
        rad = float(np.clip(np.sqrt(rm.area(o["ring"]) / np.pi) * 0.7, 12, 60))
        if camps < 10 and place("camp", c.x, c.y, min(rad, 34), far=60, trees=False):
            camps += 1
    if camps < 3:
        for a in (0.2, 0.45, 0.7):
            i = int(a * road.count)
            place("camp", road.px[i] + road.nx[i] * 160, road.pz[i] + road.nz[i] * 160, 30, far=300)
    farms = 0
    for o in sorted((o for o in r["use"] if o["k"] == "agriculture/farmyard"), key=lambda o: road.near(*np.array(o["ring"]).T)["d"].min()):
        c = np.mean(o["ring"], 0)
        if farms < 4 and place("farm", c[0], c[1], 14.0, far=120):
            farms += 1
    homes = [np.mean(e["poly"], 0) for e in houses if e["kind"] == "house"]
    if len(homes) > 20:
        homes = np.array(homes)
        count = np.array([len(c) for c in cKDTree(homes).query_ball_point(homes, 90)])
        away = road.near(homes[:, 0], homes[:, 1])["d"]
        c = homes[np.argmax(count - 0.02 * away)]
        s = place("village", c[0], c[1], 20.0, far=200)
    # people at the corners, behind the barrier on the outside
    wanted = next(m_[1] for m_ in MARKS[tid] if m_[0] == "lookouts")
    for c in sorted(way["corners"], key=lambda c: -c["turn"] / (1 + c["r"] / 80)):
        if wanted <= 0:
            break
        i = int(c["s"] / road.seg_len) % road.count
        w = edges["wall"][0 if c["side"] < 0 else 1][int(c["s"] / edges["step"]) % n]
        lat = -c["side"] * (road.hw[i] + max(w, 6.0) + 16)
        if place("lookout", road.px[i] + road.nx[i] * lat, road.pz[i] + road.nz[i] * lat, 9.0, far=45, trees=False):
            wanted -= 1
    for s in spots:  # level
        if s["side"] == 0:
            continue
        if "long" in s:
            s["y"] = float(g.height(np.array([s["x"]]), np.array([s["z"]]), h)[0])
            continue
        c = window([s["x"]], [s["z"]], s["r"] * 1.6 + 14)
        rr = np.hypot(x[c] - s["x"], z[c] - s["z"])
        s["y"] = float(h[c][rr < s["r"]].mean()) if (rr < s["r"]).any() else float(g.height(np.array([s["x"]]), np.array([s["z"]]), h)[0])
        t = (1 - smoothstep(s["r"], s["r"] * 1.6 + 10, rr)) * (0.4 if s["kind"] == "village" else 0.8 if s["kind"] in ("camp", "farm") else 1.0)
        h[c] = np.where(wet[c] > 0.5, h[c], h[c] * (1 - t) + s["y"] * t)
    # 5. the road: level beside it, gentle inside the barriers
    h = terrain.fit(road, g, h, q, rim=RIM, reach=20.0, drop=DROP)
    at = ndimage.gaussian_filter((d < np.minimum(wall, 60) + 2).astype(float), 1.5)
    h = terrain.steepest(g, h, d, 0.13, at * (d > 6), rounds=40)
    h = terrain.fit(road, g, h, q, rim=RIM * 0.75, reach=12.0, rounds=40, drop=DROP)
    h = terrain.tuck(road, g, h, gap=0.08)
    g.h = h.astype(np.float32)
    for s in spots:
        if s["side"] != 0:
            s["y"] = round(float(g.height(np.array([s["x"]]), np.array([s["z"]]))[0]), 2)
    for e in houses:
        a = np.array(e["poly"])
        e["y"] = round(float(g.height(a[:, 0], a[:, 1]).min()), 2)
    g.save(tid)
    lib.write(lib.site(tid, "spots.json"), spots)
    lib.write(lib.site(tid, "houses.json"), dict(houses=houses))
    lib.write(lib.site(tid, "site.json"), dict(kind="wild", real=True, biome=road.theme, weather=WEATHER[tid], origin=way["origin"], zero=zero, water=water))
    # 6. the cover
    scrub = rm.soft(g, [o["ring"] for o in r["land"] if o["k"] in rm.SCRUB and "ring" in o])
    rows = [o["line"] for o in r["land"] if o["k"] == "tree/tree_row" and "line" in o]
    keep = smoothstep(1.5, 6.0, d - np.maximum(wall, 0.5))
    trees = np.maximum(np.maximum(woods, 0.4 * scrub), 0.5 * rm.soft(g, [], lines=rows, width=4.0))
    trees = trees * keep * (1 - np.clip(built * 3, 0, 1)) * (1 - smoothstep(0.1, 0.5, side)) * (1 - smoothstep(0.3, 0.6, wet))
    for s in spots:
        if "long" in s or s["kind"] in ("camp", "church"):
            continue
        trees *= smoothstep(s["r"], s["r"] + 8, np.hypot(x - s["x"], z - s["z"]))
    rock = 0.6 * smoothstep(0.75, 1.1, ndimage.gaussian_filter(g.steep(), 0.7)) * (d > 12)
    open_ = np.clip(1 - trees - rock - (wet > 0.9), 0.004, 1)
    c = np.stack([trees, rock, wet, open_], -1)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(lib.site(tid, "cover.png"))
    more = lines_and_fields(tid, road, g, r, d, x, z, wall, rng)
    slope = g.steep()[(d > 1) & (d < np.minimum(wall, 40))]
    return "%s; %d x %d, %.1f MB, %.1f..%.1f m, run-off's slope mean %.1f %% 99th %.1f %%; %d houses (%d stands), %d spots, %d waters, %s" % (
        head, g.nx, g.nz, g.h.nbytes / 1e6, g.h.min(), g.h.max(), slope.mean() * 100, np.percentile(slope, 99) * 100, len(houses), len(stands), len(spots), len(water), more)


def lines_and_fields(tid, road, g, r, d, x, z, wall, rng):
    out = []
    own = unary_union([Polygon(np.r_[np.c_[road.px + road.nx * (road.hw + 1), road.pz + road.nz * (road.hw + 1)][i:i + 26], np.c_[road.px - road.nx * (road.hw + 1), road.pz - road.nz * (road.hw + 1)][i:i + 26][::-1]]).buffer(0.5)
                       for i in range(0, road.count - 1, 25)])
    area = Polygon([(g.x0 + 2, g.z0 + 2), (x[0, -1] - 2, g.z0 + 2), (x[0, -1] - 2, z[-1, 0] - 2), (g.x0 + 2, z[-1, 0] - 2)])

    def add(kind, line, w, name=None, off=None, least=6.0):
        s = LineString(line).intersection(area)
        if off is not None:
            s = s.difference(off)
        for p in getattr(s, "geoms", [s]):
            if p.geom_type == "LineString" and p.length > least:
                e = dict(kind=kind, w=w, line=np.round(np.array(p.simplify(0.15).coords), 1).tolist())
                if name:
                    e["name"] = name
                out.append(e)

    wide = own.buffer(1.0)
    for o in r["osm"]:
        t = o["tags"]
        if t.get("highway") == "raceway" and len(o["line"]) > 1:
            name = t.get("name", "")
            pit = any(k in name for k in ("Pit", "Boxen", "pit"))
            # (what runs along the race's road is the race's road)
            L = LineString(o["line"])
            if L.intersection(own).length > 0.75 * L.length:
                continue
            add("pit" if pit else "raceway", o["line"], 10.0 if pit else (5.0 if t.get("sport") == "karting" else 9.0), None, own)
    table = dict(motorway=("road", 11), trunk=("road", 9), primary=("road", 8), secondary=("road", 7), tertiary=("road", 6), unclassified=("road", 5), residential=("road", 5.5), living_street=("road", 5),
                 service=("service", 4), track=("track", 3), footway=("path", 2), path=("path", 1.5), cycleway=("path", 2.5), bridleway=("path", 2), pedestrian=("path", 4), steps=("steps", 2),
                 unknown=("service", 3.5))
    for o in r["roads"]:
        if "line" not in o:
            continue
        kind, w = ("rail", 3) if o["r"] == "rail" else table.get(o["c"], ("service", 4))
        L = LineString(o["line"])
        if L.intersection(wide).length > 0.6 * L.length:
            continue
        add(kind, o["line"], o.get("w") or w, None, own)
    seen = set()
    near = lambda l: road.near(np.array(l)[:, 0], np.array(l)[:, 1])["d"]  # noqa: E731
    e = lib.read(lib.site(tid, "edges.json"))
    m = len(e["wall"][0])

    def beyond(l):
        """not the race's own barrier: further out than it"""
        p = np.array(l, float)
        q = road.near(p[:, 0], p[:, 1])
        k = np.rint((q["i"] + q["f"]) * road.seg_len / e["step"]).astype(int) % m
        w = np.array(e["wall"])[np.where(q["side"] > 0, 0, 1), k]
        return bool(np.median(q["d"] - np.where(w < 0, 60, w)) > 2.0)
    for o in [dict(k="barrier/" + o["tags"]["barrier"], line=o["line"]) for o in r["osm"] if "barrier" in o["tags"]] + r["infra"]:
        if "line" not in o or len(o["line"]) < 2:
            continue
        sub, cl = o["k"].split("/")
        key = (cl, tuple(np.round(np.mean(o["line"], 0))))
        if key in seen:
            continue
        seen.add(key)
        if sub == "barrier" and cl in ("fence", "wall", "hedge", "guard_rail", "retaining_wall") and near(o["line"]).min() < 750 and (cl == "hedge" or beyond(o["line"])):
            add(dict(guard_rail="fence", retaining_wall="wall").get(cl, cl), o["line"], dict(hedge=1.6).get(cl, 0.2), None, wide)
        elif sub == "airport" and cl in ("runway", "taxiway"):
            add(cl, o["line"], 45.0 if cl == "runway" else 12.0, None, own)
        elif sub == "power" and cl in ("power_line", "minor_line"):
            add("power", o["line"], 1.0)
        elif sub == "bridge" and near(o["line"]).min() > 2:
            add("bridge", o["line"], 3.0)
    for o in r["land"]:
        if o["k"] == "tree/tree_row" and "line" in o:
            add("trees", o["line"], 5.0, None, wide)
    for o in r["water"]:
        if "line" in o:
            add("stream", o["line"], 2.0, None, wide)
    table = {"managed/grass": "grass", "agriculture/meadow": "meadow", "transit/parking": "parking", "campground/camp_site": "camp", "forest/wood": "wood", "forest/forest": "wood", "shrub/scrub": "scrub",
             "shrub/heath": "scrub", "residential/residential": "residential", "developed/industrial": "industrial", "developed/commercial": "industrial", "developed/retail": "industrial", "agriculture/farmyard": "farmyard",
             "golf/fairway": "fairway", "golf/green": "green", "golf/tee": "tee", "golf/bunker": "bunker", "golf/rough": "rough", "recreation/pitch": "pitch", "airport/apron": "apron", "airport/helipad": "helipad",
             "pedestrian/pedestrian": "paved", "power/generator": "solar", "grass/grass": "grass", "grass/grassland": "meadow", "park/park": "grass", "cemetery/cemetery": "grass", "horticulture/garden": "grass"}
    areas, trees, masts = [], [], []
    for o in r["use"] + r["land"] + r["infra"]:
        if "at" in o:
            p = o["at"]
            if area.contains(Point(p)):
                if o["k"] == "tree/tree" and road.near(np.array([p[0]]), np.array([p[1]]))["d"][0] > 2:
                    trees.append(p)
                elif o["k"] in ("tower/lighting", "transportation/street_lamp"):
                    masts.append(p)
            continue
        if "ring" not in o or o["k"] in rm.STONES:
            continue
        kind = table.get(o["k"])
        if o["k"] == "agriculture/farmland":
            kind = CROPS[tid][int(abs(np.sum(o["ring"][0]))) % len(CROPS[tid])]
        if kind is None:
            continue
        areas.append((kind, o["ring"], o.get("holes")))
    areas += [("gravel", q, None) for q in rm.gravel(tid)]
    res, seen = [], set()
    for kind, ring, holes in areas:
        s = Polygon(ring).buffer(0).intersection(area).simplify(0.4)
        for p in getattr(s, "geoms", [s]):
            if p.geom_type == "Polygon" and p.area > 15:
                key = (kind, round(p.centroid.x), round(p.centroid.y))
                if key in seen:
                    continue
                seen.add(key)
                e = dict(kind=kind, poly=np.round(np.array(p.exterior.coords)[:-1], 1).tolist())
                if holes:
                    e["holes"] = holes
                res.append(e)
    # the grid of old and new: named like the fields of spots
    lib.write(lib.site(tid, "lines.json"), dict(lines=out))
    lib.write(lib.site(tid, "fields.json"), dict(areas=res, trees=trees, masts=masts))
    return "%d lines, %d fields, %d single trees" % (len(out), len(res), len(trees))


if __name__ == "__main__":
    import sys
    import time
    for t in sys.argv[1:] or rm.REAL:
        a = time.time()
        print(t, build(t), "(%.1f s)" % (time.time() - a))

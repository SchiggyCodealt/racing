"""real_edges.py (v8.4): what lies beside the road of a real circuit -> data/sites/<id>/edges.json (docs/3d-circuits.md has the format).

Entry k is at k * STEP m from the start line. From the road's edge a ray goes 60 m out on each side:
  wall   the first real barrier on it (OpenStreetMap: walls, guard rails, fences), kept in front of the buildings; where none is mapped, by rule: far out
         at the outside of fast corners, near on straights, close by on Le Mans' public roads. Then smooth: along the road it comes nearer or goes
         away by at most 1 m an entry; where the real one ends and the next stands further out there is one entry of -1 between them. On the inside of
         a bend, where every ray meets in its middle, there is none (-1).
  kerb   by curvature: inside at the apex, outside at the way in and the way out
  kind   what the map says lies there: gravel traps, grass, pit lanes; what it leaves open inside the circuit is asphalt (painted on the outside of
         corners); the second kind begins at `to` and goes on to the barrier
"""
import numpy as np
from scipy import ndimage
from shapely import STRtree
from shapely.geometry import LineString, Polygon

import lib
import real_map as rm

STEP = 4.0
FAR = 60.0
LOOK = 85.0    # how far out a barrier is looked for (further than FAR: it stands at FAR)
OUT = 3.0      # m an entry the barrier may lead away
# public: stretches (m from the line) of public road: barriers close by, grass between; open: what the map leaves blank there is grass
RULES = {
    "silverstone": dict(public=[], paint=True, straight=14.0, inside=16.0, outside=(22.0, 46.0)),
    "spielberg": dict(public=[], paint=True, straight=9.0, inside=12.0, outside=(16.0, 34.0)),
    "le-mans": dict(public=[(1950, 11150)], paint=True, straight=5.0, inside=8.0, outside=(14.0, 30.0)),
}


def runs(a):
    """[(value, first, last + 1)] of a closed row, beginning anywhere"""
    n = len(a)
    cut = [i for i in range(n) if a[i] != a[i - 1]]
    if not cut:
        return [(a[0], 0, n)]
    return [(a[c], c, (cut[(k + 1) % len(cut)] - c - 1) % n + 1 + c) for k, c in enumerate(cut)]


def calm(a, least):
    """a row of kinds without stretches shorter than `least` entries: each takes on what lies before it"""
    a = list(a)
    n = len(a)
    for _ in range(12):
        r = [q for q in runs(a) if q[2] - q[1] < least]
        if not r or len(runs(a)) < 3:
            break
        v, i, j = min(r, key=lambda q: q[2] - q[1])
        for k in range(i, j):
            a[k % n] = a[i - 1]
    return a


def build(tid):
    road = lib.Road(tid)
    R = RULES[tid]
    r = rm.raw(tid)
    n = int(road.length // STEP)
    s = np.arange(n) * STEP
    at = s / road.seg_len
    i, f = at.astype(int) % road.count, at - np.floor(at)
    j = (i + 1) % road.count
    v = {k: road.at(getattr(road, k), i, f, j) for k in ("px", "pz", "nx", "nz", "hw")}
    yaw = np.unwrap(np.arctan2(road.tx, road.tz))
    turn = (yaw[-1] - yaw[0]) + np.arctan2(np.sin(yaw[0] - yaw[-1]), np.cos(yaw[0] - yaw[-1]))
    d = np.diff(np.r_[yaw, yaw[0] + turn])
    kappa = ndimage.gaussian_filter1d(d / road.seg_len, 3, mode="wrap")      # + = left
    k = road.at(kappa, i, f, j)
    bend = ndimage.gaussian_filter1d(ndimage.maximum_filter1d(np.abs(k), 5, mode="wrap"), 3, mode="wrap")
    speed = np.minimum(np.sqrt(16.0 / np.maximum(bend, 1e-5)), 80.0)
    public = np.zeros(n, bool)
    for a, b in R["public"]:
        public |= (s >= a) & (s < b)
    # the real barriers
    walls = [LineString(o["line"]) for o in r["osm"] if o["tags"].get("barrier") in ("wall", "guard_rail", "jersey_barrier", "tyres", "fence") and len(o["line"]) > 1]
    walls += [LineString(o["line"]) for o in r["infra"] if o["k"] in ("barrier/wall", "barrier/guard_rail", "barrier/fence", "barrier/barrier") and "line" in o]
    tree = STRtree(walls)
    house = [Polygon(b["ring"]) for b in r["buildings"] if len(b["ring"]) > 3 and rm.area(b["ring"]) > 25]
    trees = STRtree(house)
    # what lies there, half a metre a pixel
    m = FAR + 12
    P = rm.Paint(road.px.min() - m, road.pz.min() - m, road.px.max() + m, road.pz.max() + m, 0.5 if tid != "le-mans" else 0.8)
    im, dr = P.blank()
    code = dict(grass=1, stones=2, paved=3, pit=4, own=5)
    use = r["use"] + r["land"]
    P.fill([o["ring"] for o in use if "ring" in o and o["k"] in rm.GRASS | rm.WOODS | rm.SCRUB], [h for o in use if o["k"] in rm.GRASS for h in o.get("holes", [])], (im, dr), code["grass"])
    P.lines([o["line"] for o in r["roads"] if "line" in o and o["c"] in ("service", "unclassified", "tertiary", "residential", "secondary", "primary")], 4.5, (im, dr), code["paved"])
    side = [o for o in r["osm"] if o["tags"].get("highway") == "raceway"]
    P.lines([o["line"] for o in side], 9.0, (im, dr), code["paved"])
    P.lines([o["line"] for o in side if any(w in o["tags"].get("name", "") for w in ("Pit", "Boxen"))], 11.0, (im, dr), code["pit"])
    P.fill(rm.gravel(tid), (), (im, dr), code["stones"])
    P.fill([b["ring"] for b in r["buildings"]], (), (im, dr), code["paved"])
    im = np.asarray(im)
    out = dict(step=STEP, wall=[], kerb=[], kind=[], to=[], kind2=[])
    text = []
    for o, sg in ((0, 1.0), (1, -1.0)):
        raw = np.full(n, np.inf)
        limit = np.full(n, FAR)
        inside = k * sg > 0
        # on the inside of a bend the rays meet: there the land is open
        cap = np.where(inside, 1.0 / np.maximum(np.abs(k), 1e-6) - v["hw"] - 2.0, 999.0)
        for q in range(n):
            nx, nz = v["nx"][q] * sg, v["nz"][q] * sg
            x, z, hw = v["px"][q], v["pz"][q], v["hw"][q]
            ray = LineString([(x + nx * (hw - 1.4), z + nz * (hw - 1.4)), (x + nx * (hw + LOOK), z + nz * (hw + LOOK))])
            for t, row, back in ((tree, walls, 0.0), (trees, house, 1.2)):
                for w in t.query(ray, predicate="intersects"):
                    c = ray.intersection(row[w])
                    raw[q] = min(raw[q], max(c.distance(ray.interpolate(0)) - 1.4 - back, 0.0))
            # half the way to another part of the road
            u = np.arange(4.0, FAR + 1, 4.0)
            e = road.near(x + nx * (hw + u), z + nz * (hw + u))
            gap = np.abs(e["i"] - i[q])
            other = (np.minimum(gap, road.count - gap) * road.seg_len > 70) & (e["d"] < u)
            if other.any():
                limit[q] = max(u[np.argmax(other)] - 2.0, 1.5)
        mapped = np.isfinite(raw)
        real = np.where(mapped, np.minimum(raw, limit), np.nan)
        # where none is mapped: by rule
        lo, hi = R["outside"]
        rule = np.where(inside, R["inside"], np.interp(speed, [20, 62], [lo, hi]))
        rule = np.where(bend < 1 / 400, R["straight"], rule)
        rule = np.where(public & (bend < 1 / 200), 2.2, rule)
        rule = ndimage.gaussian_filter1d(ndimage.maximum_filter1d(rule, 9, mode="wrap"), 5, mode="wrap")
        w = real.copy()
        # short holes are gaps in the map, not in the barrier
        for hole, a, b in runs(list(mapped)):
            if hole:
                continue
            e0, e1 = real[(a - 1) % n], real[b % n]
            idx = np.arange(a, b) % n
            line = np.interp(np.arange(a, b), [a - 1, b], [e0, e1]) if mapped.any() else rule[idx]
            much = np.clip((b - a - 25) / 25.0, 0, 1) if mapped.any() else 1.0
            w[idx] = np.minimum(line * (1 - much) + rule[idx] * much, limit[idx])
        # a line that only crosses (seen for less than 12 m) is not beside the road
        w = np.minimum(ndimage.grey_closing(w, size=4, mode="wrap"), limit)
        w = ndimage.median_filter(w, size=3, mode="wrap")
        least = np.where(public, 0.7, 1.2)
        w = np.maximum(w, least)
        # it comes nearer by at most 1 m an entry; it goes away as slowly, or ends (-1) and the next one stands further out
        for _ in range(2):
            for q in range(n - 1, -1, -1):
                w[q] = min(w[q], w[(q + 1) % n] + 1.0)
        ends = np.zeros(n, bool)
        for _ in range(2):
            for q in range(n):
                p = (q - 1) % n
                if w[q] > w[p] + OUT and not ends[p]:
                    if w[(q + 1) % n] > w[p] + 6.0 and w[(q + 2) % n] > w[p] + 6.0:
                        ends[q] = True
                    else:
                        w[q] = w[p] + OUT
        sm = ndimage.gaussian_filter1d(w, 1.0, mode="wrap")
        near = ndimage.maximum_filter1d(ends.astype(int), 5, mode="wrap") > 0
        w = np.where(near, w, np.maximum(sm, least))
        open_ = (cap < w + 1.0) & (cap < 40)
        w = np.where(ends | open_, -1.0, w)
        # single entries between two open ones are no barrier
        for val, a, b in runs(list(w >= 0)):
            if val and b - a < 4 and b - a < n:
                w[np.arange(a, b) % n] = -1.0
        # kerbs
        bent = np.abs(k) > 1 / 260
        wide = np.interp(np.abs(k), [1 / 260, 1 / 60], [0.9, 1.5]) if tid != "le-mans" else np.interp(np.abs(k), [1 / 260, 1 / 60], [0.8, 1.2])
        kerb = np.zeros(n)
        for val, a, b in runs(list(np.where(bent, np.sign(k), 0.0))):
            if val == 0 or np.abs(k[np.arange(a, b) % n]).sum() * STEP < np.radians(8):
                continue
            size = float(wide[np.arange(a, b) % n].max())
            length = b - a
            if val * sg > 0:                                # the inside: round the apex
                p = a + length * 0.12, b - length * 0.1
                kerb[np.arange(int(p[0]), int(np.ceil(p[1]))) % n] = size
            else:                                           # the outside: before the way in, and well after the way out
                kerb[np.arange(a - 9, a + max(int(length * 0.12), 1)) % n] = size * 0.8
                kerb[np.arange(b - max(int(length * 0.35), 2), b + 12) % n] = size
        kerb = np.where((w >= 0) & (kerb > w - 0.4), np.maximum(w - 0.4, 0.0), kerb)
        kerb[kerb < 0.5] = 0.0
        # what lies there
        u = np.arange(1.0, FAR, 0.5)
        X = v["px"][:, None] + v["nx"][:, None] * sg * (v["hw"][:, None] + u)
        Z = v["pz"][:, None] + v["nz"][:, None] * sg * (v["hw"][:, None] + u)
        c = P.at(im, X, Z)
        blank = np.where(public, 1, 3)
        c = np.where(c == 0, blank[:, None], c)
        near = lib.Road.near(road, X, Z)["d"]
        reach = np.where(w >= 0, w, np.minimum(FAR, np.maximum(cap, 6.0)))
        kind, to, kind2 = [], np.full(n, 999.0), []
        for q in range(n):
            m = max(int((reach[q] - 1.0) / 0.5), 2)
            row = c[q, :m]
            row = row[near[q, :m] > 0.4] if (near[q, :m] > 0.4).any() else row[:1]
            row = ndimage.median_filter(row, size=5, mode="nearest")
            first = int(np.bincount(row[:5]).argmax())
            stones = np.nonzero(row == 2)[0]
            if len(stones) and len(stones) * 0.5 > max(2.5, 0.3 * (len(row) - stones[0]) * 0.5):
                # a gravel trap: what lies before it (at least a strip), the stones up to the barrier; a narrow rest behind them counts as stones
                b = stones[0]
                last = stones[-1]
                back = (len(row) - 1 - last) * 0.5
                if first == 2 and back > 6.0 and back > (last - b) * 0.5 * 0.6:
                    kind.append(2)
                    to[q] = 1.0 + (last + 1) * 0.5
                    kind2.append(int(np.bincount(row[last + 1:]).argmax()))
                    continue
                kind.append(int(np.bincount(row[:b]).argmax()) if b > 1 else 0)     # (0: like its neighbours)
                to[q] = max(1.0 + b * 0.5, 1.5)
                kind2.append(2)
                continue
            kind.append(first)
            rest = np.nonzero(row != first)[0]
            if len(rest) * 0.5 > 3.0 and len(rest) > 0.3 * (len(row) - rest[0]):
                to[q] = 1.0 + rest[0] * 0.5
                kind2.append(int(np.bincount(row[rest[0]:]).argmax()))
            else:
                kind2.append(first)
        for q in range(2 * n):
            if kind[q % n] == 0:
                kind[q % n] = kind[q % n - 1] if kind[q % n - 1] not in (0, 2) else (3 if q >= n else 0)
        kind, kind2 = calm(kind, 6), calm(kind2, 6)
        to = np.where(np.array(kind) == np.array(kind2), 999.0, to)
        for q in range(n):                                  # (a stretch that took on its neighbour's kinds needs a border too)
            if kind[q] != kind2[q] and to[q] > 900:
                to[q] = np.nan
        ok = np.isfinite(to) & (to < 900)
        for val, a, b in runs(["%d%d" % x if x[0] != x[1] else "" for x in zip(kind, kind2)]):
            if val == "":
                continue
            idx = np.arange(a, b) % n
            t = to[idx]
            good = ok[idx]
            t = np.interp(np.arange(len(t)), np.nonzero(good)[0], t[good]) if good.any() else np.minimum(reach[idx] * 0.5, 6.0)
            t = ndimage.gaussian_filter1d(ndimage.median_filter(t, size=5, mode="nearest"), 1.5, mode="nearest")
            for p in range(1, len(t)):
                t[p] = min(t[p], t[p - 1] + 3.0)
            for p in range(len(t) - 2, -1, -1):
                t[p] = min(t[p], t[p + 1] + 3.0)
            to[idx] = np.maximum(t, np.maximum(kerb[idx] + 0.6, 1.0))
        # from one kind to the next the border runs aslant, as it does out there
        pure = [(q[0], q[1], q[2]) for q in runs(["%d%d" % x for x in zip(kind, kind2)])]
        for p in range(len(pure)):
            (x, a0, b0), (y, a1, b1) = pure[p], pure[(p + 1) % len(pure)]
            m = min(7, (b0 - a0) // 3)
            if x[0] != x[1] or y[0] != y[1] or x == y or m < 2:
                continue
            for u in range(m):
                q = (b0 - m + u) % n
                kind2[q] = int(y[0])
                to[q] = max(reach[q] * (1 - (u + 0.5) / m), kerb[q] + 0.6, 1.0)
        letter = {1: "g", 2: "s", 3: "a", 4: "p", 5: "a"}
        corner = ndimage.maximum_filter1d((np.abs(k) > 1 / 320).astype(int) * (~inside), 15, mode="wrap") > 0
        a = ["e" if R["paint"] and kk == 3 and corner[q] and not public[q] and min(reach[q], to[q]) > 5 else letter[kk] for q, kk in enumerate(kind)]
        a = calm(a, 5)
        out["wall"].append(np.round(w, 1).tolist())
        out["kerb"].append(np.round(kerb, 1).tolist())
        out["kind"].append(["".join(a)])
        out["to"].append(np.round(to, 1).tolist())
        out["kind2"].append(["".join(letter[q] for q in kind2)])
        x = "".join(a) + "".join(letter[q] for q in kind2)
        text.append("%s: mapped %.0f %%, median %.1f m, open %.0f %%, gravel %.0f m" % ("left" if o == 0 else "right", mapped.mean() * 100, np.median(w[w >= 0]), (w < 0).mean() * 100,
                                                                                    sum(1 for q in range(n) if "s" in (a[q], letter[kind2[q]])) * STEP))
        assert len(x) == 2 * n
    lib.write(lib.site(tid, "edges.json"), out)
    return "%d entries; %s" % (n, "; ".join(text))


if __name__ == "__main__":
    import sys
    for t in sys.argv[1:] or rm.REAL:
        print(t, build(t))

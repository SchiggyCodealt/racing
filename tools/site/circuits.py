"""circuits.py (v8.4): the real roads of Silverstone, Spielberg and Le Mans from the map -> data/sites/<id>/road.json.

  /opt/bpyenv/bin/python tools/site/circuits.py [silverstone spielberg le-mans]      then: tools/gen_tracks.gd (tracks.json)

Reads tools/site/raw/<id>.json.gz and _dem.npz (extract.py). The course is put together from the map's raceway ways in driving order (their
direction is the race's) and, at Le Mans, the public roads between them; a smoothing spline of the fifth order goes through the ways' nodes (it bends
like a car drives: the change of curvature is what it keeps small), also over the few metres no way covers. Heights: the height model along the
road, smoothed the same way. Writes points [x, z, y, bank, width] every 8 m (4 m where it bends), and what the other tools need:
  origin, lap (m), corners [{name, s (its middle, m from the line), a, b (from, to), side (+1 left, -1 right), r (smallest radius)}]
Widths are not in the map: W below, by the known circuits (m, at metres from the line, a smooth curve through them).
"""
import gzip
import heapq
import json
import os
import sys

import numpy as np
from scipy import sparse
from scipy.interpolate import CubicSpline, PchipInterpolator
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates, maximum_filter1d
from scipy.sparse.linalg import factorized, spsolve
from scipy.spatial import cKDTree
from shapely.geometry import LinearRing, Point

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def raw(tid):
    with gzip.open(os.path.join(HERE, "raw", tid + ".json.gz")) as f:
        return json.loads(f.read())


class Dem:
    """the height model: at(x, z) m above the sea"""

    def __init__(self, tid):
        d = np.load(os.path.join(HERE, "raw", tid + "_dem.npz"))
        self.h = d["h"].astype(np.float64) * float(d["scale"]) + float(d["base"])
        self.x0, self.z0, self.step = float(d["x0"]), float(d["z0"]), float(d["step"])

    def at(self, x, z, order=1, a=None):
        return map_coordinates(self.h if a is None else a, [(np.asarray(z) - self.z0) / self.step, (np.asarray(x) - self.x0) / self.step], order=order, mode="nearest")


def length(p):
    return float(np.hypot(*np.diff(p, axis=0).T).sum())


def smooth_loop(p, w, fix, n, wave):
    """A closed curve of n points near the points p (their weights w, their places fix = 0 .. n along it), smooth over `wave` (points) waves."""
    i = np.floor(fix).astype(int) % n
    f = fix - np.floor(fix)
    A = sparse.coo_matrix((np.r_[(1 - f), f], (np.r_[np.arange(len(p)), np.arange(len(p))], np.r_[i, (i + 1) % n])), (len(p), n)).tocsr()
    e = np.arange(n)
    D = sparse.eye(n, format="csr")
    for _ in range(3):
        D = (sparse.coo_matrix((np.r_[np.ones(n), -np.ones(n)], (np.r_[e, e], np.r_[(e + 1) % n, e])), (n, n)).tocsr()) @ D
    lam = (np.asarray(wave) / (2 * np.pi)) ** 6 * (len(p) / n) * np.ones(n)
    M = A.T @ sparse.diags(w) @ A + D.T @ sparse.diags(lam) @ D
    b = A.T @ (np.asarray(p, float) * (w[:, None] if np.ndim(p) > 1 else w))
    return spsolve(M.tocsc(), b)


def curvature(P, step):
    """+ = left (x east, z south, seen from above with the driver looking ahead)"""
    a, b = P - np.roll(P, 1, 0), np.roll(P, -1, 0) - P
    cr = a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]
    return -np.arctan2(cr, (a * b).sum(1)) / step


def even(P, n):
    """a closed curve again with n points at even distances"""
    q = np.vstack([P, P[:1]])
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
    u = np.arange(n) * s[-1] / n
    return CubicSpline(s, q, bc_type="periodic")(u), s[-1]


class Net:
    """the public roads as a graph, to follow them from one place to another"""

    def __init__(self, roads):
        self.g, self.pts = {}, []
        for r in roads:
            if r["r"] != "road" or r["c"] not in ("primary", "secondary", "tertiary") or "line" not in r:
                continue
            k = [(round(q[0], 0), round(q[1], 0)) for q in r["line"]]
            for a, b, p, q in zip(k[:-1], k[1:], r["line"][:-1], r["line"][1:]):
                d = float(np.hypot(p[0] - q[0], p[1] - q[1]))
                self.g.setdefault(a, [p, []])[1].append((b, d))
                self.g.setdefault(b, [q, []])[1].append((a, d))
        self.keys = list(self.g)
        self.tree = cKDTree(np.array([self.g[k][0] for k in self.keys]))

    def path(self, a, b):
        a, b = (self.keys[self.tree.query(p)[1]] for p in (a, b))
        best, frm, heap = {a: 0.0}, {}, [(0.0, a)]
        while heap:
            d, u = heapq.heappop(heap)
            if u == b:
                break
            if d > best[u]:
                continue
            for v, c in self.g[u][1]:
                if d + c < best.get(v, 1e18):
                    best[v], frm[v] = d + c, u
                    heapq.heappush(heap, (d + c, v))
        out = [b]
        while out[-1] != a:
            out.append(frm[out[-1]])
        return np.array([self.g[k][0] for k in out[::-1]], float)


# ways: raceway ids in driving order; "road" = follow the public roads to the next way (off: (x, z, radius): roundabouts the race goes straight
# past); start: (x, z), the line; blur (m) of the height model, wave (m): the shortest waves left in the road's heights; zero: height 0 of the game
# (m above the sea); width: [m from the line, m]; names: [from, to, corner]
PLACES = {
    "silverstone": dict(lap=5891, start=(-350, 292), zero=130.0, blur=9.0, wave=150.0,
        ways=[55224167, 169854842, 169800226, 169800223, 169800225, 169848882, 169800224, 169800222, 169618242, 169618240, 169618241, 169618245, 169609611,
              169730588, 3571477, 169730585, 169730587, 169733768, 169730586, 430075118, 169733766, 169733769, 169733770, 169848880, 169848884, 169848881, 55224168],
        soft=1.4, bank=[[0, 2.5]],
        width=[[0, 15], [180, 15], [264, 14.5], [500, 14], [758, 14.5], [908, 13.5], [1100, 14], [1700, 14.5], [1870, 15], [2050, 14], [2400, 14.5], [2700, 15], [2930, 15],
               [3400, 14.5], [3570, 14], [3850, 14], [4100, 14.5], [4300, 15], [4900, 15], [5250, 14], [5385, 13], [5500, 14.5], [5700, 15]],
        names=[[150, 380, "Abbey"], [380, 620, "Farm"], [620, 840, "Village"], [840, 1010, "The Loop"], [1010, 1300, "Aintree"], [1700, 1960, "Brooklands"], [1960, 2300, "Luffield"],
               [2300, 2700, "Woodcote"], [2750, 3150, "Copse"], [3380, 3665, "Maggotts"], [3665, 3960, "Becketts"], [3960, 4200, "Chapel"], [4700, 5100, "Stowe"],
               [5300, 5420, "Vale"], [5420, 5850, "Club"]]),
    "spielberg": dict(lap=4318, start=(84.75, 219.8), zero=660.0, blur=12.0, wave=200.0, steep=0.117,
        ways=[822592403, 822592404, 347958266, 822592398, 822592399, 822592400, 822592401, 822592402, 822592405, 822592406, 822592407, 822592408, 822592409, 822592410],
        soft=1.6, bank=[[0, 2.5]],
        width=[[0, 14.5], [220, 14.5], [328, 14], [480, 12.5], [1050, 12.5], [1200, 14], [1300, 14], [1450, 12], [1900, 12.5], [2066, 13.5], [2250, 12], [2540, 12.5], [2900, 12.5],
               [3150, 12], [3634, 12.5], [3854, 13], [4000, 14.5]],
        names=[[150, 450, "Turn 1"], [500, 900, "Turn 2"], [1100, 1400, "Remus"], [1900, 2140, "Schlossgold"], [2140, 2350, "Turn 5"], [2350, 2750, "Turn 6"], [2750, 2990, "Turn 7"],
               [2990, 3200, "Turn 8"], [3450, 3750, "Rindt"], [3750, 3950, "Turn 10"]]),
    "le-mans": dict(lap=13626, start=(-1150, -1700), off=[(-1050, 390, 140)], zero=40.0, blur=30.0, wave=420.0,
        ways=[773623629, 773623628, 1101935455, 773623626, 773623627, 1101935457, 34405868, 226901643, 226901631, 624045670, 624045671, 255699444, "road", 34405892, 34405893,
              "road", 256130501, "road", 256130500, "road", 231829814, 1011729891, "road", 1011729893, 226901647, 226901650, 257319131, 226901635, 226901626, 226901639, 258242164],
        soft=1.6, bank=[[0, 2.0], [9450, 2.0], [9600, 5.5], [9760, 5.5], [9900, 2.0]],
        width=[[0, 15], [300, 15], [520, 13.5], [700, 12.5], [1060, 12.5], [1300, 12], [1760, 12.5], [2000, 11.5], [3700, 11.5], [3900, 12.5], [4100, 12.5], [4300, 11.5], [5700, 11.5],
               [5860, 12.5], [6060, 12.5], [6250, 11.5], [7400, 12], [7580, 13], [7800, 11], [9400, 11], [9680, 12], [10004, 12.5], [10200, 11], [11050, 11], [11300, 12.5], [12900, 12.5],
               [13100, 13], [13300, 14]],
        names=[[250, 640, "La Passerelle"], [640, 820, "Chicane de la Passerelle"], [820, 1180, "La Chapelle"], [1180, 1620, "Esses de la Forêt"], [1620, 2050, "Tertre Rouge"],
               [3750, 4200, "Première chicane"], [5700, 6200, "Deuxième chicane"], [7300, 7500, "La Bosse"], [7500, 7750, "Mulsanne"], [9350, 9820, "Indianapolis"], [9900, 10150, "Arnage"],
               [11050, 11530, "Virage du Pont"], [11530, 11900, "Virage du Karting"], [11900, 12400, "Les Hunières"], [12400, 12800, "Maison Blanche"], [12950, 13400, "Chicanes des Stands"]]),
}


def course(tid):
    """the nodes of the course in order, closed: [[x, z, weight] ...]"""
    r = raw(tid)
    P = PLACES[tid]
    ways = {w["id"]: np.array(w["line"], float) for w in r["osm"]}
    net = Net(r["roads"]) if "road" in P["ways"] else None
    out, names, prev, road = [], [], None, None
    items = P["ways"] + P["ways"][:1]
    for k, w in enumerate(items):
        if w == "road":
            road = True
            continue
        if isinstance(w, tuple):  # a point the road passes
            out.append(np.array([[w[0], w[1], 1.0]]))
            prev = out[-1][-1, :2]
            continue
        q = ways[w]
        if road:
            p = net.path(prev, q[0])
            far = np.minimum(np.hypot(*(p - prev).T), np.hypot(*(p - q[0]).T)) > 25
            for c in P.get("off", []):  # where the race leaves the road or passes a roundabout by
                far &= np.hypot(p[:, 0] - c[0], p[:, 1] - c[1]) > c[2]
            out.append(np.c_[p[far], np.ones(far.sum())])
        road = None
        if k == len(items) - 1:
            break
        t = [x["tags"].get("name") for x in r["osm"] if x["id"] == w][0]
        names.append((t, q))
        out.append(np.c_[q, np.ones(len(q))])
        prev = q[-1]
    p = np.vstack(out)
    keep = np.r_[True, np.hypot(*np.diff(p[:, :2], axis=0).T) > 0.6]
    p = p[keep]
    if np.hypot(*(p[0, :2] - p[-1, :2])) < 0.6:
        p = p[:-1]
    return p, names


def make(tid, check=False):
    P = PLACES[tid]
    p, names = course(tid)
    # long straight pieces get points of their own, so that nothing sways between far nodes
    q = np.vstack([p, p[:1]])
    more = [p]
    for a, b in zip(q[:-1], q[1:]):
        d = np.hypot(*(b - a)[:2])
        m = int(d // 14)
        t = np.arange(1, m + 1) / (m + 1.0)
        # (chords cut a bend's inside: they count little, and nothing where the road bends much)
        more.append(np.c_[a[None, :2] + (b - a)[None, :2] * t[:, None], np.full(m, 0.05 if d < 200 or tid == "le-mans" else 0.2)])
    seq = np.vstack([np.vstack([p[i:i + 1], more[i + 1]]) for i in range(len(p))])
    c = np.vstack([seq[:, :2], seq[:1, :2]])
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(c, axis=0).T))]
    step = 2.0
    n = int(round(s[-1] / step))
    fix = s[:-1] / s[-1] * n
    w = seq[:, 2].copy()
    X = smooth_loop(seq[:, :2], w, fix, n, 16.0)
    for it in range(4):
        X, L = even(X, n)
        k = np.abs(curvature(X, L / n))
        kk = gaussian_filter1d(maximum_filter1d(k, 21, mode="wrap"), 8, mode="wrap")
        wave = np.interp(kk, [0.0, 0.002, 0.01, 0.03, 0.06], np.array([150.0, 100.0, 62.0, 40.0, 34.0]) / (L / n)) * P.get("soft", 1.0)
        X = np.asarray(X)
        T = cKDTree(X)
        _, j = T.query(seq[:, :2])
        # where on the curve each node lies: the nearest point, exactly
        a, b = X[j], X[(j + 1) % n]
        z = X[(j - 1) % n]
        ta = np.clip(((seq[:, :2] - a) * (b - a)).sum(1) / ((b - a) ** 2).sum(1), 0, 1)
        tz = np.clip(((seq[:, :2] - z) * (a - z)).sum(1) / ((a - z) ** 2).sum(1), 0, 1)
        fix = np.where(ta > 0, j + ta, (j - 1) % n + tz) % n
        ww = w * np.where(w < 1, np.interp(k[j], [0.0008, 0.003], [1.0, 0.0]), 1.0) + 1e-9
        X = smooth_loop(seq[:, :2], ww, fix, n, wave)
    X, L = even(X, n)
    n = int(round(L / step))
    X, L = even(X, n)
    # the start line, its first point
    i0 = int(np.hypot(X[:, 0] - P["start"][0], X[:, 1] - P["start"][1]).argmin())
    X = np.roll(X, -i0, 0)
    ring = LinearRing(X)
    e = np.array([ring.distance(Point(q)) for q in p[:, :2]])
    k = curvature(X, L / n)
    st = L / n
    S = np.arange(n) * st
    width = PchipInterpolator(*np.array([[a, b] for a, b in P["width"]] + [[L, P["width"][0][1]]]).T)(S)
    # heights
    dem = Dem(tid)
    H = gaussian_filter(dem.h, P["blur"] / dem.step)
    h0 = dem.at(X[:, 0], X[:, 1], a=H)
    h = smooth_loop(h0, np.ones(n), np.arange(n, dtype=float), n, P["wave"] / st)
    if "steep" in P:  # not steeper than a road of the game may be (a jump's ramp begins there)
        D = sparse.coo_matrix((np.r_[-np.ones(n), np.ones(n)] / st, (np.r_[np.arange(n), np.arange(n)], np.r_[np.arange(n), (np.arange(n) + 1) % n])), (n, n)).tocsr()
        solve, want = factorized((D.T @ D + 2e-6 * sparse.eye(n)).tocsc()), h
        for _ in range(400):
            g = gaussian_filter1d(np.clip(D @ h, -P["steep"], P["steep"]), 3, mode="wrap")
            h = solve(D.T @ g + 2e-6 * want)
    g = (np.roll(h, -1) - h) / st
    v = (np.roll(h, -4) - 2 * h + np.roll(h, 4)) / (4 * st) ** 2
    print("%-12s lap %.1f m (official %.0f: %+.2f %%), nodes %d, off them mean %.2f max %.2f m, smallest radius %.1f m at %.0f, least radius - half width %.1f" % (
        tid, L, P["lap"], 100 * (L / P["lap"] - 1), len(p), e.mean(), e.max(), 1 / np.abs(k).max(), S[np.abs(k).argmax()], (1 / np.maximum(np.abs(k), 1e-6) - width / 2).min()))
    print("   heights %.1f .. %.1f m, off the model mean %.2f max %.2f; grade %.1f .. %.1f %%, climb in all %.0f m, crest %.0f m, dip %.0f m, height of the line %.1f" % (
        h.min(), h.max(), np.abs(h - h0).mean(), np.abs(h - h0).max(), g.min() * 100, g.max() * 100, np.maximum(g, 0).sum() * st, -1 / v.min(), 1 / v.max(), h[0]))
    dk = np.abs(np.roll(k, -1) - k) / st
    print("   change of curvature max %.5f /m^2 at %.0f" % (dk.max(), S[dk.argmax()]))
    # the corners: where it bends, named after the ways they lie on
    corners = []
    big = np.abs(k) > 1 / P.get("corner", 420.0)
    lab, i = [], 0
    while i < n:
        if big[i]:
            j = i
            while j + 1 < n and (big[j + 1] and np.sign(k[j + 1]) == np.sign(k[i])):
                j += 1
            turn = np.abs(k[i:j + 1]).sum() * st
            if turn > np.radians(9):
                m = i + int(np.abs(k[i:j + 1]).argmax())
                corners.append(dict(s=round(float(S[m]), 1), a=round(float(S[i]), 1), b=round(float(S[j]), 1), side=1 if k[m] > 0 else -1, r=round(float(1 / abs(k[m])), 1), turn=round(float(np.degrees(turn)))))
            i = j
        i += 1
    for c in corners:
        for (a, b, name) in P["names"]:
            if a <= c["s"] < b:
                c["name"] = name
    keep = [i for i in range(0, n - 1) if i % 4 == 0 or (i % 2 == 0 and np.abs(k[max(0, i - 6):i + 7]).max() > 1 / 90)]
    pts = [[round(float(X[i, 0]), 2), round(float(X[i, 1]), 2), round(float(h[i] - P["zero"]), 2), round(float(np.interp(S[i], *zip(*P["bank"]))), 1), round(float(width[i]), 2)] for i in keep]
    # the checkpoints: every 270 to 480 m, rather on straight road
    m = int(L // 10)
    kc = np.interp(np.arange(m) * 10.0, S, gaussian_filter1d(np.abs(k), 12, mode="wrap"))
    cost, frm = np.full(m + 1, np.inf), np.zeros(m + 1, int)
    cost[0] = 0.0
    for j in range(27, m + 1):
        for i in range(max(0, j - 48), j - 26):
            c = cost[i] + ((j - i - 39) / 9.0) ** 2 + (900.0 * kc[j] if j < m else 0.0)
            if c < cost[j]:
                cost[j], frm[j] = c, i
    cps, j = [], m
    while frm[j] > 0:
        j = frm[j]
        cps.append(j * 10.0)
    out = dict(cps=cps[::-1], site=tid, origin=raw(tid)["origin"], zero=P["zero"], lap=round(L, 1), points=pts, corners=corners,
               note="x = east, z = south, y = up (m above the sea - zero); (c) OpenStreetMap contributors (ODbL), made by tools/site/circuits.py")
    os.makedirs(os.path.join(ROOT, "data/sites", tid), exist_ok=True)
    with open(os.path.join(ROOT, "data/sites", tid, "road.json"), "w") as f:
        json.dump(out, f, separators=(",", ":"), ensure_ascii=False)
    print("   %d points, corners: %s" % (len(pts), ", ".join("%s %.0f %s R%.0f %d°" % (c.get("name", "?"), c["s"], "L" if c["side"] > 0 else "R", c["r"], c["turn"]) for c in corners)))
    np.save("/tmp/map_%s.npy" % tid, np.c_[X, h, width, k])
    return X, h, k, p


if __name__ == "__main__":
    for t in sys.argv[1:] or list(PLACES):
        make(t)

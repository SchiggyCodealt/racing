"""fields.py (v8.3): what people have laid out on the land of the walled tracks: fields with their crops, hedges and trees on their borders, groves, avenues
along the road and the lanes. plants.py calls lay_out() before anything grows wild; BIOMES there says what a place has (fields, borders, rows).

The open land is cut into plots by straight lines (each plot once more across its longer side until it is small enough): irregular four- and five-sided
fields whose borders go through. A plot gets a crop; it is filled with pieces of rows or squares (tools/real/plants/wild_crops.py) along its own direction
wherever the ground is free: off the road, the water, woods, steep places, buildings and spots. s.crop marks the grid points that are taken."""
import numpy as np
from scipy import ndimage

import lib
from lib import fbm, smoothstep

# step: m from row to row; steep: how steep it may lie (m per m); near: m kept free beside the road; inset: from the plot's border
CROPS = {"vine": dict(fill="row", step=2.4, steep=.62, inset=3.5, near=4.0, bare=.45), "lavender": dict(fill="row", step=1.7, steep=.40, inset=3.0, near=3.5, bare=.10),
         "wheat": dict(fill="tile", steep=.36, inset=1.0, near=5.0, bare=0), "maize": dict(fill="tile", steep=.30, inset=1.5, near=7.0, bare=0),
         "sunflower": dict(fill="tile", steep=.34, inset=1.5, near=4.5, bare=0)}
FAR = 90.0    # m from the road: from here on only large pieces (no car, no camera comes near)
CLS = "crop"


# ---- plots ------------------------------------------------------------------------------------------
def cut(P, n, c):
    """the part of the convex polygon P where n . p <= c, and the cut's two ends"""
    d = P @ n - c
    out, ends = [], []
    for i in range(len(P)):
        j = (i + 1) % len(P)
        if d[i] <= 0:
            out.append(P[i])
        if (d[i] < 0) != (d[j] < 0):
            q = P[i] + (P[j] - P[i]) * d[i] / (d[i] - d[j])
            out.append(q)
            ends.append(q)
    return np.array(out), ends


def plots(s, rng, lo, hi):
    """[polygon, ...], [(end, end), ...]: the plots and the borders between them"""
    g = s.g
    x1, z1 = g.x0 + (g.nx - 1) * g.step, g.z0 + (g.nz - 1) * g.step
    a = rng.uniform(0, np.pi / 2)
    m, R = np.array([(g.x0 + x1) / 2, (g.z0 + z1) / 2]), np.hypot(x1 - g.x0, z1 - g.z0) / 2
    e, f = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)])
    todo = [np.array([m + R * (e * u + f * v) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))])]
    done, lines = [], []
    while todo:
        P = todo.pop()
        E = np.roll(P, -1, 0) - P
        k = int(np.argmax(np.hypot(*E.T)))
        u = E[k] / max(np.hypot(*E[k]), 1e-6)
        v = np.array([-u[1], u[0]])
        U, V = P @ u, P @ v
        w, h = np.ptp(U), np.ptp(V)
        if max(w, h) < rng.uniform(lo, hi) or min(w, h) < lo * .4:
            done.append(P)
            continue
        n = u if w >= h else v
        q = P @ n
        t = rng.normal(0, .10)
        n = np.array([n[0] * np.cos(t) - n[1] * np.sin(t), n[0] * np.sin(t) + n[1] * np.cos(t)])
        q = P @ n
        c = q.min() + np.ptp(q) * rng.uniform(.38, .62)
        A, ends = cut(P, n, c)
        B, _ = cut(P, -n, -c)
        if len(A) < 3 or len(B) < 3 or len(ends) != 2:
            done.append(P)
            continue
        lines.append((ends[0], ends[1]))
        todo += [A, B]
    return done, lines


def inside(P, x, z, inset):
    """in the polygon and at least `inset` m from its border"""
    E = np.roll(P, -1, 0) - P
    area = np.sum(P[:, 0] * np.roll(P[:, 1], -1) - np.roll(P[:, 0], -1) * P[:, 1])
    ok = np.ones(np.shape(x), bool)
    for p, e in zip(P, E):
        n = np.array([-e[1], e[0]]) / max(np.hypot(*e), 1e-6) * np.sign(area)
        ok &= (x - p[0]) * n[0] + (z - p[1]) * n[1] > inset
    return ok


# ---- where it may be ----------------------------------------------------------------------------------
def taken(s):
    """a grid mask 0 .. 1: buildings, spots, lanes, water, woods"""
    x, z = s.g.mesh()
    out = np.maximum(smoothstep(.12, .3, s.woods), smoothstep(.05, .15, s.water))
    out = np.maximum(out, smoothstep(6, 3, s.clearing))
    out = np.maximum(out, s.paved > 0)
    for p in s.spots:
        if p["kind"] in ("village", "farm"):
            near(s, out, p["x"], p["z"], p["r"] * 1.05 + 4)
    for x1, z1, x2, z2, w in s.lanes:
        n = max(2, int(np.hypot(x2 - x1, z2 - z1) / 3))
        for t in np.linspace(0, 1, n):
            near(s, out, x1 + (x2 - x1) * t, z1 + (z2 - z1) * t, w / 2 + 3.5)
    return out


def near(s, a, x, z, r):
    """marks the grid points within r of (x, z)"""
    g = s.g
    i0, i1 = [int(np.clip(v, 0, g.nx - 1)) for v in ((x - r - g.x0) // g.step, (x + r - g.x0) // g.step + 1)]
    k0, k1 = [int(np.clip(v, 0, g.nz - 1)) for v in ((z - r - g.z0) // g.step, (z + r - g.z0) // g.step + 1)]
    zz, xx = np.mgrid[k0:k1 + 1, i0:i1 + 1]
    q = np.hypot(g.x0 + xx * g.step - x, g.z0 + zz * g.step - z)
    a[k0:k1 + 1, i0:i1 + 1] = np.maximum(a[k0:k1 + 1, i0:i1 + 1], (q < r).astype(float))


def free(s, x, z, dmin, steep):
    return (s.at(s.d, x, z) > dmin) & (s.at(s.block, x, z) < .3) & (s.at(s.steep, x, z) < steep) & (s.at(s.d, x, z) < 640)


def mark(s, x, z, v=1.0):
    k = np.clip(np.rint((z - s.g.z0) / s.g.step).astype(int), 0, s.g.nz - 1)
    i = np.clip(np.rint((x - s.g.x0) / s.g.step).astype(int), 0, s.g.nx - 1)
    s.crop[k, i] = np.maximum(s.crop[k, i], v)


# ---- pieces -------------------------------------------------------------------------------------------
def place(s, id, v, x, z, turn, span, tint, hue, look=None, sink=.03):
    """pieces of kind id, variant v, their rows along the angle turn * 1/256 (a whole number, as plants.bin keeps it); span: m along and across"""
    if not len(x):
        return 0
    n = len(x)
    t = -turn / 256 * 2 * np.pi    # (the angle of the row's direction in x, z)
    e, f = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)])
    h = lambda u, w: s.at(s.g.h, x + e[0] * u + f[0] * w, z + e[1] * u + f[1] * w)   # noqa: E731
    a, b = span[0] * .44, max(span[1] * .44, 1.0)
    su, sv = (h(a, 0) - h(-a, 0)) / (2 * a), (h(0, b) - h(0, -b)) / (2 * b)
    y = (h(a, 0) + h(-a, 0) + h(0, b) + h(0, -b) + 2 * h(0, 0)) / 6 - sink
    gx, gz = su * e[0] + sv * f[0], su * e[1] + sv * f[1]
    s.put(np.full(n, s.CLASSES.index(CLS)), np.full(n, s.model(id, v, look or id)), x, z, y, np.ones(n), np.full(n, (turn % 256) / 256),
          np.clip(tint + s.rng.normal(0, .06, n), 0, 1), np.clip(hue + s.rng.normal(0, .08, n), 0, 1), gx, gz)
    for du in np.arange(-a, a + .1, 3.5):
        for dw in np.arange(-b if span[1] > 4 else 0, (b if span[1] > 4 else 0) + .1, 3.5):
            mark(s, x + e[0] * du + f[0] * dw, z + e[1] * du + f[1] * dw)
    return n


def runs(ok):
    """[(from, to), ...) of the true stretches"""
    d = np.diff(np.r_[0, ok.astype(int), 0])
    return zip(np.nonzero(d == 1)[0], np.nonzero(d == -1)[0])


def fill(s, P, id, turn, within=None):
    """the plot P full of the crop id: small pieces where the road is near, large ones beyond FAR; within(x, z, inset): instead of the convex P"""
    d = s.at(s.d, P[:, 0], P[:, 1])
    look = s.rng.uniform(.38, .62), s.rng.uniform(.25, .75)
    return sum(filled(s, P, id, turn, far, *look, within or (lambda x, z, inset: inside(P, x, z, inset))) for far in (False, True) if (d.max() > FAR if far else d.min() < FAR + 60))


def filled(s, P, id, turn, far, tint, hue, within):
    c = CROPS[id]
    t = -turn / 256 * 2 * np.pi
    e, f = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)])
    m = P.mean(0)
    U, V = (P - m) @ e, (P - m) @ f

    def ok(u, v):
        x, z = m[0] + e[0] * u + f[0] * v, m[1] + e[1] * u + f[1] * v
        return free(s, x, z, c["near"], c["steep"]) & within(x, z, c["inset"]) & ((s.at(s.d, x, z) > FAR) == far)
    n = 0
    if c["fill"] == "tile":
        S = 16.0 if far else 8.0
        nu, nv = int(np.ptp(U) / S) + 1, int(np.ptp(V) / S) + 1
        u, v = [a.ravel() for a in np.meshgrid(U.min() + (np.arange(nu) + .5) * S, V.min() + (np.arange(nv) + .5) * S)]

        def fits(u, v, S):
            o = np.ones(u.size, bool)
            for a in (-.48, 0, .48):
                for b in (-.48, 0, .48):
                    o &= ok(u + a * S, v + b * S)
            return o
        for v_, S2 in (((2, S), (0, S / 2)) if far else ((0, S), (1, S / 2), (3, S / 4))):
            q = fits(u, v, S2)
            n += place(s, id, v_, m[0] + e[0] * u[q] + f[0] * v[q], m[1] + e[1] * u[q] + f[1] * v[q], turn, (S2, S2), tint, hue)
            u, v = u[~q], v[~q]
            u, v = [np.concatenate([w + o * S2 / 4 for o in k]) for w, k in ((u, (-1, 1, -1, 1)), (v, (-1, -1, 1, 1)))]
        return n
    step, D = c["step"] * (3 if far else 1), 1.0 if not far else 2.0
    us = np.arange(U.min(), U.max(), D)
    got = {}
    for v in np.arange(V.min() + step / 2, V.max(), step):
        o = ok(us, np.full(us.size, v))
        for a, b in runs(o):
            L, at = (b - a - 1) * D, us[a]
            for k, l in (((2, 16.0),) if far else ((0, 8.0), (1, 4.0))):
                r = int(L // l)
                if k == 1 or far:
                    at += (L - r * l) / 2
                for i in range(r):
                    got.setdefault(k, []).append((at + l * (i + .5), v))
                at += r * l
                L -= r * l
    for k, q in got.items():
        q = np.array(q)
        n += place(s, id, k, m[0] + e[0] * q[:, 0] + f[0] * q[:, 1], m[1] + e[1] * q[:, 0] + f[1] * q[:, 1], turn, ((8.0, 4.0, 16.0)[k], .4 if k < 2 else 2 * c["step"]), tint, hue)
    return n


def hedge(s, a, b, id="hedge", v=0, dmin=3.0, steep=.7, gaps=.02, look=None):
    """a hedge from a to b, open where something is in its way -> the points it goes through"""
    L = float(np.hypot(*(b - a)))
    if L < 8:
        return np.zeros((0, 2))
    turn = int(np.rint(-np.arctan2(*(b - a)[::-1]) / (2 * np.pi) * 256))
    n = int(L // 8)
    t = (np.arange(n) + .5) * 8 + (L - n * 8) / 2
    e = (b - a) / L
    ok = np.ones(n, bool)
    for o in (-4, 0, 4):
        ok &= free(s, a[0] + e[0] * (t + o), a[1] + e[1] * (t + o), dmin, steep)
    # (gates and holes)
    whole = ok & (s.rng.random(n) > gaps)
    half = ok & ~whole
    q = a + e * t[:, None]
    place(s, id, v, q[whole, 0], q[whole, 1], turn, (8, .4), s.rng.uniform(.4, .6), s.rng.uniform(.3, .7), look)
    q2 = q[half] - e * 2
    place(s, id, v + 1, q2[:, 0], q2[:, 1], turn, (4, .4), .5, .5, look)
    return q[ok]


# ---- all of it ----------------------------------------------------------------------------------------
def lay_out(s, add):
    """fields, borders, groves, avenues; add: plants.add. -> how many pieces, how many trees"""
    b, rng = s.b, s.rng
    n, trees = 0, 0
    x, z = s.g.mesh()
    s.lanes = lanes(s)
    s.block = taken(s)
    s.bare = {}
    r = s.road
    for q in b.get("rows", []):   # (the trees along the road first: fields keep off them)
        trees += avenue(s, add, q)
    if b.get("lane_trees"):
        trees += along_lanes(s, add, b["lane_trees"])
    for a, c, _ in np.concatenate(s.trunks):
        near(s, s.block, a, c, 3.0)
    f = b.get("fields")
    if f:
        P, lines = plots(s, rng, *f["size"])
        names = [k for k, _ in f["crops"]]
        W = np.array([w for _, w in f["crops"]], float)
        last = None
        # the crops people drive by come first and take turns, so that no two neighbours along the road are alike
        order = np.argsort([float(s.at(s.d, *[np.array([q]) for q in p.mean(0)])[0]) for p in P])
        for i in order:
            p = P[i]
            m = p.mean(0)
            d = float(s.at(s.d, np.array([m[0]]), np.array([m[1]]))[0])
            if d > f.get("reach", 520) or not (s.g.x0 < m[0] < s.g.x0 + s.g.nx * 4 and s.g.z0 < m[1] < s.g.z0 + s.g.nz * 4):
                continue
            steep = float(s.at(ndimage_(s), np.array([m[0]]), np.array([m[1]]))[0])
            w = W.copy()
            for k, id in enumerate(names):
                if id in CROPS and steep > CROPS[id]["steep"] * .8:
                    w[k] = 0
                if id == last and id != "vine":
                    w[k] *= .2
            if w.sum() <= 0:
                continue
            id = names[int(rng.choice(len(names), p=w / w.sum()))]
            last = id
            if id == "meadow" or f.get("out") and s.at(s.inside.astype(float), np.array([m[0]]), np.array([m[1]]))[0] > .3:
                continue
            E = np.roll(p, -1, 0) - p
            e = E[int(np.argmax(np.hypot(*E.T)))]
            gx, gz = [float(np.asarray(q).ravel()[0]) for q in s.slope(np.array([m[0]]), np.array([m[1]]), 24.0)]
            if id == "vine" and np.hypot(gx, gz) > .30:    # (steep: along the slope, as terraces)
                e = np.array([-gz, gx])
            elif id == "vine" and rng.random() < .35:
                e = np.array([-e[1], e[0]])
            turn = int(np.rint(-np.arctan2(e[1], e[0]) / (2 * np.pi) * 256))
            if id == "olive":
                trees += grove(s, add, p, turn, b.get("grove"))
                continue
            if id == "sunflower":   # (they look at the road)
                t = -turn / 256 * 2 * np.pi
                j = int(np.argmin(np.hypot(r.px - m[0], r.pz - m[1])))
                if -np.sin(t) * (r.px[j] - m[0]) + np.cos(t) * (r.pz[j] - m[1]) < 0:
                    turn += 128
            was = s.crop.copy()
            n += fill(s, p, id, turn)
            s.bare[id] = np.maximum(s.bare.get(id, 0), s.crop * (was < .5))
        if b.get("borders"):
            Wb = np.array([q["w"] for q in b["borders"]], float)
            for a, c in lines:
                q = b["borders"][int(rng.choice(len(Wb), p=Wb / Wb.sum()))]
                trees += border(s, add, np.array(a), np.array(c), q)
    # a field to its edge: the grid points between the pieces, too
    s.crop = np.maximum(s.crop, ndimage.grey_closing(s.crop, size=3))
    return n, trees


def ndimage_(s):
    if "slow" not in s.noise:
        s.noise["slow"] = ndimage.gaussian_filter(s.steep, 6)
    return s.noise["slow"]


def border(s, add, a, c, q):
    """what stands on the border between two plots: q = dict(hedge, v, trees=[S ...], every=(m, m))"""
    L = float(np.hypot(*(c - a)))
    # long borders in parts: not all of a line is the same
    parts = max(1, int(L / 260))
    n = 0
    for k in range(parts):
        p, w = a + (c - a) * k / parts, a + (c - a) * (k + 1) / parts
        if parts > 1 and s.rng.random() < .18:
            continue
        if q.get("trees"):
            t, X = s.rng.uniform(2, q["every"][1]), []
            l = float(np.hypot(*(w - p)))
            while t < l:
                X.append(p + (w - p) * t / l)
                t += s.rng.uniform(*q["every"])
            if X:
                X = np.array(X)
                ok = free(s, X[:, 0], X[:, 1], 4.0, .8)
                n += add(s, X[ok, 0], X[ok, 1], q["trees"], gap=q.get("gap", .6), room=2.0)
        # (the hedge after its trees: nothing is planted where a piece of it stands)
        if q.get("hedge"):
            hedge(s, p, w, q["hedge"], int(s.rng.choice(q.get("v", [0]))))
    return n


def grove(s, add, P, turn, of):
    """trees in rows, `every` m apart"""
    t = -turn / 256 * 2 * np.pi
    e, f = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)])
    m = P.mean(0)
    U, V = (P - m) @ e, (P - m) @ f
    S = of["every"]
    u, v = [a.ravel() for a in np.meshgrid(np.arange(U.min(), U.max(), S), np.arange(V.min(), V.max(), S))]
    u, v = u + s.rng.normal(0, .35, u.size), v + s.rng.normal(0, .35, v.size)
    x, z = m[0] + e[0] * u + f[0] * v, m[1] + e[1] * u + f[1] * v
    q = free(s, x, z, 5.0, of.get("steep", .55)) & inside(P, x, z, 3.0) & (s.rng.random(x.size) > .07)
    return add(s, x[q], z[q], of["of"], gap=.55)


def lanes(s):
    """the lanes of places.json: [x1, z1, x2, z2, width]"""
    out = []
    for p in lib.read(lib.site(s.tid, "places.json"), {}).get("paths", []):
        try:
            w, L = float(p[1]), p[2]
            out += [[*L[i][:2], *L[i + 1][:2], w] for i in range(len(L) - 1)]
        except (TypeError, ValueError, IndexError):
            continue
    out += [list(q[:5]) for q in lib.read(lib.site(s.tid, "town.json"), {}).get("streets", [])]
    return out


def along_lanes(s, add, q):
    X = []
    for x1, z1, x2, z2, w in s.lanes:
        L = np.hypot(x2 - x1, z2 - z1)
        e = np.array([x2 - x1, z2 - z1]) / max(L, .1)
        for side in (-1, 1):
            for t in np.arange(q["every"] / 2, L, q["every"]):
                X.append((x1 + e[0] * t - e[1] * side * (w / 2 + q["d"]), z1 + e[1] * t + e[0] * side * (w / 2 + q["d"])))
    if not X:
        return 0
    X = np.array(X)
    near_lane = np.ones(len(X), bool)
    for x1, z1, x2, z2, w in s.lanes:   # (not on another lane)
        d = np.array([x2 - x1, z2 - z1])
        t = np.clip(((X - [x1, z1]) @ d) / max(d @ d, .01), 0, 1)
        near_lane &= np.hypot(*(X - ([x1, z1] + t[:, None] * d)).T) > w / 2 + q["d"] * .7
    near_lane &= s.rng.random(len(X)) < q.get("share", 1)
    X = X[near_lane]
    return add(s, X[:, 0], X[:, 1], q["of"], gap=.3, room=1.0)


def avenue(s, add, q):
    """a row of trees along the road: of, d (m from its edge to the trunk), every (m), side: both, sea, land, in or out of the circuit; share: of the way (in stretches of `wave` m)"""
    r = s.road
    out = 0
    sea = s.sea
    step = max(1, int(round(q["every"] / r.seg_len)))
    for side in (1, -1):
        i = np.arange(int(s.rng.integers(step)), r.count, step)
        noise = np.interp((r.s(i) / q.get("wave", 420) * 2) % 64, np.arange(65), np.r_[s.rng.random(64), .5])
        keep = noise < q.get("share", .6)
        d = q["d"] + (s.real.wall[0 if side > 0 else 1][i] if getattr(s, "real", None) and s.real.wall else 0.0)   # (v8.4: m behind the barrier)
        x, z = r.point(i, side * (r.hw[i] + d))
        if q.get("side", "both") in ("sea", "land"):
            if sea is None:
                keep &= side > 0 if q["side"] == "sea" else side < 0
            else:
                to = r.nx[i] * side * sea[0] + r.nz[i] * side * sea[1]
                keep &= to > .15 if q["side"] == "sea" else to < -.15
        elif q.get("side") in ("in", "out") and r.closed:
            keep &= (s.at(s.inside.astype(float), x, z) > .5) == (q["side"] == "in")
        keep &= s.at(s.d, x, z) > q["d"] * .85
        if getattr(s, "real", None):
            keep &= (d < 14) & (s.at(s.woods, x, z) < .5)
        keep &= np.abs(s.at(s.g.h, x, z) - r.py[i]) < q.get("level", 2.5)
        keep &= s.at(s.block, x, z) < .5
        out += add(s, x[keep], z[keep], q["of"], gap=.25, room=1.0)
    return out

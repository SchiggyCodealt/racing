"""terrain.py: the ground round a road -> ground.bin/json, cover.png, spots.json, site.json. (v8.2)

One generator for every biome (BIOMES), fed by the road alone:
  1. base()    a smooth surface through the road's heights (a bending plate), so that every slope, valley and pass the road
               uses goes on beside it and far beyond it;
  2. relief()  the biome's own land forms on top, growing with the distance from the road: mountains, hills, mesas, a gorge, dunes;
  3. river()   a river (or a dry wash) down the valley the road uses, never nearer than 70 m to it;
  4. erode()   rain and frost: the hills rise slowly while running water cuts valleys into them (a stream power law, every step at once
               for the whole grid) and slopes creep; the road's surroundings and the river stay;
  5. lakes in the hollows, gentle ground where cars may go, rough rock where it is steep, terraces in the jungle;
  6. spots     level places for buildings and people, chosen by rules (the road's height, corners, jumps, slope, water);
  7. fit()     the ground meets the road's edges, 0.25 m under them, and leaves them softly: no steps where two legs meet.

cover.png (one pixel a grid point): R woods 0..1 (how dense), G stones and rock, B wet ground (0.3 .. 0.7) and open water (1),
A open meadow / bare sand / clear snow (what the biome's open ground is).
spots.json: [{kind, x, z, r (level this far), y, yaw (its front faces that way), s, side}].
The eight walled tracks (v8.3: farmland, vineyards, speedway, quarry, bay, cliffs, beach, city) have their places drawn by hand in walled.py, which uses
the same tools and says what is new in their files (the sea, bridges, tunnels, villages).
site.json: {kind, biome, weather, water: [{kind: "lake", level, poly: [[x, z], ...]} or {kind: "river" | "wash" (a dry bed), frozen,
line: [[x, z, level, half width], ...] downstream}]}.
"""
import numpy as np
from PIL import Image
from scipy import ndimage, sparse
from scipy.sparse.linalg import spsolve

import dunes
import lib
from lib import fbm, smoothstep

# form: relief()'s kind; relief: height (m) of the land forms, wave: their size (m); start, full: how far from the road's edge they begin and have
# grown up (m); cut: how strongly water cuts, creep: how fast slopes round off (0 .. 1), age: steps of erosion, up: share of the relief that rises
# during them; near: bumps inside the 60 m a car may drive on (m), gentle: the steepest slope there, cling: slopes where the woods end and rock begins, swell: wide knolls and hollows from there on (m); woods, rock: shares of the land; line: no trees above this height over the
# lowest road (m); lakes: how many, (size from, to), where; bend: how soon the plate goes level away from the road (m);
# river: (half width, kind, source: "edge" = it comes from far away, "top" = from beside the road's highest place)
BIOMES = {
    "alpine": dict(form="hills", relief=230, wave=900, start=70, full=460, cut=0.08, creep=0.7, age=150, up=0.7, near=0.9, woods=0.5, rock=0.3, line=52,
                   bend=1400, river=(7, "river", "edge")),
    "pass": dict(form="hills", relief=250, wave=800, start=60, full=420, cut=0.08, creep=0.6, age=150, up=0.7, near=0.9, woods=0.5, rock=0.42, line=78,
                 lakes=(1, (80, 110), "top"), bend=900, river=(5, "river", "top")),
    "highland": dict(form="hills", relief=150, wave=900, start=70, full=520, cut=0.05, creep=0.9, age=150, up=0.7, near=1.1, swell=2.5, woods=0.42, rock=0.2, line=100,
                     lakes=(1, (110, 170), "low"), bend=900, river=(5, "river", "top")),
    "arctic": dict(form="hills", relief=95, wave=950, start=70, full=520, cut=0.03, creep=1.0, age=120, up=0.6, near=1.2, swell=3.5, woods=0.42, rock=0.12, line=70,
                   bend=700, river=(16, "river", "edge")),
    "autumn": dict(form="hills", relief=42, wave=620, start=62, full=380, cut=0.035, creep=1.0, age=110, up=0.6, near=1.5, swell=4.5, woods=0.68, rock=0.08, line=999,
                   bend=500, river=(4.5, "river", "edge")),
    "pinewood": dict(form="hills", relief=30, wave=420, start=62, full=300, cut=0.02, creep=1.0, age=80, up=0.5, near=1.6, swell=4.5, woods=0.72, rock=0.1, line=999,
                     lakes=(5, (80, 170), "low"), bend=320),
    "jungle": dict(form="hills", relief=140, wave=520, start=62, full=340, cut=0.07, creep=0.7, age=130, up=0.7, near=1.1, swell=2, woods=0.85, rock=0.14, line=999,
                   bend=700, river=(13, "river", "edge"), terraces=2.4, cling=(1.7, 2.3)),
    "desert": dict(form="mesas", relief=66, wave=560, start=75, full=130, cut=0.012, creep=0.12, age=40, up=0.0, near=1.1, swell=2.5, woods=0.05, rock=0.25, line=999,
                   bend=320, river=(9, "wash", "edge")),
    "canyon": dict(form="gorge", relief=64, wave=260, start=66, full=84, cut=0.01, creep=0.06, age=40, up=0.0, near=0.6, woods=0.05, rock=0.4, line=999, bend=420),
    "dunes": dict(form="dunes", relief=1.0, start=3, full=105, near=0.12, woods=0.0, rock=0.0, line=999, bend=300, gentle=0.27),
    "frozen": dict(form="hills", relief=75, wave=620, start=62, full=400, cut=0.04, creep=0.9, age=110, up=0.6, near=0.7, swell=2.5, woods=0.55, rock=0.16, line=999, bend=400),
}
# every track's own spots: (kind, radius, how many, where, radius of a pond in its middle); where: see where_cost(). All tracks get
# start (on both sides if there is room), finish (sprints) and five lookouts.
SPOTS = {
    "hairpin-valley": [("mark:chapel", 15, 1, "low view"), ("mark:cablecar", 25, 1, "low"), ("village", 70, 1, "low"), ("farm", 25, 3, "low")],
    "ramp-rally": [("mark:fuel", 25, 1, "low"), ("mark:dish", 30, 1, "high"), ("village", 60, 1, "low")],
    "mountain-pass": [("mark:hospice", 30, 1, "top"), ("mark:dam", 40, 1, "water high"), ("village", 70, 1, "early low"), ("farm", 25, 2, "low")],
    "canyon-run": [("mark:mine", 35, 1, "high"), ("mark:arch", 25, 1, "view"), ("farm", 25, 2, "low")],
    "forest-rally": [("mark:sawmill", 35, 1, "high"), ("mark:mill", 20, 1, "water low"), ("village", 70, 1, "low"), ("farm", 25, 3, "any")],
    "northern-lights": [("mark:lodge", 35, 1, "high"), ("mark:mast", 12, 1, "top"), ("village", 60, 1, "low")],
    "summit-rush": [("mark:observatory", 30, 1, "top"), ("mark:castle", 35, 1, "early low"), ("village", 70, 1, "late low"), ("farm", 25, 4, "low")],
    "pine-ridge": [("mark:firetower", 12, 1, "top"), ("mark:logging", 30, 1, "any"), ("village", 60, 1, "water low")],
    "dune-sea": [("mark:oasis", 45, 1, "lowest", 17), ("mark:fort", 40, 1, "late"), ("village", 60, 1, "late low")],
    "frozen-lake": [("mark:icecamp", 30, 1, "ice"), ("mark:lighthouse", 12, 1, "shore"), ("village", 60, 1, "early low")],
    "monsoon-trail": [("mark:temple", 40, 1, "high"), ("mark:bridge", 25, 1, "water low"), ("village", 60, 1, "low")],
}
# the weather of each place, for looks only: a name from WEATHERS or ALIASES of world/real/air.gd
WEATHER = {"alpine": "crisp", "desert": "hazy", "pass": "cloudbanks", "canyon": "golden", "autumn": "morning mist", "arctic": "aurora", "highland": "showers",
           "pinewood": "fair", "dunes": "blowing sand", "frozen": "light snow", "jungle": "rain"}
WIND = 0.6  # the wind of the dunes blows this way (radians from east towards south)
MARGIN = 700.0


def base(road, g, bend, step=20.0):
    """The bending plate through the road: heights on the grid of g. Far from the road it goes on with the slope it has there,
    levelling out over about `bend` metres."""
    nx, nz = int(np.ceil(g.nx * g.step / step)) + 2, int(np.ceil(g.nz * g.step / step)) + 2
    n = nx * nz
    fx, fz = (road.px - g.x0) / step, (road.pz - g.z0) / step
    i, k = fx.astype(int), fz.astype(int)
    fx, fz = fx - i, fz - k
    rows = np.arange(road.count)
    P = sum(sparse.csr_matrix((w, (rows, (k + b) * nx + i + a)), (road.count, n)) for a, b, w in
            ((0, 0, (1 - fx) * (1 - fz)), (1, 0, fx * (1 - fz)), (0, 1, (1 - fx) * fz), (1, 1, fx * fz)))

    def diff(m, order):
        return sparse.diags([-1.0, 1.0], [0, 1], (m - 1, m)) if order == 1 else sparse.diags([1.0, -2.0, 1.0], [0, 1, 2], (m - 2, m))
    ex, ez = sparse.identity(nx), sparse.identity(nz)
    dxx, dzz = sparse.kron(ez, diff(nx, 2)), sparse.kron(diff(nz, 2), ex)
    dxz = sparse.kron(diff(nz, 1), diff(nx, 1))
    dx, dz = sparse.kron(ez, diff(nx, 1)), sparse.kron(diff(nz, 1), ex)
    stiff = dxx.T @ dxx + dzz.T @ dzz + 2 * dxz.T @ dxz + (step / bend) ** 2 * (dx.T @ dx + dz.T @ dz)
    y0 = road.py.mean()
    u = spsolve((P.T @ P * 4.0 + stiff).tocsc(), P.T @ (road.py - y0) * 4.0).reshape(nz, nx) + y0
    xx, zz = np.arange(g.nx) * g.step / step, np.arange(g.nz) * g.step / step
    zz, xx = np.meshgrid(zz, xx, indexing="ij")
    return ndimage.map_coordinates(u, [zz, xx], order=3, mode="nearest")


def lake_bed(road, q, wob):
    """0 .. 1: the dry lake the gravel road crosses"""
    flat = ndimage.gaussian_filter1d((road.surface == "gravel").astype(float), 3, mode="nearest")
    a = ndimage.gaussian_filter(road.at(flat, q["i"], q["f"], q["j"]), 3)
    return smoothstep(0.35, 0.65, a) * (1 - smoothstep(-14, 14, q["d"] - 165 + wob * 75))


def dune_sea(b, g, h, road, q, sd, wob):
    """The dunes on the plate h, worked out twice as fine as the grid, so that their crests don't follow its squares"""
    zz, xx = np.meshgrid(np.arange(2 * g.nz - 1) / 2, np.arange(2 * g.nx - 1) / 2, indexing="ij")
    near = fine_road(road, b["start"], b["full"])
    lake = ndimage.maximum_filter(lake_bed(road, q, wob), 5)
    size = near(q) * (1 - ndimage.gaussian_filter(lake, 6)) * (1 - lake)
    size = ndimage.map_coordinates(size, [zz, xx], order=1)
    v = dunes.Dunes(WIND, sd).field(g.x0 + xx * g.step, g.z0 + zz * g.step, g.step / 2, size)
    v = ndimage.convolve(np.pad(v, 1, mode="edge"), np.outer([1, 2, 1], [1, 2, 1]) / 16.0)[1:-1, 1:-1][::2, ::2]
    level = float(np.median(road.py[road.surface == "gravel"])) - 0.25 if (road.surface == "gravel").any() else 0.0
    h = (h + v * b["relief"]) * (1 - lake) + level * lake
    if lake.max() > 0.5:  # the sand slides down to the lake
        h = np.minimum(h, level + 0.3 + 0.55 * ndimage.distance_transform_edt(lake < 0.5) * g.step)
    return h


def fine_road(road, start, full):
    """how big dunes may be: none at the road, there sooner beside a road without barriers"""
    open_ = ndimage.gaussian_filter1d((road.fenced == 0).astype(float), 10, mode="wrap" if road.closed else "nearest")

    def size(q):
        o = ndimage.gaussian_filter(road.at(open_, q["i"], q["f"], q["j"]), 6)
        return smoothstep(start + 10 * (1 - o), full + 30 * (1 - o), q["d"])
    return size


def gorges(road, g, d, start, sd):
    """The canyon goes on beyond the road: two arms of it to the edges of the map, and side canyons that narrow and rise.
    -> distance to their floors' edges (m, < 0 on them), how much higher their floor is"""
    rng = np.random.default_rng(sd + 30)
    lines = []
    x1, z1 = g.x0 + (g.nx - 1) * g.step, g.z0 + (g.nz - 1) * g.step
    cx, cz = road.px.mean(), road.pz.mean()
    for n in range(60):
        main = len(lines) < 2
        if len(lines) >= 9:
            break
        i = int(rng.integers(0, road.count))
        if main:  # the arms: from the road's two ends, away from its middle
            i = int(np.argmax((road.px - cx) * (1 if not lines else -1) + rng.uniform(-60, 60, road.count)))
        side = rng.choice([-1.0, 1.0])
        yaw = np.arctan2(side * road.nz[i], side * road.nx[i]) + rng.uniform(-0.6, 0.6)
        if main:
            yaw = np.arctan2(road.pz[i] - cz, road.px[i] - cx) + rng.uniform(-0.3, 0.3)
        want = 3000 if main else rng.uniform(300, 760)
        px, pz, pts, turn = road.px[i], road.pz[i], [], 0.0
        while len(pts) * 8 < want:
            pts.append((px, pz))
            turn = np.clip(turn + rng.normal(0, 0.03), -0.09, 0.09) * 0.96
            yaw += turn
            px, pz = px + np.cos(yaw) * 8, pz + np.sin(yaw) * 8
            if not (g.x0 < px < x1 and g.z0 < pz < z1):
                break
            far = float(g.height(np.array([px]), np.array([pz]), d)[0])
            if len(pts) > 22 and (far < 170 or any(np.hypot(q[:, 0] - px, q[:, 1] - pz).min() < 150 for q in lines)):
                break
        if len(pts) * 8 < 230:
            continue
        p = np.array(pts)
        t = np.arange(len(p)) * 8.0
        full = t[-1]
        wide = np.full(len(p), start * 0.8) if main else start * 0.75 * (1 - t / (full + 60)) + 7
        up = 0.006 * t * (1 if len(lines) else -0.4) if main else 0.035 * np.maximum(t - 60, 0) + 26 * smoothstep(full - 200, full, t)
        lines.append(np.column_stack([p, wide, up]))
    a = np.vstack(lines)
    r, i = lib.cKDTree(a[:, :2]).query(np.stack([v.ravel() for v in g.mesh()], 1), workers=2)
    return (r - a[i, 2]).reshape(d.shape), ndimage.gaussian_filter(a[i, 3].reshape(d.shape), 5)


def relief(b, g, h, d, road, q, sd, calm):
    """The biome's land forms on the plate h -> heights, and what rises while it erodes; calm: 0 on the valley floor (the river's) .. 1"""
    grow = smoothstep(b["start"], b["full"], d)
    form = b["form"]
    wob = fbm(g, 170, 3, 0.55, sd + 9)
    if form == "hills":
        n = np.clip(0.52 + 0.6 * fbm(g, b["wave"], 3, 0.5, sd), 0.04, 1.6)
        h = h + b["relief"] * (1 - b["up"]) * n * grow * calm + b["relief"] * 0.022 * fbm(g, 170, 3, 0.6, sd + 3) * smoothstep(50, 120, d)
        return h, 2.1 * b["up"] * b["relief"] * n * grow * calm
    elif form == "mesas":
        n = fbm(g, b["wave"], 3, 0.45, sd) + 0.12 * wob
        far = smoothstep(b["start"], b["start"] + 55, d + wob * 18)
        for low, top in ((0.18, 0.45), (0.72, 0.4), (1.15, 0.3)):
            edge = smoothstep(low, low + 0.075, n)
            talus = smoothstep(low - 0.30, low + 0.02, n) * 0.32
            h = h + b["relief"] * top * np.maximum(edge, talus) * far * calm
        h = h + 5 * fbm(g, 240, 4, 0.5, sd + 3) * grow
    elif form == "gorge":
        fenced = ndimage.gaussian_filter1d((road.fenced == 3).astype(float), 12, mode="wrap" if road.closed else "nearest")
        near = road.at(fenced, q["i"], q["f"], q["j"])
        near = ndimage.gaussian_filter(near, 6)
        edge = wob * 13 + 6 * fbm(g, 60, 3, 0.5, sd + 5)
        t = d - (b["start"] - 40 * near) - edge
        arm, up = gorges(road, g, d, b["start"], sd)
        arm = arm - edge
        h = h + up * smoothstep(-25, 25, t - np.maximum(arm, 0)) * smoothstep(60, 130, d)
        t = np.minimum(t, np.maximum(arm, -8))
        # the badlands above: a table with lower and higher ground, gullies running to the canyon's rim
        n = fbm(g, 480, 3, 0.5, sd + 2)
        plateau = b["relief"] * (1 + 0.22 * n + 0.34 * smoothstep(0.35, 0.45, n) - 0.3 * smoothstep(-0.35, -0.48, n))
        # talus, then banks of rock with ledges between them
        rise = 0.15 * smoothstep(-8, 14, t) + 0.30 * smoothstep(12, 17, t) + 0.23 * smoothstep(24, 29, t) + 0.20 * smoothstep(44, 50, t) + 0.12 * smoothstep(62, 200, t)
        h = h + plateau * rise
    elif form == "dunes":
        h = dune_sea(b, g, h, road, q, sd, wob)
    return h, None


def erode(h, step, pin, rounds, k, creep, rise, sd, m=0.45):
    """Rain on the grid h: every round each point drains to its steepest neighbour, the channels are cut by k (a grid) x (area)^m x slope (implicit, so any
    k is stable; the chains of points are followed by doubling, so no loops), slopes creep by the share `creep`, the land rises by rise / rounds.
    pin (0 .. 1): these stay as they are. -> heights, drained area (m2)"""
    rng = np.random.default_rng(sd)
    nz, nx = h.shape
    n = nx * nz
    ref, h, k = h.copy(), h.astype(float).copy(), k.ravel()
    off = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a, b) != (0, 0)]
    dist = np.array([np.hypot(*o) for o in off]) * step
    idx = np.pad(np.arange(n).reshape(nz, nx), 1, mode="edge")
    nb = np.stack([idx[1 + a:nz + 1 + a, 1 + b:nx + 1 + b] for a, b in off]).reshape(8, n)
    uneven = [rng.uniform(0.75, 1.25, (8, n)) for _ in range(5)]  # (no rows of straight gullies along the grid)
    here = np.arange(n)
    area = np.zeros(n)
    for it in range(rounds):
        f = h.ravel()
        drop = (f[None] - f[nb]) / dist[:, None]
        best = (drop * uneven[it % 5]).argmax(0)
        down = drop[best, here] > 1e-6
        r = np.append(np.where(down, nb[best, here], n), n)  # n: nowhere (a pit)
        acc = np.full(n + 1, step * step)
        acc[n] = 0
        rr = r.copy()
        for _ in range(13):
            add = np.bincount(rr, weights=acc, minlength=n + 1)
            add[n] = 0
            acc += add
            rr = rr[rr]
            if (rr == n).all():
                break
        c = np.append(k, 0.0) * acc ** m / np.append(dist[best], 1.0)
        c[r == n] = 0
        val, co, rr = np.append(f, 0.0) / (1 + c), c / (1 + c), r.copy()
        for _ in range(13):
            val = val + co * val[rr]
            co = co * co[rr]
            rr = rr[rr]
            if co.max() < 1e-9:
                break
        h = val[:n].reshape(nz, nx)
        p = np.pad(h, 1, mode="edge")
        p = p[:-2] + 2 * p[1:-1] + p[2:]
        h = h + creep * ((p[:, :-2] + 2 * p[:, 1:-1] + p[:, 2:]) / 16 - h)
        if rise is not None:
            h = h + rise / rounds
        h = h * (1 - pin) + ref * pin
        area = acc[:n]
    return h, area.reshape(nz, nx)


def river(b, g, h, d, road, sd):
    """A river down the land h, 70 m and more from the road: points [x, z, level, half width] downstream, 4 m apart (None: none here)."""
    from scipy.sparse.csgraph import dijkstra
    half, kind, source = b["river"]
    by = 4
    H = ndimage.gaussian_filter(h, 3)[::by, ::by]
    D = d[::by, ::by]
    nz, nx = H.shape
    st = g.step * by
    cost = 1 + ((H - H.min()) / 14) ** 1.6 + 0.8 * fbm(lib.Ground(0, 0, H, st), 260, 2, 0.5, sd + 60)
    if source == "edge":  # it passes the lowest part of the road
        low = int(np.argmin(road.py + 0.004 * np.abs(road.s(np.arange(road.count)))))
        cost += 0.008 * np.maximum(D - 110, 0) + 0.004 * np.hypot(g.x0 + np.arange(nx) * st - road.px[low], (g.z0 + np.arange(nz) * st - road.pz[low])[:, None])
    cost = np.maximum(cost, 0.3)
    cost[D < 78 + half + 14] = 4000
    idx = np.arange(nx * nz).reshape(nz, nx)
    rows, cols, w = [], [], []
    for a, c in ((0, 1), (1, 0), (1, 1), (1, -1)):
        p = idx[: nz - a, max(0, -c): nx - max(0, c)].ravel()
        q = idx[a:, max(0, c): nx + min(0, c)].ravel()
        rows += [p, q]
        cols += [q, p]
        e = (cost.ravel()[p] + cost.ravel()[q]) / 2 * np.hypot(a, c) * st
        w += [e, e]
    m = sparse.csr_matrix((np.concatenate(w), (np.concatenate(rows), np.concatenate(cols))), (nx * nz, nx * nz))
    rim = np.unique(np.concatenate([idx[0], idx[-1], idx[:, 0], idx[:, -1]]))
    if source == "top":
        i = int(np.argmax(road.py))
        kk, ii = np.unravel_index(np.arange(nx * nz), H.shape)
        far = np.hypot(g.x0 + ii * st - road.px[i], g.z0 + kk * st - road.pz[i]).reshape(H.shape)
        far[(D < 150) | (D > 330)] = np.inf
        a = int(np.argmin(far + 0.3 * H))
        reach, before = dijkstra(m, indices=a, return_predecessors=True)
        low = H.ravel()[rim] < H.ravel()[a] - 30
        z_ = rim[low] if low.any() else rim
        q = int(z_[np.argmin(reach[z_])])
        path = [q]
        while path[-1] != a:
            path.append(int(before[path[-1]]))
        path = path[::-1]
    else:
        a = int(rim[np.argmin(H.ravel()[rim] + 0.02 * np.abs(D.ravel()[rim] - 400))])
        reach, before = dijkstra(m, indices=a, return_predecessors=True)
        away = np.hypot(rim % nx - a % nx, rim // nx - a // nx) > 0.72 * max(nx, nz)
        z_ = rim[away] if away.any() else rim
        q = int(z_[np.argmin(reach[z_])])
        path = [q]
        while path[-1] != a:
            path.append(int(before[path[-1]]))
    p = np.array(path)
    x, z = g.x0 + (p % nx) * st, g.z0 + (p // nx) * st
    if len(p) < 12:
        return None
    soft = lambda v, s: ndimage.gaussian_filter1d(np.concatenate([2 * v[0] - v[s * 3:0:-1], v, 2 * v[-1] - v[-2:-s * 3 - 2:-1]]), s)[s * 3:-s * 3]  # noqa: E731
    x, z = soft(x.astype(float), 2), soft(z.astype(float), 2)
    c = np.append(0, np.cumsum(np.hypot(np.diff(x), np.diff(z))))
    t = np.arange(0, c[-1], 4.0)
    x, z = np.interp(t, c, x), np.interp(t, c, z)
    # bends of its own
    rng = np.random.default_rng(sd + 61)
    tx, tz = np.gradient(x), np.gradient(z)
    ln = np.hypot(tx, tz) + 1e-9
    sway = ndimage.gaussian_filter1d(rng.standard_normal(len(t)), 9)
    sway *= (5 + half * 0.8) / (np.std(sway) + 1e-9)
    x, z = x - tz / ln * np.clip(sway, -2.2 * half - 9, 2.2 * half + 9), z + tx / ln * np.clip(sway, -2.2 * half - 9, 2.2 * half + 9)
    land = ndimage.gaussian_filter1d(g.height(x, z, h), 6, mode="nearest")
    level = np.minimum.accumulate(land - 1.2)  # downstream it only falls
    level = ndimage.gaussian_filter1d(level, 5, mode="nearest") - 0.0004 * t
    wide = half * (0.55 + 0.45 * np.linspace(0, 1, len(t)) if source == "top" else 1.0) * (1 + 0.22 * ndimage.gaussian_filter1d(rng.standard_normal(len(t)), 8) * 4)
    return np.stack([x, z, level, np.maximum(wide, half * 0.4)], 1)


def along(line, x, z):
    """for points: distance to the river's middle, its level and half width there"""
    r, i = lib.cKDTree(line[:, :2]).query(np.stack([np.ravel(x), np.ravel(z)], 1), workers=2)
    return r.reshape(np.shape(x)), line[i, 2].reshape(np.shape(x)), line[i, 3].reshape(np.shape(x))


def bed(h, r, level, half, dry):
    """The river's bed, its banks and a strip of flood plain cut into h."""
    deep = 1.4 + 0.1 * half
    u = np.clip(r / half, 0, 1)
    out = r - half
    bottom = level - 0.15 - deep * (1 - u ** 3)
    side = level + 0.75 * smoothstep(-0.5, 5 if not dry else 3, out) + np.maximum(out - 6, 0) * 0.05 + (np.maximum(out - 10, 0) / 26) ** 2
    if dry:
        bottom, side = bottom + 0.4, side + 1.2 * smoothstep(0, 4, out)
    low = np.where(out < 0, bottom, side)
    h = np.where(out < 130, np.minimum(h, low), h)
    return np.where((out >= 0) & (out < 45), np.maximum(h, level + 0.7 * smoothstep(-0.5, 5, out) - 0.02 * np.maximum(out - 20, 0)), np.where(out < 0, low, h))


def fit(road, g, h, q, rim=5.7, reach=22.0, rounds=90, free=None, drop=(0.30, 0.25)):
    """Bends h so that it meets the road's edges (drop: m under them, under the road and beside it); the change dies away over about `reach` m (a screened membrane: smooth everywhere)."""
    i, f, j, d = q["i"], q["f"], q["j"], q["d"]
    hw = road.at(road.hw, i, f, j)
    lat = np.clip(q["lat"], -hw, hw)
    want = road.at(road.py, i, f, j) - lat * np.tan(road.at(road.bank, i, f, j)) - np.where(d < 0, *drop)
    fixed = d < rim if free is None else (d < rim) & ~free  # (free: under a bridge)
    c = np.where(fixed, want - h, 0.0)
    goal = c.copy()
    k = (g.step / reach) ** 2
    # coarse to fine: the wide part first
    for by in (4, 2, 1):
        gg = goal[::by, ::by]
        ff = fixed[::by, ::by]
        cc = c[::by, ::by].copy()
        kk = k * by * by
        for _ in range(rounds if by > 1 else rounds // 2):
            p = np.pad(cc, 1, mode="edge")
            cc = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / (4 + kk)
            cc[ff] = gg[ff]
        zz, xx = np.meshgrid(np.arange(g.nz) / by, np.arange(g.nx) / by, indexing="ij")
        c = ndimage.map_coordinates(cc, [zz, xx], order=1, mode="nearest") if by > 1 else cc
        c[fixed] = goal[fixed]
    return h + c


def tuck(road, g, h, gap=0.17, rounds=25):
    """Lowers the grid's points round the road where the ground between them would come through it (a banked edge, a crest or a jump
    inside one cell): it stays gap m under the road from edge to edge."""
    i = np.repeat(np.arange(road.count), 2)
    f = np.tile([0.0, 0.5], road.count)
    j = (i + 1) % road.count if road.closed else np.minimum(i + 1, road.count - 1)
    u = np.linspace(-1, 1, 17)[:, None]
    hw = road.at(road.hw, i, f, j) + 0.3
    lat = u * hw
    x = road.at(road.px, i, f, j) + road.at(road.nx, i, f, j) * lat
    z = road.at(road.pz, i, f, j) + road.at(road.nz, i, f, j) * lat
    top = road.at(road.py, i, f, j) - lat * np.tan(road.at(road.bank, i, f, j)) - gap
    zz, xx = g.index(x, z)
    k, m = zz.astype(int), xx.astype(int)
    fz, fx = zz - k, xx - m
    ways = [(k + a, m + b, (fz if a else 1 - fz) * (fx if b else 1 - fx)) for a in (0, 1) for b in (0, 1)]
    for _ in range(rounds):
        over = sum(h[a, b] * w for a, b, w in ways) - top
        if over.max() < 0.02:
            break
        down = np.zeros(h.shape)
        for a, b, w in ways:
            np.maximum.at(down, (a, b), np.maximum(over, 0) * np.minimum(w * 2, 1))
        h = h - down
    return h


def steepest(g, h, d, limit, at, rounds=60):
    """Lets the ground slide where it is steeper than limit (m per m) and at (0 .. 1) says so."""
    m = limit * g.step
    for _ in range(rounds):
        for ax in (0, 1):
            e = np.diff(h, axis=ax)
            over = np.sign(e) * np.maximum(np.abs(e) - m, 0) * 0.25
            a, b = (at[1:], at[:-1]) if ax == 0 else (at[:, 1:], at[:, :-1])
            over = over * np.minimum(a, b)
            if ax == 0:
                h[1:] -= over
                h[:-1] += over
            else:
                h[:, 1:] -= over
                h[:, :-1] += over
    return h


def lakes(b, g, h, plate, d, road, here, sd, wet):
    """Lakes in the hollows of h beside the road, 72 m and more from it -> [{x, z, r, level (from the plate), shape (< 1: water)}]"""
    count, size, where = b.get("lakes", (0, (1, 1), ""))
    rng = np.random.default_rng(sd + 40)
    out = []
    x, z = g.mesh()
    soft = ndimage.gaussian_filter(h, 50 / g.step)
    gz, gx = np.gradient(soft, g.step)
    i = int(np.argmax(road.py)) if where == "top" else int(np.argmin(road.py))
    for _ in range(count):
        R = rng.uniform(*size)
        ok = (d > 74 + R * 0.72) & (d < (150 if where == "top" else 230) + R) & (wet <= 0)
        for o in out:
            ok &= np.hypot(x - o["x"], z - o["z"]) > R + o["r"] + 70
        m = int(60 / g.step + R / g.step)
        ok[:m] = ok[-m:] = False
        ok[:, :m] = ok[:, -m:] = False
        if not ok.any():
            continue
        cost = 320 * np.hypot(gx, gz) + 0.04 * d + 7 * fbm(g, 300, 1, 0.5, sd + 41 + len(out))
        cost = cost + (0.06 * np.hypot(x - road.px[i], z - road.pz[i]) if where == "top" else soft)
        cost[~ok] = np.inf
        k, i2 = np.unravel_index(np.argmin(cost), cost.shape)
        cx, cz = x[k, i2], z[k, i2]
        a = np.arctan2(z - cz, x - cx)
        el, turn = rng.uniform(0.55, 0.9), rng.uniform(0, np.pi)
        r = np.hypot(np.cos(a - turn) / 1.15, np.sin(a - turn) / el) * np.hypot(x - cx, z - cz) / R
        r = r + 0.24 * fbm(g, 130, 4, 0.55, sd + 50 + len(out))
        r = np.maximum(r, 1.0 + (72 - d) / R)
        near = (r < 1.1) & (np.hypot(x - cx, z - cz) < 2.2 * R)
        r[~near & (r < 1.1) & (np.hypot(x - cx, z - cz) >= 2.2 * R)] = 2
        level = min(float(np.percentile(plate[near], 22)), float(here[k, i2]) - 1.5)
        out.append(dict(x=cx, z=cz, r=R, level=level, shape=r))
    return out


def basin(h, l):
    """a lake's bed, its beach, and banks that rise to the land around"""
    r, level, R = l["shape"], l["level"], l["r"]
    out = (r - 1) * R
    side = level + 0.5 * smoothstep(-0.5, 7, out) + np.maximum(out - 8, 0) * 0.09 + (np.maximum(out - 14, 0) / 22) ** 2
    h = np.where(r < 1, level - 0.25 - 4.5 * smoothstep(1.0, 0.4, r), np.minimum(h, side))
    return np.where((r >= 1) & (out < 50), np.maximum(h, level + 0.5 * smoothstep(-0.5, 7, out)), h)


def outline(g, mask, least=300.0):
    """the rings round a mask as polygons [[x, z], ...] (biggest first)"""
    import matplotlib
    matplotlib.use("Agg")
    from contourpy import contour_generator
    a = np.pad(ndimage.gaussian_filter(mask.astype(float), 0.8), 1)
    rings = []
    for c in contour_generator(z=a).lines(0.5):
        p = (c - 1) * g.step + [g.x0, g.z0]
        area = 0.5 * abs(np.dot(p[:-1, 0], p[1:, 1]) - np.dot(p[1:, 0], p[:-1, 1]))
        if area > least:
            keep = [0]
            for n in range(1, len(p)):
                if np.hypot(*(p[n] - p[keep[-1]])) > 7:
                    keep.append(n)
            rings.append((area, np.round(p[keep], 1).tolist()))
    return [r for _, r in sorted(rings, key=lambda q: -q[0])]


def where_cost(where, road, i, y01, s01, shore):
    """How badly sample i suits a rule (0 best)."""
    curv = np.abs(road.kappa[i])
    c = np.zeros(len(i))
    for w in where.split():
        if w == "low":
            c += 30 * y01[i]
        elif w == "lowest":
            c += 90 * y01[i]
        elif w == "high":
            c += 30 * np.abs(1 - y01[i])
        elif w == "top":
            c += 120 * np.abs(1 - y01[i])
        elif w == "early":
            c += 40 * s01[i]
        elif w == "late":
            c += 40 * (1 - s01[i])
        elif w == "view":
            c -= 200 * np.minimum(curv, 0.03)
        elif w == "water":
            c += 0.35 * np.minimum(shore, 160)
    return c


def place_spots(road, g, h, tid, sd, ice, wet, fixed=None, want=None):
    """The level places, by the rules of GENERAL and SPOTS. fixed, want: (walled.py) places that are there already, and the list of the others."""
    rng = np.random.default_rng(sd + 2)
    n = road.count
    y01 = (road.py - road.py.min()) / max(np.ptp(road.py), 1.0)
    s01 = np.clip(road.s(np.arange(n)) / road.length, 0, 1)
    walls = want is not None
    want = want or [("start", 30, 2, "start")] + ([] if road.closed else [("finish", 30, 1, "finish")]) + SPOTS.get(tid, []) + [("lookout", 10, 5, "corner")]
    want.sort(key=lambda w: 0 if w[0] in ("start", "finish") else (1 if w[0].startswith("mark") else (2 if w[0] == "village" else (4 if w[0] == "farm" else 3))))
    dry = ndimage.distance_transform_edt(wet < 0.9) * g.step  # m to open water
    spots = list(fixed or [])
    ang = np.arange(8) * np.pi / 4
    fin = road.finish_idx if not road.closed else 0
    for kind, r, count, where, *pond in want:
        got = 0
        idx = np.arange(4, n - 4, 5)
        far = [14.0, 22.0, 30.0] if kind == "lookout" else ([13.0, 18.0, 26.0, 40.0] if r < 45 else [16.0, 26.0, 45.0, 70.0, 100.0])
        if walls:
            far = [4.0, 8.0, 14.0, 22.0] if where in ("corner", "straight") else [20.0, 40.0, 70.0]
        if pond:
            far = [f for f in range(42, 90, 8)]
        i, side, gap = (a.ravel() for a in np.meshgrid(idx, [-1.0, 1.0], far, indexing="ij"))
        x, z = road.point(i, side * (road.hw[i] + gap + r))
        d = road.near(x, z)["d"]
        pick = d > gap + r - 2.5
        inside = (x > g.x0 + r * 2 + 40) & (x < g.x0 + g.nx * g.step - r * 2 - 40) & (z > g.z0 + r * 2 + 40) & (z < g.z0 + g.nz * g.step - r * 2 - 40)
        pick &= inside
        on_ice = g.height(x, z, ice.astype(np.float32)) > 0.5
        pick &= on_ice if where == "ice" else ~on_ice
        shore = g.height(x, z, dry)
        pick &= shore > r + 3
        i, side, gap, x, z, shore = (a[pick] for a in (i, side, gap, x, z, shore))
        if not len(i):
            continue
        ring = np.stack([g.height(x + np.cos(a) * r * f, z + np.sin(a) * r * f, h) for a in ang for f in (0.5, 1.0)])
        level = ring.mean(0)
        cost = 9 * ring.std(0) / np.sqrt(r / 25) + 0.12 * gap + 2.0 * np.abs(level - road.py[i]) / (1 + gap / 25) + rng.uniform(0, 3, len(i))
        if where == "start":
            cost += 0.5 * np.abs(road.s(i) - 10) if not road.closed else 0.5 * np.minimum(np.abs(road.s(i) - 10), np.abs(road.s(i) - 10 - road.length))
        elif where == "finish":
            cost += 0.5 * np.abs((i - fin) * road.seg_len)
        elif where == "corner":
            k = ndimage.gaussian_filter1d(road.kappa, 4, mode="wrap" if road.closed else "nearest")[i]
            cost += np.where(np.abs(k) > 1 / 130, -14.0 * np.minimum(np.abs(k) * 60, 1.4), 12) + np.where(k * side > 0, 6, 0)
            for foot, lip, land, height in road.kickers:
                near = np.abs(i - (lip + 12)) < 14
                cost[near] -= 24
        elif where == "straight":  # along a straight, near the road's height
            k = ndimage.maximum_filter1d(np.abs(road.kappa), int(70 / road.seg_len), mode="wrap" if road.closed else "nearest")[i]
            cost += 60 * smoothstep(1 / 900, 1 / 300, k) + 1.5 * np.abs(level - road.py[i])
        elif where == "shore":
            soft = ndimage.gaussian_filter(ice.astype(np.float32), 5)
            cost -= 50 * g.height(x, z, soft)
        elif where != "ice":
            cost += where_cost(where, road, i, y01, s01, shore)
        for o in spots:
            cost[np.hypot(x - o["x"], z - o["z"]) < r + o["r"] + (10 if kind == "lookout" else 16)] = np.inf
        apart = {"lookout": 160.0, "farm": 200.0, "stand": 160.0}.get(kind, 0.0)
        while got < count and np.isfinite(cost).any():
            a = int(np.argmin(cost))
            spots.append(dict(kind=kind, x=round(float(x[a]), 1), z=round(float(z[a]), 1), r=float(r), y=round(float(level[a]), 2), side=float(side[a]),
                              yaw=round(float(np.arctan2(-side[a] * road.nx[i[a]], -side[a] * road.nz[i[a]])), 3), s=round(float(road.s(i[a])), 1)))
            got += 1
            if pond:
                spots[-1]["pond"] = pond[0]
            cost[np.hypot(x - x[a], z - z[a]) < 2 * r + 20 + apart] = np.inf
            if kind == "start":
                cost[(side == side[a]) | (cost > 45)] = np.inf
    return spots


def level_spots(g, h, spots, x, z):
    for s in spots:
        rr = np.hypot(x - s["x"], z - s["z"])
        full, out = s["r"], s["r"] * 1.7 + 10
        near = rr < out
        t = smoothstep(full, out, rr[near])
        flat = 0.75 if s["kind"] == "village" else 1.0
        h[near] = h[near] * (1 - (1 - t) * flat) + s["y"] * (1 - t) * flat
    return h


def lake_of_ice(road, g, h, sd):
    """The frozen lake: round every icy stretch, its indented shore about half-way to the land the road uses -> heights, ice mask, level"""
    x, z = g.mesh()
    icy = road.surface == "ice"
    level = float(road.py[icy].min()) - 0.3
    pts = np.stack([x.ravel(), z.ravel()], 1)
    solid = (~icy) & (road.py > level + 1.2)
    ti, tl = (lib.cKDTree(np.stack([road.px[m], road.pz[m]], 1)).query(pts, workers=2)[0].reshape(x.shape) for m in (icy, solid))
    edge = tl - ti * 0.75 + 34 * fbm(g, 260, 4, 0.5, sd + 11)
    inside = np.minimum(edge, 420 + 90 * fbm(g, 420, 3, 0.5, sd + 12) - ti)
    # out on the lake one sees far: the shore steps back, with capes and bays, then a bank and the woods
    bank = smoothstep(0, -9, inside) * (1.2 + 1.4 * np.clip(fbm(g, 150, 3, 0.5, sd + 13) + 0.4, 0, 1.6))
    h = np.where(inside > 0, level, level + 0.25 + bank + np.maximum(h - level - 1.5, 0.0) * smoothstep(0, -110, inside))
    return h, inside > 0, level


def terraces(b, g, h, d, sd):
    """rice terraces on the milder slopes near the road, beyond where cars drive -> heights, how much (0 .. 1)"""
    steep = ndimage.gaussian_filter(g_steep(h, g.step), 4)
    at = smoothstep(0.1, 0.16, steep) * (1 - smoothstep(0.42, 0.55, steep)) * smoothstep(64, 80, d) * (1 - smoothstep(260, 330, d))
    at *= smoothstep(0.05, 0.3, fbm(g, 330, 2, 0.5, sd + 70) + 0.12)
    at = ndimage.gaussian_filter(at, 1.5)
    t = b["terraces"]
    s = ndimage.gaussian_filter(h, 2.5) / t
    f = s - np.floor(s)
    step_ = (np.floor(s) + smoothstep(0.62, 0.98, f)) * t
    return h * (1 - at) + step_ * at, at


def bands(g, h, d, sd):
    """Steep hillsides are not even: they stand forward as buttresses and lie back as gullies, and harder beds stand as rock faces with ledges
    between them where snow, soil and trees hold on. The beds are 8 to 50 m thick, dip a little to one side, swing, and come and go."""
    x, z = g.mesh()
    rng = np.random.default_rng(sd + 90)
    way = rng.uniform(0, 2 * np.pi)
    slope = lambda q: smoothstep(0.60, 0.95, ndimage.gaussian_filter(g_steep(ndimage.gaussian_filter(q, 2), g.step), 2.5)) * smoothstep(80, 130, d)  # noqa: E731
    push = slope(h) / g.step
    zz, xx = np.meshgrid(np.arange(g.nz, dtype=float), np.arange(g.nx, dtype=float), indexing="ij")
    h = ndimage.map_coordinates(h, [zz + push * 15 * fbm(g, 105, 3, 0.55, sd + 93), xx + push * 15 * fbm(g, 105, 3, 0.55, sd + 94)], order=1, mode="nearest")
    at = slope(h)
    dip = 0.2 * (x * np.cos(way) + z * np.sin(way)) + 34 * fbm(g, 380, 4, 0.5, sd + 92)
    for lo, hi, share, wave in ((22.0, 58.0, 1.0, 210), (8.0, 22.0, 0.6, 120)):
        edge = np.cumsum(rng.uniform(lo, hi, 400))
        edge = edge - edge[200] + float(h.mean())
        ledge, much = rng.uniform(0.2, 0.62, 400), rng.uniform(0.15, 1.0, 400)
        u = h + dip
        n = np.clip(np.searchsorted(edge, u) - 1, 0, 398)
        thick = edge[n + 1] - edge[n]
        f = np.clip((u - edge[n]) / thick, 0, 1)
        k = ndimage.gaussian_filter(ledge[n], 1.0)
        s = np.where(f < k, 0.36 * f, 0.36 * k + (f - k) * (1 - 0.36 * k) / (1 - k))
        come = np.clip(0.45 + 1.15 * fbm(g, wave, 3, 0.55, sd + 95 + int(lo)), 0.0, 1.0)
        h = h + (s - f + 0.15) * thick * share * at * come * ndimage.gaussian_filter(much[n], 1.0)
        dip = dip * 1.25
    return h


def g_steep(h, step):
    gz, gx = np.gradient(h, step)
    return np.hypot(gx, gz)


def build(tid):
    road = lib.Road(tid)
    import walled  # (it uses this file)
    b = BIOMES.get(road.theme, BIOMES["alpine"])
    sd = lib.seed(tid)
    yaw = np.unwrap(np.arctan2(road.tx, road.tz))
    road.kappa = np.clip(np.gradient(yaw, road.seg_len), -0.05, 0.05)
    mode = "wrap" if road.closed else "nearest"
    g = lib.Ground.around(road, MARGIN)
    x, z = g.mesh()
    q = road.near(x, z)
    d = q["d"]
    y0 = road.py.min()
    if road.theme in walled.LOOKS:
        g, spots, info, c, d, wet = walled.build(tid, road)
        g.save(tid)
        Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(lib.site(tid, "cover.png"))
        lib.write(lib.site(tid, "spots.json"), spots)
        lib.write(lib.site(tid, "site.json"), dict(kind="wild", biome=road.theme, weather=walled.WEATHER[road.theme], **info))
        return "%d x %d, %.1f MB, %.0f..%.0f m; %d spots, %d waters, bridges %s, tunnels %s" % (
            g.nx, g.nz, g.h.nbytes / 1e6, g.h.min(), g.h.max(), len(spots), len(info["water"]), info.get("bridges"), info.get("tunnels"))
    # how open the road is there (1: loose, no barrier; cars may go 60 m out)
    loose = ndimage.gaussian_filter1d((road.fenced == 0).astype(float), 8, mode=mode)
    loose = ndimage.gaussian_filter(road.at(loose, q["i"], q["f"], q["j"]), 5)
    # 1. the plate; the lowest land is a little under the lowest road
    h = base(road, g, b["bend"])
    floor = y0 - 5.0
    u = (h - floor) / 5.0
    h = np.where(u > 30, h, floor + np.log1p(np.exp(np.clip(u, -30, 30))) * 5.0)
    # the slope the whole road climbs goes on beyond it, up and up on the high side
    tilt = np.linalg.lstsq(np.stack([road.px, road.pz, np.ones(road.count)], 1), road.py, rcond=None)[0]
    lift = np.maximum(tilt[0] * x + tilt[1] * z + tilt[2] - h, 0)
    h = h + b.get("lift", 1.0) * lift * smoothstep(45, 330, d)
    here = road.at(road.py, q["i"], q["f"], q["j"])
    # 2. - 4. land forms, the river, erosion
    water = []
    line = None
    calm = 1.0
    rough = h * 0.75 + relief(b, g, h, d, road, q, sd, 1.0)[0] * 0.25
    if "river" in b:
        line = river(b, g, rough, d, road, sd)
    if line is not None:
        r, level, half = along(line, x, z)
        calm = smoothstep(half + 20, half + 230, r)
    pools = lakes(b, g, rough, h, d, road, here, sd, np.zeros(h.shape) if line is None else (r < half + 90) * 1.0)
    for l in pools:
        calm = calm * smoothstep(0, 230, (l["shape"] - 1) * l["r"] - 12)
    h, rise = relief(b, g, h, d, road, q, sd, calm)
    area = np.zeros(h.shape)
    if b.get("age", 0):
        pin = 1 - smoothstep(12 + 40 * loose, 60 + 75 * loose, d)
        if line is not None:
            wash = 1 - smoothstep(half, half + 26, r)
            h = h * (1 - wash) + np.minimum(h, level) * wash
            pin = np.maximum(pin, wash)
        for l in pools:
            pool = 1 - smoothstep(0, 45, (l["shape"] - 1) * l["r"])
            h = h * (1 - pool) + np.minimum(h, l["level"] + 0.6) * pool
            pin = np.maximum(pin, pool)
        rim = np.zeros(h.shape)
        rim[0] = rim[-1] = 1
        rim[:, 0] = rim[:, -1] = 1
        if line is None:
            pin = np.maximum(pin, rim)
        c = (slice(None, None, 2), slice(None, None, 2))
        low, area = erode(h[c], g.step * 2, pin[c], b["age"], (b["cut"] * (0.12 + 0.88 * smoothstep(80, 420, d)))[c], b["creep"], None if rise is None else (rise * (1 - pin))[c], sd)
        zz, xx = np.meshgrid(np.arange(g.nz) / 2, np.arange(g.nx) / 2, indexing="ij")
        area = ndimage.map_coordinates(area, [zz, xx], order=1, mode="nearest")
        h = h + ndimage.map_coordinates(low - h[c], [zz, xx], order=3, mode="nearest")
    # 5. water, and the ground's detail
    ice = np.zeros(h.shape, bool)
    if (road.surface == "ice").any():
        h, ice, lvl = lake_of_ice(road, g, h, sd)
    if b["form"] == "hills" and b["relief"] > 70:
        h = np.where(ice, h, bands(g, h, d, sd))
    steep = ndimage.gaussian_filter(g_steep(h, g.step), 1.5)
    h = h + 1.7 * fbm(g, 46, 2, 0.6, sd + 20) * smoothstep(0.35, 0.9, steep) * smoothstep(60, 90, d)
    h = h + b["near"] * fbm(g, 75, 3, 0.5, sd + 1) * smoothstep(4, 30, d) * ~ice
    h = h + b.get("swell", 0) * fbm(g, 150, 2, 0.5, sd + 14) * smoothstep(7, 65, d) * calm * ~ice
    if ice.any():  # no hollows deeper than the lake
        h = np.where(ice, h, np.maximum(h, lvl + 0.3))
    paddies = np.zeros(h.shape)
    if "terraces" in b:
        h, paddies = terraces(b, g, h, d, sd)
    # gentle where cars may go
    open_ = loose * (1 - smoothstep(58, 74, d))
    h = steepest(g, h, d, b.get("gentle", 0.21), ndimage.gaussian_filter(open_, 2))
    wet = np.zeros(h.shape)
    dry = b.get("river", (0, ""))[1] == "wash"
    if line is not None:
        h = bed(h, r, level, half, dry)
        if not dry:
            wet = np.where(r < half, 1.0, 0.6 * (1 - smoothstep(half, half + 14, r)))
        water.append(dict(kind=b["river"][1], line=np.round(line[::3], 2).tolist()))
        if road.theme == "arctic":
            water[-1]["frozen"] = True
    for l in pools:
        h = basin(h, l)
        wet = np.maximum(wet, np.where(l["shape"] < 1, 1.0, 0.6 * (1 - smoothstep(0, 16, (l["shape"] - 1) * l["r"]))))
        for ring in outline(g, l["shape"] < 1)[:1]:
            water.append(dict(kind="lake", level=round(l["level"], 2), poly=ring))
    # 6. spots
    spots = place_spots(road, g, h, tid, sd, ice, wet)
    h = level_spots(g, h, spots, x, z)
    playa = np.zeros(h.shape)
    if b["form"] == "dunes":  # the sand round a place slides down to it, and is kept off
        for s in spots:
            rr = np.maximum(np.hypot(x - s["x"], z - s["z"]) - s["r"] - 4, 0)
            h = np.where(rr < 160, np.clip(h, s["y"] - 0.45 * rr, s["y"] + 0.45 * rr), h)
        playa = lake_bed(road, q, fbm(g, 170, 3, 0.55, sd + 9)) > 0.5
        for s in spots:
            playa &= np.hypot(x - s["x"], z - s["z"]) > (s["r"] + 8 if s["kind"] != "lookout" else 0)
    for s in spots:
        if "pond" in s:
            rr = np.hypot(x - s["x"], z - s["z"]) / s["pond"] + 0.16 * fbm(g, 40, 2, 0.5, sd + 80)
            h = np.where(rr < 1.25, s["y"] - 0.35 - 1.6 * smoothstep(1.05, 0.4, rr) + 0.35 * smoothstep(1.0, 1.25, rr), h)
            wet = np.maximum(wet, np.where(rr < 1, 1.0, 0.6 * (1 - smoothstep(1.0, 1.7, rr))))
            for ring in outline(g, rr < 1, 60)[:1]:
                water.append(dict(kind="lake", level=round(s["y"] - 0.35, 2), poly=ring))
    # 7. the road
    h = fit(road, g, h, q)
    if ice.any():  # flat to the road's edge where the road lies on it too
        h = np.where(ice & (d > 0) & (here - lvl < 0.6), lvl, h)
    h = tuck(road, g, h)
    g.h = h.astype(np.float32)
    for s in spots:
        if "pond" not in s:
            s["y"] = round(float(g.height(np.array([s["x"]]), np.array([s["z"]]))[0]), 2)
    g.save(tid)
    bedrock = np.where(r < half + 3, 0.9, 0.0) if dry and line is not None else 0.0
    cover(b, g, road, tid, d, y0, spots, ice, np.maximum(wet, playa), sd, area, paddies, bedrock)
    lib.write(lib.site(tid, "spots.json"), spots)
    lib.write(lib.site(tid, "site.json"), dict(kind="wild", biome=road.theme, weather=WEATHER.get(road.theme, "clear"), water=water))
    steep = g.steep()
    near = steep[(d > 3) & (d < lib.LIMIT) & ((open_ > 0.5) | (road.fenced == 3).all())]
    sea = d[(wet > 0.9)].min() if (wet > 0.9).any() else np.inf
    return "%d x %d, %.1f MB, %.0f..%.0f m, slope within 60 m of loose road: mean %.0f %%, under 25 %%: %.0f %%, 99th %.0f %%; %d spots, %d waters (nearest %.0f m)" % (
        g.nx, g.nz, g.h.nbytes / 1e6, g.h.min(), g.h.max(), near.mean() * 100, (near < 0.25).mean() * 100, np.percentile(near, 99) * 100, len(spots), len(water), sea)


def cover(b, g, road, tid, d, y0, spots, ice, wet, sd, area, paddies, bedrock):
    x, z = g.mesh()
    steep = ndimage.gaussian_filter(g.steep(), 0.7)
    high = g.h - y0
    line = smoothstep(b["line"] + 16, b["line"] - 16, high + 14 * fbm(g, 160, 3, 0.5, sd + 6))
    woods = smoothstep(0.0, 0.3, fbm(g, 260, 4, 0.55, sd + 3) + (b["woods"] - 0.5) * 1.9)
    lo, hi = b.get("cling", (0.6, 1.0))
    woods *= (1 - smoothstep(lo, hi, steep)) * line * (b["woods"] > 0)
    for s in spots:
        rr = np.hypot(x - s["x"], z - s["z"])
        woods *= smoothstep(s["r"], s["r"] + 12, rr)
        if s["kind"] == "lookout":  # they see the road
            woods *= smoothstep(28, 60, rr)
    if b["form"] == "dunes":
        steep = steep * 0  # (sand slides, there is no rock)
    rock = np.maximum(smoothstep(lo, hi, steep), smoothstep(0.35, 0.7, fbm(g, 140, 4, 0.5, sd + 4) + b["rock"] - 0.45) * smoothstep(12, 40, d) * 0.7 * (b["rock"] > 0))
    rock = np.maximum(rock, bedrock)
    # gullies: stones and damp ground where water gathers
    gully = smoothstep(4000, 40000, area) * smoothstep(0.05, 0.25, steep) * smoothstep(20, 60, d)
    damp = np.maximum(wet, 0.45 * gully * (b["form"] == "hills"))
    rock = np.maximum(rock, 0.5 * gully)
    woods *= smoothstep(6, 16, d) * ~ice * (1 - smoothstep(0.2, 0.5, wet)) * (1 - 0.9 * paddies)
    rock *= ~ice * (1 - paddies)
    water = np.maximum(np.maximum(damp, ice * 1.0), 0.5 * paddies)
    meadow = np.clip(1 - woods - rock - (water > 0.9), 0, 1)
    c = np.stack([woods, rock, water, np.maximum(meadow, 0.004)], -1)
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save(lib.site(tid, "cover.png"))

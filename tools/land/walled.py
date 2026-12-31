"""walled.py (v8.3): the land of the eight tracks with walls all the way (docs/3d-walled.md): called by terrain.build() for their themes.

The off-road generator (terrain.py) finds everything by rules; here the place and the road were designed together, so PLACES says by coordinates
(the game's: x east, z south) where the coast, the rivers, the lakes and the landmarks lie, and the rules do the rest: the plate through the road,
hills, erosion, benches, beds, banks, the ground's meeting with the road.

What is new in site.json (beside kind, biome, weather, water):
  water    may hold {kind: "sea", level, out: [x, z], shore: [[x, z], ...], quay: [[from point, to point], ...]}: the waterline as a polyline
           about 8 m a step, its ends beyond the map; out: unit vector out to sea; quay: stretches of it that are a harbour wall
           (points of shore; land level to the edge, 3 m of water at its foot);
           (stacks of PLACES stand in the ground only, not in shore)
  bridges  [[from sample, to sample], ...]: the road stands free of the ground there (piers, arches), the ground is 1.5 m or more under its deck;
  tunnels  [[from sample, to sample, kind], ...]: "tunnel": the road lies in a cutting between upright walls, `top` = the level of the ground
           beside it, to be covered over; "gallery left" / "gallery right": it runs under a cliff, open to the sea on that side of the road;
  villages [[from sample, to sample], ...]: the road runs through a village there.
spots.json: landmarks on the road itself (mark:bridge) have side 0 and lie on it; mark:harbour's middle lies in the water, its edge touches the quay,
  y is the quay's height; mark:lake is the lake itself, y its level; `long`: [half length along the road, half depth], where a place is long, not round.
cover.png's A is the biome's open ground: sand on the beach, floor and dust in the quarry, paving in the city, grass elsewhere.
"""
import numpy as np
from matplotlib.path import Path
from scipy import ndimage
from scipy.interpolate import CubicSpline

import lib
import terrain
from lib import fbm, smoothstep

# relief: height (m) of the hills, wave: their size; start, full: where from the road's edge they begin and have grown up; bend: as in BIOMES;
# reach: how softly the ground leaves the road's edge (m); woods, rock: shares of the land; age, cut, creep: rain, as in BIOMES
LOOKS = {
    "farmland": dict(relief=44, wave=600, start=22, full=330, bend=700, near=0.7, swell=2.6, woods=0.2, rock=0.0, age=60, cut=0.02, creep=0.8, reach=26),
    "vineyards": dict(relief=62, wave=760, start=30, full=420, bend=800, near=0.7, swell=2.2, woods=0.34, rock=0.04, age=90, cut=0.03, creep=0.9, reach=26),
    "speedway": dict(relief=5, wave=900, start=250, full=700, bend=300, near=0.18, swell=0.5, woods=0.62, rock=0.0, reach=20),
    "quarry": dict(relief=14, wave=300, start=60, full=260, bend=160, near=0.5, swell=1.0, woods=0.34, rock=0.3, reach=12),
    "bay": dict(relief=165, wave=820, start=60, full=520, bend=600, near=0.6, swell=1.8, woods=0.42, rock=0.16, age=100, cut=0.05, creep=0.8, reach=16),
    "cliffs": dict(relief=46, wave=700, start=40, full=460, bend=700, near=0.7, swell=2.4, woods=0.03, rock=0.05, age=50, cut=0.02, creep=1.0, reach=20),
    "beach": dict(relief=34, wave=620, start=50, full=420, bend=420, near=0.35, swell=1.2, woods=0.3, rock=0.0, reach=18),
    "city": dict(relief=7, wave=1100, start=420, full=700, bend=500, near=0.06, swell=0.2, woods=0.0, rock=0.0, reach=5),
}
WEATHER = {"farmland": "fair", "vineyards": "golden", "speedway": "clear", "quarry": "clear", "bay": "golden", "cliffs": "fair", "beach": "fair", "city": "clear"}

# rivers: [x, z, level, half width] downstream; lakes: x, z, r, long / short, turn, level; knolls: x, z, top, r (level), slope; sea: level, out, shore, quay
# (from x, z to x, z); spots: (kind, x, z, r, {y, face: [x, z] it looks at, long})
PLACES = {
    "rookie-oval": dict(
        rivers=[[(1250, 40, 15, 3), (900, 150, 11.5, 3), (640, 320, 8.6, 3), (450, 490, 6.4, 3.2), (300, 545, 5.2, 3.5), (130, 534, 4.4, 3.8), (-40, 560, 3.7, 4),
                 (-260, 640, 3, 4), (-620, 700, 2, 4.2), (-1100, 780, 0.8, 4.5)]],
        lakes=[(-165, 330, 40, 1.4, 0.4, 6.0)],
        knolls=[(478, 30, 28, 14, 0.13), (84, 668, 29, 14, 0.14)],
        # (the clubhouse stands ahead of the line, the first thing every player sees; a second mill on its hill beyond the straight's end)
        spots=[("start", 54, 62, 30), ("start", -58, 60, 30), ("mark:clubhouse", 60, 148, 45), ("mark:windmill", 478, 30, 15), ("mark:windmill", 84, 668, 15), ("village", -340, -395, 70, dict(face=(0, -300)))],
        rules=[("farm", 25, 3, "low"), ("stand", 14, 3, "straight")]),
    "banked-speedway": dict(
        flat=5.0,
        lakes=[(205, 175, 78, 1.5, 1.2, 3.2)],
        spots=[("mark:grandstand", -54, 60, 38, dict(long=(170, 34))), ("start", 52, 40, 30, dict(long=(130, 26))), ("mark:tower", 28, 120, 12), ("mark:infield", 190, 480, 60),
               ("stand", -46, 330, 28, dict(long=(60, 24))), ("stand", 428, 480, 28, dict(long=(80, 24))), ("stand", 250, -372, 28, dict(long=(80, 24)))],
        rules=[]),
    "technical-trial": dict(
        lakes=[(345, 4, 68, 1.12, 0.5, 5.0)],
        benches=(5.5, 10.6), rim=52.0,
        spots=[("start", -52, 40, 30), ("mark:crusher", 182, 76, 36, dict(y=16.1)), ("mark:digger", 616, 4, 25, dict(y=16.1)), ("mark:lake", 345, 4, 60, dict(y=5.0, water=True))],
        rules=[("stand", 14, 2, "straight")]),
    "grand-marathon": dict(
        rivers=[[(420, -2000, 26, 10), (300, -1600, 21, 10), (120, -1250, 16.5, 11), (20, -1040, 14, 11), (5, -912, 13, 11), (60, -815, 12.2, 11.5), (240, -765, 11.5, 12),
                 (470, -800, 10.8, 12), (760, -852, 10, 12), (1100, -862, 9, 13), (1500, -845, 8, 13), (2000, -830, 7, 14), (2800, -760, 6, 14)]],
        knolls=[(765, -640, 128, 44, 0.74)],
        spots=[("start", 60, 52, 30), ("start", 40, -50, 30), ("finish", 1690, -1034, 30), ("mark:castle", 765, -640, 45, dict(face=(700, -960))),
               ("mark:bridge", 0, 0, 100, dict(on=5480)), ("mark:winery", 1735, -205, 35), ("village", 1385, 92, 42), ("village", 1392, -38, 40), ("village", 1572, 2, 40),
               ("village", 455, -982, 42), ("village", 602, -988, 42), ("village", 520, -862, 30)],
        villages=[(1320, 1660), (5900, 6200)],
        rules=[("farm", 25, 3, "any"), ("stand", 12, 2, "straight")]),
    "coastal-gp": dict(
        sea=dict(level=1.6, out=(0.93, -0.37), quay=[((48, -190), (48, 350))],
                 shore=[(-1900, -1150), (-1300, -960), (-900, -800), (-620, -690), (-400, -600), (-240, -548), (-120, -535), (-25, -517), (34, -455), (50, -380), (55, -310), (50, -240),
                        (48, -190), (48, -100), (48, 0), (48, 120), (48, 240), (48, 350), (80, 398), (160, 420), (260, 440), (370, 510), (460, 640), (640, 730), (900, 790), (1700, 960)]),
        cliffs=[(2500, 2800, 1, 17.0)], swell=13.0,
        gallery=[(2530, 2790, "gallery left")],
        spots=[("start", -46, -20, 30), ("mark:harbour", 130, 190, 80, dict(y=4.0)), ("mark:hotel", -48, 190, 30), ("mark:stand", -34, 60, 18, dict(long=(34, 14))),
               ("mark:stand", 28, 300, 14, dict(long=(34, 9))), ("mark:stand", -240, -236, 18), ("mark:church", -418, 112, 20)],
        rules=[]),
    "night-highway": dict(
        flat=9.8,
        rivers=[[(-1100, 575, 4.3, 27), (-700, 530, 4.2, 27), (-430, 478, 4.1, 27), (-238, 440, 4.05, 27), (-110, 422, 4.0, 27), (1, 400, 4.0, 27), (150, 368, 3.95, 27),
                 (400, 300, 3.9, 28), (700, 262, 3.8, 28), (1200, 300, 3.7, 29)]],
        canal=True, tunnel=4.0,
        spots=[("start", 46, 50, 30), ("start", -42, 50, 30), ("mark:towers", 0, 835, 60), ("mark:towers", -330, -470, 60), ("mark:station", -128, 150, 45),
               ("mark:bridge", 0, 0, 100, dict(on=1215))],
        rules=[("stand", 14, 2, "straight")]),
    # the road runs east along the cliffs' edge: coves come close to it, between them capes stand out, so that one looks at the next cape's face and the
    # surf at its foot; in the west a bay with the lighthouse's headland beyond it. stacks: x, z, radius, height over the sea
    "lighthouse-bay": dict(
        sea=dict(level=2.0, out=(-0.18, 0.98), rough=0.8, quay=[((232, 204), (470, 205))],
                 shore=[(-1150, -1300), (-960, -850), (-790, -540), (-650, -350), (-555, -245), (-486, -180), (-470, -115), (-494, -58), (-545, -22), (-600, -4), (-640, 40),
                        (-634, 100), (-600, 156), (-540, 178), (-478, 164), (-430, 132), (-380, 126), (-345, 150), (-310, 186), (-272, 180), (-246, 130), (-212, 97), (-180, 92), (-160, 122),
                        (-138, 160), (-108, 156), (-88, 104), (-58, 68), (-18, 56), (24, 58), (54, 86), (70, 140), (84, 200), (112, 238), (156, 246), (196, 230), (218, 210),
                        (232, 204), (350, 204), (470, 205), (510, 235), (560, 300), (640, 352), (740, 340), (830, 262), (950, 232), (1250, 260), (1900, 180)]),
        cliff=11.0,
        stacks=[(-532, -86, 10, 34), (-568, -58, 7, 24), (-560, -132, 6, 14), (-676, 104, 8, 22), (-398, 196, 10, 33), (-420, 222, 5, 13), (-292, 224, 8, 26), (-206, 160, 9, 36), (-226, 188, 6, 18),
                (-104, 196, 8, 30), (-30, 122, 9, 33), (-8, 150, 6, 17), (22, 176, 8, 25), (78, 268, 9, 29), (112, 276, 5, 10)],
        knolls=[(640, 250, 27, 30, 0.35), (128, 186, 23, 34, 0.62)],
        spots=[("start", -238, 12, 30), ("mark:lighthouse", -560, 74, 15), ("mark:harbour", 345, 247, 40, dict(y=5.0)), ("village", 366, 72, 50), ("village", 548, 0, 42)],
        rules=[("farm", 25, 2, "high"), ("stand", 12, 2, "straight")]),
    "seaside-stunts": dict(
        sea=dict(level=1.0, out=(0.03, 1.0), quay=[],
                 shore=[(-900, 240), (-400, 300), (-100, 335), (200, 356), (420, 368), (640, 378), (900, 388), (1100, 392), (1400, 396), (1740, 380), (2050, 382), (2300, 390), (2600, 404),
                        (2900, 418), (3100, 422), (3500, 402), (4000, 380)]),
        dunes=5.5,
        spots=[("start", 60, 50, 30), ("start", 60, -52, 30), ("finish", 2850, 190, 30), ("mark:pier", 1875, 330, 24), ("mark:funfair", 1835, 190, 60), ("mark:huts", 940, 340, 20, dict(long=(70, 9))),
               ("village", 845, 218, 60), ("village", 2500, 110, 50)],
        rules=[("stand", 14, 4, "straight")]),
}


def curve(pts, step=8.0):
    """a smooth line through points (columns after x, z go along), a point every `step` m"""
    p = np.array(pts, dtype=float)
    c = np.append(0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T) ** 0.5))
    fine = np.linspace(0, c[-1], 4000)
    q = CubicSpline(c, p[:, :2])(fine)
    s = np.append(0, np.cumsum(np.hypot(*np.diff(q, axis=0).T)))
    t = np.arange(0, s[-1], step)
    u = np.interp(t, s, fine)
    out = np.stack([np.interp(u, fine, q[:, 0]), np.interp(u, fine, q[:, 1])], 1)
    if p.shape[1] > 2:
        out = np.concatenate([out] + [np.interp(u, c, p[:, k])[:, None] for k in range(2, p.shape[1])], 1)
    return out


def coast(g, sea, sd):
    """-> the waterline (points about 8 m apart), distance to it (m, + on land, - out at sea), how much of a quay the nearest shore is (0 .. 1)"""
    line = curve(sea["shore"], 4.0)
    p = np.array(sea["shore"], dtype=float)
    wall = np.zeros(len(line))
    for a, b in sea["quay"]:
        i, j = (int(np.argmin(np.hypot(line[:, 0] - q[0], line[:, 1] - q[1]))) for q in (a, b))
        wall[min(i, j):max(i, j) + 1] = 1
        for q in range(min(i, j), max(i, j) + 1):   # straight, not a spline
            t = (q - min(i, j)) / max(abs(j - i), 1)
            line[q] = (np.array(a) * (1 - t) + np.array(b) * t) if i < j else (np.array(b) * (1 - t) + np.array(a) * t)
    # small capes and coves, none at a quay
    rng = np.random.default_rng(sd + 70)
    tx, tz = np.gradient(line[:, 0]), np.gradient(line[:, 1])
    ln = np.hypot(tx, tz) + 1e-9
    free = ndimage.gaussian_filter1d(1 - ndimage.maximum_filter1d(wall, 25), 6)
    much = sea.get("rough", 1.0)
    sway = sum(a * v / v.std() for a, v in ((5.0 * much, ndimage.gaussian_filter1d(rng.standard_normal(len(line)), 14)), (2.2 * much, ndimage.gaussian_filter1d(rng.standard_normal(len(line)), 4))))
    line = line + np.stack([-tz / ln, tx / ln], 1) * (sway * free)[:, None]
    x, z = g.mesh()
    pts = np.stack([x.ravel(), z.ravel()], 1)
    r, i = lib.cKDTree(line).query(pts, workers=2)
    out = np.array(sea["out"], dtype=float)
    ring = np.vstack([line, line[-1] + out * 9000, line[0] + out * 9000])
    wet = Path(ring).contains_points(pts)
    t = np.where(wet, -r, r).reshape(x.shape)
    q = ndimage.gaussian_filter1d(wall, 1.0)[i].reshape(x.shape)
    return line, t, q, wall


def valley(h, r, level, half):
    """A river's bed, its banks and the valley round it (terrain.bed without its edges far out)"""
    out = r - half
    bottom = level - 0.15 - (1.3 + 0.1 * half) * (1 - np.clip(r / half, 0, 1) ** 3)
    lift = level + 0.75 * smoothstep(-0.5, 5, out)
    h = np.maximum(h, lift - 0.012 * np.maximum(out - 20, 0))
    w = 22.0 + 1.6 * half
    top = lift + 0.05 * np.maximum(out - 6, 0) + (np.maximum(out - 10, 0) / w) ** 2 * smoothstep(-200, 200, out) * 1.6
    k = 1.5
    low = -k * np.logaddexp(-h / k, -top / k)
    h = np.where(out > 6, low, np.minimum(h, top))
    return np.where(out < 0, bottom, np.maximum(h, lift - 0.012 * np.maximum(out - 20, 0)))


def seabed(kind, t, q, x_noise):
    """depth of the water (m) t m out from the shore (t < 0)"""
    u = np.maximum(-t, 0)
    if kind == "beach":
        d = 0.022 * np.minimum(u, 110) + 0.014 * np.clip(u - 110, 0, 300) + 0.02 * np.maximum(u - 410, 0)
        d = d + 0.35 * np.sin(u / 13.0 + x_noise * 3) * smoothstep(12, 40, u) * smoothstep(140, 80, u)   # bars
        return np.minimum(d, 16)
    if kind == "cliffs":
        d = 0.5 + 0.10 * u + 1.6 * x_noise * smoothstep(8, 60, u)
        return np.maximum(np.minimum(d, 26), 0.35 * smoothstep(0, 6, u))
    d = 0.3 + 0.075 * u + 0.8 * x_noise * smoothstep(10, 60, u)
    d = np.maximum(np.minimum(d, 22), 0.3 * smoothstep(0, 6, u))
    return np.where(q > 0.5, np.maximum(d, 3.2 * smoothstep(0, 3, u)), d)


def benches(g, h, d, sd, start, high, keep, face=6.0):
    """The quarry's terraces: level floors `high` m above each other, not where keep (0 .. 1) is. The faces between them have the same width
    (`face` m) everywhere: from the distance to the smooth line where a step begins, not from the slope that was there (on this grid of 4 m
    that made sawteeth and single spikes)."""
    u = (ndimage.gaussian_filter(h, 2.0) - start) / high + 0.16 * fbm(g, 90, 2, 0.5, sd + 31)
    k = 4
    fine = ndimage.zoom(u, ((g.nz * k - k + 1) / g.nz, (g.nx * k - k + 1) / g.nx), order=1, grid_mode=False)
    n0, n1 = int(np.floor(u.min())), int(np.ceil(u.max()))
    out = np.full(h.shape, start + n0 * high)
    for n in range(n0 + 1, n1 + 1):
        up = ndimage.binary_opening(ndimage.binary_closing(fine > n - 0.12, iterations=5), iterations=5)
        if not up.any():
            break
        if up.all():
            out += high
            continue
        far = (ndimage.distance_transform_edt(up) - ndimage.distance_transform_edt(~up)) * (g.step / k)
        far = ndimage.gaussian_filter(far, 1.5 * k)[::k, ::k]
        out += high * np.clip(0.5 + far / face, 0, 1)
    f = u - np.floor(u)
    out += 0.05 * high * (f - 0.5)
    return h * keep + out * (1 - keep)


def knolls(g, h, P, sd):
    """single hills with a level top"""
    x, z = g.mesh()
    for (kx, kz, top, r0, slope) in P.get("knolls", []):
        rr = np.maximum(np.hypot(x - kx, z - kz) * (1 + 0.22 * fbm(g, 90, 3, 0.5, sd + 33)) - r0, 0)
        cone = top - slope * rr
        k = 6.0   # a soft maximum
        h = np.where(h > cone + 3 * k, h, np.where(cone > h + 3 * k, cone, k * np.logaddexp(h / k, cone / k)))
    return h


def pool_shape(g, lake, d, sd, high=None):
    """how far out from a lake's middle: 1 = at its shore; never near the road, and where that lies `high` m above the lake there is room for the way down"""
    lx, lz, R, long, turn, lev = lake
    x, z = g.mesh()
    a = np.arctan2(z - lz, x - lx) - turn
    rr = np.hypot(np.cos(a) / np.sqrt(long), np.sin(a) * np.sqrt(long)) * np.hypot(x - lx, z - lz) / R + 0.16 * fbm(g, 110, 4, 0.5, sd + 50 + int(lx) % 97)
    need = 14.0 if high is None else 13.0 + np.maximum(high - 5, 0) / 1.25
    return np.maximum(rr, 1 + (need - d) / R)


def bridge_at(road, s):
    return int(np.argmin(np.abs(road.s(np.arange(road.count)) - s)))


def spans(road, low, least, reach_ends=2):
    """runs of samples where the road stands `least` m or more over the ground `low` (per sample) -> [[from, to], ...]"""
    up = road.py - low > least
    out, i, n = [], 0, road.count
    while i < n:
        if not up[i]:
            i += 1
            continue
        j = i
        while j + 1 < n and up[j + 1]:
            j += 1
        if (j - i) * road.seg_len > 16:
            out.append([int(i), int(j)])
        i = j + 1
    return out


def fixed_spots(road, P):
    out = []
    for s in P["spots"]:
        kind, x, z, r = s[:4]
        o = s[4] if len(s) > 4 else {}
        if "on" in o:
            i = bridge_at(road, o["on"])
            out.append(dict(kind=kind, x=round(float(road.px[i]), 1), z=round(float(road.pz[i]), 1), r=float(r), y=round(float(road.py[i]), 2), side=0.0,
                            yaw=round(float(np.arctan2(road.tx[i], road.tz[i])), 3), s=round(float(road.s(i)), 1)))
            continue
        q = road.near(np.array([x]), np.array([z]))
        i, side = int(q["i"][0]), float(q["side"][0])
        fx, fz = o.get("face", (road.px[i], road.pz[i]))
        e = dict(kind=kind, x=float(x), z=float(z), r=float(r), y=o.get("y"), side=side, yaw=round(float(np.arctan2(fx - x, fz - z)), 3), s=round(float(road.s(i)), 1))
        if "long" in o:
            e["long"] = list(o["long"])
            e["yaw"] = round(float(np.arctan2(-side * road.nx[i], -side * road.nz[i])), 3)
        if o.get("water"):
            e["water"] = True
        gap = float(q["d"][0]) - (o["long"][1] if "long" in o else r)
        if gap < 2.9:
            print("   %s: %s at (%d, %d) is only %.1f m from the road's edge" % (road.id, kind, x, z, gap))
        out.append(e)
    return out


def level_place(h, s, x, z, soft):
    """flattens a place (round, or long beside the road)"""
    dx, dz = x - s["x"], z - s["z"]
    if "long" in s:
        fx, fz = np.sin(s["yaw"]), np.cos(s["yaw"])
        a, b = s["long"]
        rr = np.hypot(np.maximum(np.abs(dx * fz - dz * fx) - a, 0), np.maximum(np.abs(dx * fx + dz * fz) - b, 0))
        t = smoothstep(0, soft, rr)
    else:
        t = smoothstep(s["r"], s["r"] + soft, np.hypot(dx, dz))
    much = (1 - t) * (s.get("flat", 0.72) if s["kind"] == "village" else 1.0)
    return h * (1 - much) + s["y"] * much


def build(tid, road, _b=None):
    """-> (g, h, what terrain.build() writes)"""
    P = PLACES[tid]
    look = LOOKS[road.theme]
    sd = lib.seed(tid)
    g = lib.Ground.around(road, terrain.MARGIN)
    x, z = g.mesh()
    q = road.near(x, z)
    d = q["d"]
    here = ndimage.gaussian_filter(road.at(road.py, q["i"], q["f"], q["j"]), 2)
    y0 = road.py.min()
    water, wet, area = [], np.zeros(d.shape), np.zeros(d.shape)
    # 1. the plate
    h = terrain.base(road, g, look["bend"])
    h = np.clip(h, y0 - 12, road.py.max() + 30)
    calm = np.ones(d.shape)
    t = np.full(d.shape, 1e4)
    if "sea" in P:
        sea = dict(dict(rough={"cliffs": 1.7, "bay": 0.9, "beach": 0.5}[road.theme]), **P["sea"])
        line, t, quay, wall = coast(g, sea, sd)
        level = sea["level"]
        calm = calm * smoothstep(10, 330 if road.theme != "cliffs" else 200, t)
    lines = [curve(r, 4.0) for r in P.get("rivers", [])]
    near_river = []
    for l in lines:
        r, lev, half = terrain.along(l, x, z)
        near_river.append((r, lev, half))
        calm = calm * smoothstep(half + 12, half + 230, r)
    for (lx, lz, R, long, turn, lev) in P.get("lakes", []):
        if road.theme == "farmland":
            calm = calm * smoothstep(R * 1.2, R + 170, np.hypot(x - lx, z - lz))
    if "flat" in P:
        h = P["flat"] + (h - P["flat"]) * smoothstep(26, 4, d) * (road.theme != "city")
    # 2. hills, and the rain on them
    far = ndimage.gaussian_filter(d, 7)   # (no creases where the nearest road changes)
    grow = smoothstep(look["start"], look["full"], far) * calm
    if road.theme == "quarry":
        inside = Path(np.stack([road.px, road.pz], 1)).contains_points(np.stack([x.ravel(), z.ravel()], 1)).reshape(d.shape)
        land = P["rim"] + 3.0 * fbm(g, 260, 3, 0.5, sd + 2) + look["relief"] * np.clip(0.3 + fbm(g, look["wave"], 3, 0.5, sd), 0, 2) * smoothstep(90, 320, d)
        # outside the loop the pit's walls go up from the road to the old ground, 1 : 1.7 on the whole; inside its floor lies between the roads
        up = here + 0.58 * np.maximum(d - 7 + 9 * fbm(g, 120, 3, 0.5, sd + 5), 0)
        w = smoothstep(P["rim"] - 12, P["rim"] - 4, ndimage.gaussian_filter(here, 6))   # (softly: no seam where the road climbs out of the pit)
        h = np.where(inside, h, (here + (land - here) * smoothstep(8, 90, d)) * w + np.minimum(land, up) * (1 - w))
        for l in P["lakes"]:   # a deep hollow round the lake, by its own shape: a level shore, then the first face
            rr = np.maximum((pool_shape(g, l, d, sd, here - l[5]) - 1.1) * l[2] - 5, 0)
            h = np.where(rr < 60, np.minimum(h, l[5] + 0.8 + 1.25 * rr), h)
        spots = fixed_spots(road, P)
        for s in spots:   # (the big places are dug first, the benches go round them)
            if s["y"] is not None and not s.get("water"):
                rr = np.maximum(np.hypot(x - s["x"], z - s["z"]) - s["r"], 0)
                h = np.clip(h, s["y"] - 1.1 * rr, s["y"] + 1.1 * rr)
        h = benches(g, h, d, sd, *P["benches"], np.maximum(smoothstep(16, 5, d), smoothstep(P["rim"] - 1, P["rim"] + 2, h) * ~inside))
    else:
        n = np.clip(0.5 + 0.6 * fbm(g, look["wave"], 3, 0.5, sd), 0.03, 1.6)
        rise = look["relief"] * n * grow
        if look.get("age"):
            pin = np.maximum(1 - smoothstep(8, 60, d), 1 - smoothstep(0, 50, t))
            for (r, lev, half) in near_river:
                w = 1 - smoothstep(half, half + 26, r)
                h = h * (1 - w) + np.minimum(h, lev) * w
                pin = np.maximum(pin, w)
            c = (slice(None, None, 2), slice(None, None, 2))
            full = h + 0.35 * rise
            low, ar = terrain.erode(full[c], g.step * 2, pin[c], look["age"], (look["cut"] * (0.15 + 0.85 * smoothstep(60, 380, far)))[c], look["creep"], (1.5 * rise * (1 - pin))[c], sd)
            zz, xx = np.meshgrid(np.arange(g.nz) / 2, np.arange(g.nx) / 2, indexing="ij")
            area = ndimage.map_coordinates(ar, [zz, xx], order=1, mode="nearest") * (t > 5)
            h = full + ndimage.map_coordinates(low - full[c], [zz, xx], order=3, mode="nearest")
        else:
            h = h + rise
    if road.theme != "vineyards":
        h = knolls(g, h, P, sd)
    for a, b_, side, high in P.get("cliffs", []):   # a rock face close behind the road
        i0, i1 = bridge_at(road, a), bridge_at(road, b_)
        along = np.zeros(road.count)
        along[i0:i1 + 1] = 1
        along = ndimage.gaussian_filter1d(along, 12)
        w = road.at(along, q["i"], q["f"], q["j"]) * (q["side"] == -side)
        rock = here + high * w * smoothstep(6, 14, d + 3 * fbm(g, 40, 2, 0.5, sd + 34)) * (1 - 0.35 * smoothstep(40, 140, d))
        h = np.where((w > 0.02) & (d < 200), np.maximum(h, rock), h)
    if "swell" in P:   # the hillside inside the loop stands up behind the front
        inside = Path(np.stack([road.px, road.pz], 1)).contains_points(np.stack([x.ravel(), z.ravel()], 1)).reshape(d.shape)
        h = h + P["swell"] * ndimage.gaussian_filter(inside * smoothstep(16, 120, d), 3)
    # 3. the ground's detail
    detail = look["near"] * fbm(g, 75, 3, 0.5, sd + 1) * smoothstep(4, 30, d) + look["swell"] * fbm(g, 150, 2, 0.5, sd + 14) * smoothstep(7, 65, d)
    if "flat" in P or road.theme == "quarry":
        detail = detail * (1.0 if road.theme != "quarry" else 0.5)
    h = h + detail * smoothstep(0, 60, t) * np.where(calm < 0.05, 0.3, 1.0)
    dune = np.zeros(d.shape)
    if "dunes" in P:   # hummocks behind the beach, their crests across the wind from the sea
        band = smoothstep(52, 85, t) * smoothstep(340, 200, t) * smoothstep(10, 34, d)
        lump = np.abs(fbm(g, 74, 3, 0.55, sd + 60))
        dune = band * np.clip(1.15 - 1.5 * lump, 0, 1.2) * np.clip(0.6 + 0.6 * fbm(g, 300, 2, 0.5, sd + 61), 0.15, 1.3)
        h = h + P["dunes"] * dune
    # 4. water: rivers, lakes, the sea
    for l, (r, lev, half) in zip(lines, near_river):
        if P.get("canal"):   # between upright embankments
            h = np.where(r < half, lev - 2.6 * smoothstep(half, half - 5, r) - 0.6, np.where(r < half + 9, P["flat"], h))
        else:
            h = valley(h, r, lev, half)
        wet = np.maximum(wet, np.where(r < half, 1.0, 0.6 * (1 - smoothstep(half, half + 12, r)) * (not P.get("canal"))))
        water.append(dict(kind="river", line=np.round(l[::3], 2).tolist()))
        if P.get("canal"):
            water[-1]["walls"] = P["flat"]
    if road.theme == "vineyards":   # (the castle's hill stands in the river's valley: it comes after it, or the valley cuts it down)
        h = np.where(wet > 0.5, h, knolls(g, h, P, sd))
    pools = []
    for (lx, lz, R, long, turn, lev) in P.get("lakes", []):
        rr = pool_shape(g, (lx, lz, R, long, turn, lev), d, sd, here - lev if road.theme == "quarry" else None)
        l = dict(x=lx, z=lz, r=float(R), level=lev, shape=rr)
        pools.append(l)
        if road.theme == "quarry":
            h = np.where(rr < 1.12, lev - 0.4 - 7 * smoothstep(1.0, 0.45, rr) + 1.2 * smoothstep(0.96, 1.1, rr), h)
        else:
            h = terrain.basin(h, l)
        wet = np.maximum(wet, np.where(rr < 1, 1.0, 0.6 * (1 - smoothstep(0, 10, (rr - 1) * R))))
        for ring in terrain.outline(g, rr < 1)[:1]:
            water.append(dict(kind="lake", level=round(lev, 2), poly=ring))
    if "sea" in P:
        nz_ = fbm(g, 130, 3, 0.5, sd + 71)
        if road.theme == "cliffs":   # up a face of rock with ledges to the turf on top
            w = P["cliff"] * (1 + 0.35 * fbm(g, 90, 3, 0.5, sd + 72))
            u = np.clip((t - 1.5) / w, 0, 1.4)
            face = np.clip(0.10 * smoothstep(0, 0.18, u) + 0.42 * smoothstep(0.14, 0.42, u) + 0.12 * smoothstep(0.42, 0.62, u) + 0.36 * smoothstep(0.6, 1.0, u), 0, 1)
            brow = np.minimum(5.5, 0.3 * np.maximum(h - level - 4, 0)) * smoothstep(58, 8, t) * smoothstep(8, 30, d)   # the turf leans towards the edge: one sees the sea
            land = level + 0.4 + np.maximum(h - brow - level - 0.4, 0.8) * face
            land = np.where(quay > 0.5, h, land)
        elif road.theme == "beach":
            land = np.minimum(h, level + 0.043 * np.maximum(t, 0) + 0.42 * np.maximum(t - 58, 0))
        else:   # rocks at the water, then the slope
            land = np.where(quay > 0.5, h, np.minimum(h, level + 0.5 + 0.6 * np.maximum(t, 0) + 1.2 * np.maximum(nz_, 0) * smoothstep(0, 8, t)))
        hy = 4.0 if road.theme == "bay" else 5.0   # the quay's top
        land = np.where(quay > 0.5, land + (hy - land) * smoothstep(60, 24, t) * smoothstep(6, 20, d + 6), land)
        h = np.where(t < 0, level - seabed(road.theme, t, quay, nz_), np.maximum(land, level + 0.25))
        wet = np.maximum(wet, np.where(t < 0, 1.0, np.where(quay > 0.5, 0.0, 0.62 * (1 - smoothstep(1, 9 if road.theme != "beach" else 16, t)))))
        for sx, sz, sr, top in P.get("stacks", []):   # sea stacks: pillars the coast has left, broken rock round their feet
            near = np.hypot(x - sx, z - sz)
            rr = near * (1 + np.clip(0.35 * fbm(g, 26, 2, 0.5, sd + 90 + int(abs(sx)) % 50), -0.22, 0.3))
            up = smoothstep(sr + 3.5, sr - 1.5, rr)
            foot = level - 3.0 + 3.8 * smoothstep(sr + 9, sr + 2, rr) + 1.6 * np.clip(nz_, -1, 1) * smoothstep(sr + 9, sr + 3, rr)
            lump = np.maximum(foot, level + (top * (0.93 + 0.12 * nz_) - 0.2 * near + 0.3 * (x - sx)) * up - 3.0 * (1 - up))
            h = np.where((t < 0) & (rr < sr + 10), np.maximum(h, lump), h)
            wet = np.where((t < 0) & (h > level + 0.4), 0.5, wet)
        run = np.flatnonzero(np.diff(np.concatenate([[0], wall[::2], [0]])))
        water.append(dict(kind="sea", level=level, out=np.round(np.array(sea["out"]) / np.hypot(*sea["out"]), 4).tolist(), shore=np.round(line[::2], 1).tolist(),
                          quay=[[int(a), int(c) - 1] for a, c in zip(run[::2], run[1::2])]))
    # 5. places
    spots = fixed_spots(road, P)
    for s in spots:
        if s["y"] is None:
            a = np.arange(8) * np.pi / 4
            px, pz = s["x"] + np.cos(a) * s["r"] * 0.7, s["z"] + np.sin(a) * s["r"] * 0.7
            s["y"] = round(float(np.mean(g.height(px, pz, h))), 2)
            if s["kind"] in ("start", "finish", "mark:grandstand", "mark:stand", "stand", "mark:clubhouse", "mark:hotel"):   # they stand at the road's own height
                i = bridge_at(road, s["s"])
                s["y"] = round(float(0.3 * s["y"] + 0.7 * (road.py[i] - 0.3)), 2)
            elif s["kind"] == "village" and road.theme == "vineyards":   # the road is their street
                s["y"] = round(float(0.25 * s["y"] + 0.75 * (road.py[bridge_at(road, s["s"])] - 0.4)), 2)
    was = h
    for s in spots:
        if s["side"] != 0 and s["kind"] != "mark:harbour" and not s.get("water"):
            h = level_place(h, dict(s, flat=0.9) if road.theme == "vineyards" else s, x, z, 9.0 if road.theme == "quarry" else (0.7 * s["r"] + 10 if "flat" not in P else 14.0))
    h = np.where(wet > 0.9, was, h)
    spots = terrain.place_spots(road, g, h, tid, sd, np.zeros(d.shape, bool), wet, fixed=spots, want=P["rules"] + [("lookout", 9, 6, "corner")])
    fresh = [s for s in spots if s["kind"] in ("lookout", "stand", "farm") and "long" not in s]
    was = h
    for s in fresh:
        h = level_place(h, s, x, z, 0.7 * s["r"] + 6)
    h = np.where(wet > 0.9, was, h)
    # 6. the road: where it crosses water or a dip it stands free
    i = np.arange(road.count)
    u = np.array([-1.0, -0.5, 0, 0.5, 1.0])[:, None] * road.hw
    under = np.min([g.height(road.px + road.nx * v, road.pz + road.nz * v, h) for v in u], axis=0)
    bridges = []
    if lines or road.theme == "city":
        cross = np.zeros(road.count, bool)
        for l in lines:
            r, _, half = terrain.along(l, road.px, road.pz)
            cross |= r < half + road.hw
        for a, c in spans(road, under, 2.6):
            if cross[a:c + 1].any() or road.theme == "city":
                bridges.append([a, c])
    free = np.zeros(road.count)
    for a, c in bridges:
        free[a:c + 1] = 1
    tunnels = []
    if "tunnel" in P:
        for a, c in spans(type("T", (), dict(py=np.full(road.count, P["flat"]), count=road.count, seg_len=road.seg_len)), road.py, P["tunnel"]):
            tunnels.append([a, c, "tunnel"])
    for a, c, kind in P.get("gallery", []):
        tunnels.append([bridge_at(road, a), bridge_at(road, c), kind])
    on = road.at(free, q["i"], q["f"], q["j"]) > 0.5
    deck = road.at(road.py, q["i"], q["f"], q["j"]) - np.abs(np.clip(q["lat"], -12, 12) * np.tan(road.at(road.bank, q["i"], q["f"], q["j"])))
    h = terrain.fit(road, g, h, q, rim={"city": 4.2, "quarry": 8.0, "vineyards": 7.0}.get(road.theme, 5.7), reach=look["reach"], free=on)
    h = np.where(on & (d < 12), np.minimum(h, deck - 1.6), h)
    if "tunnel" in P:   # upright walls, not banks
        deep = np.zeros(road.count)
        for a, c, kind in tunnels:
            deep[a:c + 1] = 1
        h = np.where((road.at(deep, q["i"], q["f"], q["j"]) > 0.5) & (d > 4.2) & (d < 60), np.maximum(h, P["flat"]), h)
    h = terrain.tuck(road, g, h)
    g.h = h.astype(np.float32)
    for s in spots:
        if s["side"] != 0 and s["kind"] != "mark:harbour" and not s.get("water"):
            s["y"] = round(float(g.height(np.array([s["x"]]), np.array([s["z"]]))[0]), 2)
    info = dict(water=water)
    if bridges:
        info["bridges"] = bridges
    if tunnels:
        info["tunnels"] = tunnels
        if "tunnel" in P:
            info["top"] = P["flat"]
    if "villages" in P:
        info["villages"] = [[bridge_at(road, a), bridge_at(road, c)] for a, c in P["villages"]]
    # 7. the cover
    c = cover(g, road, look, P, d, t, q, spots, wet, area, dune, sd)
    return g, spots, info, c, d, wet


def cover(g, road, look, P, d, t, q, spots, wet, area, dune, sd):
    """woods, rock, water, open ground"""
    th = road.theme
    x, z = g.mesh()
    steep = ndimage.gaussian_filter(g.steep(), 0.7)
    high = g.h - road.py.min()
    n = fbm(g, 260, 4, 0.55, sd + 3)
    woods = smoothstep(0.0, 0.3, n + (look["woods"] - 0.5) * 1.9)
    if th == "vineyards":   # forest on the tops and the steep, vines on the slopes
        woods = np.clip(smoothstep(0.1, 0.45, n + (high - 66) / 40.0) + smoothstep(0.38, 0.6, steep) + 0.8 * smoothstep(0.35, 0.6, n - 0.25), 0, 1)
    elif th == "farmland":   # copses, and the valley's trees
        woods = smoothstep(0.42, 0.62, n)
    elif th == "speedway":   # the pine woods begin behind the stands
        inside = Path(np.stack([road.px, road.pz], 1)).contains_points(np.stack([x.ravel(), z.ravel()], 1)).reshape(d.shape)
        # (close behind the wall round the bends and along the back; open land only behind the big stands of the start straight)
        s_ = road.s(q["i"])
        lap = road.count * road.seg_len
        back = smoothstep(430, 620, np.minimum(s_ % lap, lap - s_ % lap))
        back = ndimage.gaussian_filter(back, 4)
        woods = smoothstep(120 - 74 * back, 190 - 104 * back, d + (70 - 36 * back) * n) * ~inside
    elif th == "bay":
        woods = woods * smoothstep(150, 330, d) * smoothstep(30, 90, t)
    elif th == "beach":
        woods = smoothstep(0.1, 0.4, n) * smoothstep(210, 330, t)
    elif th == "city":
        woods = 0.0 * n
    lo, hi = {"quarry": (0.45, 0.8), "cliffs": (0.85, 1.3)}.get(th, (0.62, 1.0))   # (cliffs: the turf hangs over the edge)
    rock = smoothstep(lo, hi, steep)
    if th == "vineyards":
        rock *= 0.8
    if th == "quarry":
        inner = smoothstep(P["rim"] + 4, P["rim"] - 4, g.h)
        rock = np.maximum(rock, 0.55 * inner * smoothstep(0.0, 0.5, fbm(g, 90, 4, 0.55, sd + 4) + 0.1))
        woods = woods * (1 - inner) + 0.35 * smoothstep(0.25, 0.6, fbm(g, 110, 3, 0.5, sd + 6)) * inner * (steep < 0.4) * smoothstep(8, 20, d)
    if th in ("beach", "speedway", "city"):
        rock *= 0.0
    if "sea" in P and th != "beach":   # bare rock at the water
        bare = smoothstep(16, 4, t) * (t > -60) * 0.8 * (wet < 0.99)
        if th == "cliffs":   # (grass on the stacks' tops)
            bare *= smoothstep(P["sea"]["level"] + 14, P["sea"]["level"] + 7, g.h)
        rock = np.maximum(rock, bare)
    woods = woods * (1 - smoothstep(lo * 1.3, hi * 1.5, steep))
    for s in spots:
        if s["side"] == 0:
            continue
        rr = np.hypot(x - s["x"], z - s["z"])
        if "long" in s:
            fx, fz = np.sin(s["yaw"]), np.cos(s["yaw"])
            dx, dz = x - s["x"], z - s["z"]
            woods *= smoothstep(0, 12, np.hypot(np.maximum(np.abs(dx * fz - dz * fx) - s["long"][0], 0), np.maximum(np.abs(dx * fx + dz * fz) - s["long"][1], 0)))
        else:
            woods *= smoothstep(s["r"], s["r"] + 12, rr)
        if s["kind"] == "lookout":
            woods *= smoothstep(24, 50, rr)
    gully = smoothstep(4000, 40000, area) * smoothstep(0.05, 0.25, steep) * smoothstep(20, 60, d)
    woods *= smoothstep(6, 16, d) * (1 - smoothstep(0.2, 0.5, wet))
    rock = rock * (wet < 0.99)
    b = np.maximum(wet, 0.4 * gully * (th not in ("city", "quarry", "beach", "speedway")))
    if th == "beach":   # sand up to the dunes, and blown between their grass
        open_ = np.clip(smoothstep(66, 50, t) + 0.55 * smoothstep(0.55, 0.95, dune) + 0.35 * smoothstep(0.1, 0.5, fbm(g, 60, 3, 0.5, sd + 8)) * smoothstep(200, 90, t), 0, 1) * (t > -400)
    else:
        open_ = np.clip(1 - woods - rock - (wet > 0.9), 0, 1)
    return np.stack([np.clip(woods, 0, 1), np.clip(rock, 0, 1), np.clip(b, 0, 1), np.maximum(open_, 0.004)], -1)

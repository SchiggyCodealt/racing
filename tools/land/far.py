"""far.py (v8.2): the land beyond the grid, out to 25 km -> land_far.bin (world/wild/land_far.gd). A part of the step `look`.

Real heights of a region that fits the biome (Mapzen/Tilezen terrain tiles, "skadi" hgt, about 30 m; fetched into GEO), turned and
moved to where they go on best from the grid's edge; the rest of the difference fades out over the first kilometres.
From it one mesh of right-angled triangles (RTIN), as fine as somebody on the road could see: a pixel of 1080 lines at every
distance, coarser where no part of the road sees it. Under the grid it dives away, so the edge needs no matching corners.

The woods on it, out to 5 km: cards of trees where land.gdshaderinc's wild_cover() paints crowns and the road can see them.

land_far.bin: vertices, triangles, groups, cards (uint32 each), then zlib: positions float32x3; uint8x4: the land's slope along x and
z (0.5 + 0.25 x m per m), sky, flow; uint8x4: crest, water, 0, 0; indices int32x3 (by group); per group: first index, count, box
(8 float32); per card 12 float32, a MultiMesh's rows: width, slope along x, 0, x / height, slope along z, 0, y / piece, tint, 1, z; then the
cards in 8 directions: first, count, box (8 float32)

(v8.3) A place by the sea (site.json water "sea"): the shore goes on beyond the map in capes and bays (COASTS), the land rises from it, and
  land_shore.bin  what land_sea.gdshader wants to know of the water: nx, nz (uint32), x0, z0, cell, level (float32), then zlib: float16
                  m from the shore (+ in the sea, - on land); uint8x3: how steep and rocky the nearest shore is, the depth (sqrt, 255 = 40 m),
                  how open to the waves
Villages, farms and a city's skyline out there:
  land_things.bin  count (uint32), zlib: 10 float32 each: kind (0 house, 1 church, 2 block, 3 tower, 4 lighthouse), x, y, z, length, height,
                  depth, yaw, seed 0..1, tint 0..1 (world/wild/land_town.gd)
"""
import gzip
import os
import struct
import urllib.request
import zlib

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import lib
import nature

GEO = os.environ.get("GEO_SKADI", "/home/user/geo/skadi")
URL = "https://s3.amazonaws.com/elevation-tiles-prod/skadi/%s/%s.hgt.gz"
CELL, N = 25.0, 2048
HALF = CELL * N / 2
FINE = 1 / 500.0     # allowed error (m per m of distance)
# where to look (lat, lon) and how far round it (m); up: heights x; sky: how much a high horizon is worth;
# craggy: ridges and gullies finer than the data; steps: m a ledge (mesas, canyons)
REGIONS = {
    "alpine": dict(at=(46.60, 7.96), reach=9000, up=1.0, sky=1.0, craggy=1.0),
    "pass": dict(at=(46.53, 10.47), reach=9000, up=1.0, sky=1.0, craggy=1.0),
    "desert": dict(at=(36.97, -110.10), reach=9000, up=1.25, sky=0.6, craggy=0.35, steps=55.0),
    "canyon": dict(at=(38.35, -109.68), reach=9000, up=1.2, sky=0.8, craggy=0.4, steps=48.0),
    "autumn": dict(at=(44.10, -72.80), reach=9000, up=1.0, sky=0.7, craggy=0.2),
    "arctic": dict(at=(68.40, 18.60), reach=9000, up=1.0, sky=0.8, craggy=0.4),
    "highland": dict(at=(56.66, -4.98), reach=9000, up=1.1, sky=0.9, craggy=0.7),
    "pinewood": dict(at=(61.32, 14.50), reach=5000, up=1.15, sky=0.5, craggy=0.1),
    "dunes": dict(at=(27.42, 7.50), reach=12000, up=1.3, sky=0.6, craggy=0.0),
    "frozen": dict(at=(53.29, 107.40), reach=6000, up=1.1, sky=0.5, craggy=0.5),
    "jungle": dict(at=(19.35, 98.60), reach=9000, up=1.0, sky=0.7, craggy=0.4),
    # (v8.3) Herefordshire; the Chianti; the Carolina sandhills; the hills of the Gard; the Riviera's mountains; Kerry; the Algarve; Franconia
    "farmland": dict(at=(52.10, -2.72), reach=9000, up=0.8, sky=0.3, craggy=0.0),
    "vineyards": dict(at=(43.52, 11.30), reach=9000, up=1.0, sky=0.7, craggy=0.0),
    "speedway": dict(at=(34.75, -79.60), reach=9000, up=0.7, sky=0.0, craggy=0.0),
    "quarry": dict(at=(43.95, 4.20), reach=9000, up=1.1, sky=0.6, craggy=0.25),
    "bay": dict(at=(43.98, 7.42), reach=9000, up=0.8, sky=0.9, craggy=0.5),
    "cliffs": dict(at=(51.88, -9.95), reach=8000, up=0.55, sky=0.5, craggy=0.3),
    "beach": dict(at=(37.25, -8.20), reach=8000, up=0.6, sky=0.3, craggy=0.0),
    "city": dict(at=(49.45, 10.90), reach=8000, up=0.6, sky=0.2, craggy=0.0),
    # (v8.4) the real circuits: the very land round them, neither turned nor moved (real): Northamptonshire; the Mur valley with the Seckau Alps
    # and the Zirbitzkogel; the Sarthe
    "parkland": dict(real=True, up=1.0, sky=0.0, craggy=0.0, dry=True),
    "styria": dict(real=True, up=1.0, sky=0.0, craggy=0.55, dry=True),
    "sarthe": dict(real=True, up=1.0, sky=0.0, craggy=0.0, dry=True),
}
# how the shore goes on beyond the map, on the one side and on the other: (from m, to m, degrees it turns out to sea); wander: degrees;
# rise: m until the land behind has its height; cliff: m it stands over the water; islands: (m out, m along, radius, height)
COASTS = {
    "bay": dict(legs=(((900, 5200, 48), (5200, 7600, -55), (12000, 15000, 40)), ((1500, 4200, 38), (4200, 6500, -45), (9000, 13000, 45))), wander=14, rise=700, cliff=5,
                islands=((5200, -2600, 420, 70),)),
    "cliffs": dict(legs=(((700, 2300, 62), (2300, 3900, -70), (6500, 9000, 55), (9000, 11000, -50)), ((1800, 3600, 45), (3600, 5200, -55), (8500, 12500, 50))), wander=26, rise=90,
                   cliff=30, islands=((2600, 900, 210, 58), (3300, 1500, 120, 46), (6800, -2600, 700, 120), (9500, 3500, 900, 150))),
    "beach": dict(legs=(((0, 7000, 7), (7000, 10500, 40), (10500, 13000, -40)), ((0, 9000, 5), (9000, 14000, 24))), wander=5, rise=420, cliff=3, islands=((9500, 2500, 600, 60),)),
}
# world/wild/land_biomes.gd "growth": share of woods, tree line (share of the grid's height range), rock; kinds: spruces 0..7, round crowns 8..15
WOODS = {"alpine": (0.55, 0.5, 0.3, (0, 8)), "pass": (0.5, 0.45, 0.45, (0, 8)), "autumn": (0.85, 9.0, 0.1, (8, 16)), "arctic": (0.35, 0.9, 0.25, (0, 8)),
         "highland": (0.3, 0.45, 0.4, (0, 8)), "pinewood": (0.85, 9.0, 0.1, (0, 8)), "frozen": (0.6, 2.0, 0.2, (0, 8)), "jungle": (0.95, 9.0, 0.1, (8, 16)),
         "farmland": (0.20, 9.0, 0.0, (8, 16)), "vineyards": (0.42, 9.0, 0.05, (8, 16)), "speedway": (0.80, 9.0, 0.0, (0, 8)), "quarry": (0.45, 9.0, 0.2, (8, 16)),
         "bay": (0.55, 9.0, 0.25, (8, 16)), "cliffs": (0.10, 9.0, 0.12, (8, 16)), "beach": (0.38, 9.0, 0.0, (8, 16)), "city": (0.22, 9.0, 0.0, (8, 16)),
         "parkland": (0.20, 9.0, 0.0, (8, 16)), "styria": (0.92, 4.0, 0.34, (0, 8)), "sarthe": (0.60, 9.0, 0.0, (4, 16))}
TREE_LINE = {"styria": 1130.0}   # land_biomes.gd "tree_line": m over the lowest ground of the grid
VALLEY = ("styria",)             # land_biomes.gd "valley": woods on the slopes only
SNOW = {"styria": 2130.0}        # m above the sea: what is left of the snow in July
# land_biomes.gd "fields": size of the patchwork's tile (m), and the trees along its hedges: m apart, width, height
HEDGES = {"farmland": (2300.0, 15.0, 27.0, 5.2), "vineyards": (1900.0, 26.0, 16.0, 6.5), "cliffs": (1300.0, 30.0, 16.0, 2.6), "beach": (2100.0, 28.0, 18.0, 4.0),
          "parkland": (2300.0, 14.0, 27.0, 5.4), "sarthe": (2000.0, 17.0, 24.0, 6.5)}
TILE = {"farmland": 2300.0, "vineyards": 1900.0, "speedway": 2600.0, "cliffs": 1300.0, "beach": 2100.0, "city": 1500.0, "parkland": 2300.0, "styria": 1700.0, "sarthe": 2000.0}
# woods on hillsides steeper than plants.py plants: from, all from this slope on; how wide and high a card is (m)
CLING = {"jungle": (0.75, 1.0, 25.0, 15.0)}
_tiles = {}


def tile(lat, lon):
    n = "%s%02d%s%03d" % ("N" if lat >= 0 else "S", abs(lat), "E" if lon >= 0 else "W", abs(lon))
    if n not in _tiles:
        p = os.path.join(GEO, n + ".hgt.gz")
        if not os.path.exists(p):
            os.makedirs(GEO, exist_ok=True)
            urllib.request.urlretrieve(URL % (n[:3], n), p)
        b = np.frombuffer(gzip.open(p).read(), ">i2").astype(np.float32)
        s = int(round(np.sqrt(b.size)))
        b = b.reshape(s, s)
        bad = (b < -400) | (b > 8900)
        if bad.any():  # holes: the nearest good value
            b = b[tuple(ndimage.distance_transform_edt(bad, return_distances=False, return_indices=True))]
        _tiles[n] = b
    return _tiles[n]


def region(at, half, step):
    """heights round a place on a square grid, x east, z south, 2 half / step + 1 points a side"""
    n = int(round(2 * half / step)) + 1
    m = (np.arange(n) * step - half)
    lat = at[0] - m / 111320.0
    lon = at[1] + m / (111320.0 * np.cos(np.radians(at[0])))
    out = np.zeros((n, n), np.float32)
    for a in range(int(np.floor(lat.min())), int(np.floor(lat.max())) + 1):
        for o in range(int(np.floor(lon.min())), int(np.floor(lon.max())) + 1):
            k, i = np.floor(lat) == a, np.floor(lon) == o
            if k.any() and i.any():
                t = tile(a, o)
                s = t.shape[0] - 1
                zz, xx = np.meshgrid((a + 1 - lat[k]) * s, (lon[i] - o) * s, indexing="ij")
                out[np.ix_(k, i)] = ndimage.map_coordinates(t, [zz, xx], order=1, mode="nearest")
    return out


def ridged(rng, n, cell, wave, octaves):
    """sharp crests and gullies, 0 mean, about -1 .. 1"""
    out, amp = np.zeros((n, n), np.float32), 1.0
    for _ in range(octaves):
        if wave < 2 * cell:
            break
        m = int(n * cell / wave) + 4
        lat = rng.standard_normal((m, m)).astype(np.float32)
        c = np.arange(n) * cell / wave + 1 + rng.random()
        zz, xx = np.meshgrid(c, c, indexing="ij")
        v = ndimage.map_coordinates(lat, [zz, xx], order=3, mode="nearest")
        out += amp * (0.55 - np.minimum(np.abs(v), 1.4))
        amp *= 0.55
        wave *= 0.5
    return out


def place(ground, dem, step, reg, rng):
    """where in the region (offset in m from its middle) and how turned the grid's edge fits best"""
    g = ground
    k = np.linspace(0, 1, 60)
    w, d = (g.nx - 1) * g.step, (g.nz - 1) * g.step
    x = np.concatenate([g.x0 + k * w, g.x0 + k * w, np.full(60, g.x0), np.full(60, g.x0 + w)])
    z = np.concatenate([np.full(60, g.z0), np.full(60, g.z0 + d), g.z0 + k * d, g.z0 + k * d])
    h = g.height(x, z)
    cx, cz = g.x0 + w / 2, g.z0 + d / 2
    x, z = x - cx, z - cz
    a = np.arange(24) * np.pi / 12
    rx = np.concatenate([np.cos(a) * r for r in (3500, 5000, 7000, 10000)])
    rz = np.concatenate([np.sin(a) * r for r in (3500, 5000, 7000, 10000)])
    rr = np.repeat([3500, 5000, 7000, 10000], 24)
    half = (dem.shape[0] - 1) / 2
    best = None
    span = max(np.ptp(h), 60.0)
    for turn in range(12):
        c, s = np.cos(turn * np.pi / 6), np.sin(turn * np.pi / 6)
        o = np.arange(-reg["reach"], reg["reach"] + 1, 600.0)
        ox, oz = [v.ravel() for v in np.meshgrid(o, o)]

        def read(px, pz):
            u, v = c * px - s * pz, s * px + c * pz
            return ndimage.map_coordinates(dem, [half + (oz[:, None] + v[None]) / step, half + (ox[:, None] + u[None]) / step], order=1, mode="nearest")
        diff = h[None] - read(x, z) * reg["up"]
        off = diff.mean(1)
        miss = diff.std(1)
        far = (read(rx, rz) * reg["up"] + off[:, None] - h.mean()) / rr[None]
        sky = np.maximum.reduce(far.reshape(len(ox), 4, 24), axis=1).mean(1)
        cost = miss / span - reg["sky"] * 4.0 * np.minimum(sky, 0.22)
        j = int(np.argmin(cost))
        if best is None or cost[j] < best[0]:
            best = (cost[j], turn * np.pi / 6, ox[j], oz[j], off[j], miss[j], sky[j])
    return best[1:]


def at_home(tid):
    """(lat, lon) of a real place's origin"""
    r = nature.raw(tid)
    return (r["origin"]["lat"], r["origin"]["lon"]) if r else None


def over_sea(tid, g):
    """m a real place's heights in the game lie over those above the sea (0, or less where the place was let down)"""
    k = 60.0
    dem = region(at_home(tid), 9000, k)
    x, z = np.meshgrid(np.arange(g.x0 + 60, g.x0 + (g.nx - 1) * g.step - 60, 150.0), np.arange(g.z0 + 60, g.z0 + (g.nz - 1) * g.step - 60, 150.0))
    half = (dem.shape[0] - 1) / 2
    return float(np.median(g.height(x, z) - ndimage.map_coordinates(dem, [half + z / k, half + x / k], order=1, mode="nearest")))


def heights(tid, g, biome):
    """the far heights on a square of N + 1 points of CELL m round the grid's middle; returns also its corner"""
    reg = REGIONS.get(biome, REGIONS["alpine"])
    rng = np.random.default_rng(lib.seed(tid, "far"))
    # the grid's middle, on whole cells
    x0 = np.round((g.x0 + (g.nx - 1) * g.step / 2 - HALF) / CELL) * CELL
    z0 = np.round((g.z0 + (g.nz - 1) * g.step / 2 - HALF) / CELL) * CELL
    sea = sea_of(tid)
    real = reg.get("real") and at_home(tid)
    if real:
        reg = dict(reg, at=real)
        turn, ox, oz, off, miss, sky = 0.0, x0 + HALF, z0 + HALF, over_sea(tid, g), 0.0, 0.0
    else:
        reg = reg if "at" in reg else REGIONS["farmland"]
        turn, ox, oz, off, miss, sky = place(g, region(reg["at"], 32000, 40.0), 40.0, reg, rng)
    m = np.arange(N + 1) * CELL - HALF
    zz, xx = np.meshgrid(m, m, indexing="ij")
    c, s = np.cos(turn), np.sin(turn)
    big = region(reg["at"], 44000, 25.0)
    half = (big.shape[0] - 1) / 2
    raw = ndimage.map_coordinates(big, [half + (oz + s * xx + c * zz) / 25.0, half + (ox + c * xx - s * zz) / 25.0], order=3, mode="nearest")
    flat = ndimage.maximum_filter(raw, 5) - ndimage.minimum_filter(raw, 5) < 0.8  # lakes
    water = ndimage.binary_opening(flat, iterations=2)
    if biome in ("dunes", "desert", "canyon") or reg.get("dry"):
        water[:] = False
    f = raw * reg["up"] + off
    if biome == "dunes":  # the land's broad waves are real, the dunes are those of the grid (dunes.py)
        import terrain
        f = ndimage.gaussian_filter(f, 16)
        fine = np.arange(2 * N + 1) * CELL / 2
        fz, fx = np.meshgrid(z0 + fine, x0 + fine, indexing="ij")
        v = terrain.dunes.Dunes(terrain.WIND, lib.seed(tid)).field(fx, fz, CELL / 2, np.ones(fx.shape, np.float32), 1)
        f = f + ndimage.convolve(v, np.outer([1, 2, 1], [1, 2, 1]) / 16.0)[::2, ::2]
    gz, gx = np.gradient(f, CELL)
    st = ndimage.gaussian_filter(np.hypot(gx, gz), 2)
    if reg.get("steps"):
        L = reg["steps"]
        t = f / L + 0.35 * lib.fbm(lib.Ground(0, 0, f, CELL), 4000, 3, 0.5, 5)
        fr = t - np.floor(t)
        f = f + (np.clip((fr - 0.5) * 3.2 + 0.5, 0, 1) - fr) * L * 0.85 * lib.smoothstep(0.10, 0.30, st)
    if reg["craggy"] > 0:
        f = f + ridged(rng, N + 1, CELL, 420.0, 4) * 46.0 * reg["craggy"] * np.minimum(st, 1.0) ** 1.2 * ~water
    # the edge: the difference there, near it exactly, further out ever smoother and smaller
    x, z = m + x0 + HALF, m + z0 + HALF
    dx = np.maximum(np.maximum(g.x0 - x, x - g.x0 - (g.nx - 1) * g.step), 0)
    dz = np.maximum(np.maximum(g.z0 - z, z - g.z0 - (g.nz - 1) * g.step), 0)
    out = np.hypot(dx[None, :], dz[:, None])
    inside = out == 0
    X, Z = np.meshgrid(x, z)
    near = g.height(np.clip(X, g.x0, g.x0 + (g.nx - 1) * g.step), np.clip(Z, g.z0, g.z0 + (g.nz - 1) * g.step))
    if sea:  # what lies under the water says nothing about the land behind
        near = np.where(near < sea["level"] + 1, np.maximum(near, sea["level"]), near)
        water[:] = False
    diff = near - f
    exact = np.where(inside, diff, 0)
    r = ndimage.binary_dilation(inside, iterations=2) & ~ndimage.binary_erosion(inside, iterations=3)
    soft = np.zeros_like(f)
    for sg in (90, 40, 16, 6):  # cells
        w = ndimage.gaussian_filter(r.astype(np.float32), sg, mode="constant")
        v = ndimage.gaussian_filter(np.where(r, near - f, 0).astype(np.float32), sg, mode="constant")
        t = np.clip(w / (w.max() * 0.10 + 1e-9), 0, 1) if sg < 90 else 1.0
        soft = soft * (1 - t) + np.where(w > 1e-9, v / np.maximum(w, 1e-9), 0) * t
    pin = near_diff(diff, inside)
    k = lib.smoothstep(0, 500, out)
    e = (pin * (1 - k) + soft * k) * (1 - lib.smoothstep(300, 7000, out)) ** 1.5
    f = np.where(inside, near, f + e)
    if sea:
        true = g.height(np.clip(X, g.x0, g.x0 + (g.nx - 1) * g.step), np.clip(Z, g.z0, g.z0 + (g.nz - 1) * g.step))
        f = coast(tid, biome, sea, g, np.where(inside | (out < 200), np.where(out < 200, f + true - near, f), f), x0, z0, out, inside, rng)
    if water.any() and biome not in ("dunes",):
        # a lake stays level: each to its own mean, unless it touches the grid
        lab, cnt = ndimage.label(water & (out > 900))
        if cnt:
            mean = ndimage.mean(f, lab, np.arange(1, cnt + 1))
            size = ndimage.sum(np.ones_like(f), lab, np.arange(1, cnt + 1))
            keep = np.concatenate([[False], size > 60])
            lvl = np.concatenate([[0], mean])
            water = keep[lab]
            f = np.where(water, lvl[lab], f)
        else:
            water[:] = False
    note = "turned %.0f, %.1f/%.1f km off, misses by %.0f m, horizon %.1f deg" % (np.degrees(turn), ox / 1000, oz / 1000, miss, np.degrees(np.arctan(sky)))
    return f.astype(np.float32), x0, z0, out, inside, water, note


def near_diff(diff, inside):
    """the difference at the nearest point of the grid's edge"""
    i = ndimage.distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return diff[tuple(i)]


def sea_of(tid):
    """the sea of site.json, or None"""
    for w in lib.read(lib.site(tid, "site.json")).get("water", []):
        if w["kind"] == "sea":
            return w
    return None


def ashore(sea, biome, x0, z0, n, cell, rng):
    """the mask of the sea on a square of n points: the shore's line goes on beyond its ends (COASTS)"""
    c = COASTS.get(biome, COASTS["bay"])
    o = np.array(sea["out"], float)
    o /= np.hypot(*o)
    p = np.array(sea["shore"], float)
    ends = []
    for q, legs in ((p[::-1], c["legs"][0]), (p, c["legs"][1])):  # each time from the end of q on
        k = q[max(0, len(q) - 12)]
        t = (q[-1] - k) / max(np.hypot(*(q[-1] - k)), 1e-6)
        al = np.array([-o[1], o[0]])
        al = al if al @ (q[-1] - q[0]) >= 0 else -al
        side = 1.0 if al[0] * o[1] - al[1] * o[0] > 0 else -1.0  # which way turning goes out to sea
        step, m = 60.0, 700
        d = np.arange(m) * step
        turn = np.zeros(m)
        for a, b, deg in legs:
            turn += deg * lib.smoothstep(a, a + 500, d) * (1 - lib.smoothstep(b - 300, b + 200, d))
        w = ndimage.gaussian_filter1d(rng.standard_normal(m + 40), 7)[20:-20]
        turn += c["wander"] * w / w.std() * lib.smoothstep(0, 900, d)
        a0 = np.arctan2(t[0] * al[1] - t[1] * al[0], t @ al) * -1.0  # from al to t
        ang = np.radians(turn) * side + a0 * (1 - lib.smoothstep(0, 700, d))
        base = np.arctan2(al[1], al[0])
        ends.append(q[-1] + np.cumsum(np.stack([np.cos(base + ang), np.sin(base + ang)], 1) * step, 0))
    line = np.concatenate([ends[0][::-1], p, ends[1]])
    ring = np.concatenate([line, [line[-1] + o * 90000, line[0] + o * 90000]])
    im = Image.new("1", (n, n), 0)
    ImageDraw.Draw(im).polygon([((a - x0) / cell, (b - z0) / cell) for a, b in ring], fill=1)
    return np.asarray(im).copy()


def coast(tid, biome, sea, g, f, x0, z0, out, inside, rng):
    """the far heights with the shore in them"""
    c, level = COASTS.get(biome, COASTS["bay"]), sea["level"]
    wet = ashore(sea, biome, x0, z0, N + 1, CELL, rng)
    o = np.array(sea["out"], float) / np.hypot(*sea["out"])
    mid = np.array(sea["shore"], float).mean(0)
    m = np.arange(N + 1) * CELL
    X, Z = np.meshgrid(x0 + m, z0 + m)
    land = ndimage.distance_transform_edt(~wet) * CELL
    deep = ndimage.distance_transform_edt(wet) * CELL
    rough = ndimage.zoom(rng.standard_normal((N // 16 + 3, N // 16 + 3)), 16, order=3)[: N + 1, : N + 1]
    fine = ndimage.zoom(rng.standard_normal((N // 5 + 3, N // 5 + 3)), 5, order=3)[: N + 1, : N + 1]
    stand = c["cliff"] * np.clip(1 + 0.35 * rough + 0.18 * fine, 0.4, 2)
    k = lib.smoothstep(0, c["rise"], land - (20 if c["rise"] < 200 else 0))
    up = level + np.maximum(f - level, stand + 0.012 * np.minimum(land, 4000)) * k ** 0.8 + 1.0
    if biome == "cliffs":
        up = level + 1 + np.maximum(f - level, stand) * lib.smoothstep(0, 55 + 30 * np.clip(fine, -1, 1), land)
    bed = level - np.clip(1.0 + 0.055 * deep, 0, 45)
    new = np.where(wet, bed, up)
    for away, along, rad, high in c["islands"]:
        at = mid + o * away + np.array([-o[1], o[0]]) * along
        d = np.hypot(X - at[0], (Z - at[1]) * 1.25)
        near = d < rad * 2
        q = 1 - (d[near] / rad) ** 2 + 0.35 * fine[near] + 0.4 * rough[near]
        new[near] = np.maximum(new[near], level - 14 + (high + 14) * np.clip(q + 0.15, 0, 1.4) ** 0.6)
    t = lib.smoothstep(0, 260, out)
    return np.where(inside, f, f * (1 - t) + new * t).astype(np.float32)


def shore_map(tid, biome, sea, g, f, x0, z0):
    """land_shore.bin: 8 m cells, 1.6 km beyond the map"""
    cell, more, level = 8.0, 1600.0, sea["level"]
    ax, az = np.floor((g.x0 - more) / cell) * cell, np.floor((g.z0 - more) / cell) * cell
    nx, nz = int((g.nx * g.step + 2 * more) / cell) + 1, int((g.nz * g.step + 2 * more) / cell) + 1
    X, Z = np.meshgrid(ax + np.arange(nx) * cell, az + np.arange(nz) * cell)
    h = ndimage.map_coordinates(f, [(Z - z0) / CELL, (X - x0) / CELL], order=1, mode="nearest")
    ins = (X >= g.x0) & (X <= g.x0 + (g.nx - 1) * g.step) & (Z >= g.z0) & (Z <= g.z0 + (g.nz - 1) * g.step)
    h = np.where(ins, g.height(X, Z), h)
    wet = h < level
    lab, cnt = ndimage.label(wet)  # (a hollow behind the beach is no sea)
    if cnt > 1:
        big = np.argmax(np.bincount(lab.ravel())[1:]) + 1
        wet = lab == big
    d = ndimage.distance_transform_edt(wet) * cell - ndimage.distance_transform_edt(~wet) * cell
    d = ndimage.gaussian_filter(d, 1.3 if biome != "cliffs" else 0.8)   # (sea stacks are small: the white water is to reach their feet)
    gz, gx = np.gradient(ndimage.gaussian_filter(h, 0.6), cell)
    st = lib.smoothstep(0.22, 0.7, ndimage.maximum_filter(np.hypot(gx, gz), 3))
    edge = wet ^ ndimage.binary_erosion(wet)
    i = ndimage.distance_transform_edt(~edge, return_distances=False, return_indices=True)
    rock = ndimage.gaussian_filter(st[tuple(i)], 2.0)
    # how far the waves come from: 16 directions, up to 900 m
    s = wet[::4, ::4].astype(np.float32)
    free = np.zeros_like(s)
    for a in np.arange(16) * np.pi / 8:
        go = np.ones_like(s)
        for r in range(1, 29, 2):
            go = np.minimum(go, ndimage.shift(s, (r * np.sin(a), r * np.cos(a)), order=0, mode="nearest"))
        free += go
    free = ndimage.zoom(ndimage.gaussian_filter(np.clip(free / 6.0, 0, 1), 1.0), 4, order=1)
    free = np.pad(free, ((0, max(0, nz - free.shape[0])), (0, max(0, nx - free.shape[1]))), mode="edge")[:nz, :nx]
    depth = np.sqrt(np.clip((level - h) / 40.0, 0, 1))
    b8 = lambda a, n: np.round(np.round(np.clip(a, 0, 1) * n) * 255 / n).astype("u1")  # noqa: E731
    d = np.where(np.abs(d) < 120, np.round(d * 4) / 4, np.round(np.clip(d, -400, 800) / 8) * 8)
    blob = d.astype("<f2").tobytes() + np.stack([b8(rock, 32), b8(depth, 128), b8(free, 24)], -1).tobytes()
    with open(lib.site(tid, "land_shore.bin"), "wb") as o:
        o.write(struct.pack("<IIffff", nx, nz, ax, az, cell, level) + zlib.compress(blob, 9))
    return "shore %d KB" % (os.path.getsize(lib.site(tid, "land_shore.bin")) // 1024)


def field_at(biome, x, z):
    """the patchwork at points, as land.gdshaderinc's field_at(): id 0..255, m to the edge, kind of the edge 0..1, the rows' yaw (radians: along x = 0)"""
    if "fields" not in _tiles:
        _tiles["fields"] = np.asarray(Image.open(os.path.join(lib.ROOT, "assets/real/tex/tr_wild/fields.png")))
    s = TILE[biome]
    a = _tiles["fields"][(np.mod(np.asarray(z) / s, 1) * 1024).astype(int) % 1024, (np.mod(np.asarray(x) / s, 1) * 1024).astype(int) % 1024]
    return a[..., 0], a[..., 1] / 8.0 * s / 1024, a[..., 3] / 255.0, a[..., 2] / 256.0 * np.pi


def things(tid, biome, g, road, f, x0, z0, vis, out, sea, rng):
    """land_things.bin: houses and towers beyond the map, for the eye only"""
    path = lib.site(tid, "land_things.bin")
    if biome not in ("farmland", "vineyards", "speedway", "quarry", "bay", "cliffs", "beach", "city") + nature.PLACES:
        if os.path.exists(path):
            os.remove(path)
        return ""
    level = sea["level"] if sea else -1e4
    gz, gx = np.gradient(ndimage.gaussian_filter(f, 0.8), CELL)
    slope = np.hypot(gx, gz)
    high = f - ndimage.gaussian_filter(f, 20)
    x1, z1 = g.x0 + (g.nx - 1) * g.step, g.z0 + (g.nz - 1) * g.step
    rd = lambda a, x, z: ndimage.map_coordinates(a, [(z - z0) / CELL, (x - x0) / CELL], order=1, mode="nearest")  # noqa: E731
    got = []

    def put(kind, x, z, l, h, d, yaw, sink=0.6):
        n = len(x)
        full = lambda v: np.broadcast_to(np.asarray(v, float), (n,))  # noqa: E731
        y = rd(f, x, z) - sink - rd(slope, x, z) * full(d) * 0.35
        got.append(np.stack([full(kind), x, y, z, full(l), full(h) + rd(slope, x, z) * full(d) * 0.35, full(d), full(yaw), rng.random(n), rng.random(n)], -1))

    def ring(near, far, space):
        x, z = lib.scatter(rng, g.x0 - far, g.z0 - far, x1 + far, z1 + far, space)
        off = np.hypot(np.maximum(np.maximum(g.x0 - x, x - x1), 0), np.maximum(np.maximum(g.z0 - z, z - z1), 0))
        ok = (off > near) & (off < far)
        return x[ok], z[ok], off[ok]

    if biome == "city":
        cx, cz = float(road.px.mean()), float(road.pz.mean())
        spots = [s for s in lib.read(lib.site(tid, "spots.json"), []) if s["kind"] == "mark:towers"]
        a0 = np.arctan2(spots[0]["z"] - cz, spots[0]["x"] - cx) if spots else 0.6
        half = max(x1 - g.x0, z1 - g.z0) / 2
        hubs = [(cx + np.cos(a0 + da) * (half + r), cz + np.sin(a0 + da) * (half + r), w, h) for da, r, w, h in
                ((0.0, 900, 620, 190), (0.55, 2300, 800, 150), (2.4, 1500, 520, 120), (-1.7, 2600, 700, 135), (3.9, 3400, 900, 110))]
        for near, far, space, grow in ((25, 700, 62, 1.0), (700, 2200, 92, 1.35), (2200, 5200, 170, 2.0)):
            x, z, off = ring(near, far, space)
            _, edge, kind, yaw = field_at(biome, x, z)
            ok = (rd(vis, x, z) > 0.03) & ((edge > 15) | (kind < 0.5)) & (rng.random(len(x)) < 0.80)
            x, z, off, yaw = x[ok], z[ok], off[ok], yaw[ok]
            n = len(x)
            core = np.zeros(n)
            for hx, hz, w, h in hubs:
                core = np.maximum(core, np.exp(-((x - hx) ** 2 + (z - hz) ** 2) / (2 * w * w)) * h)
            h = 11 + 17 * rng.random(n) ** 1.6 + (rng.random(n) < 0.06) * rng.uniform(15, 45, n)
            tall = rng.random(n) < core / 230
            h = np.where(tall, core * rng.uniform(0.45, 1.25, n) + 25, h * (1 + core / 200))
            w = np.where(tall, rng.uniform(22, 40, n), rng.uniform(18, 46, n) * grow)
            put(np.where(tall, 3, 2), x, z, w, h, np.where(tall, w * rng.uniform(0.7, 1.1, n), rng.uniform(13, 24, n) * grow), yaw + (rng.random(n) < 0.3) * np.pi / 2, 3.0)
    else:
        # towns: how many, houses each, spread m, church, from .. to m off the map, steepest ground, on hilltops?
        many, houses, wide, near, far, steepest, top = {"farmland": (5, 34, 95, 160, 2600, 0.16, 0.0), "vineyards": (5, 60, 75, 200, 3600, 0.34, 1.0),
                                                        "speedway": (4, 16, 160, 200, 2600, 0.2, 0.0), "quarry": (3, 34, 80, 400, 3500, 0.3, 0.6), "bay": (9, 120, 260, 120, 5200, 0.62, -0.4),
                                                        "cliffs": (6, 20, 130, 120, 3600, 0.3, 0.0), "beach": (6, 55, 260, 120, 4500, 0.3, -0.3),
                                                        "parkland": (7, 40, 120, 160, 3800, 0.16, 0.2), "styria": (12, 46, 150, 160, 5200, 0.16, -0.2), "sarthe": (8, 40, 170, 160, 3000, 0.16, 0.0)}[biome]
        x, z, off = ring(near, far, 90)
        y = rd(f, x, z)
        wet = rd((f < level + 2.5).astype(np.float32), x, z) > 0.02
        score = 1.2 * rd(vis, x, z) + top * np.clip(rd(high, x, z) / 25, -1, 1.5) - 3 * np.maximum(rd(slope, x, z) - steepest * 0.6, 0) / steepest - off / far * 0.7
        if sea:
            score -= np.clip((y - level) / (260 if biome == "bay" else 70), 0, 2)
        score = score + rng.random(len(x)) * 0.8 - 9 * wet
        for _ in range(many):
            j = int(np.argmax(score))
            if score[j] < -4:
                break
            score[np.hypot(x - x[j], z - z[j]) < (900 if biome != "bay" else 650)] = -9
            n = int(houses * rng.uniform(0.7, 1.3) * (1 + (off[j] > 1500) * 0.3))
            r, a = np.abs(rng.normal(0, 1, n * 2)) * wide, rng.random(n * 2) * 2 * np.pi
            hx, hz = x[j] + r * np.cos(a), z[j] + r * np.sin(a) * 0.7
            ofx = np.maximum(np.maximum(g.x0 - hx, hx - x1), 0) + np.maximum(np.maximum(g.z0 - hz, hz - z1), 0)
            ok = (ofx > 25) & (rd(slope, hx, hz) < steepest * 1.25) & (rd(f, hx, hz) > level + 2.5)
            hx, hz = hx[ok][:n], hz[ok][:n]
            if len(hx) < 3:
                continue
            keep = np.ones(len(hx), bool)  # not into each other
            for i in range(1, len(hx)):
                keep[i] = not (np.hypot(hx[:i] - hx[i], hz[:i] - hz[i])[keep[:i]] < 12.5).any()
            hx, hz = hx[keep], hz[keep]
            m = len(hx)
            yaw = np.arctan2(rd(gx, hx, hz), rd(gz, hx, hz)) * -1.0 + rng.normal(0, 0.15, m) + (rng.random(m) < 0.25) * np.pi / 2
            if biome in ("bay", "beach"):
                block = rng.random(m) < (0.42 if biome == "bay" else 0.3)
                put(np.where(block, 2, 0), hx, hz, rng.uniform(11, 20, m) + 8 * block, rng.uniform(6.5, 11, m) + block * rng.uniform(3, 14, m), rng.uniform(8.5, 12, m), yaw)
            else:
                put(0, hx, hz, rng.uniform(9, 17, m), rng.uniform(4.6, 7.4, m), rng.uniform(6.5, 9.5, m), yaw)
            if biome != "speedway" and not (biome == "beach" and rng.random() < 0.6):
                put(1, x[j:j + 1], z[j:j + 1], 6.0, 19.0 if biome == "cliffs" else 26.0, 6.0, rng.random() * 3)
        # single farms
        x, z, off = ring(80, 3000, 420)
        ok = (rd(vis, x, z) > 0.2) & (rd(slope, x, z) < 0.2) & (rd(f, x, z) > level + 6) & (rng.random(len(x)) < 0.4)
        x, z = x[ok], z[ok]
        for k in range(3):
            put(0, x + 17 * np.cos(k * 2.1) * (k > 0), z + 17 * np.sin(k * 2.1) * (k > 0), rng.uniform(10, 24, len(x)), rng.uniform(4.5, 7, len(x)), rng.uniform(7, 10, len(x)), rng.random(len(x)) * 3)
    a = np.concatenate(got).astype("<f4")
    a[:, 1:8] = np.round(a[:, 1:8] * 8) / 8
    a[:, 8:] = np.round(a[:, 8:] * 64) / 64
    with open(path, "wb") as o:
        o.write(struct.pack("<I", len(a)) + zlib.compress(a.tobytes(), 9))
    return ", %d buildings" % len(a)


def hedges(biome, g, f, x0, z0, vis, rng):
    """cards of bushes and trees along the field's hedges beyond the map: (m off the map, rows for plant())"""
    s, apart, w, tall = HEDGES[biome]
    x1, z1 = g.x0 + (g.nx - 1) * g.step, g.z0 + (g.nz - 1) * g.step
    a = np.asarray(Image.open(os.path.join(lib.ROOT, "assets/real/tex/tr_wild/fields.png")))
    k, i = np.nonzero((a[..., 1] < 9) & (a[..., 3] > 128))
    out = []
    far = 2300.0
    for tz in range(int(np.floor((g.z0 - far) / s)), int(np.floor((z1 + far) / s)) + 1):
        for tx in range(int(np.floor((g.x0 - far) / s)), int(np.floor((x1 + far) / s)) + 1):
            x, z = (tx + (i + rng.random(len(i))) / 1024) * s, (tz + (k + rng.random(len(k))) / 1024) * s
            off = np.hypot(np.maximum(np.maximum(g.x0 - x, x - x1), 0), np.maximum(np.maximum(g.z0 - z, z - z1), 0))
            gone = noise(x / 340, z / 340, "b") > 0.62  # gaps
            ok = (off > 12) & (off < far) & ~gone & (rng.random(len(x)) < s / 1024 / apart * (0.55 if off.min() > 900 else 1.0))
            x, z, off = x[ok], z[ok], off[ok]
            at = [(z - z0) / CELL, (x - x0) / CELL]
            v = ndimage.map_coordinates(vis, at, order=1, mode="nearest") > 0.05
            x, z, off, at = x[v], z[v], off[v], [at[0][v], at[1][v]]
            n = len(x)
            oak = rng.random(n) < 0.16
            c = np.zeros((n, 12), "<f4")
            c[:, 0] = np.round(w * rng.uniform(0.7, 1.3, n) * np.where(oak, 0.9, 1.0), 1)
            c[:, 4] = np.round(tall * rng.uniform(0.7, 1.3, n) * np.where(oak, 2.4, 1.0), 1)
            c[:, 3], c[:, 11] = np.round(x * 2) / 2, np.round(z * 2) / 2
            c[:, 7] = np.round(ndimage.map_coordinates(f, at, order=1, mode="nearest") * 4) / 4
            c[:, 8], c[:, 9], c[:, 10] = rng.integers(8, 16, n), np.round(rng.random(n) * 64) / 64, 1
            out.append((off, c))
    return out


def seen(f, x0, z0, road):
    """0..1 on a grid of 4 cells: can it be seen from the road (3 m up)?"""
    s = f[::4, ::4]
    cell = CELL * 4
    vis = np.zeros_like(s)
    r = np.concatenate([np.arange(300, 3000, 100.0), 3000 * 1.028 ** np.arange(80)])
    r = r[r < HALF * 1.3]
    a = np.arange(900) * 2 * np.pi / 900
    ca, sa = np.cos(a)[:, None], np.sin(a)[:, None]
    for i in np.linspace(0, road.count - 1, 28).astype(int):
        px, pz = (road.px[i] - x0 + ca * r) / cell, (road.pz[i] - z0 + sa * r) / cell
        h = ndimage.map_coordinates(s, [pz, px], order=1, mode="constant", cval=-1e4)
        el = (h - road.py[i] - 3.0) / r - r / 1.49e7
        top = np.maximum.accumulate(el, 1)
        ok = (el >= top - 0.004) & (px > 0) & (pz > 0) & (px < s.shape[1] - 1) & (pz < s.shape[0] - 1)
        vis[np.rint(pz[ok]).astype(int), np.rint(px[ok]).astype(int)] = 1
    vis = ndimage.binary_closing(np.pad(vis, 3) > 0, iterations=2)[3:-3, 3:-3]
    return ndimage.binary_dilation(vis, iterations=1).astype(np.float32)


def rtin(f, tol):
    """triangles (index triples into the grid) that stay within tol (m, per point) of f"""
    n = f.shape[0] - 1
    err = np.zeros_like(f)
    s = 1
    while s <= n // 2:
        # middles of level edges of 2 s
        for ax in (0, 1):
            g = f if ax == 0 else f.T
            e = err if ax == 0 else err.T
            t = tol if ax == 0 else tol.T
            m = np.abs(g[s::2 * s, ::2 * s] - 0.5 * (g[:-1:2 * s, ::2 * s] + g[2 * s::2 * s, ::2 * s])) / t[s::2 * s, ::2 * s]
            if s > 1:
                q = s // 2
                c = np.pad(e, q, mode="constant")
                for a in (-q, q):
                    for b in (-q, q):
                        m = np.maximum(m, c[q + s + a:c.shape[0] - q + a:2 * s, q + b:c.shape[1] - q + b:2 * s][: m.shape[0], : m.shape[1]])
            e[s::2 * s, ::2 * s] = m
        # middles of the slanting ones: the squares' middles
        c = f[s::2 * s, s::2 * s]
        a = f[:-1:2 * s, :-1:2 * s]
        b = f[2 * s::2 * s, 2 * s::2 * s]
        p = f[:-1:2 * s, 2 * s::2 * s]
        q = f[2 * s::2 * s, :-1:2 * s]
        k, i = np.meshgrid(np.arange(c.shape[0]), np.arange(c.shape[1]), indexing="ij")
        even = (k + i) % 2 == 0
        m = np.abs(c - 0.5 * np.where(even, a + b, p + q)) / tol[s::2 * s, s::2 * s]
        m = np.maximum.reduce([m, err[:-1:2 * s, s::2 * s], err[2 * s::2 * s, s::2 * s], err[s::2 * s, :-1:2 * s], err[s::2 * s, 2 * s::2 * s]])
        err[s::2 * s, s::2 * s] = m
        s *= 2
    a = np.array([[0, 0], [n, n]])
    b = np.array([[n, n], [0, 0]])
    c = np.array([[0, n], [n, 0]])
    done = []
    while len(a):
        m = (a + b) // 2
        small = np.abs(a - b).sum(1) <= 2 * 0 + 1
        split = (err[m[:, 0], m[:, 1]] > 1) & ~small & (np.abs(a - c).sum(1) > 1)
        done.append(np.stack([a[~split], b[~split], c[~split]], 1))
        a, b, c, m = a[split], b[split], c[split], m[split]
        a, b, c = np.concatenate([c, b]), np.concatenate([a, c]), np.concatenate([m, m])
    t = np.concatenate(done)
    return t[..., 0] * (n + 1) + t[..., 1]


def noise(x, z, ch):
    """noise.png as the shader reads it at (x, z) in tiles"""
    if "noise" not in _tiles:
        _tiles["noise"] = np.asarray(Image.open(os.path.join(lib.ROOT, "assets/real/tex/tr_wild/noise.png")), np.float32) / 255
    a = _tiles["noise"][..., "rgba".index(ch)]
    return ndimage.map_coordinates(a, [np.mod(z, 1) * 512 - 0.5, np.mod(x, 1) * 512 - 0.5], order=1, mode="grid-wrap")


def smooth(a, b, x):
    return lib.smoothstep(a, b, x) if b > a else 1 - lib.smoothstep(b, a, x)


def plant(tid, g, biome, road, f, x0, z0, vis, sky, fl, cr, water, rng):
    """the cards of the woods; the same sums as wild_cover() and land_far.gdshader"""
    if biome not in WOODS:
        return np.zeros((0, 12), "<f4"), np.zeros((8, 8), "<f4")
    share, line, _, kinds = WOODS[biome]
    y0, y1 = float(g.h.min()), float(g.h.max())
    line, band = y0 + (y1 - y0) * line, max(40.0, (y1 - y0) * 0.15)
    if biome in TREE_LINE:
        line, band = y0 + TREE_LINE[biome], 130.0
    cover = np.asarray(Image.open(lib.site(tid, "cover.png")).convert("RGBA"), np.float32)[..., 0] / 255
    gz, gx = np.gradient(ndimage.gaussian_filter(f, 0.8), CELL)
    x1, z1 = g.x0 + (g.nx - 1) * g.step, g.z0 + (g.nz - 1) * g.step
    out = []
    for near, far, space, w, tall in ((0, 700, 31, 46, 1.0), (700, 1700, 44, 58, 1.12), (1700, 3600, 74, 92, 1.4)):
        x, z = lib.scatter(rng, g.x0 - far, g.z0 - far, x1 + far, z1 + far, space)
        ox, oz = np.maximum(np.maximum(g.x0 - x, x - x1), 0), np.maximum(np.maximum(g.z0 - z, z - z1), 0)
        off = np.hypot(ox, oz)
        ok = (off > max(near, 14)) & (off <= far)
        x, z, off = x[ok], z[ok], off[ok]
        at = [(z - z0) / CELL, (x - x0) / CELL]
        rd = lambda a: ndimage.map_coordinates(a, at, order=1, mode="nearest")
        ok = (rd(vis) > 0.05) & (rd(water.astype(np.float32)) < 0.1)
        x, z, off = x[ok], z[ok], off[ok]
        at = [(z - z0) / CELL, (x - x0) / CELL]
        y, sx, sz = rd(f), rd(gx), rd(gz)
        slope = np.hypot(sx, sz)
        a_b, b_a = noise(x / 2600, z / 2600, "b"), noise(z / 540, x / 540, "a")
        ragged = (a_b - 0.5) * 0.9 + (b_a - 0.5) * 0.7
        flow_ = rd(fl)
        wood = smooth(-0.10, 0.14, ragged + share - 0.5 + flow_ * 0.25 - 0.05)
        wood *= 1 - smooth(-0.8, 0.8, (y - line) / band + ragged * 1.6 + (0.4 - flow_) * 0.8)
        wood *= 1 - smooth(0.85, 1.25, slope + (b_a - 0.5) * 0.4)
        if biome in VALLEY:
            wood *= smooth(0.05, 0.14, slope + (b_a - 0.5) * 0.12 + (noise(x / 2600, z / 2600, "a") - 0.5) * 0.10)
        mx = (g.nx - 1) - np.abs((g.nx - 1) - np.abs((x - g.x0) / g.step))
        mz = (g.nz - 1) - np.abs((g.nz - 1) - np.abs((z - g.z0) / g.step))
        here = ndimage.map_coordinates(cover, [np.clip(mz, 0, g.nz - 1), np.clip(mx, 0, g.nx - 1)], order=1)
        rim = smooth(60, 520, off + (noise(x / 210, z / 210, "b") - 0.5) * 160)
        wood = here + (wood - here) * rim
        ok = smooth(0.25, 0.70, wood + (rng.random(len(x)) - 0.5) * 0.3) > 0.5
        n = int(ok.sum())
        s = rng.uniform(0.85, 1.15, n)
        # upright at the tree line, small near it
        low = 1 - 0.45 * smooth(-1.2, 0.3, (y[ok] - line) / band)
        c = np.zeros((n, 12), "<f4")
        c[:, 0] = np.round(w * s, 1)
        c[:, 1], c[:, 5] = np.round(sx[ok] * 64) / 64, np.round(sz[ok] * 64) / 64
        c[:, 3], c[:, 7], c[:, 11] = np.round(x[ok] * 2) / 2, np.round(y[ok] * 4) / 4, np.round(z[ok] * 2) / 2
        c[:, 4] = np.round(28 * tall * low * s, 1)
        c[:, 8] = rng.integers(*kinds, n)
        c[:, 9] = np.round(rng.random(n) * 64) / 64
        c[:, 10] = 1
        out.append((off[ok], c))
    if biome in CLING:  # and on the grid's own steep hillsides, where plants.py plants nothing
        lo, hi, w, tall = CLING[biome]
        x, z = lib.scatter(rng, g.x0 + 8, g.z0 + 8, x1 - 8, z1 - 8, w * 0.58)
        slope = g.height(x, z, ndimage.gaussian_filter(g.steep(), 0.6))
        ok = (g.height(x, z, cover) > 0.4) & (road.near(x, z)["d"] > 62) & (lib.smoothstep(lo, hi, slope) > rng.random(len(x)))
        x, z = x[ok], z[ok]
        gz, gx = np.gradient(ndimage.gaussian_filter(g.h, 1.0), g.step)
        s, n = rng.uniform(0.75, 1.3, len(x)), len(x)
        c = np.zeros((n, 12), "<f4")
        c[:, 0], c[:, 4] = np.round(w * s, 1), np.round(tall * s, 1)
        c[:, 1], c[:, 5] = np.round(g.height(x, z, gx) * 64) / 64, np.round(g.height(x, z, gz) * 64) / 64
        c[:, 3], c[:, 7], c[:, 11] = np.round(x * 2) / 2, np.round(g.height(x, z) * 4) / 4, np.round(z * 2) / 2
        c[:, 8] = rng.integers(*kinds, n)
        c[:, 9] = np.round(rng.random(n) * 64) / 64
        c[:, 10] = 1
        out.insert(0, (np.zeros(n), c))
    if biome in HEDGES:
        out += hedges(biome, g, f, x0, z0, vis, rng)
    sea = sea_of(tid)
    if sea:
        out = [(a[c[:, 7] > sea["level"] + 3], c[c[:, 7] > sea["level"] + 3]) for a, c in out]
    off, c = np.concatenate([o[0] for o in out]), np.concatenate([o[1] for o in out])
    cx, cz = x0 + HALF, z0 + HALF
    way = np.floor((np.arctan2(c[:, 11] - cz, c[:, 3] - cx) / (2 * np.pi) + 1) * 8).astype(int) % 8
    order = np.lexsort((off, way))
    c, way = c[order], way[order]
    stands = np.zeros((8, 8), "<f4")
    for k in range(8):
        q = np.nonzero(way == k)[0]
        if len(q):
            p = c[q][:, [3, 7, 11]]
            stands[k] = [q[0], len(q), *(p.min(0) - (30, 10, 30)), *(p.max(0) + 30)]
    return c, stands


def build(tid, g=None, road=None):
    import look
    road = road or lib.Road(tid)
    g = g or lib.Ground.load(tid)
    biome = lib.read(lib.site(tid, "site.json")).get("biome", "alpine")
    f, x0, z0, out, inside, water, note = heights(tid, g, biome)
    # distance to the nearest place on the road
    c4 = np.meshgrid(x0 + np.arange(0, N + 1, 4) * CELL, z0 + np.arange(0, N + 1, 4) * CELL)
    dist = ndimage.zoom(road.near(c4[0], c4[1])["d"], (N + 1) / c4[0].shape[0], order=1)[: N + 1, : N + 1]
    vis = ndimage.zoom(seen(f, x0, z0, road), (N + 1) / (N // 4 + 1), order=1)[: N + 1, : N + 1]
    tol = np.maximum(dist, 300) * FINE * np.where(vis > 0.1, 1.0, 9.0)
    tol = np.where(out < 60, np.minimum(tol, 0.7), tol)
    # under the grid: down and away
    depth = ndimage.distance_transform_edt(inside) * CELL
    draw = np.where(inside, f - np.minimum(depth * 0.5, 60.0) - 0.5, f)
    tol = np.where(depth > 80, 1e6, tol)
    tri = rtin(draw.astype(np.float32), tol.astype(np.float32))
    drop = depth.ravel()[tri].min(1) > 60
    sea = sea_of(tid)
    if sea:  # the sea's bed out there nobody sees
        drop |= draw.ravel()[tri].max(1) < sea["level"] - 6
    tri = tri[~drop]
    # what the shader wants, from the heights themselves
    s2 = lib.Ground(x0, z0, f[::2, ::2], CELL * 2)
    up = lambda a: ndimage.zoom(a, (N + 1) / a.shape[0], order=1)[: N + 1, : N + 1]
    sky = up(look.sky_view(s2))
    fl = up(look.flow(s2, np.random.default_rng(1), 1.0, 70))
    a = f - ndimage.gaussian_filter(f, 3)
    b = f - ndimage.gaussian_filter(f, 14)
    cr = np.clip(0.5 + a * 0.018 + b * 0.0035, 0, 1)
    gz, gx = np.gradient(ndimage.gaussian_filter(f, 0.6), CELL)
    # groups: 12 directions, near and far
    cx, cz = x0 + HALF, z0 + HALF
    mid = tri.reshape(-1, 3)
    tx, tz = x0 + (mid % (N + 1)).mean(1) * CELL - cx, z0 + (mid // (N + 1)).mean(1) * CELL - cz
    grp = (np.floor((np.arctan2(tz, tx) / (2 * np.pi) + 1) * 12).astype(int) % 12) * 2 + (np.hypot(tx, tz) > 6500)
    order = np.lexsort((tri.min(1), grp))
    tri, grp = tri[order], grp[order]
    used, idx = np.unique(tri, return_inverse=True)
    idx = idx.reshape(-1, 3)
    k, i = used // (N + 1), used % (N + 1)
    pos = np.stack([x0 + i * CELL, np.round(draw.ravel()[used] * 8) / 8, z0 + k * CELL], -1).astype("<f4")
    q = lambda a, n: np.round(np.clip(a.ravel()[used], 0, 1) * n) * 255 / n + 0.5
    at = np.stack([q(0.5 + gx * 0.25, 255), q(0.5 + gz * 0.25, 255), q(sky, 32), q(fl, 32)], -1).astype("u1")
    more = np.stack([q(cr, 32), q(water.astype(np.float32), 1), np.zeros(len(used)), np.zeros(len(used))], -1).astype("u1")
    heads = []
    for q in range(24):
        w = np.nonzero(grp == q)[0]
        if len(w):
            p = pos[idx[w[0]:w[-1] + 1].ravel()]
            heads.append([w[0] * 3, len(w) * 3, *p.min(0), *p.max(0)])
    # (Godot's front faces go clockwise)
    v = pos[idx]
    n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])
    flip = n[:, 1] > 0
    idx[flip] = idx[flip][:, [0, 2, 1]]
    cards, stands = plant(tid, g, biome, road, f, x0, z0, vis, sky, fl, cr, water, np.random.default_rng(lib.seed(tid, "woods")))
    note += things(tid, biome, g, road, f, x0, z0, vis, out, sea, np.random.default_rng(lib.seed(tid, "things")))
    if sea:
        note += ", " + shore_map(tid, biome, sea, g, f, x0, z0)
    elif os.path.exists(lib.site(tid, "land_shore.bin")):
        os.remove(lib.site(tid, "land_shore.bin"))
    blob = pos.tobytes() + at.tobytes() + more.tobytes() + idx.astype("<i4").tobytes() + np.array(heads, "<f4").tobytes()
    blob += cards.tobytes() + stands.tobytes()
    pack = zlib.compress(blob, 9)
    with open(lib.site(tid, "land_far.bin"), "wb") as o:
        o.write(struct.pack("<IIII", len(pos), len(idx), len(heads), len(cards)) + pack)
    return "%d triangles, %d cards of woods, %d KB, %s" % (len(idx), len(cards), len(pack) // 1024, note)


if __name__ == "__main__":
    import sys
    import time
    for t in sys.argv[1:] or lib.WILD:
        s = time.time()
        print(t, build(t), "(%.1f s)" % (time.time() - s), flush=True)

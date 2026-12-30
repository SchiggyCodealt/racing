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
"""
import gzip
import os
import struct
import urllib.request
import zlib

import numpy as np
from PIL import Image
from scipy import ndimage

import lib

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
}
# world/wild/land_biomes.gd "growth": share of woods, tree line (share of the grid's height range), rock; kinds: spruces 0..7, round crowns 8..15
WOODS = {"alpine": (0.55, 0.5, 0.3, (0, 8)), "pass": (0.5, 0.45, 0.45, (0, 8)), "autumn": (0.85, 9.0, 0.1, (8, 16)), "arctic": (0.35, 0.9, 0.25, (0, 8)),
         "highland": (0.3, 0.45, 0.4, (0, 8)), "pinewood": (0.85, 9.0, 0.1, (0, 8)), "frozen": (0.6, 2.0, 0.2, (0, 8)), "jungle": (0.95, 9.0, 0.1, (8, 16))}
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


def heights(tid, g, biome):
    """the far heights on a square of N + 1 points of CELL m round the grid's middle; returns also its corner"""
    reg = REGIONS.get(biome, REGIONS["alpine"])
    rng = np.random.default_rng(lib.seed(tid, "far"))
    # the grid's middle, on whole cells
    x0 = np.round((g.x0 + (g.nx - 1) * g.step / 2 - HALF) / CELL) * CELL
    z0 = np.round((g.z0 + (g.nz - 1) * g.step / 2 - HALF) / CELL) * CELL
    dem = region(reg["at"], 32000, 40.0)
    turn, ox, oz, off, miss, sky = place(g, dem, 40.0, reg, rng)
    m = np.arange(N + 1) * CELL - HALF
    zz, xx = np.meshgrid(m, m, indexing="ij")
    c, s = np.cos(turn), np.sin(turn)
    half = (dem.shape[0] - 1) / 2
    big = region(reg["at"], 44000, 25.0)
    half = (big.shape[0] - 1) / 2
    raw = ndimage.map_coordinates(big, [half + (oz + s * xx + c * zz) / 25.0, half + (ox + c * xx - s * zz) / 25.0], order=3, mode="nearest")
    flat = ndimage.maximum_filter(raw, 5) - ndimage.minimum_filter(raw, 5) < 0.8  # lakes
    water = ndimage.binary_opening(flat, iterations=2)
    if biome in ("dunes", "desert", "canyon"):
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

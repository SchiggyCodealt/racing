"""look.py (v8.2): what the ground's shader wants to know about the land besides heights and cover -> land_look.bin.

nx, nz (uint32), then zlib-packed, one after the other (world/wild/land.gd makes textures of them):
  dist   float16   every grid point: m from the road's edge (< 0 on it), up to 250
  near   uint8 x2  every grid point: how loose the road beside it is (0 asphalt .. 1 dirt, sand, snow ...); where cars run
                   off the road: the outside of corners and what follows them
  shape  uint8 x3  every second grid point: how much of the sky it sees (1 in the open, less in gorges and under cliffs);
                   where water gathers (hollows, gullies, stream lines); 0.5 = even ground, more on ridges, less at the foot
                   of slopes
  tiles  float32x2 lowest and highest ground in every tile of 64 m (16 grid steps), rows along x
  line   float16   every 8th grid point ((nx + 7) / 8 a row): m, the snow line there (only for the biomes with one, else 1e4)
  far    float32   the snow line of the land beyond the grid
(v8.3) land_lots.bin, only for the places in LOTS: nx, nz (uint32), then zlib: uint8x2 every grid point: m into a lot (128 + 8 a metre, < 128
outside), 255 = paved, 128 = tilled earth (where plants.py left .land/<id>.crops.npy: true at the grid points under vines and
other crops), 0 = asphalt.
Then far.py: the land beyond the grid (land_far.bin), and rocks.py: rock faces on the steep parts (land_rocks.bin).
"""
import os
import struct
import zlib

import numpy as np
from scipy import ndimage

import lib
import nature


def sky_view(g):
    """share of the sky seen from the ground, from the horizon in 12 directions up to 300 m away (cosine-weighted)"""
    h = g.h
    k = 2
    s = ndimage.zoom(h, 1.0 / k, order=1) if k > 1 else h
    step = g.step * h.shape[0] / s.shape[0]
    out = np.zeros_like(s)
    for a in np.arange(12) * np.pi / 6:
        best = np.zeros_like(s)
        for r in (1, 2, 3, 5, 8, 13, 21, 36):
            dz, dx = r * np.sin(a), r * np.cos(a)
            t = ndimage.shift(s, (dz, dx), order=1, mode="nearest")
            best = np.maximum(best, (t - s) / (r * step))
        out += 1.0 / (1.0 + best * best)  # cos^2 of the horizon
    out /= 12
    return ndimage.zoom(out, (h.shape[0] / out.shape[0], h.shape[1] / out.shape[1]), order=1)[: g.nz, : g.nx]


def flow(g, rng, drops=1.2, steps=90):
    """rain runs downhill: how many drops came by (log, 0..1)"""
    h = ndimage.gaussian_filter(g.h, 0.8)
    gz, gx = np.gradient(h)
    n = int(g.nx * g.nz * drops)
    x, z = rng.random(n) * (g.nx - 1), rng.random(n) * (g.nz - 1)
    vx, vz = np.zeros(n), np.zeros(n)
    acc = np.zeros(g.nx * g.nz, np.float32)
    for _ in range(steps):
        i, k = x.astype(np.int32), z.astype(np.int32)
        q = k * g.nx + i
        acc += np.bincount(q, minlength=acc.size).astype(np.float32)
        sx, sz = -gx[k, i], -gz[k, i]
        l = np.hypot(sx, sz) + 1e-6
        vx, vz = vx * 0.5 + sx / l * 0.7, vz * 0.5 + sz / l * 0.7
        x, z = np.clip(x + vx, 0, g.nx - 1.01), np.clip(z + vz, 0, g.nz - 1.01)
    acc = ndimage.gaussian_filter(acc.reshape(g.nz, g.nx), 0.6) / (drops * steps)
    return np.clip(np.log2(1 + acc) / 3.2, 0, 1)


def crest(g):
    """height over the surroundings (10 and 40 m), 0.5 = level"""
    a = g.h - ndimage.gaussian_filter(g.h, 2.5)
    b = g.h - ndimage.gaussian_filter(g.h, 10)
    return np.clip(0.5 + a * 0.22 + b * 0.035, 0, 1)


def run_wide(road):
    """per sample and side: how often cars run off there (outside of a corner, most at its exit)"""
    n = road.count
    j0, j1 = (np.arange(n) - 6) % n, (np.arange(n) + 6) % n
    if not road.closed:
        j0, j1 = np.maximum(np.arange(n) - 6, 0), np.minimum(np.arange(n) + 6, n - 1)
    turn = (road.tx[j0] * road.tz[j1] - road.tz[j0] * road.tx[j1]) / (12 * road.seg_len)  # 1 / radius, signed
    left = np.sign(road.nx * road.tz - road.nz * road.tx).mean()
    out = []
    for side in (1.0, -1.0):
        k = np.clip(turn * side * left * 45.0, 0, 1)
        late = np.zeros(n)
        for m in range(26):  # what happens in the corner shows up to 50 m after it
            late = np.maximum(late, np.roll(k, m) * (1 - m / 26.0))
        out.append(ndimage.gaussian_filter1d(late, 3))
    return out


def tiles(g, n=16):
    w, d = -(-(g.nx - 1) // n), -(-(g.nz - 1) // n)
    h = np.pad(g.h, ((0, d * n + 1 - g.nz), (0, w * n + 1 - g.nx)), mode="edge")
    lo = ndimage.minimum_filter(h, n + 1, mode="nearest")[n // 2::n, n // 2::n][:d, :w]
    hi = ndimage.maximum_filter(h, n + 1, mode="nearest")[n // 2::n, n // 2::n][:d, :w]
    return np.stack([lo, hi], -1).astype("<f4")


def levels(a, n):
    """0..1 as bytes in n steps (packs better)"""
    return (np.round(np.clip(a, 0, 1) * n) * 255 / n + 0.5).astype("u1").tobytes()


def snow_line(road, g, d, tid="", biome=""):
    """The height from which snow lies: where the road turns white; the road's own snow and what is beside it hold to that even where
    it dips or climbs a little; away from the road the first snow begins higher up. -> (every 8th grid point, far away)"""
    white = (road.surface == "snow") | (road.surface == "ice")
    k = slice(None, None, 8)
    shape = d[k, k].shape
    import far
    if biome in far.SNOW and far.at_home(tid):   # (v8.4: real mountains, their snow so high above the sea)
        line = far.SNOW[biome] + far.over_sea(tid, g)
        return np.full(shape, line), line
    if white.all() or not white.any():
        return np.full(shape, 1e4), 1e4
    turn = np.nonzero(white != np.roll(white, 1))[0]
    base = float(np.median(road.py[turn]))
    want = np.where(white, np.minimum(road.py - 16 - base, 0), np.maximum(road.py + 9 - base, 0))
    want = ndimage.gaussian_filter1d(want, 8, mode="wrap" if road.closed else "nearest")
    off = lib.spread(g, road.px, road.pz, want, sigmas=(12, 24, 48, 96))
    lift = 38.0
    out = base + off * (1 - lib.smoothstep(60, 260, d)) + lift * lib.smoothstep(90, 420, d)
    return ndimage.gaussian_filter(out, 3)[k, k], base + lift


# the ground round the buildings of the walled tracks' places: spot: (half length, half depth as shares of its radius, 1 = paving 0 = asphalt)
LOTS = {
    "farmland": {"start": (0.95, 0.62, 0), "mark:clubhouse": (0.80, 0.55, 0)},
    "speedway": {"start": (1.0, 0.7, 0), "mark:grandstand": (1.0, 0.8, 1), "mark:tower": (0.9, 0.9, 0), "mark:infield": (0.85, 0.34, 0)},
    "vineyards": {"start": (0.7, 0.45, 0), "mark:winery": (0.7, 0.6, 1), "mark:castle": (0.5, 0.5, 1)},
    "quarry": {"start": (0.8, 0.5, 0)},
    "bay": {"start": (1.0, 0.8, 0), "mark:harbour": (1.0, 0.8, 1), "mark:church": (0.95, 0.9, 1), "mark:hotel": (0.95, 0.8, 1), "mark:stand": (1.0, 0.8, 0), "village": (0.75, 0.7, 1)},
    "cliffs": {"start": (0.8, 0.55, 0), "mark:lighthouse": (0.6, 0.6, 1), "mark:harbour": (0.9, 0.7, 1)},
    "beach": {"start": (1.0, 0.75, 0), "mark:funfair": (0.95, 0.9, 1), "mark:huts": (0.8, 0.35, 1), "mark:pier": (0.6, 0.6, 1)},
    "city": {"start": (1.0, 0.8, 0), "mark:station": (1.0, 0.9, 1), "mark:towers": (1.0, 0.9, 1)},
}


def lots(tid, g, road, biome):
    path = lib.site(tid, "land_lots.bin")
    if biome in nature.PLACES:
        return nature.look(tid, g, road, biome)
    if biome not in LOTS:
        if os.path.exists(path):
            os.remove(path)
        return ""
    x, z = g.mesh()
    m, pave = np.full(x.shape, -16.0), np.zeros(x.shape, np.uint8)
    tilled = lib.work(tid, "crops.npy")
    if os.path.exists(tilled):
        c = np.load(tilled)
        if c.shape == m.shape and c.any():
            c = c > 0.5
            m = np.clip((ndimage.distance_transform_edt(c) - ndimage.distance_transform_edt(~c)) * g.step - np.where(c, g.step / 2, -g.step / 2), -16, 15)
            pave[ndimage.binary_dilation(c, iterations=2)] = 128
    town = lib.work(tid, "paved.npy")
    if os.path.exists(town):                                # the ground between a town's houses (town.py): paving, asphalt, lawns (in a city: 128)
        c = np.load(town)
        if c.shape == m.shape and c.any():
            on = c > 0
            q = np.clip((ndimage.distance_transform_edt(on) - ndimage.distance_transform_edt(~on)) * g.step, -16, 15)
            near = ndimage.distance_transform_edt(c == 0, return_distances=False, return_indices=True)
            kind = np.array([255, 255, 0, 128], np.uint8)[c[near[0], near[1]]]
            pave = np.where(q > m, kind, pave).astype(np.uint8)
            m = np.maximum(m, q)
    for s in lib.read(lib.site(tid, "spots.json"), []):
        q = LOTS[biome].get(s["kind"])
        if q is None:
            continue
        ax, az = np.sin(s["yaw"]), np.cos(s["yaw"])  # towards the road
        u, v = x - s["x"], z - s["z"]
        l, w = s.get("long", (s["r"] * q[0], s["r"] * q[1]))  # (walled.py: half length along the road, half depth)
        a, b = np.abs(u * az - v * ax) - l, np.abs(u * ax + v * az) - w
        c = 3.0  # round corners
        d = -(np.hypot(np.maximum(a + c, 0), np.maximum(b + c, 0)) + np.minimum(np.maximum(a + c, b + c), 0) - c)
        if q[2]:
            pave[d > np.maximum(m, -8)] = 255
        else:
            pave[d > np.maximum(m, -8)] = 0
        m = np.maximum(m, d)
    blob = np.stack([np.round(np.clip(128 + 8 * m, 0, 255)).astype("u1"), pave], -1).tobytes()
    with open(path, "wb") as f:
        f.write(struct.pack("<II", g.nx, g.nz) + zlib.compress(blob, 9))
    return ", lots %d KB" % (os.path.getsize(path) // 1024)


def build(tid):
    road = lib.Road(tid)
    g = lib.Ground.load(tid)
    rng = np.random.default_rng(lib.seed(tid, "look"))
    x, z = g.mesh()
    q = road.near(x, z)
    d = np.clip(q["d"], -20, 250)
    d = np.where(d < 24, np.round(d * 16) / 16, np.where(d < 80, np.round(d * 2) / 2, np.round(d / 4) * 4))
    loose_s = ndimage.gaussian_filter1d((road.surface != "asphalt").astype(float), 5)
    wl, wr = run_wide(road)
    i = q["i"]
    out = 1 - lib.smoothstep(6, 26, q["d"])
    wide = np.where(q["side"] > 0, wl[i], wr[i]) * out
    loose = np.where(q["d"] < 60, loose_s[i], 0)
    shape = np.stack([a[::2, ::2] for a in (sky_view(g), ndimage.maximum_filter(flow(g, rng), 2), crest(g))], -1)
    blob = d.astype("<f2").tobytes() + levels(np.stack([loose, wide], -1), 16) + levels(shape, 48) + tiles(g).tobytes()
    biome = lib.read(lib.site(tid, "site.json")).get("biome", "alpine")
    line, far = snow_line(road, g, np.maximum(q["d"], 0), tid, biome)
    blob += (np.round(line * 4) / 4).astype("<f2").tobytes()
    blob += struct.pack("<f", far)
    pack = zlib.compress(blob, 9)
    with open(lib.site(tid, "land_look.bin"), "wb") as f:
        f.write(struct.pack("<II", g.nx, g.nz) + pack)
    more = lots(tid, g, road, biome)
    return "%d KB" % (len(pack) // 1024) + more


if __name__ == "__main__":
    import sys
    for t in sys.argv[1:] or lib.WILD:
        print(t, build(t))

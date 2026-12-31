"""The patchwork of fields (v8.3) -> assets/real/tex/tr_wild/fields.png, a tile of 1024 px that land.gdshaderinc and tools/land read alike.

  /opt/bpyenv/bin/python tools/real/wild_land/fields.py

One pixel is 1/1024 of the tile, whatever size a biome gives it (land_biomes.gd "fields"). Cut like real land: a big piece into two along
a lane, those again and again, every cut a little askew, then all of it bent.
  R  which field (random; the biome's crops share 0..255 among them)       G  how far to its edge: 8 a pixel, 255 = 32 px and more
  B  which way its rows run: 256 = 180 degrees, 0 along x                  A  its nearest edge: 255 a lane, 160 a hedge, 90 only a furrow
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import textures as t  # noqa: E402

N, K = 1024, 2


def main():
    rng = np.random.default_rng(31)
    n = N * K
    # bent: where every point of the tile lies in the uncut plan
    wx, wy = [ndimage.zoom(t.fractal(rng, 256, 2.6, 1, 9), K * 4, order=1, mode="grid-wrap", grid_mode=True) * 0.022 for _ in range(2)]
    yy, xx = np.meshgrid((np.arange(n) + 0.5) / n, (np.arange(n) + 0.5) / n, indexing="ij")
    p = np.stack([np.mod(xx + wx, 1), np.mod(yy + wy, 1)], -1).reshape(-1, 2).astype(np.float32)
    out = np.zeros((n * n, 4), np.float32)
    # a piece: its points, corners (a quadrilateral), depth, the kind of each side
    lane, hedge, furrow = 255.0, 160.0, 90.0
    jobs = [(np.arange(n * n), np.array([[0, 0], [1, 0], [1, 1], [0, 1]], float), 0, [lane] * 4)]
    count = 0
    while jobs:
        i, c, depth, kinds = jobs.pop()
        e = np.roll(c, -1, 0) - c
        l = np.hypot(e[:, 0], e[:, 1])
        area = 0.5 * abs(np.sum(c[:, 0] * np.roll(c[:, 1], -1) - np.roll(c[:, 0], -1) * c[:, 1]))
        if depth >= 4 and (area < 0.0042 or (area < 0.010 and rng.random() < 0.42)):
            q = p[i]
            dist = np.full(len(i), 9.0)
            kind = np.zeros(len(i))
            for k in range(4):
                nrm = np.array([-e[k, 1], e[k, 0]]) / l[k]
                d = np.abs((q - c[k]) @ nrm)
                kind = np.where(d < dist, kinds[k], kind)
                dist = np.minimum(dist, d)
            k = int(np.argmax(l))
            a = np.arctan2(e[k, 1], e[k, 0]) + (np.pi / 2 if rng.random() < 0.2 else 0)
            out[i] = np.stack([np.full(len(i), rng.integers(0, 256)), np.minimum(dist * N * 8, 255), np.full(len(i), np.mod(a / np.pi, 1) * 256 // 1), kind], -1)
            count += 1
            continue
        # across the longer way
        k = 0 if l[0] + l[2] > l[1] + l[3] else 1
        u, v = rng.uniform(0.36, 0.64), rng.uniform(-0.07, 0.07)
        a = c[k] + e[k] * np.clip(u + v, 0.25, 0.75)
        b = c[(k + 3) % 4] + (c[(k + 2) % 4] - c[(k + 3) % 4]) * np.clip(u - v, 0.25, 0.75)
        w = lane if depth in (1, 3) else hedge if rng.random() < 0.72 else furrow
        nrm = np.array([-(b - a)[1], (b - a)[0]])
        s = (p[i] - a) @ nrm
        first = (c[k] - a) @ nrm
        one = s * first > 0
        c0, c1, c2, c3 = c[k], c[(k + 1) % 4], c[(k + 2) % 4], c[(k + 3) % 4]
        k0, k1, k2, k3 = kinds[k], kinds[(k + 1) % 4], kinds[(k + 2) % 4], kinds[(k + 3) % 4]
        jobs.append((i[one], np.array([c0, a, b, c3]), depth + 1, [k0, w, k2, k3]))
        jobs.append((i[~one], np.array([a, c1, c2, b]), depth + 1, [k0, k1, k2, w]))
    im = out.reshape(n, n, 4)[::K, ::K].copy()
    im[..., 1] = out[:, 1].reshape(N, K, N, K).mean((1, 3))
    Image.fromarray(np.clip(im + 0.5, 0, 255).astype("u1"), "RGBA").save(t.OUT + "/fields.png", optimize=True)
    t.imp(t.OUT + "/fields.png", "plain", 1)
    q = t.OUT + "/fields.png.import"
    s = open(q).read().replace("mipmaps/generate=true", "mipmaps/generate=false")
    open(q, "w").write(s)
    print(count, "fields,", os.path.getsize(t.OUT + "/fields.png") // 1024, "KB")
    rgb = np.random.default_rng(1).integers(40, 230, (256, 3))[im[..., 0].astype(int)]
    rgb = np.where((im[..., 1:2] < 12), np.where(im[..., 3:4] > 200, [250, 240, 200], [20, 40, 10]), rgb)
    Image.fromarray(rgb.astype("u1")).resize((700, 700)).save("/tmp/ground/fields.png")


if __name__ == "__main__":
    main()

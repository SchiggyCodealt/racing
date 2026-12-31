"""rocks.py (v8.2): rock faces for the steep parts of the grid -> land_rocks.scn. A part of the step `look`.

A height grid of 4 m can only stretch a cliff. Where the ground is steeper than soil can lie, a second skin is made from a
solid field: the ground's surface pushed out by what the rock is made of (level beds of harder and softer stone with ledges and
upright joints, or crags broken along planes), cut out with marching cubes, so it has overhangs, ledges and edges. At the
border of the steep part the skin dives under the ground. tools/real/wild_land/bake_rocks.gd turns the raw triangles into chunks
with levels of detail; land_rocks.gdshader draws them in the ground's look.
"""
import os
import struct
import subprocess

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import measure

import lib

GODOT = os.environ.get("GODOT", "/opt/godot/Godot_v4.7.2-stable_linux.x86_64")
# fine: m from the road up to which the rock is cut in 2 m steps, 4 m beyond (90); steep: slopes (m per m) where the skin begins and is whole; beds: m a layer (0: crags); out: m it stands out at most
STYLES = {
    "alpine": dict(steep=(0.80, 1.05), beds=0.0, out=2.4), "pass": dict(steep=(0.78, 1.05), beds=0.0, out=2.6),
    "highland": dict(steep=(0.82, 1.1), beds=0.0, out=2.0), "arctic": dict(steep=(0.95, 1.25), beds=0.0, out=2.0),
    "frozen": dict(steep=(0.85, 1.15), beds=0.0, out=2.2), "autumn": dict(steep=(0.9, 1.2), beds=1.6, out=1.6),
    "pinewood": dict(steep=(0.95, 1.2), beds=0.0, out=1.6), "jungle": dict(steep=(1.75, 2.2), beds=0.0, out=2.4),
    "desert": dict(steep=(0.7, 0.95), beds=4.6, out=2.6), "canyon": dict(steep=(0.65, 0.95), beds=4.2, out=3.0),
    # (v8.3) blasted benches of a quarry: blocks, little standing out; sea cliffs: crags broken along beds; the others: few and small
    "farmland": dict(steep=(0.95, 1.2), beds=1.4, out=1.2), "vineyards": dict(steep=(0.9, 1.15), beds=1.6, out=1.6),
    "speedway": dict(steep=(1.0, 1.25), beds=0.0, out=1.2), "quarry": dict(steep=(0.75, 1.05), beds=3.4, out=1.5),
    "bay": dict(steep=(0.85, 1.1), beds=0.0, out=2.2), "cliffs": dict(steep=(0.80, 1.05), beds=2.6, out=3.0, fine=230),
    "beach": dict(steep=(0.9, 1.15), beds=2.0, out=1.5), "city": dict(steep=(1.1, 1.4), beds=0.0, out=1.0),
    "parkland": dict(steep=(1.1, 1.4), beds=1.4, out=1.0), "styria": dict(steep=(0.95, 1.25), beds=0.0, out=1.8), "sarthe": dict(steep=(1.1, 1.4), beds=1.4, out=1.0),
}
BLOCK = 96.0


def hash1(a, salt=0.0):
    return np.mod(np.sin(a * 127.1 + salt) * 43758.5453, 1.0)


class Pattern:
    """how far the rock stands out at points, about 0 .. 1"""

    def __init__(self, rng, style, g):
        self.rng, self.s = rng, style
        self.swing = lib.fbm(lib.Ground(0, 0, np.zeros((g.nz // 4 + 2, g.nx // 4 + 2)), g.step * 4), 160, 3, 0.5, int(rng.integers(1 << 30)))
        self.g = g

    def cells(self, p, size, salt):
        """nearest jittered point of a lattice (size per axis): its number and the offset from it"""
        q = p / np.asarray(size)
        lo, hi = np.floor(q.min(0)) - 1, np.floor(q.max(0)) + 2
        c = np.stack(np.meshgrid(*[np.arange(a, b) for a, b in zip(lo, hi)], indexing="ij"), -1).reshape(-1, 3)
        k = c[:, 0] * 73.0 + c[:, 1] * 179.0 + c[:, 2] * 283.0 + salt
        c = c + np.stack([hash1(k, 1.0), hash1(k, 2.0), hash1(k, 3.0)], -1) * 0.9
        _, i = cKDTree(c).query(q, workers=2)
        return k[i], q - c[i]

    def __call__(self, p):
        x, y, z = p.T
        sw = ndimage.map_coordinates(self.swing, [(z - self.g.z0) / (self.g.step * 4), (x - self.g.x0) / (self.g.step * 4)], order=1, mode="nearest")
        if self.s["beds"] > 0:
            L = self.s["beds"]
            u = y / L + sw * 0.9
            i = np.floor(u)
            f = u - i
            hard = hash1(i, 5.0) ** 0.8
            soft = hash1(np.floor(u * 3.3 + 0.4), 6.0)  # thin beds within
            # each bed: a sharp foot, a worn upper edge
            out = 0.25 + 0.75 * hard - 0.28 * f ** 3 + 0.16 * (soft - 0.5)
            k, o = self.cells(p, (6.5, L * 2.2, 6.5), 11.0)  # upright blocks between joints
            out = out + (hash1(k, 7.0) - 0.5) * 0.55
            k, o = self.cells(p, (2.6, L * 0.8, 2.6), 17.0)
            return np.clip(out + (hash1(k, 8.0) - 0.5) * 0.22, -0.1, 1.2)
        out = np.full(len(x), 0.45)
        for size, amp, salt in (((17.0, 26.0, 17.0), 0.55, 23.0), ((6.5, 9.0, 6.5), 0.38, 29.0), ((2.8, 3.6, 2.8), 0.16, 31.0)):
            k, o = self.cells(p, size, salt)
            lean = np.stack([hash1(k, 9.0) - 0.5, (hash1(k, 10.0) - 0.7) * 0.8, hash1(k, 12.0) - 0.5], -1)
            out = out + amp * ((hash1(k, 13.0) - 0.5) + 1.3 * (lean * o).sum(-1))
        return np.clip(out + 0.12 * sw, -0.3, 1.4)


def build(tid, g=None, road=None):
    road = road or lib.Road(tid)
    g = g or lib.Ground.load(tid)
    biome = lib.read(lib.site(tid, "site.json")).get("biome", "alpine")
    out_path = lib.site(tid, "land_rocks.scn")
    st = STYLES.get(biome)
    if st is None:
        if os.path.exists(out_path):
            os.remove(out_path)
        return "no rocks"
    h = g.h.astype(np.float64)
    gz, gx = np.gradient(ndimage.gaussian_filter(h, 0.7), g.step)
    core = lib.smoothstep(st["steep"][0], st["steep"][1], np.hypot(gx, gz))
    x, z = g.mesh()
    d = road.near(x, z)["d"]
    core *= lib.smoothstep(7, 13, d)
    # single steep cells are no cliff; and a skin needs room to come out of the ground
    lab, n = ndimage.label(core > 0.5, np.ones((3, 3)))
    size = np.bincount(lab.ravel())
    keep = size >= 14
    keep[0] = False
    core *= ndimage.binary_dilation(keep[lab], iterations=2)
    core = ndimage.gaussian_filter(core, 0.6)
    coef = ndimage.spline_filter(h, order=3)
    pat = Pattern(np.random.default_rng(lib.seed(tid, "rocks")), st, g)
    V, N, T, B = [], [], [], []
    nb = int(BLOCK / g.step)
    count = 0
    for bk in range(0, g.nz - 1, nb):
        for bi in range(0, g.nx - 1, nb):
            c = core[bk:bk + nb + 1, bi:bi + nb + 1]
            if c.max() < 0.4 or c.shape[0] < 3 or c.shape[1] < 3:
                continue
            near = d[bk:bk + nb + 1, bi:bi + nb + 1].min()
            v = 2.0 if near < st.get("fine", 90) else 4.0
            m0, m1 = int(round((c.shape[0] - 1) * g.step / v)), int(round((c.shape[1] - 1) * g.step / v))
            kk, ii = np.meshgrid(bk + np.arange(m0 + 1) * v / g.step, bi + np.arange(m1 + 1) * v / g.step, indexing="ij")
            H = ndimage.map_coordinates(coef, [kk, ii], order=3, mode="nearest", prefilter=False)
            Hl = ndimage.map_coordinates(h, [kk, ii], order=1, mode="nearest")
            C = ndimage.map_coordinates(core, [kk, ii], order=1, mode="nearest")
            sx = ndimage.map_coordinates(gx, [kk, ii], order=1, mode="nearest")
            sz = ndimage.map_coordinates(gz, [kk, ii], order=1, mode="nearest")
            ny = 1 / np.sqrt(1 + sx * sx + sz * sz)
            on = C > 0.02
            y0 = np.floor((H[on].min() - 6) / v) * v
            ys = np.arange(y0, H[on].max() + 6 + v, v)
            phi = (ys[None, None] - H[..., None]) * ny[..., None]
            band = (np.abs(phi) < 5.5) & on[..., None]
            a, b, e = np.nonzero(band)
            P = np.stack([g.x0 + ii[a, b] * g.step, ys[e], g.z0 + kk[a, b] * g.step], -1)
            push = pat(P) * st["out"]
            cc = C[a, b]
            phi[a, b, e] -= cc * (push + 0.25) - (1 - cc) * 1.8
            phi[~on] += 1.8
            if phi.min() >= 0 or phi.max() <= 0:
                continue
            vv, ff, nn, _ = measure.marching_cubes(phi, 0.0)
            a, b = vv[:, 0], vv[:, 1]
            top = ndimage.map_coordinates(Hl, [a, b], order=1)
            low = (ys[0] + vv[:, 2] * v - top) * ndimage.map_coordinates(ny, [a, b], order=1)
            ff = ff[(low[ff] > -0.35).any(1)]
            if not len(ff):
                continue
            used, idx = np.unique(ff, return_inverse=True)
            vv, nn = vv[used], nn[used]
            pos = np.stack([g.x0 + (bi * g.step + vv[:, 1] * v), ys[0] + vv[:, 2] * v, g.z0 + (bk * g.step + vv[:, 0] * v)], -1)
            nrm = np.stack([nn[:, 1], nn[:, 2], nn[:, 0]], -1)
            tri = idx.reshape(-1, 3)
            # outwards: the normal points to where the field grows (out of the rock)
            f = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
            if (f * nrm[tri].mean(1)).sum(1).mean() > 0:  # Godot's front faces go clockwise
                tri = tri[:, [0, 2, 1]]
            s = 1.0 if (nrm[:, 1] * 1).mean() > 0 else -1.0
            V.append(pos)
            N.append(nrm * s)
            T.append(tri)
            B.append((bi // (nb * 3), bk // (nb * 3)))
            count += len(tri)
    if not V:
        if os.path.exists(out_path):
            os.remove(out_path)
        return "no rocks"
    raw = lib.work(tid, "rocks.bin")
    groups = {}
    for q, key in enumerate(B):
        groups.setdefault(key, []).append(q)
    with open(raw, "wb") as f:
        f.write(struct.pack("<I", len(groups)))
        for key, qs in sorted(groups.items()):
            off = np.cumsum([0] + [len(V[q]) for q in qs])
            v = np.concatenate([V[q] for q in qs]).astype("<f4")
            n = np.concatenate([N[q] for q in qs]).astype("<f4")
            t = np.concatenate([T[q] + off[j] for j, q in enumerate(qs)]).astype("<i4")
            f.write(struct.pack("<II", len(v), len(t)) + v.tobytes() + n.tobytes() + t.tobytes())
    r = subprocess.run([GODOT, "--headless", "--path", lib.ROOT, "--script", "res://tools/real/wild_land/bake_rocks.gd", "--", "in=" + raw, "out=" + out_path],
                   check=True, stdout=subprocess.PIPE)
    return "%d triangles raw, %s in %d chunks, %d KB" % (count, r.stdout.decode().split("kept ")[-1].split()[0], len(groups), os.path.getsize(out_path) // 1024)


if __name__ == "__main__":
    import sys
    import time
    for t in sys.argv[1:] or lib.WILD:
        s = time.time()
        print(t, build(t), "(%.1f s)" % (time.time() - s), flush=True)

"""lib.py (v8.2): what the land tools share: the road as built (dump.gd), the ground grid, noise, files.

Frame: x east, z south, y up (m), as in the game. A grid is rows of z, columns of x: a[k, i] is at (x0 + i step, z0 + k step).
"""
import hashlib
import json
import os

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WILD = ["hairpin-valley", "ramp-rally", "mountain-pass", "canyon-run", "forest-rally", "northern-lights",
        "summit-rush", "pine-ridge", "dune-sea", "frozen-lake", "monsoon-trail"]
WALLED = ["rookie-oval", "banked-speedway", "technical-trial", "grand-marathon", "coastal-gp", "night-highway", "lighthouse-bay", "seaside-stunts"]
REAL = ["silverstone", "spielberg", "le-mans"]   # (v8.4) the real circuits: real.py
STAND_IN = {"farmland": "highland", "vineyards": "autumn", "speedway": "highland", "quarry": "canyon", "bay": "highland", "cliffs": "highland", "beach": "pinewood", "city": "pinewood"}
CLEAR = 10.0   # nothing solid nearer to the road's edge (m; sim/land.gd)
LIMIT = 60.0   # how far out a car may drive (m; TrackBuilder.RUNOFF)
STEP = 4.0


def site(tid, name=""):
    d = os.path.join(ROOT, "data", "sites", tid)
    os.makedirs(d, exist_ok=True)
    return os.path.join(d, name)


def work(tid, name):
    return os.path.join(ROOT, ".land", "%s.%s" % (tid, name))


def read(path, default=None):
    if not os.path.exists(path) and default is not None:
        return default
    with open(path) as f:
        return json.load(f)


def write(path, data):
    with open(path, "w") as f:
        json.dump(data, f, separators=(",", ":"))


def seed(tid, salt=""):
    return int(hashlib.md5((tid + salt).encode()).hexdigest()[:8], 16)


class Road:
    """The built road: px, py, pz, tx, tz, nx, nz (left normal), hw, bank, side_y, surface, fenced ... per sample."""

    def __init__(self, tid):
        d = read(os.path.join(ROOT, ".land", tid + ".json"))
        self.raw = d
        for k, v in d.items():
            setattr(self, k, np.array(v, dtype=float) if k in ("px", "py", "pz", "tx", "tz", "nx", "nz", "hw", "bank", "side_y") else v)
        self.surface = np.array(d["surface"])
        self.fenced = np.array(d["fenced"] or [3] * d["count"])
        # points every quarter of a sample, so distances are good to a few centimetres
        n = self.count
        j = np.roll(np.arange(n), -1) if self.closed else np.minimum(np.arange(n) + 1, n - 1)
        fr = np.arange(4) / 4.0
        self._i = np.repeat(np.arange(n), 4)
        self._f = np.tile(fr, n)
        jj = np.repeat(j, 4)
        x = self.px[self._i] * (1 - self._f) + self.px[jj] * self._f
        z = self.pz[self._i] * (1 - self._f) + self.pz[jj] * self._f
        self._j = jj
        self.tree = cKDTree(np.stack([x, z], 1))
        self._x, self._z = x, z

    def s(self, i):
        """metres from the start line of sample i"""
        return (np.asarray(i) - self.start_line) * self.seg_len

    def at(self, a, *idx):
        i, f, j = idx
        return a[i] * (1 - f) + a[j] * f

    def near(self, x, z, k=1):
        """For points: dict(d = m beyond the road's edge (< 0 on it), i, f = sample and fraction, side +1 left / -1, lat)."""
        p = np.stack([np.ravel(x), np.ravel(z)], 1)
        r, q = self.tree.query(p, workers=2 if len(p) > 20000 else 1)  # (threads cost more than they save on a few points)
        i, f, j = self._i[q], self._f[q], self._j[q]
        nx, nz = self.at(self.nx, i, f, j), self.at(self.nz, i, f, j)
        lat = (p[:, 0] - self._x[q]) * nx + (p[:, 1] - self._z[q]) * nz
        hw = self.at(self.hw, i, f, j)
        side = np.where(lat >= 0, 1.0, -1.0)
        shape = np.shape(x)
        out = dict(d=r - hw, i=i, f=f, j=j, side=side, lat=np.where(np.abs(lat) < r, lat, r * side))
        return {k2: np.reshape(v, shape) for k2, v in out.items()}

    def point(self, i, lat):
        """(x, z) at sample i, lat m left of the middle"""
        return self.px[i] + self.nx[i] * lat, self.pz[i] + self.nz[i] * lat


class Ground:
    """The heights (m) of a grid; the same bilinear reading as sim/land.gd."""

    def __init__(self, x0, z0, h, step=STEP):
        self.x0, self.z0, self.step, self.h = float(x0), float(z0), float(step), np.asarray(h, dtype=np.float32)
        self.nz, self.nx = self.h.shape

    @staticmethod
    def around(road, margin=700.0, step=STEP):
        x0 = np.floor((road.px.min() - margin) / step) * step
        z0 = np.floor((road.pz.min() - margin) / step) * step
        nx = int(np.ceil((road.px.max() + margin - x0) / step)) + 1
        nz = int(np.ceil((road.pz.max() + margin - z0) / step)) + 1
        return Ground(x0, z0, np.zeros((nz, nx)), step)

    @staticmethod
    def load(tid):
        g = read(site(tid, "ground.json"))
        h = np.fromfile(site(tid, "ground.bin"), dtype=np.float32).reshape(int(g["nz"]), int(g["nx"]))
        return Ground(g["x0"], g["z0"], h, g["step"])

    def save(self, tid, **more):
        self.h.astype("<f4").tofile(site(tid, "ground.bin"))
        write(site(tid, "ground.json"), dict(x0=self.x0, z0=self.z0, step=self.step, nx=self.nx, nz=self.nz,
                                             sig=hashlib.md5(self.h.astype("<f4").tobytes()).hexdigest()[:8], **more))

    def mesh(self):
        """x, z of every grid point"""
        return np.meshgrid(self.x0 + np.arange(self.nx) * self.step, self.z0 + np.arange(self.nz) * self.step)

    def index(self, x, z):
        return np.clip((np.asarray(z) - self.z0) / self.step, 0, self.nz - 1.001), np.clip((np.asarray(x) - self.x0) / self.step, 0, self.nx - 1.001)

    def height(self, x, z, a=None):
        """bilinear; a: another array on the same grid (a cover mask)"""
        return ndimage.map_coordinates(self.h if a is None else a, self.index(x, z), order=1, mode="nearest")

    def steep(self):
        """slope of the ground, m per m"""
        gz, gx = np.gradient(self.h, self.step)
        return np.hypot(gx, gz)


def fbm(g, wave, octaves=5, gain=0.5, sd=0):
    """smooth noise on the grid of g, about -1 .. 1; wave = the longest wavelength (m)"""
    rng = np.random.default_rng(sd)
    x, z = np.arange(g.nx) * g.step, np.arange(g.nz) * g.step
    out = np.zeros((g.nz, g.nx), dtype=np.float32)
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        if wave < 2.2 * g.step:
            break
        n = (int(z[-1] / wave) + 5, int(x[-1] / wave) + 5)
        lat = rng.standard_normal(n).astype(np.float32)
        ox, oz = rng.random(2)
        zz, xx = np.meshgrid(z / wave + 1 + oz, x / wave + 1 + ox, indexing="ij")
        out += amp * ndimage.map_coordinates(lat, [zz, xx], order=3, mode="nearest")
        total += amp * amp
        amp *= gain
        wave *= 0.5
    return out / np.sqrt(total) * 0.75


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, dtype=float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def spread(g, x, z, v, sigmas=(8, 16, 32, 64, 128, 256, 512)):
    """A smooth field through scattered values v at (x, z): close by the near ones, far away an average of all."""
    k = np.clip(np.rint((np.asarray(z) - g.z0) / g.step).astype(int), 0, g.nz - 1)
    i = np.clip(np.rint((np.asarray(x) - g.x0) / g.step).astype(int), 0, g.nx - 1)
    w = np.zeros((g.nz, g.nx))
    s = np.zeros((g.nz, g.nx))
    np.add.at(w, (k, i), 1.0)
    np.add.at(s, (k, i), v)
    out = np.full((g.nz, g.nx), float(np.mean(v)))
    for sg in sorted(sigmas, reverse=True):
        ww = ndimage.gaussian_filter(w, sg / g.step, mode="constant")
        ss = ndimage.gaussian_filter(s, sg / g.step, mode="constant")
        t = np.clip(ww / (ww.max() * 0.05), 0, 1)
        out = out * (1 - t) + np.where(ww > 1e-12, ss / np.maximum(ww, 1e-12), 0) * t
    return out


def scatter(rng, x0, z0, x1, z1, spacing):
    """points on a jittered grid, about `spacing` m apart"""
    nx, nz = int((x1 - x0) / spacing) + 1, int((z1 - z0) / spacing) + 1
    a, b = np.meshgrid(np.arange(nx), np.arange(nz))
    x = x0 + (a + 0.5 * (b % 2) + 0.5 + rng.uniform(-0.42, 0.42, a.shape)) * spacing
    z = z0 + (b + 0.5 + rng.uniform(-0.42, 0.42, a.shape)) * spacing
    return x.ravel(), z.ravel()

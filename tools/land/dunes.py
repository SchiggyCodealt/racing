"""dunes.py (v8.2): a sea of sand as the wind makes it, for terrain.py (the ground cars drive on) and far.py (on to the horizon).

Three generations of dunes, one on the back of the other. Each is a field of waves running with the wind whose direction and length vary a little:
noise filtered to a narrow band round one wave (complex, so that it has a phase). Where the phase begins anew there is a crest, so crests wind, fork
and end as real ones do, and where the waves cancel out the sand lies flat. A dune rises gently on the windward side up to its edge; behind the edge
the sand slides: a cone of the angle of repose (dilate()) fills the lee side.

The field is the same wherever it is asked for (it repeats after 12.8 km), so the grid and the land beyond it fit together.
"""
import numpy as np
from scipy import ndimage

REPOSE = 0.60  # m per m: as steep as dry sand lies
SPAN, N = 12800.0, 1024
# length of the waves (m), height (m), how much their direction (radians) and length (share) vary, turned from the wind (radians), bows of the crests (share)
KINDS = ((290.0, 40.0, 0.24, 0.15, 0.0, 0.13), (92.0, 6.0, 0.30, 0.18, 0.20, 0.11), (33.0, 1.1, 0.26, 0.18, -0.12, 0.10))


def dilate(h, step, slope=REPOSE, reach=80.0):
    """The least heap of sand over h that is nowhere steeper than `slope`: its lee sides."""
    k = 1
    while k * 2 * step < reach:
        k *= 2
    a = np.arange(16) * np.pi / 8
    while k >= 1:
        out = h
        for c, s in sorted({(int(round(np.cos(v) * k)), int(round(np.sin(v) * k))) for v in a}):
            down = np.hypot(c, s) * step * slope
            z0, z1, x0, x1 = max(0, s), min(0, s), max(0, c), min(0, c)
            nz, nx = h.shape
            if abs(s) >= nz or abs(c) >= nx:
                continue
            if out is h:
                out = h.copy()
            np.maximum(out[z0:nz + z1, x0:nx + x1], h[z0 - s:nz + z1 - s, x0 - c:nx + x1 - c] - down, out=out[z0:nz + z1, x0:nx + x1])
        h = out
        k //= 2
    return h


class Dunes:
    def __init__(self, wind, sd):
        """wind: where it blows to (radians from east towards south)"""
        rng = np.random.default_rng(sd + 200)
        f = np.fft.fftfreq(N, SPAN / N)
        kz, kx = np.meshgrid(f, f, indexing="ij")
        k = np.hypot(kx, kz) + 1e-12
        self.waves = []
        for wave, tall, spread, band, turn, bow in KINDS:
            off = np.angle(np.exp(1j * (np.arctan2(kz, kx) - wind - turn)))
            g = np.exp(-0.5 * (off / spread) ** 2 - 0.5 * (np.log(k * wave) / band) ** 2) * (np.abs(off) < 1.4)
            w = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N)) + 1j * rng.standard_normal((N, N))) * g)
            w /= np.abs(w).mean()
            # bows: the crests' middles run ahead, their horns stay behind (or the other way round)
            b = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-0.5 * (np.log(k * wave * 1.9) / 0.35) ** 2)).real
            self.waves.append((w, np.clip(b / b.std(), -1.8, 1.8) * bow, tall))
        m = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-0.5 * (k * 900.0) ** 2)).real
        self.size = m / m.std()

    def _read(self, a, x, z, order=1):
        c = SPAN / N
        return ndimage.map_coordinates(a, [np.mod(z / c, N), np.mod(x / c, N)], order=order, mode="grid-wrap")

    def field(self, x, z, step, size, kinds=3):
        """Heights (m) at the points x, z (a grid, step m apart); size: 0 .. 1 for every point, how big the dunes are there."""
        h = np.zeros(x.shape)
        much = self._read(self.size, x, z, 3)
        share = (np.clip(0.82 + 0.20 * much, 0.45, 1.2), np.clip(0.55 - 0.30 * self._read(self.size, z * 2.3, x * 2.3, 3), 0.12, 1.0),
                 np.clip(0.4 + 0.45 * self._read(self.size, x * 4.7, z * 4.7, 3), 0.0, 1.0))
        for n, (w, bow, tall) in enumerate(self.waves[:kinds]):
            u = self._read(w.real, x, z, 3) + 1j * self._read(w.imag, x, z, 3)
            t = np.mod(np.angle(u) / (2 * np.pi) + self._read(bow, x, z, 3), 1.0)
            r = np.abs(u)
            a = (1 - np.exp(-1.5 * r ** 1.5)) * share[n]
            s = np.clip((t - 0.06) / 0.94, 0, 1)
            s = s ** 1.3 * (1.32 - 0.32 * s * s)
            if n == 0:
                h = dilate(tall * a * s * size, step)
                lee = ndimage.gaussian_filter((h - tall * a * s * size > 0.4).astype(float), 3.0 / step)
            else:
                h = h + tall * a * s * np.minimum(size * 1.3, 1) * (1 - lee)
        return dilate(h, step, reach=24.0)

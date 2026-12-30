"""road_look.py (v8.2): the racing line of a road, for the look of it -> data/sites/<id>/road_line.json (world/wild/road_look.gd):
where the ruts run, where the cars brake (darker, shinier, washboard) and where they pull away. Per sample:
  lat    m left of the middle: the smoothest way along the road (least curvature) inside its edges
  brake  0..1 how hard the cars brake here;  power 0..1 how hard they accelerate out of a corner
The grip is that of the surface, so the braking zones before a corner on ice are long.
And where the road climbs into snow: site.json "snow", the height (m) of the snow line of the land, so that it lies white where the road does.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.sparse import csr_matrix, diags, identity, vstack
from scipy.sparse.linalg import splu

import lib

GRIP = dict(asphalt=13.0, dirt=10.0, gravel=10.0, sand=8.5, snow=7.0, ice=4.5, mud=8.0)  # m/s2 sideways


def build(tid):
    r = lib.Road(tid)
    n, closed = r.count, r.closed
    mode = "wrap" if closed else "nearest"
    k = np.arange(n)

    def shift(a, d):
        return a[(k + d) % n] if closed else a[np.clip(k + d, 0, n - 1)]

    def mat(d):
        return csr_matrix((np.ones(n), (k, (k + d) % n if closed else np.clip(k + d, 0, n - 1))), (n, n))
    lim = np.maximum(r.hw - 1.7, 0.6)
    d2 = mat(-1) - 2 * identity(n) + mat(1)
    m = vstack([d2 @ diags(r.nx), d2 @ diags(r.nz), 0.03 * (mat(1) - identity(n)), 0.0008 * identity(n)]).tocsr()
    b = -np.concatenate([d2 @ r.px, d2 @ r.pz, np.zeros(2 * n)])
    # least squares within bounds, by splitting (ADMM): solve freely, clip, pull the two together
    rho = 3e-4
    solve = splu((m.T @ m + rho * identity(n)).tocsc()).solve
    rhs, clipped, u = m.T @ b, np.zeros(n), np.zeros(n)
    for _ in range(1500):
        free = solve(rhs + rho * (clipped - u))
        clipped = np.clip(free + u, -lim, lim)
        u += free - clipped
    lat = gaussian_filter1d(clipped, 1.5, mode=mode)
    x, z = r.px + r.nx * lat, r.pz + r.nz * lat
    d1x, d1z = (shift(x, 1) - shift(x, -1)) / 2, (shift(z, 1) - shift(z, -1)) / 2
    d2x, d2z = shift(x, 1) - 2 * x + shift(x, -1), shift(z, 1) - 2 * z + shift(z, -1)
    ds = np.maximum(np.hypot(d1x, d1z), 0.3)
    curve = gaussian_filter1d(np.abs(d1x * d2z - d1z * d2x) / ds ** 3, 1.5, mode=mode)
    g = np.array([GRIP.get(s, 10.0) for s in r.surface])
    v = np.minimum(np.sqrt(g / np.maximum(curve, 1e-5)), 62.0)
    if not closed:
        v[max(r.finish_idx, 0):] = np.minimum(v[max(r.finish_idx, 0):], 40.0)
    for _ in range(2 if closed else 1):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            v[j] = min(v[j], np.sqrt(v[i] ** 2 + 2 * ds[i] * min(g[i] * 0.8, 9.0 * (1.02 - v[i] / 70))))
        for i in range(n - 1 if closed else n - 2, -1, -1):
            v[i] = min(v[i], np.sqrt(v[(i + 1) % n] ** 2 + 2 * ds[i] * g[i] * 0.95))
    acc = (shift(v, 1) ** 2 - shift(v, -1) ** 2) / (4 * ds) / g
    brake = np.clip(gaussian_filter1d(np.clip(-acc * 1.3, 0, 1), 4, mode=mode), 0, 1)
    power = np.clip(gaussian_filter1d(np.clip((acc - 0.35) * 2.2, 0, 1) * (v < 48), 5, mode=mode), 0, 1)
    out = {q: np.round(a, 2).tolist() for q, a in (("lat", lat), ("brake", brake), ("power", power))}
    lib.write(lib.site(tid, "road_line.json"), dict(n=n, **out))
    snowy = r.surface == "snow"
    if r.theme in ("alpine", "pass", "highland") and snowy.any():
        info = lib.read(lib.site(tid, "site.json"))
        info["snow"] = round(float(np.percentile(r.py[snowy], 10)) - 12.0, 1)
        lib.write(lib.site(tid, "site.json"), info)
    return "line %.1f..%.1f m, braking %d m, %.0f..%.0f km/h" % (lat.min(), lat.max(), (brake > 0.4).sum() * r.seg_len, v.min() * 3.6, v.max() * 3.6)

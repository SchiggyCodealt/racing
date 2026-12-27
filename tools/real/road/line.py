"""The racing line of a track for the road's rubber (only for looks; the AI has its own): python3 tools/real/road/line.py <track.json>
Reads a track dumped by dump_track.gd, writes data/sites/<site>/road_line.json, per sample (about 2 m):
  lat    where the line runs, m left of the middle: the smoothest way round (least curvature) inside the road
  speed  m/s on it, from the grip in the corners and what engine and brakes can do
  brake  0..1 how hard the cars brake here (the dark streaks), power 0..1 how hard they accelerate out of a corner"""
import sys, json
import numpy as np
from scipy.sparse import diags, csr_matrix, vstack, identity
from scipy.optimize import lsq_linear
t = json.load(open(sys.argv[1])); n = t['n']; h = t['seg']
A = {k: np.array(t[k]) for k in ('x', 'z', 'nx', 'nz', 'hw')}
lim = A['hw'] - 1.25                       # the car's middle stays this far from the wall
def roll(M, k): return csr_matrix(np.roll(np.eye(n), k, axis=1)) if False else csr_matrix((np.ones(n), (np.arange(n), (np.arange(n) + k) % n)), (n, n))
D2 = roll(None, -1) - 2 * identity(n) + roll(None, 1)
D1 = roll(None, 1) - identity(n)
M = vstack([D2 @ diags(A['nx']), D2 @ diags(A['nz']), 0.02 * D1 @ diags(np.ones(n)), 0.0004 * identity(n)]).tocsr()
b = -np.concatenate([D2 @ A['x'], D2 @ A['z'], np.zeros(n), np.zeros(n)])
r = lsq_linear(M, b, (-lim, lim), tol=1e-10, max_iter=300, lsmr_tol='auto')
lat = r.x
for _ in range(3): lat = (np.roll(lat, 1) + lat * 2 + np.roll(lat, -1)) / 4
px = A['x'] + A['nx'] * lat; pz = A['z'] + A['nz'] * lat
d1x = (np.roll(px, -1) - np.roll(px, 1)) / 2; d1z = (np.roll(pz, -1) - np.roll(pz, 1)) / 2
d2x = np.roll(px, -1) - 2 * px + np.roll(px, 1); d2z = np.roll(pz, -1) - 2 * pz + np.roll(pz, 1)
ds = np.hypot(d1x, d1z); k = np.abs(d1x * d2z - d1z * d2x) / ds ** 3
k = (np.roll(k, 1) + k * 2 + np.roll(k, -1)) / 4
v = np.minimum(np.sqrt(24.0 / np.maximum(k, 1e-5)), 80.0)
for _ in range(2):
    for i in list(range(n)) * 1: v[(i + 1) % n] = min(v[(i + 1) % n], np.sqrt(v[i] ** 2 + 2 * ds[i] * max(1.0, 13.0 * (1 - v[i] / 88))))
    for i in range(n - 1, -1, -1): v[i] = min(v[i], np.sqrt(v[(i + 1) % n] ** 2 + 2 * ds[i] * 26.0))
acc = (np.roll(v, -1) ** 2 - np.roll(v, 1) ** 2) / (4 * ds)
def sm(a, m):
    w = np.hanning(2 * m + 3)[1:-1]; w /= w.sum()
    return np.convolve(np.concatenate([a[-m:], a, a[:m]]), w, 'valid')
brake = np.clip(sm(np.clip(-acc / 22.0, 0, 1), 6), 0, 1); power = np.clip(sm(np.clip((acc - 5.0) / 6.0, 0, 1), 6), 0, 1)
out = f"data/sites/{t['site']}/road_line.json"
json.dump({'note': 'made by tools/real/road/line.py: see its header', 'track': t['id'], 'n': n, 'lat': [round(float(q), 2) for q in lat], 'speed': [round(float(q), 1) for q in v],
           'brake': [round(float(q), 2) for q in brake], 'power': [round(float(q), 2) for q in power]}, open(out, 'w'), separators=(',', ':'))
print(out, 'lat', lat.min().round(2), lat.max().round(2), 'lap', round(float((ds / v).sum()), 1), 's; braking', int((brake > .4).sum() * h), 'm')
if len(sys.argv) > 2:
    import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt
    f, a = plt.subplots(3, 1, figsize=(16, 9)); s = np.arange(n) * h
    a[0].plot(s, lat); a[0].plot(s, A['hw'], 'k', lw=.5); a[0].plot(s, -A['hw'], 'k', lw=.5); a[1].plot(s, v * 3.6); a[2].plot(s, brake, 'r'); a[2].plot(s, power, 'g'); f.savefig(sys.argv[2])

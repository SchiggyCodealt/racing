"""things.py (v8.0): what moves about the harbour: birds, a television helicopter, a skipper for the boats under way.
  /opt/bpyenv/bin/python tools/real/life/things.py /tmp/life_out      (then pack.gd, as for the people)
Small meshes with colours at the vertices (linear; alpha: 1 = glossy); -z is forward."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

OUT = (sys.argv[1] if len(sys.argv) > 1 else '/tmp/life_out') + '/things/'
os.makedirs(OUT, exist_ok=True)


class Mesh:
    def __init__(s):
        s.v, s.n, s.c, s.i = [], [], [], []
        s.k = 0

    def add(s, v, q, col, gloss=0.0, two=False):
        """Quads (or triangles) with smooth normals; col: one colour or one a vertex."""
        v = np.asarray(v, float)
        t = []
        for f in q:
            f = list(dict.fromkeys(f))
            t += [[f[0], f[j], f[j + 1]] for j in range(1, len(f) - 1)]
        t = np.array(t)
        n = np.zeros_like(v)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        for j in range(3):
            np.add.at(n, t[:, j], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        c = np.broadcast_to(np.asarray(col, float), (len(v), 3))
        s.v.append(v)
        s.n.append(n)
        s.c.append(np.concatenate([c, np.full((len(v), 1), gloss)], 1))
        s.i.append(t[:, [0, 2, 1]] + s.k)
        s.k += len(v)

    def loft(s, rings, col, gloss=0.0, close=True, caps=True):
        """Rings (k points each) in order; turned so that the outside is outside."""
        k = len(rings[0])
        v = np.concatenate(rings)
        q = [[r * k + i, r * k + (i + 1) % k, (r + 1) * k + (i + 1) % k, (r + 1) * k + i] for r in range(len(rings) - 1) for i in range(k if close else k - 1)]
        if caps and close:
            q += [list(range(k))[::-1], [(len(rings) - 1) * k + i for i in range(k)]]
        m = len(rings) // 2 * k
        a = q[(len(rings) // 2) * (k if close else k - 1)] if len(rings) > 2 else q[0]
        nn = np.cross(v[a[1]] - v[a[0]], v[a[2]] - v[a[0]])
        if nn @ (v[a].mean(0) - v.mean(0)) < 0 and close:
            q = [f[::-1] for f in q]
        s.add(v, q, col, gloss)

    def save(s, name):
        V, N, C, I = [np.concatenate(x) for x in (s.v, s.n, s.c, s.i)]
        with open(OUT + name + '.bin', 'wb') as f:
            f.write(np.array([len(V), I.size], np.int32).tobytes())
            f.write(V.astype(np.float32).tobytes())
            f.write(N.astype(np.float32).tobytes())
            f.write((np.clip(C, 0, 1) * 255).astype(np.uint8).tobytes())
            f.write(I.astype(np.int32).tobytes())
        print(name, len(I), 'triangles', V.min(0).round(2), V.max(0).round(2))


def ring(z, y, w, h, k=12, power=1.0, x=0.0):
    t = np.arange(k) / k * 2 * np.pi
    c, s = np.cos(t), np.sin(t)
    p = lambda a: np.sign(a) * np.abs(a) ** power
    return np.stack([x + p(c) * w, y + p(s) * h, np.full(k, z)], 1)


def bird(sit):
    """A gull, wings 1.3 m. Standing: the wings folded, legs."""
    m = Mesh()
    W, G, K, Y = (.86, .86, .84), (.36, .39, .43), (.03, .03, .03), (.75, .42, .05)
    up = 0.13 if sit else 0.0
    tilt = 0.25 if sit else 0.0
    st = [(-0.27, 0.075, 0.004), (-0.245, 0.075, 0.032), (-0.20, 0.07, 0.036), (-0.14, 0.03, 0.05), (-0.03, 0.0, 0.075), (0.08, 0.0, 0.066), (0.18, 0.012, 0.03), (0.20, 0.014, 0.012)]
    m.loft([ring(z, y + up - z * tilt * 0.6, r, r * 0.95, 7) for z, y, r in st], W)
    m.loft([ring(z, y + up - z * tilt * 0.6, r, r, 4) for z, y, r in ((-0.255, 0.07, 0.013), (-0.31, 0.062, 0.004))], Y)
    ty = 0.012 + up - 0.18 * tilt * 0.6
    m.add([(-0.03, ty, 0.16), (0.03, ty, 0.16), (0.075, ty - 0.02, 0.31), (-0.075, ty - 0.02, 0.31)], [[0, 1, 2, 3]], W)
    for s in (-1, 1):
        if sit:
            m.add([(s * 0.05, 0.07 + up, -0.10), (s * 0.085, 0.02 + up, -0.02), (s * 0.05, 0.02 + up - 0.02, 0.18), (s * 0.015, 0.03 + up - 0.05, 0.36), (s * 0.02, 0.075 + up - 0.04, 0.12)], [[0, 1, 2, 4], [4, 2, 3]], [G, G, G, K, G])
            m.add([(s * 0.03, 0.09, 0.0), (s * 0.038, 0.09, 0.0), (s * 0.038, 0.0, 0.01), (s * 0.03, 0.0, 0.01)], [[0, 1, 2, 3]], Y)
        else:
            x = [0.05, 0.27, 0.46, 0.66]
            a = [(-0.10, 0.11), (-0.17, 0.05), (-0.13, 0.06), (0.02, 0.05)]
            v = []
            for xx, (f, b) in zip(x, a):
                v += [(s * xx, 0.045, f), (s * xx, 0.045, b)]
            m.add(v, [[0, 2, 3, 1], [2, 4, 5, 3], [4, 6, 7, 5]], [G, G, G, W, G, G, K, K])
    m.save('bird_sit' if sit else 'bird_fly')


def helicopter():
    m = Mesh()
    WH, NV, GL, GR, DK = (.80, .81, .80), (.02, .06, .20), (.015, .02, .028), (.30, .31, .32), (.03, .03, .035)
    # z, middle y, half width, half height
    st = [(-2.55, 1.02, .05, .05), (-2.42, 1.04, .33, .28), (-2.1, 1.12, .58, .52), (-1.6, 1.24, .74, .72), (-0.9, 1.35, .82, .86), (0.0, 1.38, .84, .90), (0.9, 1.40, .80, .86), (1.6, 1.52, .60, .66), (2.2, 1.66, .34, .40), (2.7, 1.72, .22, .25)]
    R = [ring(z, y, w, h, 16, 0.86) for z, y, w, h in st]
    m.loft(R, WH, 0.7)
    # a dark band low down, glass all round the cabin
    def patch(z0, z1, a0, a1, col, gl, grow=1.012, nz=5, na=5):
        zz = np.linspace(z0, z1, nz)
        S = np.array(st)
        rows = []
        for z in zz:
            y, w, h = [np.interp(z, S[:, 0], S[:, c]) for c in (1, 2, 3)]
            t = np.radians(np.linspace(a0, a1, na))
            p = lambda a: np.sign(a) * np.abs(a) ** 0.86
            rows.append(np.stack([p(np.cos(t)) * (w * grow + .008), y + p(np.sin(t)) * (h * grow + .008), np.full(na, z)], 1))
        v = np.concatenate(rows)
        q = [[r * na + i, r * na + i + 1, (r + 1) * na + i + 1, (r + 1) * na + i] for r in range(nz - 1) for i in range(na - 1)]
        a = q[len(q) // 2]
        if np.cross(v[a[1]] - v[a[0]], v[a[2]] - v[a[0]]) @ (v[a].mean(0) - np.array([0, 1.35, v[a].mean(0)[2]])) < 0:
            q = [f[::-1] for f in q]
        m.add(v, q, col, gl)
    patch(-2.40, -1.18, 12, 168, GL, 1.0, nz=6, na=9)
    for a, b in ((14, 50), (130, 166)):
        patch(-1.08, -0.22, a, b, GL, 1.0)
        patch(-0.10, 0.80, a, b, GL, 1.0)
    for a, b in ((-24, -4), (184, 204)):
        patch(-2.0, 2.2, a, b, NV, 0.7, 1.008, 8, 3)
    # engine housing and mast, tail boom, fins
    m.loft([ring(z, y, w, h, 10, .8) for z, y, w, h in ((-0.7, 2.2, .1, .05), (-0.45, 2.34, .36, .22), (0.6, 2.40, .42, .28), (1.5, 2.28, .30, .24), (2.1, 2.05, .12, .1))], WH, 0.5)
    m.loft([np.stack([np.cos(np.arange(6) / 6 * 6.283) * .06, np.full(6, y), np.sin(np.arange(6) / 6 * 6.283) * .06], 1) for y in (2.5, 2.98)], GR)
    m.loft([ring(z, y, r, r, 8) for z, y, r in ((2.5, 1.74, .22), (4.2, 1.86, .16), (6.1, 1.98, .10))], WH, 0.6)
    m.loft([ring(z, y, r, r, 8) for z, y, r in ((5.0, 1.92, .137), (5.35, 1.945, .127))], NV, 0.6, caps=False)
    for side in (-0.02, 0.02):
        pass
    f = np.array([(0, 1.9, 5.6), (0, 3.0, 6.25), (0, 3.0, 6.65), (0, 1.95, 6.35), (0, 1.35, 6.45), (0, 1.35, 6.2)])
    for s in (1, -1):
        m.add(f + [s * .025, 0, 0], [[0, 1, 2, 3], [0, 3, 4, 5]][::1] if s < 0 else [[3, 2, 1, 0], [5, 4, 3, 0]], NV, 0.6)
    for s in (1, -1):
        v = [(0, 1.93, 5.1), (s * 1.0, 1.95, 5.15), (s * 1.0, 1.95, 5.5), (0, 1.93, 5.6)]
        m.add(v, [[0, 1, 2, 3]], WH, .5)
        m.add(v, [[3, 2, 1, 0]], WH, .5)
    # skids
    for s in (1, -1):
        tube(m, [(s * .95, .12, -2.0), (s * .95, .03, -1.7), (s * .95, .03, 1.3)], .04, GR)
        for z in (-1.0, .7):
            tube(m, [(s * .3, .62, z), (s * .75, .40, z), (s * .95, .03, z)], .035, GR)
    # the camera ball under the nose
    t = [ring(-2.05 + r * np.cos(a) * -1, .42, max(r * np.sin(a), .004), max(r * np.sin(a), .004), 8) for r in (.21,) for a in np.linspace(0.02, 3.12, 6)]
    m.loft(t, DK, 1.0)
    tube(m, [(0, .75, -2.0), (0, .55, -2.05)], .06, GR)
    m.save('heli')
    r = Mesh()
    for a in range(3):
        c, s = np.cos(a * 2.0944), np.sin(a * 2.0944)
        p = lambda x, z, y=0.0: (x * c - z * s, y, x * s + z * c)
        v = [p(.15, -.13), p(5.3, -.12, .16), p(5.3, .12, .14), p(.15, .13)]
        r.add(v, [[0, 1, 2, 3]], DK)
        r.add(v, [[3, 2, 1, 0]], DK)
    r.save('rotor')


def tube(m, pts, r, col, k=6):
    P = np.array(pts, float)
    rings = []
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        a = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .8 else [1.0, 0, 0])
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        t = np.arange(k) / k * 2 * np.pi
        rings.append(p + (np.cos(t)[:, None] * a + np.sin(t)[:, None] * b) * r)
    m.loft(rings, col)


def skipper():
    from looks import LOOKS, PARTS, dress
    from body import skin, skin_n
    import clips, bake
    m = Mesh()
    b, parts = dress(LOOKS[2])
    M = clips.clip(b, 'stand_rail')[3]
    col = dict(skin=(.50, .27, .17), face=(.50, .27, .17), top=(.80, .80, .78), bottom=(.03, .05, .11), hat=(.8, .8, .78), hair=(.05, .03, .02), shoes=(.7, .7, .7))
    for name in PARTS:
        p = bake.join(parts, name)
        if p is None or name not in col:
            continue
        v, t = bake.decimate(skin(M, p['v'], p['W']), p['q'], bake.MID[name])
        m.add(v, t.tolist(), col[name])
        # (outside out)
        c = m.v[-1].mean(0)
        if ((m.v[-1] - c) * m.n[-1]).sum() < 0:
            m.n[-1] *= -1
            m.i[-1] = m.i[-1][:, ::-1]
    m.save('skipper')


if __name__ == '__main__':
    bird(False)
    bird(True)
    helicopter()
    sys.argv = sys.argv[:2]
    skipper()

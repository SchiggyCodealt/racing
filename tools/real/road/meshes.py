"""Mesh building for the trackside kit (kit.py): plain numpy, written as .glb for Godot, which makes the LODs on import.
Frame of a piece: x along the track, y up, z away from the track (0 = the road's edge), metres.
UVs lie in the trim sheet tr_trackside (textures.py STRIPS): every face takes a strip, u runs along it, 4 m a tile.
Vertex colour: rgb tints the strip, a = 0: the instance's own colour tints it too (kit.gdshader)."""
import json, struct
import numpy as np
STRIPS = {'galv': (0, 256), 'paint': (256, 512), 'concrete': (512, 1024), 'rubber': (1024, 1280), 'belt': (1280, 1408), 'plastic': (1408, 1664), 'wood': (1664, 1792), 'fabric': (1792, 1920), 'plate': (1920, 2048)}
def lin(h):
    c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.; return tuple(c)
WHITE = (1, 1, 1)
class M:
    def __init__(s): s.p, s.n, s.t, s.c, s.f = [], [], [], [], []; s.k = 0; s.rnd = np.random.default_rng(3)
    def add(s, p, n, uv, col, f, a=1.):
        p = np.asarray(p, float); m = len(p); col = np.asarray(col, float); col = np.tile(col, (m, 1)) if col.ndim == 1 else col
        s.p.append(p); s.n.append(np.asarray(n, float)); s.t.append(np.asarray(uv, float)); s.c.append(np.c_[col[:, :3], np.full(m, a)]); s.f.append(np.asarray(f, int) + s.k); s.k += m
    def uvs(s, strip, u, v, off=None):
        """u in metres along, v in metres down from the strip's top (kept inside it)"""
        y0, y1 = STRIPS[strip]; h = (y1 - y0) / 512; m = 6 / 512; o = s.rnd.random() * 4 if off is None else off
        v = np.asarray(v, float); r = v.max() - v.min()
        if r > h - 2 * m: v = (v - v.min()) / r * (h - 2 * m)
        else: v = v - v.min() + (s.rnd.random() if off is None else .5) * (h - 2 * m - r)
        return np.c_[(np.asarray(u, float) + o) / 4, y0 / 2048 + (m + v) / 4]
    def quad(s, a, b, c, d, strip, col=WHITE, al=1., off=None, n=None):
        """a b c d counter-clockwise seen from the front; the strip runs along a-b"""
        q = np.array([a, b, c, d], float); nn = np.cross(q[1] - q[0], q[3] - q[0]); l = np.linalg.norm(nn); nn = nn / (l or 1)
        w = np.linalg.norm(q[1] - q[0]); h = np.linalg.norm(q[3] - q[0]); s.add(q, np.tile(nn if n is None else n, (4, 1)), s.uvs(strip, [0, w, w, 0], [h, h, 0, 0], off), col, [[0, 1, 2], [0, 2, 3]], al)
    def box(s, c, sz, strip, col=WHITE, al=1., bev=0., faces='xXyYzZ', R=None, off=None):
        """centre, size; bev: chamfered edges on the y-turning sides; faces: which to make (small = the negative one)"""
        x, y, z = np.array(sz) / 2.; T = np.eye(3) if R is None else np.asarray(R); c = np.asarray(c, float); P = lambda *v: T @ np.array(v, float) + c
        F = {'Z': [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)], 'z': [(x, -y, -z), (-x, -y, -z), (-x, y, -z), (x, y, -z)], 'X': [(x, -y, z), (x, -y, -z), (x, y, -z), (x, y, z)],
             'x': [(-x, -y, -z), (-x, -y, z), (-x, y, z), (-x, y, -z)], 'Y': [(-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z)], 'y': [(-x, -y, -z), (x, -y, -z), (x, -y, z), (-x, -y, z)]}
        for k in faces:
            q = [np.array(v) for v in F[k]]
            # (the strip runs along the longer side)
            if np.linalg.norm(q[1] - q[0]) < np.linalg.norm(q[2] - q[1]): q = q[1:] + q[:1]
            s.quad(*[P(*v) for v in q], strip, col, al, off)
    def tube(s, a, b, r, strip='galv', col=WHITE, seg=6, al=1., caps=False, r2=None):
        a, b = np.array(a, float), np.array(b, float); d = b - a; L = np.linalg.norm(d); d /= L; u = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
        th = np.linspace(0, 2 * np.pi, seg + 1); N = np.cos(th)[:, None] * u + np.sin(th)[:, None] * v; r2 = r if r2 is None else r2
        s.add(np.r_[a + N * r, b + N * r2], np.r_[N, N], s.uvs(strip, np.r_[np.zeros(seg + 1), np.full(seg + 1, L)], np.tile(th / (2 * np.pi) * min(.2, 6.3 * r), 2)), col, [t for i in range(seg) for t in ([i, i + 1, i + seg + 2], [i, i + seg + 2, i + seg + 1])], al)
        if caps:
            for p, q, k in ((a, r, -1), (b, r2, 1)):
                P = p + N[:-1] * q; s.add(P, np.tile(d * k, (seg, 1)), s.uvs(strip, P @ u, P @ v), col, [[0, i, i + 1] if k > 0 else [0, i + 1, i] for i in range(1, seg - 1)], al)
    def sweep(s, prof, x0, x1, strip, col=WHITE, al=1., smooth=True, nseg=1, off=None, flip=False, cap=False):
        """a profile of (z, y) points, extruded along x; the outside is on the left of the profile's way (seen from +x ... flip)"""
        q = np.asarray(prof, float); d = np.diff(q, axis=0); L = np.r_[0, np.cumsum(np.linalg.norm(d, axis=1))]; fn = np.c_[-d[:, 1], d[:, 0]] / np.linalg.norm(d, axis=1)[:, None] * (-1 if flip else 1)
        X = np.linspace(x0, x1, nseg + 1); m = len(X)
        if smooth:
            n = np.zeros_like(q); n[:-1] += fn; n[1:] += fn; n /= np.linalg.norm(n, axis=1)[:, None]; Q, N, V = q, n, L; seg = [(i, i + 1) for i in range(len(q) - 1)]
        else: Q = np.repeat(q, 2, 0)[1:-1]; N = np.repeat(fn, 2, 0); V = np.repeat(L, 2)[1:-1]; seg = [(2 * i, 2 * i + 1) for i in range(len(q) - 1)]
        P = np.array([(x, y, z) for z, y in Q for x in X]); NN = np.array([(0, ny, nz) for nz, ny in N for _ in X]); U = s.uvs(strip, np.tile(X - x0, len(Q)), np.repeat(V, m), off); f = []
        for a, b in seg:
            for j in range(m - 1):
                A, B, C, D = a * m + j, a * m + j + 1, b * m + j + 1, b * m + j; f += [[A, B, C], [A, C, D]]
        f = np.array(f); g = np.cross(P[f[0, 1]] - P[f[0, 0]], P[f[0, 2]] - P[f[0, 0]])
        if g @ NN[f[0, 0]] < 0: f = f[:, ::-1]
        if np.asarray(col).ndim == 2: col = np.repeat(np.asarray(col) if smooth else np.repeat(col, 2, 0)[1:-1], m, 0)
        s.add(P, NN, U, col, f, al)
        if cap:
            for x, k in ((x0, -1), (x1, 1)): s.fan(np.array([(x, y, z) for z, y in q]), (k, 0, 0), strip, col if np.asarray(col).ndim == 1 else WHITE, al)
    def fan(s, P, n, strip, col=WHITE, al=1.):
        P = np.asarray(P, float); n = np.asarray(n, float); u = np.cross((0, 1, 0) if abs(n[1]) < .9 else (0, 0, 1), n); u /= np.linalg.norm(u); v = np.cross(n, u); f = np.array([[0, i, i + 1] for i in range(1, len(P) - 1)])
        a = sum(np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]) @ n for t in f)
        s.add(P, np.tile(n, (len(P), 1)), s.uvs(strip, P @ u - (P @ u).min(), -(P @ v)), col, f if a > 0 else f[:, ::-1], al)
    def lathe(s, prof, c, axis='y', strip='paint', col=WHITE, seg=12, al=1., arc=(0, 2 * np.pi)):
        """(radius, height) points turned around an axis through c"""
        q = np.asarray(prof, float); d = np.diff(q, axis=0); L = np.r_[0, np.cumsum(np.linalg.norm(d, axis=1))]; fn = np.c_[d[:, 1], -d[:, 0]] / np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
        n = np.zeros_like(q); n[:-1] += fn; n[1:] += fn; n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]; th = np.linspace(*arc, seg + 1); P, N, U, f = [], [], [], []
        for i, (r, h) in enumerate(q):
            for a in th: P.append((r * np.sin(a), h, r * np.cos(a))); N.append((n[i, 0] * np.sin(a), n[i, 1], n[i, 0] * np.cos(a))); U.append((a * max(q[:, 0].max(), .05), L[i]))
        m = seg + 1
        for i in range(len(q) - 1):
            for j in range(seg): A, B, C, D = i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j; f += [[A, B, C], [A, C, D]]
        P, N, U = map(np.array, (P, N, U)); R = {'y': np.eye(3), 'x': np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]]).T @ np.eye(3), 'z': np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]]).T}[axis]
        if axis == 'x': R = np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]], float)
        if axis == 'z': R = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]], float)
        s.add(P @ R.T + np.asarray(c, float), N @ R.T, s.uvs(strip, U[:, 0], U[:, 1]), col, np.array(f), al)
    def move(s, d): s.p = [q + np.asarray(d, float) for q in s.p]; return s
    def turn(s, a):
        R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); s.p = [q @ R.T for q in s.p]; s.n = [q @ R.T for q in s.n]; return s
    def join(s, o, d=(0, 0, 0)):
        for p, n, t, c, f0, f in zip(o.p, o.n, o.t, o.c, np.cumsum([0] + [len(q) for q in o.p[:-1]]) if o.p else [], o.f): s.p.append(p + np.asarray(d, float)); s.n.append(n); s.t.append(t); s.c.append(c); s.f.append(f - f0 + s.k); s.k += len(p)
        return s
    def tris(s): return sum(len(f) for f in s.f)

def glb(path, pieces):
    """pieces: {name: {material: M}} -> one .glb with a node and a mesh each"""
    B = bytearray(); views, acc, meshes, nodes, mats = [], [], [], [], []
    def put(a, ctype, typ, target, mm=False, norm=False):
        while len(B) % 4: B.append(0)
        b = a.tobytes(); views.append({'buffer': 0, 'byteOffset': len(B), 'byteLength': len(b), 'target': target}); B.extend(b); e = {'bufferView': len(views) - 1, 'componentType': ctype, 'count': len(a) if typ != 'SCALAR' else a.size, 'type': typ}
        if norm: e['normalized'] = True
        if mm: e['min'] = a.min(0).tolist(); e['max'] = a.max(0).tolist()
        acc.append(e); return len(acc) - 1
    for name, parts in pieces.items():
        prim = []
        for mat, m in parts.items():
            if mat not in mats: mats.append(mat)
            p, n, t, c, f = (np.concatenate(q) for q in (m.p, m.n, m.t, m.c, m.f))
            # (the same corner twice: once is enough)
            key = np.round(np.c_[p, n, t, c], 5); _, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); f = inv.reshape(-1)[f]; p, n, t, c = p[i], n[i], t[i], c[i]
            g = np.linalg.norm(np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), axis=1); f = f[g > 1e-9]
            n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]; rgb = np.where(c[:, :3] <= .04045, c[:, :3] / 12.92, ((c[:, :3] + .055) / 1.055) ** 2.4)
            at = {'POSITION': put(p.astype('<f4'), 5126, 'VEC3', 34962, True), 'NORMAL': put(n.astype('<f4'), 5126, 'VEC3', 34962), 'TEXCOORD_0': put(t.astype('<f4'), 5126, 'VEC2', 34962), 'COLOR_0': put(np.c_[rgb, c[:, 3]].astype('<f4'), 5126, 'VEC4', 34962)}
            prim.append({'attributes': at, 'indices': put(f.reshape(-1).astype('<u4'), 5125, 'SCALAR', 34963), 'material': mats.index(mat)})
        meshes.append({'name': name, 'primitives': prim}); nodes.append({'name': name, 'mesh': len(meshes) - 1})
        print(f'{name:18s}', {k: m.tris() for k, m in parts.items()})
    while len(B) % 4: B.append(0)
    j = json.dumps({'asset': {'version': '2.0', 'generator': 'track-rush kit'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'materials': [{'name': m, 'doubleSided': True} for m in mats],
        'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(B)}]}, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 12 + 8 + len(j) + 8 + len(B)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(B), b'BIN\0') + bytes(B)); print(path, (len(B) + len(j)) // 1024, 'KB')

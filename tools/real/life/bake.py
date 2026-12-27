"""bake.py (v8.0): everything the game needs of the people: meshes in two levels, moving skeletons, the pictures for far away.
  /opt/bpyenv/bin/python tools/real/life/bake.py /tmp/life_out [meshes] [bones] [far] [paint]     (no word: all)
  godot --headless --path . --script res://tools/real/life/pack.gd -- /tmp/life_out
"""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scipy.spatial import cKDTree
from body import BONES, B
from looks import LOOKS, PARTS, P, dress
import clips, view

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/life_out'
WHAT = sys.argv[2:] or ['meshes', 'bones', 'far', 'paint']
REPO = os.path.abspath(os.path.dirname(os.path.abspath(__file__)) + '/../../..')
RES = REPO + '/assets/real/models/life/'
os.makedirs(OUT, exist_ok=True)
# triangles a part gets, near and middle
NEAR = {'skin': 200, 'top': 200, 'bottom': 165, 'hair': 72, 'hat': 74, 'shoes': 44, 'face': 150, 'prop': 50, 'strap': 44, 'phone': 12}
MID = {'skin': 36, 'top': 38, 'bottom': 32, 'hair': 18, 'hat': 22, 'shoes': 8, 'face': 18, 'prop': 12, 'strap': 16, 'phone': 0}
FAR_POSES = [('sit', 0, 1.1, -0.47), ('sit_cheer', 2, 1.34, -0.47), ('stand', 0, 1.34, -0.03), ('stand_cheer', 2, 1.56, -0.03)]  # clip, frame, width, foot
CW, CH, DIRS, ACROSS = 64, 96, 8, 32


def decimate(v, q, target):
    import bpy
    t = [list(dict.fromkeys(f)) for f in q.tolist()]
    t = [f for f in t if len(f) > 2]
    m = bpy.data.meshes.new('m')
    m.from_pydata(v.tolist(), [], t)
    m.update()
    n = sum(len(f) - 2 for f in t)
    o = bpy.data.objects.new('o', m)
    bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new('d', 'DECIMATE')
    d.ratio = min(1.0, target / n)
    d.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg).to_mesh()
    V = np.array([x.co[:] for x in e.vertices])
    T = np.array([p.vertices[:] for p in e.polygons if len(p.vertices) == 3] + [[p.vertices[0], p.vertices[1], p.vertices[2]] for p in e.polygons if len(p.vertices) == 4] + [[p.vertices[0], p.vertices[2], p.vertices[3]] for p in e.polygons if len(p.vertices) == 4])
    bpy.data.objects.remove(o)
    bpy.data.meshes.remove(m)
    return V, T


def join(parts, name):
    ps = [p for p in parts if p['part'] == name]
    if not ps:
        return None
    k = np.cumsum([0] + [len(p['v']) for p in ps])
    return dict(part=name, v=np.concatenate([p['v'] for p in ps]), n=np.concatenate([p['n'] for p in ps]), W=np.concatenate([p['W'] for p in ps]),
                q=np.concatenate([p['q'] + k[i] for i, p in enumerate(ps)]))


def occlusion(parts):
    import bpy  # (brings mathutils)
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    v, f, k = [], [], 0
    for p in parts:
        if p['part'] == 'phone':
            continue
        v += p['v'].tolist()
        f += [[a + k for a in dict.fromkeys(q)] for q in p['q'].tolist()]
        k = len(v)
    f = [q for q in f if len(q) > 2]
    t = BVHTree.FromPolygons(v, f)
    rng = np.random.default_rng(4)
    D = rng.normal(size=(40, 3))
    D /= np.linalg.norm(D, axis=1, keepdims=True)

    def ao(p, n):
        r = np.zeros(len(p))
        for i in range(len(p)):
            d = D * np.where(D @ n[i] < 0, -1, 1)[:, None]
            d = d + n[i] * 0.15
            o = Vector(p[i] + n[i] * 0.012)
            s = w = 0.0
            for e in d:
                c = max(e @ n[i], 0) / np.linalg.norm(e)
                h = t.ray_cast(o, Vector(e), 0.55)[3]
                w += c
                s += c * (1.0 if h is None else min(1.0, h / 0.55) ** 1.5)
            r[i] = s / w
        return r
    return ao


def face_uv(b, v):
    e = (b.J['eyeL'] + b.J['eyeR']) / 2
    k = (e[1] - b.J['mouth'][1]) / 0.040
    u = 0.5 + v[:, 0] / (0.20 * k)
    w = 0.4 - (v[:, 1] - e[1]) / (0.20 * k)
    front = -(v[:, 2] - b.J['head'][2]) / k
    u = np.where(front < 0.045, np.where(u < 0.5, 0.01, 0.99), u)
    return np.clip(np.stack([u, w], 1), 0.01, 0.99)


def meshes(D):
    info = []
    for (b, parts), L in zip(D, LOOKS):
        ao = occlusion(parts)
        tris = []
        for lod, want in enumerate((NEAR, MID)):
            V, N, U, C, W4, I = [], [], [], [], [], []
            k = 0
            for name in PARTS:
                p = join(parts, name)
                if p is None or want[name] == 0:
                    continue
                w = want[name]
                if name == 'skin' and L['bottom'] == 'trousers':
                    w *= 0.62 if lod == 0 else 0.6
                if name in ('hat',) and L.get('hat') in ('cap', 'backcap') and lod == 0:
                    w *= 0.8
                v, t = decimate(p['v'], p['q'], w)
                kd = cKDTree(p['v'])
                d, i = kd.query(v, 3)
                g = 1 / (d + 1e-4)
                g /= g.sum(1, keepdims=True)
                n = np.einsum('ij,ijk->ik', g, p['n'][i])
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
                sw = np.einsum('ij,ijk->ik', g, p['W'][i])
                o = np.argsort(-sw, axis=1)[:, :2]
                a = sw[np.arange(len(v)), o[:, 0]]
                c = sw[np.arange(len(v)), o[:, 1]]
                # Godot's front faces are clockwise
                fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
                flip = np.einsum('ij,ij->i', fn, n[t].sum(1)) > 0
                t = np.where(flip[:, None], t[:, [0, 2, 1]], t)
                V.append(v)
                N.append(n)
                U.append(face_uv(b, v) if name == 'face' else np.zeros((len(v), 2)))
                C.append(np.stack([ao(v, n), np.full(len(v), 1.0 if L['sex'] == 'female' else 0.5 if L.get('child') else 0.0), np.full(len(v), v[:, 1].mean()), np.ones(len(v))], 1))
                W4.append(np.stack([o[:, 0], o[:, 1], np.round(a / (a + c) * 255), np.full(len(v), P[name])], 1))
                I.append(t + k)
                k += len(v)
            V, N, U, C, W4, I = [np.concatenate(x) for x in (V, N, U, C, W4, I)]
            tris.append(len(I))
            with open('%s/%s_%d.bin' % (OUT, L['id'], lod), 'wb') as f:
                f.write(np.array([len(V), len(I) * 3], np.int32).tobytes())
                for x in (V, N, U):
                    f.write(x.astype(np.float32).tobytes())
                f.write((np.clip(C, 0, 1) * 255).astype(np.uint8).tobytes())
                f.write(W4.astype(np.uint8).tobytes())
                f.write(I.astype(np.int32).tobytes())
        info.append(tris)
        print(L['id'], tris, flush=True)
    return info


def bones(D):
    """A picture of matrices: 3 texels a bone (rows of a 3 x 4 matrix), then the neck's rest place, the right hand's grip and its
    direction; a row for each look, clip and frame."""
    rows = []
    for b, parts in D:
        for c in clips.NAMES:
            M = clips.clip(b, c)
            for f in range(clips.FRAMES):
                r = M[f].reshape(-1, 4)
                x = [np.append(b.J['neck'], 0), np.append(b.hand, 0), np.append(b.grip, 0)]
                rows.append(np.concatenate([r, x]))
    a = np.array(rows, np.float16)
    a.tofile(OUT + '/bones.bin')
    print('bones', a.shape)
    return [a.shape[1], a.shape[0]]


def far(D):
    from PIL import Image
    from concurrent.futures import ProcessPoolExecutor
    jobs = [(i, p) for p in range(len(FAR_POSES)) for i in range(len(D))]
    down = -(-len(jobs) * DIRS // ACROSS)
    A = np.zeros((down * CH, ACROSS * CW, 4))
    Q = np.zeros((down * CH, ACROSS * CW, 4))
    with ProcessPoolExecutor(3) as ex:
        for n, r in enumerate(ex.map(_far, jobs)):
            for d in range(DIRS):
                y, x = divmod(n * DIRS + d, ACROSS)
                A[y * CH:(y + 1) * CH, x * CW:(x + 1) * CW] = r[0][d]
                Q[y * CH:(y + 1) * CH, x * CW:(x + 1) * CW] = r[1][d]
    for a, n in ((A, 'far_parts'), (Q, 'far_shape')):
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(RES + n + '.png')
        _imp(RES + n + '.png', True)
    print('far', A.shape)


def _far(job):
    """One look in one pose from all sides."""
    look, pose = job
    b, parts = dress(LOOKS[look])
    clip, fr, wide, foot = FAR_POSES[pose]
    M = clips.clip(b, clip)[fr]
    X, N, K, R = view.points(parts, M, 170000)
    high = wide * CH / CW
    S = 3
    out = []
    # hidden places: how much of the sky a point sees, from the depth of the picture all round (rough: height above the seat and a
    # splat from above)
    top, _ = view.splat(X, N, 0, 90, 90, -0.7, 0.7, -0.7, 0.7, pitch=89)
    dark = np.clip(0.55 + 0.6 * (X[:, 1] - foot) / 1.0, 0.5, 1.0) * np.clip(0.72 + 0.35 * N[:, 1], 0.55, 1.0)
    for d in range(DIRS):
        im, nv = view.splat(X, N, d * 360 / DIRS, CW * S, CH * S, -wide / 2, wide / 2, foot, foot + high, pitch=6)
        m = im >= 0
        i = im[m]
        k = K[i]
        a = np.zeros((CH * S, CW * S, 8))
        px = np.zeros((len(i), 8))
        px[:, 0] = np.isin(k, [P['top']])
        px[:, 1] = np.isin(k, [P['bottom'], P['shoes'], P['prop']])
        px[:, 2] = np.isin(k, [P['hat'], P['strap']])
        px[:, 7] = k == P['hair']
        px[:, 3] = 1
        px[:, 4] = dark[i] * np.where(k == P['prop'], 0.2, 1)
        px[:, 5:7] = nv[i, :2] * 0.5 + 0.5
        # eyes in the shade, chin: a face is not a plain disc
        a[m] = px
        c = a.reshape(CH, S, CW, S, 8).mean((1, 3))
        al = c[:, :, 3:4]
        c = np.where(al > 0, c / np.maximum(al, 1e-6), 0)
        al = al[:, :, 0]
        # spread the colours into the empty part, for the smaller levels
        have = al > 0
        for _ in range(12):
            s = np.zeros_like(c)
            w = np.zeros((CH, CW, 1))
            for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                r = np.roll(have, (dy, dx), (0, 1))[:, :, None]
                s += np.roll(c, (dy, dx), (0, 1)) * r
                w += r
            c = np.where(have[:, :, None], c, np.where(w > 0, s / np.maximum(w, 1), c))
            have = have | (w[:, :, 0] > 0)
        A = c[:, :, :4].copy()
        A[:, :, 3] = np.clip(al * 1.15, 0, 1)
        out.append((A, c[:, :, 4:8]))
    return [o[0] for o in out], [o[1] for o in out]


def _imp(path, big, normal=2):
    open(path + '.import', 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\ncompress/mode=%d\ncompress/high_quality=false\ncompress/normal_map=%d\nmipmaps/generate=%s\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n' % (os.path.relpath(path, REPO), 2 if big else 0, normal, 'true' if big else 'false'))


def paint():
    """The faces (8 kinds side by side: eyes, beard, sunglasses ...; alpha: how much they cover the skin) and the colours."""
    from PIL import Image
    n, S = 128, 4
    g = (np.arange(n * S) + 0.5) / (n * S)
    U, Vv = np.meshgrid(g, g)
    X = np.abs(U - 0.5) * 0.2
    Y = (0.4 - Vv) * 0.2

    def soft(d, w):
        return np.clip(0.5 - d / w, 0, 1)

    def oval(x, y, a, b):
        return (np.hypot((X - x) / a, (Y - y) / b) - 1) * min(a, b)
    out = []
    for kind in range(8):
        c = np.zeros((n * S, n * S, 4))

        def put(m, col, a=1.0):
            m = (m * a)[:, :, None]
            al = m + c[:, :, 3:] * (1 - m)
            c[:, :, :3] = np.where(al > 0, (np.array(col) * m + c[:, :, :3] * c[:, :, 3:] * (1 - m)) / np.maximum(al, 1e-6), 0)
            c[:, :, 3:] = al
        fem = kind in (5, 6)
        glasses = kind in (3, 4, 6, 7)
        # shade: sockets, under the nose, cheeks, under the lip
        put(soft(oval(0.029, 0.001, 0.021, 0.014), 0.02), (0.36, 0.20, 0.15), 0.38)
        put(soft(oval(0.0, -0.0275, 0.013, 0.005), 0.008), (0.30, 0.14, 0.10), 0.45)
        put(soft(oval(0.040, -0.028, 0.020, 0.018), 0.03), (0.80, 0.36, 0.28), 0.18)
        if kind in (1, 4):
            put(soft(np.maximum(oval(0.0, -0.052, 0.062, 0.042), -(Y + 0.030)) if False else oval(0.0, -0.062, 0.060, 0.036), 0.016), (0.16, 0.11, 0.09), 0.42)
        if kind == 2:
            put(soft(np.minimum(oval(0.0, -0.066, 0.058, 0.034), oval(0.0, -0.034, 0.026, 0.006)), 0.008), (0.12, 0.08, 0.06), 0.88)
        put(soft(oval(0.0, -0.0415, 0.024 if not fem else 0.022, 0.0065 if not fem else 0.0078), 0.005), (0.62, 0.22, 0.20) if not fem else (0.72, 0.13, 0.16), 0.55 if not fem else 0.8)
        put(soft(np.maximum(np.abs(Y + 0.0415) - 0.0009, X - 0.022), 0.0018), (0.22, 0.06, 0.05), 0.9)
        put(soft(np.abs(Y - 0.0175 - 0.10 * (X - 0.030) + 6 * (X - 0.032) ** 2) + np.maximum(np.abs(X - 0.030) - 0.016, 0) - (0.0028 if not fem else 0.0016), 0.003), (0.14, 0.08, 0.05), 0.85)
        if not glasses:
            e = oval(0.030, 0.0, 0.0135, 0.0058)
            put(soft(e - 0.0016, 0.002), (0.10, 0.05, 0.04), 0.9)
            put(soft(e, 0.0014), (0.86, 0.83, 0.80), 1)
            put(soft(oval(0.030, 0.0005, 0.0062, 0.0062), 0.001) * (e < 0.0005), (0.09, 0.06, 0.05), 1)
        else:
            r = oval(0.031, -0.004, 0.0265, 0.0175) if kind != 7 else oval(0.031, -0.004, 0.021, 0.020)
            if kind in (3, 6):
                r = np.maximum(r, (Y - 0.0125))
            put(soft(np.minimum(r, np.maximum(np.abs(Y - 0.006) - 0.0025, X - 0.012)), 0.0015), (0.022, 0.022, 0.028), 1)
            put(soft(np.maximum(np.abs(Y - 0.007) - 0.002, 0.054 - X), 0.0015) * (X > 0.05), (0.03, 0.03, 0.03), 0.9)
            put(soft(r + 0.006, 0.012) * np.clip((Y + 0.012) / 0.03, 0, 1), (0.30, 0.38, 0.46), 0.5)
        edge = np.clip((0.5 - np.maximum(np.abs(U - 0.5), np.abs(Vv - 0.5))) / 0.03, 0, 1)
        c[:, :, 3] *= edge
        pm = np.concatenate([c[:, :, :3] * c[:, :, 3:], c[:, :, 3:]], 2).reshape(n, S, n, S, 4).mean((1, 3))
        al = pm[:, :, 3:]
        rgb = np.where(al > 0.002, pm[:, :, :3] / np.maximum(al, 1e-6), (0.35, 0.2, 0.15))
        out.append(np.concatenate([rgb, al], 2))
    a = np.concatenate([np.concatenate(out[:4], 1), np.concatenate(out[4:], 1)], 0)
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(RES + 'faces.png')
    _imp(RES + 'faces.png', True)
    # folds of cloth: a tile of 0.48 m, long soft creases that run mostly down
    m = 256
    rng = np.random.default_rng(12)
    gy, gx = np.mgrid[0:m, 0:m] / m
    h = np.zeros((m, m))
    for i in range(46):
        kx, ky = rng.integers(-9, 10), rng.integers(-4, 5)
        if kx == 0 and ky == 0:
            continue
        w = 1.0 / (2.0 + np.hypot(kx, ky * 1.6))
        warp = 0.35 * np.sin(2 * np.pi * (rng.integers(-2, 3) * gx + rng.integers(1, 4) * gy) + rng.uniform(0, 6.3))
        h += w * (1 - np.abs(np.sin(np.pi * (kx * gx + ky * gy) * (2 if (kx + ky) % 2 else 1) + warp + rng.uniform(0, 3.1)))) ** 3
    from scipy.ndimage import gaussian_filter
    h = gaussian_filter(h, (6.0, 3.2), mode='wrap')
    k = 0.55 / np.std(np.roll(h, -1, 1) - np.roll(h, 1, 1))
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    nz = 1 / np.sqrt(1 + dx * dx + dy * dy)
    Image.fromarray(((np.stack([-dx * nz, dy * nz, nz], 2) * 0.5 + 0.5) * 255).astype(np.uint8)).save(RES + 'folds.png')
    _imp(RES + 'folds.png', True, 1)
    # flags: nations of the coast and of racing, plain ones for the fans, the marshals' (12 yellow, 13 blue, 14 green)
    cw, ch = 128, 84
    H = lambda h: [int(h[j:j + 2], 16) for j in (0, 2, 4)]
    fl = np.zeros((4 * 128, 4 * cw, 3), np.uint8)
    fy, fx = np.mgrid[0:128, 0:cw] / np.array([128.0, cw]).reshape(2, 1, 1)

    def bands(cols, up):
        i = np.minimum((np.stack([fx, fy])[1 if up else 0] * len(cols)).astype(int), len(cols) - 1)
        return np.array([H(c) for c in cols], np.uint8)[i]
    check = np.where((((fx * 8).astype(int) + (fy * 6).astype(int)) % 2)[:, :, None] == 0, np.uint8(18), np.uint8(240)) * np.ones((1, 1, 3), np.uint8)
    cross = bands(['16337a'], True).copy()
    dg = np.minimum(np.abs((fx - 0.5) * 1.5 - (fy - 0.5)), np.abs((fx - 0.5) * 1.5 + (fy - 0.5)))
    st = np.minimum(np.abs(fx - 0.5) * 1.5, np.abs(fy - 0.5))
    for d, w, c in ((dg, 0.12, 'f2f2ee'), (dg, 0.045, 'c21f32'), (st, 0.17, 'f2f2ee'), (st, 0.10, 'c21f32')):
        cross[d < w] = H(c)
    wave = bands(['1f6f8b'], True).copy()
    wave[np.abs(fy - 0.5 - 0.16 * np.sin(fx * 6.3)) < 0.17] = H('f4f1e6')
    des = [bands(['ce1b2c', 'f4f4f0'], True), bands(['1f3f8f', 'f4f4f0', 'd02a35'], False), bands(['1f8a4c', 'f4f4f0', 'c8303a'], False), bands(['1a1a1a', 'c9202b', 'e9b81f'], True),
           bands(['b32030', 'f2f2ee', '27488f'], True), bands(['ba2432', 'e9b91f', 'e9b91f', 'ba2432'], True), cross, check, bands(['ce1b2c', 'f4f4f0'], True), wave, bands(['e8702a'], True), bands(['c62828'], True),
           bands(['f5cf13'], True), bands(['1c4fb4'], True), bands(['1f9a4b'], True), bands(['f2f2ee'], True)]
    for i, d in enumerate(des):
        fl[(i // 4) * 128:(i // 4 + 1) * 128, (i % 4) * cw:(i % 4 + 1) * cw] = d
    Image.fromarray(fl).save(RES + 'flags.png')
    _imp(RES + 'flags.png', True)
    # colours, sRGB: a row for each kind; life.gd picks by number (see COLOURS there)
    rows = {
        'top': 'f4f4f0 f1f1ec ffffff e9e6dc f3efe4 dfe3e6 f4f4f0 23262b 1b1d22 30343a 2a3350 1f2c4d 26416e 35588f 5b86b8 8fb3d3 bcd3e4 c62828 b3202a d2453c 8e2430 e0762f f0a030 f2c94c f0e08a 3f7d4e 2c5a41 7ea65f a9c6a0 3aa0a0 73c0bd e58fa0 f0b8bd d9a3c7 7b4b8f a98fc4 8a8f94 a9adb0 6e6256 b79f7d d6c4a4 c79a74 5a3b2c 9b3d5a e2574c 4a6fa5 dcdcdc f7f0dd'.split() + ['f26a1b', 'f4711f', 'b4151b', '1d3f8f', '15171b', '127a6e', 'd9d9d6', 'd6a10e', '2f9e44', '6a2c91', '0f8ab3', 'c9471a'],
        'bottom': '2b3a55 34466a 3d5478 1f2a3f 4a6285 6d86a8 8aa0bb 22252a 2e3136 17181b 54585c 8a8c8c b9a78a c8b594 a58d68 d7ccb4 e8e2d2 f0eee8 6b6f4c 59613f 7a5c43 a33a3a 36547a 2f4f4a'.split() + ['f26a1b', 'b4151b', '1d3f8f', '15171b', '127a6e', 'd9d9d6', '3a3d42', 'e0762f'],
        'hat': 'f4f4f0 ececea 1b1d22 23293a c62828 1f3f7a 2f6f4a e8dcc0 d9c8a0 e0762f f2c94c 8fb3d3 e58fa0 6e6256 a9adb0 ffffff'.split(),
        'hair': '15100d 1d1512 2a1c14 3a261a 4b3222 5c4029 6e4d2f 86643c a58351 c4a267 d9bd84 8a4526 7d7873 a9a6a1 d5d3ce 120d0b'.split(),
        'skin': 'edc3a4 e6b594 dca684 cf9470 bd7f59 9c6545 734629 4e2f1d'.split(),
        'shoes': 'f1f1ee e2e2df 1c1d20 2a2c30 5a4030 7a5a40 b04a3a 3c5a80'.split()}
    im = np.zeros((8, 64, 3), np.uint8)
    for r, k in enumerate(['top', 'bottom', 'hat', 'hair', 'skin', 'shoes']):
        l = rows[k]
        for i in range(64):
            h = l[i % len(l)]
            c = np.array([int(h[j:j + 2], 16) for j in (0, 2, 4)], float)
            # (no cloth is brighter than this in the sun: it would only burn out)
            im[r, i] = c * min(1.0, (226 if k != 'skin' else 236) / c.max())
    Image.fromarray(im).save(RES + 'colours.png')
    _imp(RES + 'colours.png', False)
    print({k: len(v) for k, v in rows.items()})


if __name__ == '__main__':
    kf = OUT + '/kit.json'
    kit = json.load(open(kf)) if os.path.exists(kf) else {}
    if set(WHAT) & {'meshes', 'bones'}:
        D = [dress(l) for l in LOOKS]
        if 'meshes' in WHAT:
            kit['tris'] = meshes(D)
        if 'bones' in WHAT:
            kit['bones'] = bones(D)
        kit['heights'] = [round(float(b.h), 3) for b, _ in D]
    if 'far' in WHAT:
        far(LOOKS)
    if 'paint' in WHAT:
        paint()
    kit.update(looks=[l['id'] for l in LOOKS], hats=[l.get('hat', '') for l in LOOKS], sex=[l['sex'][0] for l in LOOKS], clips=clips.NAMES, seconds=[clips.CLIPS[c] for c in clips.NAMES], frames=clips.FRAMES, hand=B['haR'],
               far=dict(across=ACROSS, dirs=DIRS, poses=[[p[0], p[2], round(p[2] * CH / CW, 3), p[3]] for p in FAR_POSES]))
    json.dump(kit, open(kf, 'w'))

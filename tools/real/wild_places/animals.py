"""animals.py (v8.2): the animals of the wild tracks as light meshes with joints for the graphics card.

  /opt/bpyenv/bin/python tools/real/wild_places/animals.py [name ...]     writes /tmp/places/an/<name>.bin and .json
  godot ... --script res://tools/real/wild_places/pack_animals.gd          packs them into assets/real/models/wild/animals/

An animal (ANIMALS) is a body swept through stations along z (nose +z, y up, metres), a neck and head and four legs of tapered
capsules, melted together (a distance field, marching cubes), thinned out to two levels; ears, horns, tail, eyes are added as
pieces. Vertex data: colour; CUSTOM0 = leg (0 none, 1 fore left, 2 fore right, 3 hind left, 4 hind right), share of the neck's bend,
share of the tail's swing, part (PARTS). life_animal.gdshader walks, grazes, rests and runs them by the joints in the .json.
"""
import json, math, os, sys
import numpy as np
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes

OUT = '/tmp/places/an'
COAT, HORN, EYE, WOOL, EXTRA, SKIN, MANE = range(7)     # parts: EXTRA is only on some (antlers, a load, a bell), MANE long hair
V = lambda *a: np.array(a, float)


def srgb(h):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


# ---- the distance field ------------------------------------------------------------------

def capsule(P, a, b, ra, rb, flat=1.0):
    """A tapered capsule; flat < 1: narrower across (x)."""
    a, b = V(*a), V(*b)
    p = P.copy()
    p[..., 0] = a[0] + (p[..., 0] - a[0]) / flat
    d = b - a
    t = np.clip(((p - a) @ d) / max(d @ d, 1e-9), 0, 1)
    return (np.linalg.norm(p - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)) * min(flat, 1.0)


def sweep(P, st):
    """A trunk: st = [(z, back's height, belly's height, half width)], from the rump to the chest, rounded at the ends."""
    st = np.array(st, float)
    z = P[..., 2]
    # smooth interpolation through the stations
    from scipy.interpolate import PchipInterpolator
    f = PchipInterpolator(st[:, 0], st[:, 1:], axis=0)
    q = f(np.clip(z, st[0, 0], st[-1, 0]))
    top, low, w = q[..., 0], q[..., 1], q[..., 2]
    c, h = (top + low) / 2, np.maximum((top - low) / 2, .01)
    y = (P[..., 1] - c) / h
    x = P[..., 0] / np.maximum(w * np.where(y > 0, 1 - .18 * y * y, 1.0), .01)
    r = np.sqrt(x * x + y * y)
    d = (r - 1) * np.minimum(w, h)
    out = np.maximum(st[0, 0] - z, z - st[-1, 0])
    return np.where(out > 0, np.sqrt(np.maximum(d, 0) ** 2 + out ** 2), d)


def melt(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


class Mesh:
    def __init__(s):
        s.v, s.n, s.c, s.j, s.f = [], [], [], [], []
        s.k = 0

    def add(s, v, n, c, j, f):
        s.v.append(v), s.n.append(n), s.c.append(np.broadcast_to(c, (len(v), 3))), s.j.append(np.broadcast_to(np.asarray(j, float), (len(v), 4)))
        s.f.append(np.asarray(f) + s.k)
        s.k += len(v)

    def all(s):
        return [np.concatenate(x) for x in (s.v, s.n, s.c, s.j, s.f)]


def out(v, n, f):
    """Every triangle the way round Godot wants it (clockwise, seen from where its normals point)."""
    v, n, f = np.array(v, float), np.array(n, float), np.array(f)
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    k = np.einsum('ij,ij->i', c, n[f].mean(1)) > 0
    f[k] = f[k][:, [0, 2, 1]]
    return v, n, f


def tube(pts, radii, n=5, flat=1.0, up=(0, 1, 0)):
    """A bent tube with a closed tip."""
    pts = np.array(pts, float)
    v, nn, f = [], [], []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        a = np.cross(d, up)
        a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-3 else V(1, 0, 0)
        b = np.cross(a, d)
        for k in range(n):
            t = 2 * math.pi * k / n
            o = a * math.cos(t) + b * math.sin(t) * flat
            v.append(p + o * radii[i])
            nn.append(o / np.linalg.norm(o))
        if i:
            for k in range(n):
                q, r = (i - 1) * n + k, (i - 1) * n + (k + 1) % n
                f += [[q, q + n, r], [r, q + n, r + n]]
    return out(v, nn, f)


def leaf(a, tip, wide, normal, droop=0.0):
    """An ear: a pointed leaf from a to tip, both sides."""
    a, tip, normal = V(*a), V(*tip), V(*normal) / np.linalg.norm(normal)
    d = tip - a
    s = np.cross(d, normal)
    s = s / np.linalg.norm(s) * wide / 2
    v = [a - s * .5, a + s * .5, a + d * .45 - s - normal * wide * .15, a + d * .45 + s - normal * wide * .15, tip - V(0, droop, 0), a + d * .4 + normal * wide * .12]
    f = [[0, 1, 5], [1, 3, 5], [3, 4, 5], [4, 2, 5], [2, 0, 5]]
    v = np.array(v + v)
    n = np.array([normal] * 6 + [-normal] * 6)
    return v, n, np.array(f + [[x[0] + 6, x[2] + 6, x[1] + 6] for x in f])


def ball(c, r, squash=(1, 1, 1), n=6, m=4):
    v, nn, f = [], [], []
    for i in range(m + 1):
        a = math.pi * i / m
        for k in range(n):
            t = 2 * math.pi * k / n
            o = V(math.sin(a) * math.cos(t), math.cos(a), math.sin(a) * math.sin(t))
            nn.append(o)
            v.append(V(*c) + o * r * V(*squash))
        if i:
            for k in range(n):
                q, w = (i - 1) * n + k, (i - 1) * n + (k + 1) % n
                f += [[q, w, q + n], [w, w + n, q + n]]
    return out(v, nn, f)


def cloth(a):
    """A pack's box: a = (centre, half sizes)."""
    c, h = V(*a[0]), V(*a[1])
    v, n, f = [], [], []
    for ax in range(3):
        for s in (1, -1):
            e, g = [(1, 2), (2, 0), (0, 1)][ax]
            k = len(v)
            for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = V(0, 0, 0)
                p[ax], p[e], p[g] = s, u * s, w
                v.append(c + p * h * np.where(np.arange(3) == ax, 1, .9))
                q = V(0, 0, 0)
                q[ax] = s
                n.append(q)
            f += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    return out(v, n, f)


# ---- one animal --------------------------------------------------------------------------

def thin(v, f, tris, head):
    """Fewer triangles; the head (0 .. 1) keeps finer ones: it is thinned out blown up."""
    import bpy
    c = v[head > .5].mean(0) if (head > .5).any() else v.mean(0)
    grow = 1 + .9 * np.clip(head, 0, 1)[:, None]
    big = c + (v - c) * grow
    me = bpy.data.meshes.new('a')
    me.from_pydata(big.tolist(), [], f.tolist())
    ob = bpy.data.objects.new('a', me)
    bpy.context.scene.collection.objects.link(ob)
    m = ob.modifiers.new('d', 'DECIMATE')
    m.ratio = min(1.0, tris / len(f))
    m.use_collapse_triangulate = True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    ev.calc_loop_triangles()
    a = np.array([x.co[:] for x in ev.vertices])
    b = np.array([x.vertices[:] for x in ev.loop_triangles])
    bpy.data.objects.remove(ob)
    # back to the true size: by the nearest of the fine ones
    from scipy.spatial import cKDTree
    d, i = cKDTree(big).query(a, 4)
    w = 1 / (d + 1e-5)
    g = (w * grow[i, 0]).sum(1) / w.sum(1)
    return c + (a - c) / g[:, None], b


def build(name, tris):
    S = ANIMALS[name]
    H = S['tall']
    k = S.get('k', .035) * H
    prims = []          # (function, melt)
    fore, hind = S.get('fore'), S.get('hind')
    parts = [lambda P: sweep(P, S['trunk'])]
    for a, b, ra, rb, fl in S.get('body', []):
        parts.append(lambda P, a=a, b=b, ra=ra, rb=rb, fl=fl: capsule(P, a, b, ra, rb, fl))
    for a, b, ra, rb, fl in S['neck'] + S['head']:
        parts.append(lambda P, a=a, b=b, ra=ra, rb=rb, fl=fl: capsule(P, a, b, ra, rb, fl))
    legs = []
    for L in (fore, hind):
        if L:
            for (a, ra), (b, rb) in zip(L[:-1], L[1:]):
                legs.append(lambda P, a=a, b=b, ra=ra, rb=rb: capsule(P, a, b, ra, rb))
    zs = [q for q in S['trunk']]
    lo = V(0, 0, min(q[0] for q in zs) - .25 * H)
    ends = [q[1] for q in S['head']] + [q[0] for q in S['head']]
    hi = V(max(q[3] for q in zs) + .1 * H, max(max(q[1] for q in zs), max(e[1] for e in ends)) + .2 * H, max(max(e[2] for e in ends), zs[-1][0]) + .25 * H)
    if fore:
        hi[0] = max(hi[0], max(q[0][0] + q[1] for q in fore + (hind or [])) + .08 * H)
    step = S.get('cell', .0135) * H
    nx, ny, nz = [int(math.ceil(a / step)) + 1 for a in (hi - lo)]
    x, y, z = np.arange(-3, nx) * step, np.arange(-2, ny) * step + lo[1], np.arange(nz) * step + lo[2]
    G = np.stack(np.meshgrid(x, y, z, indexing='ij'), -1)
    A = G.copy()
    A[..., 0] = np.abs(A[..., 0])
    d = None
    for fn in parts:
        d = fn(A) if d is None else melt(d, fn(A), k)
    for fn in legs:
        d = melt(d, fn(A), k * .55)
    if S.get('lump'):       # wool, shaggy hair
        amp, size, where = S['lump']
        w = 2 * math.pi / size
        q = A
        n = np.sin(q[..., 0] * w + 1.3 * np.sin(q[..., 2] * w * .7)) * np.sin(q[..., 1] * w + 1.1) * np.sin(q[..., 2] * w + .9 * np.sin(q[..., 1] * w * .8))
        d = d - amp * n * where(q)
    # the ground cuts the hooves flat
    d = np.maximum(d, -A[..., 1] - 0.0)
    grad = np.gradient(d, step)
    full = np.concatenate([d[:2:-1], d[3:]], 0)       # both halves (x = 0 is row 3)
    v, f, _, _ = marching_cubes(full, 0.0, spacing=(step, step, step))
    v += V(-(nx - 1) * step, y[0], z[0])
    neck0, poll = V(*S['neck'][0][0]), V(*S['head'][0][0])
    axis = poll - neck0
    L2 = axis @ axis

    def bend(p):
        t = ((p - neck0) @ axis) / L2
        side = np.linalg.norm(p - neck0 - np.clip(t, 0, 1.6)[:, None] * axis, axis=1)
        w = np.clip((t - .02) / .75, 0, 1)
        w = w * w * (3 - 2 * w)
        far = np.clip((side - S.get('reach', .3) * H) / (.08 * H), 0, 1)
        w = w * (1 - far) * (p[:, 2] > neck0[2] - .1 * H)
        return np.where((p[:, 2] > poll[2] - .02 * H) & (p[:, 1] > poll[1] - .5 * H), 1.0, w)       # (the whole face)
    meshes = {}
    for level, count in tris.items():
        hv = np.clip(bend(v) * 1.4 - .4, 0, 1)
        a, b = thin(v, f, count, hv)
        q = np.stack([np.abs(a[:, 0]) / step + 3, (a[:, 1] - y[0]) / step, (a[:, 2] - z[0]) / step])
        n = np.stack([map_coordinates(g, q, order=1, mode='nearest') for g in grad], 1)
        n[:, 0] *= np.sign(a[:, 0])
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
        # wind the triangles outwards (Godot: clockwise seen from outside)
        fn = np.cross(a[b[:, 1]] - a[b[:, 0]], a[b[:, 2]] - a[b[:, 0]])
        flip = np.einsum('ij,ij->i', fn, n[b].mean(1)) > 0
        b[flip] = b[flip][:, [0, 2, 1]]
        j = np.zeros((len(a), 4))
        for i, L in enumerate((fore, hind)):
            if not L:
                continue
            top = L[0][0]
            c0 = np.array([q[0] for q in L])
            # near the leg's own line and below its joint
            zz = np.interp(a[:, 1], c0[::-1, 1], c0[::-1, 2])
            xx = np.interp(a[:, 1], c0[::-1, 1], c0[::-1, 0])
            near = np.hypot(a[:, 2] - zz, np.abs(a[:, 0]) - xx) < np.interp(a[:, 1], [L[-1][0][1], L[2][0][1], top[1]], [.12 * H, .11 * H, .22 * H])
            on = near & (a[:, 1] < top[1] + .02 * H) & (j[:, 0] == 0)
            if S.get('belly'):
                on &= (a[:, 1] < S['belly']) | near
            j[on, 0] = 1 + 2 * i + (a[on, 0] < 0)
        j[:, 1] = bend(a) * (j[:, 0] == 0)
        M = Mesh()
        part = S.get('part', lambda p, n, j: np.zeros(len(p)))(a, n, j)
        hoof = (j[:, 0] > 0) & (a[:, 1] < S.get('hoof', .045) * H)
        part = np.where(hoof, HORN, part)
        j[:, 3] = part
        c = S['colour'](a, n, j)
        c = np.where(hoof[:, None], srgb(S.get('hoofc', '2b2622')), c)
        # light from above, less under the belly and between the legs
        open_ = np.clip(.72 + .28 * n[:, 1] + .25 * (np.abs(a[:, 0]) / (max(q[3] for q in zs)) - .4), .35, 1)
        M.add(a, n, c * open_[:, None], j, b)
        S['more'](M, level) if 'more' in S else None
        if name == 'horse':             # the mane goes with the neck under it
            for k, q in enumerate(M.j):
                m = (q[:, 3] == MANE) & (q[:, 1] > 0)
                if m.any():
                    M.j[k] = q = q.copy()
                    q[m, 1] = bend(M.v[k][m] * V(0, 1, 1))
        meshes[level] = M.all()
        print(name, level, len(M.all()[4]), 'triangles')
    return S, meshes, bend


def solve(S, meshes):
    """How far the neck bends down until the mouth is at the ground, by trying the shader's own bend."""
    v, n, c, j, f = meshes['near']
    neck, poll = V(*S['neck'][0][0]), V(*S['head'][0][0])
    best = None
    for down in np.arange(.3, 2.7, .03):
        for nod in (0., -.25, -.5, -.75, -1.0, -1.25):
            p = pose(v, j, neck, poll, down, nod)
            h = j[:, 1] > .9
            if not h.any():
                continue
            m = p[h][:, 1].min()
            e = abs(m - .015) + .02 * abs(nod + .5) * S['tall'] + .012 * down * S['tall'] + .35 * max(0, down + nod - 1.25) * S['tall']
            if best is None or e < best[0]:
                best = (e, float(down), float(nod), float(m))
    print('  graze', [round(x, 2) for x in best])
    return best[1], best[2], max(0.0, best[3] - .02)


def pose(v, j, neck, poll, down, nod):
    def rot(p, o, a):
        s, c = np.sin(a), np.cos(a)
        y, z = p[:, 1] - o[1], p[:, 2] - o[2]
        return np.stack([p[:, 0], y * c - z * s + o[1], y * s + z * c + o[2]], 1)
    w = j[:, 1]
    h = np.clip((w - .8) / .2, 0, 1)
    p = rot(v, poll, nod * h)
    return rot(p, neck, down * w)


def save(name, S, meshes):
    os.makedirs(OUT, exist_ok=True)
    down, nod, short = solve(S, meshes)
    with open('%s/%s.bin' % (OUT, name), 'wb') as o:
        o.write(np.uint32(len(meshes)).tobytes())
        for level, (v, n, c, j, f) in meshes.items():
            o.write(level.encode().ljust(24, b'\0'))
            o.write(np.uint32([len(v), len(f) * 3]).tobytes())
            o.write(v.astype('f4').tobytes() + n.astype('f4').tobytes())
            col = np.clip(np.concatenate([np.clip(c, 0, 1) ** (1 / 2.2), np.ones((len(c), 1))], 1) * 255 + .5, 0, 255).astype('u1')
            o.write(col.tobytes())
            jj = np.stack([j[:, 0] * 10, j[:, 1] * 255, j[:, 2] * 255, j[:, 3] * 10], 1)
            o.write(np.clip(jj + .5, 0, 255).astype('u1').tobytes())
            o.write(f.astype('i4').tobytes())
    v = meshes['near'][0]
    joint = lambda L: [round(float(x), 3) for x in (L[0][0][1], L[0][0][2], L[2][0][1], L[2][0][2])] if L else [0, 0, 0, 0]
    d = {'size': [round(float(x), 3) for x in (*v.min(0), *v.max(0))], 'fore': joint(S.get('fore')), 'hind': joint(S.get('hind')),
         'neck': [round(float(x), 3) for x in (S['neck'][0][0][1], S['neck'][0][0][2], S['head'][0][0][1], S['head'][0][0][2])],
         'graze': [round(down, 3), round(nod, 3), round(short, 3)], 'tail': [round(float(x), 3) for x in S.get('tail', (S['trunk'][0][1], S['trunk'][0][0]))],
         'rest': round(float(S.get('rest', min(q[2] for q in S['trunk']))) - .02 * S['tall'], 3),
         'walk': S['walk'], 'run': S['run'], 'stride': S['stride']}
    json.dump(d, open('%s/%s.json' % (OUT, name), 'w'))


# ---- the animals: all numbers in metres ----------------------------------------------------

def sides(M, fn):
    for s in (1, -1):
        fn(s)


def mirror(q, s):
    v, n, f = q
    if s > 0:
        return v, n, f
    return v * V(-1, 1, 1), n * V(-1, 1, 1), f[:, ::-1]


def eyes(M, at, r=.022):
    for s in (1, -1):
        v, n, f = ball((at[0] * s * 1.05, at[1], at[2]), r * 1.2)
        M.add(v, n, srgb('0b0806'), (0, 1, 0, EYE), f)


def ears(M, a, tip, wide, col, normal=(0, 0, 1)):
    for s in (1, -1):
        v, n, f = mirror(leaf(a, tip, wide, normal), s)
        M.add(v, n, col, (0, 1, 0, COAT), f)


def horns(M, pts, radii, col, part=HORN, n=5):
    for s in (1, -1):
        v, nn, f = mirror(tube(pts, radii, n), s)
        M.add(v, nn, col, (0, 1, 0, part), f)


def tail(M, pts, radii, cols, part=COAT, n=4):
    v, nn, f = tube(pts, radii, n)
    m = len(pts)
    w = np.repeat(np.linspace(0, 1, m), n)
    c = np.repeat(np.array([cols[min(i * len(cols) // m, len(cols) - 1)] for i in range(m)]), n, 0)
    j = np.zeros((len(v), 4))
    j[:, 2], j[:, 3] = w, part
    M.add(v, nn, c, j, f)


def coat(base, belly=None, legs=None, head=None, muzzle=None, mz=None, low=0.0):
    """A plain coat with the usual lighter belly, darker legs, head and nose."""
    b = srgb(base)
    def fn(p, n, j):
        c = np.tile(b, (len(p), 1))
        if belly:
            w = np.clip(-n[:, 1] * 1.4 - .1, 0, 1) * (j[:, 1] < .3)
            c = c * (1 - w[:, None]) + srgb(belly) * w[:, None]
        if legs:
            w = np.clip((low - p[:, 1]) / (low * .45 + 1e-6), 0, 1) * (j[:, 0] > 0)
            c = c * (1 - w[:, None]) + srgb(legs) * w[:, None]
        if head:
            w = np.clip((j[:, 1] - .8) / .2, 0, 1)
            c = c * (1 - w[:, None]) + srgb(head) * w[:, None]
        if muzzle:
            w = np.clip((p[:, 2] - mz) / .05, 0, 1) * (j[:, 1] > .9)
            c = c * (1 - w[:, None]) + srgb(muzzle) * w[:, None]
        return c
    return fn


ANIMALS = {}


def animal(name, **k):
    ANIMALS[name] = k


# a dairy cow: straight back, deep belly, square hips
def _cow(M, level):
    ears(M, (.09, 1.40, 1.00), (.27, 1.37, .96), .10, srgb('b7a48f'), (0, .3, 1))
    eyes(M, (.105, 1.335, 1.09))
    horns(M, [(.07, 1.45, .99), (.15, 1.49, .99), (.20, 1.55, 1.03), (.20, 1.62, 1.07)], [.026, .022, .015, .004], srgb('b9ad95'))
    tail(M, [(0, 1.30, -.93), (0, 1.20, -1.02), (0, .85, -1.03), (0, .58, -1.01), (0, .38, -.99)], [.03, .024, .016, .035, .012], [srgb('ffffff')] * 3 + [srgb('5a4a3c')] * 2)
    v, n, f = ball((0, .57, -.42), .15, (1, .85, 1.15), 8, 4)
    M.add(v, n, srgb('c99b88'), (0, 0, 0, SKIN), f)
    # the bell on its strap (EXTRA)
    v, n, f = tube([(0, .90, .80), (0, .82, .82), (0, .74, .83)], [.03, .055, .075], 7)
    M.add(v, n, srgb('8d6a2c'), (0, .35, 0, EXTRA), f)


animal('cow', tall=1.42, belly=.62, k=.04, walk=.8, run=5.0, stride=1.5, rest=.52,
       trunk=[(-.93, 1.24, 1.00, .10), (-.86, 1.36, .82, .20), (-.70, 1.40, .72, .27), (-.45, 1.38, .60, .31), (-.10, 1.34, .52, .34), (.25, 1.36, .54, .31), (.50, 1.41, .60, .26), (.68, 1.36, .68, .20), (.80, 1.20, .78, .11)],
       body=[((.17, 1.33, -.62), (.12, 1.32, -.86), .055, .04, 1.0)],
       neck=[((0, 1.17, .56), (0, 1.24, .80), .23, .17, .62), ((0, 1.24, .80), (0, 1.34, .98), .17, .125, .75), ((0, .92, .66), (0, 1.08, .92), .07, .05, .4)],
       head=[((0, 1.36, 1.00), (0, 1.25, 1.17), .115, .095, .85), ((0, 1.25, 1.17), (0, 1.08, 1.36), .09, .072, .85), ((0, 1.09, 1.36), (0, 1.05, 1.39), .078, .070, 1.05)],
       fore=[((.17, .92, .50), .13), ((.17, .66, .46), .075), ((.165, .42, .48), .052), ((.165, .12, .47), .038), ((.165, .03, .50), .055)],
       hind=[((.20, 1.02, -.60), .20), ((.20, .74, -.55), .12), ((.18, .50, -.78), .052), ((.18, .14, -.74), .040), ((.18, .03, -.71), .055)],
       colour=coat('ffffff', muzzle='4a3a34', mz=1.33), more=_cow)


def _buffalo(M, level):
    ears(M, (.11, 1.18, .98), (.32, 1.08, .92), .11, srgb('3a3532'), (0, .4, 1))
    eyes(M, (.115, 1.12, 1.10))
    horns(M, [(.08, 1.25, 1.00), (.20, 1.27, .93), (.34, 1.26, .80), (.38, 1.32, .62), (.30, 1.40, .50)], [.045, .042, .034, .022, .006], srgb('4a453f'))
    tail(M, [(0, 1.16, -.98), (0, 1.05, -1.06), (0, .72, -1.05), (0, .50, -1.03), (0, .36, -1.01)], [.03, .022, .015, .028, .01], [srgb('38332f')])


animal('buffalo', tall=1.36, belly=.52, k=.045, walk=.7, run=4.5, stride=1.4, rest=.42,
       trunk=[(-.98, 1.10, .85, .10), (-.90, 1.22, .68, .22), (-.70, 1.29, .58, .31), (-.40, 1.27, .46, .37), (0, 1.26, .42, .39), (.30, 1.32, .46, .35), (.52, 1.36, .54, .29), (.70, 1.27, .62, .22), (.82, 1.08, .72, .12)],
       neck=[((0, 1.08, .56), (0, 1.10, .82), .24, .18, .68), ((0, 1.10, .82), (0, 1.13, .98), .18, .14, .8)],
       head=[((0, 1.14, 1.00), (0, 1.03, 1.18), .13, .105, .88), ((0, 1.03, 1.18), (0, .90, 1.38), .10, .082, .9), ((0, .90, 1.38), (0, .88, 1.41), .088, .08, 1.1)],
       fore=[((.20, .85, .50), .15), ((.20, .60, .46), .09), ((.19, .38, .48), .062), ((.19, .11, .47), .047), ((.19, .03, .50), .070)],
       hind=[((.23, .92, -.60), .22), ((.22, .66, -.56), .13), ((.20, .44, -.78), .062), ((.20, .12, -.74), .048), ((.20, .03, -.70), .070)],
       colour=coat('544d48', belly='6a5f57', legs='7d7065', muzzle='1d1a19', mz=1.34, low=.36), more=_buffalo)


def _goat(M, level):
    ears(M, (.055, .83, .52), (.16, .80, .49), .06, srgb('c9bda8'), (0, .3, 1))
    eyes(M, (.058, .805, .575), .014)
    horns(M, [(.028, .87, .52), (.045, .96, .48), (.065, 1.02, .40), (.085, 1.03, .32)], [.020, .017, .012, .003], srgb('6d6252'))
    tail(M, [(0, .66, -.44), (0, .71, -.50), (0, .72, -.55)], [.02, .022, .006], [srgb('ffffff')])
    v, n, f = tube([(0, .70, .66), (0, .62, .66), (0, .55, .64)], [.022, .018, .003], 4)
    M.add(v, n, srgb('cfc6b4'), (0, 1, 0, MANE), f)


animal('goat', tall=.74, belly=.34, k=.04, walk=.7, run=5.0, stride=.8, rest=.26,
       trunk=[(-.44, .62, .46, .06), (-.38, .69, .40, .11), (-.22, .72, .33, .15), (0, .71, .28, .175), (.16, .72, .30, .155), (.28, .74, .36, .12), (.38, .66, .44, .06)],
       neck=[((0, .62, .28), (0, .72, .42), .115, .08, .65), ((0, .72, .42), (0, .81, .50), .08, .062, .8)],
       head=[((0, .815, .515), (0, .76, .60), .062, .050, .85), ((0, .76, .60), (0, .70, .68), .046, .034, .9)],
       fore=[((.085, .47, .26), .065), ((.085, .34, .24), .036), ((.08, .22, .25), .026), ((.08, .06, .245), .019), ((.08, .015, .26), .026)],
       hind=[((.09, .53, -.28), .095), ((.09, .38, -.25), .055), ((.085, .25, -.37), .025), ((.085, .07, -.35), .019), ((.085, .015, -.335), .026)],
       colour=coat('ffffff', legs='b9ad9c', muzzle='8b7c6c', mz=.66, low=.2), more=_goat)


def _sheep(M, level):
    face = srgb('d9cdb9')
    ears(M, (.055, .79, .50), (.17, .76, .48), .065, face, (0, .3, 1))
    eyes(M, (.060, .775, .555), .014)
    tail(M, [(0, .60, -.50), (0, .52, -.55), (0, .42, -.55)], [.035, .04, .02], [srgb('e6dfd0')], WOOL)


def _wool(p, n, j):
    face = (j[:, 1] > .84) & (p[:, 2] > .485)
    leg = (j[:, 0] > 0) & (p[:, 1] < .27)
    return np.where(face | leg, COAT, WOOL)


def _wcol(p, n, j):
    face = srgb('cbbda6')
    w = (j[:, 3] == WOOL)
    c = np.where(w[:, None], srgb('e6dfd0'), face)
    dirt = np.clip((.36 - p[:, 1]) / .25, 0, 1) * w
    c = c * (1 - .45 * dirt[:, None])
    nose = np.clip((p[:, 2] - .66) / .03, 0, 1)[:, None]
    return c * (1 - nose) + srgb('4a3d36') * nose


animal('sheep', tall=.76, belly=.30, k=.05, walk=.6, run=4.5, stride=.75, rest=.20, cell=.015, reach=.32,
       trunk=[(-.52, .60, .42, .10), (-.44, .71, .32, .20), (-.22, .76, .25, .245), (.04, .755, .22, .25), (.24, .76, .27, .225), (.36, .72, .35, .16), (.44, .62, .44, .08)],
       neck=[((0, .62, .30), (0, .70, .44), .145, .11, .85), ((0, .70, .44), (0, .77, .49), .11, .082, .9)],
       head=[((0, .775, .505), (0, .73, .59), .066, .056, .85), ((0, .73, .59), (0, .67, .67), .050, .038, .9)],
       fore=[((.10, .42, .24), .085), ((.10, .31, .23), .055), ((.095, .20, .24), .027), ((.095, .06, .235), .021), ((.095, .015, .25), .028)],
       hind=[((.11, .47, -.32), .12), ((.11, .34, -.30), .075), ((.10, .22, -.40), .028), ((.10, .06, -.38), .021), ((.10, .015, -.365), .028)],
       lump=(.011, .075, lambda q: np.clip((q[..., 1] - .24) / .08, 0, 1) * np.clip((.53 - q[..., 2]) / .06, 0, 1)),
       part=_wool, colour=_wcol, more=_sheep)


def antlers(M, at, size, col, spread=1.0, part=EXTRA):
    """A beam that sweeps back and up, with tines to the front."""
    x, y, z = at
    beam = [(x, y, z), (x + .10 * size * spread, y + .22 * size, z - .16 * size), (x + .24 * size * spread, y + .48 * size, z - .22 * size),
            (x + .26 * size * spread, y + .78 * size, z - .08 * size), (x + .20 * size * spread, y + .98 * size, z + .04 * size)]
    horns(M, beam, [.020 * size + .004, .017 * size + .003, .015 * size + .003, .012 * size + .002, .003], col, part, 4)
    B = np.array(beam)
    for t, d in ((.15, (.06, .14, .26)), (1.3, (.04, .14, .22)), (2.4, (.10, .20, .14)), (3.1, (-.10, .18, -.10))):
        i = int(t)
        o = B[i] + (B[i + 1] - B[i]) * (t - i)
        e = o + V(d[0] * spread, d[1], d[2]) * size
        horns(M, [o, (o + e) / 2 + V(0, -.03 * size, .02 * size), e], [.012 * size + .002, .009 * size + .002, .002], col, part, 3)


def _deer(M, level):
    ears(M, (.05, 1.44, .70), (.19, 1.50, .65), .085, srgb('8a6b4c'), (0, .2, 1))
    eyes(M, (.066, 1.41, .765), .019)
    antlers(M, (.035, 1.47, .70), .80, srgb('6f5a43'))
    v, n, f = tube([(0, 1.02, -.66), (0, .97, -.72), (0, .87, -.73)], [.03, .035, .01], 4)
    M.add(v, n, srgb('c9ab82'), (0, 0, .6, COAT), f)


def _rump(base, light, z0, **k):
    f = coat(base, **k)
    def fn(p, n, j):
        c = f(p, n, j)
        w = np.clip((z0 - p[:, 2]) / .05, 0, 1) * np.clip((p[:, 1] - z_lo) / .1, 0, 1) if False else np.clip((z0 - p[:, 2]) / .06, 0, 1) * np.clip(-n[:, 2] * 1.5, 0, 1)
        return c * (1 - w[:, None]) + srgb(light) * w[:, None]
    return fn


animal('deer', tall=1.16, belly=.62, k=.035, walk=.8, run=8.0, stride=1.3, rest=.48,
       trunk=[(-.66, 1.00, .84, .07), (-.59, 1.09, .74, .13), (-.40, 1.13, .66, .175), (-.12, 1.10, .60, .19), (.18, 1.11, .56, .19), (.36, 1.15, .60, .16), (.48, 1.08, .70, .10), (.54, .96, .78, .05)],
       neck=[((0, .97, .38), (0, 1.18, .55), .155, .095, .62), ((0, 1.18, .55), (0, 1.38, .67), .095, .066, .8)],
       head=[((0, 1.40, .69), (0, 1.35, .79), .074, .060, .82), ((0, 1.35, .79), (0, 1.28, .95), .054, .034, .85)],
       fore=[((.10, .78, .36), .095), ((.10, .58, .33), .045), ((.095, .37, .35), .030), ((.095, .10, .34), .020), ((.095, .02, .365), .030)],
       hind=[((.115, .88, -.44), .145), ((.115, .66, -.38), .072), ((.10, .45, -.58), .031), ((.10, .12, -.54), .021), ((.10, .02, -.515), .030)],
       colour=_rump('9a6f48', 'd8c09a', -.60, belly='c2a27c', legs='7d6147', muzzle='3a2d26', mz=.915, low=.4), more=_deer)


def _reindeer(M, level):
    ears(M, (.05, 1.21, .82), (.17, 1.23, .77), .075, srgb('8c7f70'), (0, .2, 1))
    eyes(M, (.066, 1.185, .885), .018)
    antlers(M, (.035, 1.24, .81), .95, srgb('7d6a55'), 1.15)
    v, n, f = tube([(0, .97, -.66), (0, .92, -.73), (0, .84, -.74)], [.035, .04, .01], 4)
    M.add(v, n, srgb('ece7dd'), (0, 0, .6, COAT), f)
    # the long white hair under the neck
    v, n, f = tube([(0, .88, .52), (0, .74, .56), (0, .82, .70), (0, .98, .78)], [.05, .06, .045, .01], 5, 1.0)
    M.add(v, n, srgb('e4ddd0'), (0, .3, 0, MANE), f)


def _rein(p, n, j):
    c = _rump('80705f', 'ece7dd', -.60, belly='cfc6b8', legs='5d5145', muzzle='cdc3b5', mz=1.02, low=.42)(p, n, j)
    w = np.clip((j[:, 1] - .02) / .25, 0, 1) * np.clip((.97 - j[:, 1]) / .12, 0, 1)
    return c * (1 - w[:, None]) + srgb('ddd5c8') * w[:, None]


animal('reindeer', tall=1.10, belly=.54, k=.04, walk=.8, run=7.0, stride=1.2, rest=.42,
       trunk=[(-.66, .96, .78, .08), (-.58, 1.05, .66, .16), (-.38, 1.08, .57, .205), (-.08, 1.06, .50, .225), (.20, 1.08, .49, .215), (.38, 1.10, .54, .175), (.50, 1.02, .64, .11), (.57, .90, .72, .05)],
       neck=[((0, .90, .42), (0, 1.00, .62), .17, .125, .68), ((0, 1.00, .62), (0, 1.15, .78), .125, .08, .8)],
       head=[((0, 1.17, .80), (0, 1.12, .90), .080, .066, .82), ((0, 1.12, .90), (0, 1.02, 1.06), .062, .046, .9)],
       fore=[((.11, .72, .38), .10), ((.11, .53, .35), .052), ((.105, .34, .37), .034), ((.105, .10, .36), .025), ((.105, .02, .385), .042)],
       hind=[((.125, .80, -.42), .145), ((.125, .60, -.37), .076), ((.11, .41, -.56), .036), ((.11, .12, -.52), .026), ((.11, .02, -.49), .042)],
       lump=(.005, .10, lambda q: np.clip((q[..., 1] - .5) / .1, 0, 1)), colour=_rein, more=_reindeer)


def _ibex(M, level):
    ears(M, (.05, .99, .60), (.15, 1.00, .56), .055, srgb('8f7c66'), (0, .2, 1))
    eyes(M, (.062, .965, .655), .015)
    horns(M, [(.03, 1.02, .60), (.05, 1.16, .56), (.08, 1.28, .46), (.115, 1.34, .32), (.14, 1.33, .17), (.155, 1.26, .06)], [.034, .032, .029, .024, .016, .004], srgb('564b3e'))
    tail(M, [(0, .80, -.52), (0, .78, -.58), (0, .72, -.61)], [.022, .022, .006], [srgb('4a3a2c')])
    v, n, f = tube([(0, .85, .74), (0, .79, .74), (0, .74, .73)], [.022, .018, .003], 4)
    M.add(v, n, srgb('5e4e3e'), (0, 1, 0, MANE), f)


animal('ibex', tall=.90, belly=.44, k=.04, walk=.7, run=6.0, stride=.95, rest=.34,
       trunk=[(-.52, .77, .60, .07), (-.45, .85, .52, .14), (-.26, .885, .43, .185), (0, .87, .37, .205), (.18, .885, .38, .19), (.32, .905, .44, .15), (.44, .80, .54, .07)],
       neck=[((0, .77, .32), (0, .88, .47), .145, .10, .68), ((0, .88, .47), (0, .96, .58), .10, .072, .8)],
       head=[((0, .97, .595), (0, .91, .68), .070, .056, .85), ((0, .91, .68), (0, .84, .77), .050, .036, .9)],
       fore=[((.10, .60, .30), .085), ((.10, .43, .28), .048), ((.095, .28, .29), .034), ((.095, .08, .285), .026), ((.095, .02, .30), .036)],
       hind=[((.11, .66, -.34), .12), ((.11, .48, -.30), .068), ((.10, .32, -.44), .034), ((.10, .09, -.41), .026), ((.10, .02, -.39), .036)],
       colour=coat('9a8468', belly='cbbda6', legs='4e3e30', muzzle='6a5a4a', mz=.74, low=.42), more=_ibex)


def _horse(M, level):
    ears(M, (.045, 1.90, .78), (.062, 2.02, .79), .065, srgb('ffffff'), (.35, 0, 1))
    eyes(M, (.088, 1.79, .875), .022)
    dark = srgb('ffffff')
    # the mane: a row of hair along the neck's crest, falling to one side
    crest = [(1.60, .44), (1.70, .54), (1.80, .64), (1.89, .73), (1.93, .79)]
    v, n, f = [], [], []
    for i, (y, z) in enumerate(crest):
        drop = .17 if i < 4 else .10
        v += [(-.012, y, z), (.055, y - .02, z - .02), (.10 if i < 4 else .07, y - drop, z - .03 + .05 * (i % 2)), (-.05, y - .035, z - .02)]
        n += [(0, 1, -.3), (.7, .7, 0), (1, .2, 0), (-1, .3, 0)]
        if i:
            for a in range(3):
                q = {0: (0, 1), 1: (1, 2), 2: (3, 0)}[a]
                k = (i - 1) * 4
                f += [[k + q[0], k + 4 + q[0], k + q[1]], [k + q[1], k + 4 + q[0], k + 4 + q[1]]]
    v, n, f = np.array(v, float), np.array(n, float), np.array(f)
    n /= np.linalg.norm(n, axis=1)[:, None]
    j = np.zeros((len(v), 4))
    j[:, 1], j[:, 3] = [min(1, .08 + i // 4 * .27) for i in range(len(v))], MANE
    M.add(v, n, dark, j, np.concatenate([f, f[:, ::-1]]))
    tail(M, [(0, 1.45, -.86), (0, 1.40, -.98), (0, 1.12, -1.05), (0, .80, -1.04), (0, .52, -1.01)], [.035, .055, .075, .065, .012], [dark], MANE, 6)


animal('horse', tall=1.60, belly=.80, k=.035, walk=1.1, run=9.0, stride=1.9, rest=.64,
       trunk=[(-.86, 1.38, 1.12, .10), (-.78, 1.50, .96, .21), (-.58, 1.56, .86, .27), (-.25, 1.49, .78, .285), (.05, 1.47, .74, .28), (.32, 1.53, .74, .25), (.50, 1.57, .80, .21), (.66, 1.42, .92, .14), (.74, 1.28, 1.02, .07)],
       neck=[((0, 1.30, .50), (0, 1.55, .66), .235, .16, .52), ((0, 1.55, .66), (0, 1.79, .78), .16, .10, .62)],
       head=[((0, 1.82, .80), (0, 1.70, .90), .10, .105, .70), ((0, 1.70, .90), (0, 1.50, 1.05), .098, .062, .75), ((0, 1.50, 1.05), (0, 1.42, 1.10), .064, .056, .9)],
       fore=[((.15, 1.05, .46), .14), ((.15, .78, .42), .075), ((.145, .48, .44), .050), ((.145, .15, .43), .034), ((.145, .035, .47), .052)],
       hind=[((.17, 1.20, -.58), .21), ((.17, .88, -.52), .115), ((.15, .58, -.76), .052), ((.15, .17, -.72), .036), ((.15, .035, -.67), .052)],
       colour=coat('ffffff', legs='6a5a50', muzzle='5a4a42', mz=1.05, low=.5), more=_horse)


def _camel(M, level):
    ears(M, (.06, 2.14, 1.20), (.12, 2.21, 1.16), .05, srgb('a98a62'), (0, .2, 1))
    eyes(M, (.080, 2.07, 1.28), .022)
    tail(M, [(0, 1.38, -.82), (0, 1.25, -.90), (0, .95, -.91), (0, .80, -.90)], [.03, .022, .025, .01], [srgb('a98a62')])
    # the load of the caravan (EXTRA): a saddle cloth over the hump, bales to both sides
    for s in (1, -1):
        for q, c in ((((.36 * s, 1.30, -.12), (.13, .24, .42)), 'a8402c'), (((.34 * s, 1.57, -.12), (.10, .07, .30)), 'd6b25e')):
            v, n, f = cloth(q)
            M.add(v, n, srgb(c), (0, 0, 0, EXTRA), f)
    v, n, f = cloth(((0, 1.72, -.12), (.26, .17, .36)))
    M.add(v, n, srgb('3b4f7a'), (0, 0, 0, EXTRA), f)


animal('camel', tall=1.90, belly=1.05, k=.035, walk=1.1, run=6.0, stride=2.2, rest=.92,
       trunk=[(-.82, 1.38, 1.14, .09), (-.74, 1.50, 1.05, .17), (-.55, 1.58, 1.02, .22), (-.35, 1.66, .98, .26), (-.10, 1.68, .90, .29), (.15, 1.64, .86, .285), (.40, 1.60, .86, .24), (.58, 1.48, .92, .17), (.70, 1.30, 1.02, .08)],
       body=[((0, 1.62, -.12), (0, 1.86, -.14), .24, .11, .62)],
       neck=[((0, 1.32, .52), (0, 1.22, .80), .19, .13, .62), ((0, 1.22, .80), (0, 1.42, 1.02), .13, .10, .72), ((0, 1.42, 1.02), (0, 1.78, 1.12), .10, .078, .85), ((0, 1.78, 1.12), (0, 2.05, 1.16), .078, .07, .95)],
       head=[((0, 2.08, 1.18), (0, 2.05, 1.32), .088, .076, .82), ((0, 2.05, 1.32), (0, 1.97, 1.52), .066, .056, .85)],
       fore=[((.16, 1.18, .44), .13), ((.16, .86, .42), .072), ((.15, .54, .44), .056), ((.15, .15, .43), .036), ((.15, .035, .47), .072)],
       hind=[((.17, 1.30, -.56), .16), ((.17, .94, -.50), .085), ((.15, .62, -.68), .050), ((.15, .16, -.64), .036), ((.15, .035, -.60), .072)],
       hoof=.0, colour=coat('c9a878', belly='b8946a', legs='b99468', muzzle='a98a68', mz=1.48, low=.6), more=_camel)


def _dog(M, level):
    ears(M, (.035, .69, .335), (.052, .765, .325), .05, srgb('6a5a4c'), (.2, 0, 1))
    eyes(M, (.038, .662, .385), .010)
    v, n, f = ball((0, .612, .512), .014)
    M.add(v, n, srgb('0d0b0a'), (0, 1, 0, EYE), f)
    tail(M, [(0, .50, -.33), (0, .52, -.42), (0, .60, -.50), (0, .69, -.50)], [.022, .034, .036, .010], [srgb('ffffff')], MANE, 5)


animal('dog', tall=.58, belly=.28, k=.04, walk=1.0, run=6.5, stride=.7, rest=.20, cell=.0125,
       trunk=[(-.33, .50, .38, .045), (-.28, .545, .36, .085), (-.14, .56, .33, .095), (.04, .565, .27, .115), (.16, .58, .25, .115), (.24, .57, .30, .09), (.31, .49, .37, .045)],
       neck=[((0, .47, .21), (0, .56, .285), .10, .078, .8), ((0, .56, .285), (0, .64, .335), .078, .064, .9)],
       head=[((0, .655, .345), (0, .645, .40), .064, .050, .92), ((0, .635, .40), (0, .605, .50), .040, .024, .9)],
       fore=[((.062, .36, .19), .052), ((.062, .27, .175), .032), ((.06, .16, .185), .021), ((.06, .05, .18), .017), ((.06, .015, .20), .022)],
       hind=[((.066, .43, -.21), .072), ((.066, .30, -.165), .042), ((.062, .18, -.28), .019), ((.062, .055, -.26), .016), ((.062, .015, -.24), .022)],
       hoof=.0, colour=coat('ffffff', belly='d8d0c4', muzzle='5a4d44', mz=.45, low=.2), more=_dog)


def _hen(M, level):
    red = srgb('b0241c')
    eyes(M, (.017, .375, .150), .005)
    v, n, f = tube([(0, .362, .165), (0, .352, .196)], [.010, .001], 4)
    M.add(v, n, srgb('c69a3e'), (0, 1, 0, HORN), f)
    v = np.array([(0, .385, .165), (0, .425, .158), (0, .405, .140), (0, .428, .128), (0, .390, .112), (0, .345, .165), (0, .315, .160), (0, .348, .148)], float)
    f = np.array([[0, 1, 2], [2, 3, 4], [0, 2, 4], [5, 6, 7]])
    M.add(v, np.tile(V(1, 0, 0), (8, 1)), red, (0, 1, 0, SKIN), np.concatenate([f, f[:, ::-1]]))
    # the tail's feathers, a fan
    v = np.array([(0, .24, -.12), (.022, .30, -.20), (.01, .37, -.215), (0, .395, -.17), (0, .33, -.09), (-.022, .30, -.20), (-.01, .37, -.215)], float)
    f = np.array([[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 6, 5], [0, 3, 6]])
    M.add(v, np.tile(V(.5, .5, -.5), (7, 1)), srgb('8a8078'), (0, 0, .3, MANE), np.concatenate([f, f[:, ::-1]]))


animal('hen', tall=.42, belly=.14, k=.05, walk=.4, run=3.0, stride=.25, rest=.09, cell=.016, reach=.2,
       trunk=[(-.16, .28, .24, .015), (-.12, .29, .19, .05), (-.04, .275, .13, .078), (.03, .27, .115, .08), (.08, .27, .14, .062), (.115, .25, .19, .025)],
       neck=[((0, .23, .065), (0, .31, .105), .050, .030, .9), ((0, .31, .105), (0, .36, .125), .030, .024, 1.0)],
       head=[((0, .372, .132), (0, .366, .150), .024, .018, .9)],
       fore=[((.034, .16, .005), .026), ((.034, .11, .0), .012), ((.034, .075, -.01), .0075), ((.034, .02, .005), .0075), ((.034, .008, .03), .012)], hind=None,
       hoof=.25, hoofc='b98a3a', colour=coat('ffffff'), more=_hen)


if __name__ == '__main__':
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in sys.argv[1:] or ANIMALS:
        n = {'dog': 1100, 'hen': 420, 'camel': 1700, 'horse': 1700}.get(name, 1400)
        S, m, _ = build(name, {"near": n, "far": max(110, int(n * .24))})
        save(name, S, m)

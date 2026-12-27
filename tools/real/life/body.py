"""body.py (v8.0): a human body with a skeleton, from MakeHuman's base mesh, morphs and weights (assets: CC0).

The raw data isn't in the repo; it is read from GEO (default /home/user/geo/makehuman):
  git clone --depth 1 --filter=blob:none --sparse https://github.com/makehumancommunity/makehuman.git
  -> makehuman/data/3dobjs, rigs, targets/macrodetails, targets/breast  (LICENSE.ASSETS.md: CC0 1.0)
Only the data files are used, none of MakeHuman's program code.

Body(sex, race, old, child, weight, muscle, tall, cup, height): v (metres, feet at y 0, looking along -z, so the
person's left is -x), quads of the skin, normals, W (weights on the 19 bones below), J (joints).
"""
import json, os
import numpy as np

GEO = os.environ.get('MAKEHUMAN', '/home/user/geo/makehuman')
BONES = ['pelvis', 'spine', 'chest', 'neck', 'head', 'claL', 'uaL', 'faL', 'haL', 'claR', 'uaR', 'faR', 'haR', 'thL', 'shL', 'foL', 'thR', 'shR', 'foR']
PARENT = [-1, 0, 1, 2, 3, 2, 5, 6, 7, 2, 9, 10, 11, 0, 13, 14, 0, 16, 17]
B = {n: i for i, n in enumerate(BONES)}
_base = None
_tg = {}


def _load():
    global _base
    if _base is None:
        V, G, cur = [], {}, None
        for l in open(GEO + '/3dobjs/base.obj'):
            if l[:2] == 'v ':
                V.append([float(a) for a in l.split()[1:4]])
            elif l[:2] == 'g ':
                cur = l.split()[1]
            elif l[:2] == 'f ':
                G.setdefault(cur, []).append([int(a.split('/')[0]) - 1 for a in l.split()[1:]])
        V = np.array(V)
        sk = json.load(open(GEO + '/rigs/default.mhskel'))['bones']
        ws = json.load(open(GEO + '/rigs/default_weights.mhw'))['weights']
        W = np.zeros((len(V), len(BONES)))
        for name, l in ws.items():
            b = _bone(name, sk)
            for i, w in l:
                W[i, b] += w
        s = W.sum(1, keepdims=True)
        W = np.where(s > 0, W / np.maximum(s, 1e-9), 0)
        _base = (V, {k: np.array([q if len(q) == 4 else q + [q[2]] for q in f]) for k, f in G.items()}, W)
    return _base


def _bone(name, sk):
    n = name
    while n is not None:
        k, side = (n[:-2], n[-1]) if n[-2:] in ('.L', '.R') else (n, '')
        for pre, b in (('pelvis', 'pelvis'), ('root', 'pelvis'), ('spine05', 'pelvis'), ('spine04', 'spine'), ('spine03', 'spine'), ('spine0', 'chest'), ('breast', 'chest'), ('neck', 'neck'), ('head', 'head')):
            if k.startswith(pre):
                return B[b]
        for pre, b in (('clavicle', 'cla'), ('shoulder', 'cla'), ('upperarm', 'ua'), ('lowerarm', 'fa'), ('wrist', 'ha'), ('upperleg', 'th'), ('lowerleg', 'sh'), ('foot', 'fo')):
            if k.startswith(pre):
                return B[b + side]
        n = sk[n]['parent']
    return 0


def _target(name):
    if name not in _tg:
        p = '%s/targets/%s.target' % (GEO, name)
        I, D = [], []
        if os.path.exists(p):
            for l in open(p):
                a = l.split()
                if len(a) == 4 and a[0][0] != '#':
                    I.append(int(a[0]))
                    D.append([float(x) for x in a[1:]])
        else:
            print('no target', name)
        _tg[name] = (np.array(I, int), np.array(D).reshape(-1, 3))
    return _tg[name]


class Body:
    def __init__(s, sex='male', race='caucasian', old=0.0, child=0.0, weight=0.0, muscle=0.0, tall=0.0, cup=0.0, height=None):
        V, s.G, s.W = _load()
        v = V.copy()

        def mix(x):
            return [(n, w) for n, w in (('min', max(0, -x)), ('average', 1 - abs(x)), ('max', max(0, x))) if w > 0]

        def add(name, w):
            i, d = _target(name)
            v[i] += d * w
        for age, wa in (('young', 1 - old - child), ('old', old), ('child', child)):
            if wa <= 0:
                continue
            add('macrodetails/%s-%s-%s' % (race, sex, age), wa)
            for m, wm in mix(muscle):
                for f, wf in mix(weight):
                    k = '%s-%s-%smuscle-%sweight' % (sex, age, m, f)
                    add('macrodetails/universal-' + k, wa * wm * wf)
                    if tall:
                        add('macrodetails/height/%s-%sheight' % (k, 'max' if tall > 0 else 'min'), wa * wm * wf * abs(tall))
                    if cup and sex == 'female' and age != 'child':
                        add('breast/%s-%scup-averagefirmness' % (k, 'max' if cup > 0 else 'min'), wa * wm * wf * abs(cup))
        skin = np.unique(s.G['body'])
        v = v * [-0.1, 0.1, -0.1]
        v[:, 1] -= v[skin, 1].min()
        if height:
            v *= height / v[skin, 1].max()
        s.v = v
        s.h = v[skin, 1].max()
        s.q = s.G['body']

        def j(n):
            return v[np.unique(s.G['joint-' + n])].mean(0)
        s.J = {'pelvis': j('pelvis'), 'spine': j('spine-4'), 'chest': j('spine-2'), 'neck': j('neck'), 'head': j('head'), 'mouth': j('mouth')}
        for a, S in (('l', 'L'), ('r', 'R')):
            for n, k in (('clavicle', 'cla'), ('shoulder', 'ua'), ('elbow', 'fa'), ('hand', 'ha'), ('upper-leg', 'th'), ('knee', 'sh'), ('ankle', 'fo'), ('foot-1', 'toe'), ('finger-3-3', 'fin'), ('finger-2-1', 'ix'), ('finger-5-1', 'px'), ('eye', 'eye')):
                s.J[k + S] = j('%s-%s' % (a, n))
        s.jb = np.array([s.J[b] for b in BONES])
        s.n = vnormals(v, s.q)

    def limb(s, side, names, v=None):
        """Along a chain of joints: 0 at the first, 1 at the second, ... for every vertex."""
        v = s.v if v is None else v
        P = [s.J[n + side] for n in names]
        best = np.full(len(v), np.inf)
        out = np.zeros(len(v))
        for i in range(len(P) - 1):
            d = P[i + 1] - P[i]
            t = (v - P[i]) @ d / (d @ d)
            c = np.clip(t, 0, 1)
            e = np.linalg.norm(v - P[i] - c[:, None] * d, axis=1)
            t = np.where(t < 0, t if i == 0 else 0, np.where(t > 1, t if i == len(P) - 2 else 1, t))
            out = np.where(e < best, i + t, out)
            best = np.minimum(best, e)
        return out


def vnormals(v, q):
    n = np.zeros_like(v)
    f = np.cross(v[q[:, 2]] - v[q[:, 0]], v[q[:, 3]] - v[q[:, 1]])
    for k in range(4):
        np.add.at(n, q[:, k], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# ---- posing ------------------------------------------------------------------------

def unit(a):
    a = np.asarray(a, float)
    return a / max(np.linalg.norm(a), 1e-9)


def frame(d, h):
    d = unit(d)
    h = unit(np.asarray(h) - d * (d @ h))
    return np.stack([d, h, np.cross(d, h)], 1)


def turn(d0, h0, d1, h1):
    """The rotation that takes direction d0 (with side axis h0) to d1 (h1)."""
    return frame(d1, h1) @ frame(d0, h0).T


def euler(pitch=0, yaw=0, roll=0):
    """Degrees: pitch > 0 bends forward (nods), yaw > 0 turns to the left, roll > 0 leans to the right."""
    p, y, r = np.radians([-pitch, yaw, -roll])
    X = np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]])
    Y = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    Z = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    return Y @ X @ Z


UP = np.array([0., 1, 0])
FWD = np.array([0., 0, -1])
BACK = -FWD


def solve(b, pose):
    """pose: {pelvis: position, tilt, spine, chest, neck, head: (pitch, yaw, roll),
    L, R: {hand: position, pole: where the elbow points, fingers, thumb: directions; ankle: position, knee: pole, foot: direction}}
    -> 19 x 3 x 4 matrices that take a rest vertex to the posed one."""
    J = b.jb
    R = [None] * 19
    P = [None] * 19
    acc = np.eye(3)
    P[0] = np.asarray(pose['pelvis'], float)
    for i, n in enumerate(['tilt', 'spine', 'chest', 'neck', 'head']):
        acc = acc @ euler(*pose.get(n, (0, 0, 0)))
        R[i] = acc
        if i:
            P[i] = P[i - 1] + R[i - 1] @ (J[i] - J[i - 1])
    for S, sg in (('L', -1.0), ('R', 1.0)):
        a = pose[S]
        # leg: from the hip to the ankle's place
        t, k, f = B['th' + S], B['sh' + S], B['fo' + S]
        P[t] = P[0] + R[0] @ (J[t] - J[0])
        kn, an = ik(P[t], np.asarray(a['ankle'], float), np.linalg.norm(J[k] - J[t]), np.linalg.norm(J[f] - J[k]), a.get('knee', FWD))
        R[t] = turn(J[k] - J[t], np.cross(J[k] - J[t], BACK), kn - P[t], bend(kn - P[t], an - kn, R[0] @ BACK))
        R[k] = turn(J[f] - J[k], np.cross(J[f] - J[k], BACK), an - kn, bend(kn - P[t], an - kn, R[0] @ BACK))
        P[k], P[f] = kn, an
        toe = b.J['toe' + S] - J[f]
        fd = np.asarray(a.get('foot', (sg * 0.2, 0, -1)), float)
        fd = unit(fd) * np.hypot(toe[0], toe[2]) + UP * toe[1]
        R[f] = turn(toe, np.cross(UP, toe), fd, np.cross(UP, fd))
        # arm: the shoulder gives way when the hand goes up
        c, u, e, h = B['cla' + S], B['ua' + S], B['fa' + S], B['ha' + S]
        P[c] = P[2] + R[2] @ (J[c] - J[2])
        tg = np.asarray(a['hand'], float)
        s0 = P[c] + R[2] @ (J[u] - J[c])
        lift = np.clip((tg - s0)[1] / 0.5, 0, 1) * 28.0
        fore = np.clip(-(tg - s0)[2] / 0.6, 0, 1) * 8.0
        R[c] = R[2] @ euler(0, sg * fore, -sg * lift)
        P[u] = P[c] + R[c] @ (J[u] - J[c])
        el, wr = ik(P[u], tg, np.linalg.norm(J[e] - J[u]), np.linalg.norm(J[h] - J[e]), a.get('pole', (sg * 0.5, -1, 0.35)))
        h0 = np.cross(J[e] - J[u], J[h] - J[e])
        h1 = bend(el - P[u], wr - el, np.cross(np.cross(h0, J[e] - J[u]), h0))
        R[u] = turn(J[e] - J[u], h0, el - P[u], h1)
        R[e] = turn(J[h] - J[e], h0, wr - el, h1)
        P[e], P[h] = el, wr
        if 'fingers' in a:
            d0 = b.J['fin' + S] - J[h]
            R[h] = turn(d0, b.J['ix' + S] - b.J['px' + S], a['fingers'], a['thumb'])
        else:
            R[h] = R[e]
    out = np.zeros((19, 3, 4))
    for i in range(19):
        out[i, :, :3] = R[i]
        out[i, :, 3] = P[i] - R[i] @ J[i]
    return out


def bend(a, c, back):
    x = np.cross(unit(a), unit(c))
    return x if np.linalg.norm(x) > 0.12 else np.cross(unit(a), back)


def ik(s, t, l1, l2, pole):
    d = t - s
    r = np.linalg.norm(d)
    m = min(max(r, abs(l1 - l2) + 0.02), (l1 + l2) * 0.995)
    d = d / max(r, 1e-9)
    t = s + d * m
    a = (m * m + l1 * l1 - l2 * l2) / (2 * m)
    p = np.asarray(pole, float)
    p = unit(p - d * (p @ d))
    return s + d * a + p * np.sqrt(max(l1 * l1 - a * a, 0)), t


def skin(M, v, W):
    vh = np.concatenate([v, np.ones((len(v), 1))], 1)
    return np.einsum('vb,bij,vj->vi', W, M, vh)


def skin_n(M, n, W):
    r = np.einsum('vb,bij,vj->vi', W, M[:, :, :3], n)
    return r / np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-9)

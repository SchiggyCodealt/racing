"""looks.py (v8.0): dressed people: body.py's bodies in clothes, with hair and hats made from the body's own surface.

A look is a dict (LOOKS); dress(look) gives its parts as fine meshes:
  [{part, v, q, n, W, uv}]   part: one of PARTS; a quad mesh in the rest pose with weights on the skeleton
The parts take their colours in the game (life_people.gdshaderinc), so that no two neighbours look the same.
"""
import numpy as np
from scipy import sparse
from scipy.spatial import cKDTree
from body import *

PARTS = ['skin', 'top', 'bottom', 'hair', 'hat', 'shoes', 'face', 'prop', 'strap', 'phone']
P = {n: i for i, n in enumerate(PARTS)}
# top: tee, polo, shirt (long sleeves), tank, dress, overall; bottom: shorts, trousers, skirt, none
LOOKS = [
    dict(id='m_cap', sex='male', race='caucasian', height=1.79, weight=-0.1, muscle=0.2, top='tee', bottom='shorts', hair='short', hat='cap'),
    dict(id='m_jeans', sex='male', race='caucasian', height=1.83, weight=-0.35, muscle=0.1, top='tee', bottom='trousers', hair='messy'),
    dict(id='m_belly', sex='male', race='caucasian', height=1.76, old=0.35, weight=0.75, muscle=-0.2, top='polo', bottom='shorts', hair='short', hat='cap'),
    dict(id='m_panama', sex='male', race='caucasian', height=1.75, old=0.65, weight=0.3, muscle=-0.3, top='shirt', bottom='trousers', hair='short', hat='panama'),
    dict(id='m_shirt', sex='male', race='caucasian', height=1.80, old=0.2, weight=0.1, muscle=0.0, top='shirt', bottom='trousers', hair='short', sleeve=1.05),
    dict(id='m_back', sex='male', race='african', height=1.82, weight=-0.1, muscle=0.5, top='tee', bottom='trousers', hair='short', hat='backcap'),
    dict(id='m_asian', sex='male', race='asian', height=1.72, weight=-0.2, muscle=0.0, top='polo', bottom='shorts', hair='messy'),
    dict(id='m_tank', sex='male', race='african', height=1.78, weight=0.0, muscle=0.4, top='tank', bottom='shorts', hair='curly'),
    dict(id='f_tank', sex='female', race='caucasian', height=1.68, weight=-0.3, muscle=0.0, cup=0.1, top='tank', bottom='shorts', hair='long'),
    dict(id='f_dress', sex='female', race='caucasian', height=1.70, weight=-0.35, muscle=0.0, cup=0.1, top='dress', bottom='none', hair='long', hat='sunhat'),
    dict(id='f_tail', sex='female', race='caucasian', height=1.66, old=0.2, weight=0.1, muscle=0.0, cup=0.3, top='tee', bottom='trousers', hair='tail', hat='cap'),
    dict(id='f_bun', sex='female', race='caucasian', height=1.64, weight=0.0, muscle=0.0, cup=0.2, top='tee', bottom='shorts', hair='bun'),
    dict(id='f_bob', sex='female', race='caucasian', height=1.62, old=0.6, weight=0.35, muscle=-0.3, cup=0.4, top='shirt', bottom='trousers', hair='bob', sleeve=1.2),
    dict(id='f_asian', sex='female', race='asian', height=1.61, weight=-0.4, muscle=0.0, top='tee', bottom='skirt', hair='long'),
    dict(id='f_curls', sex='female', race='african', height=1.67, weight=0.1, muscle=0.1, cup=0.3, top='tank', bottom='trousers', hair='curly'),
    dict(id='child', sex='male', race='caucasian', height=1.38, child=1.0, top='tee', bottom='shorts', hair='messy', hat='cap'),
    dict(id='mechanic', sex='male', race='caucasian', height=1.80, weight=-0.05, muscle=0.3, top='overall', bottom='trousers', hair='short', hat='cap'),
    dict(id='marshal', sex='male', race='caucasian', height=1.78, old=0.3, weight=0.25, muscle=0.0, top='overall', bottom='trousers', hair='short', hat='cap', stripes=True),
    dict(id='marshal_f', sex='female', race='caucasian', height=1.68, old=0.2, weight=0.0, muscle=0.0, cup=0.1, top='overall', bottom='trousers', hair='tail', hat='cap', stripes=True),
    dict(id='photo', sex='male', race='caucasian', height=1.79, old=0.25, weight=0.1, muscle=0.0, top='tee', bottom='trousers', hair='short', hat='cap', vest=True, camera=True),
]
SLEEVE = {'tee': 0.62, 'polo': 0.66, 'shirt': 1.88, 'tank': -0.12, 'dress': 0.05, 'overall': 1.9}
LEG = {'shorts': 0.90, 'trousers': 1.93, 'skirt': 0.7}


class Cloth:
    """Part of the body's surface, pushed out and pulled smooth like cloth over it."""

    def __init__(s, b, mask, off, smooth=8, sag=0.0, folds=0.0, fold_dir=(0, 1, 0), seed=0):
        q = b.q[mask]
        s.idx, inv = np.unique(q, return_inverse=True)
        s.q = inv.reshape(q.shape)
        p0 = b.v[s.idx]
        n = b.n[s.idx]
        m = len(p0)
        e = np.concatenate([s.q[:, [i, (i + 1) % 4]] for i in range(4)])
        e = e[e[:, 0] != e[:, 1]]
        A = sparse.coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (m, m)).tocsr()
        A.data[:] = 1
        # edges of the piece move only along the edge
        cnt = {}
        for a, c in e:
            k = (a, c) if a < c else (c, a)
            cnt[k] = cnt.get(k, 0) + 1
        rim = np.array([k for k, c in cnt.items() if c == 1])
        s.rim = np.zeros(m, bool)
        if len(rim):
            s.rim[rim.ravel()] = True
            R = sparse.coo_matrix((np.ones(len(rim) * 2), (np.r_[rim[:, 0], rim[:, 1]], np.r_[rim[:, 1], rim[:, 0]])), (m, m)).tocsr()
            A = sparse.diags((~s.rim).astype(float)) @ A + sparse.diags(s.rim.astype(float)) @ R
        D = sparse.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1))
        A = D @ A
        off = np.broadcast_to(np.asarray(off, float), (m,)) if np.ndim(off) == 0 or len(off) == m else off[s.idx]
        p = p0 + n * off[:, None]
        for i in range(smooth):
            p = p * 0.4 + (A @ p) * 0.6
            d = np.einsum('ij,ij->i', p - p0, n)
            p += n * np.maximum(off - d, 0)[:, None]
        if folds:
            rng = np.random.default_rng(seed)
            a = np.zeros(m)
            fd = np.asarray(fold_dir, float)
            for k in range(7):
                w = rng.normal(size=3) * (1 - 0.8 * np.abs(fd))
                w = w / np.linalg.norm(w) * rng.uniform(45, 95)
                a += np.sin(p @ w + rng.uniform(0, 6.3) + 2.0 * np.sin(p @ (rng.normal(size=3) * 14)))
            p += n * (a / 7 * 1.8 * folds)[:, None]
        s.v = p
        s.W = b.W[s.idx]
        s.A = A

    def part(s, name):
        return dict(part=name, v=s.v, q=s.q, n=vnormals(s.v, s.q), W=s.W)


def tube(rings, W, close=True):
    """Rings of equal length joined to a surface."""
    k = len(rings[0])
    v = np.concatenate(rings)
    q = []
    for r in range(len(rings) - 1):
        for i in range(k if close else k - 1):
            a, c = r * k + i, r * k + (i + 1) % k
            q.append([a, c, c + k, a + k])
    q = np.array(q)
    return v, q


def solid(name, v, q, bone):
    v = np.asarray(v, float)
    q = np.asarray(q)
    W = np.zeros((len(v), 19))
    W[:, B[bone]] = 1
    return dict(part=name, v=v, q=q, n=vnormals(v, q), W=W)


def ball(c, r, squash=(1, 1, 1), n=10, m=7):
    rings = []
    for i in range(m):
        a = np.pi * (i + 0.02) / (m - 1 + 0.04)
        t = np.arange(n) / n * 2 * np.pi
        rings.append(np.stack([np.sin(a) * np.cos(t), np.full(n, np.cos(a)), np.sin(a) * np.sin(t)], 1) * r * np.asarray(squash) + c)
    v, q = tube(rings, None)
    return v, q[:, ::-1] if vnormals(v, q)[n * 3] @ (v[n * 3] - c) < 0 else q


def box(c, sz, X=(1, 0, 0), Y=(0, 1, 0)):
    X, Y = unit(X), unit(Y)
    Z = np.cross(X, Y)
    v, q = [], []
    for ax, (a, e, f) in enumerate([(X, Y, Z), (Y, Z, X), (Z, X, Y)]):
        h = [np.array(sz)[[0, 1, 2]], np.array(sz)[[1, 2, 0]], np.array(sz)[[2, 0, 1]]][ax] / 2
        for g in (1, -1):
            k = len(v)
            for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                v.append(c + a * g * h[0] + e * u * h[1] * g + f * w * h[2])
            q.append([k, k + 1, k + 2, k + 3])
    return np.array(v), np.array(q)


def dress(L):
    b = Body(**{k: L[k] for k in ('sex', 'race', 'old', 'child', 'weight', 'muscle', 'cup', 'height') if k in L})
    J, v, W, q = b.J, b.v, b.W, b.q
    k = b.h / 1.75
    fe = L['sex'] == 'female'
    arm = {S: W[:, [B['ua' + S], B['fa' + S], B['ha' + S]]].sum(1) for S in 'LR'}
    leg = {S: W[:, [B['th' + S], B['sh' + S], B['fo' + S]]].sum(1) for S in 'LR'}
    A = {S: b.limb(S, ['ua', 'fa', 'ha', 'fin']) for S in 'LR'}
    G = {S: b.limb(S, ['th', 'sh', 'fo', 'toe']) for S in 'LR'}
    side = np.where(v[:, 0] < 0, 0, 1)
    a = np.where(side == 0, A['L'], A['R'])
    g = np.where(side == 0, G['L'], G['R'])
    armw = np.where(side == 0, arm['L'], arm['R'])
    legw = np.where(side == 0, leg['L'], leg['R'])
    headw = W[:, B['head']] + W[:, B['neck']]
    f = -(v[:, 2] - J['neck'][2])  # how far in front of the neck
    y = v[:, 1]
    hip = J['thL'][1]
    sel = lambda m: m[q].all(1)
    out = []
    covered = np.zeros(len(v), bool)
    top, bottom = L['top'], L['bottom']
    # ---- the upper body
    sl = L.get('sleeve', SLEEVE[top])
    neck = J['neck'][1] - 0.004 * k
    line = {'polo': 0.5, 'shirt': 0.62, 'tee': 0.55, 'tank': 0.9, 'dress': 0.85, 'overall': 0.25}[top]
    collar = {'polo': 0.02, 'shirt': 0.022, 'overall': 0.035, 'tank': -0.02, 'dress': -0.03}.get(top, 0.0) * k
    torso = (armw < 0.5) & (y > hip - 0.02) & (y + line * np.maximum(f, -0.03) < neck + 0.02 * k + collar)
    if top in ('tank', 'dress'):
        torso &= ~((np.abs(v[:, 0]) > 0.135 * k) & (y > J['uaL'][1] - 0.05 * k))
    sleeve = (armw >= 0.5) & (a < sl)
    hem = {'overall': hip - 0.02, 'dress': hip, 'shirt': hip - 0.055 * k, 'tank': hip - 0.02 * k}.get(top, hip - 0.045 * k)
    low = (legw >= 0.4) & (y > hem) & (armw < 0.3)
    mt = (torso | sleeve | (low & (y < hip + 0.2))) & (y > hem)
    slack = {'tank': 0.007, 'dress': 0.006, 'overall': 0.016, 'shirt': 0.014}.get(top, 0.012)
    off = np.full(len(v), slack * k)
    if top in ('tee', 'polo'):
        off += np.where(sleeve, 0.010 * np.clip(a / 0.6, 0, 1), 0) * k
    if top in ('shirt', 'overall'):
        off += np.where(sleeve, 0.004 + 0.004 * np.sin(a * 5) ** 2, 0) * k
    if top != 'dress':
        off += 0.012 * k * np.clip((hip + 0.16 * k - y) / (0.16 * k), 0, 1.2) * (armw < 0.3)
    c = Cloth(b, sel(mt), off, 26, folds=0.0035 * k, seed=len(L['id']) + int(b.h * 100), fold_dir=(0.2, 1, 0.2))
    out.append(c.part('top'))
    covered |= mt & ~_near_rim(b, mt, 2)
    if top == 'dress':
        out.append(_skirt(b, 'top', hip + 0.10 * k, J['shL'][1] + 0.02, 0.012, 0.030))
    elif bottom == 'skirt':
        out.append(_skirt(b, 'bottom', hip + 0.09 * k, J['shL'][1] + 0.09, 0.008, 0.025))
    # ---- the lower body
    if bottom in ('shorts', 'trousers'):
        le = LEG[bottom]
        mb = ((legw >= 0.35) & (g < le) | ((legw < 0.35) & (armw < 0.3) & (y < hip + 0.10 * k))) & (y < hip + 0.10 * k)
        # (the legs' outer hull: between the legs the cloth hangs a little free)
        o = np.full(len(v), (0.010 if fe else 0.014) * k)
        if bottom == 'shorts':
            o += 0.016 * k * np.clip(g / le, 0, 1)
        else:
            o += (0.010 if fe else 0.018) * k * np.clip((g - 0.5) / 1.0, 0, 1) + 0.006 * k * np.sin(g * 7) ** 2
        o = np.where((y > hem) & (y > hip - 0.03), 0.004 * k, o)
        c = Cloth(b, sel(mb), o, 10, folds=0.004 * k, seed=3 + int(b.h * 1000), fold_dir=(0, 0.2, 0))
        out.append(c.part('bottom'))
        covered |= mb & ~_near_rim(b, mb, 2)
    elif bottom == 'skirt' or top == 'dress':
        covered |= (y < hip + 0.03) & (y > hip - 0.06) & (armw < 0.3)
    # ---- shoes
    ms = (legw > 0.5) & (y < J['foL'][1] + 0.012 * k)
    o = np.where(y < 0.02 * k, 0.012, 0.007) * k
    c = Cloth(b, sel(ms), o, 14)
    c.v[:, 1] = np.maximum(c.v[:, 1], 0.0)
    out.append(c.part('shoes'))
    covered |= ms & ~_near_rim(b, ms, 1)
    # ---- the skin that shows
    vis = ~covered[q].any(1)
    face = (W[:, B['head']] > 0.5)[q].all(1)
    for name, m in (('skin', vis & ~face), ('face', vis & face)):
        idx, inv = np.unique(q[m], return_inverse=True)
        out.append(dict(part=name, v=v[idx], q=inv.reshape(-1, 4), n=b.n[idx], W=W[idx], cut=(name == 'skin')))
    out += _head(b, L, k)
    if L.get('stripes'):
        out += _stripes(b, out, k, armw, legw, a, g)
    if L.get('vest'):
        mv = (armw < 0.25) & (y > hip - 0.03) & (y + 0.55 * np.maximum(f, -0.03) < neck - 0.015) & (np.abs(v[:, 0]) < 0.165 * k)
        out.append(Cloth(b, sel(mv), 0.028 * k, 20, folds=0.002, seed=9).part('hat' if False else 'strap'))
    # ---- things in the hands: a telephone (shown only in the filming clips), a camera
    h, ix, fi = J['haR'], J['ixR'], J['finR']
    d = unit(fi - h)
    th = unit(ix - J['pxR'] - d * ((ix - J['pxR']) @ d))
    nn = np.cross(d, th)
    nn = nn if nn @ (J['pelvis'] - h) > 0 else -nn
    pc = h + d * 0.115 * k + nn * 0.03 + th * 0.02
    if L.get('camera'):
        hl, ixl, fl = J['haL'], J['ixL'], J['finL']
        pv, pq = box(pc + nn * 0.05, (0.13, 0.095, 0.07), np.cross(d, th), d)
        out.append(solid('prop', pv, pq, 'haR'))
        # (th points at the eye when the camera is up: the lens looks the other way)
        r = [pc + nn * 0.05 - th * z + (np.cross(d, th) * np.cos(t)[:, None] + d * np.sin(t)[:, None]) * rr for z, rr in ((0.02, 0.036), (0.12, 0.036), (0.13, 0.048), (0.25, 0.050), (0.25, 0.02)) for t in [np.arange(8) / 8 * 2 * np.pi]]
        pv, pq = tube(r, None)
        out.append(solid('prop', pv, pq, 'haR'))
    else:
        pv, pq = box(pc, (0.075, 0.150, 0.010), th, np.cross(nn, th))
        out.append(solid('phone', pv, pq, 'haR'))
    b.hand = pc
    b.grip = th
    return b, out


def _near_rim(b, m, n):
    """The vertices of mask m within n steps of its edge."""
    q = b.q
    o = ~m
    for i in range(n):
        t = o[q].any(1)
        o = o.copy()
        o[q[t]] = True
    return o & m


def _skirt(b, part, y0, y1, slack, flare):
    """A skirt from the waist (y0) to y1, hanging free: rings round both legs."""
    J, v = b.J, b.v
    sk = np.unique(b.q)
    p = v[sk]
    arm = b.W[sk][:, [B[x] for x in ('uaL', 'faL', 'haL', 'uaR', 'faR', 'haR')]].sum(1)
    p = p[arm < 0.2]
    n = 28
    th = np.arange(n) / n * 2 * np.pi
    rings, rad = [], np.zeros(n)
    rows = 12
    for r in range(rows):
        t = r / (rows - 1)
        y = y0 + (y1 - y0) * t
        s = p[np.abs(p[:, 1] - y) < 0.02]
        c = np.array([0, y, J['pelvis'][2] - 0.01])
        d = np.stack([np.cos(th), np.zeros(n), np.sin(th)], 1)
        sup = ((s - c) @ d.T).max(0) + slack
        # (the support function of an ellipse, taken as its radius: a little wide, as cloth is)
        rad = np.maximum(sup, rad * 0.985)
        w = rad + flare * t * (1 + 0.35 * np.sin(th * 7 + 0.7)) * 1.2
        rings.append(c + d * w[:, None])
    vv, q = tube(rings, None)
    if vnormals(vv, q)[n * 2] @ (vv[n * 2] - np.array([0, vv[n * 2][1], J['pelvis'][2]])) < 0:
        q = q[:, ::-1]
    W = np.zeros((len(vv), 19))
    y = vv[:, 1]
    down = np.clip((J['thL'][1] + 0.05 - y) / 0.12, 0, 1)
    l = np.clip(0.5 - vv[:, 0] / 0.16, 0, 1)
    kn = np.clip((J['shL'][1] + 0.10 - y) / 0.2, 0, 0.6) * down
    W[:, B['pelvis']] = 1 - down
    W[:, B['thL']] = (down - kn) * l
    W[:, B['thR']] = (down - kn) * (1 - l)
    W[:, B['shL']] = kn * l
    W[:, B['shR']] = kn * (1 - l)
    return dict(part=part, v=vv, q=q, n=vnormals(vv, q), W=W)


def _head(b, L, k):
    """Hair and hat."""
    J, v, W, q = b.J, b.v, b.W, b.q
    out = []
    H = J['head']
    sk = np.unique(q)
    hk = (v[sk, 1].max() - H[1]) / 0.152  # this head against the base one
    u = (v[:, 1] - H[1]) / hk * 10
    f = -(v[:, 2] - H[2]) / hk * 10
    x = np.abs(v[:, 0]) / hk * 10
    head = W[:, B['head']] > 0.5
    line = np.interp(f, [-0.6, -0.1, 0.05, 0.32, 0.42, 0.72, 0.8], [-0.22, -0.12, 0.62, 0.62, 0.42, 0.72, 0.98])
    ear = (x > 0.66) & (f > -0.25) & (f < 0.42) & (u < 0.62)
    hair = head & (u > line) & ~ear
    style = L['hair']
    hat = L.get('hat')
    rng = np.random.default_rng(int(b.h * 1000))
    thick = {'short': 0.007, 'messy': 0.017, 'curly': 0.034, 'long': 0.014, 'tail': 0.008, 'bun': 0.008, 'bob': 0.018}[style] * hk
    o = thick * (0.45 + 0.75 * np.clip((u - 0.3) / 1.0, 0, 1))
    if style == 'messy':
        o = o * (0.8 + 0.45 * np.sin(v @ [90, 30, 40]) * np.sin(v @ [20, 50, -85]))
    if style == 'curly':
        o = thick * (0.8 + 0.2 * np.sin(v @ [170, 60, 80]) * np.sin(v @ [60, 150, -120]))
    if hat:
        o = np.minimum(o, 0.007 * hk)
    c = Cloth(b, hair[q].all(1), o, 5 if style != 'curly' else 2)
    out.append(c.part('hair'))
    if style in ('long', 'bob'):
        end = H[1] - (0.115 if style == 'bob' else 0.30) * hk
        n = 15
        rings = []
        for y in np.linspace(H[1] + 0.085 * hk, end, 9):
            t = (H[1] + 0.085 * hk - y) / hk
            p = v[sk]
            s = p[(np.abs(p[:, 1] - max(y, H[1] - 0.02)) < 0.012) & head[sk]]
            back = s[:, 2].max()
            wide = np.abs(s[:, 0]).max() * (1.02 if style == 'bob' else 1.0 - 0.18 * np.clip(t / 0.35, 0, 1)) + 0.012 + (0.02 if style == 'bob' else 0)
            zc = H[2] + 0.005
            deep = back - zc + 0.02 + 0.035 * np.clip(t - 0.16, 0, 1) * 0 + (0.012 if style == 'bob' else 0)
            # (below the neck the hair lies on the back)
            if y < J['neck'][1] + 0.04:
                deep = max(deep, v[sk][np.abs(v[sk][:, 1] - y) < 0.015][:, 2].max() - zc + 0.016)
            ang = np.linspace(-0.62 if style == 'bob' else -0.42, np.pi + (0.62 if style == 'bob' else 0.42), n)
            rings.append(np.stack([np.cos(ang) * wide, np.full(n, y), zc + np.sin(ang) * np.where(np.sin(ang) > 0, deep, wide * 0.9)], 1) + rng.normal(0, 0.003, (n, 3)))
        vv, qq = tube(rings, None, close=False)
        if vnormals(vv, qq)[7][2] < 0:
            qq = qq[:, ::-1]
        r = solid('hair', vv, qq, 'head')
        lo = np.clip((J['neck'][1] + 0.05 - vv[:, 1]) / 0.12, 0, 1) * 0.8
        r['W'][:, B['head']] = 1 - lo
        r['W'][:, B['chest']] = lo
        out.append(r)
    top = H + np.array([0, 0.152 * hk, 0])
    if style == 'bun':
        out.append(solid('hair', *ball(H + np.array([0, 0.125, 0.105]) * hk, 0.036 * hk, (1.1, 0.9, 1)), 'head'))
    if style == 'tail':
        r = [H + np.array([0, 0.09 - 0.022 * i - 0.012 * i * i * 0.35, 0.085 + 0.05 * np.sin(min(i, 5) * 0.5)]) * hk + np.stack([np.cos(t), np.zeros(6), np.sin(t)], 1) * w for i, w in enumerate([0.008, 0.02, 0.026, 0.024, 0.018, 0.004]) for t in [np.arange(6) / 6 * 2 * np.pi]]
        vv, qq = tube(r, None)
        qq = qq[:, ::-1] if vnormals(vv, qq)[13] @ (vv[13] - vv[12:18].mean(0)) < 0 else qq
        out.append(solid('hair', vv, qq, 'head'))
    if hat:
        lift = 0.62 if hat == 'backcap' else 0.70
        crown = head & (u > lift + 0.10 * np.clip(f, -1, 1) * (0 if hat in ('panama', 'sunhat') else 1))
        up = np.clip((u - 0.8) / 0.7, 0, 1)
        o = (0.013 + (0.024 if hat in ('panama',) else 0.014) * up) * hk
        c = Cloth(b, crown[q].all(1), o, 14)
        if hat == 'panama':  # flat top with a dent
            c.v[:, 1] = np.minimum(c.v[:, 1], top[1] + 0.028 * hk - 0.012 * np.clip(1 - np.abs(c.v[:, 0]) / 0.03, 0, 1))
        out.append(c.part('hat'))
        rim = c.v[c.rim]
        cen = rim.mean(0)
        n = 24
        ang = np.arange(n) / n * 2 * np.pi
        ra = np.arctan2(-(rim[:, 2] - cen[2]), rim[:, 0] - cen[0])
        rr = np.hypot(rim[:, 0] - cen[0], rim[:, 2] - cen[2])
        order = np.argsort(ra)
        rad = np.interp(ang, np.r_[ra[order] - 2 * np.pi, ra[order], ra[order] + 2 * np.pi] % 1e9, np.tile(rr[order], 3)) if False else np.array([rr[np.argsort(np.abs((ra - z + np.pi) % (2 * np.pi) - np.pi))[:3]].mean() for z in ang])
        hy = np.array([rim[np.argsort(np.abs((ra - z + np.pi) % (2 * np.pi) - np.pi))[:3], 1].mean() for z in ang])
        D = np.stack([np.cos(ang), np.zeros(n), -np.sin(ang)], 1)
        ctr = np.array([cen[0], 0, cen[2]])
        if hat in ('panama', 'sunhat'):
            wd = 0.062 if hat == 'panama' else 0.105
            rings = [ctr + D * (rad - 0.004)[:, None] + UP * (hy + 0.012)[:, None], ctr + D * (rad + wd * 0.5)[:, None] + UP * (hy + 0.004)[:, None],
                     ctr + D * (rad + wd)[:, None] + UP * (hy - (0.006 if hat == 'panama' else 0.03) + 0.008 * np.sin(3 * ang + 1))[:, None]]
            vv, qq = tube(rings, None)
        else:
            sg = 1.0 if hat == 'cap' else -1.0
            t = np.linspace(-1.05, 1.05, 9)
            base = np.arcsin(sg) + t
            r0 = np.array([np.interp(z % (2 * np.pi), ang, rad, period=2 * np.pi) for z in base])
            y0 = np.array([np.interp(z % (2 * np.pi), ang, hy, period=2 * np.pi) for z in base])
            DD = np.stack([np.cos(base), np.zeros(9), -np.sin(base)], 1)
            ln = 0.068 * hk * np.sqrt(np.clip(1 - (t / 1.1) ** 2, 0, 1))
            rings = [ctr + DD * (r0 - 0.006 + ln * z)[:, None] + UP * (y0 + 0.010 - 0.014 * z * z - 0.012 * z * (t / 1.05) ** 2)[:, None] for z in (0, 0.5, 1.0)]
            vv, qq = tube(rings, None, close=False)
        if vnormals(vv, qq)[len(rings[0])][1] < 0:
            qq = qq[:, ::-1]
        out.append(solid('hat', vv, qq, 'head'))
    return out


def _stripes(b, parts, k, armw, legw, a, g):
    """Reflecting bands on an overall: strips of the cloth pushed out a little."""
    out = []
    for p in [p for p in parts if p['part'] in ('top', 'bottom')]:
        v, q = p['v'], p['q']
        t = cKDTree(b.v[np.unique(b.q)])
        i = np.unique(b.q)[t.query(v)[1]]
        c = v[q].mean(1)
        ci = i[q]
        yy = c[:, 1]
        if p['part'] == 'top':
            m = (armw[ci].mean(1) < 0.4) & (np.abs(yy - (b.J['thL'][1] + 0.17 * k)) < 0.028)
            m |= (armw[ci].mean(1) > 0.6) & (np.abs(a[ci].mean(1) - 1.25) < 0.10)
        else:
            m = np.abs(g[ci].mean(1) - 1.35) < 0.07
        idx, inv = np.unique(q[m], return_inverse=True)
        out.append(dict(part='strap', v=v[idx] + p['n'][idx] * 0.004, q=inv.reshape(-1, 4), n=p['n'][idx], W=p['W'][idx], band=True))
    return out

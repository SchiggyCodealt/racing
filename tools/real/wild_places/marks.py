"""marks.py (v8.2): the landmarks: what one remembers of a track. Fronts towards +z (the road).
   /opt/bpyenv/bin/python tools/real/wild_places/marks.py [name ...]        (then pack.gd)"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, cross, mix, norm, sub  # noqa: E402,F401
from houses import CREAM, FOOT, WHITE, balcony, front, porch, roof_z, rounded, shell, spread, vigas  # noqa: E402

mul = K.mul
STEEL, RUSTY = (0.62, 0.64, 0.66), (0.95, 0.9, 0.85)


def circle(r, n, a0=0.0, cx=0.0, cz=0.0):
    """a ring of n points, its outside to the right of a -> b (as the kit wants it)"""
    return [(cx + r * math.cos(a0 - 2 * math.pi * j / n), cz + r * math.sin(a0 - 2 * math.pi * j / n)) for j in range(n)]


def cone(m, c, r, h, n, layer, tint=W, flare=0.0, a0=0.0):
    """a spire; flare: how much its foot spreads"""
    P = [(r * (1 + flare), 0), (r * 0.80, h * 0.13), (r * 0.42, h * 0.5), (0.0, h)] if flare else [(r, 0), (0.0, h)]
    m.lathe(c, P, n, layer, tint, False, a0)


def lattice(m, a, b, w0, w1, n, r=0.05, layer='paint', tint=STEEL, sides=4, brace=True, near_brace=False):
    """a tapering tower of angles: legs, rungs and crossed braces between a (foot) and b (top), w = its width"""
    def corner(t, k):
        w = (w0 + (w1 - w0) * t) / 2 * (1.0 if sides == 4 else 1.15)
        an = 2 * math.pi * k / sides + (math.pi / 4 if sides == 4 else math.pi / 2)
        f = math.sqrt(2) if sides == 4 else 1.0
        return (a[0] + (b[0] - a[0]) * t + w * f * math.cos(an), a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t + w * f * math.sin(an))
    for k in range(sides):
        for i in range(0, n, max(1, n // 4)):
            m.tube(corner(i / n, k), corner(min(1.0, (i + max(1, n // 4)) / n), k), r, layer, tint, 4)
        for i in range(n):
            t0, t1 = i / n, (i + 1) / n
            m.tube(corner(t1, k), corner(t1, (k + 1) % sides), r * 0.6, layer, tint, 3)
            if brace:
                p, q = corner(t0, k if i % 2 else (k + 1) % sides), corner(t1, (k + 1) % sides if i % 2 else k)
                m.tube(p, q, r * 0.55, layer, tint, 3)
    return corner


# ---- 1: the Alpine chapel ------------------------------------------------------------------------------------------------------
def chapel():
    m = M('chapel')
    L, D = 6.4, 10.0
    wh, trim = ('plaster', (1.16, 1.15, 1.10)), ('ashlar', (1.4, 1.32, 1.2))
    door = dict(u=L / 2, v=0, w=1.5, h=2.7, kind='door', arch=True, leaf=('door', (0.75, 0.8, 0.75)), dep=0.4, trim=(*trim, 0.2))
    win = dict(v=1.8, w=0.9, h=2.4, arch=True, frame=(0.5, 0.5, 0.48), cell=2, dep=0.35)
    y = shell(m, L, D, [(4.6, *wh)], {(0, 'f'): [door], (0, 'l'): spread(D, 3, None, 1.0, **win), (0, 'r'): spread(D, 3, None, 1.0, **win)}, ('rubble', W), y0=0.45,
              gable=(3.9, *wh, 'z', [dict(u=L / 2, v=0.6, w=1.0, h=1.0, frame=(0.5, 0.5, 0.48), cell=1, dep=0.3)]))
    sl = ('slate', (0.86, 0.80, 0.76))
    roof_z(m, L, D, y, 3.9, 0.45, 0.35, *sl, th=0.14, edge=('beam', (0.6, 0.45, 0.35)), rafters=0.9, ridge=sl, snow=0.32)
    with m.push((0, 0, -D / 2)):                 # the apse
        R = [(2.4 * math.cos(math.radians(a)), -2.4 * math.sin(math.radians(a))) for a in range(0, 181, 30)]
        for a, b in zip(R, R[1:]):
            with m.wall(a, b, 0):
                m.poly([(0, FOOT, 0), (m.L, FOOT, 0), (m.L, 4.3, 0), (0, 4.3, 0)], *wh)
            m.poly([(a[0] * 1.12, 4.25, a[1] * 1.12), (b[0] * 1.12, 4.25, b[1] * 1.12), (0, 6.4, 0)], *sl)
    m.hit(-2.2, 2.2, -D / 2 - 2.3, -D / 2, 7)
    with m.push((L / 2 + 1.55, 0, D / 2 - 2.6)):  # the bell tower beside it
        s = 3.3
        lou = dict(v=0.7, w=1.1, h=1.9, kind='dark', arch=True, leaf='oldwood', dep=0.35)
        ops = {(2, k): [dict(lou, u=s / 2)] for k in 'frbl'}
        ops[(0, 'f')] = [dict(u=s / 2, v=0, w=1.0, h=2.1, kind='door', arch=True, dep=0.35, leaf=('oldwood', W))]
        ops[(1, 'f')] = [dict(u=s / 2, v=1.5, w=0.4, h=1.1, kind='dark', dep=0.3)]
        y2 = shell(m, s, s, [(4.6, *wh), (5.0, *wh), (3.4, *wh)], ops, ('rubble', W), y0=0.45)
        for yy in (5.0, 10.0):
            m.sweep([(-s / 2, s / 2), (s / 2, s / 2), (s / 2, -s / 2), (-s / 2, -s / 2)], yy, [(0, 0), (0.12, 0.06), (0.12, 0.18), (0, 0.24)], *trim)
        for i, a in enumerate(('f', 'r', 'l')):  # clocks
            with m.yaw((0, 9.0, 0), [0, -90, 90][i]):
                q = [(-0.75, -0.75, s / 2 + 0.03), (0.75, -0.75, s / 2 + 0.03), (0.75, 0.75, s / 2 + 0.03), (-0.75, 0.75, s / 2 + 0.03)]
                m.poly(q, 'signs', W, [(0.004, 0.996), (0.246, 0.996), (0.246, 0.754), (0.004, 0.754)])
        m.sweep([(-s / 2, s / 2), (s / 2, s / 2), (s / 2, -s / 2), (-s / 2, -s / 2)], y2 - 0.05, [(0, 0), (0.3, 0.12), (0.3, 0.24), (0, 0.26)], *trim)
        r = s / 2 * 1.38
        m.lathe((0, y2 + 0.18, 0), [(r * 1.12, 0), (r * 0.80, 0.9), (r * 0.62, 2.0), (r * 0.30, 5.4), (0.05, 9.2)], 8, *sl, smooth=False, a0=math.pi / 8)
        with m.on('snow'):
            m.lathe((0, y2 + 0.26, 0), [(r * 1.14, 0), (r * 0.82, 0.95), (r * 0.64, 2.0), (r * 0.40, 4.0)], 8, 'snow', a0=math.pi / 8)
        m.tube((0, y2 + 9.3, 0), (0, y2 + 11.0, 0), 0.05, 'paint', (0.9, 0.7, 0.25), 5)
        m.tube((-0.45, y2 + 10.4, 0), (0.45, y2 + 10.4, 0), 0.05, 'paint', (0.9, 0.7, 0.25), 5)
        m.lathe((0, y2 + 9.1, 0), [(0, 0), (0.22, 0.2), (0, 0.42)], 8, 'paint', (0.9, 0.7, 0.25))
        with m.near():
            m.lathe((0, 11.2, 0), [(0.55, 0), (0.42, 0.25), (0.32, 0.7), (0.12, 0.9), (0, 0.95)], 9, 'paint', (0.5, 0.4, 0.22))
    m.steps(-1.4, 1.4, D / 2 + 0.05, 0.45, 3, 0.36, 'ashlar', (1.3, 1.25, 1.15))
    m.lamp((1.25, 2.6, D / 2 + 0.3))
    # the churchyard: a low wall, a gate, crosses
    r = random.Random(3)
    P = [(-9.5, 8), (-9.5, -9), (9.5, -9), (9.5, 8)]
    for a, b in zip(P, P[1:]):
        m.box(min(a[0], b[0]) - 0.22, max(a[0], b[0]) + 0.22, FOOT, 0.95, min(a[1], b[1]) - 0.22, max(a[1], b[1]) + 0.22, 'rubble', W, 'd')
    for x0, x1 in ((-9.5, -1.6), (1.6, 9.5)):
        m.box(x0, x1, FOOT, 0.95, 7.78, 8.22, 'rubble', W, 'd')
        m.hit(x0, x1, 7.7, 8.3, 1)
    m.hit(-9.8, -9.2, -9, 8, 1)
    m.hit(9.2, 9.8, -9, 8, 1)
    m.hit(-9.5, 9.5, -9.3, -8.7, 1)
    for x in (-1.6, 1.6):
        m.box(x - 0.3, x + 0.3, FOOT, 1.7, 7.7, 8.3, *trim, 'd')
    with m.near():
        for i in range(14):
            x, z = -8.2 + (i % 5) * 1.25, -6.5 + (i // 5) * 3.6 + r.uniform(-0.3, 0.3)
            if i % 3:
                m.box(x - 0.05, x + 0.05, -0.2, 1.15, z - 0.05, z + 0.05, 'paint', (0.12, 0.12, 0.13), 'd')
                m.box(x - 0.3, x + 0.3, 0.75, 0.84, z - 0.04, z + 0.04, 'paint', (0.12, 0.12, 0.13), '')
            else:
                m.box(x - 0.3, x + 0.3, -0.2, 0.85, z - 0.08, z + 0.08, *trim, 'd')
            m.box(x - 0.35, x + 0.35, -0.2, 0.16, z + 0.1, z + 1.7, 'drystone', W, 'd')
    return m


# ---- 2: the cable car ------------------------------------------------------------------------------------------------------------
def cablecar():
    """the valley station: concrete and larch, its open mouth looks up the slope (-z), the entrance to the road"""
    m = M('cablecar')
    con, wood = ('concrete', (0.95, 0.95, 0.95)), (0.58, 0.40, 0.27)
    g = dict(v=0.1, w=2.2, h=2.5, frame=(0.22, 0.22, 0.24), cell=3, dep=0.18)
    door = dict(g, kind='door', leaf=('paint', (0.25, 0.27, 0.3)), pane=True, w=1.8, h=2.3)
    L, D = 16.0, 14.0
    fo = [dict(g, u=1.7), dict(g, u=4.5), dict(door, u=7.2), dict(door, u=9.3), dict(g, u=12.0), dict(g, u=14.6)]
    shell(m, L, D, [(3.4, *con)], {(0, 'f'): fo, (0, 'r'): spread(D, 3, None, v=1.0, w=1.6, h=1.3, frame=(0.22, 0.22, 0.24), cell=3)}, ('concrete', (0.8, 0.8, 0.8)), y0=0.2)
    y1, H = 3.6, 6.6
    # the hall above: boards, a band of glass, open to the back
    w2 = dict(v=1.4, w=2.35, h=2.6, frame=(0.24, 0.22, 0.2), cell=3, dep=0.15)
    X, Z = L / 2 + 0.4, D / 2 + 0.6
    for a, b, o in (((-X, Z), (X, Z), spread(2 * X, 6, None, 0.4, **w2)), ((X, Z), (X, -Z), spread(2 * Z, 3, None, 0.6, **w2)), ((-X, -Z), (-X, Z), spread(2 * Z, 3, None, 0.6, **w2))):
        with m.wall(a, b, y1):
            m.panel(m.L, 0, H, o, 'vboard', wood)
    m.box(-X, X, y1 - 0.3, y1, -Z, Z, *con, '')
    m.box(-X, X, y1 + 0.02, y1 + 0.06, -Z, Z, 'concrete', (0.55, 0.55, 0.55), 'd')
    for sx in (-1, 1):                            # the inside of the walls
        m.poly([(sx * (X - 0.25), y1, -Z * sx), (sx * (X - 0.25), y1, Z * sx), (sx * (X - 0.25), y1 + H, Z * sx), (sx * (X - 0.25), y1 + H, -Z * sx)], 'vboard', mul(wood, 0.6))
    m.poly([(X, y1, Z - 0.3), (-X, y1, Z - 0.3), (-X, y1 + H, Z - 0.3), (X, y1 + H, Z - 0.3)], 'vboard', mul(wood, 0.6))
    for x in (-X + 0.2, 0, X - 0.2):              # the gate of the mouth
        m.box(x - 0.35, x + 0.35, FOOT, y1 + H, -Z - 0.1, -Z + 0.8, *con, 'd')
    # a roof that rises towards the mountain
    a, b, c, d = (-X - 1.0, y1 + H + 0.1, Z + 1.4), (X + 1.0, y1 + H + 0.1, Z + 1.4), (X + 1.0, y1 + H + 2.7, -Z - 2.6), (-X - 1.0, y1 + H + 2.7, -Z - 2.6)
    m.slab(a, b, c, d, 0.35, 'paint', (0.42, 0.44, 0.46), under=('boards', (0.95, 0.75, 0.55)), edge=('paint', (0.30, 0.31, 0.33)))
    with m.on('snow'):
        up = lambda q: (q[0] * 0.985, q[1] + 0.34, q[2] * 0.985)  # noqa: E731
        m.slab(up(a), up(b), up(c), up(d), 0.34, 'snow', W, under=('snow', W), edge=('snow', W))
    for sx in (-1, 1):
        with m.wall((sx * X, Z) if sx > 0 else (sx * X, -Z), (sx * X, -Z) if sx > 0 else (sx * X, Z), y1 + H):
            q = [(0, 0, 0), (m.L, 0, 0), (m.L, 2.3, 0), (0, 0.35, 0)] if sx > 0 else [(0, 0, 0), (m.L, 0, 0), (m.L, 0.35, 0), (0, 2.3, 0)]
            m.poly(q, 'vboard', mul(wood, 0.9))
    # the big wheels inside, the rails for the cabins
    for sx in (-1, 1):
        for q in (0.12, -0.12):
            m.lathe((sx * 4.0, y1 + H - 1.0 + q, -Z + 3.0), [(1.75, -0.06), (1.85, 0), (1.75, 0.06)], 18, 'paint', (0.75, 0.16, 0.12))
        m.box(sx * 4.0 - 0.2, sx * 4.0 + 0.2, y1 + H - 1.0, y1 + H + 1.4, -Z + 2.8, -Z + 3.2, 'paint', (0.3, 0.31, 0.33), '')
        m.tube((sx * 4.0, y1 + H - 0.75, -Z - 1.5), (sx * 4.0, y1 + H - 0.9, Z - 2), 0.09, 'paint', (0.2, 0.2, 0.2), 6)
    # stairs up to the hall, a balcony, the sign
    for i in range(18):
        m.box(-X - 2.0, -X - 0.1, FOOT if i == 0 else 0.2 * i - 0.1, 0.2 + 0.19 * (i + 1), Z - 1.2 - i * 0.3, Z - 0.9 - i * 0.3, *con, 'd')
    m.tube((-X - 1.95, 1.3, Z - 1.0), (-X - 1.95, 4.7, Z - 6.3), 0.04, 'paint', STEEL, 5)
    with m.near():
        for i in range(0, 18, 3):
            m.tube((-X - 1.95, 0.3 + 0.19 * i, Z - 1.0 - i * 0.3), (-X - 1.95, 1.35 + 0.19 * i, Z - 1.0 - i * 0.3), 0.03, 'paint', STEEL, 4)
    with m.push((0, y1 + 4.5, Z)):
        m.box(-3.4, 3.4, 0.2, 1.7, 0.05, 0.22, 'paint', (0.70, 0.10, 0.10), 'b')
        m.poly([(-2.6, 0.38, 0.24), (2.6, 0.38, 0.24), (2.6, 1.52, 0.24), (-2.6, 1.52, 0.24)], 'signs', W, [(0.504, 0.497), (0.996, 0.497), (0.996, 0.378), (0.504, 0.378)])
    for x in (-5.4, 1.1, 5.4):
        m.lamp((x, 3.1, D / 2 + 0.25))
    m.solid['box'] = []
    m.hit(-X - 2, X, -Z, Z, 12)
    m.info['cable'] = [[-4.0, round(y1 + H - 0.75, 2), round(-Z - 1.0, 2)], [4.0, round(y1 + H - 0.75, 2), round(-Z - 1.0, 2)]]
    return m


def cable_pylon():
    m = M('cable_pylon')
    H = 17.0
    lattice(m, (0, -2, 0), (0, H, 0), 3.4, 1.5, 9, 0.11, 'paint', (0.62, 0.66, 0.64))
    m.box(-2.3, 2.3, -3.2, 0.35, -2.3, 2.3, 'concrete', W, 'd')
    m.box(-5.0, 5.0, H, H + 0.35, -0.35, 0.35, 'paint', (0.62, 0.66, 0.64), '')
    for s in (-1, 1):
        m.tube((s * 0.7, H - 2.6, 0), (s * 4.6, H, 0), 0.09, 'paint', (0.62, 0.66, 0.64), 4)
        m.box(s * 4.0 - 0.12, s * 4.0 + 0.12, H - 0.45, H + 0.02, -1.5, 1.5, 'paint', (0.3, 0.3, 0.32), '')
        for i in range(5):
            with m.near():
                m.lathe((s * 4.0, H - 0.4, -1.2 + i * 0.6), [(0.0, -0.08), (0.22, -0.08), (0.22, 0.08), (0, 0.08)], 8, 'paint', (0.15, 0.15, 0.15))
    with m.near():
        for i in range(int(H / 0.5)):
            m.tube((-0.25, i * 0.5, 1.2 - i * 0.035), (0.25, i * 0.5, 1.2 - i * 0.035), 0.02, 'paint', STEEL, 3)
    m.hit(-2.3, 2.3, -2.3, 2.3, H)
    m.info['cable'] = [[-4.0, H - 0.5, 0.0], [4.0, H - 0.5, 0.0]]
    return m


def cable_cabin():
    """hangs from the rope at its zero"""
    m = M('cable_cabin')
    red = (0.78, 0.12, 0.09)
    m.box(-0.10, 0.10, -3.0, -0.1, -0.10, 0.10, 'paint', (0.3, 0.31, 0.33), '')
    m.box(-0.18, 0.18, -0.35, 0.05, -1.3, 1.3, 'paint', (0.25, 0.26, 0.28), '')
    for z in (-1.0, -0.35, 0.35, 1.0):
        m.lathe((0.0, 0.0, z), [(0, -0.07), (0.16, -0.07), (0.16, 0.07), (0, 0.07)], 8, 'paint', (0.12, 0.12, 0.12))
    X, Z, y0, y1 = 1.25, 1.9, -5.6, -3.1
    c = 0.35
    R = [(-X, Z - c), (-X + c, Z), (X - c, Z), (X, Z - c), (X, -Z + c), (X - c, -Z), (-X + c, -Z), (-X, -Z + c)]
    E = [(x * 0.90, z * 0.93) for x, z in R]
    m.loft([[(x, y0, z) for x, z in E], [(x, y0 + 0.3, z) for x, z in R], [(x, y0 + 1.05, z) for x, z in R]], 'paint', red, False)
    m.loft([[(x, y1 - 0.45, z) for x, z in R], [(x, y1 - 0.12, z) for x, z in R], [(x, y1, z) for x, z in E]], 'paint', (1.15, 1.13, 1.08), False)
    m.flat(E, y1, 'paint', (1.0, 1.0, 1.0))
    m.flat(E, y0, 'paint', (0.3, 0.3, 0.3), down=True)
    m.loft([[(x * 0.985, y0 + 1.05, z * 0.985) for x, z in R], [(x * 0.985, y1 - 0.45, z * 0.985) for x, z in R]], 'paint', (0.5, 0.6, 0.65), False) if False else None
    for i in range(8):
        a, b = R[i], R[(i + 1) % 8]
        with m.lit(0.9):
            m.poly([(a[0] * 0.985, y0 + 1.05, a[1] * 0.985), (b[0] * 0.985, y0 + 1.05, b[1] * 0.985), (b[0] * 0.985, y1 - 0.45, b[1] * 0.985), (a[0] * 0.985, y1 - 0.45, a[1] * 0.985)], 'win', (0.3, 0.3, 0.3), [(0.55, 0.45), (0.70, 0.45), (0.70, 0.30), (0.55, 0.30)])
        m.beam((a[0], y0 + 1.0, a[1]), (a[0], y1 - 0.4, a[1]), 0.07, 0.07, 'paint', (1.1, 1.1, 1.05))
    return m


# ---- 3: the old filling station -----------------------------------------------------------------------------------------------------
def fuel():
    m = M('fuel')
    wh, teal, red = ('plaster', (1.10, 1.04, 0.92)), (0.28, 0.56, 0.54), (0.80, 0.16, 0.10)
    L, D = 13.0, 7.0
    shop = dict(v=0.55, w=2.5, h=1.75, frame=(0.5, 0.52, 0.5), cell=3, dep=0.12)
    big = dict(v=0, w=3.0, h=2.9, kind='barn', leaf=('vboard', (0.72, 0.86, 0.82)), dep=0.2, frame=(0.4, 0.45, 0.45))
    with m.push((0, 0, -7.5)):
        y = shell(m, L, D, [(3.6, *wh)], {(0, 'f'): [dict(shop, u=1.7), dict(u=4.1, v=0, w=1.1, h=2.25, kind='door', leaf=('paint', mul(teal, 1.2)), pane=True, frame=(0.5, 0.52, 0.5), dep=0.12), dict(shop, u=5.9, w=1.7), dict(big, u=8.7), dict(big, u=11.6, w=2.4)],
                                          (0, 'r'): spread(D, 2, None, v=1.6, w=1.0, h=0.8, frame=(0.5, 0.5, 0.5), cell=3)}, ('concrete', W), y0=0.15)
        m.box(-L / 2 - 0.1, L / 2 + 0.1, y - 0.05, y + 0.65, -D / 2 - 0.1, D / 2 + 0.1, *wh, 'd')
        m.box(-L / 2 - 0.13, L / 2 + 0.13, y - 0.05, y + 0.2, -D / 2 - 0.13, D / 2 + 0.13, 'paint', teal, 'd')
        m.sign2(2.2, y + 0.75, D / 2 - 0.1, 3.4, 0.85, 'garage')
        m.sign2(-4.6, y + 0.72, D / 2 - 0.1, 2.0, 0.5, 'cafe')
        for i in range(5):                       # tyres against the wall
            for j in range(4 - i % 3):
                m.lathe((L / 2 + 0.7, 0.12 + j * 0.23, 2.6 - i * 0.85), [(0.2, -0.1), (0.33, -0.1), (0.38, 0), (0.33, 0.1), (0.2, 0.1), (0.18, 0)], 10, 'paint', (0.07, 0.07, 0.075))
    # the canopy over the pumps
    for x in (-3.2, 3.2):
        m.box(x - 0.16, x + 0.16, FOOT, 4.2, 1.0, 1.32, 'paint', (1.05, 1.02, 0.95), 'd')
    m.box(-5.2, 5.2, 4.2, 4.75, -4.2, 4.0, 'paint', (1.08, 1.05, 0.98), '')
    m.box(-5.24, 5.24, 4.36, 4.60, -4.24, 4.04, 'paint', red, 'ud')
    m.sign2(0, 4.8, 3.7, 3.6, 0.9, 'fuel', 0.12)
    for z0, z1 in ((0.2, 2.1),):
        m.box(-4.4, 4.4, -0.8, 0.18, z0, z1, 'concrete', W, 'd')
    for x in (-1.7, 1.7):                        # old round-headed pumps
        with m.push((x, 0.18, 1.15)):
            m.box(-0.33, 0.33, 0, 1.25, -0.24, 0.24, 'paint', red, 'd')
            m.box(-0.28, 0.28, 1.25, 1.62, -0.2, 0.2, 'paint', (1.1, 1.08, 1.0), 'd')
            for s in (-1, 1):
                m.poly([(-0.2 * s, 1.30, 0.206 * s), (0.2 * s, 1.30, 0.206 * s), (0.2 * s, 1.56, 0.206 * s), (-0.2 * s, 1.56, 0.206 * s)], 'paint', (0.1, 0.1, 0.1))
            m.lathe((0, 1.62, 0), [(0.10, 0), (0.24, 0.12), (0.27, 0.3), (0.18, 0.48), (0, 0.55)], 10, 'paint', (1.2, 1.18, 1.1))
            with m.near():
                P = [(0.34, 0.95, 0.0), (0.52, 0.55, 0.05), (0.50, 0.18, 0.1), (0.40, 0.45, 0.16), (0.36, 1.1, 0.18)]
                for a, b in zip(P, P[1:]):
                    m.tube(a, b, 0.022, 'paint', (0.04, 0.04, 0.04), 5)
    m.hit(-4.4, 4.4, 0.2, 2.1, 4)
    # the tall sign by the road, oil drums, a drinks box, a wreck
    with m.push((9.0, 0, 4.0)):
        for x in (-0.9, 0.9):
            m.tube((x, FOOT, 0), (x, 7.6, 0), 0.10, 'rust', RUSTY, 6)
        for s in (0, 180):
            with m.yaw((0, 0, 0), s):
                m.sign2(0, 6.0, 0.08, 3.4, 1.5, 'fuel', 0.05)
                m.sign2(0, 5.1, 0.08, 2.6, 0.65, 'cafe', 0.05)
        m.hit(-1.1, 1.1, -0.3, 0.3, 8)
    for x, z, c in ((-5.6, -3.4, (0.75, 0.2, 0.12)), (-6.3, -3.2, (0.25, 0.4, 0.55)), (-5.9, -2.6, (0.9, 0.9, 0.85))):
        m.lathe((x, 0, z), [(0.29, 0), (0.29, 0.28), (0.305, 0.3), (0.29, 0.32), (0.29, 0.86), (0, 0.86)], 10, 'rust' if c[0] > 0.8 else 'paint', c)
    wreck(m, (-10.5, 0, -1.5), 35)
    m.lamp((-2.4, 3.3, -3.8))
    m.lamp((0.0, 4.1, 0.4), 0.14)
    return m


def wreck(m, at, turn):
    """a rusty saloon of the fifties, sunk on its rims"""
    ru = ('rust', (1.05, 0.95, 0.88))
    with m.yaw(at, turn):
        st = [(-2.3, .55, .45, .80), (-2.1, .80, .32, .98), (-1.0, .86, .25, 1.02), (0.4, .87, .24, 1.02), (1.3, .84, .26, .98), (2.0, .78, .32, .90), (2.35, .55, .42, .72)]
        R = []
        for x, w, y0, y1 in st:
            y = y0 + 0.6 * (y1 - y0)
            side = [(w * 0.88, y0), (w, y), (w * 0.94, y1 - 0.05), (w * 0.75, y1)]
            R.append([(x, b, a) for a, b in side] + [(x, b, -a) for a, b in side[::-1]])
        m.loft([r[::-1] for r in R], *ru)
        m.poly(R[0], *ru)
        m.poly(R[-1][::-1], *ru)
        B = [(-1.2, 1.0, .72), (0.9, 1.0, .72), (0.9, 1.0, -.72), (-1.2, 1.0, -.72)]
        T = [(-0.85, 1.48, .56), (0.35, 1.48, .56), (0.35, 1.48, -.56), (-0.85, 1.48, -.56)]
        for i in range(4):
            j = (i + 1) % 4
            m.poly([B[i], B[j], T[j], T[i]], 'paint', (0.03, 0.03, 0.03))
            m.tube(B[i], T[i], 0.05, *ru, 4)
        m.poly([T[0], T[1], T[2], T[3]], *ru)
        m.box(-0.87, 0.37, 1.47, 1.52, -0.58, 0.58, *ru, '')
        for x in (-1.45, 1.45):
            for s in (-1, 1):
                with m.push((x, 0.27, s * 0.80)):
                    r = [(0.29 * math.cos(-2 * math.pi * k / 10), 0.29 * math.sin(-2 * math.pi * k / 10), s * 0.06) for k in range(10)]
                    m.poly(r if s < 0 else r[::-1], 'paint', (0.05, 0.05, 0.05))
        m.hit(-2.3, 2.3, -0.9, 0.9, 1.5)


# ---- 4: the radio telescope ------------------------------------------------------------------------------------------------------------
def dish():
    m = M('dish')
    wh = (1.10, 1.10, 1.08)
    m.lathe((0, 0, 0), [(7.6, FOOT), (7.6, 0.5), (7.2, 0.6), (6.4, 0.6)], 24, 'concrete', W, False)
    m.flat(circle(6.5, 24), 0.6, 'concrete', (0.9, 0.9, 0.9))
    m.lathe((0, 0.6, 0), [(5.2, 0), (5.2, 0.3), (4.9, 0.3), (4.9, 0)], 24, 'paint', (0.3, 0.3, 0.3), False)
    m.hit_round(0, 0, 7.6, 20)
    lev = 'move_turn'
    with m.on(lev):
        # the alidade: four legs up to two bearings, about its own origin at the ring
        for sx in (-1, 1):
            for sz in (-1, 1):
                m.tube((sx * 3.4, 0.3, sz * 3.6), (sx * 3.5, 11.5, sz * 0.2), 0.24, 'paint', wh, 7)
                m.tube((sx * 3.4, 0.5, sz * 3.5), (-sx * 3.4, 0.5, sz * 3.5), 0.16, 'paint', wh, 6)
                m.box(sx * 3.4 - 0.5, sx * 3.4 + 0.5, 0, 0.7, sz * 3.6 - 0.5, sz * 3.6 + 0.5, 'paint', (0.4, 0.42, 0.45), '')
            m.tube((sx * 3.45, 6.0, 1.9), (sx * 3.45, 6.0, -1.9), 0.14, 'paint', wh, 6)
            m.tube((sx * 3.42, 1.0, 3.5), (sx * 3.46, 6.0, -1.8), 0.10, 'paint', wh, 5)
            m.tube((sx * 3.42, 1.0, -3.5), (sx * 3.46, 6.0, 1.8), 0.10, 'paint', wh, 5)
            m.lathe((sx * 3.5, 11.2, 0), [(0.7, -0.5), (0.7, 0.8), (0, 1.0)], 10, 'paint', (0.75, 0.77, 0.8))
        m.box(-2.6, 2.6, 0.4, 0.55, -3.4, 3.4, 'paint', (0.5, 0.52, 0.55), '')
        m.box(-1.6, 1.6, 0.55, 3.0, -1.5, 1.5, 'paint', (0.95, 0.96, 0.98), 'd')
        # the dish: a paraboloid, tilted up 40 degrees
        R, f, rows, n = 12.5, 10.5, 6, 32
        t = math.radians(48)
        m.push((0, 11.6, 0), (1, 0, 0), (0, math.cos(t), -math.sin(t))) if False else m.push((0, 11.6, 0), (1, 0, 0), norm((0, math.sin(t), math.cos(t))))
        # present frame: v = the axis of the dish
        ring = lambda r, off: [(r * math.cos(-2 * math.pi * j / n), r * r / (4 * f) + 1.4 + off, r * math.sin(-2 * math.pi * j / n)) for j in range(n)]  # noqa: E731
        rr = [0.4 + (R - 0.4) * i / rows for i in range(rows + 1)]
        m.loft([ring(r, 0) for r in rr][::-1], 'paint', (1.18, 1.18, 1.16), True)
        m.loft([ring(r, -0.12) for r in rr], 'paint', (0.78, 0.80, 0.82), True)
        m.loft([ring(R, -0.12), ring(R + 0.05, 0.0), ring(R, 0.02)], 'paint', wh, False)
        for j in range(16):                      # the ribs behind
            a = 2 * math.pi * j / 16
            c, s = math.cos(a), math.sin(a)
            P = [(0.9, 0.0), (5.0, 0.35), (9.0, 1.9), (12.2, 4.9)]
            Q = [(r, r * r / (4 * f) + 1.25) for r, _ in P]
            for (r0, y0), (r1, y1) in zip(P, P[1:]):
                m.tube((r0 * c, y0, r0 * s), (r1 * c, y1, r1 * s), 0.07, 'paint', wh, 4)
            for (r0, y0), (r1, y1) in zip(P, Q):
                m.tube((r0 * c, y0, r0 * s), (r1 * c, y1, r1 * s), 0.045, 'paint', wh, 3)
        for r in (5.0, 9.0):
            y0 = 0.35 if r == 5.0 else 1.9
            for j in range(16):
                a, b = 2 * math.pi * j / 16, 2 * math.pi * (j + 1) / 16
                m.tube((r * math.cos(a), y0, r * math.sin(a)), (r * math.cos(b), y0, r * math.sin(b)), 0.05, 'paint', wh, 3)
        m.lathe((0, -0.6, 0), [(1.6, 0), (1.6, 1.6), (0.9, 2.0)], 12, 'paint', (0.8, 0.82, 0.85))
        m.box(-3.4, 3.4, -0.35, 0.35, -0.35, 0.35, 'paint', (0.8, 0.82, 0.85), '')
        for j in range(4):
            a = math.pi / 4 + j * math.pi / 2
            m.tube((8.2 * math.cos(a), 8.2 * 8.2 / (4 * f) + 1.4, 8.2 * math.sin(a)), (0.45 * math.cos(a), f + 0.9, 0.45 * math.sin(a)), 0.09, 'paint', wh, 5)
        m.lathe((0, f + 0.3, 0), [(0.35, 0), (0.6, 0.4), (0.6, 1.3), (0, 1.5)], 10, 'paint', (0.9, 0.9, 0.9))
        m.pop()
    m.info['move'] = {'turn': dict(at=[0, 0.75, 0], axis=[0, 1, 0], kind='track', speed=0.02)}
    with m.push((12.5, 0, -6)):                  # the control house
        L, D = 10.0, 6.0
        y = shell(m, L, D, [(3.2, 'plaster', (1.05, 1.0, 0.92))], {(0, 'f'): front(L, 4, 1, dict(v=1.0, w=1.6, h=1.2, frame=(0.35, 0.37, 0.4), cell=3), dict(v=0, w=1.1, h=2.2, kind='door', leaf=('paint', (0.3, 0.42, 0.5)), pane=True, frame=(0.35, 0.37, 0.4))),
                                                                   (0, 'l'): spread(D, 2, None, v=1.0, w=1.4, h=1.2, frame=(0.35, 0.37, 0.4), cell=3)}, ('concrete', W))
        m.box(-L / 2 - 0.3, L / 2 + 0.3, y, y + 0.35, -D / 2 - 0.3, D / 2 + 0.3, 'concrete', W, '')
        m.box(1.5, 3.2, y + 0.35, y + 1.3, -1.2, 0.4, 'iron', W, 'd')
        m.tube((-3.5, y, -1), (-3.5, y + 5.5, -1), 0.05, 'paint', STEEL, 5)
        m.lamp((-0.4, 2.8, D / 2 + 0.2))
    with m.push((-11.0, 0, 7.0)):                # small dishes
        for i in range(2):
            m.tube((i * 3.4, FOOT, 0), (i * 3.4, 2.0, 0), 0.12, 'paint', wh, 6)
            with m.push((i * 3.4, 2.1, 0), (1, 0, 0), norm((0, 0.75, 0.66))):
                m.lathe((0, 0, 0), [(0.1, 0.05), (0.9, 0.22), (1.45, 0.55)][::-1], 14, 'paint', (1.15, 1.15, 1.12))
                m.lathe((0, 0, 0), [(0.1, 0.0), (0.9, 0.17), (1.45, 0.50)], 14, 'paint', (0.8, 0.8, 0.8))
                m.tube((0, 0, 0), (0, 1.2, 0), 0.03, 'paint', STEEL, 4)
            m.hit_round(i * 3.4, 0, 0.3, 3)
    return m


# ---- 5: the hospice on the pass ---------------------------------------------------------------------------------------------------------
def hospice():
    m = M('hospice')
    L, D = 24.0, 12.5
    st, q = ('blocks', (1.05, 1.02, 0.98)), ('ashlar', (1.4, 1.36, 1.28))
    sh = ('boards', (0.55, 0.14, 0.12), 1)
    win = dict(v=0.95, w=1.05, h=1.55, frame=WHITE, cell=0, lintel=q, sill=q, shutters=sh, dep=0.4)
    door = dict(v=0, w=1.8, h=2.7, kind='door', arch=True, leaf=('door', (0.7, 0.7, 0.7)), dep=0.5, trim=(*q, 0.22))
    ops = {(0, 'f'): front(L, 8, 3, win, door)}
    for i in range(1, 3):
        ops[(i, 'f')] = spread(L, 8, None, **win)
    for i in range(3):
        for k in 'lr':
            ops[(i, k)] = spread(D, 3, None, **win)
        ops[(i, 'b')] = spread(L, 6, m.r, **dict(win, shutters=None))
    y = shell(m, L, D, [(3.2, *st), (2.9, *st), (2.7, *st)], ops, ('rubble', (0.9, 0.9, 0.9)), y0=0.6)
    sl = ('slabs', (0.95, 0.95, 0.97))
    rise = 5.2
    # a hipped roof with dormers
    e = 0.6
    X, Z = L / 2 + e, D / 2 + e
    rx = L / 2 - D / 2 + 1.0
    yy = y - e * rise / (D / 2) + 0.0
    E, R = [(-X, yy, Z), (X, yy, Z), (X, yy, -Z), (-X, yy, -Z)], [(-rx, y + rise, 0), (rx, y + rise, 0)]
    for f in ([E[0], E[1], R[1], R[0]], [E[1], E[2], R[1]], [E[2], E[3], R[0], R[1]], [E[3], E[0], R[0]]):
        m.poly(f, *sl)
        with m.on('snow'):
            up = [(p[0] * 0.992, p[1] + 0.34, p[2] * 0.985) for p in f]
            m.poly(up, 'snow')
            a, b = up[0], up[1]
            m.poly([(f[0][0] * 0.997, f[0][1] + 0.02, f[0][2] * 0.99), (f[1][0] * 0.997, f[1][1] + 0.02, f[1][2] * 0.99), b, a], 'snow')
    m.box(-X, X, yy - 0.28, yy, -Z, Z, 'beam', (0.55, 0.42, 0.33), 'u')
    for i in range(5):
        for s in (1, -1):
            u = (-8.4 + i * 4.2)
            with m.yaw((u, y + 0.75, s * (D / 2 - 0.9)), 0 if s > 0 else 180):
                shell(m, 1.5, 1.8, [(1.35, 'plaster', WHITE)], {(0, 'f'): [dict(u=0.75, v=0.15, w=0.9, h=1.05, frame=WHITE, cell=0, dep=0.1)]}, None, y0=0)
                m.solid['box'].pop()
                with m.wall((-0.75, 0.9), (0.75, 0.9), 1.35):
                    m.poly([(0, 0, 0), (1.5, 0, 0), (0.75, 0.7, 0)], 'plaster', WHITE)
                with m.yaw((0, 0, -0.9), 90):
                    m.gable(3.4, 1.5, 1.35, 0.7, 0.16, 0.16, *sl, th=0.08, edge=('beam', (0.5, 0.4, 0.3)), snow=0.22)
    for x in (-6.5, 0.5, 7.0):
        m.chimney(x, -1.2, y + rise - 1.6, y + rise + 1.3, 1.0, 0.8, *st)
    # a ridge turret with a bell
    with m.push((-2.0, y + rise - 0.6, 0)):
        for sx in (-1, 1):
            for sz in (-1, 1):
                m.box(sx * 0.7 - 0.1, sx * 0.7 + 0.1, 0, 2.3, sz * 0.7 - 0.1, sz * 0.7 + 0.1, 'beam', (0.6, 0.48, 0.38), 'd')
        m.box(-0.9, 0.9, 0, 0.9, -0.9, 0.9, *sl, 'd')
        cone(m, (0, 2.3, 0), 1.35, 2.6, 4, 'slate', (0.8, 0.8, 0.82), 0.15, math.pi / 4)
        m.lathe((0, 1.3, 0), [(0.42, 0), (0.33, 0.2), (0.24, 0.6), (0, 0.75)], 8, 'paint', (0.5, 0.4, 0.2))
    for k in range(2):                           # flags before the door
        pass
    m.steps(-5.6 + 2.4 - 1.5, -5.6 + 2.4 + 5.2, D / 2 + 0.1, 0.6, 3, 0.4, *q) if False else m.steps(door['u'] - L / 2 - 1.6, door['u'] - L / 2 + 1.6, D / 2 + 0.1, 0.6, 3, 0.4, *q)
    m.sign2(door['u'] - L / 2, 3.95, D / 2, 4.6, 1.15, 'hotel')
    for x in (-2.4, 2.4):
        m.lamp((door['u'] - L / 2 + x * 0.55, 3.0, D / 2 + 0.3), 0.12)
    # an annex with an arch for carts, and a terrace wall
    with m.push((L / 2 + 4.6, 0, -1.2)):
        y3 = shell(m, 9.2, 9.0, [(3.6, *st), (2.3, *st)], {(0, 'f'): [dict(u=2.7, v=0, w=2.9, h=3.0, kind='barn', arch=True, leaf=('oldwood', (0.9, 0.85, 0.8)), dep=0.5), dict(win, u=6.9)], (1, 'f'): spread(9.2, 3, None, **dict(win, v=0.7, h=1.2)), (1, 'r'): spread(9, 2, None, **dict(win, v=0.7, h=1.2))},
                   ('rubble', (0.9, 0.9, 0.9)), y0=0.3, gable=(3.0, *st, 'x', [dict(win, u=4.5, v=0.6, w=0.8, h=0.9, shutters=None)]))
        m.gable(9.2, 9.0, y3, 3.0, 0.5, 0.4, *sl, th=0.15, edge=('beam', (0.55, 0.42, 0.33)), rafters=0.9, ridge=sl, snow=0.32)
    m.box(-L / 2 - 6, -L / 2, FOOT, 0.55, D / 2 - 5.5, D / 2 + 4.2, 'rubble', W, 'd')
    for a, b in (((-L / 2 - 6, D / 2 + 4.2), (-L / 2, D / 2 + 4.2)), ((-L / 2 - 6, D / 2 - 5.5), (-L / 2 - 6, D / 2 + 4.2))):
        m.box(min(a[0], b[0]) - 0.2, max(a[0], b[0]) + 0.2, 0.5, 1.35, min(a[1], b[1]) - 0.2, max(a[1], b[1]) + 0.2, 'rubble', W, 'd')
    m.hit(-L / 2 - 6.2, -L / 2, D / 2 - 5.5, D / 2 + 4.4, 1.4)
    with m.near():
        for i in range(3):
            table(m, -L / 2 - 4.7 + i * 1.8, 0.55, D / 2 + 1.6 - (i % 2) * 2.4)
    return m


def table(m, x, y, z, wood=(0.9, 0.75, 0.6), parasol=None):
    with m.push((x, y, z)):
        m.box(-0.4, 0.4, 0.70, 0.75, -0.8, 0.8, 'boards', wood, '')
        for s in (-1, 1):
            m.box(s * 0.75 - 0.15, s * 0.75 + 0.15, 0.42, 0.47, -0.8, 0.8, 'boards', wood, '')
            m.box(-0.75, 0.75, 0.38, 0.42, s * 0.6 - 0.04, s * 0.6 + 0.04, 'beam', wood, '')
            m.box(-0.3, -0.2, 0, 0.7, s * 0.6 - 0.04, s * 0.6 + 0.04, 'beam', wood, 'd')
            m.box(0.2, 0.3, 0, 0.7, s * 0.6 - 0.04, s * 0.6 + 0.04, 'beam', wood, 'd')


# ---- 6: viaduct and dam -------------------------------------------------------------------------------------------------------------------
VSPAN, VDECK = 14.0, 20.0


def viaduct_arch():
    """one bay of the viaduct: half a pier on both sides, x along the line, the deck VDECK above zero, the piers 34 m deep"""
    m = M('viaduct_arch')
    st, q = ('blocks', (0.98, 0.95, 0.92)), ('ashlar', (1.25, 1.2, 1.12))
    S, W2, p = VSPAN / 2, 2.6, 1.25
    r = S - p
    top, spring = VDECK - 0.9, VDECK - 0.9 - 1.1 - r
    n = 10
    A = [(-r * math.cos(math.pi * i / n), spring + r * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for s in (1, -1):
        z = s * W2
        f = lambda P: P if s > 0 else P[::-1]  # noqa: E731,B023
        for a, b in zip(A, A[1:]):
            m.poly(f([(a[0], a[1], z), (b[0], b[1], z), (b[0], top, z), (a[0], top, z)]), *st)
            # the ring of dressed stones
            k = 1 + 0.75 / r
            o = lambda v: (v[0] * k, spring + (v[1] - spring) * k)  # noqa: E731,B023
            zz = z + s * 0.05
            m.poly(f([(a[0], a[1], zz), (b[0], b[1], zz), (*o(b), zz), (*o(a), zz)]), *q)
        for sx in (-1, 1):
            x0, x1 = sorted((sx * S, sx * r))
            yb = -34.0
            slope = 0.018
            zb = z + s * slope * (spring - yb)
            m.poly(f([(x0, yb, zb), (x1, yb, zb), (x1, spring, z), (x0, spring, z)]), *st)
            m.poly(f([(x0, spring, z), (x1, spring, z), (x1, top, z), (x0, top, z)]), *st)
    for a, b in zip(A, A[1:]):
        with m.dark(0.7):
            m.poly([(a[0], a[1], W2), (a[0], a[1], -W2), (b[0], b[1], -W2), (b[0], b[1], W2)], *st)
    for sx in (-1, 1):
        x = sx * r
        P = [(x, -34, W2 + 0.95), (x, -34, -W2 - 0.95), (x, spring, -W2), (x, spring, W2)]
        m.poly(P if sx < 0 else P[::-1], *st)
        m.box(*sorted((sx * S, sx * (r - 0.18))), spring - 0.45, spring, -W2 - 0.2, W2 + 0.2, *q, 'l' if sx < 0 else 'r')
    # cornice, parapet, the line
    m.box(-S, S, top, top + 0.3, -W2 - 0.35, W2 + 0.35, *q, 'lr')
    for s in (1, -1):
        m.box(-S, S, top + 0.3, top + 1.3, *sorted((s * (W2 + 0.2), s * (W2 - 0.2))), *st, 'lrd')
        m.box(-S, S, top + 1.3, top + 1.5, *sorted((s * (W2 + 0.3), s * (W2 - 0.3))), *q, 'lr')
        m.box(-S, S, VDECK - 0.02, VDECK + 0.12, *sorted((s * 0.72, s * 0.79)), 'rust', W, 'lrd')
    m.box(-S, S, top + 0.3, top + 0.75, -W2 + 0.2, W2 - 0.2, 'rock', (0.75, 0.73, 0.70), 'lrd')
    with m.near():
        k = 20
        for i in range(k):
            x = -S + VSPAN * (i + 0.5) / k
            m.box(x - 0.12, x + 0.12, VDECK - 0.18, VDECK - 0.03, -1.25, 1.25, 'beam', (0.45, 0.36, 0.3), 'd')
    m.info['deck'] = VDECK
    m.info['span'] = VSPAN
    m.hit(-S, -r, -W2 - 0.6, W2 + 0.6, VDECK)
    m.hit(r, S, -W2 - 0.6, W2 + 0.6, VDECK)
    return m


def viaduct_end():
    """where the line leaves the valley: a tower-like portal, its mouth towards -x, a wall behind that runs into the hill (+x)"""
    m = M('viaduct_end')
    st, q = ('blocks', (0.98, 0.95, 0.92)), ('ashlar', (1.25, 1.2, 1.12))
    L, W2, H = 16.0, 4.2, VDECK + 8.0
    w, h = 4.6, 5.6
    y0 = VDECK - 0.5
    with m.wall((0, -W2), (0, W2), 0):
        m.panel(m.L, -34, H, [dict(u=W2, v=y0, w=w, h=h, kind='hole', arch=True, dep=0.9, leaf='plaster')], *st) if False else None
    # front with its mouth
    r = w / 2
    N = 8
    A = [(-r * math.cos(math.pi * i / N), y0 + h - r + r * math.sin(math.pi * i / N)) for i in range(N + 1)]
    F = lambda z, y: (0.0, y, z)  # noqa: E731
    m.poly([F(-W2, -34), F(W2, -34), F(W2, y0), F(-W2, y0)], *st)
    for s in (-1, 1):
        P = [F(*sorted((s * r, s * W2))[0:1], y0), F(sorted((s * r, s * W2))[1], y0), F(sorted((s * r, s * W2))[1], H), F(sorted((s * r, s * W2))[0], H)]
        m.poly(P, *st)
    for a, b in zip(A, A[1:]):
        m.poly([F(a[0], a[1]), F(b[0], b[1]), F(b[0], H), F(a[0], H)], *st)
        k = 1.25
        c = y0 + h - r
        o = lambda v: (v[0] * k, c + (v[1] - c) * k)  # noqa: E731,B023
        m.poly([(-0.06, a[1], a[0]), (-0.06, b[1], b[0]), (-0.06, o(b)[1], o(b)[0]), (-0.06, o(a)[1], o(a)[0])], *q)
        with m.dark(0.4):
            m.poly([(0, a[1], a[0]), (L - 2, a[1], a[0]), (L - 2, b[1], b[0]), (0, b[1], b[0])], *st)
    for s in (-1, 1):
        P = [(0, y0, s * r), (L - 2, y0, s * r), (L - 2, y0 + h - r, s * r), (0, y0 + h - r, s * r)]
        with m.dark(0.4):
            m.poly(P if s < 0 else P[::-1], *st)
        Q = [(0, -34, s * W2), (L, -34, s * W2), (L, H, s * W2), (0, H, s * W2)]
        m.poly(Q if s > 0 else Q[::-1], *st)
        m.box(-0.5, 0.9, -34, H + 0.6, *sorted((s * W2, s * (W2 + 0.8))), *q, 'd')
    with m.dark(0.1):
        m.poly([(L - 2, y0, -r), (L - 2, y0, r), (L - 2, y0 + h, r), (L - 2, y0 + h, -r)], 'paint', (0.01, 0.01, 0.01))
        m.poly([(0, y0 + 0.3, r), (L - 2, y0 + 0.3, r), (L - 2, y0 + 0.3, -r), (0, y0 + 0.3, -r)], 'rock', (0.6, 0.6, 0.6))
    m.poly([(L, -34, -W2), (L, H, -W2), (L, H, W2), (L, -34, W2)], *st)
    m.box(-0.3, L, H, H + 0.4, -W2 - 0.4, W2 + 0.4, *q, '')
    for i in range(5):                           # battlements
        z = -W2 + 0.4 + i * 1.9
        m.box(-0.3, 0.5, H + 0.4, H + 1.4, z - 0.45, z + 0.45, *st, 'd')
    m.hit(0, L, -W2, W2, H)
    return m


def dam():
    """a curved gravity dam between two towers, its spillway in the middle; the water stands behind (-z)"""
    m = M('dam')
    con, q = ('concrete', (0.92, 0.92, 0.90)), ('ashlar', (1.2, 1.18, 1.12))
    R, H, n = 90.0, 19.0, 18
    a1 = math.radians(24)
    P = [(R * math.sin(a), R - R * math.cos(a)) for a in [-a1 + 2 * a1 * i / n for i in range(n + 1)]]      # bulges to the water: z < 0 at the middle?
    P = [(x, -z) for x, z in P]
    for i in range(n):
        (x0, z0), (x1, z1) = P[i], P[i + 1]
        spill = 7 <= i <= 10
        h = H - (2.2 if spill else 0.0)
        k = 0.42
        m.poly([(x0, -20, z0 + k * (H + 20)), (x1, -20, z1 + k * (H + 20)), (x1, h - 4, z1 + 1.8), (x0, h - 4, z0 + 1.8)], *con)
        m.poly([(x0, h - 4, z0 + 1.8), (x1, h - 4, z1 + 1.8), (x1, h, z1 + 1.6), (x0, h, z0 + 1.6)], *con)
        m.poly([(x0, h, z0 + 1.6), (x1, h, z1 + 1.6), (x1, h, z1 - 1.6), (x0, h, z0 - 1.6)], *con)
        m.poly([(x1, -20, z1 - 2.2), (x0, -20, z0 - 2.2), (x0, h, z0 - 1.6), (x1, h, z1 - 1.6)], *con)
        if not spill:
            for s in (1.45, -1.45):
                m.beam((x0, H + 0.55, z0 + s), (x1, H + 0.55, z1 + s), 0.3, 1.1, *q)
        else:
            m.poly([(x0, h - 0.2, z0 + 1.9), (x1, h - 0.2, z1 + 1.9), (x1, h, z1 - 1.7), (x0, h, z0 - 1.7)], 'paint', (0.35, 0.5, 0.5))
            m.poly([(x0, -4, z0 + k * (H + 4) + 0.3), (x1, -4, z1 + k * (H + 4) + 0.3), (x1, h - 4, z1 + 2.1), (x0, h - 4, z0 + 2.1)], 'snow', (0.95, 1.0, 1.02))
            m.poly([(x0, h - 4, z0 + 2.1), (x1, h - 4, z1 + 2.1), (x1, h - 0.2, z1 + 1.9), (x0, h - 0.2, z0 + 1.9)], 'snow', (0.95, 1.0, 1.02))
            m.beam((x0, H + 0.3, z0), (x1, H + 0.3, z1), 3.0, 0.4, *con)
            m.card((x0, z0 + 1.4), (x1, z1 + 1.4), H + 0.5, 1.0, 'bars', (0.5, 0.52, 0.5))
        if i % 3 == 0:
            m.beam((x0, -20, z0 + k * (H + 20) + 0.4), (x0, H - 1, z0 + 2.0), 1.1, 1.0, *con)
        if 2 < i < n - 2 and i % 2:
            m.lamp((x0, H + 3.3, z0 + 1.4), 0.12)
            m.tube((x0, H + 1, z0 + 1.4), (x0, H + 3.2, z0 + 1.4), 0.05, 'paint', (0.12, 0.14, 0.13), 5)
    for i in (6, 11):
        x, z = P[i]
        with m.push((x + (0.5 if i == 6 else -0.5) * 0, H, z)):
            shell(m, 4.0, 5.0, [(4.5, *q)], {(0, 'f'): [dict(u=2, v=1.4, w=1.1, h=2.0, arch=True, frame=(0.4, 0.4, 0.4), cell=2)], (0, 'b'): [dict(u=2, v=1.4, w=1.1, h=2.0, arch=True, frame=(0.4, 0.4, 0.4), cell=2)]}, None, y0=0)
            m.solid['box'].pop()
            cone(m, (0, 4.5, 0), 3.7, 2.6, 4, 'slate', (0.8, 0.85, 0.85), 0.05, math.pi / 4)
    m.hit(-34, 34, -6, 10, H)
    # the power house at its foot
    with m.push((0, 0, 21.0)):
        y = shell(m, 18.0, 8.0, [(6.0, *q)], {(0, 'f'): spread(18, 6, None, v=1.0, w=1.6, h=3.9, arch=True, frame=(0.4, 0.42, 0.4), cell=2, dep=0.35), (0, 'l'): [dict(u=4, v=0, w=2.6, h=3.4, kind='barn', dep=0.35, leaf=('paint', (0.3, 0.42, 0.4)))]}, ('concrete', W))
        m.gable(18, 8.0, y, 2.2, 0.4, 0.4, 'slate', (0.8, 0.84, 0.84), ridge=('slate', (0.7, 0.7, 0.7)))
    return m


def train():
    """a small red mountain railcar and its carriage, x along the line, wheels at zero"""
    out = []
    for name, loco in (('train_car', True), ('train_wagon', False)):
        m = M(name)
        L = 11.0
        red, cr = (0.72, 0.09, 0.07), (1.12, 1.04, 0.86)
        m.box(-L / 2, L / 2, 0.55, 0.95, -1.15, 1.15, 'paint', (0.12, 0.12, 0.13), '')
        X = L / 2 - (0.35 if loco else 0.0)
        for z in (1, -1):
            a, b = ((-X, 1.3), (X, 1.3)) if z > 0 else ((X, -1.3), (-X, -1.3))
            with m.wall(a, b, 0.95):
                m.panel(m.L, 0, 2.55, [dict(o, v=1.0) for o in spread(m.L, 7, None, 0.3, w=1.05, h=0.95, frame=(0.25, 0.2, 0.15), cell=3, dep=0.04, snow=False)], 'paint', red)
                m.poly([(0, 1.05, 0.01), (m.L, 1.05, 0.01), (m.L, 1.15, 0.01), (0, 1.15, 0.01)], 'paint', cr) if False else None
                m.box(0, m.L, 0.80, 0.92, 0, 0.03, 'paint', cr, 'b')
                m.box(0, m.L, 2.05, 2.55, 0, 0.02, 'paint', cr, 'b')
        for s in (1, -1):
            x = s * (X + (0.35 if loco else 0))
            P = [(s * X, 0.95, 1.3), (x, 0.95, 0.75), (x, 0.95, -0.75), (s * X, 0.95, -1.3)]
            for a, b in zip(P, P[1:]):
                q = [a, b, (b[0], 3.5, b[2]), (a[0], 3.5, a[2])]
                m.poly(q if s < 0 else q[::-1], 'paint', red)
                with m.lit(0.9):
                    e = 0.012 * s
                    q = [(a[0] * 0.8 + b[0] * 0.2 + e, 1.95, a[2] * 0.85 + b[2] * 0.15), (a[0] * 0.2 + b[0] * 0.8 + e, 1.95, a[2] * 0.15 + b[2] * 0.85), (a[0] * 0.2 + b[0] * 0.8 + e, 2.9, a[2] * 0.15 + b[2] * 0.85), (a[0] * 0.8 + b[0] * 0.2 + e, 2.9, a[2] * 0.85 + b[2] * 0.15)]
                    uv = [(0.55, 0.45), (0.70, 0.45), (0.70, 0.30), (0.55, 0.30)]
                    m.poly(q if s < 0 else q[::-1], 'win', (0.25, 0.2, 0.15), uv if s < 0 else uv[::-1])
            if loco:
                for z in (-0.6, 0.6):
                    m.lathe((x, 1.35, z), [(0, -0.1), (0.14, 0), (0, 0.1)], 8, 'paint', (1.8, 1.7, 1.4))
        R = [(1.38, 3.45), (1.25, 3.7), (0.6, 3.92), (-0.6, 3.92), (-1.25, 3.7), (-1.38, 3.45)]
        for (z0, y0), (z1, y1) in zip(R, R[1:]):
            m.poly([(-L / 2 + 0.1, y0, z0), (L / 2 - 0.1, y0, z0), (L / 2 - 0.1, y1, z1), (-L / 2 + 0.1, y1, z1)], 'paint', (0.45, 0.46, 0.47))
        for s in (1, -1):
            q = [(s * (L / 2 - 0.1), y, z) for z, y in R]
            m.poly(q if s > 0 else q[::-1], 'paint', (0.45, 0.46, 0.47))
        for x in (-3.6, -2.0, 2.0, 3.6):
            for s in (1, -1):
                c = [(x + 0.42 * math.cos(2 * math.pi * k / 10), 0.42 + 0.42 * math.sin(2 * math.pi * k / 10), s * 0.82) for k in range(10)]
                m.poly(c if s > 0 else c[::-1], 'paint', (0.16, 0.15, 0.15))
        if loco:
            m.tube((0.2, 3.9, 0), (1.4, 5.0, 0), 0.04, 'paint', (0.4, 0.3, 0.3), 4)
            m.tube((1.4, 5.0, 0), (0.5, 5.7, 0), 0.03, 'paint', (0.4, 0.3, 0.3), 4)
            m.box(0.35, 0.65, 5.68, 5.74, -0.8, 0.8, 'paint', (0.3, 0.3, 0.3), '')
        out.append(m)
    return out


# ---- 7: the mine ------------------------------------------------------------------------------------------------------------------------
def shed(m, x, z, L, D, h, rise, turn=0, wall=('rustiron', W), roof=('rustiron', (0.9, 0.85, 0.85)), ops=None, open_front=False, frame=(0.62, 0.5, 0.4)):
    """a plain shed of iron or boards, its front towards +z"""
    with m.yaw((x, 0, z), turn):
        if open_front:
            for i in range(int(L / 4) + 1):
                u = -L / 2 + 0.15 + (L - 0.3) * i / int(L / 4)
                m.beam((u, FOOT, D / 2 - 0.1), (u, h, D / 2 - 0.1), 0.2, 0.2, 'beam', frame)
            for a, b in (((L / 2, D / 2), (L / 2, -D / 2)), ((L / 2, -D / 2), (-L / 2, -D / 2)), ((-L / 2, -D / 2), (-L / 2, D / 2))):
                with m.wall(a, b, 0):
                    m.both([(0, FOOT, 0), (m.L, FOOT, 0), (m.L, h, 0), (0, h, 0)], *wall)
            for s, (a, b) in enumerate((((L / 2, D / 2), (L / 2, -D / 2)), ((-L / 2, -D / 2), (-L / 2, D / 2)))):
                with m.wall(a, b, h):
                    m.both([(0, 0, 0), (m.L, 0, 0), (m.L / 2, rise, 0)], *wall)
            m.hit(-L / 2, L / 2, -D / 2, -D / 2 + 0.4, h)
            m.hit(-L / 2, -L / 2 + 0.3, -D / 2, D / 2, h)
            m.hit(L / 2 - 0.3, L / 2, -D / 2, D / 2, h)
        else:
            shell(m, L, D, [(h, *wall)], ops or {}, None, y0=0.0, gable=(rise, *wall, 'x', []))
            m.box(-L / 2, L / 2, FOOT, 0, -D / 2, D / 2, 'concrete', W, 'ud')
        m.gable(L, D, h, rise, 0.35, 0.3, *roof, th=0.05, under=('boards', (0.5, 0.42, 0.36)), edge=('beam', frame), rafters=1.6, ridge=roof, snow=0.3)


def mine():
    m = M('mine')
    ru = ('rust', RUSTY)
    # the headframe: four legs, two raking back to the winding house, the sheaves on top
    H = 24.0
    lattice(m, (0, 0, 0), (0, H, 0), 6.4, 3.2, 8, 0.17, *ru)
    for s in (-1, 1):
        m.tube((s * 1.5, H - 1.0, -1.4), (s * 3.2, 0, -14.0), 0.24, *ru, 6)
        for i in range(1, 6):
            t = i / 6
            y, z = (H - 1.0) * (1 - t), -1.4 - 12.6 * t
            if s > 0:
                x = 1.5 + 1.7 * t
                m.tube((-x, y, z), (x, y, z), 0.11, *ru, 4)
                m.tube((-x, y, z), (x - 0.25, y + (H - 1) / 6, z + 12.6 / 6), 0.08, *ru, 4)
    m.box(-2.4, 2.4, H, H + 0.3, -2.6, 2.6, *ru, '')
    m.railing([(-2.4, -2.6), (-2.4, 2.6), (2.4, 2.6), (2.4, -2.6)], H + 0.3, 1.0, 'bars', (0.6, 0.45, 0.4), True)
    m.slab((-2.8, H + 4.6, 2.9), (2.8, H + 4.6, 2.9), (2.8, H + 6.2, 0), (-2.8, H + 6.2, 0), 0.06, 'rustiron')
    m.slab((2.8, H + 4.6, -2.9), (-2.8, H + 4.6, -2.9), (-2.8, H + 6.2, 0), (2.8, H + 6.2, 0), 0.06, 'rustiron')
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.tube((sx * 2.2, H, sz * 2.3), (sx * 2.2, H + 4.7, sz * 2.3), 0.1, *ru, 5)
        m.box(sx * 0.95 - 0.12, sx * 0.95 + 0.12, H + 0.3, H + 2.3, -0.4, 0.4, *ru, 'd')
    with m.on('move_wheel'):
        n = 16
        for r0, r1, w in ((1.55, 1.72, 0.14),):
            m.loft([[(x, r * math.sin(2 * math.pi * j / n), r * math.cos(2 * math.pi * j / n)) for j in range(n)] for x, r in ((-w, r1), (0, r0 + 0.05), (w, r1), (w, r0 - 0.1), (-w, r0 - 0.1), (-w, r1))], *ru, True)
        for j in range(8):
            a = math.pi * j / 4
            m.tube((0, 0.15 * math.sin(a), 0.15 * math.cos(a)), (0, 1.5 * math.sin(a), 1.5 * math.cos(a)), 0.05, *ru, 4)
        m.tube((-1.0, 0, 0), (1.0, 0, 0), 0.13, 'paint', (0.3, 0.28, 0.26), 8)
    m.info['move'] = {'wheel': dict(at=[0, H + 2.3, 0], axis=[1, 0, 0], kind='turn', speed=1.1)}
    m.tube((0, H + 0.6, 1.62), (0, 1.0, 1.62), 0.035, 'paint', (0.1, 0.1, 0.1), 4)
    m.tube((0, H + 3.7, -1.0), (0, 4.0, -16.0), 0.035, 'paint', (0.1, 0.1, 0.1), 4)
    m.hit(-3.3, 3.3, -3.3, 3.3, 20)
    m.sign2(0, 5.2, 3.3, 5.2, 1.3, 'mine')
    m.box(-2.6, 2.6, -1.5, 0.4, -2.6, 2.6, 'concrete', W, 'd')
    # the winding house, the ore bin on legs with its chute, sheds, the rails
    shed(m, 0, -18.5, 9, 8, 5.0, 2.2, wall=('blocks', (1.1, 0.95, 0.85)), ops={(0, 'f'): [dict(u=1.6, v=1.6, w=1.2, h=1.6, frame=(0.5, 0.45, 0.4), cell=2), dict(u=7.4, v=1.6, w=1.2, h=1.6, frame=(0.5, 0.45, 0.4), cell=2), dict(u=4.5, v=2.4, w=1.4, h=1.7, kind='dark')], (0, 'r'): [dict(u=4, v=0, w=2.4, h=3, kind='barn')]})
    with m.push((13.0, 0, -4.0)):
        for sx in (-1, 0, 1):
            for sz in (-1, 1):
                m.beam((sx * 3.4, FOOT, sz * 2.2), (sx * 3.4, 5.0, sz * 2.0), 0.35, 0.35, 'beam', (0.7, 0.55, 0.45))
            m.beam((sx * 3.4, 0.4, 2.2), (sx * 3.4, 4.6, -2.0), 0.2, 0.2, 'beam', (0.7, 0.55, 0.45))
        for s in (-1, 1):
            m.beam((-3.4, 0.6, s * 2.2), (3.4, 4.6, s * 2.05), 0.2, 0.2, 'beam', (0.7, 0.55, 0.45))
        m.box(-4.0, 4.0, 5.0, 5.4, -2.7, 2.7, 'beam', (0.6, 0.48, 0.4), '')
        m.box(-3.9, 3.9, 5.4, 9.6, -2.5, 2.5, 'oldwood', (0.95, 0.82, 0.7), 'd')
        for x in (-3.9, -1.3, 1.3, 3.9):
            for s in (-1, 1):
                m.box(x - 0.14, x + 0.14, 5.3, 9.8, s * 2.5 - 0.12, s * 2.5 + 0.12, 'beam', (0.6, 0.48, 0.4), '')
        m.slab((-4.4, 9.8, 3.0), (4.4, 9.8, 3.0), (4.4, 11.4, 0), (-4.4, 11.4, 0), 0.05, 'rustiron')
        m.slab((4.4, 9.8, -3.0), (-4.4, 9.8, -3.0), (-4.4, 11.4, 0), (4.4, 11.4, 0), 0.05, 'rustiron')
        for s in (-1, 1):
            q = [(s * 3.9, 9.6, 2.5), (s * 3.9, 9.6, -2.5), (s * 3.9, 11.1, 0)]
            m.both(q, 'oldwood', (0.95, 0.82, 0.7))
        for x in (-2, 2):
            m.beam((x, 5.2, 2.0), (x, 3.4, 4.0), 1.0, 0.3, 'rust', RUSTY)
        m.hit(-4, 4, -2.6, 2.6, 10)
        for i in range(8):
            m.stone((m.r.uniform(-3, 3), 0.1, m.r.uniform(2.6, 5.2)), m.r.uniform(0.25, 0.6), 'redrock')
        # a gallery up to it from the shaft
    a, b = (3.0, 12.5, 0.0), (9.4, 8.8, -3.4)
    m.beam(a, b, 2.0, 2.0, 'rustiron', (0.95, 0.9, 0.9))
    m.beam((a[0], a[1] - 1.1, a[2]), (b[0], b[1] - 1.1, b[2]), 0.3, 0.3, *ru)
    shed(m, -15, -7, 12, 7, 3.6, 1.7, 90, open_front=True)
    shed(m, -10, -20, 7, 5, 3.0, 1.3, 20, wall=('oldwood', (0.95, 0.8, 0.7)), ops={(0, 'f'): [dict(u=2, v=0, w=1.1, h=2.1, kind='door', leaf=('oldwood', W)), dict(u=5, v=1, w=1, h=1, frame=(0.6, 0.5, 0.4), cell=1)]})
    for z in (6.2, 7.0):
        m.box(-16, 15, 0.02, 0.12, z - 0.04, z + 0.04, 'rust', W, 'd')
    with m.near():
        for i in range(44):
            m.box(-15.8 + i * 0.7, -15.6 + i * 0.7, -0.05, 0.05, 5.9, 7.3, 'beam', (0.7, 0.55, 0.45), 'd')
    for i, x in enumerate((-9.0, -7.3, -5.6, 6.0)):
        cart(m, (x, 0.1, 6.6), i < 2)
    m.lamp((-2.2, 4.6, 3.5))
    m.lamp((3.0, 3.4, -14.3))
    return m


def cart(m, at, full):
    with m.push(at):
        P = [(-0.55, 0.35, 0.42), (0.55, 0.35, 0.42), (0.55, 0.35, -0.42), (-0.55, 0.35, -0.42)]
        Q = [(x * 1.3, 1.15, z * 1.25) for x, _, z in P]
        for i in range(4):
            j = (i + 1) % 4
            m.both([P[i], P[j], Q[j], Q[i]], 'rust', RUSTY)
        m.poly(Q if full else [(x, 0.5, z) for x, _, z in Q], 'rock' if full else 'rust', (0.8, 0.6, 0.5))
        for x in (-0.36, 0.36):
            for s in (-1, 1):
                c = [(x + 0.2 * math.cos(2 * math.pi * k / 8), 0.2 + 0.2 * math.sin(2 * math.pi * k / 8), s * 0.42) for k in range(8)]
                m.poly(c if s > 0 else c[::-1], 'rust', (0.6, 0.6, 0.6))
        m.hit(-0.7, 0.7, -0.5, 0.5, 1.2)


# ---- 8: the arch ------------------------------------------------------------------------------------------------------------------------
def rockloft(m, path, n, layer, tint, seed, rough=0.5, wave=5.0, buttress=None):
    """a body of rock along a path of (x, y, z, half wide, half deep, tilt): layered, eroded, never quite round"""
    import numpy as np
    r = np.random.default_rng(seed)
    K1 = r.normal(size=(24, 3)) / wave
    ph = r.uniform(0, 6.3, 24)

    def nz(p):
        v = np.array(p)
        a = (np.sin(K1[:8] @ v * 2.2 + ph[:8]).sum() * 0.5 + np.sin(K1[8:16] @ v * 5.5 + ph[8:16]).sum() * 0.3 + np.sin(K1[16:] @ v * 13 + ph[16:]).sum() * 0.14) / 3
        band = 0.35 * math.sin(p[1] * 2.1 + 1.2 * math.sin(p[1] * 0.7) + 0.5 * a) + 0.2 * math.sin(p[1] * 5.3 + a)
        return a * 1.0 + band
    P = np.array([q[:3] for q in path], float)
    rings = []
    for i, q in enumerate(path):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        z = np.array([0, 0, 1.0])
        x = np.cross(d, z)
        x /= np.linalg.norm(x)
        ring = []
        for j in range(n):
            a = -2 * math.pi * j / n
            c, s = math.cos(a), math.sin(a)
            k = (abs(c) ** 2.6 + abs(s) ** 2.6) ** (-1 / 2.6)
            p = P[i] + x * c * k * q[3] + z * s * k * q[4]
            p = p + (x * c + z * s) * rough * nz(p)
            ring.append(tuple(p))
        rings.append(ring)
    m.loft(rings, layer, tint, True)
    return rings


def strata(m, path, n, seed, rough=1.0, tint=(1.0, 0.94, 0.90), cap=False):
    """sandstone along a path of (x, y, z, half wide, half deep): its layers lie level whatever way the body goes: hard ones stand out as
    ledges, soft ones are worn back, each with its own colour; dark streaks run down from the top"""
    import numpy as np
    r = np.random.default_rng(seed)
    K1 = np.concatenate([r.normal(size=(8, 3)) * 0.16, r.normal(size=(8, 3)) * 0.42, r.normal(size=(8, 3)) * 1.1]) * (1, 0.55, 1)
    ph = r.uniform(0, 6.3, 24)
    amp = np.repeat([0.42, 0.20, 0.08], 8)
    k = np.random.default_rng(3)                            # the layers: the same in every body, so that they meet
    edges = np.cumsum(k.uniform(0.35, 2.1, 40)) - 6.0
    hard = k.uniform(-0.5, 0.5, 41)
    tones = np.array([(1.0, 0.93, 0.88), (1.12, 1.02, 0.92), (0.92, 0.82, 0.76), (1.22, 1.12, 1.0), (1.02, 0.86, 0.78)])[k.integers(0, 5, 41)]

    def layer_of(y):
        y = y + 0.25
        i = int(np.searchsorted(edges, y))
        e = edges[min(i, 39)] - y
        return i, hard[i] + (hard[min(i + 1, 40)] - hard[i]) * max(0.0, 1 - e / 0.18)

    P = np.array([q[:3] for q in path], float)
    f = np.arange(len(path))
    t = np.linspace(0, len(path) - 1, int((len(path) - 1) * 4) + 1)
    from scipy.interpolate import PchipInterpolator
    Q = PchipInterpolator(f, np.array(path, float))(t)
    rings = []
    for i, q in enumerate(Q):
        d = Q[min(i + 1, len(Q) - 1), :3] - Q[max(i - 1, 0), :3]
        d /= np.linalg.norm(d)
        z = np.array([0, 0, 1.0])
        x = np.cross(d, z)
        x /= np.linalg.norm(x)
        ring = []
        for j in range(n):
            a = -2 * math.pi * (j + 0.5) / n
            c, s_ = math.cos(a), math.sin(a)
            g = (abs(c) ** 3.2 + abs(s_) ** 3.2) ** (-1 / 3.2)
            o = q[:3] + x * c * g * q[3] + z * s_ * g * q[4]
            w = float((np.sin(K1 @ o + ph) * amp).sum())
            size = min(q[3], q[4])
            out = rough * min(size * 0.3, 1.0) * (0.55 * w + 0.62 * layer_of(o[1])[1])
            v = x * c + z * s_
            v[1] *= 0.35
            ring.append(o + v * out)
        rings.append(ring)
    R = np.array(rings)
    nx = np.roll(R, -1, 1) - np.roll(R, 1, 1)
    ny = np.zeros_like(R)
    ny[1:-1] = R[2:] - R[:-2]
    ny[0], ny[-1] = R[1] - R[0], R[-1] - R[-2]
    N = np.cross(nx, ny)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    T = 7.0
    for i in range(len(R) - 1):
        for j in range(n):
            j2 = (j + 1) % n
            idx = [(i, j), (i, j2), (i + 1, j2), (i + 1, j)]
            q = [R[a] for a in idx]
            c = sum(q) / 4
            nn = N[i, j]
            side = abs(nn[0]) > abs(nn[2])
            uv = [((p[2] if side else p[0]) / T + 0.13 * side, -(p[1] if abs(nn[1]) < 0.75 else p[2 if not side else 0]) / T) for p in q]
            streak = 0.5 + 0.5 * math.sin((c[2] if side else c[0]) * 1.9 + 1.7 * math.sin(c[1] * 0.12 + (c[0] + c[2]) * 0.3))
            dark = 1.0 - 0.30 * max(streak - 0.62, 0) / 0.38 * min(max((c[1] - 3) / 8, 0), 1)
            under = 1.12 if nn[1] < -0.3 else 1.0           # freshly broken, and lit by the sand
            tone = tones[layer_of(c[1])[0]] * tint * dark * under
            m.poly([tuple(p) for p in q], 'redrock', tuple(tone), uv, [tuple(N[a]) for a in idx])
    if cap:
        m.poly([tuple(p) for p in R[-1]], 'redrock', tint)


def arch():
    """a fin of red sandstone with a hole worn through it: a thick stump on one side, a lean leg on the other, 24 m high"""
    m = M('arch')
    r = m.r
    strata(m, [(-20.5, -4, 0, 8.0, 5.6), (-19.6, 1, 0.1, 6.4, 4.6), (-18.6, 6, 0.3, 5.2, 3.9), (-17.6, 11, 0.4, 4.7, 3.5), (-16.6, 16, 0.4, 4.4, 3.1), (-15.9, 20, 0.3, 3.6, 2.7), (-15.6, 22.6, 0.2, 2.0, 1.6), (-15.5, 23.3, 0.2, 0.4, 0.3)], 26, 4)
    strata(m, [(-17.5, 9, 0.3, 4.2, 3.2), (-14.0, 15.2, 0.3, 3.7, 3.0), (-9.0, 19.0, 0.1, 2.7, 2.6), (-3.0, 20.8, -0.3, 1.9, 2.3), (3.0, 20.6, -0.5, 1.6, 2.1), (8.2, 18.2, -0.4, 2.0, 2.2), (11.6, 13.6, -0.1, 2.3, 2.3),
               (12.9, 8.4, 0.2, 2.1, 2.2), (13.7, 3.8, 0.4, 2.7, 2.7), (14.6, 0.4, 0.5, 3.9, 3.7), (15.4, -4, 0.6, 5.4, 5.0)], 24, 7)
    # the stub of another fin, and what has fallen from the hole
    strata(m, [(23.4, -3, -5, 5.0, 3.6), (23.2, 2, -5, 4.2, 2.9), (22.8, 6, -5.1, 3.5, 2.4), (22.5, 9.2, -5.2, 2.8, 1.9), (22.4, 11.2, -5.2, 1.5, 1.1), (22.4, 11.7, -5.2, 0.3, 0.3)], 18, 9)
    for i in range(22):
        a = r.uniform(0, 2 * math.pi)
        q = r.uniform(2, 12)
        s = r.uniform(0.3, 1.0) ** 2 * 2.1
        x, z = -2 + q * math.cos(a) * 1.2, 1.0 + q * math.sin(a) * 0.75
        if abs(z) < 2.2 and abs(x) < 6:                     # the way through stays free
            continue
        m.stone((x, s * 0.3, z), s, 'redrock', mul((1.05, 0.97, 0.92), r.uniform(0.85, 1.1)), 0.62, 7, 1.25)
        if s > 0.9:
            m.hit_round(x, z, s, 2)
    m.hit(-26.5, -13.0, -5.0, 5.0, 23)
    m.hit(10.5, 18.8, -4, 4.6, 20)
    m.hit(18.8, 28, -8.2, -2, 11)
    return m


# ---- 9: the sawmill -----------------------------------------------------------------------------------------------------------------------
def logpile(m, x0, x1, z0, L, rows, r=0.24, seed=0):
    """round logs lying along z, stacked"""
    k = random.Random(seed)
    n = int((x1 - x0) / (2 * r))
    for j in range(rows):
        for i in range(n - j):
            x = x0 + r + (i + j * 0.5) * 2 * r + k.uniform(-0.02, 0.02)
            y = r + j * r * 1.72
            q = r * k.uniform(0.82, 1.02)
            a, b = (x, y, z0 + k.uniform(-0.25, 0.25)), (x + k.uniform(-0.04, 0.04), y, z0 + L + k.uniform(-0.25, 0.25))
            outer = j == rows - 1 or i == 0 or i == n - j - 1 or j == 0
            if outer or True:
                m.log(a, b, q, mul((1.15, 1.02, 0.92), k.uniform(0.75, 1.15)), 6 if not outer else 7, 'bark', q * 0.9)
    m.hit(x0, x1, z0, z0 + L, rows * r * 1.75)


def planks(m, x, z, L=4.0, w=1.2, h=1.0, tint=(1.15, 0.95, 0.72), turn=0):
    with m.yaw((x, 0, z), turn):
        n = max(2, int(h / 0.16))
        for i in range(n):
            y = 0.12 + i * h / n
            m.box(-L / 2 + m.r.uniform(-0.05, 0.05), L / 2 + m.r.uniform(-0.05, 0.05), y, y + h / n * 0.72, -w / 2, w / 2, 'boards', mul(tint, m.r.uniform(0.85, 1.08)), '')
        for u in (-L * 0.35, 0, L * 0.35):
            m.box(u - 0.05, u + 0.05, 0, 0.12, -w / 2, w / 2, 'beam', W, 'd')
        m.hit(-L / 2, L / 2, -w / 2, w / 2, h)


def sawmill():
    m = M('sawmill')
    wood = (0.72, 0.56, 0.42)
    L, D, h = 26.0, 10.0, 5.0
    # the long hall, half open: posts, a roof of iron, the saw bench under it
    for i in range(8):
        u = -L / 2 + 0.2 + (L - 0.4) * i / 7
        for z in (-D / 2 + 0.1, D / 2 - 0.1):
            m.beam((u, FOOT, z), (u, h, z), 0.26, 0.26, 'beam', wood)
        for s in (-1, 1):
            z = s * (D / 2 - 0.1)
            m.beam((u, h - 1.2, z), (u, h - 0.05, z - s * 1.2), 0.14, 0.14, 'beam', wood)
        m.beam((u, h + 0.1, -D / 2), (u, h + 0.1, D / 2), 0.2, 0.28, 'beam', wood)
        m.beam((u, h, -D / 2 + 0.4), (u, h + 2.8, 0), 0.14, 0.2, 'beam', wood)
        m.beam((u, h, D / 2 - 0.4), (u, h + 2.8, 0), 0.14, 0.2, 'beam', wood)
    for z in (-D / 2 + 0.1, D / 2 - 0.1):
        m.beam((-L / 2, h, z), (L / 2, h, z), 0.24, 0.3, 'beam', wood)
    m.gable(L, D, h + 0.2, 3.0, 1.0, 0.8, 'rustiron', (1.05, 0.98, 0.95), th=0.05, under=('boards', (0.62, 0.5, 0.4)), edge=('beam', wood), ridge=('rustiron', (0.8, 0.8, 0.8)), snow=0.3)
    m.flat([(-L / 2, D / 2), (L / 2, D / 2), (L / 2, -D / 2), (-L / 2, -D / 2)], 0.06, 'boards', (0.72, 0.6, 0.48))
    # the back and one end are boarded; an engine room of stone with a tall chimney
    for a, b in (((L / 2, -D / 2), (-L / 2, -D / 2)), ((-L / 2, -D / 2), (-L / 2, D / 2))):
        with m.wall(a, b, 0):
            m.both([(0, FOOT, 0), (m.L, FOOT, 0), (m.L, h, 0), (0, h, 0)], 'vboard', (0.92, 0.74, 0.58))
    for s in (-1, 1):
        q = [(s * L / 2, h + 0.2, s * D / 2), (s * L / 2, h + 0.2, -s * D / 2), (s * L / 2, h + 3.2, 0)]
        m.both(q, 'vboard', (0.92, 0.74, 0.58))
    m.sign2(0, h + 0.45, D / 2 + 0.55, 6.0, 1.5, 'sawmill')
    with m.push((-L / 2 - 4.5, 0, -1.0)):
        y = shell(m, 8.0, 8.0, [(4.2, 'blocks', (1.1, 0.9, 0.78))], {(0, 'f'): [dict(u=2, v=1.2, w=1.3, h=1.8, frame=(0.6, 0.55, 0.5), cell=2, arch=True), dict(u=5.4, v=0, w=2.2, h=3.0, kind='barn', leaf=('oldwood', W))], (0, 'l'): spread(8, 2, None, v=1.2, w=1.2, h=1.7, frame=(0.6, 0.55, 0.5), cell=2)}, ('blocks', W), gable=(2.4, 'vboard', (0.9, 0.74, 0.6), 'x', []))
        m.gable(8, 8, y, 2.4, 0.4, 0.4, 'rustiron', W, th=0.05, edge=('beam', wood), ridge=('rustiron', W), snow=0.3)
        m.lathe((-2.4, 0, -2.0), [(0.75, 0), (0.55, 14.5), (0.68, 14.6), (0.68, 15.1), (0.4, 15.1)], 12, 'blocks', (1.25, 0.72, 0.58))
        m.smoke(-2.4, 15.3, -2.0)
    # saw bench with its blade, a log on the carriage, a conveyor to the heap of dust
    m.box(-7, 7, 0.06, 0.55, 0.9, 1.0, 'rust', W, '')
    m.box(-7, 7, 0.06, 0.55, -0.2, -0.1, 'rust', W, '')
    m.box(-0.7, 0.7, 0.1, 1.1, 1.3, 2.1, 'paint', (0.30, 0.42, 0.34), 'd')
    n = 20
    c = [(0.72 * math.cos(2 * math.pi * k / n), 1.0 + 0.72 * math.sin(2 * math.pi * k / n), 1.15) for k in range(n)]
    m.both(c, 'paint', (0.95, 0.97, 1.0))
    m.log((-6.2, 0.95, 0.4), (-0.6, 0.95, 0.4), 0.34, (1.1, 1, 0.9), 9)
    m.beam((4, 1.0, -2), (13.5, 6.2, -2.4), 0.8, 0.25, 'rust', W)
    m.lathe((14.5, 0, -2.4), [(4.0, -0.3), (2.9, 1.1), (1.5, 2.9), (0.5, 3.9), (0, 4.1)], 14, 'canvas', (1.25, 0.95, 0.62))
    m.hit_round(14.5, -2.4, 2.6, 3.5)
    # logs on one side, sawn planks on the other
    logpile(m, 7.0, 14.0, 8.0, 5.0, 6, 0.27, 1)
    logpile(m, -14.5, -8.5, 8.4, 4.6, 5, 0.25, 2)
    for i in range(6):
        planks(m, -4.5 + (i % 3) * 4.7, 8.2 + (i // 3) * 2.4, 4.0, 1.3, 0.7 + 0.35 * ((i * 7) % 3), turn=0)
    m.hit(-L / 2, L / 2, -D / 2, -D / 2 + 0.3, 6)
    for i in range(8):
        m.hit_round(-L / 2 + 0.2 + (L - 0.4) * i / 7, D / 2 - 0.1, 0.2, 5)
    m.lamp((-6, 4.4, D / 2 - 0.3))
    m.lamp((6, 4.4, D / 2 - 0.3))
    return m


# ---- 10: the watermill ---------------------------------------------------------------------------------------------------------------------
def mill():
    m = M('mill')
    L, D = 9.0, 7.5
    st, wood = ('rubble', (1.02, 0.96, 0.88)), (0.36, 0.26, 0.2)
    win = dict(v=0.95, w=0.95, h=1.15, frame=WHITE, cell=0, lintel=('beam', wood), sill=('ashlar', (1.2, 1.15, 1.05)), dep=0.32)
    y = shell(m, L, D, [(2.9, *st), (2.5, 'plaster', (1.12, 1.02, 0.84))], {(0, 'f'): front(L, 3, 1, win, dict(v=0, w=1.2, h=2.2, kind='door', leaf=('door', (0.75, 0.8, 0.7)), lintel=('beam', wood), dep=0.32)), (1, 'f'): spread(L, 3, None, **dict(win, dep=0.1, trim=('beam', wood, 0.12), lintel=None, sill=None)),
                                                                               (1, 'l'): spread(D, 2, None, **dict(win, dep=0.1, trim=('beam', wood, 0.12), lintel=None, sill=None)), (0, 'l'): spread(D, 1, None, **win)}, ('rubble', W), y0=0.3, gable=(3.9, 'plaster', (1.12, 1.02, 0.84), 'x', [dict(win, u=D / 2, v=0.7, dep=0.1, trim=('beam', wood, 0.12), lintel=None, sill=None)]))
    for k, (a, b) in enumerate((((-L / 2, D / 2), (L / 2, D / 2)), ((L / 2, D / 2), (L / 2, -D / 2)), ((-L / 2, -D / 2), (-L / 2, D / 2)))):
        with m.wall(a, b, 3.2):
            for v in (0.09, 2.41):
                m.box(0, m.L, v - 0.1, v + 0.1, 0, 0.04, 'beam', wood, 'b')
            for u in [0.1, m.L - 0.1] + [m.L * i / (3 if k == 0 else 2) for i in range(1, 3 if k == 0 else 2)]:
                m.box(u - 0.09, u + 0.09, 0.19, 2.31, 0, 0.04, 'beam', wood, 'bud')
    tl = ('tiles', (1.1, 0.88, 0.76))
    m.gable(L, D, y, 3.9, 0.5, 0.5, *tl, th=0.13, under=('boards', wood), edge=('beam', wood), rafters=0.8, barge=0.22, ridge=('tiles', (1, 0.8, 0.7)))
    m.chimney(-2.6, -0.8, y + 1.5, y + 4.7, 0.75, 0.65, 'blocks', (1.2, 0.8, 0.65))
    # the wheel on the right gable, in its race; the flume that feeds it from behind
    X = L / 2 + 1.35
    with m.on('move_wheel'):
        R, n, w = 2.6, 16, 0.65
        for s in (-1, 1):
            for r0, r1 in ((R - 0.42, R),):
                for j in range(n):
                    a, b = 2 * math.pi * j / n, 2 * math.pi * (j + 1) / n
                    q = [(s * w, r0 * math.sin(a), r0 * math.cos(a)), (s * w, r1 * math.sin(a), r1 * math.cos(a)), (s * w, r1 * math.sin(b), r1 * math.cos(b)), (s * w, r0 * math.sin(b), r0 * math.cos(b))]
                    m.both(q, 'oldwood', (0.9, 0.8, 0.68))
            for j in range(8):
                a = math.pi * j / 4
                m.beam((s * w * 0.9, 0.1 * math.sin(a), 0.1 * math.cos(a)), (s * w * 0.9, (R - 0.2) * math.sin(a), (R - 0.2) * math.cos(a)), 0.13, 0.13, 'beam', (0.72, 0.6, 0.5))
        for j in range(n):
            a = 2 * math.pi * j / n
            p, q = (R * math.sin(a), R * math.cos(a)), ((R - 0.5) * math.sin(a + 0.22), (R - 0.5) * math.cos(a + 0.22))
            m.both([(-w, *p), (w, *p), (w, *q), (-w, *q)], 'oldwood', (0.8, 0.72, 0.6))
        m.log((-1.4, 0, 0), (0.95, 0, 0), 0.17, (1.0, 0.85, 0.7), 8, 'beam')
    m.info['move'] = {'wheel': dict(at=[X, 1.75, 0.4], axis=[1, 0, 0], kind='turn', speed=0.55)}
    m.box(X + 0.85, X + 1.3, FOOT, 2.0, -5.5, 4.5, 'rubble', W, 'd')
    m.box(X - 1.0, X + 0.9, FOOT, -0.62, -5.5, 4.5, 'paint', (0.13, 0.17, 0.15), 'd')
    m.box(X + 0.6, X + 1.45, 2.0, 2.15, 0.0, 0.8, 'beam', wood, '')
    for z0, z1, yy in ((-9.5, -1.0, 4.45),):        # the flume on trestles
        m.beam((X, yy, z0), (X, yy, z1), 1.0, 0.10, 'oldwood', (0.85, 0.75, 0.65))
        for s in (-1, 1):
            m.beam((X + s * 0.5, yy + 0.25, z0), (X + s * 0.5, yy + 0.25, z1), 0.08, 0.5, 'oldwood', (0.85, 0.75, 0.65))
        m.poly([(X - 0.45, yy + 0.35, z1), (X + 0.45, yy + 0.35, z1), (X + 0.45, yy + 0.35, z0), (X - 0.45, yy + 0.35, z0)], 'paint', (0.24, 0.32, 0.32))
        for z in (-9.2, -6.2, -3.2):
            for s in (-1, 1):
                m.beam((X + s * 0.9, FOOT, z), (X + s * 0.4, yy, z), 0.18, 0.18, 'beam', (0.65, 0.55, 0.46))
            m.beam((X - 0.7, 1.5, z), (X + 0.7, 1.5, z), 0.12, 0.14, 'beam', (0.65, 0.55, 0.46))
    P = [(4.72, -0.95), (4.62, -0.55), (4.2, 0.35), (3.4, 1.0), (1.6, 2.4), (0.0, 2.9), (-0.55, 3.0)]                      # the water falls over the wheel
    for (y0, z0), (y1, z1) in zip(P, P[1:]):
        m.both([(X - 0.4, y0, z0), (X + 0.4, y0, z0), (X + 0.4, y1, z1), (X - 0.4, y1, z1)], 'snow', (1.0, 1.08, 1.08))
    m.hit(X - 1.0, X + 1.4, -5.5, 4.5, 4)
    with m.push((-1.9, 0, D / 2 + 0.65)):
        m.lathe((0, 0.62, 0), [(0.62, -0.12), (0.62, 0.12)], 14, 'ashlar', (1.2, 1.15, 1.05)) if False else None
        c = [(0.62 * math.cos(2 * math.pi * k / 14), 0.62 + 0.62 * math.sin(2 * math.pi * k / 14)) for k in range(14)]
        m.poly([(a, b, 0.0) for a, b in c], 'ashlar', (1.2, 1.15, 1.05))
        m.loft([[(a, b, -0.24) for a, b in c], [(a, b, 0.0) for a, b in c]], 'ashlar', (1.2, 1.15, 1.05), False)
    m.pile((-L / 2, D / 2 - 1), (-L / 2, -D / 2 + 1), 1.4)
    m.lamp((0.95, 2.6, D / 2 + 0.2))
    return m


# ---- 11: the lodge --------------------------------------------------------------------------------------------------------------------------
def lodge():
    m = M('lodge')
    logs, dk = (0.95, 0.70, 0.48), (0.55, 0.42, 0.32)
    L, D = 20.0, 11.0
    win = dict(v=0.8, w=1.5, h=1.6, frame=dk, cell=3, trim=('beam', dk, 0.14), dep=0.14)
    fo = spread(L, 7, None, 0.4, **win)
    fo[3] = dict(fo[3], v=0, w=2.2, h=2.5, kind='door', leaf=('door', (0.8, 0.7, 0.6)), pane=True)
    ops = {(0, 'f'): fo, (0, 'l'): spread(D, 3, None, **win), (0, 'r'): spread(D, 3, None, **win)}
    y = shell(m, L, D, [(3.1, 'logwall', logs)], ops, ('fieldstone', (0.95, 0.95, 1.0)), y0=0.75, gable=(5.4, 'logwall', logs, 'x', [dict(win, u=D / 2, v=0.7, w=1.8, h=1.7), ]))
    with m.near():
        for sx in (-1, 1):
            for sz in (-1, 1):
                for i in range(11):
                    yy = 0.75 + 0.14 + i * 0.28
                    if i % 2:
                        m.log((sx * L / 2, yy, sz * (D / 2 - 0.1)), (sx * (L / 2 + 0.4), yy, sz * (D / 2 - 0.1)), 0.14, logs, 7, 'beam')
                    else:
                        m.log((sx * (L / 2 - 0.1), yy, sz * D / 2), (sx * (L / 2 - 0.1), yy, sz * (D / 2 + 0.4)), 0.14, logs, 7, 'beam')
    top = ('slate', (0.62, 0.60, 0.62))
    m.gable(L, D, y, 5.4, 1.1, 1.0, *top, th=0.2, under=('boards', (0.9, 0.7, 0.52)), edge=('beam', dk), rafters=1.0, barge=0.35, ridge=top, snow=0.52)
    # the great gable in the middle: glass from the floor to the ridge
    G, P2 = 8.0, 3.4
    with m.push((0, 0, D / 2 + P2 / 2)):
        shut = m.solid['box'][:]
        g = dict(v=0.1, w=1.65, h=2.75, frame=dk, cell=3, dep=0.12)
        go = spread(G, 4, None, 0.2, **g)
        go[1] = dict(go[1], kind='door', leaf=('door', (0.9, 0.75, 0.6)), pane=True)
        shell(m, G, P2, [(3.1, 'boards', mul(logs, 0.9))], {(0, 'f'): go, (0, 'l'): [dict(g, u=P2 / 2)], (0, 'r'): [dict(g, u=P2 / 2)]}, ('fieldstone', (0.95, 0.95, 1.0)), y0=0.75)
        m.solid['box'] = shut
        rise = 5.0
        with m.wall((-G / 2, P2 / 2), (G / 2, P2 / 2), y):
            pr = lambda u: rise * (1 - abs(u - G / 2) / (G / 2))  # noqa: E731
            m.panel(G, 0, [(0, 0), (G / 2, rise), (G, 0)], [dict(g, u=G / 2 - 0.95, v=0.3, w=1.7, h=2.9), dict(g, u=G / 2 + 0.95, v=0.3, w=1.7, h=2.9), dict(g, u=G / 2 - 2.45, v=0.3, w=1.0, h=1.15), dict(g, u=G / 2 + 2.45, v=0.3, w=1.0, h=1.15)], 'boards', mul(logs, 0.9))
            m.beam((0, 0.05, 0.12), (G, 0.05, 0.12), 0.22, 0.3, 'beam', dk)
        for s in (-1, 1):                        # great raking posts
            m.log((s * (G / 2 + 0.9), 0.1, P2 / 2 + 1.5), (s * (G / 2 - 0.1), y + 0.2, P2 / 2 + 0.7), 0.2, logs, 8, 'beam')
            m.log((s * 0.0 + s * G / 2, y + 0.05, P2 / 2 + 0.75), (0, y + rise * 0.98, P2 / 2 + 0.75), 0.15, logs, 7, 'beam')
        with m.yaw((0, 0, -3.0), 90):
            m.gable(P2 + 6.0, G, y, rise, 0.8, 1.2, *top, th=0.2, under=('boards', (0.9, 0.7, 0.52)), edge=('beam', dk), rafters=1.0, barge=0.35, ridge=top, snow=0.52)
    # a wide deck with steps, lanterns, a stone chimney
    m.box(-L / 2, L / 2, FOOT, 0.7, D / 2, D / 2 + 5.4, 'boards', (0.72, 0.6, 0.5), 'b')
    for a, b in (((-L / 2 + 0.1, D / 2 + 5.3), (-3.0, D / 2 + 5.3)), ((3.0, D / 2 + 5.3), (L / 2 - 0.1, D / 2 + 5.3)), ((-L / 2 + 0.1, D / 2), (-L / 2 + 0.1, D / 2 + 5.3)), ((L / 2 - 0.1, D / 2 + 5.3), (L / 2 - 0.1, D / 2))):
        k = max(1, int(math.hypot(a[0] - b[0], a[1] - b[1]) / 2.2))
        for i in range(k + 1):
            t = i / k
            x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            m.log((x, 0.6, z), (x, 1.75, z), 0.09, logs, 6, 'beam')
        for h in (1.15, 1.65):
            m.log((a[0], h, a[1]), (b[0], h, b[1]), 0.065, logs, 6, 'beam')
        with m.on('snow'):
            m.beam((a[0], 1.78, a[1]), (b[0], 1.78, b[1]), 0.15, 0.13, 'snow')
    m.steps(-2.6, 2.6, D / 2 + 5.4, 0.7, 4, 0.36, 'boards', (0.75, 0.62, 0.5))
    m.solid['box'] = [[0, 0, L / 2, D / 2, 0, 9], [0, D / 2 + 2.7, L / 2, 2.7, 0, 1.6]]
    m.chimney(-6.0, -1.5, y + 1.0, y + 7.0, 1.6, 1.1, 'fieldstone', (0.95, 0.95, 1.0))
    m.chimney(6.5, 1.5, y + 1.0, y + 6.6, 1.1, 0.9, 'fieldstone', (0.95, 0.95, 1.0))
    m.sign2(0, y - 0.75, D / 2 + P2 + 0.05, 3.2, 0.62, 'lodge', 0.1)
    for x in (-8.4, -4.6, 4.6, 8.4):
        m.lamp((x, 2.9, D / 2 + 0.3), 0.12)
    for x in (-3.0, 3.0):
        m.lamp((x, 1.95, D / 2 + 5.3), 0.12)
    with m.near():
        for i in range(2):
            table(m, -7.0 + i * 13.5, 0.7, D / 2 + 3.2)
        for i in range(8):
            u = 8.2 + i * 0.16
            m.box(u, u + 0.09, 0.75, 2.75, D / 2 + 0.06, D / 2 + 0.09, 'paint', [(0.9, 0.2, 0.15), (0.2, 0.4, 0.8), (0.95, 0.8, 0.2), (0.9, 0.9, 0.9)][i % 4], 'b')
    m.pile((L / 2, D / 2 - 1), (L / 2, -D / 2 + 1), 1.8, 0.6, roof=True)
    return m


# ---- 12: the mast ----------------------------------------------------------------------------------------------------------------------------
def mast():
    m = M('mast')
    H = 62.0
    n = 26
    for i in range(n):                           # red and white by turns
        col = (0.80, 0.10, 0.08) if (i // 4) % 2 == 0 else (1.15, 1.15, 1.12)
        lattice(m, (0, H * i / n, 0), (0, H * (i + 1) / n, 0), 1.1, 1.1, 1, 0.055, 'paint', col, 3)
    m.box(-1.2, 1.2, FOOT, 0.4, -1.2, 1.2, 'concrete', W, 'd')
    for k in range(3):                           # stays
        a = 2 * math.pi * k / 3 + math.pi / 6
        for h in (20, 40, 58):
            q = (24 if h > 30 else 15)
            m.tube((0.4 * math.cos(a), h, 0.4 * math.sin(a)), (q * math.cos(a), 0.3, q * math.sin(a)), 0.022, 'paint', (0.35, 0.36, 0.38), 3)
        for q in (15, 24):
            x, z = q * math.cos(a), q * math.sin(a)
            m.box(x - 0.6, x + 0.6, FOOT, 0.45, z - 0.6, z + 0.6, 'concrete', W, 'd')
            m.hit_round(x, z, 0.6, 2)
    for h, a in ((34, 0.5), (44, 2.4), (50, 4.2)):   # dishes and drums
        with m.push((0.9 * math.cos(a), h, 0.9 * math.sin(a)), (-math.sin(a), 0, math.cos(a)), (math.cos(a), 0, math.sin(a))):
            m.lathe((0, 0, 0), [(0.9, 0), (0.9, 0.5), (0, 0.62)], 14, 'paint', (1.1, 1.1, 1.08))
            m.lathe((0, 0, 0), [(0, -0.2), (0.9, 0)], 14, 'paint', (0.8, 0.8, 0.8))
    m.tube((0, H, 0), (0, H + 5, 0), 0.05, 'paint', (1.1, 1.1, 1.1), 5)
    for h in (H + 0.4, 31.0):
        with m.push((0, h, 0)):
            for k in range(4):
                a = k * math.pi / 2
                m.poly([(0.75 * math.cos(a) - 0.18 * math.sin(a) * s, v, 0.75 * math.sin(a) + 0.18 * math.cos(a) * s) for s, v in ((1, -0.25), (-1, -0.25), (-1, 0.25), (1, 0.25))], 'paint', (2.0, 0.12, 0.06), mat='glow')
    m.info['beacon'] = [[0, H + 0.4, 0]]
    m.hit_round(0, 0, 0.9, 30)
    with m.push((5.5, 0, -4.0)):
        y = shell(m, 4.6, 3.4, [(2.6, 'iron', (0.75, 0.85, 0.8))], {(0, 'f'): [dict(u=1.2, v=0, w=1.0, h=2.1, kind='door', leaf=('paint', (0.32, 0.42, 0.38)), dep=0.05), dict(u=3.3, v=1.4, w=0.9, h=0.6, kind='dark', dep=0.05)]}, ('concrete', W))
        m.slab((-2.6, y, 2.1), (2.6, y, 2.1), (2.6, y + 0.5, -2.1), (-2.6, y + 0.5, -2.1), 0.1, 'iron', (0.7, 0.72, 0.74))
        with m.on('snow'):
            m.slab((-2.55, y + 0.36, 2.05), (2.55, y + 0.36, 2.05), (2.55, y + 0.86, -2.05), (-2.55, y + 0.86, -2.05), 0.36, 'snow', W, under=('snow', W), edge=('snow', W))
        m.lamp((0.2, 2.5, 1.95))
    P = [(-4, -7), (9, -7), (9, 5), (-4, 5)]
    m.railing(P, 0, 2.0, 'netting', (0.8, 0.8, 0.8), True)
    for i in range(4):
        a, b = P[i], P[(i + 1) % 4]
        k = int(math.hypot(b[0] - a[0], b[1] - a[1]) / 3)
        for j in range(k):
            t = j / k
            m.tube((a[0] + (b[0] - a[0]) * t, FOOT * 0.5, a[1] + (b[1] - a[1]) * t), (a[0] + (b[0] - a[0]) * t, 2.1, a[1] + (b[1] - a[1]) * t), 0.035, 'paint', STEEL, 4)
    return m


# ---- 13: the observatory -------------------------------------------------------------------------------------------------------------------------
def dome(m, c, R, slit=0.0, turn=0.0, tint=(1.18, 1.18, 1.16)):
    n, rows = 28, 7
    P = lambda i, j: (c[0] + R * math.cos(math.pi / 2 * i / rows) * math.cos(-2 * math.pi * j / n + turn), c[1] + R * math.sin(math.pi / 2 * i / rows), c[2] + R * math.cos(math.pi / 2 * i / rows) * math.sin(-2 * math.pi * j / n + turn))  # noqa: E731
    N = lambda p: norm(sub(p, c))  # noqa: E731
    for i in range(rows):
        for j in range(n):
            if slit and j in (0, n - 1) and i < rows:
                continue
            q = [P(i, j), P(i, (j + 1) % n), P(i + 1, (j + 1) % n), P(i + 1, j)]
            q = q if i < rows - 1 else q[:3]
            m.poly(q, 'paint', mul(tint, 1.0 if j % 2 else 0.97), None, [N(p) for p in q])
    for j in range(0, n, 2):                     # seams
        for i in range(rows):
            m.tube(P(i, j), P(i + 1, j), 0.03, 'paint', mul(tint, 0.85), 3)
    if slit:                                     # the shutter's rails and the dark inside
        for j in (1, n - 1):
            for i in range(rows):
                a, b = P(i, j), P(i + 1, j)
                m.tube(tuple(c[k] + (a[k] - c[k]) * 1.02 for k in range(3)), tuple(c[k] + (b[k] - c[k]) * 1.02 for k in range(3)), 0.12, 'paint', mul(tint, 0.9), 4)
        for i in range(rows):
            k = 0.86
            q = [P(i, 1), P(i, n - 1), P(i + 1, n - 1), P(i + 1, 1)]
            q = [tuple(c[t] + (p[t] - c[t]) * k for t in range(3)) for p in q]
            m.poly(q[::-1] if i < rows - 1 else q[:3][::-1], 'paint', (0.03, 0.03, 0.035))
    m.lathe((c[0], c[1] - 0.35, c[2]), [(R + 0.12, 0), (R + 0.12, 0.35), (R - 0.05, 0.38)], n, 'paint', mul(tint, 0.8))
    with m.on('snow'):
        m.lathe((c[0], c[1] - 0.02, c[2]), [(R + 0.14, 0), (R + 0.3, 0.12), (R + 0.02, 0.4)], n, 'snow')


def observatory():
    m = M('observatory')
    wh, q = ('plaster', (1.14, 1.13, 1.09)), ('ashlar', (1.3, 1.27, 1.2))
    R = 6.4
    ring = circle(R, 20)
    for a, b in zip(ring, ring[1:] + ring[:1]):
        with m.wall(a, b, 0):
            m.poly([(0, FOOT, 0), (m.L, FOOT, 0), (m.L, 1.0, 0), (0, 1.0, 0)], *q)
            m.poly([(0, 1.0, 0), (m.L, 1.0, 0), (m.L, 7.0, 0), (0, 7.0, 0)], *wh)
    m.sweep(ring, 6.4, [(0, 0), (0.25, 0.1), (0.35, 0.4), (0.35, 0.6), (0, 0.65)], *q)
    m.sweep(ring, 0.9, [(0, 0), (0.12, 0.0), (0.12, 0.2), (0, 0.28)], *q)
    dome(m, (0, 7.2, 0), R - 0.1, 1.0, -math.pi / 2 + 0.6 + math.pi)
    # the walk round the dome
    m.railing(circle(R + 0.75, 20), 6.95, 1.0, 'bars', (0.55, 0.57, 0.6), True)
    m.lathe((0, 6.75, 0), [(R, 0), (R + 0.85, 0.05), (R + 0.85, 0.2), (R, 0.2)], 20, *q, False)
    with m.push((11.2, 0, -0.5)):                # the wing
        L, D = 13.0, 8.0
        win = dict(v=1.0, w=1.2, h=1.7, frame=(0.35, 0.36, 0.38), cell=0, lintel=q, sill=q, dep=0.32)
        y = shell(m, L, D, [(3.4, *wh), (3.0, *wh)], {(0, 'f'): front(L, 4, 1, win, dict(v=0, w=1.6, h=2.6, kind='door', leaf=('door', (0.6, 0.65, 0.7)), pane=True, dep=0.4, trim=(*q, 0.2))), (1, 'f'): spread(L, 4, None, **win), (0, 'r'): spread(D, 2, None, **win), (1, 'r'): spread(D, 2, None, **win), (0, 'b'): spread(L, 3, None, **win)}, ('ashlar', (1.1, 1.08, 1.02)), y0=0.5)
        P = [(-L / 2, D / 2), (L / 2, D / 2), (L / 2, -D / 2), (-L / 2, -D / 2)]
        m.sweep(P, y - 0.1, [(0, 0), (0.2, 0.06), (0.35, 0.3), (0.35, 0.5), (0, 0.55)], *q)
        m.flat(P, y + 0.42, 'concrete', (0.8, 0.8, 0.8))
        with m.on('snow'):
            m.box(-L / 2 - 0.3, L / 2 + 0.3, y + 0.4, y + 0.75, -D / 2 - 0.3, D / 2 + 0.3, 'snow', W, 'd')
        m.railing(P, y + 0.45, 1.0, 'bars', (0.55, 0.57, 0.6), True)
        with m.push((3.2, y + 0.4, 0)):          # a second, small dome on the roof
            for a, b in zip(circle(2.3, 16), circle(2.3, 16)[1:] + circle(2.3, 16)[:1]):
                with m.wall(a, b, 0):
                    m.poly([(0, 0, 0), (m.L, 0, 0), (m.L, 1.5, 0), (0, 1.5, 0)], *wh)
            dome(m, (0, 1.6, 0), 2.3, 0.0)
        m.steps(-L / 2 + 3.3, -L / 2 + 6.4, D / 2 + 0.1, 0.5, 3, 0.36, *q)
        m.lamp((-L / 2 + 4.9, 3.6, D / 2 + 0.3), 0.12)
        m.tube((-4, y + 0.4, -2), (-4, y + 6.5, -2), 0.05, 'paint', STEEL, 5)
        m.box(-4.5, -3.5, y + 5.6, y + 5.66, -2.03, -1.97, 'paint', STEEL, '')
    m.hit_round(0, 0, R + 0.3, 12)
    # a terrace with a wall and a telescope for visitors
    T = [(-9.0, 9.5), (17.5, 9.5)]
    m.box(-9.2, 17.7, FOOT, 0.12, 4.0, 9.7, 'slabs', (1.0, 1.0, 1.0), 'd')
    m.box(-9.2, 3.5, 0.1, 1.0, 9.3, 9.7, 'rubble', W, 'd')
    m.box(7.5, 17.7, 0.1, 1.0, 9.3, 9.7, 'rubble', W, 'd')
    m.hit(-9.2, 3.5, 9.3, 9.7, 1)
    m.hit(7.5, 17.7, 9.3, 9.7, 1)
    m.tube((-5, 0.1, 8.4), (-5, 1.35, 8.4), 0.06, 'paint', STEEL, 6)
    m.tube((-5.0, 1.32, 8.1), (-5.0, 1.62, 8.9), 0.12, 'paint', (0.3, 0.42, 0.55), 8, 0.16)
    return m


# ---- 14: the castle -------------------------------------------------------------------------------------------------------------------------------
def ragged(m, a, b, y0, hs, t, layer, tint, holes=()):
    """a ruined wall from a to b (x, z), t thick, its top through the heights hs; both faces, the broken crest and the ends"""
    dx, dz = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dz)
    d = (dx / L, dz / L)
    n = (-d[1], d[0])
    k = len(hs) - 1
    A = (a[0] + n[0] * t / 2, a[1] + n[1] * t / 2), (b[0] + n[0] * t / 2, b[1] + n[1] * t / 2)
    B = (b[0] - n[0] * t / 2, b[1] - n[1] * t / 2), (a[0] - n[0] * t / 2, a[1] - n[1] * t / 2)
    prof = [(L * i / k, h) for i, h in enumerate(hs)]
    h2 = [h + m.r.uniform(-0.25, 0.25) for h in hs]
    prof2 = [(L * i / k, h) for i, h in enumerate(h2[::-1])]
    with m.wall(*A, y0):
        if m.f.n[0] * n[0] + m.f.n[2] * n[1] < 0:
            pass
        m.panel(L, FOOT * 1.4, prof, [dict(o, dep=t * 0.98, kind='hole2') for o in holes], layer, tint)
    with m.wall(*B, y0):
        m.panel(L, FOOT * 1.4, prof2, [dict(o, u=L - o['u'], dep=0.05, kind='hole2') for o in holes], layer, tint)
    P = lambda i, s, h: (a[0] + d[0] * L * i / k + n[0] * s * t / 2, y0 + h, a[1] + d[1] * L * i / k + n[1] * s * t / 2)  # noqa: E731
    for i in range(k):
        m.poly([P(i, 1, hs[i]), P(i + 1, 1, hs[i + 1]), P(i + 1, -1, h2[i + 1]), P(i, -1, h2[i])], layer, mul(tint, 0.9))
    for i, s in ((0, 1), (k, -1)):
        q = [P(i, -1, FOOT * 1.4), P(i, 1, FOOT * 1.4), P(i, 1, hs[i]), P(i, -1, h2[i])]
        m.poly(q if s > 0 else q[::-1], layer, tint)
    with m.yaw((0, 0, 0), 0):
        cx, cz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        m.solid['box'].append([round(cx, 2), round(cz, 2), round(L / 2, 2), round(t / 2 + 0.1, 2), round(math.atan2(-dz, dx), 4), round(max(hs), 1)])


def castle():
    """what is left of a keep on its mound"""
    m = M('castle')
    st, q = ('rubble', (0.92, 0.90, 0.88)), ('ashlar', (1.1, 1.05, 1.0))
    r = m.r
    win = dict(v=6.0, w=0.9, h=1.6, arch=True)
    big = dict(v=11.0, w=1.5, h=2.4, arch=True)
    # the keep, 11 x 11, one corner fallen
    X = 5.5
    j = lambda h, n, a=0.5: [h + r.uniform(-a, a) for _ in range(n)]  # noqa: E731
    ragged(m, (-X, X), (X, X), 0, [18.5, 18.3, 18.6, 17.6, 16.2, 12.5, 9.4, 7.6, 5.0], 1.6, *st, holes=[dict(win, u=2.8), dict(big, u=3.0), dict(u=5.4, v=0.1, w=1.7, h=2.9, arch=True), dict(win, u=6.6, v=5.4)])
    ragged(m, (X, X), (X, -X), 0, [5.0, 4.0, 3.1, 4.4, 7.5, 10.8, 13.8, 15.2], 1.6, *st, holes=[dict(win, u=8.2, v=5.0)])
    ragged(m, (X, -X), (-X, -X), 0, [15.2, 16.8, 17.4, 18.2, 18.0, 18.6, 18.4], 1.6, *st, holes=[dict(win, u=3), dict(win, u=8), dict(big, u=5.5)])
    ragged(m, (-X, -X), (-X, X), 0, [18.4, 18.5, 18.0, 18.6, 18.3, 18.5], 1.6, *st, holes=[dict(win, u=3), dict(win, u=8, v=7.5), dict(big, u=5.5)])
    for i in range(5):                           # what is left of the battlements
        m.box(-X - 0.8 + i * 2.2, -X - 0.8 + i * 2.2 + 1.2, 18.0, 19.8, -X - 0.8, -X - 0.1, *st, 'd')
        m.box(-X - 0.8, -X - 0.1, 18.0, 19.8, -X - 0.8 + i * 2.4, -X - 0.8 + i * 2.4 + 1.3, *st, 'd')
    # a round stair tower on the standing corner
    R = 2.5
    P = circle(R, 14, 0, -X - 0.6, X + 0.6)
    top = [21.5 + r.uniform(-0.2, 0.2) for _ in P]
    for i in range(14):
        a, b = P[i], P[(i + 1) % 14]
        with m.wall(a, b, 0):
            m.panel(m.L, FOOT * 1.4, [(0, top[i]), (m.L, top[(i + 1) % 14])], [dict(u=m.L / 2, v=[5, 9.5, 14][i % 3], w=0.28, h=1.2, kind='dark', dep=0.3)] if i % 4 == 1 else [], *st)
    m.sweep(P, 19.2, [(0, 0), (0.3, 0.35), (0.3, 0.7), (0, 0.75)], *st)
    m.flat(P, 21.0, 'rubble', (0.7, 0.7, 0.7))
    for i in range(7):
        a, b = P[i * 2], P[(i * 2 + 1) % 14]
        with m.wall(a, b, 21.2):
            m.box(0, m.L, 0, 1.4, -0.55, 0.12, *st, 'd')
    m.hit_round(-X - 0.6, X + 0.6, R, 20)
    # the curtain wall, breached, with its gate towards the road
    ragged(m, (-19, 14), (-6.0, 17), 0, [2.4, 4.4, 5.6, 5.8, 6.2, 6.3], 1.5, *st)
    ragged(m, (0.5, 17), (12, 15), 0, [6.2, 6.0, 5.2, 3.4, 3.9, 2.0, 1.2], 1.5, *st, holes=[dict(u=4, v=1.6, w=0.5, h=1.4)])
    ragged(m, (15, 14), (19, 4), 0, [0.8, 1.9, 2.8, 2.2, 1.0], 1.5, *st)
    ragged(m, (19, -4), (12, -15), 0, [1.2, 3.4, 4.2, 3.6, 5.0, 4.4], 1.5, *st)
    ragged(m, (-19, 14), (-20, -6), 0, [2.4, 1.4, 1.9, 3.8, 4.3, 3.0], 1.5, *st)
    for x in (-6.4, 0.9):                        # the gatehouse
        m.box(x - 1.3, x + 1.3, FOOT * 1.4, 7.6, 15.3, 18.7, *st, 'd')
        for i in range(2):
            m.box(x - 1.3 + i * 1.6, x - 0.3 + i * 1.6, 7.6, 8.6 - 0.5 * (x > 0) * i, 17.9, 18.7, *st, 'd')
        m.hit(x - 1.3, x + 1.3, 15.3, 18.7, 8)
    w = 4.7
    c0, n = (-6.4 + 0.9) / 2, 8
    A = [(c0 - w / 2 * math.cos(math.pi * i / n), 3.0 + w / 2 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for a, b in zip(A, A[1:]):
        m.poly([(a[0], a[1], 18.0), (b[0], b[1], 18.0), (b[0], 6.6, 18.0), (a[0], 6.6, 18.0)], *q)
        m.poly([(b[0], b[1], 16.0), (a[0], a[1], 16.0), (a[0], 6.6, 16.0), (b[0], 6.6, 16.0)], *q)
        m.poly([(a[0], a[1], 18.0), (a[0], a[1], 16.0), (b[0], b[1], 16.0), (b[0], b[1], 18.0)], *q)
    m.box(c0 - w / 2, c0 + w / 2, 6.6, 7.2, 15.9, 18.1, *st, 'd')
    for i in range(34):                          # fallen stones
        a, d = r.uniform(0, 6.3), r.uniform(5, 15)
        s = r.uniform(0.2, 0.75)
        x, z = 5 + d * math.cos(a) * 0.8, 3 + d * math.sin(a) * 0.8
        with (m.near() if s < 0.5 else m.on('base')):
            m.stone((x, s * 0.35, z), s, 'rock', mul((0.95, 0.93, 0.9), r.uniform(0.8, 1.1)), 0.75)
    with m.push((-11, 0, 19.5)):                 # a board for visitors
        for x in (-0.7, 0.7):
            m.box(x - 0.05, x + 0.05, FOOT, 1.6, -0.05, 0.05, 'beam', W, 'd')
        m.box(-0.85, 0.85, 0.9, 1.75, 0.05, 0.1, 'boards', (0.8, 0.7, 0.55), '')
        m.box(-0.75, 0.75, 1.0, 1.65, 0.1, 0.11, 'plaster', (1.1, 1.05, 0.9), 'b')
    return m


# ---- 15: the fire tower -----------------------------------------------------------------------------------------------------------------------------
def firetower():
    m = M('firetower')
    wood = (0.80, 0.62, 0.46)
    H, w0, w1 = 22.0, 7.0, 3.6
    f = lambda t, sx, sz: (sx * (w0 + (w1 - w0) * t) / 2, H * t, sz * (w0 + (w1 - w0) * t) / 2)  # noqa: E731
    C = [(1, 1), (1, -1), (-1, -1), (-1, 1)]
    for sx, sz in C:
        m.beam(f(-0.12, sx, sz), f(1, sx, sz), 0.34, 0.34, 'beam', wood)
        x, _, z = f(0, sx, sz)
        m.box(x - 0.5, x + 0.5, FOOT, 0.35, z - 0.5, z + 0.5, 'concrete', W, 'd')
        m.hit(x - 0.4, x + 0.4, z - 0.4, z + 0.4, 9)
    n = 5
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        for k in range(4):
            a, b = C[k], C[(k + 1) % 4]
            m.beam(f(t1, *a), f(t1, *b), 0.2, 0.24, 'beam', wood)
            m.beam(f(t0 + 0.02, *a), f(t1 - 0.02, *b), 0.13, 0.18, 'beam', wood)
            m.beam(f(t0 + 0.02, *b), f(t1 - 0.02, *a), 0.13, 0.18, 'beam', wood)
        # a flight of stairs in every storey, landings
        k = i % 2
        s = 1 if k else -1
        q = (w0 + (w1 - w0) * t1) / 2 - 0.55
        m.box(-q, q, H * t1 - 0.12, H * t1, *sorted((s * q, s * (q - 1.0))), 'boards', wood, '')
        a, b = (-q * 0.8, H * t0 + 0.1, -s * (q - 0.5)), (q * 0.8, H * t1, s * (q - 0.8))
        for z in (-0.42, 0.42):
            m.beam((a[0], a[1], a[2] + z), (b[0], b[1], b[2] + z), 0.07, 0.24, 'beam', wood)
        with m.near():
            for u in range(14):
                t = (u + 0.5) / 14
                c = [a[v] + (b[v] - a[v]) * t for v in range(3)]
                m.box(c[0] - 0.15, c[0] + 0.15, c[1] - 0.02, c[1] + 0.03, c[2] - 0.42, c[2] + 0.42, 'boards', wood, '')
        for z in (-0.42, 0.42):
            m.beam((a[0], a[1] + 1.0, a[2] + z), (b[0], b[1] + 1.0, b[2] + z), 0.05, 0.07, 'beam', wood)
    # the cabin with windows all round and a walk about it
    m.box(-3.3, 3.3, H - 0.05, H + 0.15, -3.3, 3.3, 'boards', wood, '')
    for i in range(4):
        with m.yaw((0, 0, 0), i * 90):
            m.beam((-3.2, H - 0.2, 0), (3.2, H - 0.2, 0), 0.16, 0.24, 'beam', wood) if i < 2 else None
            m.beam((-3.25, H + 1.15, 3.2), (3.25, H + 1.15, 3.2), 0.08, 0.1, 'beam', wood)
            m.card((-3.25, 3.2), (3.25, 3.2), H + 0.2, 0.9, 'bars', (1.0, 0.85, 0.7))
            for x in (-3.2, 0):
                m.beam((x, H, 3.2), (x, H + 1.2, 3.2), 0.1, 0.1, 'beam', wood)
    with m.push((0, H + 0.15, 0)):
        g = dict(v=0.95, w=1.05, h=1.15, frame=(1.2, 1.2, 1.15), cell=1, dep=0.07)
        ops = {(0, k): spread(4.2, 3, None, 0.15, **g) for k in 'rbl'}
        ops[(0, 'f')] = [dict(g, u=0.85), dict(u=2.1, v=0, w=0.9, h=2.05, kind='door', leaf=('boards', (0.4, 0.5, 0.42)), dep=0.07, pane=True, frame=(1.2, 1.2, 1.15)), dict(g, u=3.35)]
        y = shell(m, 4.2, 4.2, [(2.45, 'vboard', (0.62, 0.70, 0.60))], ops, None, y0=0)
        m.solid['box'].pop()
        e = 3.05
        E = [(-e, y - 0.05, e), (e, y - 0.05, e), (e, y - 0.05, -e), (-e, y - 0.05, -e)]
        for i in range(4):
            m.poly([E[i], E[(i + 1) % 4], (0, y + 1.9, 0)], 'slate', (0.72, 0.70, 0.68))
        m.box(-e, e, y - 0.17, y - 0.05, -e, e, 'boards', wood, 'u')
        m.tube((0, y + 1.8, 0), (0, y + 4.2, 0), 0.03, 'paint', STEEL, 4)
        m.lamp((1.4, 2.2, 2.25), 0.09)
    m.info['flag'] = [[2.9, round(H + 1.2, 1), 2.9, 3.2]]
    return m


# ---- 16: the logging yard ----------------------------------------------------------------------------------------------------------------------------
def yarder(m, x, z):
    """a cable crane on wheels that pulls logs down from the slopes: its red mast, 21 m, held by stays, a bundle under way on its rope"""
    red, dk = (0.78, 0.16, 0.06), (0.12, 0.12, 0.125)
    with m.push((x, 0, z)):
        m.box(-1.5, 1.5, 0.75, 1.15, -4.4, 3.4, 'paint', dk, '')
        m.box(-1.45, 1.45, 1.15, 2.7, -4.2, -0.9, 'paint', red, 'd')
        for s in (-1, 1):                                   # the winches
            with m.yaw((s * 0.7, 1.75, 0.35), 90):
                m.lathe((0, 0, 0), [(0.62, -0.3), (0.62, 0.3)], 12, 'rust', W)
        with m.lit(0.9):
            m.box(-1.3, 0.1, 1.15, 2.9, 1.5, 3.2, 'win', (0.15, 0.15, 0.15), 'ud')
        m.box(-1.4, 0.2, 2.9, 3.05, 1.4, 3.3, 'paint', red, '')
        m.box(-1.4, 0.2, 1.15, 1.75, 1.4, 3.3, 'paint', red, 'ud')
        for zz in (-3.6, -2.2, 2.4):
            for s in (-1, 1):
                with m.yaw((s * 1.3, 0.62, zz), 90):
                    wheel(m, 0, 0, s * 0.1, 0.62, 0.42, s, (0.75, 0.72, 0.7))
        top = (0.0, 21.0, -2.2)
        lattice(m, (0, 2.7, -0.6), top, 0.95, 0.5, 12, 0.055, 'paint', red, 4)
        m.box(-0.45, 0.45, 20.8, 21.5, -2.65, -1.75, 'paint', dk, '')
        for a, b in ((-9.5, 6.5), (8.5, 7.5), (-10.5, -11.0), (8.0, -12.5)):
            m.tube(top, (a, 0.1, b), 0.03, 'paint', (0.30, 0.31, 0.33), 4)
            m.log((a, FOOT, b), (a, 0.7, b), 0.17, (1.0, 0.9, 0.8), 6)
        far = (-20.0, 6.5, -15.0)                           # the rope to the tail tree, a carriage and its load
        m.tube(top, far, 0.035, 'paint', (0.30, 0.31, 0.33), 4)
        m.log((far[0], FOOT, far[2]), (far[0], 9.5, far[2]), 0.26, (1.0, 0.9, 0.8), 7)
        c = tuple(top[i] + (far[i] - top[i]) * 0.42 for i in range(3))
        m.box(c[0] - 0.5, c[0] + 0.5, c[1] - 0.6, c[1] + 0.05, c[2] - 0.2, c[2] + 0.2, 'paint', red, '')
        m.tube((c[0], c[1] - 0.6, c[2]), (c[0], c[1] - 3.4, c[2]), 0.03, 'paint', (0.30, 0.31, 0.33), 4)
        for i, (a, b) in enumerate(((0, 0), (0.42, 0.06), (0.2, 0.36))):
            m.log((c[0] - 3.2, c[1] - 4.3 + b, c[2] + a), (c[0] + 3.4, c[1] - 3.6 + b, c[2] + a + 0.1 * i), 0.23, (1.1, 1, 0.9), 7)
        m.hit(-1.6, 1.6, -4.4, 3.5, 4)


def logging():
    m = M('logging')
    logpile(m, -17, -6, -14, 8.0, 9, 0.27, 11)
    logpile(m, -4, 6, -15, 9.0, 8, 0.30, 12)
    logpile(m, 9, 17, -13, 6.0, 7, 0.24, 13)
    for x0, x1, z0, L in ((-17, -6, -14, 8.0), (-4, 6, -15, 9.0), (9, 17, -13, 6.0)):   # stakes that hold them
        for x in (x0 - 0.05, x1 + 0.05):
            for z in (z0 + 1.5, z0 + L - 1.5):
                m.log((x, FOOT, z), (x, 2.4, z), 0.11, (1.1, 1, 0.9), 6)
    with m.push((-13.5, 0, 4.0)):                # a site hut on skids
        y = shell(m, 5.0, 2.6, [(2.4, 'vboard', (0.42, 0.52, 0.42))], {(0, 'f'): [dict(u=1.2, v=0, w=0.9, h=2.0, kind='door', leaf=('boards', (0.8, 0.75, 0.6)), dep=0.06), dict(u=3.4, v=0.9, w=1.3, h=0.9, frame=(1.2, 1.2, 1.15), cell=3, dep=0.06)]}, None, y0=0.35)
        m.box(-2.6, 2.6, 0, 0.35, -1.2, -0.9, 'beam', W, 'd')
        m.box(-2.6, 2.6, 0, 0.35, 0.9, 1.2, 'beam', W, 'd')
        m.slab((-2.8, y, 1.7), (2.8, y, 1.7), (2.8, y + 0.35, -1.6), (-2.8, y + 0.35, -1.6), 0.08, 'iron', (0.6, 0.62, 0.62))
        m.tube((1.8, y, -0.6), (1.8, y + 1.3, -0.6), 0.07, 'rust', W, 6)
        m.smoke(1.8, y + 1.4, -0.6)
        m.lamp((2.0, 2.3, 1.45))
    loader(m, (1.0, 0, 1.0), 25)
    yarder(m, 11.0, -0.5)
    logpile(m, -9.5, -3.5, 4.2, 5.0, 4, 0.28, 14)
    for x in (-9.55, -3.45):
        for z in (5.0, 8.2):
            m.log((x, FOOT, z), (x, 1.7, z), 0.10, (1.1, 1, 0.9), 6)
    m.hit(-9.6, -3.4, 4.0, 9.4, 2.0)
    r = m.r
    with m.near():
        for i in range(26):                      # bark and cut rounds on the ground
            a, b = r.uniform(-16, 16), r.uniform(-5, 9)
            m.box(a - 0.25, a + 0.25, 0, 0.04, b - 0.05, b + 0.05, 'bark', (1.3, 1.1, 0.9), 'd') if i % 3 else m.lathe((a, 0, b), [(0.3, 0), (0.3, 0.28), (0, 0.28)], 8, 'beam', (1.3, 1.1, 0.85))
    return m


def wheel(m, x, y, z, r, w, side, hub=(0.8, 0.65, 0.2), n=14, tyre=(0.075, 0.072, 0.07)):
    """a wheel standing in the xy plane, side: +1 its face looks to +z"""
    c = lambda q, zz: [(x + q * math.cos(2 * math.pi * k / n), y + q * math.sin(2 * math.pi * k / n), zz) for k in range(n)]  # noqa: E731
    o, i = z + side * w / 2, z - side * w / 2
    A, B, C2 = c(r, i), c(r, o - side * w * 0.18), c(r * 0.93, o)
    for P, Q in ((A, B), (B, C2)):
        for k in range(n):
            j = (k + 1) % n
            q = [P[k], P[j], Q[j], Q[k]]
            nn = [(math.cos(2 * math.pi * t / n), math.sin(2 * math.pi * t / n), 0) for t in (k, j, j, k)]
            m.poly(q if side > 0 else q[::-1], 'paint', tyre, None, nn if side > 0 else nn[::-1])
    D, E = c(r * 0.58, o), c(r * 0.50, o - side * w * 0.12)
    for P, Q, col in ((C2, D, tyre), (D, E, hub)):
        for k in range(n):
            j = (k + 1) % n
            q = [P[k], P[j], Q[j], Q[k]]
            m.poly(q if side > 0 else q[::-1], 'paint', col)
    m.poly(E if side > 0 else E[::-1], 'paint', hub)
    m.poly([(px, py, pz + side * 0.02) for px, py, pz in (c(r * 0.18, o - side * w * 0.12) if side > 0 else c(r * 0.18, o - side * w * 0.12)[::-1])], 'paint', mul(hub, 0.6))
    m.poly(A[::-1] if side > 0 else A, 'paint', mul(tyre, 0.6))


def loader(m, at, turn):
    """a yellow log loader, its claw full; its nose to +x"""
    ye, dk = (0.90, 0.56, 0.06), (0.12, 0.12, 0.125)
    with m.yaw(at, turn):
        m.box(-3.0, 0.2, 0.9, 2.0, -1.0, 1.0, 'paint', ye, '')
        m.box(-3.2, -1.2, 1.5, 2.6, -0.95, 0.95, 'paint', ye, '')
        m.box(0.2, 1.9, 0.8, 1.5, -0.6, 0.6, 'paint', dk, '')
        m.box(-1.2, 0.3, 2.0, 2.2, -0.85, 0.85, 'paint', ye, '')
        with m.lit(0.9):
            m.box(-1.1, 0.2, 2.2, 3.4, -0.75, 0.75, 'win', (0.15, 0.15, 0.15), 'ud')
        for x in (-1.1, 0.2):
            for z in (-0.75, 0.75):
                m.box(x - 0.05, x + 0.05, 2.2, 3.4, z - 0.05, z + 0.05, 'paint', ye, 'ud')
        m.box(-1.3, 0.4, 3.4, 3.55, -0.9, 0.9, 'paint', ye, '')
        for x in (-1.9, 1.3):
            for s in (-1, 1):
                wheel(m, x, 0.85, s * 1.12, 0.85, 0.6, s, (0.9, 0.56, 0.06))
        for z in (-0.55, 0.55):
            m.beam((0.2, 2.3, z), (3.2, 2.0, z), 0.16, 0.4, 'paint', ye)
            m.tube((0.9, 1.3, z), (2.6, 1.9, z), 0.08, 'paint', (0.8, 0.8, 0.82), 6)
        for z in (-0.9, 0.9):
            P = [(3.1, 2.4), (3.9, 2.5), (4.4, 1.9), (4.3, 1.2)]
            for a, b in zip(P, P[1:]):
                m.beam((*a, z), (*b, z), 0.1, 0.2, 'paint', dk)
            m.beam((3.1, 2.2, z), (4.4, 1.0, z), 0.1, 0.16, 'paint', dk)
        for i, (x, y) in enumerate(((3.55, 1.75), (3.95, 1.7), (3.75, 2.12), (3.4, 2.15))):
            m.log((x, y, -2.8), (x, y, 2.6 + 0.2 * i), 0.22, (1.1, 1, 0.9), 7)
        m.tube((-2.4, 2.6, 0.5), (-2.4, 3.5, 0.5), 0.07, 'rust', W, 6)
        m.hit(-3.2, 4.4, -1.4, 1.4, 3.5)


# ---- 17: the oasis camp ---------------------------------------------------------------------------------------------------------------------------------
def tent(m, x, z, L, D, H, turn, tint, band=(0.55, 0.12, 0.08), open_=True):
    """a black goat-hair tent: poles, sagging cloth, ropes"""
    with m.yaw((x, 0, z), turn):
        nx, nz = 8, 6
        rnd = m.r.uniform(-0.05, 0.05)
        def Y(u, v):  # noqa: E306
            r = H * (1 - abs(v) ** 1.5 * 0.42) * (0.90 + 0.10 * math.cos(u * math.pi * 3 + rnd)) - 0.10 * abs(math.sin(v * math.pi * 2)) - 0.16 * abs(u) ** 3
            return r
        G = [[(L / 2 * (-1 + 2 * i / nx), Y(-1 + 2 * i / nx, -1 + 2 * j / nz), D / 2 * (-1 + 2 * j / nz)) for j in range(nz + 1)] for i in range(nx + 1)]
        for i in range(nx):
            for j in range(nz):
                q = [G[i][j + 1], G[i + 1][j + 1], G[i + 1][j], G[i][j]]
                m.poly(q, 'canvas', tint if (i // 1) % 4 != 2 else mul(tint, 0.86))
                with m.dark(0.6):
                    m.poly(q[::-1], 'canvas', mul(tint, 0.8))
        # walls behind and at the sides
        for (i0, j0, i1, j1) in [(i, 0, i + 1, 0) for i in range(nx)] + [(0, j, 0, j + 1) for j in range(nz)] + [(nx, j, nx, j + 1) for j in range(nz)]:
            a, b = G[i0][j0], G[i1][j1]
            m.both([(a[0], -0.3, a[2]), (b[0], -0.3, b[2]), b, a], 'canvas', band if (i0 + j0) % 2 else mul(tint, 0.95))
        for i in (0, 2, 4, 6, 8):
            for s in (1, -1):
                a = G[i][nz if s > 0 else 0]
                m.tube((a[0], -0.2, a[2]), a, 0.04, 'beam', W, 5) if s > 0 else None
                with m.near():
                    m.tube(a, (a[0] * 1.08, 0.0, a[2] + s * 2.0), 0.012, 'canvas', (0.9, 0.8, 0.6), 3)
        m.box(-L / 2 + 0.4, L / 2 - 0.4, 0.0, 0.03, -D / 2 + 0.3, D / 2 + 0.6, 'canvas', (0.70, 0.12, 0.09), 'd')
        with m.near():
            for i in range(4):
                u = -L / 2 + 1.0 + i * (L - 2) / 3
                m.box(u - 0.45, u + 0.45, 0.03, 0.32, -D / 2 + 0.5, -D / 2 + 1.0, 'canvas', [(0.85, 0.55, 0.12), (0.12, 0.35, 0.45), (0.75, 0.15, 0.12), (0.9, 0.85, 0.7)][i], 'd')
            m.lathe((0, 0.03, 0.2), [(0.5, 0), (0.5, 0.28), (0.45, 0.3), (0, 0.3)], 12, 'paint', (0.95, 0.65, 0.25))
            m.lathe((0.1, 0.33, 0.2), [(0.06, 0), (0.11, 0.08), (0.05, 0.2), (0.0, 0.26)], 8, 'paint', (0.95, 0.75, 0.35))
        m.hit(-L / 2, L / 2, -D / 2 - 0.1, -D / 2 + 0.2, H)
        m.lamp((0.6, H * 0.72, 0.4), 0.08)


def oasis():
    m = M('oasis')
    tent(m, 0, -10, 11, 6, 2.9, 0, (0.24, 0.17, 0.13))
    tent(m, -14, -4, 8, 5, 2.6, 55, (0.95, 0.88, 0.74), (0.75, 0.2, 0.1))
    tent(m, 14, -5, 9, 5, 2.7, -50, (0.30, 0.20, 0.15), (0.8, 0.5, 0.15))
    # the well, with its beam and buckets; a trough; saddles and packs
    with m.push((0, 0, 3.0)):
        m.lathe((0, 0, 0), [(1.25, FOOT), (1.2, 0.85), (1.1, 0.9), (0.85, 0.9), (0.85, 0.1)], 14, 'mudbrick', (1.05, 0.9, 0.75), False)
        m.flat(circle(0.86, 12), 0.35, 'paint', (0.03, 0.05, 0.05))
        for s in (-1, 1):
            m.log((s * 1.3, FOOT, 0), (s * 1.15, 2.7, 0), 0.12, (0.95, 0.8, 0.62), 7, 'beam')
        m.log((-1.5, 2.65, 0), (1.5, 2.65, 0), 0.10, (0.95, 0.8, 0.62), 7, 'beam')
        m.tube((0, 2.6, 0), (0, 1.1, 0), 0.02, 'canvas', (0.8, 0.7, 0.5), 4)
        m.lathe((0, 0.95, 0), [(0.13, 0), (0.17, 0.28), (0.14, 0.28)], 9, 'oldwood', W)
        m.box(2.2, 5.0, 0.0, 0.55, -0.5, 0.5, 'mudbrick', (1.05, 0.9, 0.75), 'd')
        m.box(2.35, 4.85, 0.5, 0.56, -0.36, 0.36, 'paint', (0.2, 0.32, 0.32), 'd')
        m.hit_round(0, 0, 1.4, 2.5)
        m.hit(2.2, 5, -0.5, 0.5, 0.6)
    r = m.r
    for i in range(9):
        a = r.uniform(0.2, 2.9)
        x, z = 8 * math.cos(a) + r.uniform(-2, 2), -3.5 + 3 * math.sin(a)
        c = [(0.72, 0.16, 0.10), (0.85, 0.52, 0.14), (0.16, 0.30, 0.42), (0.88, 0.78, 0.58)][i % 4]
        with m.near():
            m.lathe((x, 0, z), [(0.24, 0), (0.42, 0.18), (0.38, 0.42), (0.14, 0.58), (0.1, 0.66)], 7, 'canvas', c)
    campfire(m, 5.5, 8.5)
    for i, x in enumerate((-9.0, -7.6)):
        m.lathe((x, 0, 4.0 + i), [(0.2, 0), (0.48, 0.4), (0.44, 0.8), (0.2, 1.1), (0.26, 1.22), (0.16, 1.22)], 10, 'mud', (1.2, 0.68, 0.45))
    return m


def campfire(m, x, z):
    with m.push((x, 0, z)):
        for i in range(9):
            a = 2 * math.pi * i / 9
            m.stone((0.55 * math.cos(a), 0.06, 0.55 * math.sin(a)), 0.15, 'rock', (0.55, 0.5, 0.48), 0.7, 5)
        for i in range(5):
            a = 2 * math.pi * i / 5
            m.log((0.42 * math.cos(a), 0.04, 0.42 * math.sin(a)), (-0.05 * math.cos(a), 0.34, -0.05 * math.sin(a)), 0.05, (0.35, 0.3, 0.28), 5)
        p = m.f.p((0, 0.1, 0))
        m.info.setdefault('fire', []).append([round(v, 2) for v in p])


# ---- 18: the fort -----------------------------------------------------------------------------------------------------------------------------------------
def fort():
    m = M('fort')
    mud = (1.16, 0.86, 0.62)
    S, H = 19.0, 7.2
    slit = dict(w=0.32, h=0.9, kind='dark', leaf='oldwood', dep=0.4)

    def teeth(a, b, y, n, t=0.5):
        with m.wall(a, b, y):
            w = m.L / n
            for i in range(n):
                u = (i + 0.5) * w
                m.box(u - w * 0.3, u + w * 0.3, 0, 0.55, -t, 0.03, 'mud', mul(mud, 1.03), 'db')
                m.box(u - w * 0.15, u + w * 0.15, 0.55, 0.95, -t, 0.03, 'mud', mul(mud, 1.03), 'db')
    # curtain walls, leaning in, with a walk behind the teeth
    C = [(-S, S), (S, S), (S, -S), (-S, -S)]
    for i in range(4):
        a, b = C[i], C[(i + 1) % 4]
        with m.wall(a, b, 0):
            L, t = m.L, 1.6
            gate = i == 0
            lo = [(0, FOOT, 0.6), (L, FOOT, 0.6), (L, 0.8, 0.35), (0, 0.8, 0.35)]
            if gate:
                for u0, u1 in ((0, L / 2 - 2.6), (L / 2 + 2.6, L)):
                    m.poly([(u0, FOOT, 0.6), (u1, FOOT, 0.6), (u1, 0.8, 0.35), (u0, 0.8, 0.35)], 'mud', mul(mud, 0.92))
                    m.poly([(u0, 0.8, 0.35), (u1, 0.8, 0.35), (u1, H, 0), (u0, H, 0)], 'mud', mud)
                m.poly([(L / 2 - 2.6, 4.8, 0.17), (L / 2 + 2.6, 4.8, 0.17), (L / 2 + 2.6, H, 0), (L / 2 - 2.6, H, 0)], 'mud', mud)
            else:
                m.poly(lo, 'mud', mul(mud, 0.92))
                m.poly([(0, 0.8, 0.35), (L, 0.8, 0.35), (L, H, 0), (0, H, 0)], 'mud', mud)
            m.poly([(0, H, 0), (L, H, 0), (L, H, -t), (0, H, -t)], 'mud', mul(mud, 0.9))
            m.poly([(L, 0, -t), (0, 0, -t), (0, H, -t), (L, H, -t)] if not gate else [(L, 5.0, -t), (0, 5.0, -t), (0, H, -t), (L, H, -t)], 'mud', mul(mud, 0.95))
            with m.near():
                for k in range(12):              # beams left in the wall for repairs
                    for yy in (2.8, 5.0):
                        u = L * (k + 0.5) / 12 + m.r.uniform(-0.3, 0.3)
                        if gate and abs(u - L / 2) < 3.4:
                            continue
                        m.log((u, yy, 0.0), (u, yy, 0.62), 0.06, (0.7, 0.55, 0.42), 5, 'beam')
        teeth(a, b, H, 17)
        for (x0, x1, z0, z1) in [(min(a[0], b[0]) - 0.4, max(a[0], b[0]) + 0.4, min(a[1], b[1]) - 0.4, max(a[1], b[1]) + 0.4)]:
            if i == 0:
                m.hit(x0, -2.6, z0 - 1.2, z1, H)
                m.hit(2.6, x1, z0 - 1.2, z1, H)
            else:
                m.hit(x0, x1, z0, z1, H)
    # corner towers and the two at the gate
    def tower(x, z, s, h, taper=0.8):  # noqa: E306
        P = [(-s, s), (s, s), (s, -s), (-s, -s)]
        with m.push((x, 0, z)):
            for i in range(4):
                a, b = P[i], P[(i + 1) % 4]
                q = lambda p, k: (p[0] * k, p[1] * k)  # noqa: E731
                A, B = q(a, 1.12), q(b, 1.12)
                c, d = q(a, taper), q(b, taper)
                m.poly([(A[0], FOOT, A[1]), (B[0], FOOT, B[1]), (d[0], h, d[1]), (c[0], h, c[1])], 'mud', mul(mud, 1.02))
                teeth(c, d, h, 4, 0.4)
                with m.wall(c, d, h - 1.6):      # a frieze of niches
                    n = int(m.L / 0.55)
                    for j in range(n):
                        u = m.L * (j + 0.5) / n
                        with m.dark(0.4):
                            m.poly([(u - 0.13, 0, 0.13), (u + 0.13, 0, 0.13), (u + 0.13, 0.45, 0.1), (u, 0.7, 0.08), (u - 0.13, 0.45, 0.1)], 'mud', mul(mud, 0.42))
                    with m.dark(0.3):
                        m.poly([(m.L / 2 - 0.15, -2.4, 0.32), (m.L / 2 + 0.15, -2.4, 0.32), (m.L / 2 + 0.15, -1.4, 0.24), (m.L / 2 - 0.15, -1.4, 0.24)], 'mud', (0.12, 0.09, 0.07))
            m.flat([(p[0] * taper, p[1] * taper) for p in P], h, 'mud', mul(mud, 0.9))
            m.hit(-s * 1.1, s * 1.1, -s * 1.1, s * 1.1, h)
    for x, z in C:
        tower(x, z, 3.0, 11.5)
    for x in (-4.6, 4.6):
        tower(x, S + 0.4, 2.0, 9.6)
    # the gate: an arch between them, its doors standing open
    n, w = 8, 2.6
    A = [(-w * math.cos(math.pi * i / n), 2.6 + 2.2 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    zf = S + 0.36
    for a, b in zip(A, A[1:]):
        m.poly([(a[0], a[1], zf), (b[0], b[1], zf), (b[0], 5.0, zf), (a[0], 5.0, zf)], 'mud', mud)
        with m.dark(0.6):
            m.poly([(a[0], a[1], zf), (a[0], a[1], S - 1.8), (b[0], b[1], S - 1.8), (b[0], b[1], zf)], 'mud', mul(mud, 0.9))
    for s in (-1, 1):
        q = [(s * w, 0, zf), (s * w, 0, S - 1.8), (s * w, 2.6, S - 1.8), (s * w, 2.6, zf)]
        m.poly(q if s < 0 else q[::-1], 'mud', mul(mud, 0.9))
        m.both([(s * w, 0.05, S - 1.8), (s * (w + 0.4), 0.05, S - 4.0), (s * (w + 0.4), 4.2, S - 4.0), (s * w, 4.2, S - 1.8)], 'door', (0.75, 0.7, 0.65), [(0, 1), (1, 1), (1, 0), (0, 0)])
    # the keep inside, tall enough to be seen over the walls
    with m.push((3, 0, -8)):
        rounded(m, -6, 6, -5, 5, 0, 11.0, 'mud', mul(mud, 1.02), batter=0.4, ops={'f': [dict(slit, u=2.5, v=6), dict(u=5.4, v=0.42, w=1.6, h=2.8, kind='door', arch=True), dict(slit, u=8.5, v=6), dict(u=3.8, v=8.2, w=0.8, h=1.1, frame=(0.5, 0.36, 0.26), cell=2, bars=True), dict(u=7.4, v=8.2, w=0.8, h=1.1, frame=(0.5, 0.36, 0.26), cell=2, bars=True)], 'l': [dict(slit, u=3, v=7), dict(slit, u=6, v=7)], 'r': [dict(slit, u=3, v=7), dict(slit, u=6, v=7)]})
        for sx in (-1, 1):
            for sz in (-1, 1):
                with m.push((sx * 5.4, 11.0, sz * 4.4)):
                    for i in range(3):
                        s = 0.75 - i * 0.2
                        m.box(-s, s, i * 0.4 - 0.05, i * 0.4 + 0.4, -s, s, 'mud', mul(mud, 1.04), 'd')
        vigas(m, -5.6, 5.6, 5.2, 5.0, 1.0)
    m.info['flag'] = [[3, 11.2, -8, 5.0]]
    for x in (-3.0, 3.0):
        m.lamp((x, 3.6, S + 0.75 + 0.6), 0.12)
    # stalls, jars, a cart before the gate
    with m.near():
        for i in range(7):
            x = 7.5 + (i % 4) * 0.75
            k = 0.7 + 0.12 * (i % 3)
            m.lathe((x, 0, S + 3.2 + (i // 4) * 0.8), [(0.14 * k, 0), (0.4 * k, 0.38 * k), (0.36 * k, 0.7 * k), (0.15 * k, 1.0 * k), (0.2 * k, 1.1 * k), (0.1 * k, 1.1 * k)], 9, 'mud', (1.2, 0.66, 0.44))
    return m


# ---- 19: the fishing camp on the ice ------------------------------------------------------------------------------------------------------------------------
def icecamp():
    m = M('icecamp')
    r = m.r
    cols = [(0.80, 0.14, 0.10), (0.95, 0.62, 0.10), (0.14, 0.34, 0.60), (0.20, 0.48, 0.36), (0.92, 0.90, 0.84)]
    huts = [(-10, -4, 25, 0), (-3, -9, -5, 1), (6, -7, -20, 2), (13, 0, -60, 3), (-14, 7, 80, 4)]
    for x, z, t, c in huts:                      # huts on runners
        with m.yaw((x, 0, z), t):
            L, D = 3.4, 2.6
            y = shell(m, L, D, [(2.1, 'vboard', cols[c])], {(0, 'f'): [dict(u=0.9, v=0, w=0.8, h=1.85, kind='door', leaf=('boards', (1.0, 0.9, 0.75)), dep=0.05), dict(u=2.4, v=0.9, w=0.8, h=0.7, frame=(1.2, 1.2, 1.15), cell=1, dep=0.05)], (0, 'r'): [dict(u=1.3, v=0.9, w=0.7, h=0.7, frame=(1.2, 1.2, 1.15), cell=1, dep=0.05)]}, None, y0=0.28, gable=(0.75, 'vboard', cols[c], 'x', []))
            m.gable(L, D, y, 0.75, 0.25, 0.25, 'iron', (0.5, 0.52, 0.55), th=0.05, edge=('beam', W), snow=0.26)
            for s in (-0.9, 0.9):
                m.box(-L / 2 - 0.4, L / 2 + 0.4, 0, 0.14, s - 0.07, s + 0.07, 'beam', W, 'd')
                m.box(-L / 2, L / 2, 0.14, 0.28, s - 0.05, s + 0.05, 'beam', W, 'd')
            m.tube((1.0, y + 0.2, -0.5), (1.0, y + 1.5, -0.5), 0.06, 'rust', W, 6)
            m.smoke(1.0, y + 1.6, -0.5)
            m.lamp((0.05, 1.95, D / 2 + 0.12), 0.07)
    for x, z, t, c in ((1, 4, 10, 1), (-7, 9, -30, 0), (9, 8, 40, 2)):    # pop-up tents
        with m.yaw((x, 0, z), t):
            s, h = 1.15, 1.95
            P = [(-s, s), (s, s), (s, -s), (-s, -s)]
            T = [(p[0] * 0.75, p[1] * 0.75) for p in P]
            for i in range(4):
                a, b, c2, d = P[i], P[(i + 1) % 4], T[(i + 1) % 4], T[i]
                mid = lambda p, q, o, y: ((p[0] + q[0]) / 2 * o, y, (p[1] + q[1]) / 2 * o)  # noqa: E731
                M0 = mid(a, b, 1.28, h * 0.5)
                for q in ([(a[0], 0, a[1]), (b[0], 0, b[1]), M0], [(b[0], 0, b[1]), (c2[0], h, c2[1]), M0], [(c2[0], h, c2[1]), (d[0], h, d[1]), M0], [(d[0], h, d[1]), (a[0], 0, a[1]), M0]):
                    m.poly(q, 'canvas', mul(cols[c], 1.1 if i % 2 else 0.9))
                m.poly([(d[0], h, d[1]), (c2[0], h, c2[1]), (0, h + 0.28, 0)], 'canvas', mul(cols[c], 1.1))
            m.hit(-s, s, -s, s, 2)
    with m.near():
        for i in range(8):                       # holes, stools, rods, buckets
            a = 2 * math.pi * i / 8 + r.uniform(-0.2, 0.2)
            d = r.uniform(4, 11)
            x, z = d * math.cos(a), d * math.sin(a) * 0.7 + 2
            m.flat(circle(0.18, 9, 0, x, z), 0.012, 'paint', (0.02, 0.05, 0.07))
            m.lathe((x + 0.5, 0, z + 0.7), [(0.17, 0), (0.17, 0.4), (0, 0.4)], 8, 'paint', cols[i % 5])
            m.lathe((x - 0.5, 0, z + 0.4), [(0.12, 0), (0.15, 0.26), (0.13, 0.26)], 8, 'paint', (0.85, 0.86, 0.88))
            m.tube((x + 0.1, 0.25, z + 0.45), (x, 0.6, z - 0.1), 0.012, 'paint', (0.1, 0.1, 0.1), 3)
    m.info['flag'] = [[-4, 0, 0, 5.0], [4, 0, -1, 5.0], [10, 0, 5, 5.0], [-12, 0, 2, 5.0]]
    campfire(m, 0, 0)
    return m


# ---- 20: the lighthouse ---------------------------------------------------------------------------------------------------------------------------------------
def lighthouse():
    m = M('lighthouse')
    wh, red = (1.18, 1.17, 1.13), (0.74, 0.10, 0.08)
    H, n = 19.0, 20
    f = lambda y: 3.1 - 1.25 * (y / H) ** 0.8  # noqa: E731
    ys = [0.8, 4.4, 8.0, 11.6, 15.2, H]
    m.lathe((0, 0, 0), [(3.9, FOOT), (3.9, 0.7), (3.4, 0.8)], n, 'fieldstone', W, False)
    for i, (a, b) in enumerate(zip(ys, ys[1:])):
        m.lathe((0, 0, 0), [(f(a), a), (f((a + b) / 2), (a + b) / 2), (f(b), b)], n, 'plaster', red if i % 2 else wh)
    m.lathe((0, H, 0), [(f(H), -0.3), (2.7, 0.2), (2.7, 0.4), (1.5, 0.4)], n, 'paint', (0.15, 0.16, 0.17), False)
    m.railing(circle(2.6, n), H + 0.4, 1.05, 'bars', (0.35, 0.36, 0.38), True)
    m.lathe((0, H + 0.4, 0), [(1.45, 0), (1.45, 1.0)], 12, 'paint', red, False)
    P, h = circle(1.4, 10), 2.0
    for i in range(10):
        a, b = P[i], P[(i + 1) % 10]
        m.poly([(a[0], H + 1.4, a[1]), (b[0], H + 1.4, b[1]), (b[0], H + 1.4 + h, b[1]), (a[0], H + 1.4 + h, a[1])], 'paint', (0.8, 0.9, 0.95), mat='glass')
        m.tube((a[0], H + 1.4, a[1]), (a[0], H + 1.4 + h, a[1]), 0.05, 'paint', (0.2, 0.2, 0.2), 4)
    m.lathe((0, H + 1.7, 0), [(0.0, 0), (0.42, 0.25), (0.5, 0.75), (0.42, 1.2), (0, 1.45)], 10, 'paint', (1.8, 1.6, 1.1)) if False else None
    with m.push((0, H + 2.35, 0)):
        for k in range(8):
            a = k * math.pi / 4
            b = a + math.pi / 4
            m.poly([(0.45 * math.cos(b), -0.6, 0.45 * math.sin(b)), (0.45 * math.cos(a), -0.6, 0.45 * math.sin(a)), (0.45 * math.cos(a), 0.6, 0.45 * math.sin(a)), (0.45 * math.cos(b), 0.6, 0.45 * math.sin(b))], 'paint', (1.9, 1.7, 1.2), mat='glow')
    m.lathe((0, H + 1.4 + h, 0), [(1.7, 0), (1.55, 0.25), (0.8, 0.95), (0.2, 1.3), (0.2, 1.6), (0, 1.7)], 14, 'paint', (0.18, 0.2, 0.21))
    m.info['beam'] = [[0, H + 2.35, 0]]
    for i, y in enumerate((3.4, 8.2, 13.0)):     # windows up the stairs
        a = 0.6 + i * 1.7
        with m.push((f(y) * math.sin(a), y, f(y) * math.cos(a)), (math.cos(a), 0, -math.sin(a))):
            m.box(-0.45, 0.45, -0.75, 0.75, -0.3, 0.06, 'ashlar', (1.3, 1.25, 1.2), 'b')
            m.poly([(-0.3, -0.6, 0.07), (0.3, -0.6, 0.07), (0.3, 0.6, 0.07), (-0.3, 0.6, 0.07)], 'win', WHITE, [(0.503, 0.497), (0.997, 0.497), (0.997, 0.003), (0.503, 0.003)])
    with m.push((0, 0.8, 3.0)):
        m.box(-0.75, 0.75, -0.2, 2.5, -0.6, 0.25, 'ashlar', (1.3, 1.25, 1.2), 'db')
        m.poly([(-0.5, 0, 0.27), (0.5, 0, 0.27), (0.5, 2.1, 0.27), (-0.5, 2.1, 0.27)], 'boards', (0.6, 0.15, 0.12))
    m.steps(-0.9, 0.9, 3.3, 0.8, 3, 0.35, 'ashlar', (1.2, 1.15, 1.1))
    m.hit_round(0, 0, 3.9, 25)
    with m.push((7.8, 0, -2.0)):                 # the keeper's house
        L, D = 7.5, 5.5
        wsd = ('siding', (1.3, 1.3, 1.25))
        win = dict(v=0.9, w=0.95, h=1.15, frame=(1.3, 1.3, 1.25), cell=1, trim=(*wsd, 0.12), dep=0.07)
        y = shell(m, L, D, [(2.6, 'siding', (1.2, 1.18, 1.1))], {(0, 'f'): front(L, 3, 1, win, dict(v=0, w=1, h=2.05, kind='door', leaf=('boards', red), dep=0.07, pane=True, trim=(*wsd, 0.12))), (0, 'r'): spread(D, 2, None, **win)}, ('fieldstone', W), y0=0.5, gable=(2.0, 'siding', (1.2, 1.18, 1.1), 'x', [dict(win, u=D / 2, v=0.3, h=0.9)]))
        m.gable(L, D, y, 2.0, 0.4, 0.4, 'iron', (0.70, 0.22, 0.17), th=0.1, edge=wsd, barge=0.2, ridge=('iron', (0.6, 0.2, 0.16)), snow=0.42)
        m.chimney(1.4, 0, y + 1.0, y + 2.9, 0.6, 0.6, 'blocks', (1.1, 0.75, 0.62))
        m.lamp((0.85, 2.5, D / 2 + 0.2))
    return m


# ---- 21: the temple --------------------------------------------------------------------------------------------------------------------------------------------
def temple():
    """an old stone temple, stepped, five towers, half taken back by the forest"""
    m = M('temple')
    st, lt = ('ashlar', (0.92, 0.88, 0.80)), ('ashlar', (1.08, 1.02, 0.92))
    r = m.r
    S = [(15.0, 0.0, 2.4), (11.0, 2.4, 2.4), (7.4, 4.8, 2.2)]
    for i, (s, y, h) in enumerate(S):            # terraces with moulded edges
        ring = [(-s, s), (s, s), (s, -s), (-s, -s)]
        m.prism(ring, FOOT if i == 0 else y - 0.2, y + h, *st)
        m.flat(ring, y + h, 'ashlar', (0.80, 0.78, 0.70))
        m.sweep(ring, y, [(0.35, FOOT if i == 0 else 0), (0.35, 0.25), (0.15, 0.4), (0.0, 0.5)], *st)
        m.sweep(ring, y + h - 0.6, [(0.0, 0), (0.2, 0.12), (0.2, 0.3), (0.35, 0.42), (0.35, 0.62), (0, 0.63)], *lt)
        n = int(s * 2 / 1.6)
        with m.near():
            for k in range(4):                   # a balustrade, broken here and there
                a, b = ring[k], ring[(k + 1) % 4]
                for j in range(n):
                    t = (j + 0.5) / n
                    if r.random() < 0.25 or (k == 0 and abs(t - 0.5) < 0.12):
                        continue
                    x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    m.box(x * 0.97 - 0.13, x * 0.97 + 0.13, y + h, y + h + 0.75, z * 0.97 - 0.13, z * 0.97 + 0.13, *lt, 'd')
    # the great stair, lions at its foot
    for i in range(20):
        y = 7.0 * (i + 1) / 20
        z1 = 16.8 - i * 0.48
        m.box(-2.2, 2.2, y - 0.6 if i else FOOT, y, z1 - 0.5, z1, *lt, 'bd')
    for s in (-1, 1):
        for i, (q, y, h) in enumerate(S):
            m.box(*sorted((s * 2.2, s * 3.0)), FOOT if i == 0 else y - 0.1, y + h * 0.9, q, q + 1.9 - 0.2 * i, *st, 'd')
        with m.push((s * 2.6, 2.2, 16.2)):       # a sitting lion, worn smooth
            m.box(-0.5, 0.5, -0.1, 0.25, -0.7, 0.7, *lt, 'd')
            m.lathe((0, 0.25, -0.15), [(0.42, 0), (0.46, 0.3), (0.38, 0.8), (0.30, 1.05)], 8, 'rock', (0.9, 0.86, 0.78))
            m.stone((0, 1.45, 0.12), 0.36, 'rock', (0.9, 0.86, 0.78), 0.95, 8)
            for q in (-0.2, 0.2):
                m.box(q - 0.09, q + 0.09, 0.25, 0.9, 0.2, 0.45, 'rock', (0.9, 0.86, 0.78), 'd')

    def prang(x, z, y, w, h):
        """a tower like a bud: a cella with four doors, then storeys that shrink"""
        with m.push((x, y, z)):
            g = w / 2
            for k in range(4):
                with m.yaw((0, 0, 0), k * 90):
                    b = h * 0.30
                    with m.wall((-g, g), (g, g), 0):
                        m.panel(w, 0, b, [dict(u=g, v=0.1, w=w * 0.34, h=b * 0.72, kind='dark', leaf='oldwood', dep=0.5)], *st)
                    q = w * 0.27                 # the porch: two pillars and a pointed gable
                    for s in (-1, 1):
                        m.box(s * q - 0.16, s * q + 0.16, 0, b * 0.75, g, g + 0.45, *lt, 'd')
                    m.box(-q - 0.25, q + 0.25, b * 0.75, b * 0.87, g - 0.05, g + 0.55, *lt, '')
                    A = [(q + 0.3, 0), (q * 0.85, b * 0.22), (q * 0.35, b * 0.38), (0, b * 0.62), (-q * 0.35, b * 0.38), (-q * 0.85, b * 0.22), (-q - 0.3, 0)]
                    m.poly([(a, b * 0.87 + c, g + 0.45) for a, c in A], *lt)
                    for (a0, c0), (a1, c1) in zip(A, A[1:]):
                        m.poly([(a0, b * 0.87 + c0, g + 0.45), (a0, b * 0.87 + c0, g - 0.3), (a1, b * 0.87 + c1, g - 0.3), (a1, b * 0.87 + c1, g + 0.45)], *lt)
            yy = h * 0.30
            n = 5
            for i in range(n):
                t = i / n
                k = (1 - t ** 1.7 * 0.80)
                gg, hh = g * k * 0.98, h * 0.60 / n * (1.12 - 0.2 * t)
                c = gg * 0.24
                P = [(-gg + c, gg), (gg - c, gg), (gg - c, gg - c * 0.5), (gg - c * 0.5, gg - c * 0.5), (gg - c * 0.5, gg - c), (gg, gg - c)]
                ring = []
                for q in range(4):
                    a = -q * math.pi / 2
                    ring += [(px * math.cos(a) - pz * math.sin(a), px * math.sin(a) + pz * math.cos(a)) for px, pz in P[1:]]
                m.sweep(ring, yy, [(0, 0), (0, hh * 0.55), (0.10, hh * 0.62), (0.22 * k + 0.05, hh * 0.74), (0.22 * k + 0.05, hh * 0.92), (-0.1, hh), (-gg * 0.22, hh)], *(st if i % 2 else lt))
                with m.near():
                    for q in range(4):
                        a = -q * math.pi / 2 + math.pi / 4
                        rr = (gg - c * 0.4) * 1.35
                        px, pz = rr * math.cos(a), rr * math.sin(a)
                        m.lathe((px, yy + hh * 0.9, pz), [(0.16, 0), (0.18, 0.3 * k), (0.0, 0.85 * k)], 5, *lt)
                yy += hh
            m.lathe((0, yy - 0.15, 0), [(g * 0.30, 0), (g * 0.40, h * 0.03), (g * 0.24, h * 0.07), (g * 0.1, h * 0.11), (0, h * 0.14)], 10, *lt)
    prang(0, -0.5, 7.0, 6.2, 15.0)
    for x, z, h in ((-8.6, 8.6, 8.0), (8.6, 8.6, 8.4), (-8.6, -8.6, 8.0), (8.6, -8.6, 6.0)):
        prang(x, z, 4.8 if False else 4.6, 3.3, h)
    # roots that run over the steps, fallen blocks
    for (x, z, a, n) in ((-8.6, 9.0, 1.2, 6), (9.5, 4.0, 0.3, 5), (3.6, -4.0, 0.9, 4)):
        for i in range(n):
            b = a + (i - n / 2) * 0.28
            P = [(x, 9.5 if x < 5 else 7.5, z)]
            y, d = P[0][1], 0.0
            for k in range(7):
                d += r.uniform(0.7, 1.4)
                y = max(P[-1][1] - r.uniform(0.7, 2.2), 0.05)
                P.append((x + d * math.cos(b) * (1 if x > 0 else -1), y, z + d * math.sin(b)))
                b += r.uniform(-0.25, 0.25)
            for k, (p, q) in enumerate(zip(P, P[1:])):
                m.tube(p, q, 0.24 - k * 0.028, 'bark', (1.5, 1.35, 1.15), 5, 0.24 - (k + 1) * 0.028)
    for i in range(22):
        a, d = r.uniform(0, 6.3), r.uniform(16.5, 20)
        s = r.uniform(0.3, 0.8)
        with m.yaw((d * math.cos(a), s * 0.4, d * math.sin(a)), r.uniform(0, 90)):
            m.box(-s, s, -s * 0.7, s * 0.5, -s * 0.7, s * 0.7, *st, 'd')
    for s in (-1, 1):                            # stone lanterns on the way
        for i in range(3):
            with m.push((s * 4.2, 0, 19.0 + i * 3.0)):
                m.box(-0.3, 0.3, FOOT, 0.3, -0.3, 0.3, *lt, 'd')
                m.lathe((0, 0.3, 0), [(0.18, 0), (0.13, 0.5), (0.26, 0.8), (0.26, 1.15), (0.36, 1.2), (0.12, 1.5), (0, 1.8)], 8, *lt)
    m.solid['box'] = []
    m.hit(-15, 15, -15, 15, 9)
    m.hit(-3, 3, 15, 17, 3)
    return m


# ---- 22: the rope bridge -----------------------------------------------------------------------------------------------------------------------------------------
def bridge(span=34.0):
    """a rope bridge between two towers of logs, x along it; its zero is the level of the ground at its ends"""
    m = M('bridge')
    wood, rope = (0.85, 0.68, 0.5), (0.80, 0.66, 0.44)
    X, H = span / 2, 3.2
    for s in (-1, 1):
        for sz in (-1, 1):
            for q in (0, 2.6):
                m.log((s * (X + q), -6.0, sz * 1.15), (s * (X + q), H + (2.6 if q == 0 else 1.2), sz * 1.0), 0.2, wood, 8, 'beam', 0.16)
                m.hit_round(s * (X + q), sz * 1.15, 0.25, 5)
            m.log((s * X, 0.4, sz * 1.12), (s * (X + 2.6), H - 0.2, sz * 1.05), 0.1, wood, 6, 'beam')
            m.log((s * X, H + 1.1, sz * 1.05), (s * (X + 2.6), H + 1.05, sz * 1.05), 0.06, wood, 6, 'beam')
            m.tube((s * X, H + 2.4, sz * 1.0), (s * (X + 9.0), -0.2, sz * 1.6), 0.045, 'canvas', rope, 5)
        for h in (H + 2.3, H - 0.25):
            m.log((s * X, h, -1.4), (s * X, h, 1.4), 0.13, wood, 7, 'beam')
        m.box(*sorted((s * (X - 0.1), s * (X + 2.8))), H - 0.12, H, -1.1, 1.1, 'boards', wood, '')
        n = 10                                   # steps up to it
        for i in range(n):
            x = s * (X + 2.8 + i * 0.36)
            y = H * (1 - (i + 0.5) / n)
            m.box(*sorted((x, x + s * 0.34)), y - 0.06, y, -0.8, 0.8, 'boards', wood, '')
        for z in (-0.8, 0.8):
            m.beam((s * (X + 2.7), H - 0.1, z), (s * (X + 2.8 + n * 0.36), -0.1, z), 0.09, 0.22, 'beam', wood)
    sag = 2.0
    f = lambda x: H - sag * (1 - (x / X) ** 2)  # noqa: E731
    g = lambda x: H + 1.7 - (sag + 0.55) * (1 - (x / X) ** 2)  # noqa: E731
    n = 20
    for i in range(n):
        a, b = -X + 2 * X * i / n, -X + 2 * X * (i + 1) / n
        for z in (-0.72, 0.72):
            m.tube((a, f(a) - 0.05, z * 0.85), (b, f(b) - 0.05, z * 0.85), 0.045, 'canvas', rope, 4)
            m.tube((a, g(a), z), (b, g(b), z), 0.04, 'canvas', rope, 4)
            q = [(a, f(a), z * 0.85), (b, f(b), z * 0.85), (b, g(b), z), (a, g(a), z)]
            u0, u1 = i * 0.24, (i + 1) * 0.24
            m.poly(q, 'canvas', (1.0, 0.95, 0.85), [(u0, 0.996), (u1, 0.996), (u1, 0.879), (u0, 0.879)], mat='cut')
    k = int(2 * X / 0.34)
    for i in range(k):
        x = -X + 2 * X * (i + 0.5) / k
        if i % 23 == 9:
            continue
        w = 0.72 * m.r.uniform(0.9, 1.05)
        t = m.r.uniform(-0.02, 0.02)
        m.beam((x, f(x) + t, -w), (x, f(x) - t, w), 0.24, 0.05, 'boards', mul(wood, m.r.uniform(0.75, 1.1)))
    m.info['span'] = span
    return m


ALL = {f.__name__: f for f in (chapel, cablecar, cable_pylon, cable_cabin, fuel, dish, hospice, viaduct_arch, viaduct_end, dam, mine, arch, sawmill, mill, lodge, mast, observatory, castle, firetower, logging, oasis, fort,
                               icecamp, lighthouse, temple, bridge)}

if __name__ == '__main__':
    want = sys.argv[1:]
    for k, f in ALL.items():
        if not want or k in want:
            f().save()
    if not want or 'train' in want:
        for t in train():
            t.save()

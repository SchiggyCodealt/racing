"""houses.py (v8.2): the houses of the eleven places, from one parametric kit (wkit.py): each style is a function of its variant v,
which picks sizes, storeys, openings, colours and add-ons. Fronts look towards +z.
   /opt/bpyenv/bin/python tools/real/wild_places/houses.py [name ...]        writes $WILD_OUT/<name>.bin and .json (then pack.gd)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, mix  # noqa: E402

mul = K.mul
WHITE, CREAM = (1.12, 1.10, 1.05), (1.10, 1.02, 0.86)
GREYWOOD, BROWN, DARK = (1.0, 0.98, 0.94), (0.80, 0.58, 0.40), (0.50, 0.36, 0.26)
FOOT = -2.6       # how deep foundations reach


def spread(L, n, r=None, side=0.0, **op):
    """n openings evenly along L; r: a chance generator (some are left out)"""
    out = []
    for i in range(n):
        if r and r.random() < 0.18 and n > 1:
            continue
        o = dict(op)
        o['u'] = side + (L - 2 * side) * (i + 0.5) / n
        out.append(o)
    return out


def front(L, n, k, win, door, side=0.0):
    """n places along a front: windows, and the door in the k-th"""
    out = spread(L, n, None, side, **win)
    out[k] = dict(door, u=out[k]['u'])
    door['u'] = out[k]['u']
    return out


def shell(m, L, D, floors, ops, plinth=('rubble', W), out=0.10, y0=0.35, gable=None, corner=None):
    """the walls: floors = [(height, layer, tint)], ops[(floor, side)] = openings (v from the floor's foot), sides f r b l;
    gable: (rise, layer, tint, 'x' | 'z', ops of the front gable, off): triangles on the two ends"""
    X, Z = L / 2, D / 2
    P = {'f': ((-X, Z), (X, Z)), 'r': ((X, Z), (X, -Z)), 'b': ((X, -Z), (-X, -Z)), 'l': ((-X, -Z), (-X, Z))}
    if plinth:
        ring = [(-X - out, Z + out), (X + out, Z + out), (X + out, -Z - out), (-X - out, -Z - out)]
        for i in range(4):
            with m.wall(ring[i], ring[(i + 1) % 4], 0):
                m.poly([(0, FOOT, 0), (m.L, FOOT, 0), (m.L, y0, 0), (0, y0, 0)], *plinth)
                m.poly([(0, y0, 0), (m.L, y0, 0), (m.L - out, y0, -out), (out, y0, -out)], *plinth)
    y = y0
    for i, (h, layer, tint) in enumerate(floors):
        for k, (a, b) in P.items():
            with m.wall(a, b, y):
                m.panel(m.L, 0, h, [dict(o) for o in ops.get((i, k), [])], layer, tint)
        if corner and i in corner:
            for x in (-X, X):
                for z in (-Z, Z):
                    sx, sz = (1 if x > 0 else -1), (1 if z > 0 else -1)
                    lay, tt, w = corner[i]
                    x0, x1 = sorted((x - sx * w, x + sx * 0.04))
                    z0, z1 = sorted((z - sz * w, z + sz * 0.04))
                    m.box(x0, x1, y, y + h, z0, z1, lay, tt, 'du')
        y += h
    if gable:
        rise, layer, tint, axis, gops = gable[:5]
        off = gable[5] if len(gable) > 5 else 0.0
        for s, k in enumerate(('f', 'b') if axis == 'z' else ('r', 'l')):
            a, b = P[k]
            with m.wall(a, b, y):
                c = m.L / 2 - off * (1 if s == 0 else -1)
                m.panel(m.L, 0, [(0, 0), (c, rise), (m.L, 0)], [dict(o) for o in (gops if (s == 0 or axis == 'x') else [])], layer, tint)
    m.hit(-X, X, -Z, Z, round(y + 1, 1))
    return y


def roof_z(m, L, D, *a, **k):
    """a saddle roof whose gables look to the front and the back"""
    with m.yaw((0, 0, 0), 90):
        m.gable(D, L, *a, **k)


def balcony(m, x0, x1, y, z, dep, tint, kind='carved', posts=0, sides=True, rail=1.0):
    """a wooden balcony on joists, before a front wall at z"""
    m.box(x0, x1, y - 0.12, y, z, z + dep, 'boards', mul(tint, 0.95), 'b')
    with m.near():
        n = max(2, int((x1 - x0) / 0.9))
        for i in range(n + 1):
            u = x0 + 0.08 + (x1 - x0 - 0.16) * i / n
            m.beam((u, y - 0.2, z), (u, y - 0.2, z + dep + 0.12), 0.11, 0.16, 'beam', mul(tint, 0.9), skip='u')
    p = [(x0 + 0.04, z), (x0 + 0.04, z + dep - 0.05), (x1 - 0.04, z + dep - 0.05), (x1 - 0.04, z)]
    if not sides:
        p = p[1:3]
    u = 0
    for a, b in zip(p, p[1:]):
        u = m.card(a, b, y + 0.06, rail - 0.12, kind, mul(tint, 1.35), u0=u)
        m.beam((a[0], y + rail, a[1]), (b[0], y + rail, b[1]), 0.12, 0.07, 'beam', tint)
        with m.near():
            m.beam((a[0], y + 0.08, a[1]), (b[0], y + 0.08, b[1]), 0.07, 0.07, 'beam', tint)
    with m.on('snow'):
        a, b = p[-3 if sides else 0], p[-2 if sides else 1]
        m.box(a[0], b[0], y + rail + 0.03, y + rail + 0.14, a[1] - 0.07, a[1] + 0.07, 'snow', W, 'd')
    n = max(2, int((x1 - x0) / 2.4))
    for i in range(n + 1):
        u = x0 + 0.06 + (x1 - x0 - 0.12) * i / n
        m.beam((u, y - (0.1 if posts == 0 else y - FOOT * 0.3), z + dep - 0.06), (u, y + (rail if posts < 2 else posts), z + dep - 0.06), 0.12, 0.12, 'beam', tint)


def porch(m, x0, x1, z, dep, y, h, roof, tint, posts=3, floor='boards', rail=None, lay=('beam', W)):
    """a roofed porch before a wall: floor, posts, a lean-to roof"""
    if floor:
        m.box(x0, x1, FOOT * 0.6, y, z, z + dep, floor, tint, 'b')
    for i in range(posts):
        u = x0 + 0.12 + (x1 - x0 - 0.24) * i / (posts - 1)
        m.beam((u, y, z + dep - 0.14), (u, y + h - 0.05, z + dep - 0.14), 0.13, 0.13, *lay)
    m.beam((x0, y + h, z + dep - 0.14), (x1, y + h, z + dep - 0.14), 0.14, 0.18, *lay)
    top, tt = roof
    m.slab((x0 - 0.3, y + h + 0.05, z + dep + 0.3), (x1 + 0.3, y + h + 0.05, z + dep + 0.3), (x1 + 0.3, y + h + 0.7, z), (x0 - 0.3, y + h + 0.7, z), 0.07, top, tt, edge=lay, sides='abd')
    with m.on('snow'):
        m.slab((x0 - 0.27, y + h + 0.30, z + dep + 0.27), (x1 + 0.27, y + h + 0.30, z + dep + 0.27), (x1 + 0.27, y + h + 0.95, z), (x0 - 0.27, y + h + 0.95, z), 0.24, 'snow', W, under=('snow', W), edge=('snow', W), sides='abd')
    if rail:
        gap = (x0 + x1) / 2
        for a, b in (((x0 + 0.1, z), (x0 + 0.1, z + dep - 0.14)), ((x0 + 0.1, z + dep - 0.14), (gap - 0.8, z + dep - 0.14)), ((gap + 0.8, z + dep - 0.14), (x1 - 0.1, z + dep - 0.14)), ((x1 - 0.1, z + dep - 0.14), (x1 - 0.1, z))):
            m.card(a, b, y + 0.08, 0.82, rail, mul(lay[1], 1.3))
            m.beam((a[0], y + 0.92, a[1]), (b[0], y + 0.92, b[1]), 0.09, 0.07, *lay)
        with m.near():
            m.steps(gap - 0.7, gap + 0.7, z + dep, y, max(2, int(y / 0.2)), layer='boards', tint=tint)


# ---- the Alps -----------------------------------------------------------------------------------------------------------
def chalet(v):
    """white below, larch boards above, a wide low roof, balconies full of geraniums"""
    m = M('chalet_%s' % 'abcd'[v], v)
    r = m.r
    L, D = [(11.5, 10.5), (9.0, 9.5), (13.5, 11.0), (8.0, 8.0)][v]
    wood = [(0.62, 0.42, 0.27), (0.46, 0.33, 0.24), (0.80, 0.55, 0.34), (0.42, 0.36, 0.31)][v]
    trim = mul(wood, 0.72)
    sh = ('boards', [(0.22, 0.42, 0.26), (0.62, 0.16, 0.12), (0.25, 0.42, 0.30), (0.5, 0.36, 0.26)][v], 1)
    red, pink = (0.85, 0.08, 0.07), (0.95, 0.35, 0.45)
    win = dict(v=0.95, w=1.05, h=1.25, frame=WHITE if v != 3 else (0.62, 0.45, 0.3), sill=('beam', trim), shutters=sh, cell=0, box=red if v != 2 else pink)
    up = dict(win, v=0.85, w=1.0, h=1.2, trim=('beam', mul(wood, 1.25), 0.11))
    n = [4, 3, 5, 2][v]
    door = dict(v=-0.02, w=1.15, h=2.15, kind='door', frame=trim, lintel=('beam', trim), pane=True, leaf=('door', (0.8, 0.8, 0.8)))
    fr = front(L, n, n // 2, win, door, 0.4)
    ops = {(0, 'f'): fr, (0, 'l'): spread(D, 2, r, **dict(win, box=None)), (0, 'r'): spread(D, 2, r, **dict(win, box=None)), (0, 'b'): spread(L, 2, r, **dict(win, box=None))}
    glass = dict(v=0.02, w=1.0, h=2.05, frame=WHITE, cell=2, sill=None, box=None)
    U = spread(L, n, None, 0.4, **up)
    for i, o in enumerate(U):
        if i in (n // 2, n // 2 - (n % 2 == 0)):
            o.update(glass)
        else:
            o['box'] = None
    ops.update({(1, 'f'): U, (1, 'l'): spread(D, 3, r, **dict(up, box=None)), (1, 'r'): spread(D, 3, r, **dict(up, box=None)), (1, 'b'): spread(L, 2, r, **dict(up, box=None))})
    low = ('oldplaster' if v in (1, 3) else 'plaster', WHITE)
    fl = [(2.65, *low), (2.55, 'boards' if v != 3 else 'logwall', wood if v != 3 else (0.72, 0.58, 0.46))]
    pitch = [0.42, 0.45, 0.38, 0.5][v]
    y = shell(m, L, D, fl, ops, ('rubble', W), gable=(L / 2 * pitch, 'boards' if v != 3 else 'vboard', wood, 'z', [dict(up, u=L / 2, v=0.55, w=0.95, h=1.0, box=None)]), corner={1: ('beam', trim, 0.2)})
    top = [('slabs', (0.95, 0.93, 0.9)), ('slate', (0.95, 0.85, 0.75)), ('slabs', (0.85, 0.85, 0.86)), ('slate', (1.0, 0.86, 0.74))][v]
    roof_z(m, L, D, y, L / 2 * pitch, 1.25, 1.55, *top, th=0.2, under=('boards', mul(wood, 1.1)), edge=('beam', trim), rafters=0.95, barge=0.34, gutter=(0.35, 0.24, 0.18), ridge=top, stones=1 if v in (1, 3) else 0, snow=0.34)
    balcony(m, -L / 2 - 0.05, L / 2 + 0.05, 0.35 + 2.65, D / 2, 1.15, mul(wood, 0.95), 'carved' if v != 1 else 'bars')
    with m.near():
        for i in range(int(L / 1.1)):
            u = -L / 2 + 0.6 + i * 1.1
            with m.push((0, 0, D / 2 + 1.10)):
                m.flowers(u, u + 0.95, 0.35 + 2.65 + 0.98, red if v != 2 else (pink if i % 2 else red))
        for sx in (-1, 1):      # braces under the eaves' beams
            for zz in (-D / 2 + 0.3, D / 2 - 0.3):
                m.beam((sx * L / 2, y - 0.9, zz), (sx * (L / 2 + 0.95), y - 0.45, zz), 0.12, 0.12, 'beam', trim)
    m.chimney(L * 0.22, -D * 0.12, y + 0.2, y + L / 2 * pitch + 0.75, 0.8, 0.6, 'plaster', WHITE)
    m.pile((L / 2, D / 2 - 1.2), (L / 2, D / 2 - 4.6), 1.45, 0.42, roof=False)
    m.steps(door['u'] - L / 2 - 0.9, door['u'] - L / 2 + 0.9, D / 2 + 0.08, 0.33, 2, 0.34, 'slabs' if False else 'blocks')
    with m.near():
        m.box(-L / 2 + 0.5, -L / 2 + 2.3, 0.42, 0.48, D / 2 + 0.10, D / 2 + 0.52, 'beam', mul(wood, 1.3), '')
        for u in (-L / 2 + 0.65, -L / 2 + 2.05):
            m.box(u, u + 0.1, 0, 0.42, D / 2 + 0.14, D / 2 + 0.46, 'beam', wood, 'du')
        m.beam((door['u'] - L / 2, 2.88, D / 2), (door['u'] - L / 2, 2.88, D / 2 + 0.28), 0.05, 0.05, 'paint', (0.1, 0.1, 0.1))
    m.lamp((door['u'] - L / 2, 2.72, D / 2 + 0.26))
    if v in (0, 2):         # a stone lean-to at the back corner
        s = 1 if v else -1
        with m.push((s * (L / 2 + 1.5), 0, -D / 2 + 2.6)):
            y2 = shell(m, 3.0, 4.6, [(2.2, 'rubble', W)], {(0, 'f'): [dict(u=1.5, v=0, w=1.5, h=1.95, kind='barn', leaf=('oldwood', W), lintel=('beam', trim))]}, y0=0.2)
            m.slab((s * 1.8, y2 - 0.15, 2.6) if s > 0 else (-1.8, y2 - 0.15, -2.6), (s * 1.8, y2 - 0.15, -2.6) if s > 0 else (-1.8, y2 - 0.15, 2.6), (-s * 1.5, y2 + 1.1, -2.6) if s > 0 else (1.5, y2 + 1.1, 2.6),
                   (-s * 1.5, y2 + 1.1, 2.6) if s > 0 else (1.5, y2 + 1.1, -2.6), 0.14, *top, edge=('beam', trim))
            for zz, w0 in ((2.3, 1), (-2.3, -1)):
                p = [(-1.5 * s, y2, zz), (1.5 * s, y2, zz), (-1.5 * s, y2 + 1.05, zz)]
                m.both(p, 'rubble')
    return m


def alpbarn(v):
    """a hay barn of logs on a stone foot, the boards silver with age"""
    m = M('alpbarn_%s' % 'ab'[v], v)
    L, D = [(9.5, 7.5), (6.0, 5.0)][v]
    wood = [(0.95, 0.80, 0.66), (0.80, 0.66, 0.54)][v]
    pitch = 0.48
    big = dict(u=L / 2, v=0.0, w=2.6 if v == 0 else 1.5, h=2.5 if v == 0 else 1.9, kind='barn', leaf=('oldwood', (1.1, 1.0, 0.9)), frame=wood)
    ops = {(1, 'f'): [big], (1, 'l'): [dict(u=D * 0.5, v=1.2, w=0.6, h=0.5, kind='dark')], (0, 'r'): [dict(u=D * 0.4, v=0.1, w=1.0, h=1.5, kind='door', leaf=('oldwood', W), lintel=('beam', wood))]}
    y = shell(m, L, D, [(1.6 if v == 0 else 0.5, 'rubble', W), (2.9 if v == 0 else 2.2, 'logwall', wood)], ops, None if v == 0 else ('fieldstone', W), y0=0.0,
              gable=(L / 2 * pitch, 'vboard', mul(wood, 0.95), 'z', [dict(u=L / 2, v=0.7, w=1.1, h=0.9, kind='dark')]))
    if v == 0:
        m.box(-L / 2, L / 2, FOOT, 0, -D / 2, D / 2, 'rubble', W, 'ud')
        with m.near():      # the ramp up to the threshing floor
            pass
        m.poly([(-1.6, 1.6, D / 2 + 0.02), (-1.6, FOOT, D / 2 + 5.2), (1.6, FOOT, D / 2 + 5.2), (1.6, 1.6, D / 2 + 0.02)], 'boards', (0.75, 0.66, 0.58))
        for sx in (-1.6, 1.6):
            q = [(sx, 1.6, D / 2), (sx, FOOT, D / 2), (sx, FOOT, D / 2 + 5.2)]
            m.both(q, 'rubble')
    with m.near():          # the crossed ends of the logs
        for sx in (-1, 1):
            for sz in (-1, 1):
                for i in range(int((y - 1.6) / 0.28)):
                    yy = (1.6 if v == 0 else 0.5) + 0.14 + i * 0.28
                    if i % 2:
                        m.box(*sorted((sx * L / 2, sx * (L / 2 + 0.22))), yy - 0.12, yy + 0.12, *sorted((sz * D / 2, sz * (D / 2 - 0.2))), 'beam', (1.1, 0.9, 0.7), '')
                    else:
                        m.box(*sorted((sx * L / 2, sx * (L / 2 - 0.2))), yy - 0.12, yy + 0.12, *sorted((sz * D / 2, sz * (D / 2 + 0.22))), 'beam', (1.1, 0.9, 0.7), '')
    roof_z(m, L, D, y, L / 2 * pitch, 1.0, 1.2, 'slate', (1.0, 0.84, 0.70), th=0.14, under=('vboard', wood), edge=('beam', wood), rafters=1.1, barge=0.22, ridge=('slate', (0.9, 0.76, 0.64)), stones=1, snow=0.34)
    m.pile((-L / 2 - 0.0, -D / 2 + 0.6), (-L / 2 - 0.0, D / 2 - 0.8), 1.3)
    return m


# ---- the stone village of the pass ----------------------------------------------------------------------------------------
def stonehouse(v):
    m = M('stone_%s' % 'abcd'[v], v)
    r = m.r
    L, D = [(9.0, 7.5), (12.5, 7.5), (7.0, 6.5), (10.0, 8.0)][v]
    st = [('rubble', (0.92, 0.95, 1.0)), ('fieldstone', (0.90, 0.90, 0.90)), ('oldplaster', (1.18, 1.21, 1.17)), ('rubble', (1.0, 0.97, 0.9))][v]
    up = [('oldplaster', (1.20, 1.14, 1.02)), st, st, ('oldplaster', (1.18, 1.03, 0.80))][v]      # the upper floor: lime-washed on three of them
    wood = [(0.55, 0.40, 0.28), (0.40, 0.48, 0.52), (0.52, 0.36, 0.26), (0.30, 0.42, 0.34)][v]
    sh = ('vboard', mul(wood, 1.25), 1)
    q = ('ashlar', (1.35, 1.3, 1.2))
    win = dict(v=0.95, w=0.85, h=1.15, frame=(0.95, 0.92, 0.85), cell=0, lintel=q, sill=q, shutters=sh, dep=0.34)
    tiny = dict(v=1.2, w=0.5, h=0.6, frame=(0.7, 0.55, 0.4), cell=3, lintel=q, dep=0.38)
    door = dict(v=0, w=1.1, h=2.15, kind='door', leaf=('oldwood', mul(wood, 1.7)), frame=wood, lintel=q, dep=0.34, arch=v == 1)
    F = lambda n, **o: spread(L, n, None, **dict(win, **o))  # noqa: E731
    ops = {(0, 'f'): front(L, [3, 5, 2, 3][v], [0, 2, 1, 1][v], win, door), (1, 'f'): F([3, 4, 2, 3][v]), (0, 'l'): spread(D, 2, r, **tiny), (0, 'r'): spread(D, 2, r, **tiny),
           (1, 'l'): spread(D, 2, r, **win), (1, 'r'): spread(D, 1, None, **win), (1, 'b'): F([3, 4, 2, 3][v]), (0, 'b'): spread(L, 2, None, **tiny)}
    if v == 1:
        ops[(0, 'f')] = [o for o in ops[(0, 'f')] if abs(o['u'] - L * 0.85) > 1.6] + [dict(u=L * 0.85, v=0, w=2.3, h=2.35, kind='barn', arch=True, leaf=('oldwood', (1.0, 0.9, 0.8)), dep=0.4)]
    pitch = [0.62, 0.55, 0.66, 0.58][v]
    fl = [(2.6, *st), (2.35, *up)]
    y = shell(m, L, D, fl, ops, ('rubble', (0.9, 0.9, 0.9)), gable=(D / 2 * pitch, *fl[1][1:], 'x', [dict(tiny, u=D / 2, v=0.8)]),
              corner={i: ('ashlar', (1.25, 1.2, 1.1), 0.42) for i in (0, 1)} if v == 2 else ({1: ('ashlar', (1.15, 1.1, 1.0), 0.38)} if v == 0 else None))
    m.gable(L, D, y, D / 2 * pitch, 0.45, 0.35, 'slabs', [(1.0, 1.0, 1.0), (0.9, 0.9, 0.92), (1.05, 1.0, 0.92), (0.85, 0.86, 0.9)][v], th=0.13, under=('boards', wood), edge=('slabs', (0.8, 0.8, 0.8)), rafters=0.8, ridge=('slabs', (0.8, 0.8, 0.8)), snow=0.3)
    m.chimney(L * 0.5 - 0.7, 0.0, y, y + D / 2 * pitch + 0.9, 0.75, 0.75, *(st if v != 2 else ('rubble', W)))
    if v == 2:
        m.chimney(-L * 0.5 + 0.6, 0.0, y, y + D / 2 * pitch + 0.7, 0.6, 0.6, 'rubble', W)
    if v in (0, 3):         # stairs outside, up to the first floor's door
        s = -1 if v else 1
        n = 11
        with m.push((s * L / 2, 0, 0)):
            for i in range(n):
                z0 = D / 2 - 0.4 - i * 0.29
                m.box(*sorted((0, s * 1.15)), FOOT, 0.35 + 2.6 * (i + 1) / n, z0 - 0.29, z0, 'rubble', W, 'd')
            m.box(*sorted((0, s * 1.15)), FOOT, 0.35 + 2.6, D / 2 - 0.4 - n * 0.29 - 1.3, D / 2 - 0.4 - n * 0.29, 'rubble', W, 'd')
            m.beam((s * 1.1, 1.25, D / 2 - 0.4), (s * 1.1, 3.9, D / 2 - 0.4 - n * 0.29), 0.07, 0.07, 'paint', (0.12, 0.12, 0.12))
            for i in (0, 5, n):
                m.beam((s * 1.1, 0.35 + 2.6 * i / n, D / 2 - 0.45 - i * 0.29), (s * 1.1, 0.35 + 2.6 * i / n + 0.9, D / 2 - 0.45 - i * 0.29), 0.05, 0.05, 'paint', (0.12, 0.12, 0.12))
        m.hit(*sorted((s * L / 2, s * (L / 2 + 1.2))), D / 2 - 5, D / 2 - 0.3, 4)
    if v == 1:              # a wooden gallery under the eaves
        balcony(m, -L * 0.42, L * 0.18, 0.35 + 2.6, D / 2, 0.95, mul(wood, 1.2), 'bars')
    m.pile((-L / 2 + 0.3, D / 2 + 0.1), (-L / 2 + 1.7, D / 2 + 0.1), 1.2)
    with m.near():
        m.box(L / 2 - 2.0, L / 2 - 0.6, 0, 0.45, D / 2 + 0.15, D / 2 + 0.55, 'ashlar', (1.2, 1.2, 1.15), 'd')
    m.lamp((door['u'] - L / 2 + 0.95, 2.45, D / 2 + 0.22))
    return m


# ---- half-timbered ----------------------------------------------------------------------------------------------------------
def timbered(v):
    m = M('timber_%s' % 'abcd'[v], v)
    r = m.r
    L, D = [(9.5, 9.0), (12.5, 8.0), (7.5, 9.5), (10.5, 8.5)][v]
    fill = [(1.12, 1.06, 0.92), (1.12, 0.98, 0.72), (1.10, 1.08, 1.02), (1.10, 0.86, 0.70)][v]
    wood = [(0.34, 0.24, 0.18), (0.42, 0.22, 0.16), (0.27, 0.21, 0.18), (0.38, 0.27, 0.20)][v]
    q = ('ashlar', (1.3, 1.15, 0.95))
    axis = 'z' if v in (0, 2) else 'x'
    pitch = [1.05, 0.95, 1.2, 1.0][v]
    sh = ('boards', [(0.30, 0.42, 0.30), (0.36, 0.20, 0.16), (0.25, 0.34, 0.44), (0.32, 0.44, 0.30)][v], 1)
    win = dict(v=0.95, w=1.0, h=1.2, frame=WHITE, cell=0, sill=('beam', wood), trim=('beam', wood, 0.13), dep=0.12)
    g = dict(win, trim=None, lintel=q, sill=q, dep=0.28, shutters=sh)
    door = dict(v=0, w=1.2, h=2.2, kind='door', leaf=('door', (0.7, 0.75, 0.7)), frame=wood, lintel=('beam', wood), pane=True)
    n = [3, 5, 3, 4][v]
    gf = ('blocks', (1.05, 0.98, 0.88)) if v in (0, 3) else ('plaster', fill)
    ops = {(0, 'f'): front(L, n, [1, 2, 0, 2][v], g, door), (0, 'l'): spread(D, 2, r, **g), (0, 'r'): spread(D, 2, r, **g), (0, 'b'): spread(L, 2, r, **g)}
    up = {'f': spread(L, n, **dict(win, box=(0.85, 0.1, 0.12) if v % 2 == 0 else None)), 'l': spread(D, 3, r, **win), 'r': spread(D, 3, r, **win), 'b': spread(L, 3, r, **win)}
    span = L if axis == 'z' else D
    rise = span / 2 * pitch
    gw = [dict(win, u=span / 2 - 0.95, v=0.5, w=0.85, h=1.05), dict(win, u=span / 2 + 0.95, v=0.5, w=0.85, h=1.05)]
    if rise > 4:
        gw.append(dict(win, u=span / 2, v=2.75, w=0.7, h=0.8))
    shell(m, L, D, [(2.75, *gf)], ops, ('blocks', (0.85, 0.8, 0.75)))
    J = 0.32                # the upper floor stands out over the lower one
    y1 = 0.35 + 2.75
    L2, D2 = L + 2 * J, D + 2 * J
    m.box(-L2 / 2, L2 / 2, y1, y1 + 0.26, -D2 / 2, D2 / 2, 'beam', wood, 'u')
    with m.push((0, 0, 0)):
        keep = m.solid['box'][:]
        shift = lambda ops: [dict(o, u=o['u'] + J) for o in ops]  # noqa: E731
        y = shell(m, L2, D2, [(2.55, 'plaster', fill)], {(0, k): shift(o) for k, o in up.items()}, None, y0=y1 + 0.26, gable=(rise + J * pitch, 'plaster', fill, axis, [dict(o, u=o['u'] + J) for o in gw]))
        m.solid['box'] = keep
    # the frame: posts, rails, braces; a little proud of the plaster
    def timber(u0, v0, u1, v1, w=0.17):
        z = 0.03
        d = math.hypot(u1 - u0, v1 - v0)
        nx, ny = -(v1 - v0) / d * w / 2, (u1 - u0) / d * w / 2
        T = 1.6
        o = r.random()
        P = [(u0 - nx, v0 - ny, z), (u1 - nx, v1 - ny, z), (u1 + nx, v1 + ny, z), (u0 + nx, v0 + ny, z)]
        m.poly(P, 'beam', wood, [(o, o), (o + d / T, o), (o + d / T, o + w / T), (o, o + w / T)])
        with m.near():
            for a, b in ((P[1], P[0]), (P[3], P[2])):
                m.poly([a, b, (b[0], b[1], 0), (a[0], a[1], 0)], 'beam', mul(wood, 0.7))
    X, Z = L2 / 2, D2 / 2
    sides = {'f': ((-X, Z), (X, Z)), 'r': ((X, Z), (X, -Z)), 'b': ((X, -Z), (-X, -Z)), 'l': ((-X, -Z), (-X, Z))}
    for k, (a, b) in sides.items():
        with m.wall(a, b, y1 + 0.26):
            WL, H = m.L, 2.55
            hol = sorted([(o['u'] + J - o['w'] / 2 - 0.13, o['u'] + J + o['w'] / 2 + 0.13) for o in up[k]])
            timber(0, 0.09, WL, 0.09, 0.18)
            timber(0, H - 0.09, WL, H - 0.09, 0.18)
            posts = [0.1, WL - 0.1] + [x for h in hol for x in (h[0] - 0.02, h[1] + 0.02)]
            for x in posts:
                timber(x, 0.18, x, H - 0.18)
            ps = sorted(posts)
            for i, (x0, x1) in enumerate(zip(ps, ps[1:])):
                mid = (x0 + x1) / 2
                if any(h0 < mid < h1 for h0, h1 in hol):
                    timber(x0, 0.52, x1, 0.52, 0.12) if False else None
                    if (i + v) % 3 == 0:
                        timber(x0 + 0.08, 0.2, x1 - 0.08, 0.78, 0.11)
                        timber(x0 + 0.08, 0.78, x1 - 0.08, 0.2, 0.11)
                    continue
                if x1 - x0 > 0.75:
                    if i in (0, len(ps) - 2):
                        s = i == 0
                        timber(x1 if s else x0, 0.2, x0 if s else x1, H - 0.25, 0.14)
                        timber(x0, H * 0.55, x1, H * 0.55, 0.13)
                    else:
                        timber(x0, 0.95, x1, 0.95, 0.13)
                        if x1 - x0 > 1.6:
                            timber(mid, 0.95, mid, H - 0.18)
    y = y1 + 0.26 + 2.55
    R2 = rise + J * pitch
    span2 = span + 2 * J
    ends = ('f', 'b') if axis == 'z' else ('r', 'l')
    for k in ends:
        a, b = sides[k]
        with m.wall(a, b, y):
            c = span2 / 2
            pr = lambda u: R2 * (1 - abs(u - c) / c)  # noqa: E731
            timber(0.2, 0.09, span2 - 0.2, 0.09, 0.18)
            levels = [1.75, 3.7] if R2 > 4.4 else [1.75]
            for h in levels:
                if h < R2 - 0.4:
                    e = c * (1 - h / R2)
                    timber(c - e, h, c + e, h, 0.15)
            for u in (c - 1.75, c - 0.35, c + 0.35, c + 1.75, c - 3.1, c + 3.1):
                if 0.6 < u < span2 - 0.6:
                    timber(u, 0.18, u, min(1.68, pr(u) - 0.05), 0.14)
            for sg in (-1, 1):
                if pr(c + sg * 2.9) > 1.5 or True:
                    timber(c + sg * 1.85, 1.65, c + sg * min(3.0, c - 1.0), 0.2, 0.13)
            if R2 > 4.4:
                for u in (c - 0.55, c + 0.55):
                    timber(u, 1.83, u, min(3.6, pr(u) - 0.05), 0.12)
    tl = ('tiles', [(1.15, 0.92, 0.82), (1.25, 0.88, 0.72), (1.0, 0.95, 0.9), (1.3, 0.84, 0.66)][v])
    kw = dict(th=0.13, under=('boards', wood), edge=('beam', wood), rafters=0.75, barge=0.24, gutter=(0.36, 0.30, 0.26), ridge=('tiles', mul(tl[1], 0.9)), half=1.1 if v in (0, 3) else 0.0)
    if axis == 'z':
        with m.yaw((0, 0, 0), 90):
            m.gable(D2, L2, y, R2, 0.42, 0.5, *tl, **kw)
    else:
        m.gable(L2, D2, y, R2, 0.42, 0.45, *tl, **kw)
        for u in ((-L * 0.22, L * 0.22) if v == 1 else (0,)):       # dormers
            with m.push((u, y + 0.7, D2 / 2 - 0.55)):
                shell(m, 1.7, 1.6, [(1.25, 'plaster', fill)], {(0, 'f'): [dict(win, u=0.85, v=0.15, w=0.95, h=0.95)]}, None, y0=0)
                m.solid['box'].pop()
                with m.wall((-0.85, 0.8), (0.85, 0.8), 1.25):
                    m.poly([(0, 0, 0), (1.7, 0, 0), (0.85, 0.8, 0)], 'plaster', fill)
                with m.yaw((0, 0, -0.9), 90):
                    m.gable(3.4, 1.7, 1.25, 0.8, 0.18, 0.2, *tl, th=0.08, edge=('beam', wood), snow=0.2)
    m.chimney(-span * 0.18 if axis == 'x' else span * 0.2, -0.6 if axis == 'x' else -D * 0.15, y + 0.4, y + R2 + 0.75, 0.75, 0.6, 'blocks', (1.2, 0.8, 0.65), 'slab')
    m.steps(door['u'] - L / 2 - 0.8, door['u'] - L / 2 + 0.8, D / 2 + 0.08, 0.33, 2, 0.32, 'blocks')
    m.lamp((door['u'] - L / 2 + 0.95, 2.4, D / 2 + 0.25))
    with m.near():
        m.box(-L / 2 + 0.6, -L / 2 + 2.2, 0.40, 0.46, D / 2 + 0.12, D / 2 + 0.52, 'beam', (0.7, 0.6, 0.5), '')
        for u in (-L / 2 + 0.7, -L / 2 + 2.0):
            m.box(u, u + 0.1, 0, 0.4, D / 2 + 0.16, D / 2 + 0.48, 'beam', wood, 'du')
    if v in (1, 3):
        m.pile((L / 2, D / 2 - 1), (L / 2, D / 2 - 4.5), 1.4)
    return m


def timberbarn(v=0):
    m = M('timberbarn', v)
    L, D = 15.0, 9.5
    wood, red = (0.36, 0.27, 0.21), (1.15, 0.80, 0.62)
    big = dict(v=0, w=3.4, h=3.5, kind='barn', leaf=('oldwood', (1.1, 1.0, 0.92)), frame=wood)
    ops = {(0, 'f'): [dict(big, u=L * 0.34), dict(u=L * 0.75, v=0, w=1.1, h=2.1, kind='door', leaf=('oldwood', W), frame=wood), dict(u=L * 0.9, v=1.2, w=0.8, h=0.7, frame=(0.9, 0.9, 0.85), cell=3), dict(u=L * 0.62, v=1.2, w=0.8, h=0.7, frame=(0.9, 0.9, 0.85), cell=3)],
           (0, 'b'): [dict(big, u=L * 0.66)]}
    y = shell(m, L, D, [(4.0, 'blocks', red)], ops, ('blocks', (0.8, 0.75, 0.7)), y0=0.2, gable=(D / 2 * 1.0, 'oldwood', (1.0, 0.92, 0.85), 'x', [dict(u=D / 2, v=0.6, w=1.4, h=1.5, kind='barn', leaf=('oldwood', (0.8, 0.75, 0.7)))]))
    m.gable(L, D, y, D / 2 * 1.0, 0.6, 0.45, 'tiles', (1.1, 0.88, 0.78), th=0.14, under=('boards', wood), edge=('beam', wood), rafters=0.9, barge=0.2, gutter=(0.4, 0.38, 0.36), ridge=('tiles', (1.0, 0.8, 0.7)))
    m.pile((L / 2 - 6.0, D / 2 + 0.1), (L / 2 - 4.6, D / 2 + 0.1), 1.3)
    return m


# ---- Lapland ----------------------------------------------------------------------------------------------------------------
def cabin(v):
    """red boards, white corners, a porch, deep snow; b: turf coloured roof, c: a storehouse on legs"""
    m = M('cabin_%s' % 'abcd'[v], v)
    r = m.r
    if v == 3:
        L, D, by = 3.4, 3.4, 1.9
        wood = (0.72, 0.56, 0.44)
        for sx in (-1, 1):
            for sz in (-1, 1):
                m.log((sx * 1.2, FOOT * 0.4, sz * 1.2), (sx * 1.1, by, sz * 1.1), 0.17, W, 7, 'bark', 0.13)
                m.box(sx * 1.1 - 0.3, sx * 1.1 + 0.3, by, by + 0.12, sz * 1.1 - 0.3, sz * 1.1 + 0.3, 'beam', wood, '')
        with m.push((0, by + 0.12, 0)):
            y = shell(m, L, D, [(2.0, 'logwall', wood)], {(0, 'f'): [dict(u=L / 2, v=0.05, w=0.9, h=1.6, kind='door', leaf=('oldwood', W), frame=wood)]}, None, y0=0, gable=(1.0, 'logwall', wood, 'z', []))
            m.box(-L / 2, L / 2, -0.14, 0, -D / 2, D / 2, 'boards', wood, 'u')
            roof_z(m, L, D, y, 1.0, 0.55, 0.7, 'thatch', (0.5, 0.5, 0.4), th=0.16, edge=('beam', wood), barge=0.2, snow=0.42)
        with m.near():
            for i in range(6):
                m.beam((-0.4, 0.3 + i * 0.3, D / 2 + 0.75 - i * 0.12), (0.4, 0.3 + i * 0.3, D / 2 + 0.75 - i * 0.12), 0.06, 0.06, 'beam', wood)
            for s in (-0.42, 0.42):
                m.beam((s, -0.3, D / 2 + 0.95), (s, by + 0.2, D / 2 + 0.05), 0.08, 0.08, 'beam', wood)
        m.solid['box'] = []
        m.hit(-1.4, 1.4, -1.4, 1.4, 4)
        return m
    L, D = [(8.5, 6.5), (11.0, 7.0), (6.0, 5.0)][v]
    red = [(0.70, 0.15, 0.10), (0.62, 0.13, 0.10), (0.58, 0.16, 0.11)][v]
    wh = ('siding', (1.35, 1.35, 1.32))
    win = dict(v=0.85, w=1.05, h=1.15, frame=(1.3, 1.3, 1.27), cell=1 if v != 1 else 0, trim=(*wh, 0.12), dep=0.08)
    door = dict(v=0, w=1.0, h=2.05, kind='door', leaf=('boards', [(0.35, 0.5, 0.45), (0.9, 0.9, 0.85), (0.3, 0.38, 0.5)][v]), frame=(1.3, 1.3, 1.27), trim=(*wh, 0.12), pane=True, dep=0.08)
    n = [3, 4, 2][v]
    ops = {(0, 'f'): front(L, n, 1, win, door), (0, 'l'): spread(D, 2, r, **win), (0, 'r'): spread(D, 2, r, **win), (0, 'b'): spread(L, 2, r, **win)}
    pitch = [0.62, 0.55, 0.7][v]
    y = shell(m, L, D, [(2.55, 'vboard' if v != 1 else 'siding', red)], ops, ('fieldstone', (0.9, 0.9, 0.95)), y0=0.45, gable=(D / 2 * pitch, 'vboard', red, 'x', [dict(win, u=D / 2, v=0.35, w=0.8, h=0.8)]), corner={0: (*wh, 0.15)})
    top = [('iron', (0.42, 0.44, 0.46)), ('thatch', (0.62, 0.60, 0.42)), ('iron', (0.62, 0.30, 0.24))][v]
    m.gable(L, D, y, D / 2 * pitch, 0.5, 0.45, *top, th=0.13, under=('boards', (0.8, 0.7, 0.6)), edge=wh, rafters=0.8, barge=0.2, ridge=top, snow=0.48)
    m.chimney(L * 0.18, -0.35, y + 0.2, y + D / 2 * pitch + 0.8, 0.65, 0.65, 'blocks', (1.05, 0.75, 0.62))
    pw = 2.6 if v != 1 else 4.4
    c = door['u'] - L / 2
    porch(m, c - pw / 2, c + pw / 2, D / 2, 1.7, 0.42, 2.15, top, (0.85, 0.75, 0.62), 2 if v != 1 else 3, rail='bars', lay=('beam', (1.35, 1.35, 1.3)))
    m.lamp((c + 0.85, 2.3, D / 2 + 0.2))
    m.pile((-L / 2, -D / 2 + 0.5), (-L / 2, D / 2 - 0.8), 1.4, roof=True)
    with m.near():          # skis against the wall
        for i in range(3):
            u = L / 2 - 0.45 - i * 0.16
            m.box(u, u + 0.09, 0.1, 2.0, D / 2 + 0.06, D / 2 + 0.09, 'paint', [(0.9, 0.2, 0.15), (0.2, 0.4, 0.8), (0.95, 0.8, 0.2)][i], 'b')
    with m.on('snow'):      # drifts along the walls
        for a, b in (((-L / 2, D / 2), (c - pw / 2 - 0.1, D / 2)), ((L / 2, D / 2), (L / 2, -D / 2)), ((L / 2, -D / 2), (-L / 2, -D / 2))):
            with m.wall(a, b, 0):
                k = 5
                hs = [m.r.uniform(0.35, 0.8) for _ in range(k + 1)]
                for i in range(k):
                    u0, u1 = m.L * i / k, m.L * (i + 1) / k
                    m.poly([(u0, -0.4, 1.7), (u1, -0.4, 1.7), (u1, hs[i + 1] * 0.4, 0.8), (u0, hs[i] * 0.4, 0.8)], 'snow')
                    m.poly([(u0, hs[i] * 0.4, 0.8), (u1, hs[i + 1] * 0.4, 0.8), (u1, hs[i + 1] + 0.3, 0.05), (u0, hs[i] + 0.3, 0.05)], 'snow')
    return m


# ---- the desert ---------------------------------------------------------------------------------------------------------------
def rounded(m, x0, x1, z0, z1, y0, y1, layer, tint, r=0.28, batter=0.18, para=0.45, ops=None, k=2):
    """a block of mud with soft corners, leaning walls and a parapet round its flat roof"""
    cor = []
    for (cx, cz, a0) in ((x1 - r, z1 - r, 90), (x1 - r, z0 + r, 0), (x0 + r, z0 + r, -90), (x0 + r, z1 - r, -180)):
        cor.append((cx, cz, a0))
    ops = ops or {}
    H = y1 - y0
    # flat faces with openings (upright), soft corners between
    F = {'f': ((x0 + r, z1), (x1 - r, z1)), 'r': ((x1, z1 - r), (x1, z0 + r)), 'b': ((x1 - r, z0), (x0 + r, z0)), 'l': ((x0, z0 + r), (x0, z1 - r))}
    for key, (a, b) in F.items():
        with m.wall(a, b, y0):
            m.poly([(0, FOOT, batter), (m.L, FOOT, batter), (m.L, 0.0, batter * 0.55), (0, 0.0, batter * 0.55)], layer, mul(tint, 0.94))
            m.poly([(0, 0.0, batter * 0.55), (m.L, 0.0, batter * 0.55), (m.L, 0.42, 0), (0, 0.42, 0)], layer, tint)
            n = max(2, int(m.L / 1.6))
            top = [(m.L * i / n, H + m.r.uniform(-0.05, 0.05)) for i in range(n + 1)]
            m.panel(m.L, 0.42, top, [dict(o, v=max(o['v'], 0.42) if o.get('kind') != 'door' else 0.42, h=o['h'] - (0.42 if o.get('kind') == 'door' else 0)) for o in ops.get(key, [])], layer, tint, 0.3)
            for (u0, v0), (u1, v1) in zip(top, top[1:]):
                m.poly([(u0, v0, 0), (u1, v1, 0), (u1, v1 + 0.02, -0.12), (u0, v0 + 0.02, -0.12)], layer, mul(tint, 1.05), None, [(0, 0.6, 0.8), (0, 0.6, 0.8), (0, 1, 0), (0, 1, 0)])
                m.poly([(u0, v0 + 0.02, -0.12), (u1, v1 + 0.02, -0.12), (u1, v1 - 0.03, -0.3), (u0, v0 - 0.03, -0.3)], layer, mul(tint, 1.05), None, [(0, 1, 0), (0, 1, 0), (0, 0.6, -0.8), (0, 0.6, -0.8)])
                m.poly([(u1, v1 - 0.03, -0.3), (u1, H - para, -0.3), (u0, H - para, -0.3), (u0, v0 - 0.03, -0.3)], layer, tint)
    q = lambda c, y, e, a: (c[0] + (r + e) * math.cos(math.radians(a)), y, c[1] + (r + e) * math.sin(math.radians(a)))  # noqa: E731
    for cx, cz, a0 in cor:
        S = [(FOOT + y0, batter), (y0, batter * 0.55), (y0 + 0.42, 0), (y1, 0), (y1 + 0.02, -0.12)]
        A = [a0 - 90 * i / k for i in range(k + 1)]
        # seen from outside, left to right
        A = A if True else A[::-1]
        m.loft([[q((cx, cz), y, e, a) for a in A] for y, e in S], layer, tint, True, False)
        m.poly([(cx, y1 + 0.02, cz)] + [q((cx, cz), y1 + 0.02, -0.12, a) for a in A], layer, mul(tint, 1.05))
    m.flat([(x0 + 0.28, z1 - 0.28), (x1 - 0.28, z1 - 0.28), (x1 - 0.28, z0 + 0.28), (x0 + 0.28, z0 + 0.28)], y1 - para, layer, mul(tint, 0.9))
    m.hit(x0, x1, z0, z1, round(y1 + 1, 1))


def vigas(m, x0, x1, y, z, step=0.8, tint=(0.62, 0.46, 0.34), out=0.4, r=0.075):
    with m.near():
        n = max(2, int((x1 - x0) / step))
        for i in range(n):
            x = x0 + (x1 - x0) * (i + 0.5) / n
            m.log((x, y, z - 0.05), (x, y + 0.02, z + out * m.r.uniform(0.8, 1.15)), r, tint, 6, 'beam')


def adobe(v):
    m = M('adobe_%s' % 'abc'[v], v)
    mud = [(1.05, 0.72, 0.50), (1.12, 0.82, 0.62), (1.02, 0.64, 0.44)][v]
    blue = [(0.16, 0.42, 0.50), (0.20, 0.36, 0.55), (0.45, 0.20, 0.14)][v]
    win = dict(v=1.0, w=0.8, h=0.9, frame=mul(blue, 1.4), cell=1, lintel=None, sill=('beam', (0.6, 0.45, 0.33)), dep=0.32)
    door = dict(v=0.42, w=1.05, h=2.15, kind='door', leaf=('boards', mul(blue, 1.2)), frame=mul(blue, 1.3))
    if v == 0:
        rounded(m, -5, 5, -3.6, 3.6, 0, 3.4, 'mud', mud, ops={'f': [dict(win, u=1.8), dict(door, u=4.7), dict(win, u=7.4)], 'l': [dict(win, u=3)], 'r': [dict(win, u=3.4)], 'b': [dict(win, u=3)]})
        rounded(m, -4.6, -0.4, -3.2, 2.2, 3.0, 5.7, 'mud', mul(mud, 1.03), ops={'f': [dict(win, u=1.7)], 'r': [dict(win, u=2.4)]})
        m.solid['box'].pop()
        vigas(m, -4.7, 4.7, 2.75, 3.6)
        vigas(m, -4.3, -0.7, 5.15, 2.2)
        with m.near():
            for s in (-0.25, 0.25):
                m.log((1.7 + s, 0, 4.6), (1.7 + s, 4.2, 3.35), 0.045, (0.7, 0.55, 0.4), 5, 'beam')
            for i in range(10):
                t = 0.05 + i * 0.095
                m.log((1.4, 4.2 * t, 4.6 - 1.25 * t), (2.0, 4.2 * t, 4.6 - 1.25 * t), 0.03, (0.7, 0.55, 0.4), 4, 'beam')
        porchz = 3.6
        x0, x1 = 2.2, 4.8
    elif v == 1:
        rounded(m, -6.5, 1.8, -3.2, 3.2, 0, 3.3, 'mud', mud, ops={'f': [dict(win, u=1.5), dict(door, u=3.7), dict(win, u=6.2)], 'l': [dict(win, u=3)], 'b': [dict(win, u=3), dict(win, u=6)]})
        rounded(m, 1.4, 6.3, -4.2, 1.6, 0, 3.9, 'mud', mul(mud, 0.96), ops={'f': [dict(win, u=2.2)], 'r': [dict(win, u=2.8)]})
        vigas(m, -6.2, 1.2, 2.7, 3.2)
        vigas(m, 1.7, 6.0, 3.3, 1.6)
        porchz = 3.2
        x0, x1 = -5.6, 0.6
        # an oven like a beehive
        m.lathe((4.6, 0, 4.4), [(0.95, -0.6), (0.98, 0.3), (0.80, 0.8), (0.45, 1.18), (0.0, 1.32)], 10, 'mud', mud)
        with m.push((4.6, 0, 5.32)):
            m.poly([(-0.28, 0.12, 0.03), (0.28, 0.12, 0.03), (0.24, 0.6, -0.10), (0, 0.72, -0.14), (-0.24, 0.6, -0.10)], 'paint', (0.03, 0.03, 0.03))
        m.hit_round(4.6, 4.4, 1.0, 1.4)
    else:
        rounded(m, -3.6, 3.6, -3.0, 3.0, 0, 3.2, 'mud', mud, ops={'f': [dict(door, u=2.0), dict(win, u=4.8)], 'l': [dict(win, u=2.6)], 'r': [dict(win, u=2.6)]})
        vigas(m, -3.3, 3.3, 2.65, 3.0)
        porchz = 3.0
        x0, x1 = -3.4, 0.4
    # a ramada: poles and a roof of sticks before the door
    wood = (0.72, 0.56, 0.42)
    for x in (x0, (x0 + x1) / 2, x1):
        m.log((x, -0.6, porchz + 2.4), (x + 0.05, 2.45, porchz + 2.35), 0.085, wood, 6, 'beam')
    m.log((x0 - 0.3, 2.5, porchz + 2.38), (x1 + 0.3, 2.54, porchz + 2.38), 0.08, wood, 6, 'beam')
    m.slab((x0 - 0.35, 2.6, porchz + 2.75), (x1 + 0.35, 2.6, porchz + 2.75), (x1 + 0.35, 2.85, porchz), (x0 - 0.35, 2.85, porchz), 0.08, 'palm', (1.0, 0.86, 0.7), under=('palm', (0.7, 0.6, 0.5)), edge=('palm', W), sides='abcd')
    with m.near():
        for i in range(4):  # strings of chillies, a pot
            m.lathe((x0 + 0.6 + i * 0.5, 1.75, porchz + 2.32), [(0.0, 0), (0.07, 0.12), (0.09, 0.4), (0.02, 0.62)], 5, 'thatch', (1.5, 0.18, 0.12))
        for x, k in ((x1 + 0.7, 1.0), (x1 + 1.25, 0.7)):
            m.lathe((x, 0, porchz + 0.6), [(0.16 * k, 0), (0.34 * k, 0.28 * k), (0.30 * k, 0.55 * k), (0.16 * k, 0.70 * k), (0.20 * k, 0.78 * k), (0.13 * k, 0.78 * k)], 9, 'mud', (1.2, 0.62, 0.40))
    m.box(x0 + 0.3, x0 + 2.0, 0, 0.45, porchz, porchz + 0.5, 'mud', mud, 'bd')
    m.lamp((x1 - 0.2, 2.15, porchz + 2.3))
    return m


def tinhouse(v):
    """boards or plaster under corrugated iron: hamlets, ranches"""
    m = M('tin_%s' % 'abc'[v], v)
    r = m.r
    L, D = [(9.0, 6.5), (12.0, 7.0), (6.5, 5.5)][v]
    wall = [('siding', (0.95, 0.86, 0.68)), ('vboard', (1.05, 0.90, 0.74)), ('plaster', (0.70, 0.86, 0.82))][v]
    roof = [('rustiron', (1.05, 1.0, 1.0)), ('iron', (0.98, 0.90, 0.84)), ('rustiron', (0.9, 0.95, 1.05))][v]
    fr = [(1.1, 1.08, 1.0), (0.42, 0.52, 0.46), (0.95, 0.9, 0.8)][v]
    win = dict(v=0.9, w=0.95, h=1.25, frame=fr, cell=1, trim=('siding', mul(fr, 1.1), 0.1), dep=0.08)
    door = dict(v=0, w=1.05, h=2.1, kind='door', leaf=('boards', mul(fr, 0.8)), frame=fr, trim=('siding', mul(fr, 1.1), 0.1), dep=0.08)
    ops = {(0, 'f'): front(L, [3, 5, 2][v], [1, 2, 0][v], win, door), (0, 'l'): spread(D, 2, r, **win), (0, 'r'): spread(D, 2, r, **win), (0, 'b'): spread(L, 3, r, **win)}
    pitch = [0.55, 0.5, 0.42][v]
    y = shell(m, L, D, [(2.75, *wall)], ops, ('concrete' if v == 2 else 'blocks', (1.0, 0.85, 0.72)), y0=0.45, gable=(D / 2 * pitch, *wall, 'x', [dict(u=D / 2, v=0.3, w=0.6, h=0.5, kind='dark')]))
    m.gable(L, D, y, D / 2 * pitch, 0.4, 0.35, *roof, th=0.05, under=('boards', (0.7, 0.6, 0.5)), edge=('beam', (0.8, 0.7, 0.6)), rafters=0.9, ridge=(roof[0], mul(roof[1], 0.9)), snow=0.2)
    porch(m, -L / 2 + 0.2, L / 2 - 0.2, D / 2, 2.1, 0.42, 2.25, (roof[0], mul(roof[1], 0.93)), (0.92, 0.78, 0.64), [4, 5, 3][v], rail='bars' if v != 2 else None, lay=('beam', (0.95, 0.88, 0.78)))
    # a stovepipe, a water butt, an old chair
    m.lathe((L * 0.28, y - 0.2, -D * 0.2), [(0.10, 0), (0.10, D / 2 * pitch + 0.9), (0.2, D / 2 * pitch + 0.95), (0.0, D / 2 * pitch + 1.2)], 7, 'rust', (1.2, 1.2, 1.2))
    m.smoke(L * 0.28, y + D / 2 * pitch + 0.9, -D * 0.2)
    m.lathe((L / 2 + 0.55, -0.4, D / 2 - 0.6), [(0.42, 0), (0.45, 0.7), (0.42, 1.55), (0.36, 1.55), (0.36, 1.45), (0, 1.45)], 10, 'rustiron', W)
    with m.near():
        x, z = -L * 0.3, D / 2 + 0.9
        m.box(x - 0.25, x + 0.25, 0.85, 0.90, z - 0.25, z + 0.25, 'beam', W, '')
        m.box(x - 0.25, x + 0.25, 0.9, 1.4, z - 0.27, z - 0.22, 'vboard', W, '')
        for a in (-0.21, 0.21):
            for b in (-0.21, 0.21):
                m.box(x + a - 0.025, x + a + 0.025, 0.42, 0.86, z + b - 0.025, z + b + 0.025, 'beam', W, 'du')
    m.lamp((door['u'] - L / 2 + 0.85, 2.4, D / 2 + 0.2))
    return m


def ranchbarn(v=0):
    """a western barn: gambrel roof, weathered red boards, a big door"""
    m = M('ranchbarn', v)
    L, D = 11.0, 15.0
    red, wh = (0.72, 0.24, 0.17), ('siding', (1.3, 1.28, 1.2))
    ops = {(0, 'f'): [dict(u=L / 2, v=0, w=3.6, h=3.6, kind='barn', leaf=('vboard', (0.62, 0.20, 0.15)), frame=(1.3, 1.28, 1.2), trim=(*wh, 0.14), dep=0.06), dict(u=1.3, v=1.2, w=0.8, h=0.9, frame=(1.2, 1.2, 1.1), cell=1, trim=(*wh, 0.1)), dict(u=L - 1.3, v=1.2, w=0.8, h=0.9, frame=(1.2, 1.2, 1.1), cell=1, trim=(*wh, 0.1))],
           (0, 'l'): spread(D, 4, None, v=1.2, w=0.8, h=0.8, frame=(1.2, 1.2, 1.1), cell=1, trim=(*wh, 0.1)), (0, 'r'): spread(D, 4, None, v=1.2, w=0.8, h=0.8, frame=(1.2, 1.2, 1.1), cell=1, trim=(*wh, 0.1))}
    y = shell(m, L, D, [(4.0, 'vboard', red)], ops, ('concrete', (0.95, 0.88, 0.8)), y0=0.25, corner={0: (*wh, 0.16)})
    P = [(0, 0), (1.5, 2.6), (L / 2, 4.3), (L - 1.5, 2.6), (L, 0)]
    for a, b, o in (((-L / 2, D / 2), (L / 2, D / 2), [dict(u=L / 2, v=0.9, w=1.5, h=1.5, kind='barn', leaf=('vboard', (0.6, 0.2, 0.15)), trim=(*wh, 0.12), frame=W, dep=0.05)]), ((L / 2, -D / 2), (-L / 2, -D / 2), [])):
        with m.wall(a, b, y):
            m.panel(L, 0, P, o, 'vboard', red)
            for (u0, v0), (u1, v1) in zip(P, P[1:]):
                m.beam((u0, v0, 0.06), (u1, v1, 0.06), 0.05, 0.24, *wh, up=(0, 1, 0))
    tin = ('iron', (0.95, 0.80, 0.72))
    e = 0.45
    for s in (1, -1):
        z0, z1 = -D / 2 - e, D / 2 + e
        f = lambda x, yy, zz: (s * x, y + yy, s * zz * 1.0)  # noqa: E731
        A, B, C = (L / 2 + 0.3, -0.5), (L / 2 - 1.5, 2.65), (0, 4.38)
        m.slab(f(*A, z1), f(*A, z0), f(*B, z0), f(*B, z1), 0.06, *tin, sides='abd')
        m.slab(f(*B, z1), f(*B, z0), f(*C, z0), f(*C, z1), 0.06, *tin, sides='bd')
    m.beam((0, y + 4.5, -D / 2), (0, y + 4.5, D / 2), 0.35, 0.1, *tin)
    with m.push((0, y + 4.3, 0)):
        m.box(-0.8, 0.8, 0, 1.2, -0.8, 0.8, 'vboard', red, 'd')
        for q in ((-0.95, 1.2, 0.95), ):
            for k in range(4):
                a = k * math.pi / 2
                rot = lambda x, z: (x * math.cos(a) + z * math.sin(a), -x * math.sin(a) + z * math.cos(a))  # noqa: E731
                (x0, z0), (x1, z1) = rot(-0.95, 0.95), rot(0.95, 0.95)
                m.poly([(x0, 1.2, z0), (x1, 1.2, z1), (0, 2.0, 0)], *tin)
    m.beam((0, y + 3.6, D / 2), (0, y + 3.6, D / 2 + 1.3), 0.16, 0.2, 'beam', (0.8, 0.7, 0.6))
    return m


# ---- mud-brick villages ----------------------------------------------------------------------------------------------------------
def mudhouse(v):
    m = M('mud_%s' % 'abcd'[v], v)
    mud = [(1.18, 0.88, 0.62), (1.12, 0.82, 0.58), (1.22, 0.94, 0.70), (1.10, 0.78, 0.54)][v]
    slit = dict(v=1.7, w=0.35, h=0.7, kind='dark', leaf='oldwood', dep=0.35)
    win = dict(v=1.4, w=0.6, h=0.8, frame=(0.5, 0.36, 0.26), cell=2, dep=0.35, lintel=None, bars=True)
    door = dict(v=0.42, w=1.15, h=2.2, kind='door', leaf=('door', [(0.7, 0.75, 0.8), (0.55, 0.75, 0.85), (0.8, 0.7, 0.6), (0.6, 0.8, 0.7)][v]), frame=(0.5, 0.38, 0.28), arch=v in (1, 2))

    def crest(x0, x1, z0, z1, y, n=3):
        """stepped horns on the corners, little teeth between"""
        for x, sx in ((x0, 1), (x1, -1)):
            for z, sz in ((z0, 1), (z1, -1)):
                for i in range(n):
                    s = 0.5 - i * 0.15
                    m.box(*sorted((x, x + sx * s)), y - 0.05 + i * 0.26, y + 0.22 + i * 0.26, *sorted((z, z + sz * s)), 'mud', mul(mud, 1.04), 'd')

    def pattern(x0, x1, y, z):
        """a band of small niches under the roof's edge"""
        with m.near():
            n = int((x1 - x0) / 0.42)
            for i in range(n):
                x = x0 + 0.2 + (x1 - x0 - 0.4) * (i + 0.5) / n
                with m.dark(0.4):
                    m.poly([(x - 0.09, y, z + 0.004), (x + 0.09, y, z + 0.004), (x + 0.09, y + 0.2, z + 0.004), (x, y + 0.32, z + 0.004), (x - 0.09, y + 0.2, z + 0.004)], 'mud', mul(mud, 0.45))
    if v == 0:
        rounded(m, -4.5, 4.5, -4, 4, 0, 3.7, 'mud', mud, ops={'f': [dict(slit, u=1.6), dict(door, u=4.0), dict(win, u=6.6)], 'l': [dict(slit, u=2), dict(slit, u=5)], 'r': [dict(win, u=4)], 'b': [dict(win, u=1.8), dict(slit, u=4.6), dict(win, u=7.2)]})
        rounded(m, -4.3, -0.2, -3.8, 0.6, 3.2, 6.6, 'mud', mul(mud, 1.03), ops={'f': [dict(win, u=1.8)], 'r': [dict(slit, u=2)], 'b': [dict(win, u=2.0)], 'l': [dict(slit, u=2.2)]})
        m.solid['box'].pop()
        crest(-4.3, -0.2, -3.8, 0.6, 6.6)
        pattern(-4.3, -0.2, 5.6, 0.6)
        vigas(m, -4.2, 4.2, 3.05, 4.0, 0.9)
    elif v == 1:            # a tower house
        rounded(m, -3.2, 3.2, -3.2, 3.2, 0, 7.4, 'mud', mud, batter=0.3, ops={'f': [dict(door, u=2.9), dict(win, u=1.4, v=4.4), dict(win, u=4.3, v=4.4), dict(slit, u=2.9, v=5.6)], 'l': [dict(slit, u=2, v=4.5), dict(slit, u=4, v=4.5)], 'r': [dict(slit, u=2, v=4.5), dict(win, u=4, v=4.3)], 'b': [dict(win, u=1.7, v=4.4), dict(win, u=4.4, v=4.4), dict(slit, u=3, v=2.0)]})
        crest(-3.2, 3.2, -3.2, 3.2, 7.4)
        pattern(-3.2, 3.2, 6.4, 3.2)
        rounded(m, 3.0, 8.2, -2.6, 2.4, 0, 3.1, 'mud', mul(mud, 0.97), ops={'f': [dict(win, u=2.6)], 'r': [dict(slit, u=2)], 'b': [dict(win, u=2.6)]})
        vigas(m, 3.4, 8.0, 2.5, 2.4, 0.9)
        vigas(m, -2.9, 2.9, 3.6, 3.2, 1.0)
    elif v == 2:            # a yard with a gate
        rounded(m, -6, -0.8, -5, 2, 0, 3.5, 'mud', mud, ops={'r': [dict(door, u=2.2), dict(win, u=5)], 'f': [dict(win, u=2.6)], 'l': [dict(slit, u=3)], 'b': [dict(win, u=1.5), dict(slit, u=3.6)]})
        rounded(m, -0.8, 6, -5, -1.2, 0, 4.1, 'mud', mul(mud, 0.96), ops={'f': [dict(win, u=1.6), dict(door, u=3.6), dict(win, u=5.4)], 'b': [dict(win, u=1.5), dict(win, u=4.9)], 'r': [dict(slit, u=2)]})
        crest(-0.8, 6, -5, -1.2, 4.1, 2)
        for a, b in (((-6, 5), (-0.6, 5)), ((1.6, 5), (6, 5)), ((6, 5), (6, -1.4)), ((-6, 2), (-6, 5))):
            x0, x1 = sorted((a[0], b[0]))
            z0, z1 = sorted((a[1], b[1]))
            m.box(x0 - 0.18, x1 + 0.18, FOOT, 1.9 + m.r.uniform(-0.05, 0.1), z0 - 0.18, z1 + 0.18, 'mudbrick', mul(mud, 0.95), 'd')
        m.box(-0.75, -0.35, FOOT, 2.9, 4.75, 5.25, 'mud', mud, 'd')
        m.box(1.35, 1.75, FOOT, 2.9, 4.75, 5.25, 'mud', mud, 'd')
        m.box(-0.75, 1.75, 2.5, 3.1, 4.75, 5.25, 'mud', mud, '')
        m.hit(-6, 6, 4.8, 5.2, 2)
    else:
        rounded(m, -3.6, 3.6, -3, 3, 0, 3.2, 'mudbrick', mul(mud, 0.95), ops={'f': [dict(door, u=2.2), dict(win, u=4.9)], 'l': [dict(slit, u=2.5)], 'r': [dict(slit, u=2.5)], 'b': [dict(win, u=3.6)]})
        vigas(m, -3.3, 3.3, 2.6, 3.0, 0.9)
        m.lathe((1.6, 2.75, -0.6), [(1.7, 0), (1.55, 0.7), (1.15, 1.2), (0.6, 1.5), (0, 1.6)], 12, 'mud', mud)
    with m.near():
        for x, z, k in ((3.0, 4.6, 0.9), (3.6, 4.4, 0.7), (2.7, 4.35, 0.55)):
            m.lathe((x, 0, z), [(0.14 * k, 0), (0.36 * k, 0.34 * k), (0.34 * k, 0.62 * k), (0.15 * k, 0.88 * k), (0.2 * k, 0.98 * k), (0.1 * k, 0.98 * k)], 9, 'mud', (1.2, 0.66, 0.44))
    if v != 2:
        m.lamp((-0.4 if v != 1 else 0.9, 2.35, {0: 4.2, 1: 3.4, 3: 3.2}[v]))
    return m


# ---- wooden houses of the north ------------------------------------------------------------------------------------------------------
def nordic(v):
    m = M('nordic_%s' % 'abcd'[v], v)
    r = m.r
    L, D = [(10.5, 7.5), (8.5, 7.0), (12.0, 8.0), (7.5, 6.5)][v]
    col = [(1.12, 0.84, 0.40), (0.66, 0.16, 0.11), (1.25, 1.24, 1.18), (0.42, 0.58, 0.66)][v]
    wh = ('siding', (1.34, 1.33, 1.28))
    win = dict(v=0.9, w=1.05, h=1.35, frame=(1.3, 1.3, 1.25), cell=1, trim=(*wh, 0.13), dep=0.07)
    door = dict(v=0, w=1.1, h=2.1, kind='door', leaf=('boards', [(0.35, 0.45, 0.35), (0.95, 0.9, 0.8), (0.55, 0.22, 0.16), (0.9, 0.85, 0.7)][v]), frame=(1.3, 1.3, 1.25), trim=(*wh, 0.13), pane=True, dep=0.07)
    n = [5, 3, 5, 3][v]
    f0 = front(L, n, n // 2, win, door)
    ops = {(0, 'f'): f0, (0, 'l'): spread(D, 2, None, **win), (0, 'r'): spread(D, 2, None, **win), (0, 'b'): spread(L, 3, r, **win)}
    two = v in (0, 2)
    fl = [(2.75, 'siding', col)] + ([(2.0 if v == 0 else 2.55, 'siding', col)] if two else [])
    if two:
        w2 = dict(win, v=0.5 if v == 0 else 0.8, h=1.1 if v == 0 else 1.3)
        ops.update({(1, 'f'): spread(L, n, **w2), (1, 'l'): spread(D, 2, None, **w2), (1, 'r'): spread(D, 2, None, **w2), (1, 'b'): spread(L, 3, r, **w2)})
    pitch = [0.75, 0.9, 0.7, 0.95][v]
    ty = 0.6
    y = shell(m, L, D, fl, ops, ('fieldstone', (0.95, 0.95, 1.0)), y0=ty, gable=(D / 2 * pitch, 'siding', col, 'x', [dict(win, u=D / 2, v=0.5, w=0.9, h=1.0)]), corner={i: (*wh, 0.16) for i in range(len(fl))})
    top = [('tiles', (1.35, 0.72, 0.55)), ('iron', (0.36, 0.37, 0.39)), ('slate', (0.8, 0.8, 0.84)), ('tiles', (1.2, 0.7, 0.55))][v]
    m.gable(L, D, y, D / 2 * pitch, 0.45, 0.42, *top, th=0.12, under=wh, edge=wh, rafters=0.0, barge=0.22, gutter=(1.0, 1.0, 0.98), ridge=top, snow=0.42)
    m.chimney(L * 0.12, 0, y + D / 2 * pitch - 0.9, y + D / 2 * pitch + 0.85, 0.7, 0.55, 'blocks', (1.15, 0.72, 0.58))
    if v in (0, 2):         # a glazed veranda with a balcony on it
        shut = m.solid['box'][:]
        with m.push((0, 0, D / 2 + 1.1)):
            g = dict(v=0.75, h=1.45, w=0.95, frame=(1.3, 1.3, 1.25), cell=2, dep=0.05)
            y2 = shell(m, 3.6, 2.2, [(2.65, *wh)], {(0, 'f'): [dict(g, u=0.65), dict(door, u=1.8, trim=None), dict(g, u=2.95)], (0, 'l'): [dict(g, u=1.1)], (0, 'r'): [dict(g, u=1.1)]}, ('fieldstone', W), y0=ty)
            m.box(-1.95, 1.95, y2, y2 + 0.14, -1.1, 1.25, *wh, 'd')
            p = [(-1.85, -1.1), (-1.85, 1.15), (1.85, 1.15), (1.85, -1.1)]
            for a, b in zip(p, p[1:]):
                m.card(a, b, y2 + 0.2, 0.75, 'bars', (1.6, 1.6, 1.55))
                m.beam((a[0], y2 + 1.0, a[1]), (b[0], y2 + 1.0, b[1]), 0.09, 0.08, *wh)
            with m.on('snow'):
                m.box(-1.8, 1.8, y2 + 0.14, y2 + 0.5, -1.05, 1.1, 'snow', W, 'd')
            m.steps(-0.8, 0.8, 1.2, ty, 3, 0.3, 'boards', (0.9, 0.85, 0.8))
            m.lamp((0.85, 2.75, 1.3))
        m.solid['box'] = shut + [[0, D / 2 + 1.1, 1.8, 1.1, 0, 3.5]]
    else:
        porch(m, -1.6, 1.6, D / 2, 1.6, ty - 0.02, 2.2, top, (0.9, 0.85, 0.8), 2, rail='bars', lay=wh)
        m.lamp((0.85, 2.7, D / 2 + 0.2))
    m.pile((-L / 2, D / 2 - 1.0), (-L / 2, -D / 2 + 1.2), 1.4)
    return m


def fishhut(v):
    """boathouses and net sheds, half over the water or the shingle on posts"""
    m = M('fish_%s' % 'abc'[v], v)
    L, D = [(5.5, 8.0), (7.0, 6.0), (4.0, 5.0)][v]
    col = [(0.64, 0.15, 0.10), (0.95, 0.90, 0.80), (0.75, 0.62, 0.50)][v]
    wh = ('siding', (1.3, 1.3, 1.25))
    big = dict(u=L / 2, v=0, w=[2.8, 1.3, 1.2][v], h=[2.7, 2.1, 1.9][v], kind='barn' if v != 1 else 'door', leaf=('vboard', mul(col, 0.8)), frame=wh[1], trim=(*wh, 0.12), dep=0.06)
    win = dict(v=1.0, w=0.8, h=0.8, frame=wh[1], cell=1, trim=(*wh, 0.1), dep=0.06)
    ops = {(0, 'f'): [big] + ([dict(win, u=1.2), dict(win, u=L - 1.2)] if v == 1 else []), (0, 'l'): spread(D, 2, None, **win), (0, 'r'): spread(D, 1, None, **win)}
    pitch = 0.75
    y0 = [0.35, 0.5, 0.35][v]
    y = shell(m, L, D, [(2.9 if v < 2 else 2.2, 'vboard', col)], ops, None, y0=y0, gable=(L / 2 * pitch, 'vboard', col, 'z', [dict(win, u=L / 2, v=0.4, w=0.6, h=0.6)] if v != 0 else [dict(u=L / 2, v=0.3, w=0.9, h=1.0, kind='barn', leaf=('vboard', mul(col, 0.7)), frame=wh[1], trim=(*wh, 0.08))]), corner={0: (*wh, 0.13)})
    m.box(-L / 2 - 0.05, L / 2 + 0.05, y0 - 0.22, y0, -D / 2 - 0.05, D / 2 + 1.5, 'boards', (0.72, 0.68, 0.62), '')
    for x in (-L / 2 + 0.15, 0, L / 2 - 0.15):
        for z in (-D / 2 + 0.2, 0, D / 2 - 0.2, D / 2 + 1.35):
            m.log((x, FOOT, z), (x, y0 - 0.2, z), 0.13, (0.8, 0.75, 0.7), 6, 'beam', ends=False)
    top = [('iron', (0.5, 0.5, 0.52)), ('slate', (0.75, 0.75, 0.78)), ('vboard', (0.7, 0.66, 0.62))][v]
    roof_z(m, L, D, y, L / 2 * pitch, 0.35, 0.45, *top, th=0.1, under=('boards', (0.8, 0.75, 0.7)), edge=wh, barge=0.18, ridge=top, snow=0.40)
    with m.near():          # nets, floats, oars
        for i in range(4):
            m.lathe((-L / 2 - 0.12, 1.5 + 0.28 * (i % 2), D * 0.1 + i * 0.35), [(0, -0.14), (0.14, 0), (0, 0.14)], 7, 'paint', [(1.0, 0.45, 0.1), (0.95, 0.9, 0.8), (0.9, 0.2, 0.12), (0.2, 0.45, 0.7)][i])
        m.card((-L / 2 - 0.06, -D * 0.3), (-L / 2 - 0.06, D * 0.05), 0.7, 1.7, 'netting', (0.5, 0.62, 0.55))
        m.beam((L / 2 + 0.08, 0.4, D / 2 - 0.5), (L / 2 + 0.08, 3.0, D / 2 - 0.9), 0.05, 0.05, 'beam', W)
        m.box(L / 2 + 0.05, L / 2 + 0.09, 2.4, 3.1, D / 2 - 1.0, D / 2 - 0.8, 'boards', W, '')
        for i in range(3):
            with m.push((L / 2 - 0.5 + (i % 2) * 0.1, y0 + i * 0.32, D / 2 + 0.9)):
                m.box(-0.45, 0.45, 0, 0.30, -0.28, 0.28, 'vboard', [(0.9, 0.8, 0.6), (0.4, 0.5, 0.6), (0.9, 0.85, 0.75)][i], '')
    m.lamp((L / 2 - 0.35, y0 + 2.2, D / 2 + 0.2))
    if v == 1:
        m.sign2(0, y0 + 2.45, D / 2 + 0.05, 2.4, 0.6, 'fish')
        m.lathe((L * 0.25, y, -D * 0.2), [(0.1, 0), (0.1, 2.4), (0.18, 2.45), (0, 2.65)], 7, 'rust', W)
        m.smoke(L * 0.25, y + 2.6, -D * 0.2)
    return m


# ---- the highlands ---------------------------------------------------------------------------------------------------------------------
def cottage(v):
    m = M('cottage_%s' % 'abcd'[v], v)
    r = m.r
    L, D = [(11.0, 6.0), (9.0, 6.0), (12.5, 6.5), (13.0, 5.5)][v]
    st = [('plaster', (1.14, 1.13, 1.10)), ('rubble', (0.98, 0.95, 0.92)), ('fieldstone', (0.9, 0.86, 0.82)), ('rubble', (0.88, 0.86, 0.84))][v]
    wood = [(0.20, 0.30, 0.42), (0.62, 0.18, 0.13), (0.24, 0.38, 0.28), (0.5, 0.46, 0.4)][v]
    q = ('ashlar', (1.35, 1.32, 1.25))
    win = dict(v=0.85, w=0.9, h=1.15, frame=WHITE, cell=1, lintel=q if v else None, sill=q, dep=0.34)
    door = dict(u=L * 0.3, v=0, w=1.05, h=2.05, kind='door' if v != 3 else 'barn', leaf=('boards', wood), frame=wood, lintel=q if v else None, dep=0.34)
    n = [5, 3, 5, 4][v]
    ops = {(0, 'f'): front(L, n, [2, 1, 2, 1][v], win, door), (0, 'b'): spread(L, 3, r, **win), (0, 'l'): spread(D, 1, r, **win)}
    if v == 3:              # the byre
        ops[(0, 'f')] = [door, dict(u=L * 0.62, v=0, w=2.6, h=2.4, kind='barn', leaf=('oldwood', (0.8, 0.9, 0.8)), dep=0.34, lintel=q), dict(u=L * 0.86, v=1.1, w=0.5, h=0.7, kind='dark')]
    pitch = 0.85
    y = shell(m, L, D, [(2.5, *st)], ops, ('rubble', (0.8, 0.8, 0.8)), y0=0.2, gable=(D / 2 * pitch, *st, 'x', [dict(win, u=D / 2, v=0.3, w=0.6, h=0.75)] if v != 3 else []))
    top = [('slate', (0.80, 0.82, 0.88)), ('slate', (0.88, 0.86, 0.86)), ('thatch', (0.92, 0.86, 0.74)), ('rustiron', (0.8, 0.72, 0.68))][v]
    m.gable(L, D, y, D / 2 * pitch, 0.18 if v != 2 else 0.45, 0.06 if v != 2 else 0.2, *top, th=0.12 if v != 2 else 0.32, edge=(top[0], mul(top[1], 0.8)), gutter=(0.18, 0.19, 0.2) if v in (0, 1) else False, ridge=(top[0], mul(top[1], 0.8)), snow=0.25)
    if v != 3:
        for sx in (-1, 1):  # the gables carry the chimneys
            m.chimney(sx * (L / 2 - 0.42), 0, y + D / 2 * pitch - 0.9, y + D / 2 * pitch + 0.95, 0.75, 0.9, *st, cap='', pots=2)
            if sx < 0:
                m.info['smoke'].pop()
    if v in (0, 1):         # dormers under little roofs
        for u in ((-L * 0.25, L * 0.25) if v == 0 else (L * 0.1,)):
            with m.push((u, y + 0.35, D / 2 - 0.55)):
                shell(m, 1.35, 1.2, [(1.0, 'plaster', WHITE)], {(0, 'f'): [dict(u=0.675, v=0.12, w=0.9, h=0.85, frame=WHITE, cell=1, dep=0.06)]}, None, y0=0)
                m.solid['box'].pop()
                with m.wall((-0.675, 0.6), (0.675, 0.6), 1.0):
                    m.poly([(0, 0, 0), (1.35, 0, 0), (0.675, 0.62, 0)], 'plaster', WHITE)
                with m.yaw((0, 0, -0.7), 90):
                    m.gable(2.7, 1.35, 1.0, 0.62, 0.1, 0.1, *top, th=0.06, edge=wh_edge, snow=0.18)
    if v == 1:              # a porch of stone
        with m.push((door['u'] - L / 2, 0, D / 2 + 0.75)):
            y2 = shell(m, 2.0, 1.5, [(2.1, *st)], {(0, 'f'): [dict(door, u=1.0, lintel=q)]}, ('rubble', W), y0=0.2, gable=(0.8, *st, 'z', []))
            roof_z(m, 2.0, 1.5, y2, 0.8, 0.12, 0.05, *top, th=0.08, edge=(top[0], mul(top[1], 0.8)), snow=0.2)
    if v == 2:
        with m.near():      # the thatch is held by ropes with stones
            for i in range(12):
                x = -L / 2 + 0.4 + (L - 0.8) * i / 11
                for s in (1, -1):
                    k = pitch
                    a = (x, y + D / 2 * pitch + 0.06, 0)
                    b = (x, y - k * 0.45 + 0.05, s * (D / 2 + 0.47))
                    m.tube(a, b, 0.018, 'thatch', (0.7, 0.6, 0.45), 3)
                    m.tube(b, (b[0], b[1] - 0.5, b[2]), 0.018, 'thatch', (0.7, 0.6, 0.45), 3)
                    m.stone((b[0], b[1] - 0.6, b[2]), 0.13, 'rock')
    m.lamp((door['u'] - L / 2 + (0.9 if v != 1 else 1.2), 2.2, D / 2 + 0.2))
    with m.near():
        m.box(-L / 2 + 0.8, -L / 2 + 2.4, 0.02, 0.42, D / 2 + 0.1, D / 2 + 0.5, *q, 'd')
    if v != 1:
        m.pile((L / 2 - 2.4, D / 2 + 0.02), (L / 2 - 0.5, D / 2 + 0.02), 1.1)
    return m


wh_edge = ('siding', (1.3, 1.3, 1.25))


# ---- the jungle ------------------------------------------------------------------------------------------------------------------------
def stilt(v):
    """houses on posts above the mud: woven walls, steep palm roofs, a veranda and a ladder"""
    m = M('stilt_%s' % 'abcd'[v], v)
    r = m.r
    L, D, up = [(7.5, 5.5, 1.9), (9.5, 6.0, 1.6), (5.0, 4.5, 2.2), (4.0, 3.6, 1.5)][v]
    wall = [('canvas', (1.15, 0.88, 0.56)), ('vboard', (0.88, 0.70, 0.52)), ('canvas', (0.98, 0.80, 0.56)), ('vboard', (0.8, 0.66, 0.5))][v]
    wood = [(0.80, 0.64, 0.48), (0.70, 0.55, 0.42), (0.85, 0.70, 0.5), (0.75, 0.62, 0.48)][v]
    ver = 1.7 if v < 3 else 0.0
    X, Z = L / 2, D / 2
    for i in range(4 if L > 6 else 3):
        x = -X + 0.2 + (L - 0.4) * i / (3 if L > 6 else 2)
        for z in (-Z + 0.2, 0, Z - 0.1, Z + ver - 0.12)[:4 if ver else 3]:
            m.log((x, FOOT * 0.7, z), (x, up, z), 0.12, wood, 7, 'beam', 0.10, ends=False)
            with m.near():
                m.stone((x, 0.02, z), 0.24, 'rock', (0.9, 0.85, 0.8), 0.5)
    m.box(-X - 0.1, X + 0.1, up, up + 0.12, -Z - 0.1, Z + ver + 0.05, 'boards', mul(wood, 1.05), '')
    with m.near():
        for z in (-Z + 0.2, 0, Z - 0.1):
            m.beam((-X - 0.25, up - 0.09, z), (X + 0.25, up - 0.09, z), 0.12, 0.16, 'beam', wood)
    keep = m.solid['box']
    win = dict(v=0.8, w=1.0, h=0.95, kind='dark', leaf='boards', dep=0.12, trim=('beam', wood, 0.08), shutters=('vboard', mul(wood, 1.1), 1))
    door = dict(u=L * 0.35, v=0, w=1.0, h=1.95, kind='door' if v == 1 else 'dark', leaf=('vboard', wood) if v == 1 else 'boards', frame=wood, trim=('beam', wood, 0.08), dep=0.12)
    ops = {(0, 'f'): [door, dict(win, u=L * 0.72)], (0, 'l'): [dict(win, u=D / 2)], (0, 'r'): [dict(win, u=D / 2)], (0, 'b'): [dict(win, u=L * 0.5)]}
    if v == 3:
        ops = {(0, 'f'): [dict(door, u=L / 2)]}
    span = D + ver
    pitch = [1.0, 0.8, 1.15, 1.2][v]
    y = shell(m, L, D, [(2.2, *wall)], ops, None, y0=up + 0.12)
    m.solid['box'] = keep
    m.hit(-X, X, -Z, Z + ver, 6)
    # posts at the corners, a rail round the weaving
    for x in (-X, X):
        for z in (-Z, Z):
            m.log((x, up, z), (x, y + 0.1, z), 0.085, wood, 6, 'beam', ends=False)
    if v in (0, 2):
        for (a, b) in (((-X, Z + 0.02), (X, Z + 0.02)), ((X + 0.02, Z), (X + 0.02, -Z)), ((X, -Z - 0.02), (-X, -Z - 0.02)), ((-X - 0.02, -Z), (-X - 0.02, Z))):
            with m.near():
                for h in (0.1, 2.1):
                    m.beam((a[0], up + 0.12 + h, a[1]), (b[0], up + 0.12 + h, b[1]), 0.05, 0.09, 'beam', wood)
    # the roof: over the veranda too
    with m.push((0, 0, ver / 2)):
        rise = span / 2 * pitch
        e = 0.75
        palm = ('palm', [(1.0, 0.95, 0.85), (0.85, 0.82, 0.76), (1.05, 0.92, 0.75), (0.95, 0.9, 0.8)][v]) if v != 1 else ('rustiron', (0.85, 0.75, 0.7))
        m.gable(L, span, y, rise, e, 0.7, *palm, th=0.2 if v != 1 else 0.05, under=('palm', (0.6, 0.55, 0.48)), edge=(palm[0], mul(palm[1], 0.8)), rafters=0.7, snow=0, ridge=(palm[0], mul(palm[1], 0.75)))
        for sx in (-1, 1):
            q = [(sx * X, y, span / 2), (sx * X, y, -span / 2), (sx * X, y + rise, 0)]
            m.both(q, *wall)
        if v != 1:
            k = pitch
            for s in (1, -1):       # ragged fronds along the eaves
                ye, ze = y - k * e - 0.02, s * (span / 2 + e)
                a, b = (-(X + 0.7) * s, ze), ((X + 0.7) * s, ze)
                m.card(a, b, ye - 0.42, 0.5, 'fronds', (1.1, 1.05, 0.95))
                for sx in (-1, 1):
                    P0, P1 = (sx * (X + 0.71), ye, ze), (sx * (X + 0.71), y + rise, 0)
                    m.poly([(P0[0], P0[1] - 0.4, P0[2]), (P1[0], P1[1] - 0.4, 0), P1, P0], 'stone' if False else 'palm', (1.1, 1.05, 0.95), [(0, 6 / 8 - 0.004), (0.4, 6 / 8 - 0.004), (0.4, 5 / 8 + 0.004), (0, 5 / 8 + 0.004)], mat='cut')
    if ver:
        gap0, gap1 = -X * 0.55, -X * 0.55 + 1.1
        z = Z + ver - 0.08
        for a, b in (((-X, Z), (-X, z)), ((-X, z), (gap0, z)), ((gap1, z), (X, z)), ((X, z), (X, Z))):
            if math.hypot(a[0] - b[0], a[1] - b[1]) > 0.3:
                m.card(a, b, up + 0.2, 0.68, 'bars', mul(wood, 1.4))
                m.beam((a[0], up + 0.95, a[1]), (b[0], up + 0.95, b[1]), 0.07, 0.07, 'beam', wood)
        for x in (-X, 0, X):
            m.log((x, up, z), (x, y - pitch * (span / 2 - (z - ver / 2)) + (span / 2 - (z - ver / 2)) * pitch, z), 0.075, wood, 6, 'beam', ends=False)
    else:
        gap0, gap1, z = -0.5, 0.5, Z
    n = int(up / 0.27)      # the ladder
    with m.near():
        for i in range(n):
            t = (i + 0.5) / n
            m.beam((gap0 + 0.1, up * (1 - t), z + 0.15 + 0.9 * t), (gap1 - 0.1, up * (1 - t), z + 0.15 + 0.9 * t), 0.18, 0.05, 'beam', wood)
    for x in (gap0 + 0.08, gap1 - 0.08):
        m.beam((x, up, z + 0.12), (x, -0.4, z + 1.2), 0.07, 0.12, 'beam', wood)
    with m.near():          # what is kept under the house and on the veranda
        for i in range(3):
            x = -X * 0.3 + i * 0.65
            m.lathe((x, 0, -Z * 0.3), [(0.22, 0), (0.3, 0.3), (0.26, 0.55), (0.18, 0.62), (0.22, 0.68), (0.14, 0.68)], 8, 'mud', (0.8, 0.5, 0.36))
        m.pile((X * 0.2, -Z + 0.5), (X * 0.85, -Z + 0.5), 0.9)
        if ver:
            m.lathe((X * 0.6, up + 0.12, Z + 0.5), [(0.28, 0), (0.32, 0.25), (0.26, 0.28), (0, 0.28)], 8, 'canvas', (0.9, 0.7, 0.42))
    m.lamp((gap1 + 0.25, up + 1.95, z - 0.05), 0.08)
    if v < 2:
        m.smoke(X * 0.3, y + rise * 0.7, -0.5)
    return m


def igloo(v=0):
    """a glass dome of the aurora lodge: a warm bed in the middle of the snow"""
    m = M('igloo', v)
    R = 2.4
    m.lathe((0, 0, 0), [(R + 0.12, FOOT * 0.4), (R + 0.12, 0.35), (R + 0.02, 0.38), (R - 0.1, 0.38)], 20, 'boards', (0.55, 0.42, 0.32), True)
    rows, n = 4, 16
    P = [[((R * math.cos(math.pi / 2 * i / rows * 0.94)) * math.cos(-2 * math.pi * j / n), 0.38 + R * 1.02 * math.sin(math.pi / 2 * i / rows * 0.94), R * math.cos(math.pi / 2 * i / rows * 0.94) * math.sin(-2 * math.pi * j / n)) for j in range(n)] for i in range(rows + 1)]
    for i in range(rows):
        for j in range(n):
            k = (j + 1) % n
            m.poly([P[i][j], P[i][k], P[i + 1][k], P[i + 1][j]], 'paint', (0.75, 0.9, 1.0), mat='glass')
            with m.near() if i < rows - 1 else m.on('base'):
                m.tube(P[i][j], P[i + 1][j], 0.022, 'paint', (0.85, 0.87, 0.9), 4)
                m.tube(P[i + 1][j], P[i + 1][k], 0.022, 'paint', (0.85, 0.87, 0.9), 4)
    m.lathe((0, P[-1][0][1] - 0.03, 0), [(0.34, 0), (0.30, 0.10), (0, 0.16)], 10, 'paint', (0.8, 0.82, 0.85))
    m.flat([(R * 0.98 * math.cos(-2 * math.pi * j / 16), R * 0.98 * math.sin(-2 * math.pi * j / 16)) for j in range(16)], 0.36, 'boards', (1.1, 0.8, 0.55))
    # inside: a bed, a lamp, a rug, a back wall of boards
    m.box(-0.95, 0.95, 0.36, 0.82, -1.3, 0.8, 'canvas', (1.1, 1.0, 0.9), 'd')
    m.box(-0.98, 0.98, 0.82, 0.92, -0.6, 0.82, 'canvas', (0.65, 0.12, 0.10), 'd')
    for x in (-0.48, 0.48):
        m.box(x - 0.36, x + 0.36, 0.82, 1.0, -1.2, -0.75, 'canvas', (1.2, 1.2, 1.2), 'd')
    m.box(-1.15, 1.15, 0.36, 1.35, -1.5, -1.38, 'boards', (0.8, 0.55, 0.36), 'd')
    m.lamp((1.35, 1.25, -0.9), 0.13, (1.3, 0.9, 0.5))
    m.box(1.2, 1.5, 0.36, 0.95, -1.05, -0.75, 'boards', (0.7, 0.5, 0.35), 'd')
    # the porch
    with m.push((0, 0, R + 0.55)):
        shut = m.solid['box'][:]
        shell(m, 1.5, 1.5, [(2.05, 'boards', (0.62, 0.45, 0.33))], {(0, 'f'): [dict(u=0.75, v=0, w=0.9, h=1.9, kind='door', leaf=('boards', (0.85, 0.6, 0.4)), frame=(0.6, 0.45, 0.33), pane=True, dep=0.08)]}, None, y0=0.05)
        m.solid['box'] = shut
        m.box(-0.9, 0.9, 2.1, 2.2, -0.9, 0.95, 'boards', (0.6, 0.44, 0.33), '')
        with m.on('snow'):
            m.box(-0.88, 0.88, 2.2, 2.55, -0.88, 0.92, 'snow', W, 'd')
        m.lamp((0.62, 1.75, 0.84), 0.07)
    m.hit_round(0, 0, R + 0.1, 3.2)
    m.hit(-0.75, 0.75, R, R + 1.4, 2.6)
    with m.on('snow'):
        m.lathe((0, 0, 0), [(R + 1.5, -0.35), (R + 0.7, 0.10), (R + 0.12, 0.34)], 16, 'snow')
    return m


ALL = {}
for f, n in ((chalet, 4), (alpbarn, 2), (stonehouse, 4), (timbered, 4), (cabin, 4), (adobe, 3), (tinhouse, 3), (mudhouse, 4), (nordic, 4), (fishhut, 3), (cottage, 4), (stilt, 4)):
    for i in range(n):
        ALL['%s:%d' % (f.__name__, i)] = (f, i)
for f in (timberbarn, ranchbarn, igloo):
    ALL[f.__name__] = (f, 0)


if __name__ == '__main__':
    want = sys.argv[1:]
    for k, (f, i) in ALL.items():
        if not want or any(k.startswith(w) for w in want):
            f(i).save()

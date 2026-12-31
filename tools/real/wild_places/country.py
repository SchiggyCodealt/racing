"""country.py (v8.3): what people have built in the country of the walled tracks: farms, a church, a windmill, the club circuit's house and
tents (farmland), southern village houses, a castle, a winery (vineyards), the machines of a quarry, campers and lorries (speedway).
   /opt/bpyenv/bin/python tools/real/wild_places/country.py [name ...]        (then pack.gd)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, mix  # noqa: E402,F401
from houses import FOOT, WHITE, front, porch, roof_z, shell, spread  # noqa: E402
from marks import circle, cone, lattice, table, wheel  # noqa: E402
from vehicles import BODY, CHROME, DK, GREY, bumper, cabin, glass, hull, lamps, wheels  # noqa: E402

mul = K.mul
WHITEWASH, STONE, WARM = (1.16, 1.15, 1.10), (1.02, 0.98, 0.92), (1.22, 1.08, 0.88)
TERRA = (1.62, 0.90, 0.62)
ASH = ('ashlar', (1.35, 1.3, 1.2))
STEEL = (0.62, 0.64, 0.66)


def crenels(m, a, b, y, lay, tint, h=1.1, w=1.15, gap=0.85, t=0.55):
    """battlements on a wall from a to b (x, z), its outside to the right of a -> b as everywhere in the kit"""
    with m.wall(a, b, y):
        n = max(2, int(round((m.L + gap) / (w + gap))))
        s = (m.L + gap) / n
        for i in range(n):
            m.box(i * s, i * s + s - gap, 0, h, -t, 0.0, lay, tint, 'd')


def block(m, x0, x1, z0, z1, y0, y1, lay, tint, top=None, crown=False, t=0.6):
    """a plain tower or wall with a top, crowned with battlements when asked"""
    P = [(x0, z1), (x1, z1), (x1, z0), (x0, z0)]
    m.prism(P, y0, y1, lay, tint)
    m.flat(P, y1, *(top or (lay, mul(tint, 0.8))))
    if crown:
        for i in range(4):
            crenels(m, P[i], P[(i + 1) % 4], y1, lay, tint, t=t)


def barrel(m, x, y, z, r, L, axis='z', tint=(1.05, 0.72, 0.45)):
    d, up = {'z': ((1, 0, 0), (0, 0, 1)), 'x': ((0, 0, 1), (1, 0, 0)), 'y': ((1, 0, 0), (0, 1, 0))}[axis]
    with m.push((x, y, z), d, up):
        m.lathe((0, -L / 2, 0), [(r * .80, 0), (r * .95, L * .22), (r, L * .5), (r * .95, L * .78), (r * .80, L)], 10, 'boards', tint)
        for h, dn in ((L / 2 - .03, False), (-L / 2 + .03, True)):
            m.flat(circle(r * .80, 10), h, 'boards', mul(tint, 1.05), dn)
        with m.near():
            for h in (-.46, -.27, .27, .46):
                q = r * (1 - .2 * (abs(h) * 2) ** 2) * 1.012
                m.lathe((0, h * L - .03, 0), [(q, 0), (q, .06)], 10, 'paint', (0.22, 0.21, 0.2))


# ---- farmland ----------------------------------------------------------------------------------------------------------------
def farmhouse(v):
    """a two-storey farmhouse with a lower wing: grey stone under slates, or whitewashed under tiles"""
    m = M('farmhouse_%s' % 'ab'[v], v)
    L, D = 12.0, 7.5
    st = [('rubble', (1.06, 1.0, 0.92)), ('plaster', WHITEWASH)][v]
    top = [('slate', (0.86, 0.86, 0.90)), ('tiles', (1.35, 0.86, 0.66))][v]
    wood = [(0.24, 0.36, 0.30), (0.20, 0.22, 0.24)][v]
    win = dict(v=0.9, w=1.0, h=1.45, frame=WHITE, cell=1, lintel=ASH, sill=ASH, dep=0.24)
    up = dict(win, v=0.75, h=1.25)
    door = dict(v=0, w=1.1, h=2.15, kind='door', leaf=('boards', mul(wood, 1.5)), frame=WHITE, lintel=ASH, dep=0.24, pane=True)
    ops = {(0, 'f'): front(L, 5, 2, win, door), (1, 'f'): spread(L, 5, None, **up), (0, 'b'): spread(L, 4, None, **win), (1, 'b'): spread(L, 4, None, **up),
           (1, 'l'): spread(D, 2, None, **up), (1, 'r'): spread(D, 2, None, **up), (0, 'l'): spread(D, 2, None, **win)}
    y = shell(m, L, D, [(2.75, *st), (2.45, *st)], ops, ('rubble', W), y0=0.3, gable=(D * .43, *st, 'x', []), corner={0: (*ASH, .35), 1: (*ASH, .35)} if v == 0 else None)
    m.gable(L, D, y, D * .43, .3, .12, *top, th=.13, edge=(top[0], mul(top[1], .8)), gutter=(.15, .16, .17), ridge=(top[0], mul(top[1], .8)))
    for s in (-1, 1):
        m.chimney(s * (L / 2 - .5), 0, y + D * .43 - 1.0, y + D * .43 + 1.1, .75, 1.0, *(st if v == 0 else ('blocks', (1.3, .8, .62))), cap='', pots=3)
    m.info['smoke'].pop()
    with m.push((L / 2 + 3.2, 0, -.6)):                     # the wing
        L2, D2 = 6.4, 6.0
        w2 = dict(win, h=1.15)
        y2 = shell(m, L2, D2, [(2.6, *st)], {(0, 'f'): [dict(w2, u=1.6), dict(door, u=4.4, pane=False)], (0, 'b'): spread(L2, 2, None, **w2)}, ('rubble', W), y0=.25, gable=(D2 * .43, *st, 'x', []))
        m.gable(L2, D2, y2, D2 * .43, .25, .1, *top, th=.12, edge=(top[0], mul(top[1], .8)), ridge=(top[0], mul(top[1], .8)))
    porch(m, -1.1, 1.1, D / 2, 1.2, .3, 2.35, top, (.9, .88, .84), 2, 'ashlar', lay=('beam', (1.2, 1.18, 1.12)))
    with m.near():
        for i in range(9):                                   # climbing roses and a bed below the windows
            x = -L / 2 + .7 + i * 1.33
            if abs(x) < 1.4:
                continue
            m.lathe((x, 0, D / 2 + .45), [(.32, 0), (.42, .3), (.25, .62), (0, .75)], 6, 'thatch', mul((.32, .52, .2), m.r.uniform(.8, 1.3)), a0=i)
            m.lathe((x + .3, .45, D / 2 + .5), [(.12, 0), (.16, .12), (0, .26)], 5, 'thatch', [(1.5, .3, .35), (1.6, 1.4, 1.5), (1.5, 1.1, .3)][i % 3], a0=i)
    m.lamp((1.35, 2.5, D / 2 + .2))
    return m


def barnbig():
    """a long barn: brick-red weather-boards on a stone foot, two pairs of doors, an iron roof with lights"""
    m = M('barnbig')
    L, D = 24.0, 11.0
    bd = ('siding', (.88, .28, .20))
    wh = ('siding', (1.3, 1.28, 1.2))
    big = dict(v=0, w=4.0, h=4.0, kind='barn', leaf=('vboard', (1.3, .42, .30)), dep=.12, trim=(*wh, .18))
    sm = dict(v=1.4, w=1.0, h=1.0, frame=WHITE, cell=1, dep=.08, trim=(*wh, .12))
    ops = {(0, 'f'): [dict(sm, u=2.4), dict(big, u=7), dict(sm, u=12), dict(big, u=17), dict(sm, u=21.6)], (0, 'r'): [dict(big, u=D / 2, w=4.4)], (0, 'b'): spread(L, 6, None, **sm)}
    y = shell(m, L, D, [(4.7, *bd)], ops, ('blocks', (1.0, .95, .9)), y0=.7, gable=(4.3, *bd, 'x', [dict(u=D / 2, v=1.0, w=1.5, h=1.7, kind='barn', leaf=('vboard', (1.2, 1.18, 1.1)), dep=.06, trim=(*wh, .14))]),
              corner={0: (*wh, .22)})
    m.gable(L, D, y, 4.3, .5, .45, 'iron', (.80, .82, .84), th=.1, edge=wh, barge=.26, ridge=('iron', (.7, .7, .72)), gutter=(.7, .7, .7))
    for x in (-6, 0, 6):                                    # ridge ventilators
        m.box(x - .6, x + .6, y + 4.1, y + 5.0, -.6, .6, *wh, 'd')
        m.lathe((x, y + 5.0, 0), [(1.0, 0), (0, .8)], 4, 'iron', (.7, .72, .74), False, math.pi / 4)
    return m


def dutchbarn():
    """an open hay barn: steel posts, a curved iron roof, bales to the eaves"""
    m = M('dutchbarn')
    L, D, H = 18.0, 8.0, 5.2
    red = ('paint', (.50, .16, .12))
    for i in range(5):
        x = -L / 2 + L * i / 4
        for z in (-D / 2, D / 2):
            m.box(x - .1, x + .1, FOOT * .3, H, z - .1, z + .1, *red, 'd')
        m.tube((x, H, -D / 2), (x, H, D / 2), .07, *red, 4)
    n = 8
    A = [(D / 2 * 1.06 * math.cos(math.pi * i / n), H + 2.3 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for (a, b), (c, d) in zip(A, A[1:]):
        m.both([(-L / 2 - .4, b, a), (L / 2 + .4, b, a), (L / 2 + .4, d, c), (-L / 2 - .4, d, c)], 'rustiron', (1.0, .95, .92))
    for sx in (-1, 1):
        q = [(sx * L / 2, b, a) for a, b in A]
        m.both(q, 'rustiron', (.9, .86, .84))
    straw = (1.45, 1.22, .72)
    r = m.r
    for i in range(4):                                       # big square bales
        x0 = -L / 2 + .3 + i * L / 4
        for k in range(3 if i < 3 else 1):
            for j in range(2):
                z0 = -D / 2 + .5 + j * 2.4
                for h in range(4 - k if i < 3 else 2):
                    if k == 2 and h > 1:
                        continue
                    m.box(x0 + r.uniform(0, .1), x0 + 4.1, h * 1.25, h * 1.25 + 1.2, z0 + r.uniform(-.06, .06) + k * .02, z0 + 2.3, 'thatch', mul(straw, r.uniform(.85, 1.08)), 'd') if k == 0 or j == 0 and h < 2 else None
    m.hit(-L / 2, L / 2, -D / 2, D / 2, 6)
    return m


def silos():
    """two steel silos and a feed bin"""
    m = M('silos')
    for x, z, R, H in ((-2.6, 0, 2.3, 9.5), (2.6, -.4, 2.3, 11.5)):
        m.cyl((x, FOOT, z), R + .2, -FOOT + .3, 16, 'concrete', W)
        m.lathe((x, .3, z), [(R, 0), (R, H)], 20, 'iron', (.86, .88, .90))
        m.lathe((x, .3 + H, z), [(R + .12, 0), (R * .45, 1.15), (.3, 1.5), (0, 1.5)], 20, 'iron', (.72, .74, .76), False)
        with m.near():
            for k in range(5):
                m.lathe((x, 1.6 + k * (H - 1.5) / 4, z), [(R + .03, 0), (R + .03, .09)], 20, 'paint', (.55, .57, .58))
        m.tube((x + R + .15, .3, z + .5), (x + R + .15, H + .8, z + .5), .03, 'paint', STEEL, 4)
        m.tube((x + R + .15, .3, z + .1), (x + R + .15, H + .8, z + .1), .03, 'paint', STEEL, 4)
    m.tube((-2.6, 11.2, 0), (2.6, 13.2, -.4), .13, 'paint', STEEL, 6)
    m.tube((-4.9, .4, 2.6), (-2.6, 11.2, .1), .15, 'paint', STEEL, 6)
    for a in (0, 1, 2, 3):
        m.tube((5.9 + (a % 2) * 1.6, 0, 1.2 + (a // 2) * 1.6), (5.9 + (a % 2) * 1.6, 2.6, 1.2 + (a // 2) * 1.6), .06, 'paint', STEEL, 5)
    m.lathe((6.7, 1.2, 2.0), [(.15, 0), (1.15, 1.4), (1.15, 4.0), (.2, 4.7), (0, 4.7)], 14, 'paint', (1.05, 1.06, 1.0))
    m.hit(-5, 5, -2.5, 2.5, 11)
    return m


def church():
    """a country church: nave, porch, a square tower with battlements and a slender spire"""
    m = M('church')
    st = ('rubble', (1.12, 1.06, .96))
    lead = ('slate', (.78, .80, .86))
    L, D = 8.6, 17.0
    win = dict(v=1.7, w=1.1, h=2.7, arch=True, frame=(.7, .72, .7), cell=2, dep=.4, trim=(*ASH, .16))
    y = shell(m, L, D, [(5.0, *st)], {(0, 'l'): spread(D, 4, None, 1.0, **win), (0, 'r'): spread(D, 4, None, 1.0, **win), (0, 'b'): [dict(win, u=L / 2, w=2.4, h=3.6, v=1.2)]}, ('rubble', W), y0=.4, gable=(4.0, *st, 'z', []))
    roof_z(m, L, D, y, 4.0, .25, .12, *lead, th=.13, edge=(lead[0], mul(lead[1], .8)), ridge=(lead[0], mul(lead[1], .7)))
    for z in (-D / 2 + .3, -D / 6, D / 6, D / 2 - .3):       # buttresses
        for s in (-1, 1):
            x0, x1 = sorted((s * L / 2, s * (L / 2 + .75)))
            m.box(x0, x1, FOOT, 3.6, z - .35, z + .35, *st, 'd')
    T, H = 2.75, 16.5                                        # the tower
    with m.push((0, 0, D / 2 + T - .2)):
        P = [(-T, T), (T, T), (T, -T), (-T, -T)]
        bell = dict(v=11.6, w=1.35, h=2.8, arch=True, kind='dark', dep=.45, trim=(*ASH, .16), leaf='vboard')
        clock = dict(v=8.4, w=.45, h=1.0, arch=True, kind='dark', dep=.3)
        for i in range(4):
            with m.wall(P[i], P[(i + 1) % 4], 0):
                o = [dict(bell, u=T), dict(clock, u=T)] + ([dict(u=T, v=.3, w=1.5, h=2.8, kind='door', arch=True, leaf=('door', (.7, .7, .7)), dep=.5, trim=(*ASH, .25))] if i == 0 else [])
                m.panel(2 * T, FOOT, H, o, *st)
        for yy in (4.6, 10.6, H - .4):
            m.sweep(P, yy, [(0, 0), (.14, .08), (.14, .2), (0, .3)], *ASH)
        m.flat(P, H, 'slate', W)
        for i in range(4):
            crenels(m, P[i], P[(i + 1) % 4], H - .1, *st, h=1.0, w=.8, gap=.62, t=.35)
        for x in (-T, T):
            for z in (-T, T):
                m.box(x - .5, x + .5, FOOT, 10.6, z - .5, z + .5, *st, 'd')
                m.lathe((x * .93, H, z * .93), [(.32, 0), (.32, 1.5), (0, 2.9)], 4, *ASH, False, math.pi / 4)
        m.lathe((0, H + .1, 0), [(2.1, 0), (1.45, 4.0), (.6, 9.5), (0, 13.0)], 8, *lead, False, math.pi / 8)
        m.tube((0, H + 12.9, 0), (0, H + 14.6, 0), .05, 'paint', (.9, .7, .25), 5)
        m.box(-.45, .45, H + 13.9, H + 14.0, -.05, .05, 'paint', (1.2, .9, .3), '')
        with m.wall((-T, T), (T, T), 9.55):
            m.poly([(T - .75, -.75, .06), (T + .75, -.75, .06), (T + .75, .75, .06), (T - .75, .75, .06)], 'signs', W, [(.004, .871), (.246, .871), (.246, .754), (.004, .754)])
        m.hit(-T, T, -T, T, 25)
    with m.push((L / 2 + 1.5, 0, 2.6)):                      # the porch
        with m.yaw((0, 0, 0), -90):
            y2 = shell(m, 3.2, 3.2, [(2.5, *st)], {(0, 'f'): [dict(u=1.6, v=0, w=1.5, h=2.2, kind='dark', arch=True, dep=.6)]}, ('rubble', W), y0=.3, gable=(1.6, *st, 'z', []))
            roof_z(m, 3.2, 3.2, y2, 1.6, .2, .1, *lead, th=.1, edge=lead)
    with m.near():
        for i in range(12):                                  # grave stones
            x, z = 7.2 + (i % 3) * 2.3, -7 + (i // 3) * 2.6
            m.box(x - .3, x + .3, -.3, .8 + .25 * (i % 2), z - .06, z + .06, 'ashlar', mul((1, 1, .95), m.r.uniform(.8, 1.15)), 'd')
    return m


def windmill():
    """a tower mill, whitewashed over black, its four sails turning"""
    m = M('windmill')
    H = 13.0
    wh, dk = ('plaster', (1.18, 1.17, 1.12)), ('vboard', (.36, .36, .38))
    m.lathe((0, 0, 0), [(4.2, FOOT), (4.15, .5), (4.0, 1.0)], 16, 'rubble', W, False)
    m.lathe((0, 0, 0), [(4.0, 1.0), (3.3, 7.0), (2.6, H)], 20, *wh)
    for i, y in enumerate((2.6, 6.0, 9.4)):
        a = .55 + i * 2.2
        rr = 4.0 - 1.4 * (y - 1.0) / 12.0
        with m.push((rr * math.sin(a), y, rr * math.cos(a)), (math.cos(a), 0, -math.sin(a))):
            m.box(-.55, .55, -.75, .75, -.4, .1, *ASH, 'b')
            m.poly([(-.4, -.6, .11), (.4, -.6, .11), (.4, .6, .11), (-.4, .6, .11)], 'win', WHITE, [(.503, .497), (.997, .497), (.997, .003), (.503, .003)])
    with m.push((0, 1.0, 3.95)):
        m.box(-.95, .95, -.7, 2.4, -.8, .2, *ASH, 'db')
        m.poly([(-.65, -.5, .21), (.65, -.5, .21), (.65, 2.1, .21), (-.65, 2.1, .21)], 'door', (.6, .8, .7), [(0, 1), (1, 1), (1, 0), (0, 0)])
    m.lathe((0, 5.0, 0), [(3.55, -.1), (5.1, 0), (5.1, .14), (3.5, .14)], 20, 'boards', (.9, .75, .6), False)   # the stage
    m.railing(circle(5.0, 20), 5.14, 1.0, 'bars', (1.2, 1.2, 1.15), True)
    with m.near():
        for i in range(10):
            a = 2 * math.pi * i / 10
            m.beam((3.75 * math.cos(a), 3.3, 3.75 * math.sin(a)), (4.95 * math.cos(a), 4.95, 4.95 * math.sin(a)), .12, .12, 'beam', (1.1, 1.05, 1.0))
    m.lathe((0, H, 0), [(2.85, -.1), (2.9, .3), (2.5, 1.6), (1.5, 2.6), (0, 3.0)], 16, *dk)
    m.box(-.45, .45, H + .7, H + 1.5, 1.8, 3.1, 'beam', (.4, .4, .42), 'b')
    with m.near():
        for s in (-1, 1):
            m.beam((s * .9, H + .6, -2.2), (s * .25, 5.4, -5.3), .14, .14, 'beam', (1.1, 1.08, 1.0))
    with m.on('move_sails'):
        wood = (1.15, 1.13, 1.08)
        m.lathe((0, -.35, 0), [(.42, 0), (.42, .7)], 8, 'paint', (.25, .25, .26)) if False else m.box(-.4, .4, -.4, .4, -.25, .35, 'paint', (.22, .22, .24), '')
        for k in range(4):
            a = math.pi / 2 * k + .35
            u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            p = lambda r, w, z=0.1: (u[0] * r + v[0] * w, u[1] * r + v[1] * w, z)  # noqa: E731
            m.beam(p(0, 0), p(9.6, 0), .24, .24, 'beam', wood, up=(0, 0, 1), w1=.14, h1=.14)
            for w in (-.45, .95, 1.75):
                m.beam(p(2.0, w, .06), p(9.4, w, .06), .05, .05, 'beam', wood, up=(0, 0, 1), ends=False)
            for i in range(12):
                r = 2.0 + i * .672
                m.beam(p(r, -.45, .06), p(r, 1.75, -.1), .045, .045, 'beam', wood, up=(0, 0, 1), ends=False)
            m.both([p(2.1, .1, .03), p(9.2, .1, .03), p(9.2, 1.7, -.08), p(2.1, 1.7, -.08)], 'canvas', (1.18, 1.12, 1.0))
    m.info['move'] = {'sails': dict(at=[0, H + 1.1, 3.2], axis=[0, 0, 1], kind='turn', speed=-.85)}
    m.hit_round(0, 0, 4.2, 15)
    return m


def clubhouse():
    """the club circuit's house: white boards, green trim, a long veranda, the timing hut on the roof's end, a clock, flags"""
    m = M('clubhouse')
    wh, gr = ('siding', (1.34, 1.34, 1.28)), ('beam', (.22, .46, .30))
    L, D = 21.0, 7.0
    win = dict(v=.9, w=1.5, h=1.35, frame=WHITE, cell=0, dep=.1, trim=(*gr, .12))
    door = dict(v=0, w=1.5, h=2.2, kind='door', leaf=('boards', (.3, .6, .4)), frame=WHITE, pane=True, dep=.1, trim=(*gr, .12))
    f = spread(L, 7, None, **win)
    f[2], f[5] = dict(door, u=f[2]['u']), dict(door, u=f[5]['u'])
    y = shell(m, L, D, [(3.0, *wh)], {(0, 'f'): f, (0, 'l'): spread(D, 2, None, **win), (0, 'r'): spread(D, 2, None, **win), (0, 'b'): spread(L, 5, None, **win)}, ('concrete', W), y0=.5, gable=(1.9, *wh, 'x', []), corner={0: (*gr, .16)})
    m.gable(L, D, y, 1.9, .4, .4, 'iron', (.34, .56, .42), th=.1, edge=gr, barge=.2, ridge=('iron', (.3, .5, .38)), gutter=(1.1, 1.1, 1.05))
    porch(m, -L / 2, L / 2, D / 2, 2.6, .5, 2.55, ('iron', (.34, .56, .42)), (1.1, .92, .72), 9, 'boards', 'bars', ('beam', (1.25, 1.24, 1.18)))
    m.sign2(-2.2, 3.6, D / 2 + 2.95, 4.4, .75, 'rally', frame=(.2, .4, .28))
    with m.push((L / 2 - 2.6, 0, 0)):                        # the timing hut upstairs
        T, y3 = 2.3, y + .9
        P = [(-T, T), (T, T), (T, -T), (-T, -T)]
        m.prism(P, y - .5, y3 + 1.0, *wh)
        for i in range(4):
            with m.wall(P[i], P[(i + 1) % 4], y3 + 1.0):
                m.poly([(0, 0, -.06), (2 * T, 0, -.06), (2 * T, 1.35, -.06), (0, 1.35, -.06)], 'win', (.3, .34, .36), [(.005, .995), (.495, .995), (.495, .505), (.005, .505)] if i else [(.0, .49), (.49, .49), (.49, .01), (0, .01)])
                for u in (0.05, T, 2 * T - .05):
                    m.box(u - .07, u + .07, 0, 1.35, -.06, .03, *gr, 'bud')
            with m.near():
                m.card(*[(q[0] * 1.32, q[1] * 1.32) for q in (P[i], P[(i + 1) % 4])], y3, .95, 'bars', (1.2, 1.2, 1.15))
        m.box(-T * 1.34, T * 1.34, y3 - .1, y3, -T * 1.34, T * 1.34, 'boards', (1.0, .9, .75), '')
        m.lathe((0, y3 + 2.35, 0), [(T * 1.7, 0), (0, 1.15)], 4, 'iron', (.34, .56, .42), False, math.pi / 4)
        with m.wall((-T, T), (T, T), y3 + .5):
            m.poly([(T - .42, -.42, .03), (T + .42, -.42, .03), (T + .42, .42, .03), (T - .42, .42, .03)], 'signs', W, [(.004, .871), (.246, .871), (.246, .754), (.004, .754)])
        m.tube((0, y3 + 3.4, 0), (0, y3 + 6.6, 0), .04, 'paint', CHROME, 5)
        for sx in (-1, 1):
            with m.push((sx * T * 1.2, y3 + 2.5, T * 1.25)):  # loudspeakers
                m.lathe((0, 0, 0), [(.08, -.1), (.12, .05), (.32, .3)], 8, 'paint', (.75, .76, .74)) if False else m.box(-.2, .2, -.12, .28, 0, .35, 'paint', (.75, .76, .74), 'b')
    with m.near():
        for i in range(5):                                   # benches and flower tubs on the veranda
            x = -L / 2 + 2 + i * 4.2
            m.box(x - .9, x + .9, .92, .98, D / 2 + .5, D / 2 + .95, 'boards', (1.0, .85, .65), '')
            m.box(x - .8, x - .7, .5, .92, D / 2 + .55, D / 2 + .9, 'beam', W, 'd')
            m.box(x + .7, x + .8, .5, .92, D / 2 + .55, D / 2 + .9, 'beam', W, 'd')
            m.lathe((x + 1.9, 0, D / 2 + 3.1), [(.38, 0), (.45, .5), (.4, .5)], 9, 'boards', (.7, .5, .35))
            m.lathe((x + 1.9, .45, D / 2 + 3.1), [(.42, 0), (.5, .25), (0, .55)], 8, 'thatch', [(1.5, .35, .3), (.5, .7, .25), (1.5, 1.2, .35)][i % 3])
    m.chimney(-L / 2 + 4, -1, y + .6, y + 2.9, .7, .7, 'blocks', (1.25, .8, .62))
    return m


def marquee():
    """the tea tent: a long white marquee with scalloped eaves, its front open, tables inside"""
    m = M('marquee')
    L, D, H = 12.0, 6.0, 2.4
    X, Z = L / 2, D / 2
    n, tt = 4, (1.24, 1.24, 1.20)
    for i in range(n + 1):
        x = -X + L * i / n
        for z in (-Z, Z):
            m.box(x - .05, x + .05, 0, H, z - .05, z + .05, 'paint', (.9, .9, .88), 'd')
        m.tube((x, 0, Z + 1.5), (x, H, Z), .012, 'canvas', W, 3)
    for i in range(n):
        x0, x1 = -X + L * i / n, -X + L * (i + 1) / n
        xm = (x0 + x1) / 2
        for s in (-1, 1):                                    # each bay sags a little
            for a, b, ya, yb in ((x0, xm, 1.9, 1.72), (xm, x1, 1.72, 1.9)):
                q = [(a, H, s * Z), (b, H, s * Z), (b, H + yb, 0), (a, H + ya, 0)]
                m.both(q if s > 0 else q[::-1], 'canvas', tt)
            for k in range(6):
                a, b = x0 + (x1 - x0) * k / 6, x0 + (x1 - x0) * (k + 1) / 6
                m.both([(a, H, s * (Z + .02)), (a, H - .22, s * (Z + .02)), ((a + b) / 2, H - .34, s * (Z + .02)), (b, H - .22, s * (Z + .02)), (b, H, s * (Z + .02))], 'canvas', (.32, .58, .42) if k % 2 else tt)
        m.both([(x0, 0, -Z), (x1, 0, -Z), (x1, H, -Z), (x0, H, -Z)], 'canvas', mul(tt, .92))
    for sx in (-1, 1):
        m.both([(sx * X, 0, -Z), (sx * X, 0, Z), (sx * X, H, Z), (sx * X, H + 1.9, 0), (sx * X, H, -Z)], 'canvas', mul(tt, .95))
    for i in range(3):
        table(m, -3.8 + i * 3.8, 0, .6, (1.25, 1.22, 1.15))
    m.box(-4.5, 4.5, 0, .95, -2.2, -1.5, 'canvas', (1.2, 1.2, 1.15), 'd')
    with m.near():
        for i in range(9):
            m.lathe((-4 + i, .95, -1.85), [(.12, 0), (.16, .2), (.1, .3), (0, .32)], 7, 'paint', [(.9, .9, .92), (.75, .5, .2), (1.2, 1.1, 1.0)][i % 3])
    return m


def clubcar():
    """a small open single-seater on its wheels: the club's class"""
    m = M('clubcar')
    with m.painted():
        hull(m, [(-1.75, .16, .30, .62), (-1.2, .30, .18, .80), (-.45, .36, .12, .72), (.35, .34, .12, .62), (1.2, .22, .14, .48), (1.85, .10, .18, .34)])
        for s in (-1, 1):                                    # side pods and wings
            m.box(*sorted((-.95, .15)), .14, .46, *sorted((s * .34, s * .68)), 'paint', BODY, 'd')
        m.box(1.62, 1.98, .15, .19, -.72, .72, 'paint', BODY, '')
        m.box(-1.95, -1.6, .82, .87, -.55, .55, 'paint', BODY, '')
    for s in (-1, 1):
        m.box(-1.98, -1.55, .55, .95, s * .55 - .015, s * .55 + .015, 'paint', DK, '')
        wheel(m, -1.15, .29, s * .74, .29, .26, s, (.75, .76, .78), 12)
        wheel(m, 1.18, .27, s * .72, .27, .20, s, (.75, .76, .78), 12)
        m.tube((-1.15, .29, s * .3), (-1.15, .29, s * .65), .025, 'paint', GREY, 4)
        m.tube((1.18, .30, s * .2), (1.18, .27, s * .65), .02, 'paint', GREY, 4)
    m.box(-.42, .28, .60, .73, -.24, .24, 'paint', DK, 'd')
    m.tube((-.55, .7, -.2), (-.55, 1.02, 0), .025, 'paint', DK, 4)
    m.tube((-.55, .7, .2), (-.55, 1.02, 0), .025, 'paint', DK, 4)
    for s in (-1, 1):                                        # its number
        q = [(-.8, .19, s * .686), (-.45, .19, s * .686), (-.45, .43, s * .686), (-.8, .43, s * .686)]
        m.poly(q if s > 0 else q[::-1], 'paint', (1.3, 1.3, 1.25))
    m.hit(-1.9, 1.95, -.85, .85, 1)
    return m


def trailer():
    """a car trailer, empty, its ramps down"""
    m = M('trailer')
    m.box(-2.4, 2.0, .42, .5, -.95, .95, 'boards', (.85, .72, .58), '')
    for s in (-1, 1):
        m.box(-2.4, 2.0, .36, .56, s * .97 - .03, s * .97 + .03, 'paint', GREY, '')
        for x in (-.55, .2):
            wheel(m, x, .28, s * 1.1, .28, .18, s, (.7, .7, .72), 10)
        m.tube((2.0, .46, s * .8), (3.2, .46, 0), .04, 'paint', GREY, 4)
        m.poly([(-2.4, .5, s * .6 + .2), (-2.4, .5, s * .6 - .2), (-3.8, .03, s * .6 - .2), (-3.8, .03, s * .6 + .2)][::-1], 'paint', GREY)
    m.tube((3.1, .05, 0), (3.1, .7, 0), .04, 'paint', DK, 5)
    m.hit(-2.4, 2.0, -1.1, 1.1, .8)
    return m


def bunting():
    """a string of pennants between two poles, a piece of 8 m"""
    m = M('bunting')
    m.info['len'] = 8.0
    m.tube((-4, -.3, 0), (-4, 3.3, 0), .035, 'paint', (1.2, 1.2, 1.15), 5)
    cols = [(1.0, .12, .10), (1.25, 1.24, 1.18), (.14, .30, .72), (1.2, .85, .10), (.12, .55, .28)]
    f = lambda x: 3.2 - .55 * (1 - (x / 4) ** 2)  # noqa: E731
    n = 16
    for i in range(n):
        x0, x1 = -4 + 8 * i / n, -4 + 8 * (i + 1) / n
        m.both([(x0, f(x0) + .015, 0), (x0, f(x0) - .015, 0), (x1, f(x1) - .015, 0), (x1, f(x1) + .015, 0)], 'canvas', W)
        m.both([(x0 + .06, f(x0), 0), ((x0 + x1) / 2, f((x0 + x1) / 2) - .42, m.r.uniform(-.12, .12)), (x1 - .06, f(x1), 0)], 'canvas', cols[i % 5])
    return m


# ---- vineyards ---------------------------------------------------------------------------------------------------------------
def mas(v):
    """a house of a southern village, wall to wall with its neighbours: plaster in the house's colour or honey stone, shutters, low tiled roof"""
    m = M('mas_%s' % 'abcdef'[v], v)
    r = m.r
    L, D, fl = [(8.6, 8.5, 2), (6.8, 8.5, 3), (11.0, 9.0, 2), (6.2, 7.5, 2), (8.0, 9.0, 3), (13.0, 8.0, 1)][v]
    pl = [('plaster', W), ('oldplaster', (1.14, 1.12, 1.08)), ('blocks', (1.24, 1.12, .92)), ('fieldstone', (1.18, 1.08, .92)), ('plaster', W), ('blocks', (1.16, 1.06, .88))][v]
    own = v in (0, 1, 4)
    sh = [(.40, .62, .60), (.45, .55, .72), (.62, .44, .30), (.42, .58, .42), (.70, .28, .20), (.44, .52, .56)][v]
    warm = ('ashlar', (1.55, 1.42, 1.18))
    win = dict(v=1.0, w=.95, h=1.5, frame=WHITE, cell=0, sill=warm, trim=(*warm, .11), shutters=('vboard', mul(sh, 1.5), 1), dep=.24)
    door = dict(v=0, w=1.2, h=2.35, kind='door', leaf=('boards', mul(sh, 1.3)), frame=mul(sh, 1.2), trim=(*warm, .17), dep=.3, pane=False)
    big = dict(v=0, w=2.4, h=2.7, kind='barn', arch=True, leaf=('vboard', mul(sh, 1.3)), trim=(*warm, .2), dep=.35)
    n = [3, 2, 4, 2, 3, 4][v]
    F0 = [front(L, n, 1, win, door), front(L, n, 0, win, door), [dict(win, u=1.6), dict(door, u=3.9), dict(big, u=7.4), dict(win, u=9.9, w=.7, h=.9, v=1.3)], front(L, n, 1, win, door),
          [dict(big, u=2.2, kind='win', cell=3, w=2.5), dict(door, u=4.7), dict(win, u=6.6)], [dict(big, u=2.4), dict(win, u=5.4, shutters=None), dict(big, u=8.4, w=3.2, h=2.9), dict(win, u=11.4)]][v]
    ops = {(0, 'f'): F0, (0, 'b'): spread(L, n, r, **win), (0, 'l'): spread(D, 2, r, **dict(win, w=.7, h=1.0)), (0, 'r'): spread(D, 2, r, **dict(win, w=.7, h=1.0))}
    for i in range(1, fl):
        ops[(i, 'f')] = spread(L, n, None, **dict(win, v=.75, box=(1.25, .22, .2) if (v + i) % 3 == 0 else None))
        ops[(i, 'b')] = spread(L, n, r, **dict(win, v=.75))
        for k in 'lr':
            ops[(i, k)] = spread(D, 2, r, **dict(win, v=.8, h=1.2))
    hs = [3.1] + [2.85, 2.6][:fl - 1]
    pitch = .30
    with m.painted(1.0 if own else 0.0):
        y = shell(m, L, D, [(h, *pl) for h in hs], ops, ('fieldstone', (1.1, 1.02, .9)), out=.06, y0=.22, gable=(D / 2 * pitch, *pl, 'x', []), corner={i: ('ashlar', (1.5, 1.38, 1.15), .32) for i in range(fl)} if v in (1, 2) else None)
        if v == 4:                                           # the ground floor of the cafe has an awning and its name
            for i in range(6):
                x0, x1 = -L / 2 + .4 + i * .6, -L / 2 + .4 + (i + 1) * .6
                c = (1.2, 1.15, 1.05) if i % 2 else (.80, .22, .16)
                m.both([(x0, 2.75, D / 2 + 1.7), (x1, 2.75, D / 2 + 1.7), (x1, 3.25, D / 2 + .05), (x0, 3.25, D / 2 + .05)], 'canvas', c, paint=0.0)
                m.both([(x0, 2.55, D / 2 + 1.7), (x1, 2.55, D / 2 + 1.7), (x1, 2.75, D / 2 + 1.7), (x0, 2.75, D / 2 + 1.7)], 'canvas', c, paint=0.0)
    if v == 4:
        m.sign2(-L / 2 + 2.2, 3.35, D / 2 + .02, 2.6, .55, 'cafe', frame=(.2, .22, .18))
    P = [(-L / 2, D / 2), (L / 2, D / 2), (L / 2, -D / 2), (-L / 2, -D / 2)]
    m.sweep(P[:2], y - .32, [(0, 0), (.12, .05), (.12, .13), (.24, .18), (.24, .28), (.3, .32)], 'tiles', (1.5, .95, .7), False, ends=False)
    m.sweep(P[2:], y - .32, [(0, 0), (.12, .05), (.12, .13), (.24, .18), (.24, .28), (.3, .32)], 'tiles', (1.5, .95, .7), False, ends=False)
    m.gable(L, D, y, D / 2 * pitch, .42, .10, 'tiles', mul(TERRA, [1.0, .92, 1.05, .9, 1.02, .95][v]), th=.12, under=('boards', (.8, .6, .45)), edge=('tiles', mul(TERRA, .8)), ridge=('tiles', mul(TERRA, .85)), snow=0)
    m.chimney(L * .5 - 1.0, -D * .18, y + .2, y + 1.9, .9, .6, 'plaster', mul(WARM, 1.0), cap='slab')
    if v in (0, 3):                                          # a vine over the door
        g = (.40, .62, .22)
        for i in range(9):
            t = i / 8.0
            x = F0[1]['u'] - L / 2 - 1.3 + 2.6 * t
            with (m.near() if i % 2 else m.on('base')):
                m.lathe((x, 2.55 + .35 * math.sin(math.pi * t), D / 2 + .25), [(0, -.35), (.38, -.1), (.36, .18), (0, .4)], 6, 'thatch', mul(g, m.r.uniform(.8, 1.25)), a0=i)
        m.log((F0[1]['u'] - L / 2 - 1.2, 0, D / 2 + .15), (F0[1]['u'] - L / 2 - 1.1, 2.5, D / 2 + .15), .05, (.8, .7, .6), 5)
    with m.near():
        for i in range(3):
            x = -L / 2 + .6 + i * .75
            m.lathe((x, 0, D / 2 + .45), [(.16, 0), (.24, .38), (.2, .38)], 8, 'tiles', (1.7, .9, .6))
            m.lathe((x, .34, D / 2 + .45), [(.2, 0), (.3, .22), (0, .5)], 6, 'thatch', [(1.4, .25, .3), (.4, .6, .22), (1.5, .6, .75)][(i + v) % 3], a0=i)
    m.lamp((L / 2 - .5, 2.9, D / 2 + .45), .1)
    m.beam((L / 2 - .5, 3.15, D / 2), (L / 2 - .5, 3.15, D / 2 + .5), .03, .03, 'paint', DK)
    return m


def belfry():
    """the church of a southern village: a plain warm front, a square bell tower with open arches"""
    m = M('belfry')
    st, wa = ('blocks', (1.26, 1.14, .95)), ('ashlar', (1.55, 1.42, 1.18))
    L, D = 9.5, 18.0
    win = dict(v=4.2, w=.9, h=2.0, arch=True, frame=(.5, .5, .48), cell=2, dep=.4, trim=(*wa, .12))
    door = dict(u=L / 2, v=0, w=2.0, h=3.6, kind='door', arch=True, leaf=('door', (.8, .75, .7)), dep=.55, trim=(*wa, .35))
    y = shell(m, L, D, [(7.6, *st)], {(0, 'f'): [door], (0, 'l'): spread(D, 4, None, 1, **win), (0, 'r'): spread(D, 4, None, 1, **win)}, ('fieldstone', W), y0=.5,
              gable=(2.5, *st, 'z', [dict(u=L / 2, v=-.0 + .15, w=1.3, h=1.3, arch=True, frame=(.6, .55, .5), cell=1, dep=.35, trim=(*wa, .2))]), corner={0: (*wa, .5)})
    roof_z(m, L, D, y, 2.5, .3, .15, 'tiles', TERRA, th=.14, edge=('tiles', mul(TERRA, .8)), ridge=('tiles', mul(TERRA, .85)), snow=0)
    with m.near():
        m.steps(-1.9, 1.9, D / 2, .5, 3, .35, *wa)
    T, H = 2.5, 19.0
    with m.push((-L / 2 - T + .3, 0, D / 2 - T)):
        P = [(-T, T), (T, T), (T, -T), (-T, -T)]
        for i in range(4):
            with m.wall(P[i], P[(i + 1) % 4], 0):
                m.panel(2 * T, FOOT, H, [dict(u=T, v=14.2, w=1.7, h=3.4, arch=True, kind='dark', dep=.8, trim=(*wa, .18)), dict(u=T, v=9.0, w=.4, h=1.2, kind='dark', dep=.3)], *st)
                m.poly([(T - .9, 11.2, .05), (T + .9, 11.2, .05), (T + .9, 13.0, .05), (T - .9, 13.0, .05)], 'signs', W, [(.004, .871), (.246, .871), (.246, .754), (.004, .754)]) if i == 0 else None
                with m.lit(.5):
                    m.lathe((T, 15.0, -.45), [(.5, 0), (.42, .25), (.3, .8), (.1, 1.0), (0, 1.0)], 9, 'paint', (.62, .46, .22))
        for yy in (7.4, 13.4, H - .3):
            m.sweep(P, yy, [(0, 0), (.2, .1), (.2, .25), (0, .32)], *wa)
        m.lathe((0, H, 0), [(T * 1.55, 0), (0, 2.6)], 4, 'tiles', TERRA, False, math.pi / 4)
        m.tube((0, H + 2.5, 0), (0, H + 4.4, 0), .04, 'paint', DK, 4)
        m.box(-.5, .5, H + 3.6, H + 3.7, -.03, .03, 'paint', DK, '')
        m.hit(-T, T, -T, T, 20)
    return m


def fountain():
    """a village fountain: an eight-sided basin, a column with four spouts"""
    m = M('fountain')
    st = ('ashlar', (1.45, 1.35, 1.15))
    m.lathe((0, 0, 0), [(3.0, -1.0), (3.0, .16), (2.45, .16)], 8, *st, False)
    m.lathe((0, .16, 0), [(2.3, 0), (2.4, .1), (2.3, .5), (2.5, .62), (2.5, .74), (2.15, .74), (2.1, .3)], 8, *st, False)
    m.flat(circle(2.12, 8), .72, 'win', (.35, .5, .5))
    m.lathe((0, .2, 0), [(.6, 0), (.6, .9), (.45, 1.0), (.38, 2.3), (.62, 2.45), (.62, 2.65), (.3, 2.8), (.36, 3.1), (0, 3.6)], 10, *st)
    for k in range(4):
        a = math.pi / 2 * k + .4
        c, s = math.cos(a), math.sin(a)
        m.tube((.4 * c, 1.75, .4 * s), (.75 * c, 1.8, .75 * s), .035, 'paint', (.5, .36, .2), 5)
        P = [(.75 + .45 * t, 1.8 - 1.05 * t * t) for t in (0, .35, .7, 1.0)]
        for (r0, y0), (r1, y1) in zip(P, P[1:]):
            m.tube((r0 * c, y0, r0 * s), (r1 * c, y1, r1 * s), .03, 'paint', (1.5, 1.7, 1.8), 4)
    m.hit_round(0, 0, 2.5, 2.5)
    return m


def chateau():
    """the castle on its hill: curtain walls with round towers under pointed roofs, a tall keep, the palace with its steep roof"""
    m = M('chateau')
    st, wa, sl = ('blocks', (1.24, 1.12, .92)), ('ashlar', (1.5, 1.38, 1.12)), ('slate', (.80, .84, .96))
    X, Z, H = 21.0, 16.0, 9.0
    F = FOOT * 3.2
    P = [(-X, Z), (X, Z), (X, -Z), (-X, -Z)]
    slit = dict(v=5.0, w=.35, h=1.4, kind='dark', dep=.4)
    for i in range(4):
        a, b = P[i], P[(i + 1) % 4]
        with m.wall(a, b, 0):
            L = m.L
            o = [dict(slit, u=L * (k + .5) / 6) for k in range(6)]
            if i == 0:
                o = [q for q in o if abs(q['u'] - L / 2) > 5] + [dict(u=L / 2, v=0, w=3.6, h=5.2, arch=True, kind='dark', dep=1.6, trim=(*wa, .4))]
            m.panel(L, F, H, o, *st)
            m.poly([(0, H, 0), (L, H, 0), (L, H, -1.8), (0, H, -1.8)], *st)
            m.poly([(L, H - 5, -1.8), (0, H - 5, -1.8), (0, H, -1.8), (L, H, -1.8)], *st)
        crenels(m, a, b, H, *st, h=1.2, w=1.3, gap=1.0)
        m.hit(min(a[0], b[0]) - .1, max(a[0], b[0]) + .1, min(a[1], b[1]) - .1, max(a[1], b[1]) + .1, 10)
    for i, (x, z, R, h, c) in enumerate(((-X, Z, 3.9, 13.5, 7.5), (X, Z, 3.9, 13.5, 7.5), (X, -Z, 4.4, 17.0, 8.5), (-X, -Z, 3.9, 13.5, 7.5), (-4.6, Z + .6, 2.6, 13.0, 5.5), (4.6, Z + .6, 2.6, 13.0, 5.5))):
        m.lathe((x, 0, z), [(R + .9, F), (R + .1, 1.5), (R, 2.2), (R, h - 1.4), (R + .45, h - .8), (R + .45, h)], 18, *st)
        cone(m, (x, h, z), R + .75, c, 18, *sl, flare=.06)
        m.tube((x, h + c - .1, z), (x, h + c + 1.6, z), .05, 'paint', DK, 4)
        for k in range(5):
            a = 2 * math.pi * k / 5 + i
            with m.push((x + R * math.cos(a), h - 3.6, z + R * math.sin(a)), (-math.sin(a), 0, math.cos(a)), (0, 1, 0)):
                m.poly([(-.22, 0, -.03), (-.22, 1.3, -.03), (.22, 1.3, -.03), (.22, 0, -.03)], 'paint', (.06, .055, .05))
        m.hit_round(x, z, R, 14)
    win = dict(v=1.2, w=1.1, h=2.2, frame=(1.0, .98, .9), cell=0, trim=(*wa, .22), dep=.4)
    with m.push((3.0, 0, -7.5)):                             # the palace
        L, D = 24.0, 10.5
        y = shell(m, L, D, [(5.0, *st), (4.4, *st), (4.0, *st)], {(i, k): spread(L if k in 'fb' else D, 7 if k in 'fb' else 3, None, **win) for i in range(3) for k in 'fblr'}, None, y0=1.2, gable=(7.0, *st, 'x', []))
        m.gable(L, D, y, 7.0, .4, .1, *sl, th=.16, edge=sl, ridge=(sl[0], mul(sl[1], .8)))
        for u in range(5):                                   # dormers
            with m.push((-L / 2 + 3 + u * 4.5, y + .2, D / 2 - .5)):
                m.box(-.8, .8, 0, 2.3, -2.2, .2, *wa, 'd')
                m.poly([(-.5, .4, .21), (.5, .4, .21), (.5, 1.9, .21), (-.5, 1.9, .21)], 'win', WHITE, [(.005, .495), (.495, .495), (.495, .005), (.005, .005)])
                m.poly([(-1, 2.3, .25), (1, 2.3, .25), (0, 3.7, .25)], *wa)
                for s in (-1, 1):
                    q = [(s * 1.1, 2.2, .35), (s * 1.1, 2.2, -2.6), (0, 3.8, -2.6), (0, 3.8, .35)]
                    m.both(q, *sl)
        for x in (-L / 2 + 1.2, 0, L / 2 - 1.2):
            m.chimney(x, 0, y + 5.5, y + 9.0, 1.6, .9, *wa, cap='', pots=0)
    m.info.pop('smoke', None)
    K0 = (-12.0, -6.5)                                       # the keep
    block(m, K0[0] - 4.8, K0[0] + 4.8, K0[1] - 4.8, K0[1] + 4.8, F, 27.0, *st, crown=True, t=.7)
    m.sweep([(K0[0] - 4.8, K0[1] + 4.8), (K0[0] + 4.8, K0[1] + 4.8), (K0[0] + 4.8, K0[1] - 4.8), (K0[0] - 4.8, K0[1] - 4.8)], 25.6, [(0, 0), (.5, .6), (.5, 1.4), (0, 1.5)], *wa)
    for i in range(4):
        for yy in (12.5, 17.0, 21.5):
            for u in (-1.8, 1.8):
                with m.yaw((K0[0], yy, K0[1]), 90 * i):
                    m.box(u - .75, u + .75, -.2, 2.0, 4.7, 4.88, *wa, 'b')
                    m.poly([(u - .5, 0, 4.89), (u + .5, 0, 4.89), (u + .5, 1.75, 4.89), (u - .5, 1.75, 4.89)], 'win', (.9, .88, .8), [(.005, .495), (.495, .495), (.495, .005), (.005, .005)])
    m.lathe((K0[0] + 4.4, 12.0, K0[1] + 4.4), [(.4, 0), (1.7, 2.4), (1.7, 18.5)], 12, *st)
    cone(m, (K0[0] + 4.4, 30.5, K0[1] + 4.4), 2.1, 5.0, 12, *sl)
    m.tube((K0[0], 27, K0[1]), (K0[0], 35.5, K0[1]), .08, 'paint', (.9, .9, .88), 5)
    with m.on('move_flag'):
        for i in range(5):
            f = lambda q: .22 * math.sin(q * 1.9) * min(1, q)  # noqa: E731
            a, b = i * .8, (i + 1) * .8
            m.both([(a, -1.1, f(a)), (b, -1.1, f(b)), (b, 1.1, f(b)), (a, 1.1, f(a))], 'canvas', (.80, .12, .10) if i % 2 == 0 else (1.2, .95, .3))
    m.info['move'] = {'flag': dict(at=[K0[0], 34.2, K0[1]], axis=[0, 1, 0], kind='swing', speed=1.7, by=.22)}
    m.hit(K0[0] - 4.8, K0[0] + 4.8, K0[1] - 4.8, K0[1] + 4.8, 28)
    return m


def winery():
    """a wine estate: the long cellar with arched doors, the owner's house at its end, a pergola, barrels before the wall, the old press"""
    m = M('winery')
    st, wa = ('blocks', (1.24, 1.12, .93)), ('ashlar', (1.55, 1.42, 1.18))
    sh = (.52, .30, .26)
    L, D = 20.0, 10.0
    big = dict(v=0, w=3.0, h=3.6, kind='barn', arch=True, leaf=('vboard', (.85, .36, .30)), dep=.45, trim=(*wa, .28))
    eye = dict(v=2.6, w=1.0, h=1.0, arch=True, frame=(.6, .5, .4), cell=1, dep=.35, trim=(*wa, .16))
    with m.push((-4.5, 0, 0)):
        y = shell(m, L, D, [(4.9, *st)], {(0, 'f'): [dict(big, u=2.9), dict(eye, u=6.4), dict(big, u=10.0), dict(eye, u=13.6), dict(big, u=17.1)], (0, 'l'): spread(D, 2, None, **eye), (0, 'b'): spread(L, 5, None, **eye)},
                  ('fieldstone', W), y0=.3, gable=(1.75, *st, 'x', []), corner={0: (*wa, .4)})
        m.gable(L, D, y, 1.75, .45, .15, 'tiles', TERRA, th=.14, under=('boards', (.8, .6, .45)), edge=('tiles', mul(TERRA, .8)), ridge=('tiles', mul(TERRA, .85)), rafters=1.0, snow=0)
        barrel(m, -7.6, .62, D / 2 + 1.3, .55, 1.25)          # barrels along the wall
        for i in range(6):
            barrel(m, -1.9 + (i % 3) * .98 + (.49 if i > 2 else 0) * (1 if i < 5 else 0) - (0 if i < 5 else 9), .5 + (i // 3) * .82, D / 2 + 1.2, .47, 1.1) if i < 5 else None
        for i, (a, b) in enumerate(((6.2, D / 2 + 2.6), (7.1, D / 2 + 3.3))):
            barrel(m, a, .56, b, .42, 1.1, 'y')
    with m.push((10.8, 0, .6)):                              # the house
        L2, D2 = 10.0, 11.0
        win = dict(v=.95, w=1.05, h=1.65, frame=WHITE, cell=0, trim=(*wa, .15), sill=wa, shutters=('vboard', mul(sh, 1.6), 1), dep=.25)
        door = dict(v=0, w=1.4, h=2.6, kind='door', leaf=('door', (.9, .8, .7)), trim=(*wa, .22), dep=.3, arch=True)
        with m.painted(0):
            y2 = shell(m, L2, D2, [(3.4, 'plaster', (1.28, 1.10, .82)), (3.1, 'plaster', (1.28, 1.10, .82))], {(0, 'f'): front(L2, 3, 1, win, door), (1, 'f'): spread(L2, 3, None, **win), (0, 'r'): spread(D2, 3, None, **win), (1, 'r'): spread(D2, 3, None, **win),
                       (1, 'b'): spread(L2, 3, None, **win), (1, 'l'): spread(D2, 2, None, **win)}, ('fieldstone', W), y0=.4, corner={0: (*wa, .4), 1: (*wa, .4)})
        m.lathe((0, y2, 0), [(1.0, 0), (0, .24)], 4, 'tiles', TERRA, False, math.pi / 4, L2 / 1.414 + .8, D2 / 1.414 + .8, 2.4) if False else None
        h = 2.0
        E = [(-L2 / 2 - .5, y2 - .1, D2 / 2 + .5), (L2 / 2 + .5, y2 - .1, D2 / 2 + .5), (L2 / 2 + .5, y2 - .1, -D2 / 2 - .5), (-L2 / 2 - .5, y2 - .1, -D2 / 2 - .5)]
        for i in range(4):
            m.poly([E[i], E[(i + 1) % 4], (0, y2 + h, 0)], 'tiles', TERRA)
            q = [E[i], E[(i + 1) % 4]]
            m.poly([(q[0][0], y2 - .25, q[0][2]), (q[1][0], y2 - .25, q[1][2]), q[1], q[0]], 'tiles', mul(TERRA, .75))
        m.flat([(e[0], e[2]) for e in E], y2 - .25, 'boards', (.8, .6, .45), down=True)
        m.chimney(2.4, -2, y2 + .6, y2 + 2.6, 1.0, .7, 'plaster', WARM)
    # the pergola with vines before the house
    z0 = 6.1
    for x in (6.4, 9.4, 12.4, 15.4):
        m.box(x - .2, x + .2, FOOT * .4, 2.7, z0 + 3.0, z0 + 3.4, *st, 'd')
        m.beam((x, 2.8, z0), (x, 2.8, z0 + 3.7), .12, .16, 'beam', (.8, .65, .5))
    for z in (z0 + .6, z0 + 1.8, z0 + 3.2):
        m.beam((5.9, 2.95, z), (15.9, 2.95, z), .09, .12, 'beam', (.8, .65, .5))
    for i in range(20):
        x, z = 6.3 + (i % 7) * 1.5, z0 + .8 + (i // 7) * 1.1
        with (m.near() if i % 3 else m.on('base')):
            m.lathe((x + m.r.uniform(-.3, .3), 3.0 + m.r.uniform(-.1, .1), z), [(0, -.3), (.75, -.05), (.7, .12), (0, .3)], 6, 'thatch', mul((.42, .64, .24), m.r.uniform(.75, 1.25)), a0=i)
    table(m, 8.0, 0, z0 + 1.7, (1.0, .82, .6))
    table(m, 13.4, 0, z0 + 1.7, (1.0, .82, .6))
    with m.push((0.6, 0, 9.4)):                              # the old basket press
        m.lathe((0, 0, 0), [(1.25, 0), (1.25, .35), (1.1, .35)], 10, 'ashlar', (1.4, 1.3, 1.1), False)
        m.lathe((0, .35, 0), [(.85, 0), (.85, 1.15), (.8, 1.15), (0, 1.0)], 14, 'vboard', (1.2, .85, .6))
        for h in (.55, 1.25):
            m.lathe((0, h, 0), [(.88, 0), (.88, .08)], 14, 'paint', (.2, .2, .2))
        m.tube((0, 1.2, 0), (0, 2.6, 0), .08, 'paint', (.3, .3, .3), 6)
        m.beam((-1.3, 2.35, 0), (1.3, 2.35, .2), .14, .16, 'beam', (.9, .7, .5))
    m.hit(-14.5, 5.5, -5, 5, 6)
    return m


def casks():
    """barrels piled in a pyramid, a board with a bunch of grapes"""
    m = M('casks')
    for j in range(3):
        for i in range(4 - j):
            barrel(m, -1.5 + i * 1.0 + j * .5, .49 + j * .84, 0, .49, 1.15, 'z', mul((1.05, .74, .48), m.r.uniform(.85, 1.1)))
    m.beam((-2.2, .06, .3), (2.2, .06, .3), .14, .12, 'beam', W)
    m.beam((-2.2, .06, -.3), (2.2, .06, -.3), .14, .12, 'beam', W)
    m.hit(-2, 2, -.6, .6, 2.6)
    return m


def grapecart():
    """a trailer heaped with grapes, behind which the pickers walk"""
    m = M('grapecart')
    wd = ('boards', (.95, .62, .42))
    m.box(-1.5, 1.5, .62, .70, -.8, .8, *wd, '')
    for s in (-1, 1):
        m.both([(-1.5, .7, s * .8), (1.5, .7, s * .8), (1.6, 1.35, s * .95), (-1.6, 1.35, s * .95)], *wd)
        m.both([(s * 1.5, .7, -.8), (s * 1.5, .7, .8), (s * 1.6, 1.35, .95), (s * 1.6, 1.35, -.95)], *wd)
        wheel(m, 0, .36, s * 1.05, .36, .2, s, (.75, .2, .15), 12)
    m.lathe((0, 1.05, 0), [(1.0, 0), (.95, .25), (.6, .48), (0, .58)], 10, 'thatch', (.34, .12, .34), sx=1.45, sz=.85)
    for i in range(10):
        with m.near():
            m.lathe((m.r.uniform(-1.1, 1.1), 1.35 + m.r.uniform(-.05, .12), m.r.uniform(-.5, .5)), [(.05, -.08), (.22, .05), (0, .2)], 5, 'thatch', (.40, .60, .22), a0=i)
    m.tube((1.5, .62, 0), (2.7, .5, 0), .05, 'paint', DK, 5)
    m.hit(-1.6, 1.6, -1, 1, 1.5)
    return m


# ---- the quarry --------------------------------------------------------------------------------------------------------------
OCHRE = (1.18, 1.0, .74)


def heap(m, c, r, h, tint=OCHRE, n=16, sx=1.0, sz=1.0):
    """tipped stone: a cone, its foot uneven"""
    R = []
    for t, y in ((1.12, -.6), (1.0, .02), (.72, .30), (.40, .66), (.14, .94)):
        ring = []
        for j in range(n):
            a = -2 * math.pi * j / n
            q = r * t * (1 + (.09 * math.sin(3 * a + c[0]) + .07 * math.sin(7 * a + c[2]) + m.r.uniform(-.04, .04)) * (1 if t > .3 else .4))
            ring.append((c[0] + q * sx * math.cos(a), c[1] + (y * h if y > 0 else y), c[2] + q * sz * math.sin(a)))
        R.append(ring)
    R.append([(c[0], c[1] + h, c[2])] * n)
    m.loft(R, 'rock', tint)


def belt(m, a, b, w=1.1, legs=2, cover=False, stuff=OCHRE):
    """a conveyor from a up to b: a lattice frame, the belt with stone on it, legs"""
    ye = (.92, .66, .16)
    d = K.norm(K.sub(b, a))
    x = K.norm(K.cross(d, (0, 1, 0)))
    P = lambda t, u, v: (a[0] + (b[0] - a[0]) * t + x[0] * u, a[1] + (b[1] - a[1]) * t + v, a[2] + (b[2] - a[2]) * t + x[2] * u)  # noqa: E731
    L = math.dist(a, b)
    for s in (-1, 1):
        for v in (0, -.75):
            m.beam(P(0, s * w / 2, v), P(1, s * w / 2, v), .10, .12, 'paint', ye, ends=False)
        k = max(3, int(L / 2.4))
        for i in range(k):
            m.tube(P(i / k, s * w / 2, 0 if i % 2 else -.75), P((i + 1) / k, s * w / 2, -.75 if i % 2 else 0), .035, 'paint', ye, 3)
    m.both([P(0, -w / 2, .10), P(0, w / 2, .10), P(1, w / 2, .10), P(1, -w / 2, .10)], 'paint', (.12, .12, .12))
    m.poly([P(0, w * .28, .12), P(1, w * .28, .12), P(1, 0, .34), P(0, 0, .34)], 'rock', stuff)
    m.poly([P(0, 0, .34), P(1, 0, .34), P(1, -w * .28, .12), P(0, -w * .28, .12)], 'rock', stuff)
    if cover:
        for s in (-1, 1):
            m.both([P(.05, s * w * .6, .1), P(.98, s * w * .6, .1), P(.98, s * w * .3, .95), P(.05, s * w * .3, .95)], 'iron', (.8, .8, .8))
        m.both([P(.05, w * .3, .95), P(.98, w * .3, .95), P(.98, -w * .3, .95), P(.05, -w * .3, .95)], 'iron', (.8, .8, .8))
    for i in range(legs):
        t = (i + 1) / (legs + .35)
        q = P(t, 0, -.75)
        for s in (-1, 1):
            m.tube((q[0] + x[0] * s * w * 1.1, -.6, q[2] + x[2] * s * w * 1.1), P(t, s * w / 2, -.7), .08, 'paint', ye, 4)
        m.tube((q[0] + x[0] * w * .85, q[1] * .5, q[2] + x[2] * w * .85), (q[0] - x[0] * w * .85, q[1] * .5, q[2] - x[2] * w * .85), .05, 'paint', ye, 4)


def crusher():
    """the stone crusher: a ramp with the hopper, the crusher house, the screening tower, silos, belts up and down, heaps at their ends"""
    m = M('crusher')
    ir, ru = ('iron', (.86, .88, .86)), ('rustiron', (1.0, .8, .66))
    con = ('concrete', (1.05, 1.0, .9))
    ye = (.92, .66, .16)
    m.prism([(-27, 5), (-17, 5), (-17, -5), (-27, -5)], FOOT * 2, 5.0, *con)     # the ramp's head and the way up to it
    m.poly([(-27, 5.0, 4), (-17, 5.0, 4), (-17, 5.0, -4), (-27, 5.0, -4)], 'rock', OCHRE)
    for z, s in ((4, 1), (-4, -1)):
        q = [(-27, 5.0, z), (-27, FOOT, z), (-46, FOOT, z), (-46, -.2, z)]
        m.poly(q if s < 0 else q[::-1], *con)
    m.poly([(-46, -.2, 4), (-27, 5.0, 4), (-27, 5.0, -4), (-46, -.2, -4)], 'rock', OCHRE)
    P = [(-17, 3.2), (-12.4, 3.2), (-12.4, -3.2), (-17, -3.2)]
    m.prism(P, FOOT, 3.0, *con)
    Q = [(-17.6, 4.0), (-11.8, 4.0), (-11.8, -4.0), (-17.6, -4.0)]               # the hopper
    for i in range(4):
        a, b, c, d = P[i], P[(i + 1) % 4], Q[(i + 1) % 4], Q[i]
        m.both([(a[0], 3.0, a[1]), (b[0], 3.0, b[1]), (c[0], 6.4, c[1]), (d[0], 6.4, d[1])], 'rust', (1.0, .9, .85))
    m.flat([(q[0] * .98 - .3, q[1] * .9) for q in Q], 5.6, 'rock', OCHRE)
    m.box(-12.6, -6.0, FOOT, 7.6, -3.2, 3.2, *ir, 'd')                            # the crusher's house
    m.gable(1, 1, 0, 0, 0, 0, 'iron') if False else None
    m.poly([(-12.8, 7.5, 3.5), (-5.8, 7.5, 3.5), (-5.8, 8.6, -3.5), (-12.8, 8.6, -3.5)], *ru)
    m.poly([(-12.8, 7.5, 3.5), (-12.8, 8.6, -3.5), (-12.8, 7.3, -3.5)], *ir)
    m.poly([(-5.8, 7.3, -3.5), (-5.8, 8.6, -3.5), (-5.8, 7.5, 3.5)], *ir)
    for x in (-11, -8.6):
        m.poly([(x, 4.2, 3.22), (x + 1.4, 4.2, 3.22), (x + 1.4, 5.3, 3.22), (x, 5.3, 3.22)], 'win', (.6, .6, .58), [(.503, .497), (.997, .497), (.997, .003), (.503, .003)])
    m.box(-10.6, -9.4, 0, 2.2, 3.2, 3.3, 'boards', (.4, .5, .55), 'b')
    belt(m, (-7, 1.4, 0), (8.0, 13.6, 0), 1.2, 3, True)
    T = [(6.5, 3.0), (12.5, 3.0), (12.5, -3.0), (6.5, -3.0)]                       # the screening tower on legs
    for x, z in T:
        m.box(x - .2, x + .2, FOOT, 7.0, z - .2, z + .2, 'paint', ye, 'd')
    for i in range(4):
        a, b = T[i], T[(i + 1) % 4]
        m.tube((a[0], .5, a[1]), (b[0], 6.8, b[1]), .07, 'paint', ye, 4)
        m.tube((b[0], .5, b[1]), (a[0], 6.8, a[1]), .07, 'paint', ye, 4)
    m.box(6.0, 13.0, 7.0, 14.6, -3.5, 3.5, *ir, '')
    m.poly([(5.7, 14.5, 3.9), (13.3, 14.5, 3.9), (13.3, 16.2, 0), (5.7, 16.2, 0)], *ru)
    m.poly([(13.3, 14.5, -3.9), (5.7, 14.5, -3.9), (5.7, 16.2, 0), (13.3, 16.2, 0)], *ru)
    for x, s in ((6.0, -1), (13.0, 1)):
        q = [(x, 14.6, 3.5), (x, 14.6, -3.5), (x, 16.1, 0)]
        m.poly(q if s > 0 else q[::-1], *ir)
    m.poly([(8.4, 9.0, 3.52), (10.6, 9.0, 3.52), (10.6, 11.0, 3.52), (8.4, 11.0, 3.52)], 'win', (.6, .6, .58), [(.503, .497), (.997, .497), (.997, .003), (.503, .003)])
    for i in range(11):                                                             # stairs zigzag up its side
        with m.near():
            z = 3.9 + .5 * (i % 2)
            m.box(13.0, 14.2, .7 * i, .7 * i + .06, z - .5, z + .5, 'paint', GREY, '') if i % 5 == 0 else None
    for k, x in enumerate((18.5, 24.3)):                                            # silos to load lorries under
        for a in range(6):
            t = 2 * math.pi * a / 6
            m.tube((x + 2.3 * math.cos(t), FOOT, 2.3 * math.sin(t)), (x + 2.3 * math.cos(t), 5.2, 2.3 * math.sin(t)), .16, 'paint', ye, 5)
        m.lathe((x, 3.6, 0), [(.5, 0), (2.6, 2.2), (2.6, 11.0), (2.75, 11.0), (.4, 12.3), (0, 12.3)], 18, 'paint', (1.08, 1.06, 1.0))
        m.lathe((x, 9.4, 0), [(2.63, 0), (2.63, .7)], 18, 'paint', (.75, .16, .10))
    belt(m, (12.8, 10.4, 0), (24.4, 17.0, 0), 1.0, 0, True)
    m.tube((18.5, 13.2, 0), (18.5, 15.4, 0), .1, 'paint', ye, 4)
    belt(m, (9.0, 6.4, 3.4), (4.0, 10.0, 21.0), 1.0, 2)                             # belts to the heaps
    belt(m, (11.0, 6.4, 3.4), (18.0, 9.0, 19.0), 1.0, 2, False, (.95, .93, .9))
    heap(m, (3.6, 0, 22.6), 8.6, 6.4)
    heap(m, (18.6, 0, 20.4), 7.4, 5.6, (.95, .93, .90))
    m.info['smoke'] = [[-14.6, 6.6, 0]]
    m.hit(-27, -6, -5, 5, 8)
    m.hit(6, 27, -3.5, 3.5, 15)
    return m


def digger():
    """a huge face shovel of a quarry; its upper part swings"""
    m = M('digger')
    ye, dk = (.98, .64, .08), (.13, .13, .135)
    for s in (-1, 1):                                        # the crawlers
        z0, z1 = sorted((s * 1.55, s * 2.75))
        n = 5
        A = [(3.3 + .85 * math.sin(math.pi * i / n), .9 - .85 * math.cos(math.pi * i / n)) for i in range(n + 1)]
        P = [(x, y) for x, y in A] + [(-x, y) for x, y in A[::-1]]
        for i in range(len(P)):
            a, b = P[i], P[(i + 1) % len(P)]
            m.poly([(a[0], a[1], z1), (a[0], a[1], z0), (b[0], b[1], z0), (b[0], b[1], z1)][::-1], 'rust', (.35, .33, .32))
        for z, sg in ((z1, 1), (z0, -1)):
            q = [(x, y, z) for x, y in P]
            m.poly(q if sg > 0 else q[::-1], 'paint', dk)
        with m.near():
            for i in range(6):
                wheel(m, -3.0 + i * 1.2, .55, s * 2.62, .42, .3, s, (.5, .45, .4), 8)
    m.box(-2.4, 2.4, .7, 1.7, -1.6, 1.6, 'paint', dk, '')
    m.lathe((0, 1.6, 0), [(1.5, 0), (1.5, .5)], 14, 'paint', dk)
    with m.on('move_top'):
        m.box(-5.0, 1.6, .1, .7, -2.3, 2.3, 'paint', dk, '')
        m.box(-4.9, .4, .7, 3.5, -2.3, .6, 'paint', ye, '')
        m.box(-4.9, -1.4, .7, 3.3, .6, 2.3, 'paint', ye, '')
        m.box(-5.9, -4.9, .3, 2.7, -2.3, 2.3, 'paint', mul(ye, .92), '')       # the counterweight
        m.box(-4.9, .4, 1.2, 1.55, -2.31, 2.31, 'paint', dk, 'b')
        m.box(-.9, 1.5, .7, 3.7, 1.0, 2.35, 'paint', ye, '')                   # the cab
        with m.lit(.9):
            m.box(-.7, 1.52, 1.9, 3.5, .98, 2.37, 'win', (.13, .14, .15), 'ud')
        for x in (-.85, 1.45):
            m.box(x - .08, x + .08, .7, 3.7, .97, 2.38, 'paint', ye, 'ud')
        m.box(-1.0, 1.7, 3.7, 3.85, .95, 2.45, 'paint', (1.2, 1.2, 1.15), '')
        m.tube((-3.6, 3.5, -1.0), (-3.6, 4.6, -1.0), .14, 'rust', W, 7)
        with m.near():
            for i in range(4):
                m.box(-4.4 + i * .9, -4.0 + i * .9, 3.5, 3.56, -1.9, .2, 'paint', dk, 'd')
            m.card((-4.8, -2.25), (.3, -2.25), 3.5, .9, 'bars', (.8, .8, .3))
        B = [(1.2, 1.4), (4.6, 5.9), (8.4, 6.6)]                               # boom, stick, bucket
        for (a, b), (c, d), h0, h1 in ((B[0], B[1], .9, 1.35), (B[1], B[2], 1.35, .8)):
            m.beam((a, b, -.2), (c, d, -.2), .8, h0, 'paint', ye, w1=.8, h1=h1)
        m.beam((8.0, 7.3, -.2), (9.6, 2.2, -.2), .6, 1.0, 'paint', ye, h1=.6)
        for z in (-.75, .35):
            m.tube((2.2, .9, z), (3.4, 3.2, z), .2, 'paint', dk, 7)
            m.tube((3.4, 3.2, z), (4.5, 5.4, z), .11, 'paint', (1.4, 1.4, 1.4), 6)
        m.tube((5.2, 7.0, -.2), (6.8, 7.7, -.2), .17, 'paint', dk, 7)
        m.tube((6.8, 7.7, -.2), (8.0, 7.9, -.2), .10, 'paint', (1.4, 1.4, 1.4), 6)
        P = [(9.9, 2.6), (10.6, 1.3), (10.1, .0), (8.7, -.55), (7.7, .1)]
        for (a, b), (c, d) in zip(P, P[1:]):
            m.both([(a, b, -1.5), (a, b, 1.1), (c, d, 1.1), (c, d, -1.5)], 'rust', (.62, .55, .50))
        for z in (-1.5, 1.1):
            m.both([(x, y, z) for x, y in P], 'rust', (.62, .55, .50))
        m.flat([(8.0, 1.0), (10.2, 1.0), (10.2, -1.4), (8.0, -1.4)], .9, 'rock', OCHRE)
        for i in range(5):
            z = -1.4 + i * .6
            m.box(7.35, 7.8, .02, .16, z - .1, z + .1, 'paint', (.7, .7, .7), '')
    m.info['move'] = {'top': dict(at=[0, 2.05, 0], axis=[0, 1, 0], kind='swing', speed=.32, by=.75)}
    m.hit(-4.2, 4.2, -2.8, 2.8, 5)
    return m


def dumper():
    """a rigid dump truck of a quarry, taller than a house, loaded"""
    m = M('dumper')
    ye, dk = (1.0, .66, .08), (.13, .13, .135)
    m.box(-4.2, 4.0, 1.3, 2.0, -.9, .9, 'paint', dk, '')
    hull(m, [(2.4, 1.6, 1.5, 3.0), (3.4, 1.75, 1.4, 3.1), (4.5, 1.7, 1.4, 2.95), (4.7, 1.5, 1.6, 2.7)], 'paint', ye)
    m.box(4.62, 4.75, 1.6, 2.7, -1.0, 1.0, 'paint', dk, '')
    m.box(1.9, 4.6, 3.0, 3.12, -2.2, 2.2, 'paint', dk, '')
    m.box(2.0, 3.9, 3.1, 4.7, .3, 2.1, 'paint', ye, '')
    with m.lit(.9):
        m.box(1.98, 3.93, 3.7, 4.5, .28, 2.13, 'win', (.13, .14, .15), 'ud')
    for x in (2.02, 3.88):
        m.box(x - .07, x + .07, 3.1, 4.7, .27, 2.14, 'paint', ye, 'ud')
    lamps(m, 4.77, 1.9, 1.35, .3, .2)
    # the body with its canopy over the cab
    lo, hi = [(-4.9, 2.4), (-4.2, 2.1), (1.6, 2.4), (1.9, 4.95), (4.4, 5.35)], 5.0
    for s in (-1, 1):
        q = [(-5.0, 2.45, s * 1.9), (1.6, 2.35, s * 1.9), (1.9, 4.95, s * 2.35), (-5.3, 4.5, s * 2.35)]
        m.both(q, 'paint', ye)
        with m.near():
            for i in range(5):
                x = -4.4 + i * 1.35
                m.box(x - .1, x + .1, 2.4, 4.6, *sorted((s * 2.05, s * 2.42)), 'paint', mul(ye, .92), 'd')
    m.both([(-5.0, 2.45, -1.9), (-5.0, 2.45, 1.9), (1.6, 2.35, 1.9), (1.6, 2.35, -1.9)], 'paint', mul(ye, .7))
    m.both([(1.6, 2.35, -1.9), (1.6, 2.35, 1.9), (1.9, 4.95, 2.35), (1.9, 4.95, -2.35)], 'paint', ye)
    m.both([(1.85, 4.95, -2.35), (1.85, 4.95, 2.35), (4.5, 5.35, 2.35), (4.5, 5.35, -2.35)], 'paint', ye)
    heap(m, (-1.7, 4.1, 0), 2.6, 1.6, OCHRE, 12, 1.25, .84)
    for x in (-2.7, 3.0):
        for s in (-1, 1):
            wheel(m, x, 1.25, s * (1.75 if x < 0 else 1.95), 1.25, 1.1 if x < 0 else .8, s, (1.0, .66, .08), 16)
    with m.near():
        m.card((4.6, -2.1), (4.6, .2), 3.1, 1.0, 'bars', (.9, .8, .3))
        m.tube((4.8, 1.2, -1.9), (4.5, 3.1, -1.9), .04, 'paint', ye, 4)
        m.tube((4.8, 1.2, -1.5), (4.5, 3.1, -1.5), .04, 'paint', ye, 4)
    m.hit(-5, 4.7, -2.4, 2.4, 5)
    return m


def shovel():
    """a big wheel loader with a full bucket"""
    m = M('shovel')
    ye, dk = (1.0, .66, .08), (.13, .13, .135)
    m.box(-3.6, -.6, 1.1, 2.6, -1.1, 1.1, 'paint', ye, '')
    m.box(-3.9, -3.5, .9, 2.1, -1.25, 1.25, 'paint', dk, '')
    m.box(-.6, 1.6, .9, 1.9, -.7, .7, 'paint', dk, '')
    m.box(-1.0, .6, 1.9, 2.3, -.9, .9, 'paint', ye, '')
    with m.lit(.9):
        m.box(-.95, .5, 2.3, 3.5, -.8, .8, 'win', (.13, .14, .15), 'ud')
    for x in (-.9, .45):
        for z in (-.78, .78):
            m.box(x - .07, x + .07, 2.3, 3.5, z - .07, z + .07, 'paint', ye, 'ud')
    m.box(-1.1, .7, 3.5, 3.65, -.95, .95, 'paint', ye, '')
    for x in (-2.3, 1.5):
        for s in (-1, 1):
            wheel(m, x, .92, s * 1.25, .92, .66, s, (1.0, .66, .08), 14)
    for z in (-.55, .55):
        m.beam((.7, 2.1, z), (3.6, 1.0, z), .2, .42, 'paint', ye)
        m.tube((.9, 1.4, z), (2.6, 1.35, z), .1, 'paint', (1.3, 1.3, 1.3), 6)
    P = [(4.9, .35), (3.7, .25), (3.35, .9), (3.6, 1.6)]
    for (a, b), (c, d) in zip(P, P[1:]):
        m.both([(a, b, -1.6), (a, b, 1.6), (c, d, 1.6), (c, d, -1.6)], 'rust', (.7, .6, .5))
    for z in (-1.6, 1.6):
        m.both([(x, y, z) for x, y in P], 'rust', (.7, .6, .5))
    heap(m, (4.05, .8, 0), .8, .75, OCHRE, 10, .9, 1.85)
    m.tube((-2.9, 2.6, .5), (-2.9, 3.5, .5), .07, 'rust', W, 6)
    m.box(-.3, 0, 3.65, 3.8, -.1, .1, 'paint', (1.7, .75, .1), 'd')
    m.hit(-3.9, 4.8, -1.6, 1.6, 3.6)
    return m


def sitehut():
    """a builder's cabin on blocks"""
    m = M('sitehut')
    with m.painted():
        m.box(-3.0, 3.0, .35, 2.95, -1.2, 1.2, 'vboard', (1.5, 1.5, 1.5), 'd')
    m.box(-3.1, 3.1, 2.95, 3.08, -1.3, 1.3, 'iron', (.8, .8, .8), '')
    for x in (-2.7, 0, 2.7):
        for z in (-1, 1):
            m.box(x - .2, x + .2, -.6, .35, z - .2, z + .2, 'blocks', W, 'd')
    for x in (-2.0, 1.9):
        m.box(x - .7, x + .7, 1.3, 2.35, 1.2, 1.24, 'paint', (1.2, 1.2, 1.15), 'b')
        m.poly([(x - .62, 1.38, 1.245), (x + .62, 1.38, 1.245), (x + .62, 2.27, 1.245), (x - .62, 2.27, 1.245)], 'win', WHITE, [(.503, .995), (.997, .995), (.997, .505), (.503, .505)])
    m.box(-.45, .45, .4, 2.45, 1.2, 1.25, 'paint', (.75, .78, .8), 'b')
    m.box(-.6, .6, 0, .2, 1.25, 1.9, 'boards', W, 'd')
    m.box(-.6, .6, 0, .38, 1.25, 1.6, 'boards', W, 'd')
    m.box(2.95, 3.35, 1.7, 2.3, -.5, .3, 'paint', (1.0, 1.0, 1.0), 'l')
    m.hit(-3, 3, -1.2, 1.2, 3)
    return m


def heaps(k):
    """0: a cone of ochre stone, 1: a long ridge, grey, 2: blocks sorted out and left"""
    m = M('heap_%s' % 'abc'[k], k)
    if k == 0:
        heap(m, (0, 0, 0), 7.5, 5.2, OCHRE, 18)
    elif k == 1:
        for i in range(3):
            heap(m, (-6 + i * 6, 0, m.r.uniform(-1, 1)), 6.2, 4.0 + .5 * (i % 2), (1.0, .96, .90), 16)
    else:
        r = m.r
        for i in range(13):
            a, d = r.uniform(0, 6.3), 3.4 * math.sqrt(r.random())
            s = r.uniform(.5, 1.15)
            m.stone((d * math.cos(a), s * .5, d * math.sin(a) * .8), s, 'rock', mul(OCHRE, r.uniform(.8, 1.05)), .85, 7, r.uniform(.9, 1.4))
    m.hit_round(0, 0, 5, 3)
    return m


# ---- the speedway's guests -----------------------------------------------------------------------------------------------------
def motorhome(v):
    """a big motor home, nine metres, its awning out, chairs before it; people sit on its roof"""
    m = M('motorhome_%s' % 'ab'[v], v)
    cr = (1.24, 1.22, 1.16)
    L = [9.4, 8.2][v]
    x0, x1 = -L / 2, L / 2
    P = [(x0, .55), (x1 - .15, .55), (x1, 1.25), (x1 - .35, 2.9), (x1 - .8, 3.15), (x0 + .2, 3.15), (x0, 2.95)]
    for s in (-1, 1):
        q = [(x, y, s * 1.24) for x, y in P]
        m.poly(q if s > 0 else q[::-1], 'paint', cr)
        with m.painted():                                    # sweeping stripes
            for (a, b, c, d) in ((.95, 1.15, 1.35, 1.9), (1.25, 1.35, 2.0, 2.25)):
                r = [(x0, a, s * 1.246), (x1 - .3, b - .1, s * 1.246), (x1 - .3, b + .05, s * 1.246), (x0 + L * .35, b, s * 1.246), (x0, d, s * 1.246)]
                m.poly(r if s > 0 else r[::-1], 'paint', BODY)
        for u, w in ((x0 + 1.4, 1.3), (x0 + 3.9, 1.1), (x0 + 6.0, 1.2)):
            r = [(u - w / 2, 1.75, s * 1.252), (u + w / 2, 1.75, s * 1.252), (u + w / 2, 2.55, s * 1.252), (u - w / 2, 2.55, s * 1.252)]
            glass(m, r if s > 0 else r[::-1])
    for (a, b), (c, d) in zip(P, P[1:] + P[:1]):
        m.poly([(a, b, 1.24), (a, b, -1.24), (c, d, -1.24), (c, d, 1.24)], 'paint', cr)
    glass(m, [(x1 + .012, 1.35, 1.1), (x1 + .012, 1.35, -1.1), (x1 - .30, 2.72, -1.1), (x1 - .30, 2.72, 1.1)])
    m.box(x1 - 2.15, x1 - 1.45, .6, 2.6, 1.24, 1.27, 'paint', mul(cr, .9), 'b')
    lamps(m, x1 + .01, 1.0, .9, .3, .2)
    lamps(m, x0 - .02, 1.1, 1.0, .2, .4, False)
    bumper(m, x1 - .02, .62, 1.2, GREY)
    wheels(m, (x0 + 2.2, x1 - 1.6), .42, 1.18, .26, (.8, .8, .82), body=1.25)
    m.box(x0 + .1, x1 - .4, .32, .56, -1.1, 1.1, 'paint', DK, '')
    for i in range(7):                                       # the awning
        a, b = x0 + 1.0 + i * .62, x0 + 1.0 + (i + 1) * .62
        with m.painted(1.0 if i % 2 == 0 else 0.0):
            c = W if i % 2 == 0 else (1.2, 1.18, 1.1)
            m.both([(a, 2.45, 3.7), (b, 2.45, 3.7), (b, 2.95, 1.24), (a, 2.95, 1.24)], 'canvas', c)
            m.both([(a, 2.27, 3.7), (b, 2.27, 3.7), (b, 2.45, 3.7), (a, 2.45, 3.7)], 'canvas', c)
    for x in (x0 + 1.05, x0 + 5.3):
        m.tube((x, 0, 3.66), (x, 2.45, 3.66), .025, 'paint', CHROME, 5)
    with m.near():
        m.box(x0 + 2.2, x0 + 3.6, .7, .74, 2.1, 2.8, 'paint', cr, '')
        for x in (x0 + 1.5, x0 + 2.6, x0 + 4.2):
            m.box(x - .25, x + .25, .42, .46, 2.9, 3.4, 'canvas', (.8, .15, .12), '')
            m.box(x - .25, x + .25, .46, .95, 2.88, 2.92, 'canvas', (.8, .15, .12), '')
            for a in (-.22, .22):
                m.tube((x + a, 0, 2.95), (x + a, .44, 3.35), .014, 'paint', GREY, 3)
        m.box(x0 + 4.4, x0 + 5.0, 0, .45, 2.2, 2.6, 'paint', (.12, .3, .7), 'd')
    for x in (x0 + 2.2, x0 + 5.4):
        m.box(x - .45, x + .45, 3.15, 3.42, -.45, .45, 'paint', (1.1, 1.1, 1.08), 'd')
    m.card((x0 + .2, -1.1), (x0 + 1.6, -1.1), 3.15, .5, 'bars', (.9, .9, .9))
    m.hit(x0, x1, -1.25, 1.25, 3.3)
    return m


def hauler():
    """a race team's lorry: tractor and a long closed trailer in the team's colour"""
    m = M('hauler')
    with m.painted():
        m.box(-8.2, 4.4, 1.15, 4.0, -1.27, 1.27, 'paint', BODY, 'd')
        hull(m, [(5.2, 1.15, .75, 1.7), (6.8, 1.2, .70, 1.8), (8.3, 1.1, .72, 1.75), (8.55, 1.0, .8, 1.6)], shape=((.96, 0), (1.0, .1), (1.0, .7), (.98, .95), (.94, 1.0)))
        m.box(5.1, 6.4, 1.6, 3.4, -1.18, 1.18, 'paint', BODY, 'd')
        cabin(m, (6.3, 7.7, 1.14, 1.72), (6.35, 7.35, 1.08, 2.95), windows='flr', dome=.25)
        m.poly([(6.4, 3.4, 1.15), (6.4, 3.4, -1.15), (5.1, 3.95, -1.15), (5.1, 3.95, 1.15)][::1], 'paint', BODY)
    for s in (-1, 1):
        for a, b, c in ((1.5, 1.95, (1.25, 1.25, 1.2)), (2.05, 2.18, (.12, .12, .13))):
            q = [(-8.1, a, s * 1.275), (4.3, a, s * 1.275), (4.3, b, s * 1.275), (-8.1, b, s * 1.275)]
            m.poly(q if s > 0 else q[::-1], 'paint', c)
        a, e = (.5, .375), .004                              # the race's name on its side
        a = (.0, .375)
        q = [(-5.2, 2.45, s * 1.278), (1.4, 2.45, s * 1.278), (1.4, 3.75, s * 1.278), (-5.2, 3.75, s * 1.278)]
        uv = [(a[0] + e, a[1] + .125 - e), (a[0] + .5 - e, a[1] + .125 - e), (a[0] + .5 - e, a[1] + e), (a[0] + e, a[1] + e)]
        m.poly(q if s > 0 else [q[1], q[0], q[3], q[2]], 'signs', W, uv)
        m.tube((5.9, 1.0, s * 1.3), (5.9, 3.9, s * 1.3), .08, 'paint', CHROME, 7)
        m.box(-3.0, 2.0, .55, 1.15, *sorted((s * 1.1, s * 1.22)), 'paint', (.5, .5, .52), 'd')
    m.box(-8.2, 8.0, .8, 1.16, -.5, .5, 'paint', DK, '')
    m.box(8.52, 8.6, .95, 1.6, -.7, .7, 'paint', CHROME, '')
    bumper(m, 8.6, .62, 1.18, CHROME, .3, .14)
    lamps(m, 8.55, 1.15, .95, .28, .2)
    lamps(m, -8.22, 1.0, 1.0, .3, .16, False)
    wheels(m, (7.5,), .5, 1.12, .28, (.9, .9, .92), body=1.2)
    for x in (4.7, 5.8, -5.6, -6.8):
        for s in (-1, 1):
            wheel(m, x, .5, s * 1.0, .5, .5, s, (.9, .9, .92), 12)
    m.hit(-8.2, 8.6, -1.3, 1.3, 4)
    return m


def grill():
    """a kettle grill smoking, a cool box, folding chairs round it"""
    m = M('grill')
    m.lathe((0, .75, 0), [(.12, -.2), (.34, -.05), (.36, .08)], 10, 'paint', (.10, .10, .11))
    m.lathe((0, .85, 0), [(.33, 0), (.33, .02), (0, .02)], 10, 'paint', (.55, .22, .10))
    with m.push((-.34, 1.05, 0), (.5, .86, 0), (-.86, .5, 0)):
        m.lathe((0, 0, 0), [(.36, 0), (.28, .18), (0, .26)], 10, 'paint', (.75, .10, .08))
    for a in (0.3, 2.4, 4.5):
        m.tube((.2 * math.cos(a), .62, .2 * math.sin(a)), (.36 * math.cos(a), 0, .36 * math.sin(a)), .016, 'paint', GREY, 4)
    for a in (.8, 2.0, 3.6, 5.2):
        with m.yaw((1.9 * math.cos(a), 0, 1.9 * math.sin(a)), math.degrees(a) + 90):
            m.box(-.26, .26, .40, .44, -.25, .25, 'canvas', (.15, .35, .65) if a < 3 else (.75, .15, .12), '')
            m.box(-.26, .26, .44, .95, -.29, -.25, 'canvas', (.15, .35, .65) if a < 3 else (.75, .15, .12), '')
            for x in (-.24, .24):
                m.tube((x, 0, -.24), (x, .42, .24), .014, 'paint', GREY, 3)
                m.tube((x, 0, .24), (x, .42, -.24), .014, 'paint', GREY, 3)
    m.box(-1.4, -.8, 0, .4, .9, 1.3, 'paint', (.85, .12, .1), 'd')
    m.box(-1.42, -.78, .4, .48, .88, 1.32, 'paint', (1.25, 1.25, 1.2), 'd')
    m.smoke(0, 1.0, 0)
    return m


def foodstand():
    """a burger trailer, its flap up, lights along it"""
    m = M('foodstand')
    with m.painted():
        m.box(-2.6, 2.6, .55, 1.25, -1.1, 1.1, 'paint', BODY, 'd')
        m.box(-2.6, 2.6, 2.35, 2.8, -1.1, 1.1, 'paint', BODY, '')
        m.box(-2.6, -2.2, 1.25, 2.35, -1.1, 1.1, 'paint', BODY, 'ud')
        m.box(2.2, 2.6, 1.25, 2.35, -1.1, 1.1, 'paint', BODY, 'ud')
        m.box(-2.2, 2.2, 1.25, 2.35, -1.1, -1.0, 'paint', BODY, 'ud')
    m.box(-2.3, 2.3, 1.2, 1.28, .7, 1.45, 'paint', CHROME, '')
    with m.lit(.8):
        m.poly([(-2.2, 1.25, -.98), (2.2, 1.25, -.98), (2.2, 2.35, -.98), (-2.2, 2.35, -.98)], 'paint', (1.0, .9, .7))
        m.box(-1.6, 1.4, 1.28, 1.75, -.9, -.4, 'paint', (.6, .6, .62), 'd')
    n = 8
    for i in range(n):
        a, b = -2.4 + 4.8 * i / n, -2.4 + 4.8 * (i + 1) / n
        c = (.85, .14, .10) if i % 2 else (1.25, 1.22, 1.15)
        m.both([(a, 2.55, 2.5), (b, 2.55, 2.5), (b, 2.8, 1.1), (a, 2.8, 1.1)], 'canvas', c)
        m.both([(a, 2.35, 2.5), (b, 2.35, 2.5), (b, 2.55, 2.5), (a, 2.55, 2.5)], 'canvas', c)
    for x in (-2.3, 2.3):
        m.tube((x, 1.2, 1.1), (x, 2.5, 2.45), .02, 'paint', CHROME, 4)
    m.sign2(0, 2.85, .8, 2.6, .6, 'cafe', frame=(.2, .2, .2))
    for s in (-1, 1):
        wheel(m, 0, .33, s * 1.05, .33, .2, s, (.7, .7, .72), 12)
    m.tube((2.6, .6, 0), (3.6, .55, 0), .05, 'paint', DK, 5)
    m.lamp((-1.5, 2.25, 1.0), .07)
    m.lamp((1.5, 2.25, 1.0), .07, light=False)
    m.smoke(1.6, 2.9, -.6)
    m.hit(-2.6, 2.6, -1.1, 1.4, 2.8)
    return m


def loos():
    """five blue cabins in a row"""
    m = M('loos')
    for i in range(5):
        x = -2.6 + i * 1.3
        c = (.16, .36, .62) if i % 2 else (.18, .42, .68)
        m.box(x - .56, x + .56, 0, 2.15, -.58, .58, 'paint', c, 'd')
        m.lathe((x, 2.15, 0), [(.8, 0), (.66, .12), (0, .22)], 4, 'paint', (1.15, 1.18, 1.2), False, math.pi / 4)
        m.box(x - .42, x + .42, .12, 2.0, .58, .61, 'paint', mul(c, 1.25), 'b')
        with m.near():
            m.box(x + .28, x + .36, 1.0, 1.12, .61, .64, 'paint', (.8, .1, .08) if i == 2 else (.1, .6, .25), 'b')
    m.hit(-3.2, 3.2, -.6, .6, 2.3)
    return m


ALL = {'farmhouse_a': lambda: farmhouse(0), 'farmhouse_b': lambda: farmhouse(1), 'motorhome_a': lambda: motorhome(0), 'motorhome_b': lambda: motorhome(1)}
ALL.update({'mas_%s' % 'abcdef'[i]: (lambda i=i: mas(i)) for i in range(6)})
ALL.update({'heap_%s' % 'abc'[i]: (lambda i=i: heaps(i)) for i in range(3)})
ALL.update({f.__name__: f for f in (barnbig, dutchbarn, silos, church, windmill, clubhouse, marquee, clubcar, trailer, bunting, belfry, fountain, chateau, winery, casks, grapecart, crusher, digger, dumper, shovel, sitehut, hauler,
                                    grill, foodstand, loos)})

if __name__ == '__main__':
    for k, f in ALL.items():
        if not sys.argv[1:] or k in sys.argv[1:]:
            f().save()

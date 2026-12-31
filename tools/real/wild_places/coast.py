"""coast.py (v8.3): the coast of the walled tracks: the lighthouse, harbour walls, boats, nets and pots, the coast guard's hut (cliffs, bay);
parasols, bathers on their towels, huts, the life guards' tower, ice-cream van, volleyball, kites (beach); cafe tables, a bus shelter, a steel barrier.
What floats has its zero at the waterline; village_moves.gd rocks it (kinds.json: "float").
   /opt/bpyenv/bin/python tools/real/wild_places/coast.py [name ...]        (then pack.gd)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, mix  # noqa: E402,F401
from houses import FOOT, WHITE, front, roof_z, shell, spread  # noqa: E402
from marks import circle, wheel  # noqa: E402
from vehicles import BODY, CHROME, DK, GREY, bumper, cabin, glass, hull, lamps, wheels  # noqa: E402
from country import ASH, OCHRE, WHITEWASH  # noqa: E402,F401

mul = K.mul
RED, WH = (.80, .10, .08), (1.22, 1.22, 1.18)
SKIN = [(1.35, 1.02, .82), (1.15, .82, .62), (.72, .48, .34), (1.42, 1.10, .92)]
HAIR = [(.12, .08, .06), (.35, .22, .12), (1.0, .78, .42), (.08, .06, .05)]


# ---- the lighthouse ------------------------------------------------------------------------------------------------------------
def lighttower():
    """a tall lighthouse, white with three red bands, 36 m; the keeper's house and store in a walled yard"""
    m = M('lighttower')
    H, n = 30.0, 24
    f = lambda y: 4.3 - 2.0 * (y / H) ** .72  # noqa: E731
    m.lathe((0, 0, 0), [(5.4, FOOT), (5.4, .9), (4.9, 1.1), (4.7, 1.1)], n, 'fieldstone', (1.1, 1.08, 1.02), False)
    ys = [1.1, 6.6, 11.2, 15.8, 20.4, 25.0, H]
    for i, (a, b) in enumerate(zip(ys, ys[1:])):
        c = RED if i % 2 else WHITEWASH
        m.lathe((0, 0, 0), [(f(a), a), (f((a + b) / 2), (a + b) / 2), (f(b), b)], n, 'plaster', mul(c, 1.0))
    r1 = f(H)
    m.lathe((0, H, 0), [(r1, -.8), (r1 + .5, -.2), (r1 + 1.2, .1), (r1 + 1.2, .35), (1.7, .35)], n, 'paint', WH, False)
    m.railing(circle(r1 + 1.1, n), H + .35, 1.1, 'bars', (1.2, 1.2, 1.15), True)
    m.lathe((0, H + .35, 0), [(1.65, 0), (1.65, 1.2), (1.75, 1.25)], 16, 'paint', RED, False)
    P, h, y = circle(1.6, 12), 2.5, H + 1.6
    for i in range(12):
        a, b = P[i], P[(i + 1) % 12]
        m.poly([(a[0], y, a[1]), (b[0], y, b[1]), (b[0], y + h, b[1]), (a[0], y + h, a[1])], 'paint', (.8, .9, .95), mat='glass')
        m.tube((a[0], y, a[1]), (b[0] * .5 + a[0] * .5, y + h, b[1] * .5 + a[1] * .5), .045, 'paint', WH, 4)
        m.tube((b[0], y, b[1]), (b[0] * .5 + a[0] * .5, y + h, b[1] * .5 + a[1] * .5), .045, 'paint', WH, 4)
    with m.push((0, y + 1.25, 0)):
        for k in range(8):
            a, b = k * math.pi / 4, (k + 1) * math.pi / 4
            m.poly([(.6 * math.cos(b), -.8, .6 * math.sin(b)), (.6 * math.cos(a), -.8, .6 * math.sin(a)), (.6 * math.cos(a), .8, .6 * math.sin(a)), (.6 * math.cos(b), .8, .6 * math.sin(b))], 'paint', (1.9, 1.75, 1.3), mat='glow')
    m.lathe((0, y + h, 0), [(1.95, 0), (1.8, .3), (1.0, 1.15), (.3, 1.6), (.3, 1.9), (0, 2.1)], 16, 'paint', RED)
    m.tube((0, y + h + 2.0, 0), (0, y + h + 3.6, 0), .04, 'paint', DK, 4)
    m.info['beam'] = [[0, round(y + 1.25, 2), 0]]
    for i, yy in enumerate((4.6, 10.2, 16.0, 21.6, 26.4)):
        a = .5 + i * 1.5
        with m.push((f(yy) * math.sin(a), yy, f(yy) * math.cos(a)), (math.cos(a), 0, -math.sin(a))):
            m.box(-.5, .5, -.85, .85, -.4, .07, *ASH, 'b')
            m.poly([(-.34, -.7, .08), (.34, -.7, .08), (.34, .7, .08), (-.34, .7, .08)], 'win', WHITE, [(.503, .497), (.997, .497), (.997, .003), (.503, .003)])
    with m.push((0, 1.1, 4.2)):
        m.box(-.95, .95, -.3, 2.9, -.8, .35, *ASH, 'db')
        m.poly([(-.6, 0, .36), (.6, 0, .36), (.6, 2.3, .36), (-.6, 2.3, .36)], 'boards', RED)
    m.steps(-1.2, 1.2, 4.6, 1.1, 4, .35, 'ashlar', (1.2, 1.15, 1.1))
    m.hit_round(0, 0, 5.4, 30)
    wh, sl = ('plaster', WHITEWASH), ('slate', (.80, .82, .88))
    win = dict(v=.95, w=1.0, h=1.35, frame=WHITE, cell=1, dep=.22, trim=('plaster', (.25, .26, .28), .14))
    door = dict(v=0, w=1.05, h=2.1, kind='door', leaf=('boards', RED), frame=WHITE, dep=.22, trim=('plaster', (.25, .26, .28), .14))
    for (x, z, L, D, k) in ((13.2, -1.5, 13.0, 6.4, 5), (-11.5, -4.0, 7.0, 5.0, 3)):                        # house and store
        with m.push((x, 0, z)):
            y1 = shell(m, L, D, [(3.0, *wh)], {(0, 'f'): front(L, k, k // 2, win, door), (0, 'b'): spread(L, k - 1, None, **win), (0, 'r'): spread(D, 1, None, **win), (0, 'l'): spread(D, 1, None, **win)}, ('plaster', (.26, .27, .29)), y0=.4,
                       gable=(2.5, *wh, 'x', []))
            m.gable(L, D, y1, 2.5, .2, .06, *sl, th=.12, edge=(sl[0], mul(sl[1], .8)), ridge=(sl[0], mul(sl[1], .75)), gutter=(1.1, 1.1, 1.05))
            for s in (-1, 1) if k == 5 else (1,):
                m.chimney(s * (L / 2 - .5), 0, y1 + 1.6, y1 + 3.5, .8, .9, *wh, cap='', pots=2)
            m.lamp((.9 + (.2 if k == 5 else 0), 2.5, D / 2 + .2))
    Y = [(-16.5, 7.5), (-3.0, 7.5)], [(3.0, 7.5), (21.5, 7.5), (21.5, -7.5), (-16.5, -7.5), (-16.5, 7.5)]    # the yard's wall
    for line in Y:
        m.sweep(line, 0, [(.22, FOOT), (.22, 1.05), (.28, 1.08), (.0, 1.28), (-.28, 1.08), (-.22, 1.05), (-.22, FOOT)], 'plaster', mul(WHITEWASH, .97), False)
    for x in (-3.0, 3.0):
        m.box(x - .4, x + .4, FOOT, 1.6, 7.1, 7.9, 'plaster', WHITEWASH, 'd')
        m.lathe((x, 1.6, 7.5), [(.5, 0), (0, .5)], 4, 'plaster', RED, False, math.pi / 4)
    m.tube((-7.5, 0, 4.5), (-7.5, 9.5, 4.5), .07, 'paint', WH, 6, .04)
    m.tube((-9.2, 6.6, 4.5), (-5.8, 6.6, 4.5), .04, 'paint', WH, 5)
    return m


def coasthut():
    """the coast guard's look-out: a low white house with a glazed corner, mast and signals"""
    m = M('coasthut')
    wh = ('plaster', WHITEWASH)
    win = dict(v=1.0, w=1.3, h=1.1, frame=WHITE, cell=1, dep=.15)
    y = shell(m, 7.5, 5.0, [(2.8, *wh)], {(0, 'f'): [dict(win, u=1.6), dict(u=3.9, v=0, w=1.0, h=2.1, kind='door', leaf=('boards', (.16, .34, .62)), frame=WHITE, dep=.15), dict(win, u=6.0)], (0, 'l'): [dict(win, u=2.5)], (0, 'b'): spread(7.5, 2, None, **win)}, ('fieldstone', W), y0=.35)
    m.box(-3.95, 3.95, y, y + .22, -2.7, 2.7, 'concrete', (1.2, 1.2, 1.15), '')
    m.box(-1.0, 3.6, y + .2, y + 1.0, -2.3, 2.3, *wh, 'd')
    for a, b in (((-1.0, 2.3), (3.6, 2.3)), ((3.6, 2.3), (3.6, -2.3)), ((3.6, -2.3), (-1.0, -2.3)), ((-1.0, -2.3), (-1.0, 2.3))):
        with m.wall(a, b, y + 1.0):
            m.poly([(0, 0, -.05), (m.L, 0, -.05), (m.L, 1.3, .12), (0, 1.3, .12)], 'win', (.35, .38, .4), [(.005, .495), (.495, .495), (.495, .005), (.005, .005)])
            for i in range(4):
                u = m.L * i / 3
                m.box(u - .05, u + .05, 0, 1.3, -.05, .16, 'paint', WH, 'bud')
    m.box(-1.4, 4.0, y + 2.3, y + 2.5, -2.7, 2.7, 'concrete', (1.2, 1.2, 1.15), '')
    m.tube((-2.6, y, -1.2), (-2.6, y + 8.5, -1.2), .06, 'paint', WH, 6, .03)
    m.tube((-4.2, y + 5.6, -1.2), (-1.0, y + 5.6, -1.2), .035, 'paint', WH, 4)
    m.lathe((2.9, y + 2.5, -1.6), [(.12, 0), (.12, 1.2), (.9, 1.3), (.9, 1.5), (0, 1.7)], 10, 'paint', WH)
    with m.near():
        for i, c in enumerate(((1.2, .9, .15), RED, (.15, .3, .75))):
            m.both([(-3.9 + i * .1, y + 4.6 - i * .75, -1.2), (-2.9 + i * .1, y + 4.5 - i * .75, -1.1), (-2.9 + i * .1, y + 5.1 - i * .75, -1.1), (-3.9 + i * .1, y + 5.2 - i * .75, -1.2)], 'canvas', c)
        m.lathe((-3.0, 1.3, 2.62), [(.38, -.05), (.42, 0), (.38, .05)], 12, 'paint', RED) if False else None
    m.hit(-3.8, 3.8, -2.5, 2.5, 6)
    return m


def quay(k):
    """a piece of a harbour wall, 10 m long, 6 m wide, its zero at the water: 0 plain, 1 with a ladder and tyres, 2 the round head with its light,
    3 plain and without a parapet (along the shore)"""
    m = M('quay_%s' % 'abcd'[k], k)
    st, cap = ('ashlar', (1.25, 1.18, 1.05)), ('ashlar', (1.4, 1.34, 1.22))
    X, Z, H = 5.0, 3.0, 2.3
    wet = ('ashlar', (.55, .58, .48))
    if k != 2:
        for s in (-1, 1):
            q = [(-X, .55, s * (Z + .1)), (X, .55, s * (Z + .1)), (X, H, s * Z), (-X, H, s * Z)]
            m.poly(q if s > 0 else q[::-1], *st)
            q = [(-X, -7, s * (Z + .9)), (X, -7, s * (Z + .9)), (X, .55, s * (Z + .1)), (-X, .55, s * (Z + .1))]
            m.poly(q if s > 0 else q[::-1], *wet)
        m.poly([(-X, H, Z), (X, H, Z), (X, H, -Z), (-X, H, -Z)], 'slabs', (1.35, 1.3, 1.2))
        if k < 3:                                            # the parapet towards the sea
            m.box(-X, X, H, H + 1.15, -Z, -Z + .8, *cap, 'd')
        for s in (-1, 1):
            q = [(s * X, -7, Z + .9), (s * X, -7, -Z - .9), (s * X, H, -Z), (s * X, H, Z)]
            m.poly(q if s > 0 else q[::-1], *st)
        m.box(-X, X, H, H + .16, Z - .45, Z + .06, *cap, 'd')
        for x in (-2.6, 2.6):                                                # bollards
            m.lathe((x, H + .1, Z - .9), [(.2, 0), (.16, .35), (.26, .45), (.24, .58), (0, .62)], 8, 'paint', (.12, .12, .13))
        if k == 1:
            for x in (-.25, .25):
                m.tube((x, -1.0, Z + .3), (x, H + .7, Z + .12), .035, 'rust', W, 4)
            with m.near():
                for i in range(9):
                    m.tube((-.25, -.6 + i * .33, Z + .27 - i * .016), (.25, -.6 + i * .33, Z + .27 - i * .016), .025, 'rust', W, 4)
            for x in (-3.8, 3.8):
                with m.push((x, 1.1, Z + .2), (1, 0, 0), (0, 0, 1)):
                    m.lathe((0, 0, 0), [(.28, -.1), (.46, -.08), (.5, 0), (.46, .1), (.28, .1)], 10, 'paint', (.08, .08, .085))
    else:
        m.lathe((0, 0, 0), [(6.2, -7), (5.2, .55)], 14, *wet, False)
        m.lathe((0, 0, 0), [(5.2, .55), (5.0, H), (4.2, H)], 14, *st, False)
        m.flat(circle(5.0, 14), H, 'slabs', (1.35, 1.3, 1.2))
        m.lathe((0, H, 0), [(1.5, 0), (1.5, .5), (1.0, .55), (.85, 4.6), (1.25, 4.8), (1.25, 5.0)], 12, 'plaster', (.20, .62, .36), False)
        m.railing(circle(1.15, 10), H + 5.0, .8, 'bars', WH, True)
        m.lathe((0, H + 5.0, 0), [(.5, 0), (.5, .9), (.62, .95), (0, 1.4)], 8, 'paint', (.25, .7, .42), False)
        m.info['light'] = [[0, H + 5.6, 0]]
        for a in range(5):
            t = 2 * math.pi * a / 5
            m.lathe((4.2 * math.cos(t), H, 4.2 * math.sin(t)), [(.2, 0), (.16, .35), (.26, .45), (0, .6)], 8, 'paint', (.12, .12, .13))
    m.info['len'] = 10.0
    return m


# ---- boats, afloat ---------------------------------------------------------------------------------------------------------------
def shipshape(m, L, B, bow, stern, draft, tint=BODY, deck=(.95, .75, .55), stripe=None, layer='paint', boot=(.35, .10, .08)):
    """a decked hull: stations from the stern to the bow; painted topsides, a red bottom, a rubbing strake, the deck; returns the gunwale's line"""
    S = [(-.50, .74, stern), (-.30, .95, stern * .94), (0.0, 1.0, stern * .92), (.22, .88, stern * .97 * .85 + bow * .15), (.40, .50, stern * .4 + bow * .6), (.50, .03, bow)]
    top, wl, kl = [], [], []
    for x, w, g in S:
        rake = .05 * L if x > .45 else 0
        top.append((x * L + rake, g, w * B / 2))
        wl.append((x * L, .10, w * B / 2 * (.90 if x < .45 else .6)))
        kl.append((x * L * .94, -draft, w * B / 2 * .35))
    for s in (-1, 1):
        for a, b, t, ly in ((wl, top, tint, layer), (kl, wl, boot, 'paint')):
            for i in range(len(S) - 1):
                q = [(*a[i][:2], s * a[i][2]), (*a[i + 1][:2], s * a[i + 1][2]), (*b[i + 1][:2], s * b[i + 1][2]), (*b[i][:2], s * b[i][2])]
                n = [K.norm((.25 * (p[0] / L), -.12, s)) for p in q]
                m.poly(q if s > 0 else q[::-1], ly, t, None, n if s > 0 else n[::-1], paint=1.0 if t is tint else 0.0)
        for i in range(len(S) - 1):                          # bulwark's cap
            a, b = top[i], top[i + 1]
            m.beam((a[0], a[1], s * a[2]), (b[0], b[1], s * b[2]), .10, .07, 'beam', stripe or (1.2, 1.15, 1.05), ends=False)
    a, b, c = top[0], wl[0], kl[0]                           # the transom
    m.poly([(a[0], a[1], -a[2]), (b[0], b[1], -b[2]), (b[0], b[1], b[2]), (a[0], a[1], a[2])], layer, tint, paint=1.0)
    m.poly([(b[0], b[1], -b[2]), (c[0], c[1], -c[2]), (c[0], c[1], c[2]), (b[0], b[1], b[2])], 'paint', boot)
    y = min(g for _, _, g in S) - .28
    m.flat([(p[0] * .985, p[2] * .96) for p in top] + [(p[0] * .985, -p[2] * .96) for p in top[::-1]], y, 'boards', deck) if False else None
    for i in range(len(S) - 1):
        a, b = top[i], top[i + 1]
        m.poly([(a[0], y, a[2] * .97), (b[0], y, b[2] * .97), (b[0], y, -b[2] * .97), (a[0], y, -a[2] * .97)], 'boards', deck)
        for s in (-1, 1):
            q = [(a[0], y, s * a[2] * .97), (a[0], a[1], s * a[2] * .97), (b[0], b[1], s * b[2] * .97), (b[0], y, s * b[2] * .97)]
            m.poly(q if s > 0 else q[::-1], 'paint', (1.1, 1.1, 1.05))
    return top, y


def trawler(v):
    """an inshore fishing boat with its wheelhouse forward, gantry and winch aft (1: smaller, wheelhouse aft)"""
    m = M('trawler_%s' % 'ab'[v], v)
    L, B = [(13.0, 4.3), (8.6, 3.1)][v]
    top, y = shipshape(m, L, B, [2.9, 2.0][v], [1.55, 1.1][v], .7)
    x0, x1, w, h = [(.6, 3.7, 1.25, 2.4), (-2.6, -.6, .95, 1.95)][v]
    cr = (1.24, 1.24, 1.2)
    m.box(x0, x1, y, y + h * .52, -w, w, 'paint', cr, 'd')
    cabin(m, (x0, x1, w, y + h * .52), (x0 + .1, x1 - .05, w * .94, y + h), cr, 'flrb', .10, (.5,), .08, (.85, .30, .16))
    m.box(x0 - .1, x1 + .3, y + h + .05, y + h + .13, -w - .1, w + .1, 'paint', cr, '')
    mx = (x0 + x1) / 2
    m.tube((mx, y + h, 0), (mx, y + h + [4.2, 2.8][v], 0), .06, 'paint', cr, 6)
    m.box(mx - .1, mx + .1, y + h + 1.1, y + h + 1.2, -.7, .7, 'paint', cr, '')
    m.lathe((mx + .7, y + h + .1, .3), [(.10, 0), (.10, .6), (.45, .62), (.45, .78), (0, .82)], 8, 'paint', cr)
    t = y + h + [4.0, 2.6][v]
    m.tube((mx, t, 0), (L * .52, [2.9, 2.0][v], 0), .014, 'paint', DK, 3)
    if v == 0:                                               # the gantry over the stern, net drum, ramp
        for s in (-1, 1):
            m.tube((-5.6, y, s * 1.5), (-5.6, y + 3.4, s * 1.2), .08, 'paint', (.95, .75, .15), 6)
        m.tube((-5.6, y + 3.4, -1.3), (-5.6, y + 3.4, 1.3), .08, 'paint', (.95, .75, .15), 6)
        m.tube((-5.6, y + 3.3, 0), (mx, t, 0), .018, 'paint', DK, 3)
        with m.push((-3.9, y + .75, 0), (1, 0, 0), (0, 0, 1)):
            m.lathe((0, -1.0, 0), [(.7, 0), (.7, .06), (.5, .1), (.55, 1.0), (.5, 1.9), (.7, 1.94), (.7, 2.0)], 10, 'thatch', (.30, .62, .50))
        m.beam((mx - .5, y + h + 1.0, 0), (-3.2, y + h + 2.6, .2), .10, .10, 'paint', (.95, .75, .15))
    else:
        m.lathe((1.4, y, 0), [(.8, 0), (.7, .3), (.3, .5), (0, .55)], 8, 'thatch', (.75, .42, .2))
        m.box(.2, .9, y, y + .5, .2, .9, 'boards', (.4, .7, .8), 'd')
    with m.near():
        for i in range(6):                                   # fish boxes, fenders
            x = [-2.6, .0][v] + (i % 3) * .55
            m.box(x, x + .5, y + (i // 3) * .28, y + (i // 3) * .28 + .25, -B * .32, -B * .32 + .7, 'paint', [(1.2, .85, .1), (.2, .45, .8), (1.1, 1.1, 1.05)][i % 3], 'd')
        for s in (-1, 1):
            for x in (-L * .3, -L * .05, L * .18):
                m.lathe((x, .45, s * (B / 2 + .02)), [(.05, 0), (.13, .1), (.13, .5), (.05, .62)], 6, 'paint', (1.2, .45, .15))
    m.hit(-L / 2, L / 2, -B / 2, B / 2, 4)
    m.info['float'] = 1.0
    m.info['far'] = 1200.0
    return m


def coble():
    """a small open boat on its mooring, an outboard at the stern"""
    m = M('coble')
    top, y = shipshape(m, 5.0, 1.9, 1.05, .62, .25, deck=(.85, .7, .52), boot=(.2, .3, .45))
    for x in (-1.3, .1, 1.3):
        m.box(x - .14, x + .14, y + .22, y + .27, -.8, .8, 'boards', (1.1, .9, .65), '')
    m.box(-2.75, -2.45, .35, 1.15, -.16, .16, 'paint', (.14, .15, .17), '')
    m.lathe((1.8, y, 0), [(.25, 0), (.3, .15), (0, .3)], 7, 'canvas', (1.0, .6, .2))
    m.info['float'] = 1.6
    return m


def yacht(v):
    """a sailing boat, 0: under sail, heeling a little, 1: at anchor, its sails furled under a blue cover"""
    m = M('yacht_%s' % 'ab'[v], v)
    ctx = m.push((0, 0, 0), (1, 0, 0), (0, math.cos(.16), math.sin(.16))) if v == 0 else m.push((0, 0, 0))
    with ctx:
        top, y = shipshape(m, 10.0, 3.0, 1.5, 1.05, .5, (1.25, 1.25, 1.22), (.95, .78, .58), (.95, .72, .5), boot=(.10, .16, .35))
        m.box(-1.8, 2.2, y, y + .75, -.85, .85, 'paint', (1.25, 1.25, 1.22), 'd')
        m.box(-1.6, 1.9, y + .3, y + .55, -.87, .87, 'paint', (.10, .11, .13), 'ud')
        m.tube((1.0, y, 0), (1.0, 13.2, 0), .07, 'paint', (1.2, 1.2, 1.2), 6, .05)
        m.tube((1.0, 2.2, 0), (-3.6, 2.1, .0 if v else .5), .06, 'paint', (1.2, 1.2, 1.2), 6)
        for q in ((5.2, 1.5, 0), (-4.9, 1.1, 0), (1.0, 1.1, 1.45), (1.0, 1.1, -1.45)):
            m.tube((1.0, 13.0, 0), q, .012, 'paint', (.7, .7, .7), 3)
        if v == 0:
            def sail(P0, P1, P2, belly, tint):
                """a triangle foot-luff-peak, swollen to leeward"""
                n = 6
                pt = lambda a, b: tuple(P0[i] * (1 - a - b) + P1[i] * a + P2[i] * b + (belly * 6.5 * a * (1 - a - b) + belly * 1.2 * a * b if i == 2 else 0) for i in range(3))  # noqa: E731
                for i in range(n):
                    for j in range(n - i):
                        a, b, k = i / n, j / n, 1 / n
                        m.both([pt(a, b), pt(a + k, b), pt(a, b + k)], 'canvas', tint)
                        if j < n - i - 1:
                            m.both([pt(a + k, b), pt(a + k, b + k), pt(a, b + k)], 'canvas', tint)
            sail((-3.5, 2.3, .5), (.95, 2.4, 0), (.98, 12.8, 0), .55, (1.42, 1.41, 1.36))
            sail((.4, 1.9, .75), (5.0, 1.6, 0), (1.15, 11.6, 0), .55, (1.42, 1.41, 1.36))
        else:
            m.lathe((0, 0, 0), [(.01, 0), (.01, .01)], 3, 'canvas') if False else m.tube((.9, 2.38, 0), (-3.5, 2.28, 0), .19, 'canvas', (.12, .22, .5), 7, .12)
            m.tube((4.9, 1.7, 0), (1.2, 11.8, 0), .06, 'canvas', (1.2, 1.2, 1.15), 5)
    m.info['float'] = .7
    return m


def dinghy(v):
    """a small sailing boat drawn up on the sand, 0: its bright sail set, 1: a windsurfer's board and sail"""
    m = M('dinghy_%s' % 'ab'[v], v)
    if v == 0:
        with m.painted():
            hull(m, [(-1.9, .55, .10, .50), (-1.0, .72, .04, .48), (.4, .70, .04, .50), (1.4, .42, .08, .56), (1.95, .06, .3, .62)], shape=((.35, 0), (.8, .2), (1.0, .7), (1.0, 1.0)))
        m.box(-1.6, .9, .49, .52, -.5, .5, 'paint', (.7, .72, .75), 'd')
    else:
        m.lathe((0, .08, 0), [(.01, 0), (.34, .04), (.36, .08), (0, .1)], 10, 'paint', (1.25, 1.2, .5), True, 0, 3.8)
    mast = .7 if v == 0 else .15
    H = 5.4 if v == 0 else 4.5
    m.tube((mast, .4, 0), (mast - .1, H, 0), .03, 'paint', (.9, .9, .9), 5)
    n = 6
    for i in range(n):                                       # the sail in bands of two colours
        a, b = i / n, (i + 1) / n
        P = lambda t, u: (mast - .1 * t - (2.5 if v == 0 else 1.7) * u * (1 - t) ** .75, .95 + (H - 1.0) * t, .35 * u * (1 - t))  # noqa: E731
        with m.painted(1.0 if i % 2 else 0.0):
            c = W if i % 2 else (1.3, 1.28, 1.22)
            m.both([P(a, 1), P(a, 0), P(b, 0), P(b, 1)] if i < n - 1 else [P(a, 1), P(a, 0), P(b, 0)], 'canvas', c)
    m.hit(-1.9, 1.9, -.7, .7, 1)
    if v:
        m.info['float'] = 1.4
    return m


def gear(k):
    """what lies on the quay. 0: lobster pots in a stack, ropes and buoys; 1: heaps of nets with their floats; 2: fish boxes and a hand cart"""
    m = M(['potstack', 'nets', 'fishboxes'][k], k)
    r = m.r
    if k == 0:
        for i in range(11):
            j = 0 if i < 5 else (1 if i < 9 else 2)
            x = -1.7 + (i if j == 0 else (i - 5 + .4 if j == 1 else i - 9 + 1.4)) * .82
            z, y = r.uniform(-.08, .08), j * .42
            c = [(.30, .62, .50), (.85, .45, .15), (.25, .40, .70)][i % 3]
            m.box(x - .36, x + .36, y, y + .05, z - .28, z + .28, 'boards', (.8, .65, .5), '')
            A = [(.28 * math.cos(math.pi * q / 5), .4 * math.sin(math.pi * q / 5)) for q in range(6)]
            for (a, b), (c2, d) in zip(A, A[1:]):
                m.both([(x - .36, y + b, z + a), (x + .36, y + b, z + a), (x + .36, y + d, z + c2), (x - .36, y + d, z + c2)], 'boards', c, [(0, .498), (.5, .498), (.5, .376), (0, .376)], mat='cut')
            with m.near():
                for u in (-.34, 0, .34):
                    for (a, b), (c2, d) in zip(A, A[1:]):
                        m.tube((x + u, y + b, z + a), (x + u, y + d, z + c2), .016, 'beam', (.9, .75, .55), 3)
            m.poly([(x - .30, y + .06, z + .2), (x + .30, y + .06, z + .2), (x + .30, y + .3, z), (x - .30, y + .3, z)], 'thatch', mul(c, .5))
        for i in range(3):
            m.lathe((1.9 + .35 * i, 0, .7 - .2 * i), [(.05, 0), (.18, .1), (.18, .28), (0, .42)], 8, 'paint', [(1.3, .35, .1), (1.3, 1.2, .3), (.9, .1, .1)][i])
    elif k == 1:
        for x, z, R, c in ((-1.2, 0, 1.3, (.28, .60, .52)), (1.0, .4, 1.1, (.95, .52, .18)), (.3, -1.0, .9, (.25, .42, .60))):
            m.lathe((x, 0, z), [(R, 0), (R * .85, .22), (R * .5, .42), (0, .55)], 9, 'thatch', c)
            for i in range(8):
                a = r.uniform(0, 6.3)
                m.lathe((x + R * .8 * math.cos(a), .2 + r.uniform(0, .15), z + R * .8 * math.sin(a)), [(0, -.08), (.09, 0), (0, .08)], 6, 'paint', (1.3, .55, .12) if i % 2 else (1.25, 1.2, .9))
    else:
        for i in range(12):
            x, y, z = -1.2 + (i % 4) * .82, (i // 4) * .3, r.uniform(-.05, .05)
            m.box(x - .38, x + .38, y, y + .27, z - .25, z + .25, 'paint', [(.2, .45, .8), (1.2, .85, .1), (1.2, 1.2, 1.15), (.8, .2, .15)][(i * 7 // 3) % 4], 'd')
    return m


# ---- the beach ---------------------------------------------------------------------------------------------------------------------
def lying(m, x, y, z, turn, skin, suit, hair, prone=False, woman=True):
    """somebody lying in the sun, his head to +x of the frame; simple: about 150 triangles"""
    with m.yaw((x, y, z), turn):
        k = 1.0 if woman else 1.08
        S = [(-.05, .15, .10), (.12, .17, .11), (.30, .13, .09), (.50, .18, .11), (.60, .15, .09)]
        rings = [[(q * k, .11 + h * math.sin(2 * math.pi * j / 6), w * math.cos(2 * math.pi * j / 6)) for j in range(6)] for q, w, h in S]
        m.loft(rings[:3], 'canvas' if not woman else 'plaster', suit if not woman else skin)
        m.loft(rings[2:], 'canvas' if woman else 'plaster', suit if woman else skin)
        m.poly(rings[-1], 'plaster', skin)
        m.loft([[(q * k, .11 + h * 1.04 * math.sin(2 * math.pi * j / 6), w * 1.04 * math.cos(2 * math.pi * j / 6)) for j in range(6)] for q, w, h in ((-.08, .14, .10), (.14, .175, .115))], 'canvas', suit)
        m.lathe((.80 * k, .03, 0), [(0, 0), (.09, .05), (.10, .12), (.07, .2), (0, .23)], 7, 'plaster', skin)
        m.lathe((.85 * k, .03, 0), [(0, 0), (.10, .05), (.11, .13), (.08, .21), (0, .24)], 7, 'plaster', hair)
        for s in (-1, 1):
            m.tube((-.02, .1, s * .09), (-.45 * k, .12 if s > 0 or prone else .32, s * .11), .075, 'plaster', skin, 5, .05)
            m.tube((-.45 * k, .12 if s > 0 or prone else .32, s * .11), (-.88 * k, .06, s * .12), .05, 'plaster', skin, 5, .035)
            m.tube((.56 * k, .1, s * .2), (.36, .07, s * .36), .04, 'plaster', skin, 4, .032)
            m.tube((.36, .07, s * .36), (.60 if prone else .1, .07, s * (.22 if prone else .30)), .032, 'plaster', skin, 4, .025)


def towel(m, x, z, turn, c, band=None, L=1.9, w=.95):
    with m.yaw((x, 0, z), turn):
        m.poly([(-L / 2, .03, w / 2), (L / 2, .03, w / 2), (L / 2, .03, -w / 2), (-L / 2, .03, -w / 2)], 'canvas', c)
        if band:
            for a in (-.6, 0, .6):
                m.poly([(a - .12, .035, w / 2), (a + .12, .035, w / 2), (a + .12, .035, -w / 2), (a - .12, .035, -w / 2)], 'canvas', band)


def shade(m, x, z, tilt=.18, a0=0.0, r=1.25, h=2.15, second=(1.3, 1.28, 1.2)):
    """a parasol, its panels in the thing's colour and white by turns"""
    with m.push((x, 0, z), (math.cos(tilt), math.sin(tilt), 0), (-math.sin(tilt), math.cos(tilt), 0)):
        m.tube((0, -.3, 0), (0, h + .12, 0), .022, 'paint', (1.2, 1.2, 1.15), 5)
        n = 8
        P = [(r * math.cos(a0 - 2 * math.pi * j / n), r * math.sin(a0 - 2 * math.pi * j / n)) for j in range(n)]
        Q = [(p[0] * .55, p[1] * .55) for p in P]
        for j in range(n):
            i = (j + 1) % n
            with m.painted(1.0 if j % 2 else 0.0):
                c = W if j % 2 else second
                m.both([(P[j][0], h - .42, P[j][1]), (P[i][0], h - .42, P[i][1]), (Q[i][0], h - .12, Q[i][1]), (Q[j][0], h - .12, Q[j][1])], 'canvas', c)
                m.both([(Q[j][0], h - .12, Q[j][1]), (Q[i][0], h - .12, Q[i][1]), (0, h + .06, 0)], 'canvas', c)
                m.both([(P[j][0], h - .56, P[j][1]), (P[i][0], h - .56, P[i][1]), (P[i][0], h - .42, P[i][1]), (P[j][0], h - .42, P[j][1])], 'canvas', c)


def bathers(k):
    """a parasol with what belongs to it: 0 two on their towels, 1 one on a towel, bag and ball, 2 two sun beds, 3 a wind break and three towels, no parasol"""
    m = M('bathers_%s' % 'abcd'[k], k)
    T = [((.2, .45, .85), WH), ((1.2, .35, .3), WH), ((1.25, .95, .25), None), ((.25, .65, .55), WH), ((1.1, .5, .75), None)]
    if k < 3:
        shade(m, .9 if k < 2 else 0, -.35 if k < 2 else -.3, [.2, .28, .06][k], k * .3)
    if k == 0:
        for i, z in enumerate((-.75, .55)):
            towel(m, -.1, z, 6 - i * 12, *T[i])
            lying(m, 0, .04, z, 6 - i * 12, SKIN[i], [(.85, .12, .15), (.15, .25, .55)][i], HAIR[i + 1], prone=i == 0, woman=i == 0)
    elif k == 1:
        towel(m, -.2, .3, -12, *T[2])
        lying(m, -.1, .04, .3, -12, SKIN[3], (.1, .5, .5), HAIR[2], woman=True)
        towel(m, -.1, -1.1, 8, *T[3])
        m.box(1.0, 1.45, 0, .38, .7, .95, 'canvas', (1.25, .6, .2), 'd')
        m.lathe((-1.6, 0, -.5), [(0, 0), (.13, .05), (.18, .18), (.13, .31), (0, .36)], 8, 'paint', (1.2, .3, .25))
    elif k == 2:
        for i, z in enumerate((-.95, .75)):
            with m.push((-.1, 0, z)):
                m.box(-1.0, .45, .30, .36, -.32, .32, 'canvas', (1.25, 1.22, 1.15), '')
                m.both([(.45, .33, .32), (.45, .33, -.32), (1.0, .72, -.32), (1.0, .72, .32)], 'canvas', (1.25, 1.22, 1.15))
                for x in (-.85, .4):
                    for s in (-.28, .28):
                        m.tube((x, 0, s), (x, .32, s), .022, 'beam', (1.1, .9, .65), 4)
                if i:
                    lying(m, -.15, .30, 0, 0, SKIN[2], (1.2, .7, .15), HAIR[0])
    else:
        n = 5
        A = [(-1.8, -.6), (-1.2, -1.2), (0, -1.4), (1.2, -1.2), (1.8, -.6)]
        cols = [(.2, .45, .85), WH, (1.2, .8, .2), WH]
        for (a, b), c in zip(zip(A, A[1:]), cols):
            m.both([(a[0], .05, a[1]), (b[0], .05, b[1]), (b[0], 1.15, b[1]), (a[0], 1.15, a[1])], 'canvas', c)
            m.tube((a[0], 0, a[1]), (a[0], 1.35, a[1]), .02, 'beam', W, 4)
        m.tube((1.8, 0, -.6), (1.8, 1.35, -.6), .02, 'beam', W, 4)
        for i, x in enumerate((-1.0, .1, 1.1)):
            towel(m, x, .4, 90 + i * 4, *T[(i + 2) % 5])
            if i != 1:
                lying(m, x, .04, .35, 90 + i * 4, SKIN[i], [(.8, .2, .5), W, (.1, .1, .12)][i], HAIR[i], prone=i == 2, woman=i == 0)
        m.box(-.2, .25, 0, .35, -1.0, -.7, 'paint', (.15, .4, .75), 'd')
        m.box(-.22, .27, .35, .42, -1.02, -.68, 'paint', WH, 'd')
    m.info['far'] = 650.0                                    # what makes a beach a beach is seen from afar
    return m


def beachhut(v):
    """a wooden beach hut on its little terrace: 0 striped, 1 one colour with white trim, its door open"""
    m = M('beachhut_%s' % 'ab'[v], v)
    X, Z, H, R, y0 = 1.15, 1.35, 2.1, .85, .32
    m.box(-X - .05, X + .05, y0 - .1, y0, -Z - .05, Z + 1.0, 'boards', (1.2, 1.05, .85), '')
    for x in (-X + .1, X - .1):
        for z in (-Z + .1, 0, Z + .85):
            m.box(x - .07, x + .07, -.5, y0 - .1, z - .07, z + .07, 'beam', W, 'd')
    n = 7
    with m.painted(1.0 if v else 0.0):
        lay = 'siding' if v else 'boards'
        for a, b in (((X, Z), (X, -Z)), ((X, -Z), (-X, -Z)), ((-X, -Z), (-X, Z))):
            with m.wall(a, b, y0):
                m.poly([(0, 0, 0), (m.L, 0, 0), (m.L, H, 0), (0, H, 0)], 'siding' if v else 'plaster', (1.35, 1.35, 1.35) if v else (1.25, 1.24, 1.2))
        for i in range(n):                                   # the front: upright boards, every other one white
            a, b = -X + 2 * X * i / n, -X + 2 * X * (i + 1) / n
            t = lambda x: y0 + H + R * (1 - abs(x) / X)  # noqa: E731
            q = [(a, y0, Z), (b, y0, Z), (b, t(b), Z)] + ([(0, t(0), Z)] if a < 0 < b else []) + [(a, t(a), Z)]
            m.poly(q, 'plaster' if not v else 'siding', (1.2, 1.2, 1.2) if v else ((1.0, 1.0, 1.0) if i % 2 else (1.3, 1.29, 1.24)), paint=1.0 if (v or i % 2) else 0.0)
        m.poly([(X, y0 + H, -Z), (-X, y0 + H, -Z), (0, y0 + H + R, -Z)], 'plaster', (1.1, 1.1, 1.1))
    for s in (-1, 1):
        m.slab(*[(p[0] * s, p[1], p[2]) for p in (((X + .16), y0 + H - .12, Z + .32), ((X + .16), y0 + H - .12, -Z - .1), (0, y0 + H + R + .04, -Z - .1), (0, y0 + H + R + .04, Z + .32))][::1 if s > 0 else -1] if False else
               ([(X + .16, y0 + H - .12, Z + .32), (X + .16, y0 + H - .12, -Z - .1), (0, y0 + H + R + .04, -Z - .1), (0, y0 + H + R + .04, Z + .32)] if s > 0 else
                [(-X - .16, y0 + H - .12, -Z - .1), (-X - .16, y0 + H - .12, Z + .32), (0, y0 + H + R + .04, Z + .32), (0, y0 + H + R + .04, -Z - .1)]), .06, 'slate', (.72, .74, .78), edge=('siding', (1.35, 1.35, 1.3)))
    for s in (-1, 1):
        m.beam((s * (X + .2), y0 + H - .16, Z + .33), (0, y0 + H + R + .02, Z + .33), .04, .16, 'siding', (1.4, 1.4, 1.35))
    if v:
        m.poly([(-.45, y0, Z + .012), (.45, y0, Z + .012), (.45, y0 + 1.95, Z + .012), (-.45, y0 + 1.95, Z + .012)], 'paint', (.10, .09, .08))
        for s in (-1, 1):
            m.box(*sorted((s * .47, s * .92)), y0, y0 + 1.95, Z + .02, Z + .07, 'vboard', (1.5, 1.5, 1.45), 'b')
        m.box(-.3, .3, y0, y0 + .45, Z + .3, Z + .85, 'canvas', (1.2, .7, .3), 'd')
    else:
        m.box(-.46, .46, y0, y0 + 1.95, Z, Z + .05, 'vboard', (1.7, 1.7, 1.65), 'b')
        m.poly([(-.25, y0 + 1.2, Z + .055), (.25, y0 + 1.2, Z + .055), (.25, y0 + 1.7, Z + .055), (-.25, y0 + 1.7, Z + .055)], 'win', WHITE, [(.503, .497), (.997, .497), (.997, .003), (.503, .003)])
    m.box(-.6, .6, 0, .16, Z + 1.0, Z + 1.35, 'boards', (1.1, .95, .75), 'd')
    with m.near():
        for s in (-1, 1):
            m.card((s * X, Z), (s * X, Z + .95), y0, .8, 'bars', (1.3, 1.3, 1.25))
    m.info['far'] = 900.0
    m.hit(-X, X, -Z, Z, 3)
    return m


def lifeguard():
    """the life guards' tower: a white cabin with a red roof on stilts, a ramp, the red and yellow flag, a board on its wall"""
    m = M('lifeguard')
    wh = ('siding', (1.38, 1.38, 1.34))
    for x in (-1.3, 1.3):
        for z in (-1.3, 1.3):
            m.beam((x * 1.25, -.5, z * 1.25), (x, 2.3, z), .15, .15, 'beam', (1.2, 1.15, 1.05))
    for a, b in (((-1.3, 1.3), (1.3, -1.3)), ((-1.3, -1.3), (1.3, 1.3))):
        m.beam((a[0] * 1.2, .4, a[1] * 1.2), (b[0] * 1.05, 2.1, b[1] * 1.05), .09, .09, 'beam', (1.2, 1.15, 1.05))
    m.box(-2.1, 2.1, 2.3, 2.42, -1.8, 2.5, 'boards', (1.15, 1.0, .8), '')
    m.box(-1.5, 1.5, 2.42, 3.4, -1.5, 1.1, *wh, 'd')
    for a, b in (((-1.5, 1.1), (1.5, 1.1)), ((1.5, 1.1), (1.5, -1.5)), ((1.5, -1.5), (-1.5, -1.5)), ((-1.5, -1.5), (-1.5, 1.1))):
        with m.wall(a, b, 3.4):
            m.poly([(0, 0, -.03), (m.L, 0, -.03), (m.L, .95, -.03), (0, .95, -.03)], 'win', (.35, .4, .42), [(.005, .495), (.495, .495), (.495, .005), (.005, .005)])
            for u in (.06, m.L / 2, m.L - .06):
                m.box(u - .06, u + .06, 0, .95, -.05, .02, *wh, 'bud')
    m.lathe((0, 4.35, -.2), [(2.55, 0), (0, 1.05)], 4, 'paint', (.88, .16, .10), False, math.pi / 4)
    m.railing([(-1.5, 2.45), (-2.05, 2.45), (-2.05, -1.75), (2.05, -1.75), (2.05, 2.45), (-.4, 2.45)], 2.42, .95, 'bars', (1.3, 1.3, 1.25))
    m.poly([(-1.5, 2.36, 2.5), (-.5, 2.36, 2.5), (-.5, .02, 6.6), (-1.5, .02, 6.6)][::-1], 'boards', (1.1, .95, .75))
    m.poly([(-1.5, 2.36, 2.5), (-.5, 2.36, 2.5), (-.5, .02, 6.6), (-1.5, .02, 6.6)], 'boards', (.7, .6, .5))
    m.lathe((0, 0, 0), [(.01, 0), (.01, .01)], 3, 'paint') if False else None
    with m.push((1.56, 2.9, -.2), (0, 0, -1), (0, 1, 0)):
        m.lathe((0, 0, 0), [(.03, -.3), (.26, .2), (.28, 1.0), (.03, 1.9)], 8, 'paint', (1.3, .95, .15), True, 0, 1.0, .25)
    m.tube((-1.9, 2.4, -1.6), (-1.9, 7.4, -1.6), .035, 'paint', WH, 5)
    with m.on('move_flag'):
        for i in range(4):
            f = lambda q: .10 * math.sin(q * 3.2) * min(1, q * 2)  # noqa: E731
            a, b = i * .4, (i + 1) * .4
            m.both([(a, -.45, f(a)), (b, -.45, f(b)), (b, 0, f(b)), (a, 0, f(a))], 'canvas', (1.3, 1.0, .12))
            m.both([(a, 0, f(a)), (b, 0, f(b)), (b, .45, f(b)), (a, .45, f(a))], 'canvas', (.9, .10, .08))
    m.info['move'] = {'flag': dict(at=[-1.9, 6.8, -1.6], axis=[0, 1, 0], kind='swing', speed=2.6, by=.35)}
    m.hit(-1.7, 1.7, -1.7, 1.7, 5)
    return m


def icevan():
    """an ice-cream van: cream and pink, a serving window under a striped awning, a giant cone on its roof"""
    m = M('icevan')
    cr = (1.28, 1.22, 1.06)
    sh = ((.93, 0), (1.0, .07), (1.0, .72), (.97, .94), (.88, 1.0))
    hull(m, [(-2.5, .95, .42, 2.36), (-2.42, 1.0, .34, 2.46), (1.0, 1.02, .34, 2.46), (1.4, .99, .34, 2.30)], 'paint', cr, shape=sh)
    with m.painted():
        hull(m, [(1.25, .97, .34, 1.22), (2.1, .95, .34, 1.14), (2.5, .86, .38, .96), (2.62, .70, .46, .82)])
        for s in (-1, 1):
            q = [(-2.44, .40, s * 1.018), (1.3, .40, s * 1.018), (1.3, .95, s * 1.024), (-2.44, 1.05, s * 1.024)]
            m.poly(q if s > 0 else q[::-1], 'paint', BODY)
        cabin(m, (1.0, 2.14, .92, 1.13), (.9, 1.45, .82, 2.10), windows='flr', dome=.2)
    glass(m, [(-1.9, 1.25, 1.03), (.3, 1.25, 1.03), (.3, 2.05, 1.03), (-1.9, 2.05, 1.03)])
    m.box(-2.0, .4, 1.14, 1.22, 1.0, 1.35, 'paint', CHROME, '')
    for i in range(8):
        a, b = -2.1 + i * .33, -2.1 + (i + 1) * .33
        c = (1.0, .35, .45) if i % 2 else (1.3, 1.28, 1.22)
        m.both([(a, 2.05, 1.95), (b, 2.05, 1.95), (b, 2.3, 1.0), (a, 2.3, 1.0)], 'canvas', c)
        m.both([(a, 1.9, 1.95), (b, 1.9, 1.95), (b, 2.05, 1.95), (a, 2.05, 1.95)], 'canvas', c)
    m.lathe((-.3, 2.46, 0), [(.05, 0), (.34, 1.05), (.36, 1.1)], 10, 'canvas', (1.25, .82, .42))           # the cone
    for y, r, c in ((3.52, .42, (1.35, 1.25, 1.05)), (3.82, .34, (1.25, .55, .62)), (4.08, .24, (1.35, 1.25, 1.05))):
        m.lathe((-.3, y, 0), [(r * .9, 0), (r * 1.08, .1), (r * .8, .28), (0, .36)], 10, 'paint', c)
    m.sign2(-1.5, 2.55, .62, 1.6, .42, 'cafe', frame=(1.0, .5, .55))
    bumper(m, 2.6, .5, .9, WH, .2)
    bumper(m, -2.55, .5, .95, WH, .18)
    lamps(m, 2.54, .84, .66, .26, .2)
    lamps(m, -2.512, .95, .86, .12, .38, False)
    wheels(m, (-1.5, 1.72), .35, .96, .23, (1.2, 1.2, 1.2), body=1.02)
    m.hit(-2.55, 2.65, -1.0, 1.1, 3)
    return m


def volley():
    """a beach volleyball court: posts, net, lines, the ball in the air"""
    m = M('volley')
    for x in (-4.6, 4.6):
        m.tube((x, -.4, 0), (x, 2.5, 0), .045, 'paint', (1.2, .9, .15), 6)
        m.tube((x, 2.4, 0), (x * 1.32, 0, 0), .012, 'canvas', W, 3)
    n = 6
    for i in range(n):
        a, b = -4.6 + 9.2 * i / n, -4.6 + 9.2 * (i + 1) / n
        m.both([(a, 1.45, 0), (b, 1.45, 0), (b, 2.43, 0), (a, 2.43, 0)], 'boards', (1.0, 1.0, 1.0), [(i * .8, .498), ((i + 1) * .8, .498), ((i + 1) * .8, .376), (i * .8, .376)], mat='cut')
        for y in (1.43, 2.41):
            m.both([(a, y - .035, .005), (b, y - .035, .005), (b, y + .035, .005), (a, y + .035, .005)], 'canvas', (1.3, 1.1, .2))
    for z in (-8, 8):
        m.poly([(-4, .03, z + .04), (4, .03, z + .04), (4, .03, z - .04), (-4, .03, z - .04)], 'canvas', (.2, .4, .8))
    for x in (-4, 4):
        m.poly([(x - .04, .03, 8), (x + .04, .03, 8), (x + .04, .03, -8), (x - .04, .03, -8)], 'canvas', (.2, .4, .8))
    m.lathe((1.3, 3.3, 1.2), [(0, -.12), (.10, -.06), (.12, 0), (.10, .06), (0, .12)], 8, 'paint', (1.35, 1.25, .7))
    return m


def kite():
    """a kite high over its string; it sways about the hand that holds it"""
    m = M('kite')
    m.box(-.05, .05, 0, .02, -.05, .05, 'canvas', W, 'd')
    with m.on('move_kite'):
        o = (6.0, 21.0, -3.0)
        P = lambda a, b, c: (o[0] + a, o[1] + b, o[2] + c)  # noqa: E731
        with m.painted():
            m.both([P(0, 1.5, -.6), P(-1.35, .2, 0), P(0, 0, .12)], 'canvas', W)
            m.both([P(0, 1.5, -.6), P(0, 0, .12), P(1.35, .2, 0)], 'canvas', W)
        m.both([P(-1.35, .2, 0), P(0, -1.8, .3), P(0, 0, .12)], 'canvas', (1.35, 1.15, .25))
        m.both([P(1.35, .2, 0), P(0, 0, .12), P(0, -1.8, .3)], 'canvas', (1.35, 1.15, .25))
        for i in range(9):
            a, b = i * .5, (i + 1) * .5
            f = lambda q: .35 * math.sin(q * 1.7)  # noqa: E731
            m.both([P(f(a) - .07, -1.8 - a, .3), P(f(a) + .07, -1.8 - a, .3), P(f(b) + .07, -1.8 - b, .3), P(f(b) - .07, -1.8 - b, .3)], 'canvas', [(1.2, .2, .2), (1.3, 1.2, .3), (.2, .5, 1.1)][i % 3])
        m.tube((0, 1.2, 0), P(0, 0, .1), .008, 'canvas', W, 3)
    m.info['move'] = {'kite': dict(at=[0, 0, 0], axis=[.3, .1, 1], kind='swing', speed=.8, by=.10)}
    return m


def pedalo():
    """a pedal boat with a slide"""
    m = M('pedalo')
    with m.painted():
        for s in (-1, 1):
            hull(m, [(-1.5, .22, -.15, .42), (-.8, .26, -.2, .42), (.8, .26, -.2, .45), (1.6, .1, .1, .6)]) if False else None
            with m.push((0, 0, s * .55)):
                hull(m, [(-1.5, .22, -.15, .42), (-.8, .26, -.2, .42), (.8, .26, -.2, .45), (1.6, .10, .1, .6)])
    m.box(-1.3, .9, .4, .5, -.75, .75, 'paint', WH, '')
    for z in (-.36, .36):
        m.box(-.55, 0, .5, .75, z - .27, z + .27, 'paint', (1.25, .9, .2), 'd')
        m.box(-.65, -.5, .5, 1.2, z - .27, z + .27, 'paint', (1.25, .9, .2), 'd')
    m.info['float'] = 1.3
    return m


def boards():
    """surf boards in their rack, for hire"""
    m = M('surfrack')
    for z in (-.5, .5):
        m.beam((-2.2, 1.1, z * .4), (2.2, 1.1, z * .4), .08, .08, 'beam', (1.0, .8, .55))
    for x in (-2.1, 2.1):
        m.beam((x, -.3, .5), (x, 1.15, .1), .09, .09, 'beam', (1.0, .8, .55))
        m.beam((x, -.3, -.5), (x, 1.15, -.1), .09, .09, 'beam', (1.0, .8, .55))
    cols = [(1.3, .4, .2), (.2, .75, .85), (1.3, 1.25, 1.15), (1.3, 1.0, .2), (.3, .7, .35), (1.2, .5, .7), (.15, .3, .7)]
    for i, c in enumerate(cols):
        with m.push((-1.75 + i * .58, .02, .45), (1, 0, 0), (0, .96, -.27)):
            m.lathe((0, 0, 0), [(.10, 0), (.25, .5), (.28, 1.2), (.2, 1.9), (0, 2.3)], 8, 'paint', c, True, 0, 1.0, .16)
            m.poly([(-.03, .1, .05), (.03, .1, .05), (.03, 2.1, .05), (-.03, 2.1, .05)], 'paint', WH)
    return m


# ---- the town's edge -----------------------------------------------------------------------------------------------------------------
def cafe():
    """a terrace: four tables, wicker chairs, parasols, a menu board, flower boxes round it"""
    m = M('cafe')
    r = m.r
    for i, (x, z) in enumerate(((-2.7, 1.2), (2.7, 1.2), (-2.7, -1.6), (2.7, -1.6))):
        with m.push((x, 0, z)):
            shade(m, 0, 0, 0.0, i, 1.55, 2.6)
            m.lathe((0, .70, 0), [(.42, 0), (.42, .04), (0, .04)], 12, 'paint', (1.2, 1.2, 1.15))
            m.lathe((0, 0, 0), [(.28, 0), (.28, .08), (.05, .12)], 8, 'paint', DK)
            for k in range(4):
                with m.yaw((.85 * math.cos(k * 1.57 + i), 0, .85 * math.sin(k * 1.57 + i)), math.degrees(k * 1.57 + i) + 90):
                    m.box(-.22, .22, .42, .47, -.22, .22, 'thatch', (1.4, 1.0, .6), '')
                    m.box(-.22, .22, .47, .88, -.25, -.21, 'thatch', (1.4, 1.0, .6), '')
                    with m.near():
                        for a in (-.19, .19):
                            for b in (-.2, .19):
                                m.tube((a, 0, b), (a, .43, b), .014, 'paint', DK, 3)
            with m.near():
                m.lathe((.12, .74, .1), [(.03, 0), (.045, .14), (.04, .14)], 6, 'paint', (1.3, .8, .2))
                m.lathe((-.15, .74, -.05), [(.03, 0), (.045, .14), (.04, .14)], 6, 'paint', (1.2, .3, .2))
    for x0, x1 in ((-4.6, -1.0), (1.0, 4.6)):
        m.box(x0, x1, 0, .5, 3.0, 3.4, 'boards', (.6, .45, .35), 'd')
        for i in range(8):
            x = x0 + (x1 - x0) * (i + .5) / 8
            m.lathe((x, .45, 3.2), [(.2, 0), (.28, .2), (0, .5)], 6, 'thatch', [(.35, .6, .22), (1.4, .3, .35), (.4, .65, .25), (1.45, 1.1, .3)][i % 4], a0=i)
    return m


def busstop():
    """a glass bus shelter with a bench, a lit panel and the stop's pole"""
    m = M('busstop')
    X, Z, H = 2.1, .75, 2.45
    for x in (-X, 0, X):
        m.box(x - .04, x + .04, 0, H, -Z - .04, -Z + .04, 'paint', (.45, .47, .5), 'd')
    for x in (-X, X):
        m.box(x - .04, x + .04, 0, H, Z - .2, Z - .12, 'paint', (.45, .47, .5), 'd')
    m.box(-X - .15, X + .15, H, H + .12, -Z - .15, Z + .15, 'paint', (.45, .47, .5), '')
    m.poly([(-X, .25, -Z), (X, .25, -Z), (X, H - .1, -Z), (-X, H - .1, -Z)], 'paint', (.8, .95, 1.0), mat='glass')
    m.poly([(X, .25, Z - .2), (X, .25, -Z), (X, H - .1, -Z), (X, H - .1, Z - .2)], 'paint', (.8, .95, 1.0), mat='glass')
    m.box(-X - .1, -X + .06, .3, 2.2, -Z, Z - .15, 'paint', (.3, .31, .33), '')
    m.poly([(-X + .065, .4, Z - .22), (-X + .065, .4, -Z + .08), (-X + .065, 2.1, -Z + .08), (-X + .065, 2.1, Z - .22)], 'paint', (1.4, 1.5, 1.6), mat='glow')
    m.poly([(-X - .105, .4, -Z + .08), (-X - .105, .4, Z - .22), (-X - .105, 2.1, Z - .22), (-X - .105, 2.1, -Z + .08)], 'paint', (1.5, 1.2, .9), mat='glow')
    m.poly([(-X, H - .01, Z), (-X, H - .01, -Z), (X, H - .01, -Z), (X, H - .01, Z)], 'paint', (1.5, 1.5, 1.4), mat='glow')
    m.box(-1.5, 1.6, .45, .5, -Z + .1, -Z + .5, 'boards', (.9, .7, .5), '')
    for x in (-1.3, 1.4):
        m.box(x - .04, x + .04, 0, .45, -Z + .2, -Z + .4, 'paint', (.45, .47, .5), 'd')
    m.tube((3.2, 0, .3), (3.2, 2.9, .3), .04, 'paint', (.5, .5, .52), 6)
    m.box(2.95, 3.45, 2.3, 2.85, .27, .33, 'paint', (.12, .35, .75), '')
    m.info['light'] = [[0, 2.3, 0]]
    m.hit(-X, X, -Z - .1, Z, 2.5)
    return m


def steelfence():
    """a steel crowd barrier, a piece of 2.3 m"""
    m = M('steelfence')
    m.info['len'] = 2.3
    st = (.85, .87, .9)
    X = 1.1
    for y in (.22, 1.08):
        m.tube((-X, y, 0), (X, y, 0), .022, 'paint', st, 5)
    for x in (-X, X):
        m.tube((x, .1, 0), (x, 1.08, 0), .022, 'paint', st, 5)
    m.card((-X, 0), (X, 0), .22, .86, 'bars', (1.4, 1.42, 1.45))
    for x in (-.7, .7):
        m.tube((x, .02, -.3), (x, .02, .3), .02, 'paint', st, 4)
        m.tube((x, .02, 0), (x, .22, 0), .02, 'paint', st, 4)
    return m


ALL = {f.__name__: f for f in (lighttower, coasthut, coble, lifeguard, icevan, volley, kite, pedalo, cafe, busstop, steelfence)}
ALL['surfrack'] = boards
ALL.update({'quay_%s' % 'abcd'[i]: (lambda i=i: quay(i)) for i in range(4)})
ALL.update({'bathers_%s' % 'abcd'[i]: (lambda i=i: bathers(i)) for i in range(4)})
for _i, _n in enumerate(('potstack', 'nets', 'fishboxes')):
    ALL[_n] = lambda i=_i: gear(i)
for _i in range(2):
    ALL['trawler_%s' % 'ab'[_i]] = lambda i=_i: trawler(i)
    ALL['yacht_%s' % 'ab'[_i]] = lambda i=_i: yacht(i)
    ALL['dinghy_%s' % 'ab'[_i]] = lambda i=_i: dinghy(i)
    ALL['beachhut_%s' % 'ab'[_i]] = lambda i=_i: beachhut(i)

if __name__ == '__main__':
    for k, f in ALL.items():
        if not sys.argv[1:] or k in sys.argv[1:]:
            f().save()

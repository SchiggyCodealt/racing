"""props.py (v8.2): what lies and stands in yards and beside roads: fences and walls (pieces along x, `len` m long, a post at their left end),
hay, wood, wells, laundry, tanks, poles, stalls, lanterns, tents, tables, signs, shrines, boats' jetties.
   /opt/bpyenv/bin/python tools/real/wild_places/props.py [name ...]        (then pack.gd)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, mix  # noqa: E402,F401
from marks import campfire, cone, lattice, logpile, table, tent, wreck  # noqa: E402,F401
from vehicles import bale  # noqa: E402

mul = K.mul
GREY, WOOD, NEW = (0.95, 0.90, 0.84), (0.85, 0.68, 0.5), (1.15, 0.98, 0.76)
STEEL, DK = (0.62, 0.64, 0.66), (0.10, 0.10, 0.105)


def piece(name, L, seed=0):
    m = M(name, seed)
    m.info['len'] = L
    return m


# ---- fences and walls -------------------------------------------------------------------------------------------------------
def fence_rail(k):
    """split rails on short posts, grey with age"""
    m = piece('fence_rail' + ['', '2'][k], 3.0, k)
    r = m.r
    t = [(0.98, 0.94, 0.88), (0.80, 0.66, 0.52)][k]
    m.log((-1.5, -0.6, 0), (-1.5 + r.uniform(-.03, .03), 1.12, r.uniform(-.03, .03)), 0.075, t, 6, 'beam', 0.06)
    for y in (0.42, 0.90):
        a, b = r.uniform(-.05, .05), r.uniform(-.05, .05)
        m.beam((-1.62, y + a, 0.09), (1.62, y + b, 0.09), 0.055, 0.11, 'beam', mul(t, r.uniform(0.85, 1.1)), h1=0.09, skip='')
    return m


def fence_worm():
    """a zigzag fence of split logs, as in the Appalachians"""
    m = piece('fence_worm', 3.0)
    r = m.r
    for j in range(4):
        y = 0.10 + j * 0.24
        s = 1 if j % 2 else -1
        for a, b in (((-1.65, y, s * -0.05), (0.12, y, 0.55 + s * 0.02)), ((-0.12, y + 0.12, 0.55), (1.65, y + 0.12, -0.03))):
            m.log(a, b, 0.065, mul((0.92, 0.86, 0.78), r.uniform(0.8, 1.1)), 5, 'beam', 0.05)
    return m


def fence_wire(k):
    """posts and four strands of barbed wire (1: with sheep netting)"""
    m = piece('fence_wire' + ['', '2'][k], 3.4, k)
    r = m.r
    m.log((-1.7, -0.5, 0), (-1.7 + r.uniform(-.05, .05), 1.15, r.uniform(-.05, .05)), 0.055, (0.95, 0.88, 0.8), 6, 'beam', 0.045)
    m.both([(-1.7, 0.18, 0), (1.7, 0.18, 0), (1.7, 1.08, 0), (-1.7, 1.08, 0)], 'boards', (0.8, 0.75, 0.7), [(0, 0.369), (1.7, 0.369), (1.7, 0.252), (0, 0.252)], mat='cut')
    if k:
        m.both([(-1.7, 0.05, 0.01), (1.7, 0.05, 0.01), (1.7, 0.80, 0.01), (-1.7, 0.80, 0.01)], 'boards', (0.7, 0.68, 0.66), [(0, 0.498), (1.1, 0.498), (1.1, 0.376), (0, 0.376)], mat='cut')
    return m


def fence_board():
    """a ranch's three boards, once white"""
    m = piece('fence_board', 3.2)
    m.beam((-1.6, -0.5, 0), (-1.6, 1.32, 0), 0.13, 0.13, 'beam', GREY)
    for y in (0.35, 0.75, 1.15):
        m.beam((-1.64, y, 0.085), (1.64, y + m.r.uniform(-.02, .02), 0.085), 0.03, 0.16, 'boards', mul((1.05, 1.0, 0.92), m.r.uniform(0.85, 1.05)))
    return m


def fence_picket():
    """a garden fence"""
    m = piece('fence_picket', 2.4)
    with m.painted():
        for y in (0.28, 0.72):
            m.beam((-1.2, y, 0), (1.2, y, 0), 0.04, 0.07, 'beam', W, ends=False)
        m.box(-1.25, -1.15, -0.3, 1.02, -0.05, 0.05, 'beam', W, 'd')
        for i in range(12):
            x = -1.08 + i * 0.198
            h = 0.92 + m.r.uniform(-.015, .015)
            m.poly([(x - .045, 0.06, 0.03), (x + .045, 0.06, 0.03), (x + .045, h, 0.03), (x, h + .06, 0.03), (x - .045, h, 0.03)], 'boards', W)
            m.poly([(x - .045, 0.06, 0.028), (x + .045, 0.06, 0.028), (x + .045, h, 0.028), (x, h + .06, 0.028), (x - .045, h, 0.028)][::-1], 'boards', W)
    return m


def fence_cane():
    """bamboo, tied with rope"""
    m = piece('fence_cane', 2.6)
    t = (1.05, 0.98, 0.66)
    m.log((-1.3, -0.4, 0), (-1.3, 1.25, 0), 0.05, t, 6, 'beam')
    for y in (0.35, 0.95):
        m.log((-1.38, y, 0.05), (1.38, y + m.r.uniform(-.03, .03), 0.05), 0.032, t, 5, 'beam')
    for i in range(9):
        x = -1.15 + i * 0.28 + m.r.uniform(-.04, .04)
        m.log((x, -0.1, 0.0), (x + m.r.uniform(-.06, .06), 1.05 + m.r.uniform(-.1, .12), 0.0), 0.024, mul(t, m.r.uniform(0.8, 1.05)), 4, 'beam', ends=False)
    return m


def tape():
    """the event's red and white tape on a stake: people stand behind it"""
    m = piece('tape', 2.5)
    m.log((-1.25, -0.4, 0), (-1.25, 1.08, 0), 0.022, (1.3, 0.55, 0.10), 5, 'paint')
    n = 4
    for i in range(n):
        x0, x1 = -1.25 + 2.5 * i / n, -1.25 + 2.5 * (i + 1) / n
        f = lambda x: 0.92 - 0.10 * (1 - (x / 1.25) ** 2)  # noqa: E731
        m.both([(x0, f(x0) - .10, 0), (x1, f(x1) - .10, 0), (x1, f(x1) + .06, 0), (x0, f(x0) + .06, 0)], 'boards', W, [(i * .6, 0.585), ((i + 1) * .6, 0.585), ((i + 1) * .6, 0.54), (i * .6, 0.54)], mat='cut')
    return m


def snownet():
    """orange snow netting between canes"""
    m = piece('snownet', 2.8)
    m.log((-1.4, -0.4, 0), (-1.4, 1.3, 0), 0.03, (0.9, 0.8, 0.65), 5, 'beam')
    n = 4                                                   # bands with slots between them; it sags from cane to cane
    sag = lambda x: -0.07 * (1 - (x / 1.4) ** 2)  # noqa: E731
    for k in range(6):
        y, h = 0.14 + 0.18 * k, 0.05 if k in (0, 5) else 0.032
        for i in range(n):
            x0, x1 = -1.4 + 2.8 * i / n, -1.4 + 2.8 * (i + 1) / n
            m.both([(x0, y - h + sag(x0), 0), (x1, y - h + sag(x1), 0), (x1, y + h + sag(x1), 0), (x0, y + h + sag(x0), 0)], 'paint', (1.25, 0.42, 0.05))
    with m.near():
        for i in range(14):
            x = -1.4 + 0.2 * (i + 0.5)
            m.both([(x - 0.012, 0.14 + sag(x), 0), (x + 0.012, 0.14 + sag(x), 0), (x + 0.012, 1.04 + sag(x), 0), (x - 0.012, 1.04 + sag(x), 0)], 'paint', (1.15, 0.38, 0.05))
    return m


def wall_dry(k):
    """a dry stone wall, its stones on edge along the top"""
    m = piece('wall_dry' + ['', '2'][k], 2.5, k)
    r = m.r
    n = 3
    h = [1.05 + r.uniform(-.05, .05) for _ in range(n + 1)]
    h[-1] = h[0] = 1.05
    for i in range(n):
        x0, x1 = -1.25 + 2.5 * i / n, -1.25 + 2.5 * (i + 1) / n
        for s in (1, -1):
            q = [(x0, -0.7, s * .38), (x1, -0.7, s * .38), (x1, h[i + 1], s * .24), (x0, h[i], s * .24)]
            uv = [(x0 / 1.7 + 4, 0.41), (x1 / 1.7 + 4, 0.41), (x1 / 1.7 + 4, -h[i + 1] / 1.7), (x0 / 1.7 + 4, -h[i] / 1.7)]
            m.poly(q if s > 0 else q[::-1], 'drystone', (1.05, 1.04, 1.02), uv if s > 0 else uv[::-1])
        m.poly([(x0, h[i], .24), (x1, h[i + 1], .24), (x1, h[i + 1], -.24), (x0, h[i], -.24)], 'drystone', W)
    c = 0
    x = -1.25
    while x < 1.2:
        w = r.uniform(.14, .26)
        with m.near():
            hh = r.uniform(.12, .26)
            q = r.uniform(-.05, .05)
            m.box(x, x + w - .02, 1.0, 1.05 + hh, -.22 + q, .22 + q, 'drystone', mul(W, r.uniform(.8, 1.1)), 'd')
        x += w
        c += 1
    return m


def wall_mud():
    m = piece('wall_mud', 3.0)
    t = (1.10, 0.84, 0.62)
    n = 5
    h = [1.75 + m.r.uniform(-.16, .1) for _ in range(n + 1)]
    h[-1] = h[0] = 1.72
    for i in range(n):
        x0, x1 = -1.5 + 3.0 * i / n, -1.5 + 3.0 * (i + 1) / n
        for s in (1, -1):
            q = [(x0, -0.8, s * .30), (x1, -0.8, s * .30), (x1, h[i + 1] - .06, s * .19), (x0, h[i] - .06, s * .19)]
            m.poly(q if s > 0 else q[::-1], 'mud', t)
            q = [(x0, h[i] - .06, s * .19), (x1, h[i + 1] - .06, s * .19), (x1, h[i + 1], 0), (x0, h[i], 0)]
            m.poly(q if s > 0 else q[::-1], 'mud', mul(t, 1.05))
    return m


# ---- hay and wood -----------------------------------------------------------------------------------------------------------
def bale_round(k):
    """a round bale on its side, 1: wrapped in dark plastic"""
    m = M('bale_round' + ['', '2'][k], k)
    r, L = 0.62, 1.22
    n = 20
    c = [(r * math.cos(2 * math.pi * i / n), r + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
    lay, t = [('thatch', (1.42, 1.18, 0.68)), ('paint', (0.15, 0.20, 0.17))][k]
    for i in range(n):
        a, b = c[i], c[(i + 1) % n]
        nn = [((p[0]) / r, (p[1] - r) / r, 0) for p in (a, b, b, a)]
        m.poly([(a[0], a[1], L / 2), (a[0], a[1], -L / 2), (b[0], b[1], -L / 2), (b[0], b[1], L / 2)], lay, t, [(i * .1, 0), (i * .1, .5), (i * .1 + .1, .5), (i * .1 + .1, 0)], [nn[0], nn[0], nn[1], nn[1]])
    for s in (1, -1):
        q = [(x, y, s * L / 2) for x, y in c]
        if k:                                               # the film is drawn together at its ends
            for i in range(n):
                j = (i + 1) % n
                e = 0.012 if i % 2 else 0.05
                v = [q[i], q[j], (0, r, s * (L / 2 + e))]
                m.poly(v if s > 0 else v[::-1], lay, mul(t, 1.15 if i % 2 else 0.85))
        else:                                               # the coil shows at its ends
            for a, b, f in ((1.0, 0.72, 0.95), (0.72, 0.40, 0.78), (0.40, 0.0, 0.62)):
                for i in range(n):
                    j = (i + 1) % n
                    p = lambda t2, e: (c[t2][0] * e, r + (c[t2][1] - r) * e, s * (L / 2 + (1 - e) * 0.03))  # noqa: E731
                    v = [p(i, a), p(j, a), p(j, b), p(i, b)] if b else [p(i, a), p(j, a), p(i, 0)]
                    m.poly(v if s > 0 else v[::-1], lay, mul(t, f))
    m.info['roll'] = r
    return m


def bales():
    """square bales stacked in a field"""
    m = M('bales')
    for j, row in enumerate((4, 3, 2)):
        for i in range(row):
            for k in range(2):
                bale(m, (i - (row - 1) / 2) * 1.02, j * 0.44, -0.5 + k * 1.0, 0.98, 0.43, 0.96, 0)
    bale(m, 2.9, 0, 0.8, 0.98, 0.43, 0.6, 35)
    m.hit(-2.1, 2.1, -1.0, 1.0, 1.4)
    return m


def haystack():
    """a haycock round a pole"""
    m = M('haystack')
    P = [(1.35, 0.0), (1.5, 0.5), (1.32, 1.2), (0.85, 1.95), (0.3, 2.5), (0.05, 2.62)]
    n = 11
    R = [[((rr * m.r.uniform(.92, 1.08)) * math.cos(-2 * math.pi * j / n), y + (m.r.uniform(-.08, .08) if y else -0.1), (rr * m.r.uniform(.92, 1.08)) * math.sin(-2 * math.pi * j / n)) for j in range(n)] for rr, y in P]
    m.loft(R, 'thatch', (1.32, 1.12, 0.66))
    m.log((0, 0, 0), (0.05, 3.3, 0), 0.05, WOOD, 5, 'beam')
    m.hit_round(0, 0, 1.2, 2.4)
    return m


def woodpile(k):
    """firewood between two stakes, under a sheet of tin"""
    m = M('woodpile' + ['', '2'][k], k)
    L = [3.2, 5.0][k]
    m.pile((-L / 2, 0.0), (L / 2, 0.0), [1.25, 1.5][k], 0.5, 0, roof=True, logs=k == 1)
    m.box(-L / 2, L / 2, -0.3, 1.2, -0.02, 0.0, 'bark', (1.2, 1.05, .95), 'fdu')
    for x in (-L / 2 - 0.06, L / 2 + 0.06):
        m.log((x, -.4, .25), (x, 1.6, .25), .05, WOOD, 5, 'beam')
    m.hit(-L / 2, L / 2, 0, 0.5, 1.4)
    return m


def logs():
    """trunks stacked beside a forest road"""
    m = M('logs')
    logpile(m, -3.2, 3.2, -2.6, 5.2, 5, 0.25, 5)
    return m


def stumps():
    """a chopping block with an axe, split wood about it"""
    m = M('stumps')
    m.log((0, -0.1, 0), (0, 0.5, 0), 0.26, (1.2, 1.05, .95), 9)
    m.beam((0.05, 0.48, 0), (0.42, 0.95, 0.1), 0.035, 0.035, 'beam', NEW)
    m.box(-0.06, 0.08, 0.44, 0.58, -0.02, 0.02, 'paint', (0.5, 0.5, 0.52), '')
    for i in range(16):
        a, d = m.r.uniform(0, 6.3), m.r.uniform(.45, 1.5)
        with m.yaw((d * math.cos(a), 0, d * math.sin(a)), m.r.uniform(0, 180)):
            m.box(-.18, .18, 0, m.r.uniform(.08, .13), -.06, .06, 'beam', mul((1.35, 1.12, .8), m.r.uniform(.8, 1.1)), 'd')
    return m


# ---- wells, tanks, poles, lights ---------------------------------------------------------------------------------------------
def well():
    """a round stone well under a small roof"""
    m = M('well')
    n = 12
    for a, b, h in ((0.95, 0.90, 0.85),):
        m.lathe((0, -0.5, 0), [(a, 0), (b, h + .5), (0.68, h + .5)], n, 'rubble', W, False)
        with m.dark(0.4):
            m.poly([(0.68 * math.cos(-2 * math.pi * j / n), h - .25, 0.68 * math.sin(-2 * math.pi * j / n)) for j in range(n)][::-1], 'paint', (0.05, 0.06, 0.06))
    for s in (-1, 1):
        m.beam((s * .95, -.2, 0), (s * .95, 2.15, 0), .14, .14, 'beam', WOOD)
    m.gable(1.9, 1.5, 2.1, .65, .25, .25, 'boards', (.7, .58, .48), .06, ('boards', WOOD), ('beam', WOOD), ridge=('beam', WOOD), snow=.14)
    m.log((-.95, 1.55, 0), (.95, 1.55, 0), .09, WOOD, 7, 'beam')
    m.tube((0, 1.5, 0), (0, 1.05, 0), .015, 'canvas', (.8, .7, .5), 4)
    m.lathe((0, .80, 0), [(.11, 0), (.15, .25), (.13, .25)], 8, 'oldwood', W, True)
    m.hit_round(0, 0, .95, 2.2)
    return m


def trough():
    """a hollowed log that a spout fills"""
    m = M('trough')
    t = (.95, .85, .74)
    m.box(-1.3, 1.3, -.1, .55, .22, .34, 'beam', t, 'd')
    m.box(-1.3, 1.3, -.1, .55, -.34, -.22, 'beam', t, 'd')
    m.box(-1.3, -1.16, -.1, .55, -.22, .22, 'beam', t, 'd')
    m.box(1.16, 1.3, -.1, .55, -.22, .22, 'beam', t, 'd')
    m.poly([(-1.16, .46, .22), (1.16, .46, .22), (1.16, .46, -.22), (-1.16, .46, -.22)], 'win', (.1, .1, .1), [(0.56, 0.84), (0.68, 0.84), (0.68, 0.56), (0.56, 0.56)], paint=1.0)
    m.log((-1.45, -.3, 0), (-1.45, 1.15, 0), .09, t, 7, 'beam')
    m.log((-1.5, .85, 0), (-1.0, .80, 0), .035, t, 6, 'beam')
    m.hit(-1.5, 1.3, -.34, .34, 1.0)
    return m


def laundry(k):
    """washing on a line"""
    m = M('laundry' + ['', '2'][k], k)
    L = 5.2
    for s in (-1, 1):
        m.log((s * L / 2, -.4, 0), (s * (L / 2 + .06), 2.0, 0), .045, WOOD, 6, 'beam')
        m.beam((s * L / 2, 1.92, -.35), (s * L / 2, 1.92, .35), .05, .05, 'beam', WOOD)
    f = lambda x: 1.92 - .16 * (1 - (2 * x / L) ** 2)  # noqa: E731
    cols = [[(1.35, 1.35, 1.32), (.35, .55, .85), (1.3, 1.25, 1.15), (.85, .20, .16), (1.3, 1.3, 1.3), (.95, .75, .25)], [(.85, .30, .10), (.90, .62, .12), (.55, .12, .22), (.15, .42, .40), (1.25, 1.15, .95), (.30, .22, .50)]][k]
    for z in (-.28, .28):
        for i in range(6):
            a, b = -L / 2 + L * i / 6, -L / 2 + L * (i + 1) / 6
            m.tube((a, f(a), z), (b, f(b), z), .008, 'canvas', W, 3)
        x = -L / 2 + .3 + (.3 if z > 0 else 0)
        while x < L / 2 - .6:
            w = m.r.uniform(.4, 1.1)
            h = m.r.uniform(.6, 1.35)
            c = cols[m.r.randrange(6)]
            w = min(w, L / 2 - .15 - x)
            n = 3
            for i in range(n):
                a, b = x + w * i / n, x + w * (i + 1) / n
                d = .07 * math.sin(i * 2.1 + x)
                e = .07 * math.sin((i + 1) * 2.1 + x)
                m.both([(a, f(a) - h, z + d + .06), (b, f(b) - h, z + e + .06), (b, f(b), z), (a, f(a), z)], 'canvas', c)
            x += w + m.r.uniform(.06, .3)
    return m


def tank_tower():
    """a water tank of staves on a timber stand"""
    m = M('tank_tower')
    wood = (.8, .68, .56)
    for x in (-1.5, 1.5):
        for z in (-1.5, 1.5):
            m.beam((x * 1.18, -.6, z * 1.18), (x, 4.4, z), .2, .2, 'beam', wood)
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        for y0, y1, s0, s1 in ((.3, 2.3, 1.72, 1.62), (2.3, 4.3, 1.62, 1.5)):
            m.beam((a[0] * s0, y0, a[1] * s0), (b[0] * s1, y1, b[1] * s1), .07, .14, 'beam', wood)
        m.beam((a[0] * 1.62, 2.3, a[1] * 1.62), (b[0] * 1.62, 2.3, b[1] * 1.62), .1, .16, 'beam', wood)
    m.box(-1.9, 1.9, 4.4, 4.56, -1.9, 1.9, 'boards', wood, '')
    m.lathe((0, 4.56, 0), [(1.72, 0), (1.66, 2.6)], 16, 'oldwood', (.95, .85, .78))
    for y in (4.9, 5.7, 6.5):
        m.lathe((0, y, 0), [(1.74, 0), (1.74, .07)], 16, 'rust', W)
    m.lathe((0, 7.12, 0), [(1.95, 0), (0, .95)], 16, 'iron', (.95, .9, .86), False)
    m.tube((0, 0, 0), (0, 4.5, 0), .09, 'rust', W, 6)
    m.hit(-1.75, 1.75, -1.75, 1.75, 8.0)
    return m


def tank():
    """a tank for diesel or water on legs, with a tap"""
    m = M('tank')
    n = 12
    c = [(.55 * math.cos(2 * math.pi * i / n), 1.55 + .55 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    with m.painted():
        for i in range(n):
            a, b = c[i], c[(i + 1) % n]
            nn = [(0, (p[1] - 1.55) / .55, p[0] / .55) for p in (a, b)]
            m.poly([(-1.1, a[1], a[0]), (-1.1, b[1], b[0]), (1.1, b[1], b[0]), (1.1, a[1], a[0])][::-1], 'paint', W, None, [nn[0], nn[1], nn[1], nn[0]][::-1])
        for s in (-1, 1):
            q = [(s * 1.1, y, z) for z, y in c]
            m.poly(q if s < 0 else q[::-1], 'paint', W)
    for x in (-.8, .8):
        for z in (-.4, .4):
            m.beam((x, -.2, z * 1.3), (x, 1.2, z), .08, .08, 'rust', W)
    m.tube((.9, 1.05, .1), (.9, .7, .25), .03, 'rust', W, 5)
    m.hit(-1.1, 1.1, -.6, .6, 2.0)
    return m


def windpump():
    """a farm's wind pump: lattice, wheel and vane"""
    m = M('windpump')
    H = 9.5
    lattice(m, (0, -.4, 0), (0, H, 0), 2.6, .35, 5, .045, 'iron', STEEL)
    m.box(-.5, .5, H - 1.4, H - 1.32, -.5, .5, 'boards', WOOD, '')
    with m.on('move_wheel'):
        for i in range(18):
            a = 2 * math.pi * i / 18
            u, v = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
            p = lambda r, w, z: (u[0] * r + v[0] * w, u[1] * r + v[1] * w, z)  # noqa: E731
            m.both([p(.45, -.07, .06), p(.45, .07, -.04), p(1.55, .22, -.10), p(1.55, -.20, .10)], 'iron', mul((1.0, .95, .9), m.r.uniform(.85, 1.05)))
        n = 18
        for r in (.75, 1.4):
            for i in range(n):
                a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
                m.tube((r * math.cos(a), r * math.sin(a), 0), (r * math.cos(b), r * math.sin(b), 0), .014, 'rust', W, 3)
        m.lathe((0, 0, 0), [(.12, -.1), (.12, .1)], 6, 'rust', W)
    m.info['move'] = {'wheel': dict(at=[0, H + .25, .55], axis=[0, 0, 1], kind='turn', speed=2.2)}
    m.box(-.12, .12, H, H + .42, -.35, .45, 'rust', W, '')
    m.tube((0, H + .25, -.3), (0, H + .25, -1.9), .03, 'rust', W, 4)
    m.both([(0, H - .15, -1.6), (0, H - .3, -2.7), (0, H + .85, -2.7), (0, H + .6, -1.6)], 'iron', (.95, .55, .45))
    m.box(-1.3, 1.3, 0, .6, 1.7, 3.3, 'iron', STEEL, 'ud')          # the cattle's tank
    m.poly([(-1.25, .5, 3.25), (1.25, .5, 3.25), (1.25, .5, 1.75), (-1.25, .5, 1.75)], 'win', (.1, .1, .1), [(0.56, 0.84), (0.68, 0.84), (0.68, 0.56), (0.56, 0.56)], paint=1.0)
    for z in (1.75, 3.25):
        m.box(-1.25, 1.25, .0, .6, z - .02, z + .02, 'iron', STEEL, 'ud')
    m.hit(-1.0, 1.0, -1.0, 1.0, 9.0)
    m.hit(-1.3, 1.3, 1.7, 3.3, .7)
    return m


def pole(k):
    """a wooden pole for wires, 1: with a transformer"""
    m = M('pole' + ['', '2'][k], k)
    m.log((0, -.8, 0), (0, 8.6, 0), .14, (.62, .52, .44), 7, 'beam', .10)
    m.beam((0, 8.0, -1.0), (0, 8.0, 1.0), .10, .13, 'beam', (.62, .52, .44))
    m.info['wire'] = [[0, 8.24, -.9], [0, 8.24, 0.02], [0, 8.24, .9]]
    for z in (-.9, 0.02, .9):
        y = 8.06 if z != 0.02 else 8.1
        m.lathe((0, y, z), [(.03, 0), (.05, .06), (.035, .1), (.05, .14), (.02, .19)], 6, 'paint', (.45, .75, .65))
    with m.near():
        for s in (-1, 1):
            m.beam((0, 7.45, 0), (0, 7.95, s * .55), .04, .06, 'rust', W)
    if k:
        m.lathe((.36, 6.1, 0), [(0, 0), (.24, .02), (.25, .85), (.2, .95), (0, 1.0)], 9, 'paint', (.6, .64, .64))
        m.tube((0, 6.9, 0), (.3, 6.9, 0), .04, 'rust', W, 4)
    m.hit_round(0, 0, .16, 8.0)
    return m


def lantern(k):
    """a street lamp: 0 iron on a pole, 1 a paper lantern on bamboo, 2 a stake with an oil lamp"""
    m = M('lantern' + ['', '_paper', '_oil'][k], k)
    if k == 0:
        m.lathe((0, -.3, 0), [(.12, 0), (.12, .5), (.06, .6), (.045, 3.1)], 8, 'paint', (.10, .13, .12))
        m.lamp((0, 3.36, 0), .13)
        m.hit_round(0, 0, .1, 3.4)
    elif k == 1:
        m.log((0, -.3, 0), (.12, 2.7, 0), .035, (1.05, .98, .66), 5, 'beam')
        m.log((.12, 2.7, 0), (.62, 2.6, 0), .02, (1.05, .98, .66), 4, 'beam')
        c = (.58, 2.18, 0)
        P = [(.05, -.24), (.17, -.14), (.2, 0), (.17, .14), (.05, .24)]
        R = [[(c[0] + r * math.cos(-2 * math.pi * j / 9), c[1] + y, c[2] + r * math.sin(-2 * math.pi * j / 9)) for j in range(9)] for r, y in P]
        for A, B in zip(R, R[1:]):
            for j in range(9):
                i = (j + 1) % 9
                m.poly([A[j], A[i], B[i], B[j]], 'paint', (1.3, .42, .16), mat='glow')
        m.info.setdefault('light', []).append([c[0], c[1], c[2]])
    else:
        m.log((0, -.3, 0), (0, 1.35, 0), .04, WOOD, 6, 'beam')
        m.lamp((0, 1.52, 0), .09)
    return m


# ---- the event and the market -------------------------------------------------------------------------------------------------
def gazebo(k):
    """a service tent: a folding frame, a pitched roof in the team's colour, two walls"""
    m = M('gazebo' + ['', '2'][k], k)
    X, Z, H = [(2.25, 2.25, 2.25), (4.0, 2.4, 2.5)][k]
    for x in ((-X, X) if k == 0 else (-X, 0, X)):
        for z in (-Z, Z):
            m.box(x - .03, x + .03, 0, H, z - .03, z + .03, 'paint', (.75, .76, .78), 'd')
            with m.near():
                m.box(x - .14, x + .14, 0, .1, z - .14, z + .14, 'concrete', W, 'd')
    with m.painted():
        ap = [(0, H + 1.05, 0)] if k == 0 else [(-X * .5, H + 1.05, 0), (X * .5, H + 1.05, 0)]
        P = [(-X, H, Z), (X, H, Z), (X, H, -Z), (-X, H, -Z)]
        if k == 0:
            for i in range(4):
                m.both([P[i], P[(i + 1) % 4], ap[0]], 'canvas', W)
        else:
            m.both([P[0], P[1], ap[1], ap[0]], 'canvas', W)
            m.both([P[1], P[2], ap[1]], 'canvas', W)
            m.both([P[2], P[3], ap[0], ap[1]], 'canvas', W)
            m.both([P[3], P[0], ap[0]], 'canvas', W)
        for i in range(4):
            a, b = P[i], P[(i + 1) % 4]
            m.both([(a[0], H - .28, a[2]), (b[0], H - .28, b[2]), b, a], 'canvas', (1.15, 1.15, 1.15))
        m.both([(-X, 0, -Z), (X, 0, -Z), (X, H, -Z), (-X, H, -Z)], 'canvas', W)
    m.both([(-X, 0, -Z), (-X, 0, Z * .2), (-X, H, Z * .2), (-X, H, -Z)], 'canvas', (1.2, 1.2, 1.18))
    m.box(-X + .3, X - 1.4, .70, .75, -Z + .25, -Z + .95, 'boards', NEW, '')
    with m.near():
        for x in (-X + .4, X - 1.5):
            m.box(x - .03, x + .03, 0, .7, -Z + .3, -Z + .9, 'paint', DK, 'd')
        for i, c in enumerate(((.8, .1, .08), (.15, .15, .16), (.9, .6, .1), (.2, .35, .6))):
            x = -X + .55 + i * .5
            if x < X - 1.6:
                m.box(x, x + .3, .75, .95 + .06 * (i % 3), -Z + .35, -Z + .7, 'paint', c, 'd')
        for i in range(3):                                  # a stack of tyres, a tool chest
            m.lathe((X - .6, i * .22, -Z + .7), [(.2, .0), (.31, .02), (.33, .11), (.31, .2), (.2, .22)], 12, 'paint', (.07, .07, .07))
        m.box(X - 1.0, X - .3, 0, .85, .2, .7, 'paint', (.75, .10, .08), 'd')
    m.hit(-X, X, -Z, -Z + .9, H)
    return m


def stall(k):
    """a market stall under an awning: fruit, bread, cloth (1: a hut of bamboo and palm leaves)"""
    m = M('stall' + ['', '2'][k], k)
    r = m.r
    wood = [WOOD, (1.0, .92, .66)][k]
    for x in (-1.3, 1.3):
        for z, h in ((-.8, 2.35), (.8, 2.05)):
            m.log((x, -.2, z), (x, h, z), .04, wood, 6, 'beam')
    if k == 0:
        n = 8
        for i in range(n):
            x0, x1 = -1.55 + 3.1 * i / n, -1.55 + 3.1 * (i + 1) / n
            with m.painted(0 if i % 2 else 1):
                c = (1.2, 1.18, 1.1) if i % 2 else W
                m.both([(x0, 2.0, 1.25), (x1, 2.0, 1.25), (x1, 2.45, -.95), (x0, 2.45, -.95)], 'canvas', c)
                m.both([(x0, 1.78, 1.25), (x1, 1.78, 1.25), (x1, 2.0, 1.25), (x0, 2.0, 1.25)], 'canvas', c)
    else:
        m.slab((-1.7, 1.95, 1.4), (1.7, 1.95, 1.4), (1.7, 2.6, -1.1), (-1.7, 2.6, -1.1), .14, 'palm', W, ('palm', (.6, .55, .45)), ('palm', (.8, .75, .6)))
    m.box(-1.35, 1.35, .75, .80, -.55, .75, 'boards', wood, '')
    q = [(-1.35, .05, .75), (1.35, .05, .75), (1.35, .75, .75), (-1.35, .75, .75)]
    m.both(q, 'canvas' if k == 0 else 'thatch', (.95, .88, .7))
    fruit = [(1.3, .32, .05), (.9, .08, .06), (.35, .62, .12), (1.25, .95, .15), (.45, .10, .25), (.95, .65, .35)]
    for i in range(6):
        for j in range(2):
            x, z = -1.12 + i * .45, .45 - j * .52
            c = fruit[(i * 2 + j * 3 + k) % 6]
            y = .80 + j * .12
            m.box(x - .20, x + .20, y, y + .14, z - .22, z + .22, 'boards', NEW, 'du')
            with m.lit(.9):
                m.lathe((x, y + .06, z), [(.19, 0), (.17, .09), (.08, .15), (0, .16)], 7, 'thatch', c)
    with m.near():
        for i in range(5):
            m.box(1.5 + (i % 2) * .5, 1.92 + (i % 2) * .5, (i // 2) * .3, (i // 2) * .3 + .28, -.2, .4, 'boards', mul(NEW, r.uniform(.8, 1)), 'd')
    m.hit(-1.4, 1.4, -.8, .8, 2.3)
    return m


def picnic():
    m = M('picnic')
    table(m, 0, 0, 0, GREY)
    return m


def bench():
    m = M('bench')
    for x in (-.75, .75):
        m.box(x - .05, x + .05, 0, .42, -.2, .2, 'beam', GREY, 'd')
        m.beam((x, .4, -.18), (x, .85, -.30), .06, .06, 'beam', GREY)
    for z in (-.12, .08):
        m.box(-.95, .95, .42, .46, z - .09, z + .09, 'boards', GREY, '')
    m.beam((-.95, .74, -.26), (.95, .74, -.26), .03, .16, 'boards', GREY)
    return m


def tentd(k):
    """a dome tent"""
    m = M('dometent' + ['', '2'][k], k)
    R, H = [(1.35, 1.25), (1.8, 1.55)][k]
    n = 12
    P = [(1.0, 0), (.95, .32), (.78, .62), (.5, .85), (0.0, 1.0)]
    A = [[(R * a * 1.2 * math.cos(-2 * math.pi * j / n), H * b, R * a * math.sin(-2 * math.pi * j / n)) for j in range(n)] for a, b in P]
    for i, (a, b) in enumerate(zip(A, A[1:])):
        for j in range(n):
            q = (j + 1) % n
            with m.painted(1 if (j // 2) % 3 else 0):
                m.poly([a[j], a[q], b[q], b[j]], 'canvas', W if (j // 2) % 3 else (1.0, 1.0, .95), None, [K.norm((v[0], v[1] * 1.2, v[2])) for v in (a[j], a[q], b[q], b[j])])
    m.poly([(-.42, .02, R * 1.02), (.42, .02, R * 1.02), (.34, .75, R * .86), (0, .98, R * .70), (-.34, .75, R * .86)], 'canvas', (.16, .15, .14))
    return m


def fire():
    """a camp fire with logs to sit on"""
    m = M('campfire')
    campfire(m, 0, 0)
    for a in (10, 130, 250):
        with m.yaw((0, 0, 0), a):
            m.log((-.75, .16, 1.75), (.75, .16, 1.75), .19, (1.15, 1.0, .9), 8)
    for s in (-1, 1):
        m.log((s * .8, 0, 0), (0, 1.25, 0), .022, WOOD, 4, 'beam')
    m.tube((0, 1.2, 0), (0, .85, 0), .008, 'paint', DK, 3)
    m.lathe((0, .55, 0), [(.1, 0), (.16, .08), (.15, .26), (.13, .26)], 8, 'paint', DK)
    return m


def board(k):
    """the event's boards beside the road: 0 its name, 1 service, 2 marshal's post"""
    m = M('board_' + ['rally', 'service', 'marshal'][k], k)
    w, h, y = [(3.0, .75, .55), (1.5, .4, 1.5), (1.2, .3, 1.7)][k]
    for x in (-w / 2 + .1, w / 2 - .1):
        m.beam((x, -.3, -.02), (x, y + h, -.02), .06, .06, 'beam', WOOD)
    m.sign2(0, y, -.03, w, h, ['rally', 'service', 'marshal'][k], .04, (.25, .25, .26))
    return m


def signpost():
    """a wooden finger post"""
    m = M('signpost')
    m.log((0, -.4, 0), (0, 2.4, 0), .06, GREY, 7, 'beam')
    for y, a, w in ((2.1, 10, .95), (1.8, 200, .8), (1.5, 95, .7)):
        with m.yaw((0, 0, 0), a):
            for s in (1, -1):
                q = [(.05, y - .1, s * .03), (w, y - .1, s * .03), (w + .14, y, s * .03), (w, y + .1, s * .03), (.05, y + .1, s * .03)]
                m.poly(q if s > 0 else q[::-1], 'boards', (1.2, 1.05, .4) if y > 1.6 else NEW)
    return m


def shrine():
    """a wayside cross under a little roof"""
    m = M('shrine')
    wood = (.60, .45, .34)
    m.beam((0, -.4, 0), (0, 2.75, 0), .16, .16, 'beam', wood)
    m.beam((-.62, 2.05, 0), (.62, 2.05, 0), .12, .12, 'beam', wood)
    for s in (1, -1):
        m.slab(*( [(-.8 * s, 2.35, .32 * s), (.8 * s, 2.35, .32 * s), (.0 * s + .02, 2.98, .25 * s), (-.0 * s - .02, 2.98, .25 * s)]), .03, 'boards', wood) if False else None
    for s in (-1, 1):
        q = [(0, 2.95, .3), (s * .95, 2.2, .3), (s * .95, 2.2, -.12), (0, 2.95, -.12)]
        m.both(q, 'boards', wood)
    m.box(-.05, .05, 1.55, 2.2, .08, .14, 'boards', (1.3, 1.1, .85), 'b')
    m.box(-.32, .32, 2.02, 2.1, .08, .13, 'boards', (1.3, 1.1, .85), 'b')
    m.flowers(-.3, .3, .62, (.85, .12, .1))
    for i in range(7):
        a = i * .9
        m.stone((.42 * math.cos(a), .05, .38 * math.sin(a)), .2, 'rock', W, .7, 5)
    m.hit_round(0, 0, .3, 2.5)
    return m


def hives():
    """beehives in a row"""
    m = M('hives')
    for i, c in enumerate(((.95, .8, .3), (.45, .62, .75), (1.2, 1.15, 1.0), (.55, .7, .45))):
        x = -1.5 + i * 1.0
        m.box(x - .27, x + .27, .22, .85, -.25, .25, 'boards', c, 'd')
        m.box(x - .32, x + .32, .85, .93, -.31, .31, 'iron', STEEL, 'd')
        for z in (-.18, .18):
            m.box(x - .25, x + .25, 0, .22, z - .04, z + .04, 'beam', GREY, 'd')
        m.box(x - .12, x + .12, .28, .31, .25, .27, 'paint', DK, 'b')
    return m


def pots():
    """jars and baskets by a wall"""
    m = M('pots')
    r = m.r
    for i in range(7):
        x, z, k = -.9 + i * .3 + r.uniform(-.06, .06), r.uniform(-.22, .22), r.uniform(.7, 1.25)
        t = [(1.15, .72, .48), (.95, .60, .42), (1.25, .95, .7)][i % 3]
        m.lathe((x, 0, z), [(.10 * k, 0), (.19 * k, .16 * k), (.20 * k, .30 * k), (.09 * k, .44 * k), (.11 * k, .50 * k), (.07 * k, .50 * k)], 9, 'mud', t)
    return m


def barrels():
    m = M('barrels')
    for i, (x, z, c) in enumerate(((0, 0, (.75, .12, .08)), (.66, .1, (.15, .3, .5)), (.3, .6, (.8, .55, .1)), (-.62, .25, (.5, .5, .5)))):
        P = [(.29, 0), (.29, .28), (.305, .30), (.29, .32), (.29, .58), (.305, .60), (.29, .62), (.29, .88)]
        m.lathe((x, 0, z), P, 11, 'rust' if i % 2 else 'paint', c if i % 2 == 0 else W)
        m.flat([(x + .27 * math.cos(-2 * math.pi * j / 11), z + .27 * math.sin(-2 * math.pi * j / 11)) for j in range(11)], .86, 'rust', W)
    m.hit(-.9, .95, -.3, .9, .9)
    return m


def crates():
    m = M('crates')
    for i, (x, z, y, a, w) in enumerate(((0, 0, 0, 5, .5), (.95, .1, 0, -8, .42), (.1, .02, .84, 14, .36), (-.95, .3, 0, 20, .38))):
        with m.yaw((x, y, z), a):
            m.box(-w, w, 0, w * 1.68, -w * .8, w * .8, 'boards', mul(NEW, m.r.uniform(.75, 1.05)), 'd')
            for u in (-w, w - .06):
                m.box(u, u + .06, 0, w * 1.68, w * .8, w * .8 + .02, 'beam', NEW, 'b')
    m.hit(-1.3, 1.35, -.45, .55, 1.4)
    return m


def scarecrow():
    m = M('scarecrow')
    m.log((0, -.4, 0), (0, 1.9, 0), .035, WOOD, 5, 'beam')
    m.log((-.8, 1.4, 0), (.8, 1.45, 0), .03, WOOD, 5, 'beam')
    m.loft([[(x * w, y, z * w * .6) for x, z in ((1, 0), (.5, -.8), (-.5, -.8), (-1, 0), (-.5, .8), (.5, .8))] for y, w in ((.75, .34), (1.1, .27), (1.45, .30), (1.52, .1))], 'canvas', (.35, .45, .7))
    for s in (-1, 1):
        m.tube((s * .18, 1.42, 0), (s * .78, 1.42, 0), .09, 'canvas', (.35, .45, .7), 6, .11)
        m.stone((s * .85, 1.42, 0), .1, 'thatch', (1.4, 1.2, .7), .8, 5)
    m.lathe((0, 1.55, 0), [(.08, 0), (.14, .1), (.13, .22), (.05, .3)], 8, 'canvas', (1.2, 1.0, .7))
    m.lathe((0, 1.76, 0), [(.30, 0), (.15, .04), (.12, .18), (0, .2)], 9, 'thatch', (1.2, 1.0, .6))
    return m


def jetty():
    """a jetty of boards on piles, along -z from the shore"""
    m = M('jetty')
    m.box(-.9, .9, .52, .60, -11, 1.5, 'boards', GREY, 'd')
    for i in range(6):
        for s in (-1, 1):
            z = 1.0 - i * 2.3
            m.log((s * .85, -2.5, z), (s * .85, .52 + (.6 if i % 2 else 0), z), .09, (.75, .66, .58), 6, 'beam')
        m.beam((-.95, .46, 1.0 - i * 2.3), (.95, .46, 1.0 - i * 2.3), .1, .12, 'beam', (.75, .66, .58))
    return m


def rack():
    """fish drying on a rack of poles"""
    m = M('fishrack')
    for x in (-2.2, 0, 2.2):
        for s in (-1, 1):
            m.log((x, -.2, s * 1.0), (x, 2.5, -s * .1), .05, GREY, 5, 'beam')
    for y, z in ((2.35, 0), (1.5, .42), (1.5, -.42)):
        m.log((-2.6, y, z), (2.6, y, z), .035, GREY, 5, 'beam')
        for i in range(22):
            x = -2.45 + i * .235 + m.r.uniform(-.04, .04)
            h = m.r.uniform(.38, .55)
            m.both([(x - .02, y - h, z), (x + .07, y - h * .8, z + .03), (x + .02, y, z), (x - .02, y, z)], 'thatch', mul((1.25, 1.15, 1.0), m.r.uniform(.7, 1.1)))
    m.hit(-2.4, 2.4, -.9, .9, 2.4)
    return m


def caira():
    """a cairn: a pile of stones at the pass"""
    m = M('cairn')
    for y, r, k in ((.15, .55, 7), (.5, .42, 6), (.8, .3, 5), (1.05, .18, 3)):
        for i in range(k):
            a = 2 * math.pi * i / k + y * 3
            m.stone((r * .7 * math.cos(a), y, r * .7 * math.sin(a)), .24 - y * .06, 'rock', mul(W, m.r.uniform(.8, 1.15)), .6, 5)
    m.hit_round(0, 0, .6, 1.2)
    return m


def prayer():
    """strings of small flags from a pole"""
    m = M('prayer')
    m.log((0, -.5, 0), (0, 4.6, 0), .05, WOOD, 6, 'beam')
    cols = [(.25, .45, .9), (1.3, 1.3, 1.25), (.85, .15, .12), (.25, .6, .3), (1.2, .95, .2)]
    for a in (0, 72, 144, 216, 288):
        with m.yaw((0, 0, 0), a):
            f = lambda t: (.1 + 5.2 * t, 4.5 - 4.4 * t - .9 * math.sin(math.pi * t) * .6)  # noqa: E731
            for i in range(9):
                p, q = f(i / 9), f((i + 1) / 9)
                m.tube((p[0], p[1], 0), (q[0], q[1], 0), .006, 'canvas', W, 3)
                m.both([(p[0] + .04, p[1] - .34, .04), (q[0] - .04, q[1] - .34, .04), (q[0] - .04, q[1], 0), (p[0] + .04, p[1], 0)], 'canvas', cols[i % 5])
    return m


def icehole():
    """a fishing hole: stool, auger, bucket, rod"""
    m = M('icehole')
    n = 10
    m.poly([(.16 * math.cos(-2 * math.pi * j / n), .02, .16 * math.sin(-2 * math.pi * j / n)) for j in range(n)], 'paint', (.03, .06, .08))
    for i in range(9):
        a = i * .7
        m.stone((.3 * math.cos(a), .02, .3 * math.sin(a)), .1, 'snow', W, .6, 5)
    m.box(-.2, .2, .32, .36, .55, .85, 'boards', NEW, '')
    for x in (-.17, .17):
        for z in (.58, .82):
            m.tube((x, 0, z), (x, .32, z), .02, 'beam', NEW, 4)
    m.lathe((.55, 0, .5), [(.12, 0), (.15, .3), (.13, .3)], 9, 'paint', (.15, .35, .6))
    m.tube((.75, 0, .1), (.72, 1.1, .1), .02, 'paint', (.8, .15, .1), 5)
    m.tube((.1, .3, .5), (.02, .55, -.05), .008, 'paint', DK, 3)
    return m


def wreckage():
    """a saloon that never got any further"""
    m = M('wreck')
    wreck(m, (0, 0, 0), 0)
    return m


def tent_black():
    """a tent of goat hair, open to the front"""
    m = M('tent_black')
    tent(m, 0, 0, 7.5, 4.2, 2.5, 0, (.30, .24, .20))
    return m


ALL = {f().name: f for f in [lambda k=k, f=f: f(k) for f in (fence_rail, fence_wire, wall_dry, bale_round, woodpile, laundry, gazebo, stall, tentd, pole) for k in (0, 1)]
       + [lambda k=k: lantern(k) for k in range(3)] + [lambda k=k: board(k) for k in range(3)]
       + [fence_worm, fence_board, fence_picket, fence_cane, tape, snownet, wall_mud, bales, haystack, logs, stumps, well, trough, tank_tower, tank, windpump, picnic, bench, fire, signpost, shrine,
          hives, pots, barrels, crates, scarecrow, jetty, rack, caira, prayer, icehole, wreckage, tent_black]}

if __name__ == '__main__':
    for k, f in ALL.items():
        if not sys.argv[1:] or k in sys.argv[1:]:
            f().save()

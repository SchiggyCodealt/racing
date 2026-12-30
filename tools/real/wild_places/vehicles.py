"""vehicles.py (v8.2): what stands parked in the wild places: pick-up, 4x4, small car, vans, camper, tractor, trailers, timber lorry,
snowmobile, scooter, boats. Noses towards +x, their left side towards -z; the body takes the thing's own paint.
   /opt/bpyenv/bin/python tools/real/wild_places/vehicles.py [name ...]        (then pack.gd)"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wkit import K, M, W, mix  # noqa: E402,F401
from marks import wheel  # noqa: E402

mul = K.mul
DK, GREY, CHROME = (0.10, 0.10, 0.105), (0.42, 0.43, 0.44), (0.95, 0.96, 0.98)
BODY = (1.0, 1.0, 1.0)


def glass(m, q):
    """a car's pane: four corners, counter-clockwise from outside; window number 1: dark glass, never lit (village_build.gdshaderinc)"""
    with m.lit(0.9):
        m.poly(q, 'win', (0.12, 0.12, 0.12), [(0.56, 0.84), (0.68, 0.84), (0.68, 0.56), (0.56, 0.56)], paint=1.0)


def hull(m, st, layer='paint', tint=BODY, belly=True, shape=((0.90, 0.0), (0.985, 0.18), (1.0, 0.55), (0.965, 0.86), (0.88, 1.0))):
    """a body skinned over stations (x, half width, y of its sill, y of its top) from the tail to the nose"""
    R = []
    for x, w, y0, y1 in st:
        side = [(w * a, y0 + (y1 - y0) * b) for a, b in shape]
        R.append([(x, y, a) for a, y in side] + [(x, y, -a) for a, y in side[::-1]])
    m.loft([r[::-1] for r in R], layer, tint)
    m.poly(R[0], layer, tint)
    m.poly(R[-1][::-1], layer, tint)


def cabin(m, base, roof, tint=BODY, windows='flrb', pillar=0.07, split=(), dome=0.05, roof_tint=None):
    """the part with the windows: base and roof = (x0, x1, half width, y); windows of the front, left, right, back;
    split: where the side windows are parted (0 .. 1 from the tail)"""
    (x0, x1, w, y), (u0, u1, v, t) = base, roof
    B = [(x0, y, w), (x1, y, w), (x1, y, -w), (x0, y, -w)]
    T = [(u0, t, v), (u1, t, v), (u1, t, -v), (u0, t, -v)]
    k = 0.05
    TT = [(u0 + k * 3, t + dome, v - k * 3), (u1 - k * 3, t + dome, v - k * 3), (u1 - k * 3, t + dome, -v + k * 3), (u0 + k * 3, t + dome, -v + k * 3)]
    for i, side in enumerate('rflb'):       # +z is the car's right side: its nose is at +x
        j = (i + 1) % 4
        q = [B[i], B[j], T[j], T[i]]
        m.poly(q, 'paint', tint)
        m.poly([T[i], T[j], TT[j], TT[i]], 'paint', roof_tint or tint)
        if side not in windows:
            continue
        L = math.dist(B[i], B[j])
        cuts = [0.0] + ([c if side == 'r' else 1 - c for c in split] if side in 'rl' else []) + [1.0]
        cuts.sort()
        n = K.norm(K.cross(K.sub(q[1], q[0]), K.sub(q[3], q[0])))
        p = lambda a, b: tuple((q[0][d] * (1 - a) + q[1][d] * a) * (1 - b) + (q[3][d] * (1 - a) + q[2][d] * a) * b + n[d] * 0.012 for d in range(3))  # noqa: E731
        for a, b in zip(cuts, cuts[1:]):
            e = pillar / L
            glass(m, [p(a + e, 0.06), p(b - e, 0.06), p(b - e, 0.90), p(a + e, 0.90)])
    m.poly(TT, 'paint', roof_tint or tint)


def arch(m, x, y, z, r, side, tint=DK):
    """the dark hole of a wheel arch on the body's side"""
    n = 9
    c = [(x + r * math.cos(math.pi * i / n), y + r * math.sin(math.pi * i / n), z) for i in range(n + 1)]
    m.poly(c if side > 0 else c[::-1], 'paint', tint)


def wheels(m, xs, r, track, w=0.22, hub=(0.55, 0.56, 0.58), arches=1.17, body=None):
    for x in xs:
        for s in (-1, 1):
            if arches:
                arch(m, x, r * 0.92, s * ((body or track) + 0.012), r * arches, s)
            wheel(m, x, r, s * (track - w * 0.32), r, w, s, hub, 12)


def lamps(m, x, y, z, w=0.22, h=0.13, front=True, tint=None):
    """head lamps or tail lamps at both sides"""
    for s in (-1, 1):
        a, b = s * z - w / 2, s * z + w / 2
        q = [(x, y - h / 2, b), (x, y - h / 2, a), (x, y + h / 2, a), (x, y + h / 2, b)]
        m.poly(q if front else q[::-1], 'paint', tint or ((1.5, 1.5, 1.4) if front else (0.75, 0.05, 0.04)))


def plate(m, x, y, front):
    q = [(x, y - 0.06, 0.26), (x, y - 0.06, -0.26), (x, y + 0.06, -0.26), (x, y + 0.06, 0.26)]
    m.poly(q if front else q[::-1], 'paint', (1.25, 1.22, 1.05))


def bumper(m, x, y, w, tint=DK, h=0.16, d=0.12):
    m.box(x - d / 2, x + d / 2, y - h / 2, y + h / 2, -w, w, 'paint', tint, '')


def pickup():
    """an old pick-up with a load of crates and a jerrycan"""
    m = M('pickup')
    with m.painted():
        hull(m, [(-2.55, .84, .56, 1.02), (-2.45, .90, .46, 1.06), (-0.7, .93, .42, 1.06), (0.6, .93, .42, 1.06), (1.9, .90, .42, 1.02), (2.38, .84, .46, .96), (2.52, .72, .52, .84)])
        cabin(m, (-0.72, 1.12, 0.86, 1.05), (-0.55, 0.42, 0.70, 1.72), split=(0.62,))
    m.box(-2.42, -0.80, 1.0, 1.068, -0.74, 0.74, 'paint', (0.16, 0.15, 0.14), 'd')
    with m.painted():
        for s in (-1, 1):
            m.box(-2.5, -0.74, 1.02, 1.26, s * 0.84 - 0.05, s * 0.84 + 0.05, 'paint', BODY, 'd')
        m.box(-2.54, -2.44, 0.98, 1.26, -0.86, 0.86, 'paint', BODY, 'd')
    bumper(m, 2.52, .55, .84, GREY)
    bumper(m, -2.6, .55, .84, GREY)
    lamps(m, 2.531, .80, .60)
    lamps(m, -2.565, .86, .74, .16, .22, False)
    m.box(2.50, 2.53, .70, .88, -.44, .44, 'paint', DK, '')
    plate(m, 2.59, .55, True)
    plate(m, -2.67, .56, False)
    wheels(m, (-1.55, 1.62), 0.38, 0.90, 0.25, (0.8, 0.8, 0.78), body=0.93)
    with m.near():
        m.box(-2.2, -1.5, 1.07, 1.45, -0.6, 0.1, 'boards', (1.1, 0.9, 0.65), 'd')
        m.box(-1.4, -0.95, 1.07, 1.38, -0.55, 0.0, 'canvas', (0.35, 0.42, 0.28), 'd')
        m.box(-1.35, -1.0, 1.07, 1.52, 0.35, 0.55, 'paint', (0.55, 0.10, 0.07), 'd')
        for s in (-1, 1):
            m.box(1.02, 1.12, 1.08, 1.26, s * 0.98 - 0.09, s * 0.98 + 0.09, 'paint', DK, '')
            m.box(-0.05, 0.1, 0.92, 0.95, s * 0.935 - 0.02, s * 0.935 + 0.02, 'paint', CHROME, '')
    m.hit(-2.6, 2.55, -0.95, 0.95, 1.7)
    return m


def jeep():
    """a boxy 4x4 with a roof rack"""
    m = M('jeep')
    with m.painted():
        hull(m, [(-1.95, .80, .60, 1.08), (-1.90, .84, .54, 1.10), (0.7, .85, .52, 1.10), (1.85, .82, .55, 1.06), (2.02, .74, .60, .98)], shape=((0.95, 0.0), (1.0, 0.1), (1.0, 0.6), (0.98, 0.93), (0.93, 1.0)))
        cabin(m, (-1.90, 0.98, 0.81, 1.09), (-1.84, 0.66, 0.74, 1.86), split=(0.36, 0.68), roof_tint=(1.2, 1.2, 1.15), dome=0.06)
    bumper(m, 2.08, .62, .86)
    bumper(m, -2.02, .62, .84)
    lamps(m, 2.031, .86, .55, .19, .19)
    lamps(m, -1.965, .85, .70, .12, .26, False)
    m.box(2.0, 2.035, .72, .98, -.38, .38, 'paint', DK, '')
    plate(m, 2.145, .62, True)
    wheels(m, (-1.18, 1.22), 0.40, 0.84, 0.24, (0.9, 0.9, 0.88), body=0.855)
    with m.push((-2.02, 0.98, 0.2), (0, 0, 1)):        # the spare wheel on its tail
        wheel(m, 0, 0, 0.1, 0.37, 0.22, 1, (0.9, 0.9, 0.88), 12)
    with m.near():
        for z in (-0.62, 0.62):
            m.tube((-1.6, 2.02, z), (0.5, 2.02, z), 0.02, 'paint', DK, 4)
        for i in range(6):
            x = -1.6 + 2.1 * i / 5
            m.tube((x, 2.02, -0.62), (x, 2.02, 0.62), 0.016, 'paint', DK, 4)
        m.box(-1.3, -0.4, 2.03, 2.28, -0.45, 0.4, 'canvas', (0.40, 0.44, 0.30), '')
        m.box(-0.2, 0.3, 2.03, 2.22, -0.1, 0.45, 'boards', (0.9, 0.75, 0.55), '')
        for s in (-1, 1):
            m.box(0.86, 0.94, 1.14, 1.32, s * 0.96 - 0.08, s * 0.96 + 0.08, 'paint', DK, '')
    m.hit(-2.2, 2.1, -0.88, 0.88, 1.9)
    return m


def car(k):
    """a small family car (0 hatchback, 1 saloon, 2 estate)"""
    m = M('car_' + 'abc'[k], k)
    tail = [-1.85, -2.15, -2.2][k]
    with m.painted():
        hull(m, [(tail, .66, .48, .82), (tail + 0.12, .78, .36, .92), (-1.0, .84, .30, .95), (0.5, .85, .29, .94), (1.4, .82, .30, .86), (1.92, .74, .34, .74), (2.05, .58, .42, .62)])
        b = [(-1.72, 1.02, .76, .92), (-1.35, 1.02, .76, .93), (-2.05, 1.02, .76, .93)][k]
        t = [(-1.25, 0.22, .60, 1.42), (-0.78, 0.22, .60, 1.41), (-1.72, 0.22, .60, 1.44)][k]
        cabin(m, b, t, split=[(0.45,), (0.48,), (0.34, 0.64)][k])
    bumper(m, 2.02, .44, .66, (0.2, 0.2, 0.2), 0.14, 0.1)
    bumper(m, tail - 0.02, .48, .70, (0.2, 0.2, 0.2), 0.14, 0.1)
    lamps(m, 1.985, .635, .52, .30, .12)
    lamps(m, tail - 0.012, .72, .55, .22, .13, False)
    m.box(1.96, 2.055, .48, .56, -.4, .4, 'paint', DK, '')
    plate(m, 2.075, .44, True)
    plate(m, tail - 0.075, .49, False)
    wheels(m, (tail + 0.68, 1.28), 0.30, 0.80, 0.19, (0.68, 0.69, 0.71), body=0.85)
    with m.near():
        for s in (-1, 1):
            m.box(0.80, 0.90, .95, 1.07, s * 0.90 - 0.08, s * 0.90 + 0.08, 'paint', DK, '')
        if k == 2:
            for z in (-0.5, 0.5):
                m.tube((-1.5, 1.55, z), (0.0, 1.55, z), 0.02, 'paint', DK, 4)
            for x in (-1.1, -0.3):
                m.tube((x, 1.57, -0.6), (x, 1.57, 0.6), 0.02, 'paint', DK, 4)
            for i, c in enumerate(((0.8, 0.1, 0.08), (0.1, 0.3, 0.7))):       # skis or canoes
                m.beam((-1.6, 1.62, -0.3 + 0.4 * i), (0.5, 1.62, -0.3 + 0.4 * i), 0.09, 0.03, 'paint', c)
    m.hit(tail, 2.05, -0.86, 0.86, 1.4)
    return m


def van():
    """the service van of a rally team: high roof, ladder, awning's roll"""
    m = M('van')
    sh = ((0.93, 0.0), (1.0, 0.07), (1.0, 0.72), (0.97, 0.94), (0.88, 1.0))
    with m.painted():
        hull(m, [(-2.7, .92, .42, 2.36), (-2.62, .97, .34, 2.44), (0.9, .98, .34, 2.44), (1.35, .97, .34, 2.30)], shape=sh)
        hull(m, [(1.2, .97, .34, 1.22), (2.1, .95, .34, 1.14), (2.55, .86, .38, .96), (2.68, .70, .46, .82)])
        cabin(m, (0.9, 2.16, 0.92, 1.13), (0.8, 1.36, 0.80, 2.12), windows='flr', dome=0.18, split=())
    for s in (-1, 1):                                      # a stripe and its lettering
        q = [(-2.5, .95, s * .992), (1.2, .95, s * .992), (1.2, 1.10, s * .992), (-2.5, 1.10, s * .992)]
        m.poly(q if s > 0 else q[::-1], 'paint', (0.80, 0.12, 0.08))
        a, e = (0.5, 0.375), 0.004
        q = [(-1.9, 1.30, .993 * s), (0.4, 1.30, .993 * s), (0.4, 1.80, .993 * s), (-1.9, 1.80, .993 * s)]
        uv = [(a[0] + e, a[1] + 0.125 - e), (1 - e, a[1] + 0.125 - e), (1 - e, a[1] + e), (a[0] + e, a[1] + e)]
        m.poly(q if s > 0 else [q[1], q[0], q[3], q[2]], 'signs', W, uv)
    bumper(m, 2.66, .5, .90, (0.2, 0.2, 0.2), .22)
    bumper(m, -2.76, .5, .92, (0.2, 0.2, 0.2), .18)
    lamps(m, 2.60, .84, .66, .30, .20)
    lamps(m, -2.712, .95, .84, .12, .38, False)
    for s in (-1, 1):
        q = [(-2.712, 1.35, s * .47 + .36), (-2.712, 1.35, s * .47 - .36), (-2.712, 2.0, s * .47 - .36), (-2.712, 2.0, s * .47 + .36)]
        glass(m, q[::-1])
    plate(m, 2.775, .5, True)
    wheels(m, (-1.65, 1.75), 0.35, 0.94, 0.23, (0.62, 0.63, 0.65), body=0.985)
    with m.near():
        for z in (-0.75, 0.75):
            m.tube((-2.3, 2.52, z), (0.7, 2.52, z), 0.025, 'paint', GREY, 4)
        m.tube((-2.5, 2.42, 1.05), (1.1, 2.42, 1.05), 0.08, 'canvas', (0.8, 0.2, 0.15), 7)
        m.box(-1.9, -0.2, 2.5, 2.72, -0.6, 0.1, 'paint', DK, 'd')
    m.hit(-2.75, 2.7, -1.0, 1.0, 2.5)
    return m


def camper():
    """a camper van with its awning out"""
    m = M('camper')
    cream = (1.18, 1.16, 1.08)
    P = [(-3.1, 0.55), (1.35, 0.55), (1.35, 1.95), (2.25, 2.15), (2.15, 2.80), (1.7, 2.95), (-3.0, 2.95), (-3.1, 2.8)]
    for s in (-1, 1):
        q = [(x, y, s * 1.08) for x, y in P]
        body, bow = [q[0], q[1], q[2], q[5], q[6], q[7]], [q[2], q[3], q[4], q[5]]
        for r in (body, bow):
            m.poly(r if s > 0 else r[::-1], 'paint', cream)
        with m.painted():
            r = [(-3.1, 1.02, s * 1.085), (1.35, 1.02, s * 1.085), (1.35, 1.24, s * 1.085), (-3.1, 1.36, s * 1.085)]
            m.poly(r if s > 0 else r[::-1], 'paint', BODY)
        for u, w, h in ((-2.3, 0.9, 0.55), (-0.4, 1.1, 0.55)):
            r = [(u - w / 2, 1.62, s * 1.092), (u + w / 2, 1.62, s * 1.092), (u + w / 2, 1.62 + h, s * 1.092), (u - w / 2, 1.62 + h, s * 1.092)]
            glass(m, r if s > 0 else r[::-1])
    for (x0, y0), (x1, y1) in zip(P, P[1:] + P[:1]):
        m.poly([(x0, y0, 1.08), (x0, y0, -1.08), (x1, y1, -1.08), (x1, y1, 1.08)], 'paint', cream)
    r = [(-3.105, 1.65, 0.6), (-3.105, 1.65, -0.6), (-3.105, 2.2, -0.6), (-3.105, 2.2, 0.6)]
    glass(m, r[::-1])
    q = [(2.262, 2.2, 0.55), (2.262, 2.2, -0.55), (2.19, 2.62, -0.55), (2.19, 2.62, 0.55)]
    glass(m, q)
    m.box(0.45, 1.02, 0.62, 2.45, 1.08, 1.10, 'paint', (1.05, 1.03, 0.96), 'b')           # the door
    with m.painted():
        hull(m, [(1.2, .95, .34, 1.20), (2.1, .93, .34, 1.12), (2.62, .84, .38, .94), (2.76, .66, .46, .80)])
        cabin(m, (0.9, 2.2, 0.90, 1.12), (0.9, 1.5, 0.82, 1.98), windows='flr', dome=0.0)
    bumper(m, 2.74, .5, .88, (0.2, 0.2, 0.2), .2)
    bumper(m, -3.14, .52, 1.0, (0.2, 0.2, 0.2), .16)
    lamps(m, 2.70, .82, .60, .26, .18)
    lamps(m, -3.112, .85, .92, .12, .3, False)
    wheels(m, (-1.9, 1.85), 0.34, 0.92, 0.22, (0.75, 0.75, 0.76), body=0.94, arches=1.12)
    m.box(-3.0, 1.2, 0.30, 0.56, -0.95, 0.95, 'paint', DK, '')
    for i in range(6):                                      # the awning, striped, over a table and two chairs
        x0, x1 = -2.7 + i * 0.52, -2.7 + (i + 1) * 0.52
        c = (1.15, 1.12, 1.05) if i % 2 else (0.80, 0.30, 0.14)
        m.both([(x0, 2.32, 3.5), (x1, 2.32, 3.5), (x1, 2.78, 1.08), (x0, 2.78, 1.08)], 'canvas', c)
        m.both([(x0, 2.14, 3.5), (x1, 2.14, 3.5), (x1, 2.32, 3.5), (x0, 2.32, 3.5)], 'canvas', c)
    for x in (-2.66, 0.38):
        m.tube((x, 0, 3.46), (x, 2.32, 3.46), 0.025, 'paint', CHROME, 5)
    with m.near():
        m.box(-1.8, -0.6, 0.68, 0.72, 1.9, 2.6, 'paint', (1.1, 1.1, 1.05), '')
        for x in (-1.75, -0.65):
            for z in (1.95, 2.55):
                m.tube((x, 0, z), (x, 0.68, z), 0.018, 'paint', GREY, 4)
        for x in (-2.4, -0.05):
            m.box(x - 0.22, x + 0.22, 0.40, 0.44, 2.0, 2.45, 'canvas', (0.15, 0.32, 0.45), '')
            m.box(x - 0.22, x + 0.22, 0.44, 0.88, 1.98 if x < -1 else 1.98, 2.02, 'canvas', (0.15, 0.32, 0.45), '')
            for a in (-0.2, 0.2):
                m.tube((x + a, 0, 2.02), (x + a, 0.42, 2.42), 0.014, 'paint', GREY, 3)
                m.tube((x + a, 0, 2.42), (x + a, 0.42, 2.02), 0.014, 'paint', GREY, 3)
        m.box(0.45, 1.0, 0.18, 0.34, 1.1, 1.5, 'paint', GREY, '')
        m.box(-0.2, 0.6, 2.95, 3.08, -0.4, 0.4, 'paint', (1.0, 1.0, 1.0), 'd')
    m.lamp((0.2, 2.5, 1.2), 0.06)
    m.hit(-3.15, 2.75, -1.1, 1.1, 2.9)
    return m


def tractor():
    """an old farm tractor"""
    m = M('tractor')
    with m.painted():
        hull(m, [(0.05, .30, .82, 1.42), (1.2, .30, .80, 1.40), (1.62, .28, .78, 1.34), (1.70, .24, .84, 1.24)], shape=((0.98, 0.0), (1.0, 0.2), (1.0, 0.75), (0.9, 0.95), (0.7, 1.0)))
        for s in (-1, 1):                                   # mudguards over the big wheels
            n, R = 7, 0.84
            A = [(-0.95 + R * math.cos(math.radians(8 + 150 * i / n)), 0.72 + R * math.sin(math.radians(8 + 150 * i / n))) for i in range(n + 1)]
            for (a, b), (c, d) in zip(A, A[1:]):
                q = [(a, b, s * .42), (a, b, s * .88), (c, d, s * .88), (c, d, s * .42)]
                m.both(q, 'paint', BODY)
                q = [(a, b, s * .44), (c, d, s * .44), (-0.95, 0.72, s * .44)]
                m.both(q, 'paint', BODY)
    m.box(-1.25, 0.2, 0.55, 0.95, -0.34, 0.34, 'paint', DK, '')
    m.box(0.1, 1.55, 0.55, 0.82, -0.2, 0.2, 'paint', DK, '')
    m.box(1.69, 1.72, 0.88, 1.22, -0.2, 0.2, 'paint', DK, '')
    lamps(m, 1.725, 1.12, .24, .14, .14)
    m.tube((0.85, 1.40, 0.12), (0.85, 2.15, 0.12), 0.035, 'rust', W, 6)
    for s in (-1, 1):
        wheel(m, -0.95, 0.72, s * 0.66, 0.72, 0.36, s, (0.85, 0.62, 0.12), 16)
        wheel(m, 1.30, 0.36, s * 0.60, 0.36, 0.18, s, (0.85, 0.62, 0.12), 12)
        m.box(0.1, 0.5, 0.45, 0.5, s * 0.36 - 0.12, s * 0.36 + 0.2 * s + 0.1, 'rust', W, '')
    m.tube((1.30, 0.45, -0.55), (1.30, 0.45, 0.55), 0.05, 'paint', DK, 5)
    m.box(-0.95, -0.55, 1.12, 1.18, -0.22, 0.22, 'canvas', (0.12, 0.11, 0.10), '')
    m.box(-1.0, -0.94, 1.16, 1.42, -0.22, 0.22, 'canvas', (0.12, 0.11, 0.10), '')
    m.tube((0.05, 1.35, 0), (-0.25, 1.62, 0), 0.025, 'paint', DK, 5)
    with m.push((-0.25, 1.62, 0), (0.67, 0.74, 0), (-0.74, 0.67, 0)):
        c = [(0, 0)] + [(math.cos(2 * math.pi * i / 10) * 0.21, math.sin(2 * math.pi * i / 10) * 0.21) for i in range(11)]
        for a, b in zip(c[1:], c[2:]):
            m.tube((a[0], 0.0, a[1]), (b[0], 0.0, b[1]), 0.018, 'paint', DK, 4)
    for s in (-1, 1):                                       # a roll bar
        m.tube((-1.15, 0.9, s * .42), (-1.15, 2.1, s * .42), 0.035, 'paint', DK, 5)
    m.tube((-1.15, 2.1, -.42), (-1.15, 2.1, .42), 0.035, 'paint', DK, 5)
    m.hit(-1.7, 1.75, -0.85, 0.85, 1.8)
    return m


def haywagon():
    """a flat trailer stacked with bales"""
    m = M('haywagon')
    m.box(-2.2, 2.2, 0.78, 0.90, -1.05, 1.05, 'boards', (0.8, 0.7, 0.6), '')
    m.box(-2.2, 2.2, 0.62, 0.78, -0.45, -0.3, 'rust', W, '')
    m.box(-2.2, 2.2, 0.62, 0.78, 0.3, 0.45, 'rust', W, '')
    wheels(m, (-1.3, 1.3), 0.37, 0.98, 0.2, (0.6, 0.15, 0.1), arches=0)
    m.tube((2.2, 0.68, 0), (3.5, 0.45, 0), 0.05, 'rust', W, 5)
    for x in (-2.15, 2.15):
        for z in (-0.95, 0.95):
            m.beam((x, 0.8, z), (x, 2.2, z), 0.08, 0.08, 'beam', (0.8, 0.65, 0.5))
        m.beam((x, 2.1, -0.95), (x, 2.1, 0.95), 0.07, 0.07, 'beam', (0.8, 0.65, 0.5))
    for j in range(3):
        for i in range(4 if j < 2 else 3):
            for k in range(2):
                x = -1.62 + i * 1.08 + (0.5 if j == 2 else 0)
                bale(m, x, 0.90 + j * 0.45, -0.5 + k * 1.0, 1.04, 0.44, 0.96, 0)
    m.hit(-2.25, 2.25, -1.1, 1.1, 2.2)
    return m


def bale(m, x, y, z, L, H, D, turn, tint=(1.45, 1.22, 0.72)):
    """a square bale of straw with its two strings"""
    with m.yaw((x, y, z), turn + m.r.uniform(-2, 2)):
        t = mul(tint, m.r.uniform(0.86, 1.08))
        m.box(-L / 2, L / 2, 0, H, -D / 2, D / 2, 'thatch', t, 'd')
        with m.near():
            for u in (-L * 0.22, L * 0.22):
                m.box(u - 0.012, u + 0.012, 0, H + 0.008, -D / 2 - 0.008, D / 2 + 0.008, 'canvas', (0.75, 0.35, 0.12), 'dlr')


def truck():
    """a timber lorry, loaded"""
    m = M('truck')
    with m.painted():
        hull(m, [(2.6, 1.15, .75, 1.55), (3.0, 1.18, .70, 1.62), (4.35, 1.16, .66, 1.58), (4.55, 1.05, .70, 1.48)], shape=((0.96, 0.0), (1.0, 0.1), (1.0, 0.7), (0.98, 0.95), (0.94, 1.0)))
        cabin(m, (2.62, 4.45, 1.12, 1.57), (2.68, 4.18, 1.04, 2.72), windows='flr', dome=0.14, split=(0.36,))
    m.box(4.52, 4.58, 0.98, 1.42, -0.72, 0.72, 'paint', DK, '')
    for i in range(4):
        m.box(4.56, 4.60, 1.02 + i * 0.1, 1.06 + i * 0.1, -0.7, 0.7, 'paint', CHROME, '')
    bumper(m, 4.62, .66, 1.15, GREY, .28, .16)
    lamps(m, 4.71, .70, .88, .28, .16)
    m.box(-4.4, 3.0, 0.72, 0.95, -0.45, 0.45, 'paint', (0.18, 0.05, 0.04), '')
    m.box(2.2, 2.55, 0.95, 2.6, -1.1, 1.1, 'rust', W, '')
    for x in (-3.9, -1.2, 1.5):                             # the bunks
        m.box(x - 0.1, x + 0.1, 0.95, 1.12, -1.2, 1.2, 'rust', (0.7, 0.7, 0.72), '')
        for s in (-1, 1):
            m.box(x - 0.07, x + 0.07, 1.1, 2.75, s * 1.17 - 0.06, s * 1.17 + 0.06, 'rust', (0.7, 0.7, 0.72), '')
    r0 = 0.26
    for j in range(4):
        for i in range(4):
            z = -0.84 + i * 0.55 + (0.12 if j % 2 else 0.0)
            y = 1.12 + r0 + j * 0.46
            q = r0 * m.r.uniform(0.86, 1.05)
            m.log((-4.7 + m.r.uniform(-0.3, 0.3), y, z), (2.0 + m.r.uniform(-0.3, 0.1), y, z + 0.02), q, mul((1.15, 1.02, 0.92), m.r.uniform(0.75, 1.15)), 7, 'bark', q * 0.86)
    wheels(m, (3.55,), 0.50, 1.10, 0.28, (0.62, 0.63, 0.65), body=1.18)
    wheels(m, (-1.0, -2.15), 0.50, 1.10, 0.42, (0.62, 0.63, 0.65), arches=0)
    m.tube((2.45, 0.9, 1.0), (2.45, 3.1, 1.0), 0.06, 'paint', CHROME, 6)
    lamps(m, -4.42, .82, .30, .2, .14, False)
    with m.near():
        for s in (-1, 1):
            m.box(4.0, 4.1, 1.75, 2.25, s * 1.36 - 0.12, s * 1.36 + 0.12, 'paint', DK, '')
            m.box(1.4, 2.1, 0.55, 0.92, s * 0.8 - 0.25, s * 0.8 + 0.25, 'paint', GREY, '')
    m.hit(-4.8, 4.65, -1.25, 1.25, 3.0)
    return m


def snowmobile():
    m = M('snowmobile')
    with m.painted():
        hull(m, [(-0.25, .24, .32, .62), (0.35, .34, .28, .72), (0.95, .36, .26, .66), (1.35, .22, .30, .46)])
    glass(m, [(0.62, .72, .24), (0.62, .72, -.24), (0.38, 1.02, -.20), (0.38, 1.02, .20)])
    glass(m, [(0.62, .72, .24), (0.62, .72, -.24), (0.38, 1.02, -.20), (0.38, 1.02, .20)][::-1])
    m.box(-1.25, 0.1, 0.52, 0.74, -0.18, 0.18, 'canvas', (0.09, 0.09, 0.09), 'd')
    m.box(-1.4, -0.1, 0.02, 0.30, -0.20, 0.20, 'paint', DK, '')
    m.box(-1.45, 0.3, 0.30, 0.53, -0.24, 0.24, 'paint', (0.16, 0.16, 0.17), '')
    for s in (-1, 1):
        m.beam((0.4, 0.05, s * .46), (1.35, 0.05, s * .46), 0.12, 0.03, 'paint', (0.75, 0.1, 0.08))
        m.tube((1.35, 0.05, s * .46), (1.55, 0.22, s * .46), 0.03, 'paint', DK, 4)
        m.tube((0.85, 0.08, s * .46), (0.75, 0.42, s * .2), 0.03, 'paint', DK, 4)
        m.tube((0.30, 0.86, 0), (0.22, 0.90, s * .34), 0.018, 'paint', DK, 4)
    m.lamp((1.24, 0.52, 0), 0.05, (1.3, 1.25, 1.1), False)
    m.hit(-1.45, 1.4, -0.5, 0.5, 1.0)
    return m


def sledge():
    """a wooden sledge with a load under a hide"""
    m = M('sledge')
    wood = (0.95, 0.75, 0.55)
    for s in (-1, 1):
        m.beam((-1.2, 0.04, s * .32), (1.0, 0.04, s * .32), 0.05, 0.05, 'beam', wood)
        m.beam((1.0, 0.04, s * .32), (1.35, 0.36, s * .32), 0.05, 0.05, 'beam', wood)
        for x in (-1.0, -0.2, 0.7):
            m.beam((x, 0.05, s * .32), (x, 0.34, s * .30), 0.04, 0.04, 'beam', wood)
    m.box(-1.2, 1.0, 0.32, 0.37, -0.36, 0.36, 'boards', wood, '')
    m.stone((-0.3, 0.52, 0), 0.36, 'canvas', (0.55, 0.42, 0.30), 0.6, 8, 1.9)
    return m


def scooter():
    m = M('scooter')
    for x in (-0.62, 0.62):
        for s in (-1, 1):
            wheel(m, x, 0.24, s * 0.012, 0.24, 0.10, s, (0.7, 0.7, 0.72), 12)
    with m.painted():
        hull(m, [(-0.85, .10, .42, .66), (-0.55, .17, .34, .76), (-0.15, .16, .30, .74), (0.05, .13, .26, .50), (0.35, .14, .24, .34)])
        m.beam((0.36, 0.28, 0), (0.52, 0.95, 0), 0.34, 0.07, 'paint', BODY)
    m.box(-0.8, 0.0, 0.74, 0.83, -0.14, 0.14, 'canvas', (0.09, 0.08, 0.08), 'd')
    m.tube((0.62, 0.24, 0), (0.48, 1.0, 0), 0.03, 'paint', CHROME, 5)
    m.tube((0.46, 1.02, -.32), (0.46, 1.02, .32), 0.018, 'paint', DK, 4)
    m.lamp((0.58, 0.88, 0), 0.055, (1.2, 1.15, 1.0), False)
    m.tube((-0.1, 0.02, 0.18), (-0.1, 0.35, 0.05), 0.015, 'paint', DK, 3)
    return m


def boat_hull(m, st, layer, tint, deck=None, rim=None, inner=(0.75, 0.62, 0.48)):
    """an open boat: stations (x, half width at the gunwale, height of the gunwale, depth of the keel, half width at the bottom)"""
    out, inn = [], []
    for x, w, g, k, b in st:
        S = [(g, w), ((g + k) / 2, w * 0.92), (k + 0.06, b), (k, b * 0.35)]
        out.append([(x, y, z) for y, z in S] + [(x, y, -z) for y, z in S[::-1]])
        inn.append([(x, y + 0.05, z * 0.92) for y, z in S] + [(x, y + 0.05, -z * 0.92) for y, z in S[::-1]])
    m.loft(out, layer, tint, True, False)
    m.loft([r[::-1] for r in inn], 'boards', inner, True, False)
    for A, B, C, D in zip(out, out[1:], inn, inn[1:]):
        m.poly([A[0], B[0], D[0], C[0]][::-1], 'beam', rim or (0.7, 0.5, 0.35))
        m.poly([A[-1], B[-1], D[-1], C[-1]], 'beam', rim or (0.7, 0.5, 0.35))
    m.both(out[0], layer, tint)


def rowboat():
    m = M('rowboat')
    with m.painted():
        boat_hull(m, [(-1.9, .50, .52, .10, .38), (-1.0, .68, .48, .02, .5), (0.2, .70, .48, .0, .5), (1.2, .50, .55, .05, .3), (1.95, .05, .72, .30, .03)], 'boards', (1, 1, 1))
    for x in (-1.2, -0.2, 0.8):
        w = 0.62 if x < 0.5 else 0.5
        m.box(x - 0.13, x + 0.13, 0.34, 0.38, -w, w, 'boards', (0.9, 0.72, 0.5), '')
    with m.near():
        for s in (-1, 1):
            m.tube((-1.5, 0.42, s * .2), (1.0, 0.50, s * .35), 0.022, 'beam', (1.1, 0.9, 0.65), 5)
            m.box(-1.75, -1.35, 0.40, 0.43, s * .2 - 0.07, s * .2 + 0.07, 'beam', (1.1, 0.9, 0.65), '')
    m.hit(-1.9, 1.95, -0.7, 0.7, 0.7)
    return m


def longboat():
    """a long slim river boat with a mat roof"""
    m = M('longboat')
    boat_hull(m, [(-4.4, .30, .85, .25, .2), (-3.0, .62, .62, .05, .42), (0, .72, .56, .0, .5), (3.0, .55, .66, .06, .34), (4.8, .06, 1.25, .75, .03)], 'oldwood', (0.72, 0.52, 0.4))
    n = 8
    for i in range(4):
        x0, x1 = -2.0 + i * 0.75, -2.0 + (i + 1) * 0.75
        A = [(0.70 * math.cos(math.pi * j / n), 0.56 + 0.95 * math.sin(math.pi * j / n)) for j in range(n + 1)]
        for (a, b), (c, d) in zip(A, A[1:]):
            m.both([(x0, b, a), (x1, b, a), (x1, d, c), (x0, d, c)], 'palm', (1.0, 0.9, 0.7))
    for x in (-3.2, 1.6, 2.6):
        m.box(x - 0.13, x + 0.13, 0.42, 0.46, -0.55, 0.55, 'boards', (0.8, 0.62, 0.45), '')
    m.tube((-4.3, 0.95, 0.1), (-6.4, 0.0, 0.3), 0.03, 'paint', GREY, 5)
    m.box(-4.4, -3.9, 0.85, 1.2, -0.2, 0.2, 'paint', DK, '')
    m.hit(-4.4, 4.7, -0.7, 0.7, 1.4)
    return m


def fishboat():
    """a small wooden fishing boat with a wheelhouse, hauled out on trestles"""
    m = M('fishboat')
    with m.painted():
        boat_hull(m, [(-3.0, .95, 1.75, .85, .5), (-1.5, 1.20, 1.60, .55, .75), (0.4, 1.22, 1.60, .5, .75), (2.0, .85, 1.85, .6, .4), (3.3, .06, 2.25, 1.2, .03)], 'boards', (1, 1, 1))
    m.box(-2.9, 2.2, 1.45, 1.5, -1.0, 1.0, 'boards', (0.85, 0.72, 0.55), 'd')
    with m.push((-1.0, 1.5, 0)):
        cabin(m, (-0.9, 0.9, 0.72, 0.65), (-0.85, 0.75, 0.66, 1.75), (1.15, 1.12, 1.05), 'flrb', 0.09, (0.5,), 0.06, (0.55, 0.12, 0.09))
        m.box(-0.9, 0.9, 0, 0.66, -0.72, 0.72, 'boards', (1.25, 1.22, 1.15), 'ud')
        m.tube((0.2, 1.8, 0), (0.2, 4.2, 0), 0.05, 'beam', (0.9, 0.7, 0.5), 6)
        m.tube((0.2, 4.0, 0), (4.2, 0.65, 0), 0.012, 'paint', DK, 3)
        m.tube((0.2, 4.0, 0), (-1.9, 0.35, 0), 0.012, 'paint', DK, 3)
    for x in (-1.9, 1.3):
        m.beam((x, 0.12, -1.3), (x, 0.12, 1.3), 0.2, 0.24, 'beam', (0.7, 0.55, 0.4))
        m.beam((x, 0.24, 0), (x, 0.6, 0), 0.3, 0.3, 'beam', (0.7, 0.55, 0.4))
        for s in (-1, 1):
            m.beam((x, 0.1, s * 1.25), (x, 1.2, s * 1.02), 0.1, 0.1, 'beam', (0.7, 0.55, 0.4))
    m.hit(-3.0, 3.2, -1.25, 1.25, 3.0)
    return m


def cartw():
    """a two-wheeled wooden cart"""
    m = M('woodcart')
    wood = (0.82, 0.66, 0.5)
    m.box(-1.1, 1.0, 0.70, 0.76, -0.6, 0.6, 'boards', wood, '')
    for s in (-1, 1):
        q = [(-1.1, 0.76, s * .6), (1.0, 0.76, s * .6), (1.05, 1.18, s * .78), (-1.15, 1.18, s * .78)]
        m.both(q, 'boards', wood)
        m.beam((-1.1, 0.68, s * .42), (2.6, 0.62, s * .36), 0.08, 0.09, 'beam', wood)
        n, R = 12, 0.62
        c = [(R * math.cos(2 * math.pi * i / n), 0.62 + R * math.sin(2 * math.pi * i / n)) for i in range(n)]
        for i in range(n):
            a, b = c[i], c[(i + 1) % n]
            m.beam((*a, s * .82), (*b, s * .82), 0.07, 0.07, 'beam', mul(wood, 0.8), up=(0, 0, 1))
            if i % 2 == 0:
                m.beam((0, 0.62, s * .82), (*a, s * .82), 0.04, 0.05, 'beam', wood, up=(0, 0, 1))
        m.tube((0, 0.62, s * .74), (0, 0.62, s * .95), 0.1, 'beam', wood, 7)
    m.tube((0, 0.62, -.8), (0, 0.62, .8), 0.05, 'beam', wood, 5)
    m.stone((-0.05, 1.05, 0), 0.62, 'thatch', (1.4, 1.2, 0.72), 0.7, 9, 1.55)
    m.hit(-1.1, 1.1, -0.95, 0.95, 1.3)
    return m


ALL = {'pickup': pickup, 'jeep': jeep, 'car_a': lambda: car(0), 'car_b': lambda: car(1), 'car_c': lambda: car(2), 'van': van, 'camper': camper, 'tractor': tractor, 'haywagon': haywagon,
       'truck': truck, 'snowmobile': snowmobile, 'sledge': sledge, 'scooter': scooter, 'rowboat': rowboat, 'longboat': longboat, 'fishboat': fishboat, 'woodcart': cartw}

if __name__ == '__main__':
    for k, f in ALL.items():
        if not sys.argv[1:] or k in sys.argv[1:]:
            f().save()

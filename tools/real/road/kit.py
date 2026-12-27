"""The trackside kit: python3 tools/real/road/kit.py  ->  assets/real/models/trackside.glb (then: godot --import)
Every piece stands in the frame of meshes.py: x along the track, y up, z away from it, 0 = the road's edge.
Barrier pieces are 2 m long (x -1..1); world/real/barriers.gd lays them end to end along the road's edges."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from meshes import M, glb, lin, WHITE
GALV = (.93, .95, .97); DARK = (.55, .57, .60)
K = {}
WB = [(.100, 0), (.088, .008), (.036, .044), (.022, .062), (.020, .078), (.024, .094), (.040, .112), (.086, .142), (.094, .156)]; WB = WB + [(z, .312 - y) for z, y in WB[-2::-1]]
WL = [(.100, 0), (.036, .044), (.020, .078), (.040, .112), (.094, .156), (.040, .200), (.020, .234), (.036, .268), (.100, .312)]
def rails(m, pts, x0, x1, dz=0., cols=(GALV,) * 3, strips=('galv',) * 3, al=(1,) * 3):
    for k in range(3): m.sweep([(z - dz, y + .06 + .33 * k) for z, y in pts], x0, x1, strips[k], cols[k], al[k], flip=False)
def post(m, x, z, h, w=.10, d=.10, y0=-.6, strip='galv', col=DARK):
    """an I-beam, open to the sides"""
    m.box((x, (h + y0) / 2, z), (w, h - y0, .008), strip, col, faces='xXZzY'); m.box((x, (h + y0) / 2, z + d), (w, h - y0, .008), strip, col, faces='xXZzY'); m.box((x, (h + y0) / 2, z + d / 2), (.008, h - y0, d), strip, col, faces='xXY')
def bolt(m, x, y, z, r=.016): m.lathe([(r, -.012), (r * .8, .0), (0, .003)], (x, y, z), 'z', 'galv', DARK, 5)
def armco(paint=False):
    m = M(); rails(m, WB, -1, 1, cols=(GALV, WHITE if paint else GALV, GALV), strips=('galv', 'paint' if paint else 'galv', 'galv'), al=(1, 0 if paint else 1, 1))
    rails(m, WL, -1.0, -.70, .005, cols=((.86, .88, .90),) * 3)                 # the lap joint
    for k in range(3):
        for x in (-.94, -.76):
            for y in (.045, .267): bolt(m, x, .06 + .33 * k + y, .030)
        bolt(m, -.85, .06 + .33 * k + .156, .082, .02)
    post(m, -.85, .125, 1.09, .11, .13)
    # the back: spacers and a flat tie along the posts
    m.box((-.85, .55, .112), (.09, .9, .025), 'galv', DARK, faces='xX')
    m.box((0, 1.0, .275), (2., .07, .008), 'galv', DARK, faces='zZ'); return m
K['armco'] = {'thin': armco()}; K['armco_paint'] = {'thin': armco(True)}
def back():
    m = M(); m.sweep([(.10, .06), (.10, 1.03), (.06, 1.045), (.10, 1.06)], -1, 1, 'galv', DARK, smooth=False); post(m, -.85, .125, 1.09, .11, .13); m.box((0, 1.0, .275), (2., .07, .008), 'galv', DARK, faces='zZ'); return m
K['armco_back'] = {'thin': back()}                                              # behind a banner, a block or tyres
def banner():
    m = M(); n = 5; y = np.linspace(.055, 1.035, n + 1); z = .018 - .008 * np.sin(np.linspace(0, np.pi, n + 1)); X = np.linspace(-1, 1, 3); P, N, U, f = [], [], [], []
    for i in range(n + 1):
        for x in X: P.append((x, y[i], z[i])); N.append((0, 0, -1)); U.append((.5 - x / 2, 1 - (y[i] - y[0]) / (y[-1] - y[0])))
    for i in range(n):
        for j in range(2): a = i * 3 + j; f += [[a, a + 4, a + 1], [a, a + 3, a + 4]]
    m.add(P, N, U, WHITE, f)
    # the hem over the top rail
    m.add([(-1, y[-1], z[-1]), (1, y[-1], z[-1]), (1, 1.05, .07), (-1, 1.05, .07)], [(0, .8, -.6)] * 4, [(1, .02), (0, .02), (0, 0), (1, 0)], WHITE, [[0, 2, 1], [0, 3, 2]]); return m
K['banner'] = {'banner': banner()}
def block(joint):
    m = M(); a, b = (-.985, 1.) if joint < 0 else (-1., .985); pr = [(.03, -.4), (.02, .02), (.022, .96), (.05, 1.0), (.47, 1.0), (.498, .96), (.50, -.4)]; m.sweep(pr, a, b, 'concrete', (1.12, 1.10, 1.06), smooth=False, cap=True)
    x = -.55 if joint < 0 else .55
    m.tube((x - .09, .99, .26), (x - .09, 1.075, .26), .011, col=DARK, seg=4); m.tube((x + .09, .99, .26), (x + .09, 1.075, .26), .011, col=DARK, seg=4); m.tube((x - .10, 1.07, .26), (x + .10, 1.07, .26), .011, col=DARK, seg=4)
    e = a if joint < 0 else b; m.box((e, .5, .26), (.10, .5, .06), 'galv', DARK, faces='xXZz'); return m
K['block_a'] = {'kit': block(-1)}; K['block_b'] = {'kit': block(1)}
def stripe():                                                                   # paint on a concrete block's face
    m = M(); m.quad((1, .70, .016), (-1, .70, .016), (-1, .945, .0165), (1, .945, .0165), 'paint', WHITE, 0); return m
K['block_paint'] = {'kit': stripe()}
def tecpro():
    m = M(); r = .07; pr = [(.02 + r, .03), (.02 + r * .3, .03 + r * .3), (.02, .03 + r)]
    for y in (.42, .80): pr += [(.02, y - .03), (.055, y - .012), (.055, y + .012), (.02, y + .03)]
    pr += [(.02, 1.18 - r), (.02 + r * .3, 1.18 - r * .3), (.02 + r, 1.18), (.60 - r, 1.18), (.60 - r * .3, 1.18 - r * .3), (.60, 1.18 - r), (.60, .03)]
    m.sweep(pr, -.93, .93, 'plastic', WHITE, 0, smooth=False); e = [(z, y) for z, y in pr]
    for x, k in ((-.93, -1), (.93, 1)):                                         # rounded ends
        q = np.array([(x, y, z) for z, y in e]); o = np.array([(x + k * .055, .03 + (y - .03) * .95 + .03, .31 + (z - .31) * .80) for z, y in e]); n = len(q)
        for i in range(n - 1): m.quad(*((q[i], q[i + 1], o[i + 1], o[i]) if k > 0 else (q[i + 1], q[i], o[i], o[i + 1])), 'plastic', WHITE, 0)
        m.fan(o, (k, 0, 0), 'plastic', WHITE, 0)
    for y in (.25, .98):                                                        # straps, through to the next block
        m.box((0, y, .02), (2.0, .055, .022), 'belt', (1.6, 1.6, 1.6), faces='zyYxX'); m.box((0, y, .60), (2.0, .055, .02), 'belt', (1.6, 1.6, 1.6), faces='ZyYxX')
    for x in (-.45, .45): m.lathe([(.10, .0), (.10, .012), (.085, .02), (.045, .02), (.04, .0)], (x, 1.175, .31), 'y', 'plastic', (.35, .35, .37), 10)
    return m
K['tecpro'] = {'kit': tecpro()}
FULL = [(.155, .03), (.165, .0), (.205, -.002), (.262, .004), (.292, .03), (.300, .06), (.300, .15), (.292, .18), (.262, .206), (.205, .212), (.165, .21), (.155, .18)]
SIDE = [(.255, .004), (.292, .03), (.300, .06), (.300, .15), (.292, .18), (.255, .206)]
def tyres(belt=True, seg=14):
    m = M(); r = np.random.default_rng(5)
    for j in range(3):
        for k in range(5):
            c = (-.665 + j * .665 + r.normal() * .008, .01 + k * .212, .345 + r.normal() * .010); sh = .85 + r.random() * .4; m.lathe(FULL if k == 4 else SIDE, c, 'y', 'rubber', (sh, sh, sh), seg if k == 4 else 10)
    if belt:
        P = [(.024, .03), (.016, .25), (.022, .5), (.014, .74)]; m.sweep(P, -1, 1, 'belt', (1.2, 1.2, 1.2)); m.sweep([(.014, .74), (.020, .9), (.022, 1.03), (.05, 1.075), (.20, 1.085)], -1, 1, 'paint', WHITE, 0)
        for x in (-.8, 0, .8):
            for y in (.16, .60, .93): m.lathe([(.035, -.006), (.03, .002), (0, .004)], (x, y, .014), 'z', 'galv', GALV, 6)
        m.box((.985, .5, .012), (.05, .95, .008), 'belt', (.6, .6, .6), faces='zxX')
    return m
K['tyres'] = {'thin': tyres()}; K['tyres_bare'] = {'thin': tyres(False)}
def fpost():
    m = M(); post(m, 0, .56, 3.12, .07, .08, col=GALV); a = np.array([0, 3.10, .605]); b = np.array([0, 3.78, .20]); d = (b - a) / np.linalg.norm(b - a); R = np.array([[1, 0, 0], d, np.cross((1, 0, 0), d)]).T
    m.box((a + b) / 2, (.07, np.linalg.norm(b - a) + .06, .07), 'galv', GALV, faces='xXzZY', R=R); m.tube((0, 1.75, .66), (0, -.4, .88), .022, col=GALV, seg=5); m.box((0, .02, .68), (.24, .03, .40), 'galv', DARK, faces='xXzZY')
    for y in (1.45, 1.93, 2.41, 2.89): m.box((0, y, .553), (.05, .06, .03), 'galv', DARK, faces='xXzyY')
    return m
K['fence_post'] = {'kit': fpost()}
def net():
    m = M(); h = 2.10; z = .545; a = np.array([z, .98]); b = np.array([z, .98 + h]); c = np.array([.17, .98 + h + .60]); V = [1, 1 - h / 2.8, 0]
    P = [(-1, a[1], a[0]), (1, a[1], a[0]), (-1, b[1], b[0]), (1, b[1], b[0]), (-1, c[1], c[0]), (1, c[1], c[0])]
    m.add(P, [(0, 0, -1)] * 6, [(x > 0, V[i // 2]) for i, (x, _, _) in enumerate(P)], WHITE, [[0, 2, 1], [1, 2, 3], [2, 4, 3], [3, 4, 5]]); return m
K['fence_net'] = {'net': net()}


# ---- gantry, panels ---------------------------------------------------------------
BLACK = (.055, .057, .062); INK = (.02, .022, .026)
def truss(L=2., w=.27, cr=.026, dr=.013, bays=4, axis='x', strip='galv', col=GALV):
    """a box truss, L m, centred"""
    m = M(); q = [(-w, -w), (-w, w), (w, w), (w, -w)]; P = (lambda t, a, b: (t, a, b)) if axis == 'x' else (lambda t, a, b: (a, t, b))
    for a, b in q: m.tube(P(-L / 2, a, b), P(L / 2, a, b), cr, strip, col, 6)
    for i in range(bays):
        t0, t1 = -L / 2 + L * i / bays, -L / 2 + L * (i + 1) / bays
        for k in range(4):
            c, d = q[k], q[(k + 1) % 4]; c, d = (c, d) if (i + k) % 2 else (d, c); m.tube(P(t0, *c), P(t1, *d), dr, strip, col, 4)
        if i % 2 == 0:
            for k in range(4): m.tube(P(t0, *q[k]), P(t0, *q[(k + 1) % 4]), dr, strip, col, 4)
    return m
K['truss'] = {'kit': truss()}; K['truss_up'] = {'kit': truss(axis='y')}
def foot():
    m = M(); m.box((0, .30, 0), (1.3, .60, 1.3), 'concrete', (1, .98, .95), faces='xXzZY'); m.box((0, .62, 0), (.8, .04, .8), 'galv', DARK, faces='xXzZY'); return m
K['gantry_foot'] = {'kit': foot()}
def lights():                                                                   # five pods of start lights, under the beam; faces +z
    m = M()
    for k in range(5):
        x = (k - 2) * .62; m.box((x, 0, 0), (.50, 1.0, .16), 'plastic', INK)
        for y in (.24, -.24): m.lathe([(.17, .0), (.17, .10), (.155, .10), (.15, .02), (.09, .035), (0, .04)], (x, y, .08), 'z', 'plastic', (.10, .012, .012), 14)
        m.tube((x, .5, 0), (x, .85, 0), .02)
    m.box((0, .52, 0), (3.1, .05, .05), 'galv', GALV); return m
K['start_lights'] = {'clean': lights()}
def panel(w=1.30, h=.86):                                                       # a light panel's housing on its post; faces +z, its middle 2.62 m up
    m = M(); y = 2.62; m.tube((0, -.5, -.10), (0, 3.02, -.10), .045, seg=8); m.box((0, y, -.03), (w + .10, h + .10, .10), 'plastic', INK)
    m.box((0, y + h / 2 + .06, .09), (w + .12, .02, .26), 'plastic', INK); m.box((-w / 2 - .06, y, .06), (.02, h + .10, .20), 'plastic', INK); m.box((w / 2 + .06, y, .06), (.02, h + .10, .20), 'plastic', INK)
    m.box((0, 1.55, -.17), (.30, .42, .16), 'paint', (.75, .76, .78)); return m
K['light_panel'] = {'kit': panel()}

# ---- grandstands: blocks 5 m wide and 4 rows deep, put together to any size ---------
RISE, DEPTH, ROWS = .40, .80, 4
def seat(m, x, y, z, al=0.):
    c = WHITE; w = .205; q = [(z + .02, y + .41), (z + .05, y + .44), (z + .36, y + .42), (z + .41, y + .50), (z + .45, y + .80)]
    m.sweep(q, x - w, x + w, 'plastic', c, al, off=1.7)
    m.box((x, y + .22, z + .22), (.05, .40, .05), 'galv', DARK, faces='xXz')
def rows(aisle=False):
    m = M(); s = M(); x0, x1 = -2.5, 2.5; a = 1.45 if aisle else 2.5
    for r in range(ROWS):
        y = r * RISE; z = r * DEPTH; m.box((0, y - .03, z + DEPTH / 2), (5., .06, DEPTH), 'plate', (1, 1, 1), faces='Yzy'); m.box((0, y - RISE / 2 - .03, z + .01), (5., RISE - .04, .02), 'galv', DARK, faces='z')
        n = 8 if aisle else 10
        for i in range(n): seat(s, x0 + .25 + i * .5, y, z + .30)
        if aisle: m.box((2.0, y - RISE / 2, z - .16), (.95, .05, .34), 'plate', (1, 1, 1), faces='zYy'); m.box((2.0, y - .015, z + .015), (.95, .012, .05), 'paint', (.9, .75, .1), faces='zY')
    L = ROWS * np.hypot(RISE, DEPTH); an = np.arctan2(RISE, DEPTH); R = np.array([[1, 0, 0], [0, np.cos(an), np.sin(an)], [0, -np.sin(an), np.cos(an)]])
    for x in (-2.44, 0): m.box((x, ROWS * RISE / 2 - .42, ROWS * DEPTH / 2), (.07, .22, L), 'galv', DARK, faces='xXy', R=R)
    return {'kit': m, 'thin': s}
K['stand_rows'] = rows(); K['stand_aisle'] = rows(True)
def scaffold(h=2.):                                                             # one lift: 5 m x 3.2 m x 2 m, y 0..2
    m = M(); r = .025
    for x in (-2.44, 0.):
        for z in (.1, 1.65): m.tube((x, 0, z), (x, h, z), r, col=DARK, seg=5)
        m.tube((x, .1, 0), (x, .1, 3.2), r, col=DARK, seg=4); m.tube((x, h * .5, .1), (x, h - .05, 1.65), .018, col=DARK, seg=4); m.tube((x, h - .05, 1.65), (x, .1, 3.2), .018, col=DARK, seg=4)
    for z in (.1, 1.65): m.tube((-2.5, .16, z), (2.5, .16, z), r, col=DARK, seg=4)
    m.tube((-2.44, .1, 1.65), (0, h, 1.65), .018, col=DARK, seg=4); m.tube((0, h, .1), (2.5, .1, .1), .018, col=DARK, seg=4); return m
K['stand_scaffold'] = {'thin': scaffold()}
def rail(L, h=1.1, posts=3, y0=0.):
    m = M(); m.tube((-L / 2, y0 + h, 0), (L / 2, y0 + h, 0), .024, seg=6); m.tube((-L / 2, y0 + h * .55, 0), (L / 2, y0 + h * .55, 0), .018, seg=5); m.tube((-L / 2, y0 + .12, 0), (L / 2, y0 + .12, 0), .018, seg=5)
    for k in range(posts): x = -L / 2 + L * k / max(posts - 1, 1); m.tube((x, y0 - .05, 0), (x, y0 + h, 0), .022, seg=5)
    return m
def front():                                                                    # the walkway before the first row, its railing and a printed skirt
    m = rail(5.); m.move((0, 0, -1.15)); m.box((0, -.03, -.6), (5., .06, 1.2), 'plate', (1, 1, 1), faces='Yzy'); return m
K['stand_front'] = {'kit': front()}
K['stand_back'] = {'kit': rail(5.)}
def side():                                                                     # the railing up the side of 4 rows (in the plane x = 0)
    m = M(); H = ROWS * RISE; D = ROWS * DEPTH; m.tube((0, 1.1, 0), (0, H + 1.1, D), .024, seg=6); m.tube((0, .6, 0), (0, H + .6, D), .018, seg=5)
    for k in range(3): m.tube((0, H * k / 2 - .1, D * k / 2), (0, H * k / 2 + 1.1, D * k / 2), .022, seg=5)
    return m
K['stand_side'] = {'kit': side()}
def cloth(w, h, ny=2):
    m = M(); m.sweep([(0., 0), (-.015, h / 2), (0., h)], -w / 2, w / 2, 'fabric', WHITE, 0); return m
K['scrim'] = {'thin': cloth(5., 1.)}                                             # 5 m x 1 m of tinted cloth, to be scaled up
def roof(D=3.2):                                                                # one bay of roof, 5 m x 3.2 m, level at the front (y 0), z 0..3.2 rising a little
    m = M(); s = M(); rise = .30; n = 6; q = [(D * i / n, rise * i / n + .0) for i in range(n + 1)]
    for x0, x1, a, b in ((-2.5, 0, 0, .22), (0, 2.5, .22, 0)):                    # white membrane, ridged between the ribs
        P = np.array([(x, y + r, z) for z, y in q for x, r in ((x0, a), (x1, b))]); f = [[2 * i, 2 * i + 1, 2 * i + 3] for i in range(n)] + [[2 * i, 2 * i + 3, 2 * i + 2] for i in range(n)]; nn = np.cross(P[1] - P[0], P[2] - P[0]); nn = nn / np.linalg.norm(nn); nn = nn if nn[1] > 0 else -nn
        s.add(P, np.tile(nn, (len(P), 1)), s.uvs('fabric', P[:, 0], P[:, 2] * .05), (1, 1, 1), f)
    for x in (-2.5,): m.tube((x, .0, 0), (x, rise, D), .045, seg=6); m.tube((x, -.38, 0), (x, rise - .38, D), .03, seg=5); [m.tube((x, rise * k / 4 - (.38 if k % 2 else 0), D * k / 4), (x, rise * (k + 1) / 4 - (0 if k % 2 else .38), D * (k + 1) / 4), .016, seg=4) for k in range(4)]
    m.tube((-2.5, 0, 0), (2.5, 0, 0), .035, seg=6); return {'kit': m, 'thin': s}
K['stand_roof'] = roof()
def pole(): m = M(); m.tube((0, 0, 0), (0, 1, 0), .055, seg=8); return m
K['pole'] = {'kit': pole()}                                                     # 1 m, to be scaled up

# ---- along the fences ----------------------------------------------------------------
ORANGE = (.86, .30, .03); YELLOW = (.90, .66, .05); RED = (.70, .04, .035); GREEN = (.03, .13, .08)
def marshal():                                                                  # z from .95: a post on a small platform behind the fence
    m = M(); s = M(); h = 1.15; w = 2.4; d = 1.5; z0 = .98
    m.box((0, h, z0 + d / 2), (w, .08, d), 'plate', WHITE)
    for x in (-w / 2 + .05, w / 2 - .05):
        for z in (z0 + .05, z0 + d - .05): m.tube((x, -.6, z), (x, 3.25, z), .03, seg=6)
    for z in (z0 + .05, z0 + d - .05): m.tube((-w / 2, h + 1.05, z), (w / 2, h + 1.05, z), .022, seg=5)
    m.quad((w / 2, h + .06, z0 + .03), (-w / 2, h + .06, z0 + .03), (-w / 2, h + 1.0, z0 + .03), (w / 2, h + 1.0, z0 + .03), 'paint', ORANGE)
    s.add([(-w / 2 - .15, 3.12, z0 - .15), (w / 2 + .15, 3.12, z0 - .15), (w / 2 + .15, 3.42, z0 + d + .15), (-w / 2 - .15, 3.42, z0 + d + .15)], [(0, 1, -.2)] * 4, s.uvs('fabric', [0, 2.7, 2.7, 0], [0, 0, .2, .2]), ORANGE, [[0, 2, 1], [0, 3, 2]])
    for k, c in enumerate((YELLOW, (.05, .12, .5), GREEN, RED)):                  # the flags, rolled, in their holder
        x = -.8 + k * .16; m.tube((x, h + .7, z0 + d - .1), (x + .05, h + 1.75, z0 + d - .22), .012, 'wood', seg=5); s.box((x + .04, h + 1.45, z0 + d - .20), (.07, .55, .06), 'fabric', c)
    for k in range(4): m.box((w / 2 + .25 + k * .22, h - .14 - k * .26, z0 + d / 2), (.24, .04, .8), 'plate', WHITE)
    for z in (z0 + d / 2 - .42, z0 + d / 2 + .42): m.tube((w / 2, h, z), (w / 2 + 1.0, .0, z), .025, seg=5); m.tube((w / 2, h + 1., z), (w / 2 + 1.0, 1.0, z), .02, seg=5)
    extinguisher(m, .75, h + .04, z0 + d - .28); return {'kit': m, 'thin': s}
def extinguisher(m, x, y, z):
    m.lathe([(.085, 0), (.09, .02), (.09, .46), (.07, .54), (.03, .57), (.03, .62)], (x, y, z), 'y', 'paint', RED, 12); m.box((x, y + .64, z), (.10, .05, .04), 'plastic', INK); m.tube((x + .04, y + .62, z), (x + .11, y + .25, z + .03), .012, 'rubber', WHITE, 5)
K['marshal'] = marshal()
def extboard():                                                                 # two extinguishers and a red board, hung behind the barrier
    m = M(); extinguisher(m, -.14, .92, .74); extinguisher(m, .14, .92, .74); m.box((0, .90, .74), (.6, .05, .26), 'galv', DARK); m.tube((-.30, 0, .84), (-.30, 1.95, .84), .02, seg=5); m.tube((.30, 0, .84), (.30, 1.95, .84), .02, seg=5); m.box((0, 1.78, .83), (.62, .34, .02), 'paint', RED); return m
K['extinguishers'] = {'kit': extboard()}
def camera():                                                                   # a scaffold tower with a covered television camera; z from 1.0
    m = M(); s = M(); w = 1.7; h = 3.6; z0 = 1.05
    for x in (-w / 2, w / 2):
        for z in (z0, z0 + w): m.tube((x, -.6, z), (x, h + 1.1, z), .026, col=DARK, seg=6)
    for y in (.3, 1.4, 2.5, h - .1, h + .55, h + 1.05):
        for a, b in (((-w / 2, z0), (w / 2, z0)), ((w / 2, z0), (w / 2, z0 + w)), ((w / 2, z0 + w), (-w / 2, z0 + w)), ((-w / 2, z0 + w), (-w / 2, z0))): m.tube((a[0], y, a[1]), (b[0], y, b[1]), .022, col=DARK, seg=5)
    for k in range(3): y = .3 + k * 1.1; m.tube((-w / 2, y, z0), (w / 2, y + 1.1, z0), .018, col=DARK, seg=4); m.tube((w / 2, y, z0 + w), (w / 2, y + 1.1, z0), .018, col=DARK, seg=4); m.tube((-w / 2, y, z0 + w), (-w / 2, y + 1.1, z0), .018, col=DARK, seg=4)
    m.box((0, h, z0 + w / 2), (w, .06, w), 'wood', WHITE); s.sweep([(z0 - .03, h + .05), (z0 - .04, h + 1.05)], -w / 2, w / 2, 'fabric', (.04, .07, .16)); c = np.array([0, h + 1.42, z0 + .55])
    for a in (0, 2.1, 4.2): m.tube(c - (0, .15, 0), (c[0] + .45 * np.sin(a), h + .04, c[2] + .45 * np.cos(a)), .02, 'plastic', INK, 5)
    m.box(c, (.26, .30, .62), 'plastic', INK); m.tube(c + (0, .02, -.31), c + (0, .02, -.72), .11, 'plastic', INK, 12, caps=True, r2=.13); m.box(c + (0, .19, -.05), (.36, .04, .95), 'fabric', (.5, .52, .55)); m.box(c + (.02, .10, .42), (.24, .18, .10), 'plastic', INK)
    m.tube((-.5, h, z0 + w - .3), (-.5, h + 2.35, z0 + w - .3), .02, seg=5); n = 8; P = [(-.5, h + 2.5, z0 + w - .3)] + [(-.5 + 1.15 * np.sin(k * 2 * np.pi / n), h + 2.1, z0 + w - .3 + 1.15 * np.cos(k * 2 * np.pi / n)) for k in range(n)]
    s.add(P, [(0, 1, 0)] + [(.4 * np.sin(k * 2 * np.pi / n), .9, .4 * np.cos(k * 2 * np.pi / n)) for k in range(n)], s.uvs('fabric', np.array(P)[:, 0], np.array(P)[:, 2] * .08), (.92, .92, .9), [[0, 1 + k, 1 + (k + 1) % n] for k in range(n)]); return {'kit': m, 'thin': s}
K['camera'] = camera()
def crane():                                                                    # a small mobile crane ready to lift a car away; the boom leans towards -z (the track), z from 1.2
    m = M(); C = YELLOW; z = 3.1
    m.box((0, .85, z), (4.6, .45, 2.1), 'paint', C); m.box((-1.55, 1.65, z - .45), (1.3, 1.25, 1.05), 'paint', C); m.box((-1.55, 1.82, z - .45), (1.34, .70, 1.09), 'plastic', INK); m.box((-1.55, 2.30, z - .45), (1.36, .08, 1.12), 'paint', C)
    for x in (-1.5, 1.5):
        for zz in (z - 1.0, z + 1.0): m.lathe([(.0, -.13), (.30, -.13), (.33, -.16), (.50, -.14), (.55, -.08), (.55, .08), (.50, .14), (.33, .16), (.30, .13), (0, .13)], (x, .55, zz), 'z', 'rubber', WHITE, 14); m.lathe([(.29, .14), (.2, .17), (0, .17)], (x, .55, zz), 'z', 'paint', (.8, .8, .8), 10); m.lathe([(.0, -.17), (.2, -.17), (.29, -.14)], (x, .55, zz), 'z', 'paint', (.8, .8, .8), 10)
    for x in (-2.0, 2.0):
        m.box((x, .72, z), (.18, .16, 4.0), 'paint', C)
        for zz in (z - 1.95, z + 1.95): m.tube((x, .1, zz), (x, .75, zz), .05, seg=8); m.box((x, .06, zz), (.5, .08, .5), 'wood', WHITE)
    m.lathe([(.55, 1.05), (.55, 1.25), (.45, 1.3), (.45, 1.75), (0, 1.75)], (.6, 0, z), 'y', 'paint', C, 14); a = np.array([.6, 1.7, z + .5]); b = np.array([.3, 8.2, z - 3.6]); d = (b - a) / np.linalg.norm(b - a); u = np.array([1., 0, 0]); u -= d * (u @ d); u /= np.linalg.norm(u); R = np.array([u, d, np.cross(u, d)]).T; L = np.linalg.norm(b - a)
    for k, (w, t0, t1) in enumerate(((.42, 0, .45), (.34, .40, .74), (.26, .70, 1.0))): m.box(a + d * L * (t0 + t1) / 2, (w, L * (t1 - t0), w), 'paint', C if k < 2 else (.92, .92, .9), R=R)
    m.tube((.6, 1.5, z - .5), a + d * L * .33, .07, col=WHITE, seg=8); m.box(b + (0, .05, 0), (.34, .4, .4), 'paint', C); h = b + (0, -.3, 0); k = np.array([b[0], 3.9, b[2] - .1]); m.tube(h, k, .014, col=INK, seg=4); m.box(k, (.2, .34, .16), 'paint', RED)
    for q in ((-.7, -.5), (.7, -.5), (-.7, .5), (.7, .5)): m.tube(k - (0, .15, 0), k + (q[0], -1.35, q[1]), .018, 'fabric', (.85, .30, .04), 4)
    m.box((1.6, 1.45, z), (1.1, .75, 1.7), 'paint', C); m.box((2.18, 1.2, z), (.05, .5, 1.5), 'plastic', INK); return m
K['crane'] = {'clean': crane()}
def lamp():                                                                     # a cast-iron street lamp with two lanterns, 5.6 m
    m = M(); s = M(); G = GREEN; m.lathe([(.24, -.3), (.24, .12), (.19, .18), (.17, .55), (.12, .65), (.10, .9), (.075, 1.0), (.06, 2.6), (.075, 2.66), (.05, 2.74), (.042, 4.7), (.07, 4.76), (.04, 4.85), (.02, 5.25), (0, 5.32)], (0, 0, 0), 'y', 'paint', G, 10)
    for k in (-1, 1):
        P = [(0, 4.35), (.20 * k, 4.62), (.45 * k, 4.72), (.68 * k, 4.66)]
        for (a, b), (c, d) in zip(P[:-1], P[1:]): m.tube((a, b, 0), (c, d, 0), .02, 'paint', G, 5)
        x = .68 * k; m.lathe([(.03, 4.66), (.05, 4.58), (.20, 4.50), (.21, 4.46)], (x, 0, 0), 'y', 'paint', G, 8); s.lathe([(.19, 4.46), (.12, 4.02), (0, 4.0)], (x, 0, 0), 'y', 'plastic', (.93, .92, .86), 8); m.lathe([(.125, 4.04), (.10, 3.98), (.03, 3.92), (0, 3.86)], (x, 0, 0), 'y', 'paint', G, 8)
    return {'clean': m, 'thin': s}
K['lamp'] = lamp()
def signal():
    m = M(); m.tube((0, -.3, 0), (0, 3.4, 0), .055, 'paint', (.16, .17, .18), 8); m.box((0, 2.85, .16), (.30, .92, .20), 'plastic', INK); m.box((0, 2.85, .27), (.42, 1.06, .02), 'plastic', INK)
    for y, c in ((3.14, (.35, .02, .02)), (2.85, (.35, .20, .01)), (2.56, (.02, .28, .10))): m.lathe([(.115, .0), (.115, .13), (.105, .13), (.10, .02), (0, .035)], (0, y, .27), 'z', 'plastic', c, 12)
    m.box((.0, 1.95, .14), (.2, .42, .16), 'plastic', INK); m.box((0, 1.1, .10), (.11, .2, .09), 'paint', YELLOW); return m
K['signal'] = {'clean': signal()}
def cells(w, h, cw, ch, y, z=.0):
    """a sign's face, w x h m, middle at height y; UV in cells of tr_signs from the instance's own cell (kit_sign.gdshader)"""
    m = M(); m.add([(-w / 2, y - h / 2, z), (w / 2, y - h / 2, z), (w / 2, y + h / 2, z), (-w / 2, y + h / 2, z)], [(0, 0, 1)] * 4, [(0, ch), (cw, ch), (cw, 0), (0, 0)], WHITE, [[0, 1, 2], [0, 2, 3]]); return m
def signpost(w, h, cw, ch, y, poles):
    m = M()
    for x in poles: m.tube((x, -.3, -.04), (x, y + h * .4, -.04), .03, seg=6)
    return {'clean': m, 'sign': cells(w, h, cw, ch, y)}
K['sign'] = signpost(.62, .62, 1, 1, 2.35, (0,)); K['sign_board'] = signpost(2.8, .70, 4, 1, 2.6, (-1.0, 1.0)); K['sign_street'] = signpost(1.0, .125 * 1.0, 4, .5, 2.4, (0,))
m = M(); m.box((0, 0, 0), (1, 1, 1), 'plastic', WHITE, 0); K['led_back'] = {'clean': m}     # 1 m, to be scaled: the case of a board
K['led_board'] = {'led': cells(8., 1., 8, 1, 0.)}
def bollard(): m = M(); m.lathe([(.075, -.2), (.075, .78), (.09, .80), (.09, .86), (.06, .93), (0, .96)], (0, 0, 0), 'y', 'paint', (.10, .11, .12), 10); m.lathe([(.077, .62), (.077, .72)], (0, 0, 0), 'y', 'paint', (.92, .92, .9), 10); return m
K['bollard'] = {'clean': bollard()}
def bench():
    m = M()
    for k in range(4): m.box((0, .44, -.17 + k * .115), (1.8, .035, .095), 'wood', WHITE)
    for k in range(3): m.box((0, .58 + k * .125, .27 + k * .035), (1.8, .10, .03), 'wood', WHITE)
    for x in (-.72, .72): m.box((x, .22, 0), (.05, .44, .40), 'paint', GREEN, faces='xXzZ'); m.box((x, .66, .31), (.045, .46, .035), 'paint', GREEN)
    return m
K['bench'] = {'clean': bench().turn(np.pi)}
def bin_(): m = M(); m.lathe([(.20, .02), (.24, .08), (.25, .80), (.28, .82), (.28, .88), (.16, .92), (.14, .90)], (0, 0, 0), 'y', 'paint', GREEN, 12); return m
K['bin'] = {'thin': bin_()}
def hydrant(): m = M(); m.lathe([(.14, 0), (.14, .05), (.09, .08), (.09, .60), (.12, .64), (.12, .70), (.07, .80), (0, .84)], (0, 0, 0), 'y', 'paint', RED, 10); m.tube((-.17, .50, 0), (.17, .50, 0), .045, 'paint', RED, 8, caps=True); m.tube((0, .42, 0), (0, .42, .17), .055, 'paint', RED, 8, caps=True); return m
K['hydrant'] = {'clean': hydrant()}
def cone():
    m = M(); m.box((0, .02, 0), (.40, .04, .40), 'rubber', WHITE, faces='xXzZY')
    for r0, r1, y0, y1, c in ((.15, .115, .04, .24, ORANGE), (.115, .085, .24, .40, (.93, .93, .92)), (.085, .03, .40, .70, ORANGE)): m.lathe([(r0, y0), (r1, y1)], (0, 0, 0), 'y', 'plastic', c, 10)
    return m
K['cone'] = {'clean': cone()}

if __name__ == '__main__':
    import kit_pits; K.update(kit_pits.pieces())
    os.makedirs('assets/real/models', exist_ok=True); glb('assets/real/models/trackside.glb', K)

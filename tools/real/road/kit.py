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

if __name__ == '__main__':
    os.makedirs('assets/real/models', exist_ok=True); glb('assets/real/models/trackside.glb', K)

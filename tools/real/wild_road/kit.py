"""The off-road tracks' roadside kit: python3 tools/real/wild_road/kit.py  ->  assets/real/models/wild_road.glb (then: godot --import)
Made with tools/real/road/meshes.py, in its frame: x along the track, y up, z away from it (0 = the road's edge), metres; signs face
+z. Barrier pieces are 2 m long (x -1..1). The material names say what draws a piece (world/wild/road_kit.gd):
  kit, thin    the trim sheet tr_trackside, closed shapes / sheet metal seen from both sides
  own          the trim sheet wr_trim: stone, log, straw, cut (sawn ends)
  sign, cloth  cells of wr_signs: a board; tape, net and banners that hang and show from both sides
Vertex alpha 0: the instance's own colour tints it."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../road'))
import meshes
from meshes import M, WHITE, glb
meshes.STRIPS.update(stone=(0, 1024), log=(1024, 1344), straw=(1344, 1792), cut=(1792, 2048))
GALV = (.93, .95, .97); DARK = (.55, .57, .60); INK = (.05, .052, .058); RED = (.66, .05, .04); ORANGE = (.88, .27, .03); YELLOW = (.90, .66, .05); TAR = (.42, .38, .34)
K = {}
WB = [(.100, 0), (.088, .008), (.036, .044), (.022, .062), (.020, .078), (.024, .094), (.040, .112), (.086, .142), (.094, .156)]; WB = WB + [(z, .312 - y) for z, y in WB[-2::-1]]
TOP = .44  # the steel rail's lower edge


def beam(m, x0, x1, dz=0., col=GALV, al=0.):
    m.sweep([(z - dz, y + TOP) for z, y in WB], x0, x1, 'galv', col, al)
def bolt(m, x, y, z, r=.016): m.lathe([(r, -.012), (r * .8, .0), (0, .003)], (x, y, z), 'z', 'galv', DARK, 5)
def lap(m, col=(.86, .88, .90)):
    beam(m, -1., -.70, .005, col)
    for x in (-.94, -.76):
        for y in (.045, .267): bolt(m, x, TOP + y, .030)
# ---- steel guardrail: every second piece has the post
def rail(post, wood=False):
    m = M(); beam(m, -1, 1)
    if post and not wood:
        lap(m); m.box((-.85, .02, .165), (.11, 1.46, .008), 'galv', DARK, faces='xXZzY'); m.box((-.85, .02, .265), (.11, 1.46, .008), 'galv', DARK, faces='xXZzY'); m.box((-.85, .02, .215), (.008, 1.46, .10), 'galv', DARK, faces='xXY')
        m.box((-.85, TOP + .156, .125), (.09, .24, .08), 'galv', DARK, faces='xXYy')
    if post and wood:
        lap(m); m.box((-.85, .06, .30), (.18, 1.56, .20), 'wood', TAR, faces='xXzZY'); m.box((-.85, TOP + .15, .15), (.15, .34, .11), 'wood', TAR, faces='xXyYzZ')
    return m
K['rail_a'] = {'thin': rail(True)}; K['rail_b'] = {'thin': rail(False)}; K['rail_wood'] = {'thin': rail(True, True)}
def reflector():                                                                # on the rail, seen along the road
    m = M(); m.box((0, TOP + .156, .06), (.012, .10, .09), 'plastic', (.92, .92, .9)); m.box((-.008, TOP + .156, .052), (.006, .075, .06), 'plastic', (1.5, .35, .05), faces='x'); return m
K['reflector'] = {'kit': reflector()}
def rail_end():                                                                 # the rail dives into the ground: half a piece longer than the others
    m = M(); n = 7; X = np.linspace(-1, 1.4, n); q = np.array(WB); drop = np.r_[0, .02, .10, .24, .42, .60, .78]
    for a in range(n - 1):
        P = [(X[a], y + TOP - drop[a], z) for z, y in q] + [(X[a + 1], y + TOP - drop[a + 1], z) for z, y in q]; k = len(q); N = [(0, 0, -1)] * (2 * k)
        dz = np.gradient(q[:, 0]); dy = np.gradient(q[:, 1]); N = [(0, z / np.hypot(y, z), -y / np.hypot(y, z)) for y, z in zip(dy, dz)] * 2
        m.add(P, N, m.uvs('galv', [X[a]] * k + [X[a + 1]] * k, list(q[:, 1]) * 2, 0.), GALV, [t for i in range(k - 1) for t in ([i, i + k, i + 1], [i + 1, i + k, i + k + 1])], 0.)
    return m
K['rail_end'] = {'thin': rail_end()}
def mirrored(m):                                                                # the same piece for the other end
    q = M(); q.p = [a * (-1, 1, 1) for a in m.p]; q.n = [a * (-1, 1, 1) for a in m.n]; q.t = list(m.t); q.c = list(m.c); q.f = [f[:, ::-1] for f in m.f]; q.k = m.k; return q
K['rail_start'] = {'thin': mirrored(rail_end())}
# ---- wood: two round logs on thick posts
def wood(post):
    m = M(); s = m.rnd
    for y, r in ((.42, .085), (.78, .095)):
        a = s.normal(0, .012, 2); m.tube((-1.0, y + a[0], .13), (1.0, y + a[1], .13), r, 'log', (1.15, 1.08, 1.0), 9, caps=False)
    if post:
        m.tube((-.98, -.7, .32), (-.98, .93, .32), .115, 'log', (1.0, .95, .88), 9); m.fan([(-.98 + .115 * np.sin(t), .93, .32 + .115 * np.cos(t)) for t in np.linspace(0, 2 * np.pi, 10)[:-1]], (0, 1, 0), 'cut', WHITE)
        for y in (.42, .78): bolt(m, -.98, y, .04, .022)
    return m
def wood_post():
    m = M(); m.tube((0, -.7, .32), (0, .93, .32), .115, 'log', (1.0, .95, .88), 9); m.fan([(.115 * np.sin(t), .93, .32 + .115 * np.cos(t)) for t in np.linspace(0, 2 * np.pi, 10)[:-1]], (0, 1, 0), 'cut', WHITE); return m
K['wood_post'] = {'own': wood_post()}
K['wood_a'] = {'own': wood(True)}; K['wood_b'] = {'own': wood(False)}
# ---- concrete: a new-jersey block, painted stripes on every other one by its tint
def jersey(paint=False):
    m = M(); a, b = -.99, .99; pr = [(.02, -.35), (.02, .08), (.19, .30), (.235, .84), (.26, .87), (.37, .87), (.395, .84), (.44, .30), (.61, .08), (.61, -.35)]; m.sweep([(z, y) for z, y in pr], a, b, 'concrete', (1.10, 1.07, 1.02), smooth=False, cap=True)
    for x in (-.62, .62): m.box((x, .035, .02), (.32, .11, .01), 'plastic', (.03, .03, .03), faces='z')
    if paint:
        for k in range(4):
            x = -.75 + k * .5; m.quad((x + .25, .34, .194), (x, .34, .194), (x + .10, .80, .231), (x + .35, .80, .231), 'paint', WHITE, 0.)
    return m
K['block'] = {'kit': jersey()}; K['block_paint'] = {'kit': jersey(True)}
# ---- dry stone: a wall with a rough top of stones set on edge
def stone(seed, parapet=False):
    m = M(); r = np.random.default_rng(seed); h = .74 if not parapet else .62; w = .46 if not parapet else .42; n = 9; X = np.linspace(-1, 1, n); H = [(0, -.5), (0, .0), (.0, h * .5), (.0, h)]
    def face(sgn, z0, lean):
        P, N, U = [], [], []; Y = [-.5, 0., h * .33, h * .66, h]
        for i, x in enumerate(X):
            for j, y in enumerate(Y):
                e = 0 if i in (0, n - 1) else r.normal(0, .016); P.append((x, y, z0 + sgn * e + lean * max(y, 0) / h)); N.append((r.normal(0, .06), .08, -sgn)); U.append((x, -y))
        k = len(Y); f = [t for i in range(n - 1) for j in range(k - 1) for t in ([i * k + j, i * k + j + 1, (i + 1) * k + j + 1], [i * k + j, (i + 1) * k + j + 1, (i + 1) * k + j])]
        f = np.array(f) if sgn > 0 else np.array(f)[:, ::-1]; U = np.array(U); m.add(P, N, m.uvs('stone', U[:, 0] * sgn, U[:, 1], seed * .5), WHITE, f, 0.)
    face(1, .03, .05); face(-1, .03 + w, -.05)
    if parapet:                                                                 # a cap of cut slabs
        for x in (-.5, .5): m.box((x + r.normal(0, .004), h + .055 + r.normal(0, .005), .03 + w / 2), (.985, .12, w + .05), 'concrete' if False else 'stone', (1.22, 1.20, 1.16), 0., faces='xXYzZ')
    else:
        x = -1.
        while x < .97:
            t = min(r.uniform(.07, .16), 1. - x); hh = r.uniform(.17, .30); d = w * r.uniform(.78, .98); an = r.normal(.10, .07); ca, sa = np.cos(an), np.sin(an)
            q = M(); q.rnd = r; q.box((0, hh / 2 - .03, 0), (t * .94, hh, d), 'stone', tuple(np.full(3, r.uniform(.82, 1.25))), 0., faces='xXYzZ', R=np.array([[ca, sa, 0], [-sa, ca, 0], [0, 0, 1]]))
            m.join(q, (x + t / 2, h - .02, .03 + w / 2)); x += t
        m.quad((-1, h - .005, .03 + w), (1, h - .005, .03 + w), (1, h - .005, .03), (-1, h - .005, .03), 'stone', (.35, .35, .35))
    return m
K['stone_a'] = {'own': stone(1)}; K['stone_b'] = {'own': stone(2)}; K['stone_c'] = {'own': stone(3)}; K['parapet_a'] = {'own': stone(4, True)}; K['parapet_b'] = {'own': stone(5, True)}
# ---- the soft things at the funnel ends
def bale():                                                                     # 1 m x .46 x .5, lying; two strings
    m = M(); r = m.rnd; n = 6; X = np.linspace(-.5, .5, n); pr = np.array([(-.23, .02), (-.245, .12), (-.24, .38), (-.215, .46), (.215, .46), (.24, .38), (.245, .12), (.23, .02)])
    P = []; N = []; U = []; L = np.r_[0, np.cumsum(np.hypot(*np.diff(pr, axis=0).T))]
    for x in X:
        for (z, y), l in zip(pr, L):
            e = .012 * r.standard_normal(2); squeeze = .93 if abs(abs(x) - .3) < .02 else 1.; P.append((x + r.normal(0, .008), y * squeeze + e[0], z * squeeze + e[1])); nn = np.array([0, (y - .24) * 2.2, z * 2.2]); nn[np.argmin(np.abs(nn[1:])) + 1] *= .3; N.append(nn / np.linalg.norm(nn)); U.append((x, l))
    k = len(pr); U = np.array(U); m.add(P, N, m.uvs('straw', U[:, 0], U[:, 1] * .8), WHITE, [t for i in range(n - 1) for j in range(k - 1) for t in ([i * k + j, (i + 1) * k + j + 1, i * k + j + 1], [i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1])])
    for x, s in ((-.5, -1), (.5, 1)): m.fan([(x, y, z) for z, y in pr], (s, 0, 0), 'straw', (.92, .92, .9))
    for x in (-.17, .17):
        for a, b in zip(pr[:-1], pr[1:]): m.box((x, (a[1] + b[1]) / 2, (a[0] + b[0]) / 2), (.012, abs(a[1] - b[1]) + .012, abs(a[0] - b[0]) + .012), 'straw', (.10, .32, .55), faces='xXyYzZ')
    return m
K['bale'] = {'own': bale()}
def bale_round():
    m = M(); m.lathe([(0, -.6), (.5, -.6), (.60, -.56), (.64, -.4), (.645, 0), (.64, .4), (.60, .56), (.5, .6), (0, .6)], (0, .62, 0), 'x', 'straw', WHITE, 18); return m
K['bale_round'] = {'own': bale_round()}
def stack():                                                                    # five tyres on top of each other, strapped, the top one white or red
    m = M(); r = np.random.default_rng(7); F = [(.155, .03), (.165, .0), (.205, -.002), (.262, .004), (.292, .03), (.300, .06), (.300, .15), (.292, .18), (.262, .206), (.205, .212), (.165, .21), (.155, .18)]
    for k in range(5):
        c = (r.normal() * .018, .005 + k * .208, r.normal() * .018); s = .85 + r.random() * .4
        m.lathe(F if k == 4 else F[3:9], c, 'y', 'paint' if k in (4, 2) else 'rubber', WHITE if k in (4, 2) else (s, s, s), 14, 0. if k in (4, 2) else 1.)
    return m
K['tyre_stack'] = {'thin': stack()}
# ---- the cone: 70 cm, scaled down for the small ones; a soft base with cut corners, two bands that shine
def cone():
    m = M(); b = .19; c = .05; q = [(-b, -b + c), (-b + c, -b), (b - c, -b), (b, -b + c), (b, b - c), (b - c, b), (-b + c, b), (-b, b - c)]; top = [(x * .93, .038, z * .93) for x, z in q]
    for i in range(8): (x0, z0), (x1, z1) = q[i], q[(i + 1) % 8]; m.quad((x1, 0, z1), (x0, 0, z0), top[i], top[(i + 1) % 8], 'rubber', (1.5, 1.5, 1.5))
    m.fan(top, (0, 1, 0), 'rubber', (1.5, 1.5, 1.5))
    R = lambda y: .148 - (y - .04) * .158 / .66 + .0
    for y0, y1, col, st in ((.04, .235, ORANGE, 'plastic'), (.235, .365, (1.05, 1.05, 1.05), 'paint'), (.365, .465, ORANGE, 'plastic'), (.465, .555, (1.05, 1.05, 1.05), 'paint'), (.555, .70, ORANGE, 'plastic')):
        e = .003 if st == 'paint' else 0; m.lathe([(R(y0) + e, y0), (R(y1) + e, y1)], (0, 0, 0), 'y', st, col, 16)
    m.lathe([(R(.70), .70), (R(.70) - .008, .706), (.018, .706)], (0, 0, 0), 'y', 'plastic', ORANGE, 16); m.lathe([(.175, .038), (.155, .055), (R(.07), .07)], (0, 0, 0), 'y', 'plastic', ORANGE, 16); return m
K['cone'] = {'kit': cone()}


# ---- signs and posts: they face +z, their foot at 0 ------------------------------------------------------------------
def cells(w, h, cw, ch, y, z=.0, x=0., both=False):
    m = M(); q = [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)]; m.add(q, [(0, 0, 1)] * 4, [(0, ch), (cw, ch), (cw, 0), (0, 0)], WHITE, [[0, 1, 2], [0, 2, 3]]); return m
def back(m, w, h, y, z=-.012): m.quad((w / 2, y - h / 2, z), (-w / 2, y - h / 2, z), (-w / 2, y + h / 2, z), (w / 2, y + h / 2, z), 'galv', DARK)
def sign(w, h, cw, ch, y, poles, strip='galv', r=.03, plate=True):
    m = M()
    for x in poles: m.tube((x, -.4, -.045), (x, y + h * .42, -.045), r, strip, GALV if strip == 'galv' else (1, .95, .9), 7)
    if plate: back(m, w, h, y)
    return {'kit': m, 'sign': cells(w, h, cw, ch, y)}
K['sign'] = sign(.80, .80, 1, 1, 1.75, (0,)); K['sign_low'] = sign(.70, .70, 1, 1, .92, (-.22, .22), 'wood', .022); K['sign_tri'] = sign(.95, .95, 1, 1, 1.9, (0,), plate=False); K['sign_wide'] = sign(1.6, .8, 2, 1, 1.35, (-.62, .62), 'wood', .028)
def chevron(): return {'kit': sign(.62, .75, 1, 1, .98, (-.18, .18))['kit'], 'sign': cells(.62, .75, 1, 1, .98)}
K['chevron'] = chevron()
def delineator():                                                               # a white post with a black slanted band and a reflector on both faces
    m = M(); w = .12; d = .045
    def ring(y): return [(-w / 2, y, d / 2), (w / 2, y, d / 2), (w / 2, y, -d / 2), (-w / 2, y, -d / 2)]
    for y0, y1, c in ((-.3, .68, (1.05, 1.05, 1.02)), (.68, .90, (.045, .045, .05)), (.90, 1.02, (1.05, 1.05, 1.02))):
        a, b = ring(y0), ring(y1)
        for i in range(4): m.quad(a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i], 'plastic', c)
    m.fan(ring(1.02), (0, 1, 0), 'plastic', (1, 1, 1))
    for s in (1, -1): m.box((0, .79, s * (d / 2 + .003)), (.055, .15, .006), 'paint', (1.7, 1.7, 1.75) if s > 0 else (1.8, .5, .06), faces='zZ')
    return m
K['delineator'] = {'kit': delineator()}
def snow_pole():                                                                # a birch stick 2.4 m high with red bands
    m = M(); r = lambda y: .026 - .005 * y
    for y0, y1, c in ((-.4, 1.25, ORANGE), (1.25, 1.50, (1.1, 1.1, 1.1)), (1.50, 2.0, ORANGE), (2.0, 2.2, (1.1, 1.1, 1.1)), (2.2, 2.4, ORANGE)): m.tube((0, y0, 0), (0, y1, 0), r(y0), 'plastic', c, 6, r2=r(y1))
    m.lathe([(.016, 2.4), (0, 2.41)], (0, 0, 0), 'y', 'plastic', ORANGE, 6); return m
K['snow_pole'] = {'kit': snow_pole()}
def stake():
    m = M(); m.box((0, .42, 0), (.045, 1.44, .045), 'wood', (1.05, .98, .85), faces='xXzZY'); return m
K['stake'] = {'kit': stake()}
def ribbon(w=.075, y=.98, sag=.10, n=6, twist=1.):                              # tape between two stakes: x 0..1, to be stretched; hangs, flutters a little
    m = M(); X = np.linspace(0, 1, n + 1); P, N, U, f = [], [], [], []
    for i, x in enumerate(X):
        yy = y - sag * 4 * x * (1 - x); a = .5 * np.sin(x * 9.) * twist; dy, dz = np.cos(a) * w / 2, np.sin(a) * w / 2
        P += [(x, yy - dy, -dz), (x, yy + dy, dz)]; N += [(0, 0, 1)] * 2; U += [(x * 8, .46), (x * 8, .04)]
    for i in range(n): a = 2 * i; f += [[a, a + 2, a + 3], [a, a + 3, a + 1]]
    m.add(P, N, U, WHITE, f); return m
K['tape'] = {'cloth': ribbon()}
def net():                                                                      # 1 m of orange barrier net, x 0..1, to be stretched
    m = M(); X = np.linspace(0, 1, 5); P, N, U, f = [], [], [], []
    for x in X: s = .05 * 4 * x * (1 - x); P += [(x, .06, .0), (x, .55, .02 * np.sin(x * 7)), (x, 1.02 - s, .0)]; N += [(0, 0, 1)] * 3; U += [(x * 2 * .98 + .02, .985), (x * 2 * .98 + .02, .5), (x * 2 * .98 + .02, .015)]
    for i in range(4):
        for j in range(2): a = i * 3 + j; f += [[a, a + 3, a + 4], [a, a + 4, a + 1]]
    m.add(P, N, U, WHITE, f); return m
K['net'] = {'cloth': net()}
def frame():                                                                    # a banner of 2.5 m x .8 m on two stakes: Kit's own prints (kit_banner)
    m = M()
    for x in (-1.22, 1.22): m.box((x, .35, -.03), (.045, 1.5, .045), 'wood', (1.0, .95, .85), faces='xXzZY')
    m.box((0, 1.02, -.03), (2.5, .04, .03), 'wood', (1, .95, .85)); return m
K['banner_frame'] = {'kit': frame()}
def cp():                                                                       # a checkpoint's light: a flat case on a mast with three feet and sandbags; the light is added by gates
    m = M(); s = M(); y = 2.35; w, h = 1.10, 1.30; m.tube((0, .02, -.09), (0, y + h / 2, -.09), .038, seg=8)
    m.box((0, y, -.03), (w + .10, h + .10, .09), 'plastic', INK); m.box((0, y + h / 2 + .06, .06), (w + .12, .02, .20), 'plastic', INK)
    for x in (-1, 1): m.box((x * (w / 2 + .06), y, .05), (.02, h + .10, .16), 'plastic', INK)
    for a in (.5, 2.6, 4.7):
        e = np.array([np.sin(a) * .62, .02, np.cos(a) * .62 - .09]); m.tube((0, .62, -.09), e, .018, seg=6); m.tube((0, .22, -.09), e * .75 + np.array([0, .05, 0]), .012, seg=5)
        s.lathe([(0, .0), (.13, .015), (.155, .055), (.12, .10), (0, .115)], (e[0] * .92, 0, e[2] * .92), 'y', 'fabric', (.62, .54, .40), 9)
    m.box((0, 1.05, -.20), (.26, .34, .15), 'paint', YELLOW); return {'kit': m, 'thin': s}
K['cp_stand'] = cp()
def bag():
    m = M(); m.lathe([(0, -.03), (.13, .0), (.165, .05), (.13, .105), (0, .125)], (0, 0, 0), 'y', 'fabric', WHITE, 9, 0.); return m
K['bag'] = {'thin': bag()}
def strap():                                                                    # 1 m of flat strap down y, to be stretched
    m = M(); m.box((0, .5, 0), (.045, 1., .012), 'fabric', WHITE, 0., faces='xXzZ'); return m
K['strap'] = {'kit': strap()}
def blower():
    m = M(); m.box((0, .28, 0), (.62, .44, .42), 'plastic', (.75, .30, .04)); m.lathe([(.17, 0), (.19, .03), (.19, .10), (.16, .12), (.05, .10), (0, .10)], (0, .30, .20), 'z', 'plastic', INK, 12); m.tube((-.3, .32, 0), (-1.0, .22, .55), .14, 'fabric', (.05, .13, .4), 9)
    for x in (-.24, .24): m.box((x, .03, 0), (.05, .06, .46), 'rubber', INK)
    return m
K['blower'] = {'kit': blower()}
def clock():                                                                    # the timing board on a tripod, its figures an LED cell; faces +z
    m = M(); y = 1.85; m.box((0, y, -.07), (1.9, .62, .12), 'plastic', INK); m.box((0, y + .345, -.02), (1.94, .05, .22), 'paint', RED)
    for x in (-.65, .65): m.tube((x, y - .3, -.07), (x - .12, .0, .30), .022, seg=6); m.tube((x, y - .3, -.07), (x - .12, .0, -.45), .022, seg=6)
    SEG = {'a': (0, .2, 1), 'b': (.1, .1, 0), 'c': (.1, -.1, 0), 'd': (0, -.2, 1), 'e': (-.1, -.1, 0), 'f': (-.1, .1, 0), 'g': (0, 0, 1)}; D = {'0': 'abcdef', '1': 'bc', '2': 'abged', '3': 'abgcd', '4': 'fgbc', '5': 'afgcd', '8': 'abcdefg'}
    x = -.70
    for ch in '10:24:30':                                                       # seven segments, amber
        if ch == ':':
            for e in (-.08, .08): m.box((x - .055, y + e, .0), (.045, .045, .012), 'paint', (1.9, .75, .05), faces='Z')
            x += .10; continue
        for q in D[ch]: sx, sy, flat = SEG[q]; m.box((x + .02 + sx * .85, y + sy, .0), (.15, .038, .012) if flat else (.038, .165, .012), 'paint', (1.9, .75, .05), faces='Z')
        x += .245
    return m
K['clock'] = {'kit': clock()}
def extinguisher(m, x, y, z):
    m.lathe([(.085, 0), (.09, .02), (.09, .46), (.07, .54), (.03, .57), (.03, .62)], (x, y, z), 'y', 'paint', RED, 12); m.box((x, y + .64, z), (.10, .05, .04), 'plastic', INK); m.tube((x + .04, y + .62, z), (x + .12, y + .22, z + .02), .012, 'plastic', INK, 5)
def firepoint():                                                                # two extinguishers on a stand, a red board over them
    m = M()
    for x in (-.32, .32): m.box((x, .55, -.05), (.05, 1.75, .05), 'wood', (1, .95, .85), faces='xXzZY')
    m.box((0, .12, .04), (.72, .03, .24), 'wood', (1, .95, .85)); extinguisher(m, -.15, .14, .05); extinguisher(m, .15, .14, .05); m.box((0, 1.18, -.01), (.70, .42, .02), 'paint', RED); m.box((0, 1.18, .004), (.34, .10, .006), 'paint', (1.1, 1.1, 1.1), faces='Z'); m.box((0, 1.18, .004), (.10, .30, .006), 'paint', (1.1, 1.1, 1.1), faces='Z'); return m
K['firepoint'] = {'kit': firepoint()}
def flag():                                                                     # a feather flag 3.5 m high, a sponsor's print up its cloth (UV: up it, across it)
    m = M(); c = M(); at = lambda y: .60 * max(0, (y - 2.35) / 1.15) ** 2.1; Y = np.r_[0, 1.2, np.linspace(2.35, 3.5, 8)]
    for y0, y1 in zip(Y[:-1], Y[1:]): m.tube((at(y0), y0, 0), (at(y1), y1, 0), .017 - .0025 * y0, 'plastic', INK, 6)
    m.tube((-.34, .03, -.34), (.34, .03, .34), .016, 'galv', DARK, 5); m.tube((-.34, .03, .34), (.34, .03, -.34), .016, 'galv', DARK, 5); m.lathe([(.27, .035), (.30, .07), (.27, .115), (.17, .115), (.14, .07), (.17, .035)], (0, 0, 0), 'y', 'rubber', (1.6, 1.6, 1.6), 12)
    n = 14; k = 5; P, N, U, f = [], [], [], []
    for i, t in enumerate(np.linspace(0, 1, n)):
        y = .74 + 2.75 * t; x0 = at(y) + .012; x1 = .66 - .05 * max(0, t - .9) * 10
        for j in range(k): u = j / (k - 1); x = x0 + (x1 - x0) * u; P.append((x, y + (1 - t) ** 6 * .16 * u, .035 * np.sin(t * 6 + u * 2) * u)); N.append((0, 0, 1)); U.append((t, x / .66))
    for i in range(n - 1):
        for j in range(k - 1): a = i * k + j; f += [[a, a + 1, a + k + 1], [a, a + k + 1, a + k]]
    c.add(P, N, U, WHITE, f); return {'kit': m, 'flag': c}
K['flag'] = flag()
def tent():                                                                     # a marshals' folding tent, 3 x 3 m, a table and two chairs under it
    m = M(); s = M(); w = 1.45; h = 2.05
    for x in (-w, w):
        for z in (-w, w): m.box((x, h / 2, z), (.045, h, .045), 'galv', GALV, faces='xXzZ')
    a = (0, h + .95, 0); e = [(-w - .05, h, w + .05), (w + .05, h, w + .05), (w + .05, h, -w - .05), (-w - .05, h, -w - .05)]
    for i in range(4):
        p, q = np.array(e[i]), np.array(e[(i + 1) % 4]); n = np.cross(q - p, np.array(a) - p); n /= np.linalg.norm(n); s.add([p, q, a], [n] * 3, s.uvs('fabric', [0, 3, 1.5], [.2, .2, 0]), WHITE, [[0, 1, 2]], 0.); s.quad(p - (0, .26, 0), q - (0, .26, 0), q, p, 'fabric', WHITE, 0.)
    m.box((-.2, .73, -.5), (1.5, .03, .65), 'wood', WHITE); [m.tube((x, 0, z), (x, .72, z), .014, seg=5) for x in (-.88, .48) for z in (-.76, -.24)]; m.box((-.5, .83, -.5), (.34, .18, .26), 'plastic', INK); m.box((.1, .80, -.55), (.42, .12, .30), 'plastic', (.10, .20, .42))
    for x in (-.5, .35): m.box((x, .44, .35), (.44, .03, .42), 'fabric', (.12, .25, .15)); m.box((x, .72, .56), (.44, .42, .03), 'fabric', (.12, .25, .15)); [m.tube((x + i, 0, .35 + j), (x + i, .44, .35 + j), .012, seg=4) for i in (-.2, .2) for j in (-.18, .18)]
    return {'kit': m, 'thin': s}
K['tent'] = tent()
def sleeper():                                                                  # a baulk of timber, 2 m, that holds a ramp's edge, with an iron stake
    m = M(); m.box((0, -.06, .12), (1.98, .24, .22), 'wood', (.62, .52, .42), faces='xXzZY')
    for x in (-.6, .6): m.tube((x, -.5, .25), (x, .12, .25), .016, col=(.45, .38, .34), seg=5)
    return m
K['sleeper'] = {'kit': sleeper()}
def boulder(seed, n=2, flat=.72):                                               # stones: 1 m across, to be scaled; own UVs
    r = np.random.default_rng(seed); t = (1 + 5 ** .5) / 2; V = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]; V = [np.array(v) / np.linalg.norm(v) for v in V]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(n - 1):
        c = {}; G = []
        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in c: v = V[a] + V[b]; V.append(v / np.linalg.norm(v)); c[k] = len(V) - 1
            return c[k]
        for a, b, d in F: x, y, z = mid(a, b), mid(b, d), mid(d, a); G += [(a, x, z), (b, y, x), (d, z, y), (x, y, z)]
        F = G
    V = np.array(V); cut = r.standard_normal((9, 3)); cut /= np.linalg.norm(cut, axis=1)[:, None]; V *= (1 + r.normal(0, .06, len(V)))[:, None]
    for q in cut: e = np.maximum(V @ q - r.uniform(.55, .85), 0); V -= e[:, None] * q * .9
    V *= (.5, .5 * flat, .42); m = M(); V[:, 1] += .5 * flat * .55
    for f in F:                                                                 # flat faces
        a, b, d = V[list(f)]; nn = np.cross(b - a, d - a); nn /= np.linalg.norm(nn)
        if nn @ (a + b + d - V.mean(0) * 3) < 0: b, d, nn = d, b, -nn
        sm = [(v - (0, .15, 0)) / np.linalg.norm(v - (0, .15, 0)) for v in (a, b, d)]; m.add([a, b, d], [nn * .6 + s * .4 for s in sm], m.uvs('concrete', [v[0] * .5 + v[2] * .35 for v in (a, b, d)], [-v[1] * .5 + v[2] * .3 for v in (a, b, d)], .3), WHITE, [[0, 1, 2]], 0.)
    return m
for i, (s, n, fl) in enumerate(((11, 2, .7), (12, 2, .55), (13, 2, .85), (14, 1, .7))): K['pebble_%s' % 'abcd'[i]] = {'kit': boulder(s, n, fl)}
def headwall():                                                                 # the end of a culvert: a stone wall with a pipe, 3.2 m wide, top at 0
    m = M(); w = 1.6; h = 1.15; r = .36; n = 14; T = np.linspace(0, 2 * np.pi, n + 1); y0 = -.72
    ring = [(r * np.cos(t), y0 + r * np.sin(t)) for t in T]; out = []
    for t in T: c, s = np.cos(t), np.sin(t); k = min(w / max(abs(c), 1e-6), (h + (.0 if s > 0 else .35) + (y0 if s > 0 else -y0 - h)) / max(abs(s), 1e-6)); out.append((c * k, max(y0 + s * k, -h - .3)))
    for i in range(n): a, b, c, d = ring[i], ring[i + 1], out[i + 1], out[i]; q = np.array([(*a, 0), (*d, 0), (*c, 0), (*b, 0)]); m.add(q, [(0, 0, 1)] * 4, m.uvs('stone', q[:, 0], -q[:, 1], .2), WHITE, [[0, 1, 2], [0, 2, 3]], 0.)
    m.box((0, .05, -.18), (2 * w + .1, .12, .46), 'stone', (1.2, 1.18, 1.14), 0., faces='xXYzZy'); p = M(); p.lathe([(r, -1.5), (r, .06), (r + .06, .06), (r + .06, -.02)], (0, y0, 0), 'z', 'concrete', (.8, .8, .78), 14); return {'own': m, 'thin': p}
K['headwall'] = headwall()


if __name__ == '__main__':
    os.makedirs('assets/real/models', exist_ok=True); glb('assets/real/models/wild_road.glb', K)

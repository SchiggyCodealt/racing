"""The walled tracks' roadside kit: python3 tools/real/wild_road/kit_race.py  ->  assets/real/models/wild_race.glb (then: godot --import)
In the frame of kit.py (x along the road, y up, z away from it, 0 = the road's edge; signs face +z; barrier pieces x -1..1). Materials
as there, and: net (Monaco's fence), light (a lamp that shines, world/wild/road_kit.gd dims it by day), board (cells of wr_boards),
names (rows of wr_names)."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../road'))
import meshes
from meshes import M, WHITE, glb
meshes.STRIPS.update(stone=(0, 1024), log=(1024, 1344), straw=(1344, 1792), cut=(1792, 2048))
GALV = (.93, .95, .97); DARK = (.55, .57, .60); INK = (.05, .052, .058); RED = (.66, .05, .04); YELLOW = (.90, .66, .05); TAR = (.42, .38, .34); LAMP = (1., .93, .80)
K = {}


def cells(w, h, cw, ch, y, z=0., x=0.):
    m = M(); q = [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)]; m.add(q, [(0, 0, 1)] * 4, [(0, ch), (cw, ch), (cw, 0), (0, 0)], WHITE, [[0, 1, 2], [0, 2, 3]]); return m
# ---- barriers
def step():                                                                     # a motorway's concrete step barrier, .9 m
    m = M(); m.sweep([(.02, -.35), (.02, .20), (.10, .22), (.185, .88), (.20, .90), (.36, .90), (.375, .88), (.46, .22), (.54, .20), (.54, -.35)], -.995, .995, 'concrete', (1.06, 1.05, 1.03), smooth=False, cap=True)
    m.box((.99, .55, .28), (.03, .7, .16), 'rubber', (1.6, 1.6, 1.6), faces='zZY'); m.box((-.5, .935, .28), (.10, .07, .05), 'plastic', INK); m.box((-.5, .94, .28), (.106, .05, .036), 'paint', (1.9, .75, .06), faces='xX'); return m
K['step'] = {'kit': step()}
def white_wall():                                                               # the speedway's: concrete painted white, a rail of steel tubes before it, a blue line along its top
    m = M(); m.sweep([(.13, -.35), (.13, 1.06), (.15, 1.08), (.42, 1.08), (.44, 1.06), (.44, -.35)], -1, 1, 'paint', (.86, .86, .85), smooth=False)
    for y in (.16, .37, .58, .79): m.sweep([(.13, y - .09), (.03, y - .09), (.015, y - .075), (.015, y + .075), (.03, y + .09), (.13, y + .09)], -1, 1, 'paint', (.90, .90, .89), smooth=False)
    m.quad((1, .93, .128), (-1, .93, .128), (-1, 1.03, .128), (1, 1.03, .128), 'paint', WHITE, 0.)
    m.box((.97, .47, .012), (.05, .84, .012), 'galv', DARK, faces='zxX'); return m
K['white_wall'] = {'kit': white_wall()}
def oval_post():
    m = M(); m.box((0, 2.7, .42), (.11, 6.0, .13), 'galv', GALV, faces='xXzZ'); a, b = np.array([0, 5.65, .40]), np.array([0, 6.5, -.55]); d = (b - a) / np.linalg.norm(b - a); T = np.array([[1, 0, 0], d, np.cross((1, 0, 0), d)]).T
    m.box((a + b) / 2, (.09, np.linalg.norm(b - a), .10), 'galv', GALV, faces='xXzZY', R=T); return m
K['oval_post'] = {'kit': oval_post()}
def oval_net():
    m = M(); P, U = [], []; prof = [(.34, 1.06, 0.), (.34, 3.36, .82), (.34, 5.65, 1.64), (-.52, 6.42, 2.02)]
    for z, y, v in prof: P += [(-1, y, z), (1, y, z)]; U += [(0, 1 - v), (1, 1 - v)]
    m.add(P, [(0, 0, -1)] * 8, U, WHITE, [t for i in range(3) for t in ([2 * i, 2 * i + 2, 2 * i + 1], [2 * i + 1, 2 * i + 2, 2 * i + 3])]); c = M()
    for z, y, _ in prof[1:]: c.tube((-1, y, z - .02), (1, y, z - .02), .012, 'galv', DARK, 4)
    return {'net': m, 'kit': c}
K['oval_net'] = oval_net()
def lego(two):                                                                  # a quarry's blocks: rough concrete, studs on top, one row or two
    m = M(); r = np.random.default_rng(3)
    for j in range(2 if two else 1):
        for x0, x1 in (((-.99, .99),) if j == 0 else ((-.99, -.01), (.01, .99))):
            e = r.normal(0, .02); m.sweep([(.03 + e, .8 * j - (.35 if j == 0 else 0)), (.03 + e, .8 * j + .74), (.08 + e, .8 * j + .79), (.76 + e, .8 * j + .79), (.80 + e, .8 * j + .74), (.80 + e, .8 * j - (.35 if j == 0 else 0))], x0, x1, 'concrete', (.98, .93, .84), smooth=False, cap=True)
    y = .79 + (.8 if two else 0)
    for x in (-.5, .5): m.lathe([(.20, 0), (.18, .09), (0, .09)], (x, y, .42), 'y', 'concrete', (.95, .90, .82), 10)
    return m
K['lego_a'] = {'kit': lego(False)}; K['lego_b'] = {'kit': lego(True)}
def belt_wall():                                                                # three stacks of tyres behind a belt, as Monaco's (tools/real/road/kit.py tyres), for kilometres of them: only what is seen
    m = M(); r = np.random.default_rng(5); H = np.pi * .58
    for j in range(3):
        c = np.array((-.665 + j * .665, .01, .345)); a = .85 + r.random() * .3
        m.lathe([(.262, .852), (.300, .908), (.300, .998), (.262, 1.054), (.205, 1.060), (.155, 1.02), (.155, .90)], c, 'y', 'rubber', (a,) * 3, 12)
        m.lathe([q for k in range(4) for q in ((.255, .004 + k * .212), (.300, .06 + k * .212), (.300, .15 + k * .212))] + [(.255, .85)], c, 'y', 'rubber', (a * .9,) * 3, 6, arc=(-H, H))
    m.sweep([(.024, .03), (.016, .25), (.022, .5), (.014, .74)], -1, 1, 'belt', (1.2, 1.2, 1.2)); m.sweep([(.014, .74), (.020, .9), (.022, 1.03), (.05, 1.075), (.20, 1.085)], -1, 1, 'paint', WHITE, 0)
    for x in (-.8, 0, .8):
        for y in (.16, .60, .93): m.quad((x + .03, y - .03, .008), (x - .03, y - .03, .008), (x - .03, y + .03, .008), (x + .03, y + .03, .008), 'galv', GALV)
    m.box((.985, .5, .012), (.05, .95, .008), 'belt', (.6, .6, .6), faces='zxX'); return m
K['belt_wall'] = {'thin': belt_wall()}
def straw():                                                                    # kit.py's bale with fewer corners, for walls of them
    m = M(); r = m.rnd; X = np.linspace(-.5, .5, 4); pr = np.array([(-.23, .02), (-.245, .12), (-.24, .38), (-.215, .46), (.215, .46), (.24, .38), (.23, .02)]); k = len(pr)
    P = []; N = []; U = []; l = np.r_[0, np.cumsum(np.hypot(*np.diff(pr, axis=0).T))]
    for x in X:
        for (z, y), v in zip(pr, l):
            q = 1. if abs(x) > .4 else .955; e = .010 * r.standard_normal(2); P.append((x + r.normal(0, .008), y * q + e[0], z * q + e[1])); n = np.array([0, (y - .24) * 2.2, z * 2.2]); n[np.argmin(np.abs(n[1:])) + 1] *= .3; N.append(n / np.linalg.norm(n)); U.append((x, v))
    U = np.array(U); m.add(P, N, m.uvs('straw', U[:, 0], U[:, 1] * .8), WHITE, [t for i in range(3) for j in range(k - 1) for t in ([i * k + j, (i + 1) * k + j + 1, i * k + j + 1], [i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1])])
    for x, d in ((-.5, -1), (.5, 1)): m.fan([(x, y, z) for z, y in pr], (d, 0, 0), 'straw', (.92, .92, .9))
    for x in (-.167, .167): m.sweep([(z * .962 + (.006 if z > 0 else -.006), y * .955 + (.006 if y > .4 else 0)) for z, y in pr], x - .008, x + .008, 'straw', (.10, .32, .55), smooth=False)
    return m
K['straw'] = {'own': straw()}
def rw():                                                                       # two plastic blocks filled with water: the first takes the tint, the second is white
    m = M()
    for x0, x1, a in ((-.985, -.015, 0.), (.015, .985, 1.)):
        pr = [(.02, .06), (.02, .30), (.08, .36), (.11, .84), (.15, .90), (.37, .90), (.41, .84), (.44, .36), (.50, .30), (.50, .06)]; m.sweep(pr, x0, x1, 'plastic', WHITE if a == 0 else (1.06, 1.06, 1.04), a, smooth=False, cap=True); xm = (x0 + x1) / 2
        m.lathe([(.07, 0), (.07, .03), (0, .035)], (xm, .895, .26), 'y', 'plastic', INK, 8); m.box((xm, .60, .088), (.42, .05, .02), 'plastic', (.75, .75, .75), a, faces='zyY')
        for q in (-.27, .27): m.box((xm + q, .03, .26), (.16, .07, .42), 'plastic', (.3, .3, .3), 1., faces='zxX')
    return m
K['rw'] = {'kit': rw()}
def sea_wall():                                                                 # the promenade's: a low white wall with a coping, a rail of white tubes over it
    m = M(); m.sweep([(.05, -.4), (.05, .50), (.02, .51), (.02, .585), (.04, .60), (.40, .60), (.42, .585), (.42, .51), (.39, .50), (.39, -.4)], -1, 1, 'paint', (.88, .86, .80), smooth=False)
    m.box((-.98, .78, .22), (.05, .40, .05), 'paint', (.90, .91, .92), faces='xXzZ'); m.box((.02, .78, .22), (.05, .40, .05), 'paint', (.90, .91, .92), faces='xXzZ')
    for y, r in ((.97, .030), (.78, .018)): m.tube((-1, y, .22), (1, y, .22), r, 'paint', (.92, .93, .94), 7)
    return m
K['sea_wall'] = {'kit': sea_wall()}
def white_post():                                                               # whitewashed, a black foot
    m = M(); m.lathe([(.13, -.4), (.13, .16)], (0, 0, .52), 'y', 'paint', (.06, .06, .065), 9); m.lathe([(.13, .16), (.115, .92), (.08, 1.0), (0, 1.03)], (0, 0, .52), 'y', 'paint', (.95, .95, .92), 9); return m
K['white_post'] = {'kit': white_post()}
def noise_wall(kind):                                                           # 4 m of noise wall, 4 m high, behind the barrier
    m = M(); z = 1.35; m.box((-2, 1.95, z), (.18, 4.6, .20), 'galv', DARK, faces='xXzZY'); m.box((0, .15, z), (3.84, .9, .16), 'concrete', (.95, .94, .92), faces='zZY')
    if kind == 0:                                                               # ribbed panels
        for k in range(24): x = -1.84 + (k + .5) * .1533; m.box((x, 2.35, z - .04), (.085, 3.5, .09), 'fabric', WHITE, 0., faces='xXz')
        m.box((0, 2.35, z + .02), (3.84, 3.5, .06), 'fabric', (.55, .55, .55), 0., faces='zZ')
    else:                                                                       # boards lying, a gap between them
        for k in range(11): m.box((0, .78 + k * .318, z), (3.84, .29, .09), 'wood', (.80, .74, .66), faces='zZ')
    m.box((0, 4.13, z), (3.9, .07, .24), 'galv', DARK, faces='zZYy'); return m
K['noise_a'] = {'kit': noise_wall(0)}; K['noise_b'] = {'kit': noise_wall(1)}
def ramp_rail():                                                                # beside a ramp: painted planks on steel, 2 m
    m = M()
    for k, c in enumerate((0, 1, 0)): m.box((0, .24 + k * .30, .05), (1.99, .27, .05), 'wood', WHITE, 0. if c == 0 else 1., faces='zZYy')
    for x in (-.8, .8): m.box((x, .35, .12), (.08, 1.5, .08), 'galv', DARK, faces='xXzZY')
    return m
K['ramp_rail'] = {'kit': ramp_rail()}
# ---- lamps: their light panels are 'light'
def bulbs(P, w, h, n=(0, -1, 0), col=LAMP):
    m = M(); n = np.array(n, float); n /= np.linalg.norm(n); u = np.array([1., 0, 0]); v = np.cross(n, u); v /= np.linalg.norm(v)
    for p in P: p = np.array(p, float); m.add([p - u * w / 2 - v * h / 2, p + u * w / 2 - v * h / 2, p + u * w / 2 + v * h / 2, p - u * w / 2 + v * h / 2], [n] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], col, [[0, 1, 2], [0, 2, 3]])
    return m
def mast(double=False, H=9.6, arm=2.4):                                         # a street lamp: the arm reaches over the road (-z)
    m = M(); m.lathe([(.16, -.4), (.16, .5), (.10, .6), (.085, 3.), (.055, H)], (0, 0, 0), 'y', 'galv', DARK, 8); m.box((0, .9, -.10), (.10, .3, .02), 'plastic', INK); L = M()
    for s in ((-1, 1) if double else (-1,)): m.tube((0, H - .05, 0), (0, H + .28, s * arm), .035, col=DARK, seg=6); m.box((0, H + .30, s * (arm + .30)), (.30, .09, .78), 'plastic', (.30, .31, .33)); L.join(bulbs([(0, H + .19, s * (arm + .32))], .24, .62)); L.box((0, H + .222, s * (arm + .32)), (.27, .07, .66), 'plastic', LAMP, faces='xXzZ')
    return {'kit': m, 'light': L}
K['mast'] = mast(); K['mast_double'] = mast(True)
def flood():                                                                    # a floodlight mast of 27 m, its lamps towards -z and down
    m = M(); H = 26.; m.lathe([(.55, -.5), (.55, .4), (.40, .5), (.33, 9.), (.24, 18.), (.17, H)], (0, 0, 0), 'y', 'galv', GALV, 10); L = M(); n = np.array([0, -.62, -.78])
    for j in range(4):
        y = H - 1.9 + j * .95; m.box((0, y, -.22), (4.6, .10, .10), 'galv', DARK)
        for i in range(6): x = -2.0 + i * .8; c = np.array([x, y + .05, -.48]); m.box(c, (.62, .62, .20), 'plastic', INK, R=np.array([[1, 0, 0], [0, .78, .62], [0, -.62, .78]])); L.join(bulbs([c + n * .112], .52, .52, n))
    m.box((0, H - .6, .35), (2.6, .06, .9), 'plate', (.8, .8, .8)); [m.tube((x, H - .6, .78), (x, H + .45, .78), .02, seg=4) for x in (-1.25, 0, 1.25)]; m.tube((-1.25, H + .45, .78), (1.25, H + .45, .78), .02, seg=4); return {'kit': m, 'light': L}
K['flood'] = flood()
def bulkhead():                                                                 # a lamp for ramps, piers and bridges: 1 m of LED tube along x
    m = M(); m.box((0, 0, 0), (1., .06, .06), 'plastic', INK); return {'kit': m, 'light': bulbs([(0, 0, .034)], .96, .04, (0, 0, 1))}
K['led_tube'] = bulkhead()
def festoon():                                                                  # 4 m of bulbs on a wire, hanging .35 m
    m = M(); L = M(); X = np.linspace(-2, 2, 9); y = lambda x: -.35 * (1 - (x / 2) ** 2)
    for a, b in zip(X[:-1], X[1:]): m.tube((a, y(a), 0), (b, y(b), 0), .010, 'rubber', WHITE, 4)
    for i, x in enumerate(X[1:]): c = [(1, .78, .42), (1, .30, .20), (.45, .85, 1.), (1, .92, .35)][i % 4]; L.lathe([(0, -.15), (.05, -.12), (.055, -.08), (.025, -.03)], (x, y(x), 0), 'y', 'plastic', c, 6)
    return {'kit': m, 'light': L}
K['festoon'] = festoon()
def lantern():                                                                  # the glow in Monaco's street lamp (its two lanterns)
    L = M(); [L.lathe([(.165, 4.45), (.10, 4.06), (0, 4.04)], (k * .68, 0, 0), 'y', 'plastic', LAMP, 8) for k in (-1, 1)]; return {'light': L}
K['lantern'] = lantern()
# ---- boards
def hoarding():                                                                 # 6 x 3 m on timber legs; its lamps on arms under it
    m = M(); y = 3.0
    for x in (-2.3, 0, 2.3): m.box((x, 1.9, -.16), (.16, 5.4, .16), 'wood', TAR, faces='xXzZ'); m.tube((x, 3.2, -.2), (x, -.3, -1.6), .05, 'wood', TAR, 5)
    m.box((0, y, -.05), (6.16, 3.16, .06), 'galv', DARK); return {'kit': m, 'board': cells(6., 3., 4, 2, y)}
K['hoarding'] = hoarding()
def long_board(): m = M(); m.box((0, 0, -.06), (8.16, 1.16, .10), 'plastic', INK); return {'kit': m, 'board': cells(8., 2., 4, 1, 0.)}
m = M(); m.box((0, 0, -.06), (8.14, 2.14, .10), 'plastic', INK); K['long_board'] = {'kit': m, 'board': cells(8., 2., 4, 1, 0.)}
m = M(); m.box((0, 0, -.08), (12.16, .91, .14), 'plastic', INK); K['name_board'] = {'kit': m, 'names': cells(12., .75, 8, 1, 0.)}
def road_sign(w, h, cw, ch):                                                    # a motorway sign's face with its ribs, middle at 0, hung on a beam
    m = M(); m.box((0, 0, -.03), (w + .02, h + .02, .04), 'galv', DARK)
    for x in np.linspace(-w * .36, w * .36, 3): m.box((x, 0, -.12), (.08, h, .14), 'galv', DARK, faces='xXzyY')
    return {'kit': m, 'board': cells(w, h, cw, ch, 0.)}
K['way_sign'] = road_sign(5.6, 2.8, 4, 2); K['exit_sign'] = road_sign(2.8, 1.4, 2, 1); K['small_sign'] = road_sign(1.2, 1.2, 1, 1)
def leg():                                                                      # a gantry's leg, 1 m, to be stretched; its foot
    m = M(); m.box((0, .5, 0), (.34, 1., .34), 'galv', DARK, faces='xXzZ'); return m
K['leg'] = {'kit': leg()}; m = M(); m.box((0, .25, 0), (.95, .9, .95), 'concrete', (1, .99, .96), faces='xXzZY'); m.box((0, .72, 0), (.6, .05, .6), 'galv', DARK); K['leg_foot'] = {'kit': m}
# ---- tunnel
def fan():
    m = M(); m.lathe([(.36, -1.5), (.42, -1.5), (.42, 1.5), (.36, 1.5), (.36, -1.5)], (0, 0, 0), 'z', 'galv', GALV, 14); m.lathe([(0, -.55), (.12, -.5), (.13, -.3), (.36, -.28), (.36, .28), (.13, .3), (.12, .5), (0, .55)], (0, 0, 0), 'z', 'plastic', INK, 10)
    for x in (-.3, .3):
        for z in (-.8, .8): m.tube((x, .25, z), (x, .85, z), .025, seg=4)
    return m
K['fan'] = {'thin': fan()}
# ---- works: a beam of 1 m, a round pile
m = M(); m.box((0, .5, 0), (.22, 1., .22), 'wood', TAR, faces='xXzZ'); K['timber'] = {'kit': m}
m = M(); m.box((0, .5, 0), (1., 1., 1.), 'concrete', WHITE, 0., faces='xXzZyY'); K['cube'] = {'kit': m}


if __name__ == '__main__':
    os.makedirs('assets/real/models', exist_ok=True); glb('assets/real/models/wild_race.glb', K)
    p = 'assets/real/models/wild_race.glb.import'
    if not os.path.exists(p):
        s = open('assets/real/models/wild_road.glb.import').read().split('[params]')[1]; open(p, 'w').write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://assets/real/models/wild_race.glb"\n\n[params]' + s)

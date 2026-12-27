"""The pits of the trackside kit (kit.py): a garage building in 5 m bays, the pit wall's stands, the big screen, signs.
Frame of a bay: x along the building (-2.5..2.5), y up, z away from the track: its front (the pit lane) is z = 0, 8 m deep."""
import numpy as np
from meshes import M, WHITE
GALV = (.93, .95, .97); DARK = (.55, .57, .60); INK = (.02, .022, .026); PALE = (.90, .90, .88); GREY = (.42, .43, .45)
W, D, H0, H1 = 5., 8., 3.9, 3.3
def flat(m, a, b, c, d, col=WHITE):
    q = np.array([a, b, c, d], float); n = np.cross(q[1] - q[0], q[3] - q[0]); n /= np.linalg.norm(n); m.add(q, [n] * 4, [(0, 1), (1, 1), (1, 0), (0, 0)], col, [[0, 1, 2], [0, 2, 3]])
def bay(shut=False):
    m, g, l = M(), M(), M(); x0, x1 = -W / 2, W / 2; P = dict(strip='paint', col=PALE); top = H0 + 2 * H1
    # slabs, the piers between the garages, side walls inside
    m.box((0, -1.0, D / 2), (W, 2.0, D), 'concrete', (.95, .94, .92), faces='zZ'); m.box((0, .02, D / 2), (W, .04, D), 'paint', (.50, .52, .54), faces='Yz')
    for x in (x0 + .14, x1 - .14): m.box((x, H0 / 2, .20), (.28, H0, .40), **P, faces='xXz')
    m.box((x0 + .02, H0 / 2, D / 2 - .5), (.04, H0, D - 1.5), 'paint', (.80, .81, .82), faces='X'); m.box((x1 - .02, H0 / 2, D / 2 - .5), (.04, H0, D - 1.5), 'paint', (.80, .81, .82), faces='x')
    m.box((0, H0 - .30, .12), (W, .60, .24), 'paint', WHITE, 0, faces='zy')          # the team's colour above the door
    m.box((0, H0 - .02, D / 2), (W, .04, D), 'paint', (.30, .31, .33), faces='y')
    if shut:
        for k in range(12): m.box((0, .14 + k * .26, .30), (W - .56, .245, .04), 'paint', (.72, .74, .76), faces='zyY')
    else:
        back = D - 1.8; m.box((0, H0 / 2, back), (W - .1, H0, .06), 'paint', WHITE, 0, faces='z'); m.box((0, .55, back - .35), (4.2, 1.0, .6), 'paint', (.10, .11, .13)); m.box((0, 1.07, back - .35), (4.24, .05, .64), 'galv', GALV)
        for x in (-1.4, -.45, .5, 1.45): m.box((x, 1.45, back - .22), (.80, .50, .06), 'plastic', INK); flat(l, (x + .36, 1.24, back - .26), (x - .36, 1.24, back - .26), (x - .36, 1.66, back - .26), (x + .36, 1.66, back - .26), (.12, .30, .55))
        for x in (-1.3, 1.3): flat(l, (x - .7, H0 - .10, 1.2), (x + .7, H0 - .10, 1.2), (x + .7, H0 - .10, 1.45), (x - .7, H0 - .10, 1.45)); flat(l, (x - .7, H0 - .10, 3.6), (x + .7, H0 - .10, 3.6), (x + .7, H0 - .10, 3.85), (x - .7, H0 - .10, 3.85))
        for k in range(2):                                                         # tyres in their blankets, a tool chest
            for j in range(3): m.lathe([(.12, 0), (.30, .0), (.33, .04), (.33, .30), (.30, .34), (.12, .34)], (-1.95 + k * .72, .05 + j * .36, 1.35), 'y', 'rubber' if k else 'fabric', WHITE if k else (.06, .06, .07), 14)
        m.box((1.85, .52, 1.6), (.62, .95, 1.2), 'paint', (.62, .05, .045)); m.box((1.85, 1.02, 1.6), (.66, .05, 1.24), 'galv', GALV)
        for k in range(4): m.box((1.53, .22 + k * .22, 1.6), (.02, .02, 1.0), 'galv', GALV, faces='xyY')
        m.box((0, 2.95, 2.4), (3.6, .10, .10), 'galv', GALV); m.box((0, 2.95, 3.4), (3.6, .10, .10), 'galv', GALV)
    # two floors of glass behind balconies
    for f in range(2):
        y = H0 + f * H1; b = -1.25 if f == 0 else -.65; m.box((0, y + .11, (D + b) / 2), (W, .22, D - b), 'paint', PALE, faces='Yyz'); m.box((0, y + H1 - .16, .32), (W, .30, .10), 'paint', PALE, faces='z')
        flat(g, (x1, y + .22, .32), (x0, y + .22, .32), (x0, y + H1 - .30, .32), (x1, y + H1 - .30, .32))
        for x in (x0 + .03, -.83, .83): m.box((x, y + H1 / 2, .29), (.06, H1 - .4, .10), 'paint', (.16, .17, .19), faces='xXz')
        m.box((0, y + 1.05, .30), (W, .05, .07), 'paint', (.16, .17, .19), faces='zyY')
        flat(g, (x1, y + .24, b + .06), (x0, y + .24, b + .06), (x0, y + 1.22, b + .06), (x1, y + 1.22, b + .06)); m.box((0, y + 1.25, b + .06), (W, .05, .06), 'galv', GALV, faces='zyYZ')
        for x in (x0 + .04, 0.): m.box((x, y + .70, b + .08), (.05, 1.1, .04), 'galv', GALV, faces='xXzZ')
        m.box((x0 + .02, y + H1 / 2, D / 2 + .2), (.04, H1, D - .5), 'paint', PALE, faces='X')
        m.box((0, y + H1 / 2, D), (W, H1, .1), 'paint', PALE, faces='Z')            # the harbour side
        for x in (-1.25, 1.25): m.box((x, y + 1.75, D + .03), (1.6, 1.5, .08), 'paint', (.16, .17, .19), faces='xXyYZ'); flat(g, (x - .73, y + 1.07, D + .08), (x + .73, y + 1.07, D + .08), (x + .73, y + 2.43, D + .08), (x - .73, y + 2.43, D + .08))
    m.box((0, H0 / 2, D), (W, H0, .1), 'paint', PALE, faces='Z'); m.box((0, 1.1, D + .03), (1.1, 2.2, .06), 'paint', (.30, .32, .35), faces='xXyYZ')
    # the roof terrace: deck, railing, plant
    m.box((0, top + .10, (D - .65) / 2), (W, .20, D + .65), 'paint', PALE, faces='Yyz'); m.box((0, top + .22, D / 2), (W - .1, .03, D - .4), 'wood', WHITE, faces='Yz')
    for z in (-.55, D - .1):
        m.tube((x0, top + 1.25, z), (x1, top + 1.25, z), .025, seg=6); m.tube((x0, top + .75, z), (x1, top + .75, z), .016, seg=5)
        for x in (x0 + .05, 0.): m.tube((x, top + .2, z), (x, top + 1.25, z), .022, seg=5)
    return {'clean': m, 'glass': g, 'light': l} if not shut else {'clean': m, 'glass': g}
def end():
    """closes a side of the building (the plane x = 0, seen from both sides)"""
    m = M(); g = M(); top = H0 + 2 * H1
    m.box((0, top / 2 - .9, D / 2 + .1), (.16, top + 2.0, D - .1), 'paint', PALE); m.box((0, H0 + H1 + .2, D / 2 + .5), (.20, .25, D - 2), 'paint', WHITE, 0)
    for f in range(2):
        y = H0 + f * H1; b = -1.25 if f == 0 else -.65; m.box((0, y + .70, b / 2), (.06, 1.10, -b), 'paint', PALE, faces='xXzY')
    m.tube((0, top + 1.25, -.55), (0, top + 1.25, D - .1), .025, seg=6); m.tube((0, top + .75, -.55), (0, top + .75, D - .1), .016, seg=5); return {'clean': m}
def awning():
    """a sunshade on the roof terrace, 5 m x 3.2 m, y 0 = the terrace"""
    m, s = M(), M()
    for x, z in ((-2.2, 1.), (2.2, 1.), (-2.2, 4.2), (2.2, 4.2)): m.tube((x, 0, z), (x, 2.5, z), .035, seg=6)
    P = [(-2.5, 2.45, .7), (2.5, 2.45, .7), (2.5, 2.45, 4.5), (-2.5, 2.45, 4.5), (0, 3.15, 2.6)]
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): q = np.array([P[a], P[b], P[4]]); n = np.cross(q[1] - q[0], q[2] - q[0]); n /= np.linalg.norm(n); n = n if n[1] > 0 else -n; s.add(q, [n] * 3, s.uvs('fabric', [0, 4, 2], [0, 0, .2]), WHITE, [[0, 1, 2]], 0)
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)): s.quad(np.array(P[a]) - (0, .28, 0), np.array(P[b]) - (0, .28, 0), P[b], P[a], 'fabric', WHITE, 0)
    for x in (-1.1, 1.1): m.lathe([(.42, .72), (.42, .75), (0, .75)], (x, 0, 2.6), 'y', 'paint', WHITE, 12); m.tube((x, 0, 2.6), (x, .73, 2.6), .03, seg=6)
    return {'clean': m, 'thin': s}
def perch():
    """a team's stand at the pit wall: z = 0 at the wall's back, the screens look away from the track; x -2..2"""
    m, s, l = M(), M(), M(); m.box((0, .28, 1.0), (4., .5, 1.5), 'paint', (.10, .11, .13)); m.box((0, .55, 1.0), (4., .04, 1.5), 'plate', WHITE, faces='Yxz')
    m.box((0, 1.35, .40), (3.8, .10, .55), 'paint', WHITE, 0); m.box((0, .95, .22), (3.8, .75, .06), 'paint', WHITE, 0)
    for k in range(5): x = -1.5 + k * .75; m.box((x, 1.72, .32), (.66, .42, .05), 'plastic', INK); flat(l, (x - .30, 1.54, .35), (x + .30, 1.54, .35), (x + .30, 1.90, .35), (x - .30, 1.90, .35), (.12, .30, .55)); m.tube((x, .57, 1.15), (x, 1.05, 1.15), .03, seg=6); m.lathe([(.17, 0), (.17, .05), (0, .06)], (x, 1.05, 1.15), 'y', 'plastic', INK, 10)
    for x in (-1.95, 1.95): m.tube((x, .5, .2), (x, 2.75, .2), .035, seg=6); m.tube((x, .5, 1.7), (x, 2.65, 1.7), .035, seg=6)
    s.sweep([(-.10, 2.72), (.8, 2.86), (1.95, 2.62)], -2.05, 2.05, 'fabric', WHITE, 0); m.box((0, 2.62, -.08), (4.1, .32, .05), 'paint', WHITE, 0); return {'clean': m, 'thin': s, 'light': l}
def screen():
    """a big screen on trusses, 7.2 m x 4 m, facing -z, its foot at y 0"""
    m, l = M(), M(); m.box((0, 5.2, .25), (7.6, 4.4, .30), 'plastic', INK)
    flat(l, (3.6, 3.2, .09), (-3.6, 3.2, .09), (-3.6, 7.2, .09), (3.6, 7.2, .09))
    for x in (-3.2, 3.2):
        for z in (.55, 1.25): m.tube((x, 0, z), (x, 7.4, z), .045, seg=6)
        for k in range(6): m.tube((x, k * 1.2, .55 if k % 2 else 1.25), (x, (k + 1) * 1.2, 1.25 if k % 2 else .55), .025, seg=5)
        m.box((x, .4, 1.6), (1.4, .8, 1.4), 'concrete', (.95, .94, .92), faces='xXzZY')
    m.tube((-3.2, 7.2, .9), (3.2, 7.2, .9), .045, seg=6); m.tube((-3.2, 2.9, .9), (3.2, 2.9, .9), .045, seg=6); return {'clean': m, 'screen': l}
def pieces():
    return {'pit_bay': bay(), 'pit_shut': bay(True), 'pit_end': end(), 'pit_awning': awning(), 'pit_perch': perch(), 'big_screen': screen()}

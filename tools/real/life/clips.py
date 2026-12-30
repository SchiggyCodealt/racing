"""clips.py (v8.0): how people sit and stand and move: each clip is a loop of FRAMES poses (body.solve), made for each body.

A seated person's origin is on the seat, the floor FLOOR below it; a standing one's is on the ground. Both look along -z.
"""
import numpy as np
from body import *

FRAMES = 16
FLOOR = 0.43
# name: seconds for one loop
CLIPS = {'sit': 7.0, 'sit_lean': 8.0, 'sit_folded': 9.0, 'sit_clap': 1.5, 'sit_cheer': 1.7, 'sit_wave': 1.3, 'sit_film': 6.0, 'sit_flag': 2.2,
         'stand': 8.0, 'stand_folded': 9.0, 'stand_rail': 8.0, 'stand_hips': 8.0, 'stand_clap': 1.5, 'stand_cheer': 1.7, 'stand_film': 6.0, 'stand_flag': 1.8, 'stand_photo': 6.0}
NAMES = list(CLIPS)
# (v8.2) more of them, for the people of the wild tracks (tools/real/wild_places/people.py adds them at the end)
MORE = {'stand_walk': 1.1, 'stand_work': 3.2, 'stand_talk': 5.0}
STEP = 0.33     # m: half a walker's step; a loop takes them 4 x STEP on


def _sit_height(b):
    """How high the pelvis joint is above the seat when sitting."""
    if not hasattr(b, 'sit_h'):
        M = solve(b, dict(_sit(b, 0, 0.0), pelvis=(0, 0, 0)))
        sk = np.unique(b.q)
        k = sk[(b.W[sk][:, [0, 13, 16]].sum(1) > 0.9)]
        p = skin(M, b.v[k], b.W[k])
        b.sit_h = -np.sort(p[p[:, 2] > -0.12][:, 1])[20]
    return b.sit_h


def _sit(b, w, h, lean=0.0, sway=0.0, spread=0.13):
    s = b.h / 1.75
    y = h
    ank = b.jb[B['foL'], 1]
    legs = {}
    for S, g, o in (('L', -1, w % 2), ('R', 1, (w // 2) % 2)):
        legs[S] = {'ankle': (g * spread * (1.0 + 0.5 * o), -FLOOR + ank, -0.40 * s - 0.09 * o + 0.10 * (w % 3 == 2)), 'knee': (g * (0.25 + 0.2 * o), 1.0, -0.7), 'foot': (g * 0.3, 0, -1)}
        if b.h < 1.5:  # a child's feet hang
            legs[S]['ankle'] = (g * 0.09, -0.36 * s + ank * 0.5, -0.42 * s)
    p = {'pelvis': (0, y, 0.03), 'tilt': (-12 + lean * 0.5, 0, sway), 'spine': (8 + lean * 0.3, 0, -sway * 0.5), 'chest': (7 + lean * 0.2, 0, -sway * 0.3), 'neck': (2 - lean * 0.4, 0, 0), 'head': (-6 - lean * 0.45, 0, 0)}
    for S, g in (('L', -1), ('R', 1)):
        p[S] = dict(legs[S], hand=(g * 0.16, 0.18, -0.35))
    return p


def _stand(b, sway, lean=0.0, wide=0.13):
    ank = b.jb[B['foL'], 1]
    p = {'pelvis': (sway * 0.03, b.jb[0, 1] - 0.012 - abs(sway) * 0.006, 0.0), 'tilt': (lean * 0.4, 0, -sway * 2.5), 'spine': (1 + lean * 0.4, 0, sway * 2.0), 'chest': (2 + lean * 0.2, 0, sway * 1.4), 'neck': (3 - lean * 0.3, 0, 0), 'head': (-4 - lean * 0.6, 0, 0)}
    for S, g in (('L', -1), ('R', 1)):
        p[S] = {'ankle': (g * wide, ank, 0.03 - g * 0.05), 'knee': (g * 0.25, 0, -1), 'foot': (g * 0.35, 0, -1), 'hand': (g * 0.28, b.jb[0, 1] - 0.10, -0.06)}
    return p


def _stride(b, p, u, s):
    """Walking on the spot: a foot on the ground goes back evenly, the other one swings to the front."""
    A, ank = STEP * s, b.jb[B['foL'], 1]
    for S, g, o in (('L', -1, 0.0), ('R', 1, 0.5)):
        q = (u + o) % 1.0
        if q < 0.5:
            z, y = -A + 4 * A * q, 0.0
        else:
            w = (q - 0.5) * 2
            z, y = A - 2 * A * w * w * (3 - 2 * w), 0.11 * np.sin(np.pi * w) * s
        # (the heel comes up behind, the toes in front)
        p[S].update(ankle=(g * 0.085 * s, ank + y + 0.05 * s * max(0.0, z / A - 0.35), z), foot=(g * 0.12, -0.55 * max(0.0, z / A) + 0.2 * max(0.0, -z / A - 0.5), -1))
    p['pelvis'] = (0.012 * np.sin(2 * np.pi * u), b.jb[0, 1] - 0.045 * s + 0.016 * s * np.cos(4 * np.pi * u + np.pi), 0)


def clip(b, name):
    out = []
    s = b.h / 1.75
    seated = name.startswith('sit')
    h = _sit_height(b) if seated else 0.0
    var = int(b.h * 1000) % 4
    for f in range(FRAMES):
        t = f / FRAMES * 2 * np.pi
        sw = np.sin(t)
        s2 = np.sin(2 * t)
        kind = name.split('_')[1] if '_' in name else ''
        lean = {'lean': 30.0, 'cheer': 4.0, 'clap': 4.0, 'rail': 16.0, 'photo': 7.0, 'work': 62.0 + 14.0 * np.sin(t), 'walk': 5.0}.get(kind, 0.0)
        p = _sit(b, var, h, lean + sw * 1.5, sw * 1.6) if seated else _stand(b, 0.0 if kind in ('walk', 'work') else sw, lean)
        if kind == 'walk':
            _stride(b, p, t / (2 * np.pi), s)
        if kind == 'work':
            p['pelvis'] = (0, b.jb[0, 1] - 0.09 * s, 0.10 * s)
        # where the shoulders are, to place the hands from
        M = solve(b, p)
        sh = {S: M[B['ua' + S]] @ np.append(b.J['ua' + S], 1) for S in 'LR'}
        c = (sh['L'] + sh['R']) / 2
        eye = M[4] @ np.append((b.J['eyeL'] + b.J['eyeR']) / 2, 1)
        L, R = p['L'], p['R']
        for S, g in (('L', -1), ('R', 1)):
            a = p[S]
            if seated:  # hands on the thighs
                a.update(hand=(g * (0.135 + 0.02 * (var % 2)), h + 0.095 * s, -0.27 * s - 0.03 * g * (var - 1.5)), pole=(g * 1.0, -0.6, 0.5), fingers=(-g * 0.35, -0.12, -1), thumb=(-g * 1.0, 0.25, -0.2))
            else:
                a.update(hand=(g * (0.255 * s + 0.01 * sw), b.jb[0, 1] - 0.13 * s, -0.05 - 0.02 * g), pole=(g * 0.6, 0, 1), fingers=(-g * 0.05, -1, -0.15), thumb=(-g * 0.35, 0, -1))
        if kind == 'lean':
            for S, g in (('L', -1), ('R', 1)):
                p[S].update(hand=(g * 0.035, h + 0.13 * s + 0.01 * s2, -0.47 * s), pole=(g * 1.0, -0.7, 0.2), fingers=(-g * 0.6, -0.2, -0.7), thumb=(-g * 0.2, 1, 0))
        elif kind == 'folded':
            y = c[1] - 0.245 * s
            z = c[2] - 0.215 * s
            L.update(hand=(0.085 * s, y + 0.02, z + 0.01), pole=(-1, -0.8, 0.1), fingers=(1, 0.15, 0.25), thumb=(0, 1, -0.2))
            R.update(hand=(-0.085 * s, y - 0.025, z - 0.035), pole=(1, -0.8, 0.1), fingers=(-1, 0.12, 0.2), thumb=(0, 1, -0.2))
        elif kind == 'rail':
            for S, g in (('L', -1), ('R', 1)):
                p[S].update(hand=(g * 0.2, 1.08, -0.45), pole=(g * 1.0, -0.6, 0.3), fingers=(-g * 0.4, -0.35, -1), thumb=(-g * 1, 0.2, 0))
        elif kind == 'hips':
            for S, g in (('L', -1), ('R', 1)):
                p[S].update(hand=(g * 0.185 * s, b.jb[0, 1] + 0.07 * s, -0.03), pole=(g * 1.0, 0, 0.45), fingers=(-g * 0.45, -0.45, -0.8), thumb=(-g * 0.3, 0.2, 1))
        elif kind == 'clap':
            o = 0.055 + 0.075 * (0.5 + 0.5 * np.cos(4 * t))
            for S, g in (('L', -1), ('R', 1)):
                p[S].update(hand=(g * o, c[1] - 0.10 * s + 0.01 * sw, c[2] - 0.33 * s), pole=(g * 1.0, -0.8, 0.2), fingers=(-g * 0.12 - g * 0.1 * (o < 0.07), 0.75, -0.6), thumb=(g * 0.12, 0.6, 0.75))
        elif kind == 'cheer':
            for S, g in (('L', -1), ('R', 1)):
                v = np.sin(2 * t + g * 0.5)
                p[S].update(hand=(sh[S][0] + g * (0.13 + 0.07 * v), sh[S][1] + (0.44 + 0.05 * np.cos(2 * t)) * s, sh[S][2] - 0.12 - 0.04 * v), pole=(g * 1.0, 0.1, -0.35), fingers=(g * 0.12 * v, 1, -0.1), thumb=(-g * 1, 0, 0.2))
            p['head'] = (-10, 0, 0)
        elif kind == 'wave':
            v = np.sin(2 * t)
            R.update(hand=(sh['R'][0] + 0.12 + 0.13 * v, sh['R'][1] + 0.40 * s, sh['R'][2] - 0.13), pole=(1, -0.2, -0.2), fingers=(0.45 * v, 1, -0.1), thumb=(-1, 0.45 * v, 0.1))
        elif kind in ('film', 'photo'):
            d = 0.36 if kind == 'film' else 0.165
            for S, g in (('L', -1), ('R', 1)):
                p[S].update(hand=(g * (0.075 if kind == 'film' else 0.085), eye[1] - (0.075 if kind == 'film' else 0.085) + 0.004 * sw, eye[2] - d * s), pole=(g * 0.75, -1, 0), fingers=(-g * 0.3, 1, 0) if kind == 'photo' else (-g * 0.35, 0.85, -0.25), thumb=(0, 0, 1) if kind == 'photo' else (-g * 0.4, 0.1, 0.9))
            p['head'] = (0 if kind == 'photo' else -3, 0, 0)
        elif kind == 'walk':
            for S, g, q in (('L', -1, 0.0), ('R', 1, np.pi)):
                v = np.cos(t + q)
                p[S].update(hand=(g * 0.25 * s, b.jb[0, 1] + (-0.10 + 0.05 * abs(v)) * s, (0.02 + 0.20 * v) * s - 0.04), pole=(g * 0.4, 0, 1), fingers=(0, -1, -0.35), thumb=(-g * 0.35, 0, -1))
        elif kind == 'work':
            for S, g in (('L', -1), ('R', 1)):
                v = np.sin(t + (0.5 if g > 0 else 0.0))
                p[S].update(hand=(g * (0.10 + 0.05 * v), (0.34 - 0.18 * v) * s, -0.50 * s - 0.06 * v), pole=(g * 1.0, 0.2, 0.4), fingers=(-g * 0.2, -1, -0.4), thumb=(-g * 0.5, 0, -1))
        elif kind == 'talk':
            v, w = np.sin(t + 0.6), np.sin(2 * t)
            R.update(hand=(0.17 * s + 0.07 * w, c[1] + (-0.27 + 0.09 * v) * s, c[2] - (0.30 + 0.05 * w) * s), pole=(1, -0.9, 0.25), fingers=(-0.25 + 0.3 * w, 0.35, -1), thumb=(-0.3, 1, 0.1))
            L.update(hand=(-0.185 * s, b.jb[0, 1] + 0.07 * s, -0.03), pole=(-1.0, 0, 0.45), fingers=(0.45, -0.45, -0.8), thumb=(0.3, 0.2, 1))
            p['head'] = (-4 + 3 * w, 6 * v, 0)
        elif kind == 'flag':
            a = np.radians(28 * np.sin(t))
            R.update(hand=(sh['R'][0] + 0.05 + 0.16 * np.sin(t), sh['R'][1] + 0.20 * s, sh['R'][2] - 0.26), pole=(1, -1, 0.1), fingers=(-0.35, 0.05, -1), thumb=(np.sin(a), np.cos(a), -0.25))
            if not seated:
                L.update(hand=(-0.27, b.jb[0, 1] - 0.05, -0.12))
        out.append(solve(b, p))
    return np.array(out)

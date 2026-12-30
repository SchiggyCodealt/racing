"""wkit.py (v8.2): the building kit of the wild lands: tools/real/landmarks/kit.py (faces, lofts, tubes, frames) with its own materials,
levels of detail, timber, walls with openings, roofs that carry snow, and the way into the game (.bin -> pack.gd -> .res).

A model stands with its front towards +z, its zero on the ground, metres. M.t is the list of the present level:
  base   always drawn;  near   details, up to about 100 m;  snow   what lies on roofs and sills, only in the snow
  move_<name>   a part that turns or runs (a wheel, a cabin), about its own origin
Corners: colour = tint / 2, alpha = layer; UV2 = (open sky, paint): paint 1 takes the colour of the thing (each house its own),
on a window layer it is the window's own number."""
import contextlib
import json
import math
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'landmarks'))
import bpy  # noqa: E402,F401  (brings mathutils)
import kit as K  # noqa: E402
from kit import cross, dot, norm, sub  # noqa: E402,F401

LAYERS = {n: i for i, n in enumerate(['boards', 'oldwood', 'siding', 'vboard', 'beam', 'logwall', 'door', 'bark', 'plaster', 'oldplaster', 'mud', 'mudbrick',
                                      'rubble', 'fieldstone', 'blocks', 'drystone', 'ashlar', 'concrete', 'slate', 'tiles', 'slabs', 'iron', 'rustiron', 'thatch',
                                      'palm', 'rust', 'paint', 'rock', 'redrock', 'canvas', 'snow', 'firewood', 'logends', 'grime', 'win', 'signs'])}
TILE = dict(boards=2.0, oldwood=2.2, siding=1.7, vboard=1.8, beam=1.6, logwall=1.7, door=2.4, bark=1.2, plaster=3.0, oldplaster=3.0, mud=2.4, mudbrick=2.6, rubble=2.6,
            fieldstone=2.6, blocks=3.0, drystone=1.7, ashlar=3.0, concrete=3.6, slate=2.4, tiles=2.4, slabs=2.6, iron=2.0, rustiron=2.4, thatch=2.4, palm=2.2, rust=2.0, paint=2.5,
            rock=3.5, redrock=7.0, canvas=0.9, snow=2.5, firewood=1.5, logends=1.6, grime=1.0, win=1.0, signs=1.0)
SIGNS = {'fuel': (0, 'FUEL', (196, 40, 34), (240, 236, 224), 0), 'garage': (1, 'GARAGE', (34, 60, 92), (236, 232, 220), 0), 'cafe': (2, 'CAFE', (46, 66, 48), (232, 206, 140), 1),
         'hotel': (3, 'GASTHOF', (222, 212, 190), (92, 52, 28), 1), 'sawmill': (4, 'SAWMILL', (208, 190, 150), (70, 44, 26), 1), 'lodge': (5, 'LODGE', (70, 44, 28), (236, 214, 160), 1),
         'rally': (6, 'TRACK RUSH', (20, 24, 32), (250, 206, 40), 0), 'service': (7, 'SERVICE', (232, 232, 228), (180, 30, 30), 0), 'fish': (8, 'FRESH FISH', (232, 236, 238), (30, 70, 110), 1),
         'market': (9, 'MARKET', (230, 190, 80), (70, 30, 20), 1), 'mine': (10, 'No 3 SHAFT', (222, 218, 204), (30, 30, 30), 0), 'marshal': (11, 'MARSHAL', (238, 110, 24), (20, 20, 20), 0),
         'clock': (12, '', 0, 0, 0)}
K.LAYERS.clear()
K.LAYERS.update(LAYERS)
K.TILE.clear()
K.TILE.update(TILE)
K.MATS = ('arch', 'cut', 'glass', 'glow')
K.CUT.clear()
K.CUT.update({n: (i, 8.0, 1.0) for i, n in enumerate(['carved', 'bars', 'wire', 'netting', 'tape', 'fronds', 'steel', 'ropes'])})
W = (1.0, 1.0, 1.0)
OUT = os.environ.get('WILD_OUT', '/tmp/places/out')


def mix(a, b, t):
    return tuple(a[i] * (1 - t) + b[i] * t for i in range(3))


class M(K.Mesh):
    def __init__(s, name, seed=0):
        s.lv = {}
        s.level = 'base'
        super().__init__(name)
        s.solid = dict(box=[], round=[])
        s.info = {}
        s.r = random.Random(seed * 7919 + sum(ord(c) * (i + 3) for i, c in enumerate(name)))

    # the lists of the present level
    @property
    def t(s):
        return s.lv.setdefault(s.level, {k: [] for k in K.MATS})

    @t.setter
    def t(s, v):
        pass

    @contextlib.contextmanager
    def on(s, level):
        was, s.level = s.level, level
        yield s
        s.level = was

    def near(s):
        return s.on('near')

    @contextlib.contextmanager
    def painted(s, v=1.0):
        was, s.paint = s.paint, v
        yield s
        s.paint = was

    @contextlib.contextmanager
    def dark(s, k=0.6):
        was, s.ao = s.ao, s.ao * k
        yield s
        s.ao = was

    def poly(s, pts, layer, tint=W, uv=None, normals=None, mat='arch', tile=None, paint=None):
        if layer == 'win' and mat == 'arch' and paint is None:
            p = s.f.p(pts[0])
            paint = round(0.02 + 0.96 * ((math.sin(p[0] * 12.9898 + p[1] * 78.233 + p[2] * 37.719) * 43758.5453) % 1.0), 3)
        super().poly(pts, layer, tint, uv, normals, mat, tile, paint)

    def both(s, pts, layer, tint=W, uv=None, **k):
        s.poly(pts, layer, tint, uv, **k)
        if k.get('mat') != 'cut':                           # (cards show both their sides anyway)
            s.poly(pts[::-1], layer, tint, uv[::-1] if uv else None, **k)

    @contextlib.contextmanager
    def lit(s, k=0.8):
        """corners in here take this much light, whatever stands round them (a leaf in its recess: its corners alone would make it black)"""
        was, s.ao = s.ao, 10.0 + k
        yield s
        s.ao = was

    # ---- what a car hits
    def hit(s, x0, x1, z0, z1, h=9.0):
        p, q = s.f.p(((x0 + x1) / 2, 0, (z0 + z1) / 2)), s.f.v((1, 0, 0))
        s.solid['box'].append([round(p[0], 2), round(p[2], 2), round(abs(x1 - x0) / 2, 2), round(abs(z1 - z0) / 2, 2), round(math.atan2(-q[2], q[0]), 4), h])

    def hit_round(s, x, z, r, h=9.0):
        p = s.f.p((x, 0, z))
        s.solid['round'].append([round(p[0], 2), round(p[2], 2), r, h])

    # ---- timber: the grain runs along it
    def beam(s, a, b, w, h, layer='beam', tint=W, up=(0, 1, 0), ends=True, w1=None, h1=None, skip=''):
        """a squared timber from a to b, w wide and h high (up: which way is high); skip: of u d l r"""
        d = norm(sub(b, a))
        x = cross(d, up)
        if dot(x, x) < 1e-6:
            x = cross(d, (1, 0, 0) if abs(d[0]) < 0.9 else (0, 0, 1))
        x = norm(x)
        y = cross(x, d)
        w1, h1 = w if w1 is None else w1, h if h1 is None else h1
        L = math.sqrt(dot(sub(b, a), sub(b, a)))
        T = TILE[layer]
        o = s.r.random()
        c = lambda q, ww, hh, i, j: tuple(q[k] + x[k] * i * ww / 2 + y[k] * j * hh / 2 for k in range(3))  # noqa: E731
        for key, (i0, j0), (i1, j1), m in (('u', (1, 1), (-1, 1), w), ('d', (-1, -1), (1, -1), w), ('r', (1, -1), (1, 1), h), ('l', (-1, 1), (-1, -1), h)):
            if key in skip:
                continue
            v = o + s.r.random()
            s.poly([c(a, w, h, i0, j0), c(b, w1, h1, i0, j0), c(b, w1, h1, i1, j1), c(a, w, h, i1, j1)], layer, tint, [(o, v), (o + L / T, v), (o + L / T, v + m / T), (o, v + m / T)])
        if ends:
            e = mix(tint, (tint[0] * 1.15, tint[1] * 1.1, tint[2]), 0.5)
            for q, ww, hh, sg in ((a, w, h, -1), (b, w1, h1, 1)):
                r = [c(q, ww, hh, -1, -1), c(q, ww, hh, 1, -1), c(q, ww, hh, 1, 1), c(q, ww, hh, -1, 1)]
                s.poly(r if sg < 0 else r[::-1], layer, e, [(0, 0), (w / T, 0), (w / T, h / T), (0, h / T)])

    def log(s, a, b, r, tint=W, n=7, layer='bark', r1=None, ends=True):
        """a round log with its cut ends"""
        d = norm(sub(b, a))
        up = (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0)
        x = norm(cross(up, d))
        y = cross(d, x)
        r1 = r if r1 is None else r1
        L = math.sqrt(dot(sub(b, a), sub(b, a)))
        T = TILE[layer]
        o = s.r.random()
        ring = lambda q, rr: [tuple(q[i] + rr * (math.cos(t) * x[i] + math.sin(t) * y[i]) for i in range(3)) for t in [2 * math.pi * j / n for j in range(n)]]  # noqa: E731
        A, B = ring(a, r), ring(b, r1)
        nn = [tuple(math.cos(t) * x[i] + math.sin(t) * y[i] for i in range(3)) for t in [2 * math.pi * j / n for j in range(n + 1)]]
        for j in range(n):
            k = (j + 1) % n
            u0, u1 = o + j * 2 * math.pi * r / n / T, o + (j + 1) * 2 * math.pi * r / n / T
            uv = [(u0, 0), (u1, 0), (u1, L / T), (u0, L / T)] if layer == 'bark' else [(0, u0), (0, u1), (L / T, u1), (L / T, u0)]
            s.poly([A[j], A[k], B[k], B[j]], layer, tint, uv, [nn[j], nn[k], nn[k], nn[j]])
        if ends:
            cu, cv = [(0.18, 0.30), (0.60, 0.42), (0.40, 0.78)][s.r.randrange(3)]
            for R, sg in ((A, -1), (B, 1)):
                uv = [(0.5 + 0.055 * math.cos(2 * math.pi * j / n), 0.5 + 0.055 * math.sin(2 * math.pi * j / n)) for j in range(n)]
                s.poly(R[::-1] if sg < 0 else R, 'beam', (1.35, 1.16, 0.88), [(q[0] * 1.2 + cu, q[1] * 1.2 + cv) for q in (uv[::-1] if sg < 0 else uv)])

    # ---- walls with openings, in the frame of a wall
    def panel(s, L, v0, top, ops, layer, tint=W, dep=0.22):
        """the wall 0..L from v0 up to top (a height, or a profile [(u, v), ...]), with openings ops (dicts, see opening2)"""
        prof = [(0, top), (L, top)] if isinstance(top, (int, float)) else top

        def tv(u):
            for (a, x), (b, y) in zip(prof, prof[1:]):
                if u <= b + 1e-6:
                    return x + (y - x) * (u - a) / max(b - a, 1e-6)
            return prof[-1][1]
        us = {0.0, L} | {u for u, _ in prof}
        for o in ops:
            us |= {o['u'] - o['w'] / 2, o['u'] + o['w'] / 2}
        us = sorted(u for u in us if -1e-6 <= u <= L + 1e-6)
        us = [u for i, u in enumerate(us) if i == 0 or u - us[i - 1] > 1e-4]
        run = None      # neighbouring full columns under one level top are one face
        for a, b in zip(us, us[1:]):
            m = (a + b) / 2
            hole = sorted([o for o in ops if o['u'] - o['w'] / 2 < m < o['u'] + o['w'] / 2], key=lambda o: o['v'])
            y = v0
            for o in hole:
                if o['v'] - y > 1e-3:
                    s.poly([(a, y, 0), (b, y, 0), (b, o['v'], 0), (a, o['v'], 0)], layer, tint)
                y = o['v'] + o['h']
            if hole:
                run = None
            if tv(m) - y > 1e-3:
                s.poly([q for q in [(a, y, 0), (b, y, 0), (b, tv(b), 0), (a, tv(a), 0)]], layer, tint)
        for o in ops:
            s.opening2(o, layer, tint, o.get('dep', dep))

    def opening2(s, o, wall, wtint, dep):
        """o: u (middle), v (foot), w, h, kind win | door | barn | dark, cell (of the frames), frame (tint), trim (layer, tint, width),
        shutters (layer, tint, open 0..1), sill (layer, tint), lintel (layer, tint), box (flowers' tint), arch, bars, glow"""
        a, b, y0, y1 = o['u'] - o['w'] / 2, o['u'] + o['w'] / 2, o['v'], o['v'] + o['h']
        w, h, kind = o['w'], o['h'], o.get('kind', 'win')
        rl, rt = o.get('reveal', (wall, wtint))
        with s.dark(0.7):
            s.poly([(b, y0, 0), (b, y1, 0), (b, y1, -dep), (b, y0, -dep)], rl, rt)
            s.poly([(a, y0, 0), (a, y0, -dep), (a, y1, -dep), (a, y1, 0)], rl, rt)
            s.poly([(a, y1, -dep), (b, y1, -dep), (b, y1, 0), (a, y1, 0)], rl, rt)
            s.poly([(a, y0, 0), (a, y0, -dep), (b, y0, -dep), (b, y0, 0)][::-1], rl, rt)
        fr = o.get('frame', (1.0, 0.97, 0.90))
        P = [(a, y0, -dep), (b, y0, -dep), (b, y1, -dep), (a, y1, -dep)]
        if kind == 'win':
            c = o.get('cell', 0)
            cu, cv, e = (c % 2) * 0.5 + 0.003, (c // 2) * 0.5 + 0.003, 0.494
            with s.lit(0.8):
                s.poly(P, 'win', fr, [(cu, cv + e), (cu + e, cv + e), (cu + e, cv), (cu, cv)])
            with s.near():
                k = min(0.07, w * 0.09)
                for q in ((a, a + k, y0, y1), (b - k, b, y0, y1), (a + k, b - k, y1 - k, y1), (a + k, b - k, y0, y0 + k)):
                    s.box(*q, -dep + 0.005, -dep + 0.05, 'paint', K.mul(fr, 0.95), 'b')
                if c in (0, 3) and w > 0.6:
                    s.box((a + b) / 2 - k * 0.6, (a + b) / 2 + k * 0.6, y0 + k, y1 - k, -dep + 0.005, -dep + 0.06, 'paint', K.mul(fr, 0.95), 'budl'[0:1])
        elif kind in ('hole2', 'hole'):
            pass
        elif kind == 'dark':
            with s.dark(0.25):
                s.poly(P, o.get('leaf', 'oldwood'), (0.10, 0.09, 0.08))
        else:
            lay, lt = o.get('leaf', ('door', W)) if not isinstance(o.get('leaf'), str) else (o['leaf'], W)
            uv = [(0, 1), (1, 1), (1, 0), (0, 0)] if lay == 'door' else None
            with s.lit(0.72):
                s.poly(P, lay, lt, uv)
            with s.near():
                k = 0.09
                for q in ((a, a + k, y0, y1), (b - k, b, y0, y1), (a + k, b - k, y1 - k, y1)):
                    s.box(*q, -dep + 0.0, -dep + 0.07, 'beam', K.mul(fr, 0.8), 'b')
                if kind == 'door':
                    s.box(b - k - 0.16, b - k - 0.12, y0 + 0.95, y0 + 1.10, -dep, -dep + 0.07, 'paint', (0.15, 0.15, 0.15), 'b')
                    if o.get('pane'):
                        with s.lit(0.8):
                            s.poly([(a + 0.2, y0 + h * 0.55, -dep + 0.012), (b - 0.2, y0 + h * 0.55, -dep + 0.012), (b - 0.2, y1 - 0.2, -dep + 0.012), (a + 0.2, y1 - 0.2, -dep + 0.012)],
                                   'win', fr, [(0.503, 0.497), (0.997, 0.497), (0.997, 0.003), (0.503, 0.003)])
                if kind == 'barn':
                    for u0, u1 in ((a + k, (a + b) / 2 - 0.02), ((a + b) / 2 + 0.02, b - k)):
                        for v in (y0 + 0.25, y1 - 0.45):
                            s.box(u0, u1, v, v + 0.18, -dep, -dep + 0.05, 'beam', K.mul(lt, 0.7), 'b')
                        s.beam((u0, y0 + 0.35, -dep + 0.03), (u1, y1 - 0.4, -dep + 0.03), 0.05, 0.16, 'beam', K.mul(lt, 0.7), up=(0, 0, 1))
        if o.get('arch'):       # the corners of a round-headed opening, flush with the wall
            r, n = w / 2, 6
            c = (a + b) / 2
            A = [(c - r * math.cos(math.pi * i / (2 * n)), y1 - r + r * math.sin(math.pi * i / (2 * n))) for i in range(n + 1)]
            for i in range(n):
                p, q = A[i], A[i + 1]
                s.poly([(p[0], p[1], 0.002), (q[0], q[1], 0.002), (a, y1, 0.002)], wall, wtint)
                s.poly([(2 * c - p[0], p[1], 0.002), (b, y1, 0.002), (2 * c - q[0], q[1], 0.002)], wall, wtint)
                with s.dark(0.6):
                    s.poly([(p[0], p[1], 0), (p[0], p[1], -dep), (q[0], q[1], -dep), (q[0], q[1], 0)], rl, rt)
                    s.poly([(2 * c - p[0], p[1], 0), (2 * c - q[0], q[1], 0), (2 * c - q[0], q[1], -dep), (2 * c - p[0], p[1], -dep)], rl, rt)
        if o.get('trim'):
            lay, tt, tw = o['trim']
            z = 0.035
            for q in ((a - tw, a, y0 - (tw if kind == 'win' else 0), y1), (b, b + tw, y0 - (tw if kind == 'win' else 0), y1), (a - tw, b + tw, y1, y1 + tw * 1.1)) + (((a, b, y0 - tw, y0),) if kind == 'win' else ()):
                s.poly([(q[0], q[2], z), (q[1], q[2], z), (q[1], q[3], z), (q[0], q[3], z)], lay, tt)
                with s.near():
                    s.box(*q, 0, z, lay, tt, 'bf')
        if o.get('lintel'):
            s.box(a - 0.22, b + 0.22, y1, y1 + 0.24, 0, 0.05, *o['lintel'], 'b')
        if o.get('sill'):
            with s.near():
                s.box(a - 0.08, b + 0.08, y0 - 0.09, y0, 0, 0.13, *o['sill'], 'b')
        if o.get('snow', kind == 'win'):
            with s.on('snow'):
                s.box(a - 0.04, b + 0.04, y0 - 0.02, y0 + 0.07, -dep + 0.02, 0.10, 'snow', W, 'bd')
        if o.get('shutters'):
            lay, tt, op = o['shutters']
            sw = w * 0.5
            for x, sg in ((a, -1), (b, 1)):
                if op == 0:
                    x0, x1, zz = (a, a + sw, -0.02) if sg < 0 else (b - sw, b, -0.02)
                else:
                    x0, x1, zz = (a - sw - 0.02, a - 0.02, 0.045) if sg < 0 else (b + 0.02, b + sw + 0.02, 0.045)
                s.poly([(x0, y0, zz), (x1, y0, zz), (x1, y1, zz), (x0, y1, zz)], lay, tt)
                with s.near():
                    s.box(x0, x1, y0, y1, 0, zz, lay, tt, 'bf') if op else None
                    for v in (y0 + h * 0.14, y1 - h * 0.22):
                        s.box(x0 + 0.03, x1 - 0.03, v, v + 0.09, zz, zz + 0.025, lay, K.mul(tt, 0.8), 'b')
        if o.get('bars'):
            with s.near():
                for i in range(1, 4):
                    s.box(a + w * i / 4 - 0.012, a + w * i / 4 + 0.012, y0, y1, -0.08, -0.055, 'paint', (0.08, 0.08, 0.08), 'bud')
        if o.get('box'):
            s.flowers(a, b, y0 - 0.02, o['box'])

    def flowers(s, a, b, y, col):
        """a window box, blooming"""
        with s.near():
            s.box(a - 0.04, b + 0.04, y - 0.20, y, 0.05, 0.27, 'beam', (0.55, 0.42, 0.32), 'b')
            n = max(3, int((b - a) / 0.16))
            for i in range(n):
                u = a + (b - a) * (i + 0.5) / n
                for q, c in ((0.09, (0.22, 0.42, 0.13)), (0.11, col)):
                    p = (u + s.r.uniform(-0.05, 0.05), y + 0.03 + (0.08 if c is col else 0), 0.17 + s.r.uniform(-0.05, 0.10) + (0.05 if c is col else 0))
                    s.lathe(p, [(0, -q * 0.7), (q, 0), (q * 0.7, q * 0.7), (0, q)], 5, 'thatch', K.mul(c, 1.5), a0=i)

    # ---- roofs: the ridge runs along x of the present frame
    def slab(s, a, b, c, d, th, top, ttint=W, under=('boards', W), edge=('beam', W), tile=None, sides='abcd'):
        """a roof's slab: a b the eave (left to right seen from outside), c d the ridge above b and a; th = thickness"""
        n = norm(cross(sub(b, a), sub(d, a)))
        lo = [tuple(q[i] - n[i] * th for i in range(3)) for q in (a, b, c, d)]
        s.poly([a, b, c, d], top, ttint, tile=tile)
        with s.dark(0.75):
            s.poly([lo[1], lo[0], lo[3], lo[2]], *under)
        Q = [a, b, c, d]
        for i, k in enumerate('abcd'):
            if k in sides:
                j = (i + 1) % 4
                s.poly([lo[i], lo[j], Q[j], Q[i]], *edge)

    def gable(s, L, D, y, rise, eave, verge, top, ttint=W, th=0.16, under=('boards', W), edge=('beam', W), rafters=0.0, barge=0.0, gutter=False, ridge=None, snow=0.26,
              half=0.0, stones=0, off=0.0, lift=0.0):
        """a saddle roof over L x D standing on walls of height y; eave, verge: how far it reaches out; half: hipped ends (m of ridge);
        rafters: every so many metres; barge: height of the bargeboards; off: the ridge's place off the middle"""
        for sg in (1, -1):
            run = D / 2 - off * sg
            k = rise / run
            ze, ye = run + eave, y - k * eave + lift
            x0, x1 = -L / 2 - verge, L / 2 + verge
            cz = off
            pe = lambda x: (x * sg, ye, cz + sg * ze)  # noqa: E731
            pr = lambda x: (x * sg, y + rise + lift, cz)  # noqa: E731
            if half:
                hh = half * k
                q0 = (x0 * sg, y + rise + lift - hh, cz + sg * half)
                q1 = (x1 * sg, y + rise + lift - hh, cz + sg * half)
                s.poly([pe(x0), pe(x1), q1, pr(x1 - half), pr(x0 + half), q0], top, ttint)
                with s.dark(0.75):
                    s.poly([tuple([q[0], q[1] - th, q[2]]) for q in [q0, pr(x0 + half), pr(x1 - half), q1, pe(x1), pe(x0)]], *under)
                s.poly([(q[0], q[1] - th * (i in (0, 1)), q[2]) for i, q in enumerate([pe(x0), pe(x1), pe(x1), pe(x0)])], *edge)
                for a, b in ((q0, pe(x0)), (pe(x1), q1)):
                    s.poly([(a[0], a[1] - th, a[2]), (b[0], b[1] - th, b[2]), b, a], *edge)
            else:
                s.slab(pe(x0), pe(x1), pr(x1), pr(x0), th, top, ttint, under, edge, sides='abd')
            n = norm((0, run, sg * rise))
            if snow and not half:
                with s.on('snow'):
                    s._snow_on(pe, pr, x0 + 0.05, x1 - 0.05, n, snow, sg)
            if snow and half:
                with s.on('snow'):
                    s._snow_on(pe, pr, x0 + half + 0.1, x1 - half - 0.1, n, snow, sg)
            if rafters:
                with s.near():
                    m = max(2, int((L + 2 * verge) / rafters))
                    for i in range(m + 1):
                        x = x0 + 0.12 + (x1 - x0 - 0.24) * i / m
                        a, b = (x, ye - th - 0.055, cz + sg * (ze - 0.05)), (x, ye - th - 0.055 + k * (eave + 0.05), cz + sg * (run - 0.10))
                        s.beam(a, b, 0.10, 0.14, 'beam', edge[1], skip='u')
            if barge:
                for x in (x0, x1):
                    sx = -1 if x < 0 else 1
                    a, b = (x + sx * 0.02, ye - barge * 0.35, cz + sg * ze), (x + sx * 0.02, y + rise + lift - barge * 0.35, cz)
                    s.beam(a, b, 0.05, barge, 'beam', edge[1], up=(0, 1, 0))
            if gutter:
                with s.near():
                    gc = gutter if isinstance(gutter, tuple) else (0.45, 0.45, 0.46)
                    zz = cz + sg * (ze + 0.06)
                    P = [(-0.075, 0.02), (-0.06, -0.05), (0, -0.075), (0.06, -0.05), (0.075, 0.02)]
                    for (p, q), (p2, q2) in zip(P, P[1:]):
                        s.both([(x0, ye - 0.06 + q, zz + p), (x1, ye - 0.06 + q, zz + p), (x1, ye - 0.06 + q2, zz + p2), (x0, ye - 0.06 + q2, zz + p2)], 'paint', gc)
                    x = (x1 - verge - 0.12) * sg
                    s.tube((x, ye - 0.10, zz), (x, ye - 0.45, cz + sg * (run + 0.09)), 0.04, 'paint', gc, 5)
                    s.tube((x, ye - 0.45, cz + sg * (run + 0.09)), (x, 0.15, cz + sg * (run + 0.09)), 0.04, 'paint', gc, 5)
            if stones:
                with s.near():
                    for row, (t, n1) in enumerate(((0.03, 9), (0.5, 5), (0.96, 7))):
                        for i in range(n1 * stones):
                            u = x0 + 0.3 + (x1 - x0 - 0.6) * (i + s.r.uniform(0.25, 0.75)) / (n1 * stones)
                            c = tuple(pe(u)[j] + (pr(u)[j] - pe(u)[j]) * (t + s.r.uniform(0, 0.02)) for j in range(3))
                            s.stone(c, s.r.uniform(0.12, 0.2), 'rock', K.mul((0.9, 0.9, 0.9), s.r.uniform(0.7, 1.1)), flat=0.55)
        if ridge:
            x0, x1 = -L / 2 - verge + half, L / 2 + verge - half
            yy = y + rise + lift
            e = min(0.22, D * 0.05)
            k = rise / (D / 2)
            for sg in (1, -1):
                a, b = (x0 * sg, yy - k * e + 0.05, off + sg * e), (x1 * sg, yy - k * e + 0.05, off + sg * e)
                s.poly([a, b, (x1 * sg, yy + 0.07, off), (x0 * sg, yy + 0.07, off)], *ridge)
        if half:
            for sx in (1, -1):
                x = sx * (L / 2 + verge)
                hh = half * rise / (D / 2)
                yy = y + rise + lift
                s.poly([(x, yy - hh, sx * half), (x, yy - hh, -sx * half), (x - sx * half, yy, 0)], top, ttint)
                with s.near():
                    s.poly([(x, yy - hh - th, sx * half), (x, yy - hh - th, -sx * half), (x, yy - hh, -sx * half), (x, yy - hh, sx * half)], *edge)
                with s.on('snow'):
                    s.poly([(x, yy - hh + 0.03, sx * half), (x, yy - hh + 0.03, -sx * half), (x - sx * half, yy + snow, 0)], 'snow')
                    s.poly([(x, yy - hh, sx * half), (x, yy - hh, -sx * half), (x - sx * 0.05, yy - hh + snow, -sx * (half - 0.05)), (x - sx * 0.05, yy - hh + snow, sx * (half - 0.05))], 'snow')

    def _snow_on(s, pe, pr, x0, x1, n, th, sg):
        """a blanket on a slope, round at its lower edge, its ends a little ragged"""
        P = []
        e, r = pe(0), pr(0)
        up = tuple(r[i] - e[i] for i in range(3))
        ln = math.sqrt(dot(up, up))
        up = tuple(q / ln for q in up)
        for t, h in ((-0.05, 0.0), (-0.09, th * 0.45), (-0.02, th * 0.85), (0.14, th), (ln * 0.5, th * 1.08), (ln, th * 1.05)):
            P.append((t, h))
        m = max(1, int((x1 - x0) / 2.2))
        xs = [x0 + (x1 - x0) * i / m for i in range(m + 1)]
        rag = [s.r.uniform(-0.05, 0.07) for _ in xs]
        G = [[tuple((x * sg if i == 0 else e[i]) + up[i] * (t - (rag[j] if t < 0.2 else 0)) + n[i] * h * (1 if 0 < j < m else 0.75) for i in range(3)) for t, h in P] for j, x in enumerate(xs)]
        for j in range(m):
            for i in range(len(P) - 1):
                s.poly([G[j][i], G[j + 1][i], G[j + 1][i + 1], G[j][i + 1]], 'snow')
        for j, f in ((0, 1), (m, -1)):
            ring = [tuple((xs[j] * sg if i == 0 else e[i]) + up[i] * ln for i in range(3))] + [tuple((xs[j] * sg if i == 0 else e[i]) for i in range(3))] + G[j][1:]
            s.poly(ring[::-1] if f > 0 else ring, 'snow')
            s.poly(ring if f > 0 else ring[::-1], 'snow')

    def chimney(s, x, z, y0, y1, w=0.7, d=0.55, layer='plaster', tint=W, cap='slab', pots=0):
        s.box(x - w / 2, x + w / 2, y0, y1, z - d / 2, z + d / 2, layer, tint, 'd')
        s.box(x - w / 2 - 0.05, x + w / 2 + 0.05, y1 - 0.22, y1 - 0.12, z - d / 2 - 0.05, z + d / 2 + 0.05, layer, K.mul(tint, 0.85), '')
        s.poly([(x - w / 2 + 0.1, y1 + 0.005, z + d / 2 - 0.1), (x + w / 2 - 0.1, y1 + 0.005, z + d / 2 - 0.1), (x + w / 2 - 0.1, y1 + 0.005, z - d / 2 + 0.1), (x - w / 2 + 0.1, y1 + 0.005, z - d / 2 + 0.1)], 'paint', (0.05, 0.05, 0.05))
        if cap == 'slab':
            with s.near():
                for a in (-1, 1):
                    for b in (-1, 1):
                        s.box(x + a * (w / 2 - 0.08) - 0.06, x + a * (w / 2 - 0.08) + 0.06, y1, y1 + 0.2, z + b * (d / 2 - 0.08) - 0.06, z + b * (d / 2 - 0.08) + 0.06, layer, tint, 'du')
            s.box(x - w / 2 - 0.09, x + w / 2 + 0.09, y1 + 0.2, y1 + 0.28, z - d / 2 - 0.09, z + d / 2 + 0.09, 'slabs', W, '')
        for i in range(pots):
            u = x + (i - (pots - 1) / 2) * 0.3
            s.lathe((u, y1, z), [(0.11, 0), (0.09, 0.3), (0.12, 0.34), (0.10, 0.38), (0.06, 0.38)], 7, 'tiles', (1.5, 0.95, 0.7))
        s.smoke(x, y1 + 0.3, z)
        with s.on('snow'):
            s.box(x - w / 2 - 0.05, x + w / 2 + 0.05, y1 + 0.28, y1 + 0.44, z - d / 2 - 0.05, z + d / 2 + 0.05, 'snow', W, 'd')

    def smoke(s, x, y, z):
        p = s.f.p((x, y, z))
        s.info.setdefault('smoke', []).append([round(p[0], 2), round(p[1], 2), round(p[2], 2)])

    def lamp(s, p, r=0.09, tint=(1.0, 0.72, 0.38), light=True):
        """a lantern's glowing glass; the game puts a light there at night"""
        s.box(p[0] - r, p[0] + r, p[1] - r * 1.3, p[1] + r * 1.3, p[2] - r, p[2] + r, 'paint', tint, '', ) if False else None
        a, b, c = p
        q = [(a - r, b - r * 1.3, c + r), (a + r, b - r * 1.3, c + r), (a + r, b + r * 1.3, c + r), (a - r, b + r * 1.3, c + r)]
        for k in range(4):
            s.poly([(a + (x - a) * math.cos(k * math.pi / 2) + (z - c) * math.sin(k * math.pi / 2), y, c - (x - a) * math.sin(k * math.pi / 2) + (z - c) * math.cos(k * math.pi / 2)) for x, y, z in q],
                   'paint', tint, mat='glow')
        with s.near():
            s.lathe((a, b + r * 1.3, c), [(r * 1.5, 0), (0.0, r * 0.9)], 4, 'paint', (0.12, 0.12, 0.12), a0=math.pi / 4)
            s.box(a - r * 1.1, a + r * 1.1, b - r * 1.5, b - r * 1.3, c - r * 1.1, c + r * 1.1, 'paint', (0.12, 0.12, 0.12), '')
        if light:
            g = s.f.p(p)
            s.info.setdefault('light', []).append([round(v, 2) for v in g])

    def stone(s, c, r, layer='rock', tint=W, flat=0.8, n=6, long=1.0):
        """a boulder or a stone, a little irregular"""
        R = []
        a0 = s.r.random() * 6
        for h, k in ((-0.85, 0.55), (-0.25, 1.0), (0.35, 0.9), (0.85, 0.42)):
            R.append([(c[0] + r * long * k * math.cos(a0 - 2 * math.pi * j / n) * s.r.uniform(0.82, 1.12), c[1] + r * flat * (h + s.r.uniform(-0.1, 0.1)), c[2] + r * k * math.sin(a0 - 2 * math.pi * j / n) * s.r.uniform(0.82, 1.12)) for j in range(n)])
        s.loft(R, layer, tint, True)
        s.poly(R[-1], layer, tint)

    def steps(s, x0, x1, z, y1, n, run=0.30, layer='blocks', tint=W, down=2.0):
        """stairs coming down from height y1 towards +z"""
        for i in range(n):
            y = y1 * (n - i) / n
            s.box(x0, x1, -down if i == n - 1 else 0 - down, y, z + run * i, z + run * (i + 1), layer, tint, 'bd')

    def pile(s, a, b, h, d=0.42, y=0.0, roof=False, logs=False):
        """firewood stacked along a -> b (x, z), its cut ends in front"""
        with s.wall(a, b, y):
            L = s.L
            lay = 'logends' if logs else 'firewood'
            m = max(2, int(L / 0.6))
            hs = [h * s.r.uniform(0.93, 1.03) for _ in range(m + 1)]
            top = [(L * i / m, hs[i]) for i in range(m + 1)]
            for (u0, v0), (u1, v1) in zip(top, top[1:]):
                s.poly([(u0, 0, d), (u1, 0, d), (u1, v1, d), (u0, v0, d)], lay)
                s.poly([(u0, v0, d), (u1, v1, d), (u1, v1, 0), (u0, v0, 0)], 'bark', (1.4, 1.25, 1.1))
            for u, q in ((0, 1), (L, -1)):
                f = [(u, 0, 0), (u, 0, d), (u, hs[0 if u == 0 else -1], d), (u, hs[0 if u == 0 else -1], 0)]
                s.poly(f if q > 0 else f[::-1], 'bark', (1.3, 1.15, 1.0))
            with s.on('snow'):
                s.box(0.05, L - 0.05, h * 0.98, h + 0.16, 0.03, d - 0.02, 'snow', W, 'd')
            if roof:
                s.slab((-0.15, h + 0.12, d + 0.22), (L + 0.15, h + 0.12, d + 0.22), (L + 0.15, h + 0.34, -0.02), (-0.15, h + 0.34, -0.02), 0.03, 'rustiron', W, edge=('rust', W))

    # ---- into the game
    def save(s, rays=18, reach=6.0):
        os.makedirs(OUT, exist_ok=True)
        AP, AT, k = [], [], 0
        raw = {}
        for lv, mats in s.lv.items():
            for mat in K.MATS:
                L = mats[mat]
                if not L:
                    continue
                P = np.array([p for tr in L for p in tr[0]], dtype=np.float64)
                N = np.array([n for tr in L for n in tr[1]], dtype=np.float64)
                U = np.array([u for tr in L for u in tr[2]], dtype=np.float64)
                C = np.repeat(np.array([tr[3] for tr in L], dtype=np.float64), 3, 0)
                X = np.repeat(np.array([(tr[5], tr[4]) for tr in L], dtype=np.float64), 3, 0)
                T = np.arange(len(P)).reshape(-1, 3)
                e = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
                T = T[np.linalg.norm(e, axis=1) > 1e-7]
                raw[(lv, mat)] = (P, N, U, C, X, T)
                if lv in ('base', 'near') and mat == 'arch':
                    AP.append(P)
                    AT.append(T + k)
                    k += len(P)
        AP, AT = (np.concatenate(AP), np.concatenate(AT)) if AP else (np.zeros((0, 3)), np.zeros((0, 3), int))
        out, count = [], {}
        for (lv, mat), (P, N, U, C, X, T) in raw.items():
            if mat == 'arch' and lv in ('base', 'near') and rays:
                X[:, 0] = np.where(X[:, 0] > 5, X[:, 0] - 10, X[:, 0] * occlusion(P, N, AP, AT, rays, reach))
            X[:, 0] = np.where(X[:, 0] > 5, X[:, 0] - 10, X[:, 0])
            col = np.concatenate([np.clip(C[:, :3] * 0.5, 0, 1), C[:, 3:] / 255.0], 1)
            key = np.concatenate([np.round(P * 1000), np.round(N * 100), np.round(U * 1000), np.round(col * 255), np.round(X * 24)], 1).astype(np.int64)
            _, ix, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            F = np.ravel(inv)[T]
            F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
            out.append((lv, mat, P[ix], N[ix], U[ix], col[ix], X[ix], F))
            count[lv] = count.get(lv, 0) + len(F)
        with open('%s/%s.bin' % (OUT, s.name), 'wb') as f:
            f.write(np.array([len(out)], np.int32).tobytes())
            for lv, mat, P, N, U, col, X, F in out:
                for w in (lv, mat):
                    b = w.encode().ljust(24, b'\0')
                    f.write(b)
                f.write(np.array([len(P), F.size], np.int32).tobytes())
                for a in (P, N, U, X):
                    f.write(a.astype(np.float32).tobytes())
                f.write((col * 255 + 0.5).astype(np.uint8).tobytes())
                f.write(F[:, [0, 2, 1]].astype(np.int32).tobytes())
        allp = np.concatenate([o[2] for o in out if o[0] in ('base', 'near')])
        lo, hi = allp.min(0), allp.max(0)
        info = dict(tris=count, size=[round(float(v), 2) for v in (lo[0], hi[0], lo[2], hi[2], hi[1])], **s.solid, **s.info)
        json.dump(info, open('%s/%s.json' % (OUT, s.name), 'w'))
        print('%-22s %s  %.1f x %.1f x %.1f' % (s.name, count, hi[0] - lo[0], hi[2] - lo[2], hi[1]), flush=True)
        return info


def occlusion(P, N, AP, AT, rays, reach):
    """how much of the sky a corner sees, with the whole model and the ground in the way"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    key = (AP.shape[0], float(AP.sum()))
    if getattr(occlusion, 'key', None) != key:
        occlusion.key = key
        occlusion.bvh = BVHTree.FromPolygons(AP.tolist(), AT.tolist())
    bvh = occlusion.bvh
    rng = np.random.default_rng(3)
    q = rng.random((rays, 2))
    r = np.sqrt(q[:, 0] * 0.96)
    a = 2 * np.pi * q[:, 1]
    loc = np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)
    k = np.round(np.concatenate([P * 40, N * 4], 1)).astype(np.int64)
    _, ix, inv = np.unique(k, axis=0, return_index=True, return_inverse=True)
    out = np.ones(len(ix), dtype=np.float32)
    for j, i in enumerate(ix):
        n = N[i]
        t = np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0])
        t /= np.linalg.norm(t) + 1e-9
        b = np.cross(n, t)
        D = loc[:, :1] * t + loc[:, 1:2] * b + loc[:, 2:] * n
        o = Vector(P[i] + n * 0.04)
        s = w = 0.0
        for d in D.tolist():
            v = Vector(d)
            h = bvh.ray_cast(o, v, reach)
            if h[0] is None:
                s += 1.0
                w += 1.0
            elif h[1].dot(v) < 0.0:
                s += 0.6 * min(h[3] / reach, 1.0) ** 0.6
                w += 1.0
        out[j] = s / w if w > rays * 0.3 else 0.85
    return out[np.ravel(inv)]


class Rnd(random.Random):
    pass


def sign2(s, u, v, w, ww, hh, what, back=0.06, frame=(0.35, 0.28, 0.22)):
    """a painted board, middle u, foot v, in front of w"""
    k = SIGNS[what][0]
    a, c, e = (k % 2) * 0.5, (k // 2) * 0.125, 0.004
    s.box(u - ww / 2 - 0.05, u + ww / 2 + 0.05, v - 0.05, v + hh + 0.05, w - 0.02, w + back, 'beam', frame, '')
    s.poly([(u - ww / 2, v, w + back + 0.006), (u + ww / 2, v, w + back + 0.006), (u + ww / 2, v + hh, w + back + 0.006), (u - ww / 2, v + hh, w + back + 0.006)], 'signs', W,
           [(a + e, c + 0.125 - e), (a + 0.5 - e, c + 0.125 - e), (a + 0.5 - e, c + e), (a + e, c + e)])


M.sign2 = sign2

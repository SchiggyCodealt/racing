"""geo.py (v8.4): world/wild/town_kit.gd's Geo in Python, for what is built of parts by script and baked (data/sites/<id>/built.bin, read by
world/wild/town_built.gd). Same materials (town_parts.gdshader), same order of corners (clockwise seen from the front), y up, metres.

  g = Geo();  g.frame(x, y, z, yaw)            the frame of what follows: +z = (sin yaw, cos yaw), as in the game
  g.look(STEEL, (r, g, b), old, glow, a, b)    what the next faces are made of (linear colours; hex("rrggbb"))
  g.quad(a, b, c, d, uv x 4)  .face(o, x, y)  .box(foot, size, yaw)  .beam(a, b, w, h)  .tube(points, r)  .lathe(foot, profile)
  g.sweep(line, prof)                          a profile [(v, y), ...] drawn along a line of points; seen from the profile's left
  Bake().chunk(name, g, reach=, shadow=), .mesh(name, g), .many(mesh, rows, ...), .save(tid)
"""
import json
import os
import zlib

import numpy as np

(STEEL, CONCRETE, WOOD, GLASS, LAMP, CLOTH, SIGN, SEATS, SHEET, TILES, PLASTER, STONE, PAVING, WINDOWS, ASPHALT, CHROME, PEOPLE, NUMBERS,
 RUST, SEAM, BRICKWIN, SLATS) = range(22)
WHITE = (0.70, 0.71, 0.72)
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def hex(s):
    c = np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0
    return tuple(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4))


def V(*a):
    return np.array(a, float)


class Geo:
    def __init__(s):
        s.q, s.uv, s.m = [], [], []
        s.c = (1, 1, 1, .3, 0, 0, 0, 0)
        s.R = np.eye(3)
        s.o = np.zeros(3)

    def frame(s, x=0.0, y=0.0, z=0.0, yaw=0.0):
        c, n = np.cos(yaw), np.sin(yaw)
        s.R = np.array([[c, 0, n], [0, 1, 0], [-n, 0, c]])
        s.o = V(x, y, z)
        return s

    def look(s, m, c, old=0.3, glow=0.0, a=0.0, b=0.0):
        s.c = (c[0], c[1], c[2], old, m, glow, a, b)
        return s

    def quad(s, a, b, c, d, ua=(0, 0), ub=(0, 0), uc=(0, 0), ud=(0, 0)):
        s.q.append((s.R @ a + s.o, s.R @ b + s.o, s.R @ c + s.o, s.R @ d + s.o))
        s.uv.append((ua, ub, uc, ud))
        s.m.append(s.c)

    def flat(s, a, b, c, d=None, both=False):
        """any quad or triangle, its uv in metres in its own plane (y uphill)"""
        a, b, c = V(*a), V(*b), V(*c)
        d = a if d is None else V(*d)
        n = np.cross(c - a, b - a)
        n = n / max(1e-9, np.linalg.norm(n))
        x = np.cross(V(0, 1, 0), n)
        x = V(1, 0, 0) if np.linalg.norm(x) < 1e-3 else x / np.linalg.norm(x)
        y = np.cross(n, x)
        u = [(float(p @ x), float(p @ y)) for p in (a, b, c, d)]
        s.quad(a, b, c, d, *u)
        if both:
            s.quad(d, c, b, a, *u[::-1])

    def face(s, o, x, y, both=False, u0=0.0):
        o, x, y = V(*o), V(*x), V(*y)
        l, h = np.linalg.norm(x), np.linalg.norm(y)
        s.quad(o, o + y, o + y + x, o + x, (u0, 0), (u0, h), (u0 + l, h), (u0 + l, 0))
        if both:
            s.quad(o + x, o + x + y, o + y, o, (u0, 0), (u0, h), (u0 + l, h), (u0 + l, 0))

    def sign(s, o, x, y, which):
        """a poster of tr_town/signs.png (0 .. 15) on a face"""
        o, x, y = V(*o), V(*x), V(*y)
        k = which % 16
        u0, v0, e = (k % 4) * .25 + .0008, (k // 4) * .125 + .0008, .0016
        s.quad(o, o + y, o + y + x, o + x, (u0, v0 + .125 - e), (u0, v0), (u0 + .25 - e, v0), (u0 + .25 - e, v0 + .125 - e))

    def box(s, p, size, yaw=0.0, skip="b"):
        """p: the middle of its foot; skip: faces left out: b(ottom) t(op) f(ront, -z) k (back, +z) l (-x) r (+x)"""
        c, n = np.cos(yaw), np.sin(yaw)
        x, y, z = V(c, 0, -n) * size[0], V(0, size[1], 0), V(n, 0, c) * size[2]
        o = V(*p) - x / 2 - z / 2
        if "k" not in skip:
            s.face(o + z, x, y)
        if "f" not in skip:
            s.face(o + x, -x, y)
        if "r" not in skip:
            s.face(o + x + z, -z, y)
        if "l" not in skip:
            s.face(o, z, y)
        if "t" not in skip:
            s.face(o + y + z, x, -z)
        if "b" not in skip:
            s.face(o, x, z)

    def beam(s, a, b, w, h, caps=True):
        a, b = V(*a), V(*b)
        y = b - a
        l = np.linalg.norm(y)
        if l < 1e-3:
            return
        y = y / l
        x = np.cross(V(0, 1, 0) if abs(y[1]) < .95 else V(1, 0, 0), y)
        x /= np.linalg.norm(x)
        z = np.cross(x, y)
        x, z = x * w / 2, z * h / 2
        for p, r, k in ((-x + z, x + z, w), (-x - z, -x + z, h), (x - z, -x - z, w), (x + z, x - z, h)):
            s.quad(a + p, b + p, b + r, a + r, (0, 0), (l, 0), (l, k), (0, k))
        if caps:
            s.quad(b + x + z, b - x + z, b - x - z, b + x - z)
            s.quad(a + x + z, a + x - z, a - x - z, a - x + z)

    def tube(s, pts, r, sides=6):
        P = [V(*p) for p in pts]
        rings = []
        for i, p in enumerate(P):
            d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
            d = d / np.linalg.norm(d)
            x = np.cross(V(0, 1, 0) if abs(d[1]) < .95 else V(1, 0, 0), d)
            x /= np.linalg.norm(x)
            z = np.cross(d, x)
            t = np.arange(sides + 1) * 2 * np.pi / sides
            rings.append(p + (np.outer(np.cos(t), x) + np.outer(np.sin(t), z)) * r)
        for a, b in zip(rings, rings[1:]):
            for q in range(sides):
                s.quad(a[q], b[q], b[q + 1], a[q + 1], (0, 0), (1, 0), (1, 1), (0, 1))

    def lathe(s, p, prof, sides=12, turn=0.0):
        p = V(*p)
        t = turn + np.arange(sides + 1) * 2 * np.pi / sides
        arc = 0.0
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            l = np.hypot(r1 - r0, y1 - y0)
            for q in range(sides):
                a = V(np.cos(t[q]), 0, np.sin(t[q]))
                b = V(np.cos(t[q + 1]), 0, np.sin(t[q + 1]))
                u0, u1 = t[q] * max(r0, r1), t[q + 1] * max(r0, r1)
                s.quad(p + a * r0 + V(0, y0, 0), p + a * r1 + V(0, y1, 0), p + b * r1 + V(0, y1, 0), p + b * r0 + V(0, y0, 0),
                       (u0, arc), (u0, arc + l), (u1, arc + l), (u1, arc))
            arc += l

    def sweep(s, line, prof, out=None, both=False, unit=False, u0=0.0):
        """line: [(x, z)] in the frame, +x-wards when `out` (the way v counts, a vector a point) is +z; prof: [(v, y)]; seen from the left of its
        direction (a profile going away and up shows treads and risers). unit: v of the uv is 0 .. 1 on every piece instead of metres."""
        line = np.asarray(line, float)
        if out is None:
            out = np.tile([0.0, 1.0], (len(line), 1))
        l = u0 + np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
        P = lambda k, e: V(line[k][0] + out[k][0] * e[0], e[1], line[k][1] + out[k][1] * e[0])
        arc = 0.0
        for e0, e1 in zip(prof, prof[1:]):
            w = float(np.hypot(e1[0] - e0[0], e1[1] - e0[1]))
            if w < 1e-6:
                continue
            v0, v1 = (0, 1) if unit else (arc, arc + w)
            for k in range(len(line) - 1):
                a, b, c, d = P(k, e1), P(k, e0), P(k + 1, e0), P(k + 1, e1)
                s.quad(a, b, c, d, (l[k], v1), (l[k], v0), (l[k + 1], v0), (l[k + 1], v1))
                if both:
                    s.quad(d, c, b, a, (l[k + 1], v1), (l[k + 1], v0), (l[k], v0), (l[k], v1))
            arc += w

    def add(s, g, x=0.0, y=0.0, z=0.0, yaw=0.0, tint=None):
        """another Geo's faces, put here (in the world: this frame doesn't count)"""
        c, n = np.cos(yaw), np.sin(yaw)
        R = np.array([[c, 0, n], [0, 1, 0], [-n, 0, c]])
        a = np.asarray(g.q) @ R.T + V(x, y, z)
        s.q += list(a)
        s.uv += g.uv
        s.m += g.m if tint is None else [(m[0] * tint[0], m[1] * tint[1], m[2] * tint[2]) + tuple(m[3:]) for m in g.m]

    def arrays(s, at=(0, 0, 0)):
        q = np.asarray(s.q, float).reshape(-1, 4, 3) - np.asarray(at)
        uv = np.asarray(s.uv, float).reshape(-1, 4, 2)
        m = np.asarray(s.m, float).reshape(-1, 8)
        n = np.cross(q[:, 2] - q[:, 0], q[:, 1] - q[:, 0])
        flat = np.linalg.norm(n, axis=1) < 1e-9
        if flat.any():                                      # a triangle with its corner twice at the start
            n[flat] = np.cross(q[flat, 3] - q[flat, 1], q[flat, 2] - q[flat, 1])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        r = lambda a, k: np.round(a * k) / k
        four = lambda a: np.repeat(a, 4, axis=0)
        return [r(q.reshape(-1, 3), 256).astype("<f4"), four(r(n, 64)).astype("<f4"), r(uv.reshape(-1, 2), 1024).astype("<f4"),
                four(r(m[:, :4], 256)).astype("<f4"), four(r(m[:, 4:], 64)).astype("<f4")]


class Bake:
    """What a site has of baked parts. The file: one block of floats (deflated), an index of it as JSON."""

    def __init__(s):
        s.blob, s.at = [], 0
        s.d = dict(chunks=[], meshes={}, many=[])

    def _put(s, arrays):
        o = s.at
        for a in arrays:
            b = np.ascontiguousarray(a).tobytes()
            s.blob.append(b)
            s.at += len(b)
        return o

    def chunk(s, name, g, reach=0.0, shadow=1, begin=0.0):
        """shadow: 0 none, 1 its own, 2 shadow only"""
        if not g.q:
            return
        q = np.asarray(g.q)
        mid = np.round((q.min((0, 1)) + q.max((0, 1))) / 2)
        s.d["chunks"].append(dict(name=name, at=[float(v) for v in mid], n=len(g.q), o=s._put(g.arrays(mid)), reach=reach, shadow=shadow, begin=begin))

    def chunks(s, name, g, size=220.0, **k):
        """a Geo cut into patches of ground"""
        q = np.asarray(g.q)
        if not len(q):
            return
        c = np.floor(q.mean(1)[:, [0, 2]] / size).astype(int)
        for key in sorted(set(map(tuple, c))):
            w = np.flatnonzero((c == key).all(1))
            h = Geo()
            h.q, h.uv, h.m = [g.q[i] for i in w], [g.uv[i] for i in w], [g.m[i] for i in w]
            s.chunk("%s_%d_%d" % (name, key[0], key[1]), h, **k)

    def mesh(s, name, g):
        s.d["meshes"][name] = dict(n=len(g.q), o=s._put(g.arrays()))

    def many(s, mesh, rows, reach=0.0, shadow=0, size=260.0, grow=3.0):
        """rows: x, y, z, yaw, scale (or sx, sy, sz), r, g, b [, custom x 4]: cut into patches; mesh: its name (or "house")"""
        if not len(rows):
            return
        rows = np.asarray(rows, float)
        c = np.floor(rows[:, [0, 2]] / size).astype(int)
        for key in sorted(set(map(tuple, c))):
            w = rows[(c == key).all(1)]
            b = np.zeros((len(w), 20))
            cs, sn = np.cos(w[:, 3]), np.sin(w[:, 3])
            k = w[:, 4]
            b[:, 0], b[:, 2], b[:, 3] = cs * k, sn * k, w[:, 0]
            b[:, 5], b[:, 7] = k, w[:, 1]
            b[:, 8], b[:, 10], b[:, 11] = -sn * k, cs * k, w[:, 2]
            b[:, 12:15] = w[:, 5:8]
            b[:, 15] = w[:, 12] if w.shape[1] > 12 else 1
            if w.shape[1] > 8:
                b[:, 16:20] = w[:, 8:12]
            b = np.round(b * 512) / 512
            lo, hi = w[:, :3].min(0) - grow, w[:, :3].max(0) + grow
            s.d["many"].append(dict(mesh=mesh, n=len(w), o=s._put([b.astype("<f4")]), box=[round(float(v), 1) for v in np.r_[lo, hi - lo]],
                                    reach=reach + size * .5 if reach else 0.0, shadow=shadow))

    def save(s, path):
        raw = b"".join(s.blob)
        s.d["size"] = len(raw)
        z = zlib.compress(raw, 9)
        with open(path + ".bin", "wb") as f:
            f.write(z)
        with open(path + ".json", "w") as f:
            json.dump(s.d, f, separators=(",", ":"))
        return len(raw), len(z)

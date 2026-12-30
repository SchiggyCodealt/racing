"""places_kit.py (v8.2): what places.py builds with: the land round a road, what is taken already, what fits where, what is solid.

Frames: a model's front looks to its +z, its right (seen from it) is +x... turned by `yaw` as Godot does: x axis (cos, -sin), z axis (sin, cos)
in (x, z). A spot's yaw is the one that turns a front to the road.
"""
import math

import numpy as np
from PIL import Image

import lib

KINDS = lib.ROOT + "/assets/real/models/wild/kinds.json"
EDGE = 0.6          # solids keep this much more than lib.CLEAR


class Land:
    def __init__(self, tid):
        self.tid = tid
        self.rng = np.random.default_rng(lib.seed(tid, "places"))
        self.g = lib.Ground.load(tid)
        self.road = lib.Road(tid)
        c = np.asarray(Image.open(lib.site(tid, "cover.png")).convert("RGBA"), dtype=np.float32) / 255.0
        self.cover = c
        self.kinds = lib.read(KINDS)
        self.site = lib.read(lib.site(tid, "site.json"))
        self.spots = lib.read(lib.site(tid, "spots.json"))
        self.taken = []         # x, z, half x, half z, cos, sin, pad
        self.things, self.lines, self.soft, self.people = [], [], {}, []
        self.animals, self.birds, self.movers, self.cables, self.wires, self.paths, self.trains = [], [], [], [], [], [], []
        self.clear = []
        self.round, self.box = [], []
        self.fire, self.poles = [], []
        self.heli = None
        self.dry = set()        # kinds that never stand on ice
        k = self.road.kappa = self._kappa()
        self.bend = np.convolve(np.concatenate([k[-6:], k, k[:6]]), np.ones(13) / 13, "valid")

    def _kappa(self):
        r = self.road
        yaw = np.unwrap(np.arctan2(r.tx, r.tz))
        return np.clip(np.gradient(yaw, r.seg_len), -0.06, 0.06)

    # ---- reading the land
    def h(self, x, z):
        return self.g.height(np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)))

    def hi(self, x, z):
        return float(self.h(x, z)[0])

    def near(self, x, z):
        return self.road.near(np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)))

    def d(self, x, z):
        return self.near(x, z)["d"]

    def cov(self, x, z, ch):
        return self.g.height(np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float)), self.cover[..., ch])

    def wet(self, x, z, ice=True):
        """0 .. 1: how much water stands there (ice carries everything but houses)"""
        w = self.cov(x, z, 2)
        return w * 0 if ice and self.site["biome"] == "frozen" else w

    def steep(self, x, z, r=3.0):
        x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
        return np.hypot(self.h(x + r, z) - self.h(x - r, z), self.h(x, z + r) - self.h(x, z - r)) / (2 * r)

    def on_map(self, x, z, m=30):
        g = self.g
        x, z = np.asarray(x), np.asarray(z)
        return (x > g.x0 + m) & (x < g.x0 + (g.nx - 1) * g.step - m) & (z > g.z0 + m) & (z < g.z0 + (g.nz - 1) * g.step - m)

    def i_at(self, s):
        """the sample s metres after the start line"""
        r = self.road
        i = int(round(r.start_line + s / r.seg_len))
        return i % r.count if r.closed else min(max(i, 0), r.count - 1)

    def beside(self, i, side, off):
        """(x, z) `off` m beyond the road's edge at sample i, and the yaw that looks at the road"""
        r = self.road
        x, z = r.point(i, side * (r.hw[i] + off))
        return float(x), float(z), math.atan2(-side * r.nx[i], -side * r.nz[i])

    # ---- frames
    @staticmethod
    def to(x, z, yaw, u, w):
        """the point u to the model's +x, w to its front"""
        c, s = math.cos(yaw), math.sin(yaw)
        return x + u * c + w * s, z - u * s + w * c

    def rect(self, kind, scale=1.0):
        """middle (u, w) and half sizes of a model's outline"""
        a = self.kinds[kind]["size"]
        return (a[0] + a[1]) / 2 * scale, (a[2] + a[3]) / 2 * scale, (a[1] - a[0]) / 2 * scale, (a[3] - a[2]) / 2 * scale

    def corners(self, x, z, yaw, hu, hw, n=3):
        t = np.linspace(-1, 1, n)
        p = [(a, b) for a in t for b in t]
        q = [self.to(x, z, yaw, a * hu, b * hw) for a, b in p]
        return np.array([v[0] for v in q]), np.array([v[1] for v in q])

    def free(self, x, z, yaw, hu, hw, pad=1.0):
        """nothing else stands on this rectangle"""
        c, s = math.cos(yaw), math.sin(yaw)
        R = math.hypot(hu, hw)
        for ox, oz, ou, ow, oc, os_, op in self.taken:
            p = max(pad, op) if op > 0 else pad
            dx, dz = x - ox, z - oz
            if dx * dx + dz * dz > (R + math.hypot(ou, ow) + p) ** 2:
                continue
            hit = True
            for ax, az in ((c, -s), (s, c), (oc, -os_), (os_, oc)):
                m = abs(dx * ax + dz * az)
                a = hu * abs(c * ax - s * az) + hw * abs(s * ax + c * az)
                b = ou * abs(oc * ax - os_ * az) + ow * abs(os_ * ax + oc * az)
                if m > a + b + p:
                    hit = False
                    break
            if hit:
                return False
        return True

    def take(self, x, z, yaw, hu, hw, pad=1.0, clear=True):
        self.taken.append((x, z, hu, hw, math.cos(yaw), math.sin(yaw), pad))
        if clear:
            r = min(hu, hw)
            n = max(1, int(math.ceil(max(hu, hw) / max(r, 0.5))))
            for k in range(n):
                t = 0 if n == 1 else (-1 + 2 * k / (n - 1)) * (max(hu, hw) - r)
                a, b = self.to(x, z, yaw, t if hu >= hw else 0, 0 if hu >= hw else t)
                self.clear.append([round(a, 1), round(b, 1), round(r * 1.3 + 0.8, 1)])

    # ---- placing models
    def fit(self, kind, x, z, yaw, pad=1.0, clear=None, drop=2.2, scale=1.0, water=False):
        """the height a model may stand at here, or None"""
        u, w, hu, hw = self.rect(kind, scale)
        cx, cz = self.to(x, z, yaw, u, w)
        solid = bool(self.kinds[kind]["box"] or self.kinds[kind]["round"])
        clear = (lib.CLEAR + EDGE if solid else 6.0) if clear is None else clear
        px, pz = self.corners(cx, cz, yaw, hu, hw, 5 if max(hu, hw) > 8 else 3)
        if not self.on_map(px, pz).all() or self.d(px, pz).min() < clear:
            return None
        if not water and self.wet(px, pz, kind not in self.dry).max() > 0.72:
            return None
        y = self.h(px, pz)
        if y.max() - y.min() > drop:
            return None
        if not self.free(cx, cz, yaw, hu, hw, pad):
            return None
        return float(max(y.mean(), y.max() - 0.35))

    def put(self, kind, x, z, yaw, paint="", scale=1.0, y=None, take=True, pad=1.0):
        """a model with everything of it that is solid"""
        x, z, yaw = float(x), float(z), float(yaw)
        k = self.kinds[kind]
        if y is None:
            y = self.hi(x, z)
        self.things.append([kind, round(x, 2), round(z, 2), round(float(y), 2), round(yaw, 3), round(scale, 3), paint])
        for b in k["box"]:
            a, c = self.to(x, z, yaw, b[0] * scale, b[1] * scale)
            self.solid_box(a, c, b[2] * scale, b[3] * scale, yaw + b[4], b[5] * scale + max(0.0, float(y) - self.hi(a, c)), kind)
        for r in k["round"]:
            a, c = self.to(x, z, yaw, r[0] * scale, r[1] * scale)
            if self.d(a, c)[0] - r[2] * scale > lib.CLEAR:
                self.round.append([round(a, 2), round(c, 2), round(r[2] * scale, 2), round(r[3] * scale + max(0.0, float(y) - self.hi(a, c)), 1), kind])
        if take:
            u, w, hu, hw = self.rect(kind, scale)
            cx, cz = self.to(x, z, yaw, u, w)
            self.take(cx, cz, yaw, hu, hw, pad)
        return x, z, float(y), yaw

    def solid_box(self, x, z, hu, hw, yaw, h, kind):
        px, pz = self.corners(x, z, yaw, hu, hw, 3)
        if self.d(px, pz).min() < lib.CLEAR - 0.05 or self.d(x, z)[0] > 95 + math.hypot(hu, hw):
            return
        self.box.append([round(float(x), 2), round(float(z), 2), round(hw, 2), round(hu, 2), round(float(yaw), 3), round(float(h), 1), kind])

    def add(self, kind, x, z, yaw, paint="", scale=1.0, pad=0.5, drop=1.4, clear=None):
        """a small thing where it fits: solid ones stay, the others give way to a car; True when it stands"""
        if self.fit(kind, x, z, yaw, pad, clear, drop, scale) is None:
            return False
        if self.kinds[kind]["box"] or self.kinds[kind]["round"]:
            u, w, hu, hw = self.rect(kind, scale)
            cx, cz = self.to(x, z, yaw, u, w)
            y = self.h(*self.corners(cx, cz, yaw, hu, hw))
            self.put(kind, x, z, yaw, paint, scale, float(y.mean() if hu < 1.5 else max(y.mean() - 0.05, y.min())), pad=pad)
        else:
            self.give(kind, x, z, yaw, paint, scale, pad)
        return True

    def give(self, kind, x, z, yaw, paint="", scale=1.0, pad=0.4):
        """a thing that falls over when a car touches it"""
        self.soft.setdefault(kind, []).append([round(float(x), 2), round(float(z), 2), round(float(yaw), 3), round(scale, 3), paint])
        u, w, hu, hw = self.rect(kind, scale)
        cx, cz = self.to(x, z, yaw, u, w)
        self.take(cx, cz, yaw, hu, hw, pad)

    def search(self, kind, x, z, yaw, reach, turn=0.0, tries=60, pad=1.5, drop=2.2, clear=None, scale=1.0, lean=0.0):
        """the nearest place round (x, z) where a model fits: (x, z, yaw, y) or None"""
        best = None
        for t in range(tries):
            r = reach * math.sqrt(t / tries)
            a = t * 2.39996
            px, pz = x + r * math.cos(a), z + r * math.sin(a)
            q = yaw + (self.rng.uniform(-turn, turn) if turn else 0.0)
            y = self.fit(kind, px, pz, q, pad, clear, drop, scale)
            if y is not None:
                best = (px, pz, q, y)
                break
        return best

    def stand(self, kind, x, z, yaw, reach=10.0, paint="", drop=2.2, **k):
        """search and put; the place it got, or None"""
        p = self.search(kind, x, z, yaw, reach, drop=drop, **k)
        if p is None:
            return None
        self.put(kind, p[0], p[1], p[2], paint, k.get("scale", 1.0), p[3])
        return p[0], p[1], p[3], p[2]

    # ---- fences, walls, ways
    def line(self, kind, pts, closed=False, solid=None, clear=None):
        """a fence or wall along points (x, z); breaks where it would stand on the road, in water or in a house"""
        pts = [(float(a), float(b)) for a, b in pts]
        if closed:
            pts.append(pts[0])
        L = self.kinds[kind]["len"]
        clear = (lib.CLEAR + EDGE if solid else 7.0) if clear is None else clear
        run, made = [], 0
        for (ax, az), (bx, bz) in zip(pts, pts[1:]):
            n = max(1, int(round(math.hypot(bx - ax, bz - az) / L)))
            for k in range(n):
                p, q = (ax + (bx - ax) * k / n, az + (bz - az) * k / n), (ax + (bx - ax) * (k + 1) / n, az + (bz - az) * (k + 1) / n)
                m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
                yaw = math.atan2(-(q[1] - p[1]), q[0] - p[0])
                hs = self.h([p[0], q[0]], [p[1], q[1]])
                ok = self.d([p[0], q[0], m[0]], [p[1], q[1], m[1]]).min() > clear and self.wet(*m)[0] < 0.7 and abs(hs[1] - hs[0]) < 0.9 * L and self.free(m[0], m[1], yaw, L / 2, 0.15, 0.25)
                if ok:
                    if not run:
                        run = [p]
                    run.append(q)
                    made += 1
                    if solid:
                        self.solid_box(m[0], m[1], L / 2, solid[0], yaw, solid[1], kind)
                elif run:
                    self._run(kind, run)
                    run = []
        if run:
            self._run(kind, run)
        return made

    def _run(self, kind, run):
        self.lines.append([kind, [[round(a, 2), round(b, 2)] for a, b in run]])

    def take_line(self, pts, r=0.6):
        for (ax, az), (bx, bz) in zip(pts, pts[1:]):
            L = math.hypot(bx - ax, bz - az)
            self.taken.append(((ax + bx) / 2, (az + bz) / 2, L / 2, r, (bx - ax) / max(L, 1e-6), -(bz - az) / max(L, 1e-6), 0.3))

    def path(self, pts, wide=3.0, kind="track"):
        """a worn way over the ground: a track (two ruts), a lane (all of it worn) or a foot path"""
        self.paths.append([kind, round(wide, 1), [[round(float(a), 1), round(float(b), 1)] for a, b in pts]])

    # ---- people
    def person(self, x, z, yaw, act, up=0.0):
        self.people.append([round(float(x), 2), round(float(z), 2), round(float(yaw), 2), act, round(up, 2)])

    def fans(self, x, z, yaw, wide, rows, share=0.8, act="fan", clear=12.0):
        """people in loose rows, the first one at (x, z), all looking along yaw"""
        n = 0
        for r in range(rows):
            u = -wide / 2 + self.rng.uniform(0, 0.8)
            while u < wide / 2:
                if self.rng.random() < share * (1 - 0.13 * r):
                    a, b = self.to(x, z, yaw, u, -r * 1.05 + self.rng.uniform(-0.3, 0.3))
                    if self.d(a, b)[0] > clear and self.wet(a, b)[0] < 0.7 and self.free(a, b, 0, 0.3, 0.3, 0.1):
                        self.person(a, b, yaw + self.rng.normal(0, 0.22), act)
                        n += 1
                u += self.rng.uniform(0.62, 1.25)
        return n

    def ring(self, x, z, r, n, act="talk", clear=12.0):
        """people standing together, looking at each other"""
        a0 = self.rng.uniform(0, 6.28)
        k = 0
        for i in range(n):
            a = a0 + 2 * math.pi * i / n + self.rng.normal(0, 0.12)
            q = r * self.rng.uniform(0.85, 1.2)
            px, pz = x + math.cos(a) * q, z + math.sin(a) * q
            if self.d(px, pz)[0] > clear and self.wet(px, pz)[0] < 0.7 and self.free(px, pz, 0, 0.25, 0.25, 0.05):
                self.person(px, pz, math.atan2(x - px, z - pz), act)
                k += 1
        return k

    # ---- done
    def outside(self):
        """nobody stands in something solid that came later"""
        P = np.array([[q[0], q[1]] for q in self.people]).reshape(-1, 2)
        bad = np.zeros(len(P), bool)
        for b in self.box:
            c, s = math.cos(b[4]), math.sin(b[4])
            dx, dz = P[:, 0] - b[0], P[:, 1] - b[1]
            bad |= (np.abs(dx * s + dz * c) < b[2] + 0.2) & (np.abs(dx * c - dz * s) < b[3] + 0.2)
        for r in self.round:
            bad |= np.hypot(P[:, 0] - r[0], P[:, 1] - r[1]) < r[2] + 0.2
        self.people = [q for q, b in zip(self.people, bad) if not b]

    def save(self):
        self.outside()
        out = dict(things=self.things, lines=self.lines, soft=self.soft, people=self.people, animals=self.animals, birds=self.birds, movers=self.movers, cables=self.cables,
                   wires=self.wires, trains=self.trains, paths=self.paths, clear=self.clear, fire=self.fire, poles=self.poles, heli=self.heli)
        lib.write(lib.site(self.tid, "places.json"), out)
        lib.write(lib.work(self.tid, "places.json"), dict(round=self.round, box=self.box, clear=self.clear))
        near = min([float(self.d(*self.corners(b[0], b[1], b[4], b[3], b[2])).min()) for b in self.box] + [99.0])
        return "%d things, %d lines, %d that give way, %d people, %d animals, %d solid (nearest %.1f m)" % (
            len(self.things), len(self.lines), sum(len(v) for v in self.soft.values()), len(self.people), len(self.animals), len(self.round) + len(self.box), near)

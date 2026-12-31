"""places_walled.py (v8.3): houses, landmarks and life round the eight tracks with walls (docs/3d-walled.md). A car never leaves these roads,
so nothing here is solid, houses and people stand close behind the barrier, and nothing gives way. By rules only, as places.py: from the spots of
terrain.py (mark:*, village, farm, start, finish, lookout), the shore, the slope and the road; what has no spot looks for its own place.

Who owns what: the grandstands, pits, the harbour town's houses, marina, pier and funfair are town.py's. Where its town.json (made after the road)
says `areas`, nothing of ours stands.
"""
import math
import os

import numpy as np

import lib
from places import BLUE, CARS, GREEN, RED, TEAM, WHITE, YELLOW, Places

OFF_BIG, OFF_SMALL, OFF_FOLK = 3.6, 2.2, 1.9      # m from the road's edge to a house, a thing, a person
HOTS = ["e8d9b8", "efe3cc", "e6c79a", "e9cfae", "d9b98a", "f0e2c4", "e3b98e"]          # plaster of a southern village
HUTS = ["d8493f", "2f79b8", "e8b437", "3f9d78", "e2788e", "5aa7c9", "f08a3c"]
SHADES = ["d8322c", "1f66b0", "f0b323", "2d9c7a", "e86a92", "f07a2a", "3aa6c4"]
HULLS = ["2b5f94", "b4332a", "2f7f6b", "e4e0d2", "274a63", "d99a2b", "3d6f3f"]


class Walled(Places):
    def __init__(self, tid):
        super().__init__(tid)
        self.dust = []
        self.belfries = []
        self.L = self.road.count * self.road.seg_len
        t, d = lib.site(tid, "town.json"), os.path.join(lib.ROOT, ".land", tid + ".json")
        if os.path.exists(t) and os.path.getmtime(t) >= os.path.getmtime(d):
            town = lib.read(t)
            for x, z, r in town.get("areas", []):
                self.taken.append((x, z, r * .86, r * .86, 1.0, 0.0, 0.0))
            for x, z, hu, hw, yaw in town.get("built", []):
                self.taken.append((x, z, hu, hw, math.cos(yaw), math.sin(yaw), 0.0))
            for q in town.get("props", []) + town.get("boats", []):
                m = 1.0 if len(str(q[0])) and str(q[0]) in ("bench", "tub") else 6.0
                self.taken.append((q[1], q[2], m, m, 1.0, 0.0, 0.0))
            for x, z, yaw, long, wide in town.get("jetties", []):
                for w in np.arange(4, long, 8):
                    self.taken.append((x + w * math.sin(yaw), z + w * math.cos(yaw), 5.0, 5.0, 1.0, 0.0, 0.0))
        self.sea = next((w for w in self.site.get("water", []) if w["kind"] == "sea"), None)
        self.shore = self._shore()

    # ---- what the off-road rules ask, nearer to the road; nothing is solid
    def fit(self, kind, x, z, yaw, pad=1.0, clear=None, drop=2.2, scale=1.0, water=False):
        big = self.kinds[kind]["size"][4] > 3.2
        least = OFF_BIG if big else OFF_SMALL
        return super().fit(kind, x, z, yaw, pad, least if clear is None else min(clear, least), drop, scale, water)

    def solid_box(self, x, z, hu, hw, yaw, h, kind):
        self.box.append([float(x), float(z), hw, hu, float(yaw), h, kind])       # (so that nobody stands in it; not saved)

    def line(self, kind, pts, closed=False, solid=None, clear=None):
        return super().line(kind, pts, closed, None, min(clear or 9, OFF_SMALL))

    def fans(self, x, z, yaw, wide, rows, share=0.8, act="fan", clear=12.0):
        return super().fans(x, z, yaw, wide, rows, share, act, min(clear, OFF_FOLK))

    def ring(self, x, z, r, n, act="talk", clear=12.0):
        return super().ring(x, z, r, n, act, min(clear, OFF_FOLK))

    def save(self):
        self.outside()
        P = np.array([[q[0], q[1]] for q in self.people]).reshape(-1, 2)
        if len(P):
            ok = (self.d(P[:, 0], P[:, 1]) > 1.6) & self.on_map(P[:, 0], P[:, 1], 6)
            self.people = [q for q, k in zip(self.people, ok) if k]
        self.box, self.round = [], []
        out = super().save()
        f = lib.site(self.tid, "places.json")
        d = lib.read(f)
        d["dust"] = self.dust
        lib.write(f, d)
        return out

    # ---- places
    def at(self, m):
        """sample m metres after the line"""
        return self.i_at(m)

    def scan(self, r, lo, hi, n=1, gap=200.0, side=None, slope=.16, wood=.5, seen=False):
        """n places r m wide, their middle lo .. hi m from the road's edge, level, dry and free; the flattest first: spots like terrain.py's"""
        out, cand = [], []
        for t in range(700):
            i = int(self.rng.integers(0, self.road.count))
            s = side or self.rng.choice([-1.0, 1.0])
            off = self.rng.uniform(lo, hi)
            x, z, yaw = self.beside(i, s, off)
            if not self.on_map(x, z, r + 12):
                continue
            d = self.d(x, z)[0]
            if d < lo * .9 or d > hi * 1.2:
                continue
            a = np.linspace(0, 2 * math.pi, 9)[:-1]
            X, Z = np.r_[x, x + r * .8 * np.cos(a)], np.r_[z, z + r * .8 * np.sin(a)]
            if self.wet(X, Z, False).max() > .3 or self.d(X, Z).min() < 6 or self.under_sea(X, Z).any():
                continue
            h = self.h(X, Z)
            g = (h.max() - h.min()) / (1.6 * r)
            if g > slope or self.cov(X, Z, 0).mean() > wood or not self.free(x, z, yaw, r * .8, r * .8, 1):
                continue
            up = float(h.mean() - self.road.py[i])
            cand.append((g * 3 + d / max(hi, 1) * .3 - (.01 * min(max(up, -8), 14) if seen else 0), x, z, yaw, i, s, r))
        for c in sorted(cand, key=lambda q: q[0]):
            if all(math.hypot(c[1] - o["x"], c[2] - o["z"]) > gap for o in out):
                out.append(dict(x=c[1], z=c[2], yaw=c[3], r=r, y=self.hi(c[1], c[2]), s=float(self.road.s(c[4])), side=c[5]))
                if len(out) == n:
                    break
        return out

    def by(self, *kinds):
        return [s for s in self.spots if s["kind"] in kinds]

    # ---- the sea
    def _shore(self):
        """points of the waterline every 4 m with the way out to sea: x, z, nx, nz"""
        if not self.sea:
            return np.zeros((0, 4))
        P = np.array(self.sea["shore"], float)
        L = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]
        t = np.arange(0, L[-1], 4.0)
        x, z = np.interp(t, L, P[:, 0]), np.interp(t, L, P[:, 1])
        k = np.ones(9) / 9
        sx, sz = np.convolve(np.pad(x, 4, "edge"), k, "valid"), np.convolve(np.pad(z, 4, "edge"), k, "valid")
        tx, tz = np.gradient(sx), np.gradient(sz)
        q = np.maximum(np.hypot(tx, tz), 1e-6)
        n = np.stack([-tz / q, tx / q], 1)
        lvl = self.sea["level"]
        a, b = self.h(x + n[:, 0] * 14, z + n[:, 1] * 14), self.h(x - n[:, 0] * 14, z - n[:, 1] * 14)
        s = np.where(a <= b, 1.0, -1.0)
        same = np.abs(a - b) < .3
        o = self.sea["out"]
        s = np.where(same, np.where(n[:, 0] * o[0] + n[:, 1] * o[1] >= 0, 1.0, -1.0), s)
        n *= s[:, None]
        ok = self.on_map(x, z, 30) & (np.abs(self.h(x, z) - lvl) < 6)
        return np.stack([x, z, n[:, 0], n[:, 1]], 1)[ok]

    def under_sea(self, x, z, deep=0.0):
        x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
        if not self.sea:
            return np.zeros(len(x), bool)
        return self.h(x, z) < self.sea["level"] - deep

    def shore_at(self, x, z):
        if not len(self.shore):
            return None
        d = np.hypot(self.shore[:, 0] - x, self.shore[:, 1] - z)
        k = int(np.argmin(d))
        return (*self.shore[k], float(d[k]), k)

    def afloat(self, kind, x, z, yaw, paint="", deep=.9, pad=1.0, y=None):
        """a boat on the water"""
        u, w, hu, hw = self.rect(kind)
        px, pz = self.corners(x, z, yaw, hu, hw)
        if self.sea and not self.under_sea(px, pz, deep).all():
            return False
        if not self.sea and self.wet(px, pz, False).min() < .9:
            return False
        if self.d(px, pz).min() < 5 or not self.free(x, z, yaw, hu, hw, pad):
            return False
        self.put(kind, x, z, yaw, paint, 1.0, self.sea["level"] if self.sea else y, pad=pad)
        return True

    # ---- people behind the barrier
    def crowd(self, i, side, wide, rows, off=2.6, share=.8, act="fan"):
        """spectators in loose rows that follow the road's edge"""
        r, road = self.rng, self.road
        n = 0
        for row in range(rows):
            u = -wide / 2 + r.uniform(0, .6)
            while u < wide / 2:
                j = i + u / road.seg_len
                j = int(round(j)) % road.count if road.closed else int(min(max(round(j), 0), road.count - 1))
                if r.random() < share * (1 - .12 * row):
                    f = (u / road.seg_len) % 1.0
                    x, z, yaw = self.beside(j, side, off + row * .95 + r.uniform(-.25, .25))
                    x += road.tx[j] * r.uniform(-.2, .2) + road.tx[j] * (f - .5) * .5
                    z += road.tz[j] * r.uniform(-.2, .2) + road.tz[j] * (f - .5) * .5
                    if self.d(x, z)[0] > OFF_FOLK and self.steep(x, z)[0] < .8 and self.wet(x, z, False)[0] < .5 and not self.under_sea(x, z)[0] and self.free(x, z, 0, .25, .25, .05):
                        self.person(x, z, yaw + r.normal(0, .25), act)
                        n += 1
                u += r.uniform(.6, 1.15)
        return n

    def flags(self, i, side, off, wide, step=6.0, high=(4.5, 6.5), size=1.5):
        for u in np.arange(-wide / 2, wide / 2 + .1, step):
            j = int(i + u / self.road.seg_len)
            if self.road.closed or 0 <= j < self.road.count:
                x, z, _ = self.beside(j % self.road.count, side, off)
                if self.d(x, z)[0] > 2 and self.wet(x, z, False)[0] < .5 and self.free(x, z, 0, .2, .2, .1) and not self.under_sea(x, z)[0]:
                    self.poles.append([round(x, 1), round(z, 1), round(float(self.rng.uniform(*high)), 1), size])

    def camp(self, x, z, yaw, wide, what, cars=4):
        """what guests bring: tents, grills, cars in a loose group of `wide` m"""
        r = self.rng
        for k in range(what):
            t = self.pick(["gazebo", "dometent", "dometent2", "picnic", "grill"] if self.biome != "city" else ["gazebo"])
            q = self.stand2(t, *self.to(x, z, yaw, r.uniform(-wide / 2, wide / 2), r.uniform(-5, 5)), yaw + r.uniform(-.4, .4), 6, self.pick(TEAM + SHADES))
            if q:
                self.ring(*self.to(q[0], q[1], q[3], 0, 3.0), .85, int(r.integers(2, 5)))
        for k in range(cars):
            self.car(*self.to(x, z, yaw, r.uniform(-wide / 2, wide / 2), -8 - r.uniform(0, 7)), yaw + r.choice([0, 1.57]), 8, ["car_a", "car_b", "car_c", "van", "jeep"])

    def stand2(self, kind, x, z, yaw, reach, paint="", drop=1.6, pad=.6, turn=0.0):
        """search and put, whatever it is (nothing falls over here); its place or None"""
        p = self.search(kind, x, z, yaw, reach, turn, 40, pad, drop)
        if p is None or self.under_sea(p[0], p[1])[0]:
            return None
        u, w, hu, hw = self.rect(kind)
        y = self.h(*self.corners(*self.to(p[0], p[1], p[2], u, w), p[2], hu, hw))
        self.put(kind, p[0], p[1], p[2], paint, 1.0, float(y.mean()) if hu < 3 else p[3], pad=pad)
        return p[0], p[1], p[3], p[2]

    def lookout(self, s, k):
        """a good corner: people five deep at the barrier, flags, behind them what they came with"""
        r = self.rng
        i, side = self.i_at(s["s"]), s["side"]
        n = self.crowd(i, side, 34, 5, 2.4, .86)
        if n < 20:
            side = -side
            n += self.crowd(i, side, 34, 5, 2.4, .86)
        self.flags(i, side, 8.6, 30, 7.5)
        x, z, yaw = self.beside(i, side, 14)
        for u in (-15, 15):
            q = self.to(x, z, yaw, u, 9)
            if self.d(*q)[0] > 1.9:
                self.person(*q, yaw, "photo")
        self.camp(x, z, yaw, 30, 5 if self.biome != "city" else 1, 5 if self.biome != "city" else 0)
        if self.biome in ("farmland", "speedway", "beach", "quarry") and k % 2 == 0:
            self.stand2("foodstand" if self.biome != "beach" else "icevan", *self.to(x, z, yaw, 20, -1), yaw, 9, self.pick(SHADES))
        return n

    def edge(self, step=85.0, corner=.85, straight=.35):
        """small groups all the way round, more where the road bends; marshals between them"""
        road, r = self.road, self.rng
        k = np.abs(self.bend)
        m = max(4, int(step / road.seg_len))
        n = 0
        for i0 in range(0 if road.closed else m, road.count - m, m):
            j = i0 + int(np.argmax(k[i0:i0 + m]))
            bend = k[j] > 1 / 190
            if r.random() < (corner if bend else straight):
                side = float(-np.sign(self.bend[j]) or 1) if r.random() < .72 else float(np.sign(self.bend[j]) or 1)
                got = self.crowd(j, side, r.uniform(9, 20) if bend else r.uniform(4, 10), 3 if bend else 1, 2.3, .8) or self.crowd(j, -side, r.uniform(8, 14), 2, 2.3, .8)
                n += got
                if got > 9 and r.random() < .5:
                    self.flags(j, side, 6.4, 12, 6.0)
                if got > 5 and r.random() < .4 and self.biome not in ("city",):
                    x, z, yaw = self.beside(j, side, r.uniform(11, 18))
                    self.car(x, z, yaw + r.choice([0, 1.57]), 6, ["car_a", "car_b", "car_c", "van", "camper", "jeep"])
            if (i0 // m) % 2 == 0:
                x, z, yaw = self.beside((i0 + 3) % road.count, r.choice([-1.0, 1.0]), 2.0)
                if self.wet(x, z, False)[0] < .5 and self.free(x, z, 0, .3, .3, .1):
                    self.person(x, z, yaw, "marshal")
        return n

    def parking(self, x, z, yaw, rows, cols, kinds=("car_a", "car_b", "car_c", "car_a", "car_b", "van", "jeep"), full=.88):
        """cars in rows on a field"""
        n = 0
        for a in range(rows):
            for b in range(cols):
                if self.rng.random() > full:
                    continue
                q = self.to(x, z, yaw, (b - cols / 2) * 2.75, -a * 5.4 - (2.6 if a % 2 else 0) * 0 - (a // 2) * 5.0)
                t = yaw + math.pi / 2 + (math.pi if a % 2 else 0) + self.rng.normal(0, .035)
                kind = self.pick(kinds)
                y = self.fit(kind, *q, t, .12, None, 1.5)
                if y is not None and not self.under_sea(*q)[0]:
                    h = self.h(*self.corners(*q, t, 2, .9))
                    self.put(kind, *q, t, self.pick(CARS), 1.0, float(h.mean()), pad=.1)
                    n += 1
        return n

    # ---- traffic on lanes in the distance
    def sideroad(self, movers, off=(42, 80), long=300.0, tries=60, kind="lane", slope=.30):
        """a lane beside the road and what drives there and back on it: movers = [(kind, speed, paint), ...]"""
        r, road = self.rng, self.road
        n = int(long / road.seg_len)
        if road.count < n + 20:
            return False
        for t in range(tries):
            i = int(r.integers(8, road.count - n - 8)) if not road.closed else int(r.integers(0, road.count))
            side, o = r.choice([-1.0, 1.0]), r.uniform(*off)
            ks = [(i + int(k)) % road.count for k in np.linspace(0, n, 9)]
            P = np.array([self.beside(k, side, o + 5 * math.sin(a * .9 + t))[:2] for a, k in enumerate(ks)])
            X, Z = np.concatenate([P[:, 0], (P[1:, 0] + P[:-1, 0]) / 2]), np.concatenate([P[:, 1], (P[1:, 1] + P[:-1, 1]) / 2])
            D = np.hypot(*np.diff(P, axis=0).T)
            if not self.on_map(X, Z, 12).all() or self.d(X, Z).min() < off[0] * .55 or self.wet(X, Z, False).max() > .35 or self.under_sea(X, Z).any() or D.min() < 8 or self.steep(X, Z, 5).max() > slope:
                continue
            if not all(self.free(a, b, 0, 2.5, 2.5, .5) for a, b in zip(X, Z)):
                continue
            d = np.gradient(P, axis=0)
            d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]
            nn = np.stack([d[:, 1], -d[:, 0]], 1)
            there, back = P + nn * 1.7, (P - nn * 1.7)[::-1]
            turn = lambda c, v, w: [c + w * 6 * math.cos(a) + v * 9 * math.sin(a) for a in (.9, 1.57, 2.24)]  # noqa: E731
            way = np.concatenate([there, turn(P[-1], d[-1], nn[-1]), back, turn(P[0], -d[0], -nn[0])])
            for a, m in enumerate(movers):
                self.movers.append([m[0], m[1], [[round(float(x), 1), round(float(z), 1)] for x, z in way], None, round((a + .31 * (a % 2)) / len(movers), 3), m[2]])
            self.take_line([tuple(q) for q in P], 4.0)
            self.path([tuple(q) for q in P], 6.4, kind)
            for x, z in P:
                self.clear.append([round(float(x), 1), round(float(z), 1), 5.5])
            return True
        return False

    def loop(self, movers, x, z, r, squash=1.6, yaw=0.0):
        """what goes round and round on a level piece of ground"""
        a = np.linspace(0, 2 * math.pi, 13)[:-1]
        p = [self.to(x, z, yaw, squash * r * math.cos(v), r * math.sin(v)) for v in a]
        for k, m in enumerate(movers):
            self.movers.append([m[0], m[1], [[round(float(u), 1), round(float(v), 1)] for u, v in p], None, round(k / len(movers), 3), m[2]])
        self.path(p + p[:2], 5.5, "track")

    # ---- farmland --------------------------------------------------------------------------------------------------------------
    def bigfarm(self, s, n):
        """house, barn, silos, an open barn full of hay, machines in the yard, hens, a dog, cows beyond"""
        r = self.rng
        x, z, yaw = s["x"], s["z"], s["yaw"]
        h = self.stand2(["farmhouse_a", "farmhouse_b"][n % 2], *self.to(x, z, yaw, -17, -3), yaw, 14, "", 3.0, 2.0, .15)
        b = self.stand2("barnbig", *self.to(x, z, yaw, 16, -6), yaw - .12, 16, "", 3.2, 2.0, .1)
        self.stand2("silos", *self.to(x, z, yaw, 33, -9), yaw, 16, "", 2.4, 1.0)
        self.stand2("dutchbarn", *self.to(x, z, yaw, -4, -27), yaw + .1, 18, "", 2.8, 1.5)
        for k, u, w, t in (("tractor", 4, 6, .5), ("haywagon", 14, 9, 1.4), ("bales", 24, 6, .3), ("trailer", -2, 11, 2.6), ("trough", -8, -14, 0), ("woodpile2", -26, 3, 1.5)):
            self.stand2(k, *self.to(x, z, yaw, u, w), yaw + t, 9, self.pick([RED, GREEN, BLUE]), 1.4)
        if h:
            for t in ("laundry", "bench", "crates"):
                self.stand2(t, *self.to(h[0], h[1], h[3], r.uniform(-9, 9), 8), h[3], 7, "", 1.0)
            self.car(*self.to(h[0], h[1], h[3], -9, 6), yaw, 7, ["car_a", "pickup", "jeep"])
            self.drive(*self.to(h[0], h[1], h[3], 6, 9), 3.6, "lane")
            self.line("fence_picket", [self.to(h[0], h[1], h[3], u, w) for u, w in ((1.4, 11), (11, 11), (11, 4))])
            self.line("fence_picket", [self.to(h[0], h[1], h[3], u, w) for u, w in ((-1.4, 11), (-9, 11), (-9, 4))])
        self.ring(*self.to(x, z, yaw, 2, 3), .85, 3, "work")
        self.herd("hen", 12, *self.to(x, z, yaw, -6, 1), 6)
        self.dog(*self.to(x, z, yaw, 0, 5))
        i = self.i_at(s["s"])
        for di in (30, -30, 48, -48, 66, -66):
            if self.pasture(i + di, s["side"], "cow", 11, off=r.uniform(5.5, 9), long=r.uniform(55, 85), deep=r.uniform(32, 50)):
                break

    def hamlet(self, s, kinds, n=14, church="church", garden=True):
        """a village seen across the fields, its church in the middle"""
        r = self.rng
        x, z, yaw, R = s["x"], s["z"], s["yaw"], s["r"]
        c = self.stand2(church, x, z, yaw + math.pi / 2 * r.choice([-1, 1]) + r.uniform(-.3, .3), 16, "", 4.0, 3.0) if church else None
        made = 0
        for t in range(120):
            q = R * 1.15 * math.sqrt((t + 3) / 120)
            a = t * 2.39996
            p = self.stand2(self.pick(kinds), x + q * math.cos(a), z + q * math.sin(a), yaw + r.choice([0, math.pi / 2, math.pi, 0]) + r.normal(0, .15), 3, self.pick(self.b["paints"]), 3.0, 3.0)
            made += p is not None
            if made >= n:
                break
        if garden:
            for t in range(5):
                a = r.uniform(0, 6.28)
                self.line(self.b["garden"], [(x + R * 1.2 * math.cos(a + k * .1), z + R * 1.2 * math.sin(a + k * .1)) for k in range(5)])
        print("  village in the distance: %d houses%s" % (made, "" if c else ", no church"))
        return made

    def meadows(self, n, kinds, off=(5.0, 9.0)):
        """fields with animals beside the road"""
        r, got = self.rng, 0
        for t in range(n * 14):
            kind, m = kinds[got % len(kinds)]
            if self.pasture(int(r.integers(0, self.road.count)), r.choice([-1.0, 1.0]), kind, m, off=r.uniform(*off), long=r.uniform(55, 90), deep=r.uniform(30, 52)):
                got += 1
                if got == n:
                    break
        return got

    def bales(self, n):
        for t in range(n):
            self.bale_field(int(self.rng.integers(0, self.road.count)), self.rng.choice([-1.0, 1.0]))

    def mark_clubhouse(self, s):
        """the club's day: its house, the tea tent, a paddock of vans, awnings and small racing cars, bunting, everybody there"""
        r = self.rng
        i, side = self.i_at(s["s"]), s["side"]
        x, z, yaw = s["x"], s["z"], s["yaw"]
        # (near the road's side of its place: seen from the grid)
        p = self.search("clubhouse", *self.to(x, z, yaw, -4, s["r"] * .42), yaw, s["r"] * .5, 0, 60, 1.5, 3.0) or self.search("clubhouse", *self.to(x, z, yaw, -10, 0), yaw, s["r"] * .9, 0, 90, 1.5, 3.0) or self.search("clubhouse", x, z, yaw, 80, .3, 160, 1.0, 4.0)
        if p:
            x, z, yaw = p[0], p[1], p[2]
            self.put("clubhouse", x, z, yaw, "", 1.0, p[3], pad=2.0)
            # from the grid one sees it over a mown lawn with the members' cars on it: no tree, hedge or crop between
            if 25 < s["s"] < 200:
                g = self.road.point(self.i_at(-14), side * 2.0)
                n = math.hypot(x - g[0], z - g[1])
                for t in np.arange(24, n - 4, 6.0):
                    self.clear.append([round(g[0] + (x - g[0]) * t / n, 1), round(g[1] + (z - g[1]) * t / n, 1), round(9 + t * .06, 1)])
                    self.clear.append([round(g[0] + (x + 24 * math.cos(yaw) - g[0]) * t / n, 1), round(g[1] + (z - 24 * math.sin(yaw) - g[1]) * t / n, 1), round(8 + t * .06, 1)])
                for m in np.arange(26, s["s"] - 26, 5.2):
                    for off in (9.5, 17.0):
                        c = self.beside(self.i_at(m + (off - 9) * .3), side, off)
                        if r.random() < .8:
                            self.stand2(self.pick(["clubcar", "clubcar", "car_b", "clubcar"]), c[0], c[1], c[2] + math.pi / 2 + .5, 1.2, self.pick(TEAM + SHADES), 1.0, .3)
                        if r.random() < .5:
                            self.ring(*self.beside(self.i_at(m + 2.4), side, off + 3.6)[:2], .8, int(r.integers(1, 4)))
            for k in range(9):
                self.ring(*self.to(x, z, yaw, r.uniform(-12, 12), 8.2 + r.uniform(0, 4)), .85, int(r.integers(2, 5)))
            for k in range(10):
                q = self.to(x, z, yaw, -9 + 2.0 * k, 4.7)
                self.person(*q, yaw + r.normal(0, .3), "fan", max(0.0, p[3] + .5 - self.hi(*q)))
        q = self.stand2("marquee", *self.to(x, z, yaw, 22, 1), yaw, 14, "", 1.8, 1.5)
        if q:
            for k in range(7):
                self.ring(*self.to(q[0], q[1], q[3], r.uniform(-6, 6), r.uniform(4, 8)), .8, int(r.integers(2, 5)))
        for u in (-14, -4, 6, 16, 26):
            self.line("bunting", [self.to(x, z, yaw, u, 12.5), self.to(x, z, yaw, u + 8, 12.5)])
        for row in range(3):                                 # the paddock behind
            for u in range(-26, 32, 9):
                c = self.pick(TEAM + SHADES)
                g = self.stand2(self.pick(["gazebo", "gazebo2", "gazebo"]), *self.to(x, z, yaw, u + r.uniform(-1, 1), -13 - row * 14), yaw + (math.pi if row % 2 else 0), 4, c, 1.6, .5)
                if not g:
                    continue
                self.stand2("clubcar", *self.to(g[0], g[1], g[3], .4, 4.2), g[3] + math.pi / 2 + r.normal(0, .2), 2.5, self.pick(TEAM + SHADES), 1.0, .3)
                self.stand2(self.pick(["van", "van", "camper", "trailer"]), *self.to(g[0], g[1], g[3], 0, -5.0), g[3] + r.choice([0, math.pi]), 4, c, 1.4, .4)
                self.ring(*self.to(g[0], g[1], g[3], 0, 2.4), 1.0, 3, "mech")
        self.parking(*self.to(x, z, yaw, -44, -4), yaw, 4, 11)
        f = self.to(x, z, yaw, 10, 9)
        for k in range(3):
            self.car(*self.to(x, z, yaw, 34 + 4 * k, 8), yaw + 1.57, 8)
        self.drive(*f, 5, "lane")
        self.crowd(i, side, 60, 3, 2.4, .7)
        self.flags(i, side, 7.5, 56, 8.0)

    def mark_windmill(self, s):
        p = self.search("windmill", s["x"], s["z"], s["yaw"], max(s["r"], 22), .35, 120, 1.0, 3.0) or self.search("windmill", s["x"], s["z"], s["yaw"], 80, .35, 200, 1.0, 4.5)
        if p:
            self.put("windmill", p[0], p[1], p[2], "", 1.0, p[3] - .2, pad=3)
            if s["side"] and self.d(p[0], p[1])[0] < 120:      # the cars that come see it: no wood between
                for back in (190, 130, 80):
                    g = self.beside(self.i_at(s["s"] - back), s["side"], 2.0)
                    n = math.hypot(p[0] - g[0], p[1] - g[1])
                    for t in np.arange(8, n, 7.0):
                        self.clear.append([round(g[0] + (p[0] - g[0]) * t / n, 1), round(g[1] + (p[1] - g[1]) * t / n, 1), 8.0])
            self.stand2("farmhouse_b", *self.to(p[0], p[1], p[2], -19, -5), p[2], 12, "", 3.0, 2)
            self.drive(*self.to(p[0], p[1], p[2], 0, 7), 2.6)
            self.visitors(p[0], p[1], p[2], 7, 2, 1)
            self.stand2("haywagon", *self.to(p[0], p[1], p[2], 9, 5), p[2] + .8, 7)

    # ---- vineyards ---------------------------------------------------------------------------------------------------------------
    def street(self, s, k):
        """a village the road runs through: houses wall to wall behind both barriers, a square with fountain, church and cafe"""
        r, road = self.rng, self.road
        i0, R, seg = self.i_at(s["s"]), s["r"] + 28, road.seg_len
        kinds = self.b["houses"]
        sq = s["side"]
        made = 0
        idx = lambda m: int(i0 + m / seg) % road.count if road.closed else int(min(max(i0 + m / seg, 2), road.count - 3))  # noqa: E731
        # the square first: it takes the best place
        for m0 in (0, 18, -18, 36, -36, 54, -54):
            x, z, yaw = self.beside(idx(m0), sq, 13)
            y = self.fit("fountain", x, z, yaw, 2, 5, 1.6)
            c = self.search("belfry", *self.to(x, z, yaw, 0, -22), yaw, 9, .1, 40, .5, 3.4)
            if y is not None and c:
                break
        else:
            m0 = 0
            y = None
        if y is not None:
            self.put("fountain", x, z, yaw, "", 1.0, float(self.h(x, z)[0]) + .02, pad=1.5)
            if all(math.hypot(c[0] - q[0], c[1] - q[1]) > 220 for q in self.belfries):   # one to a village, however many spots it has
                self.put("belfry", c[0], c[1], c[2], "", 1.0, c[3], pad=1.0)
                self.belfries.append(c)
            self.stand2("cafe", *self.to(x, z, yaw, -9.5, 3), yaw, 4, self.pick([RED, "2d7a5a", YELLOW]), 1.2, .4)
            self.terrace(-1)
            for u in (8, 11.5):
                p = self.stand2("stall", *self.to(x, z, yaw, u, 2), yaw + math.pi * 0, 4, self.pick([RED, BLUE, GREEN, YELLOW]), 1.2)
                if p:
                    self.ring(*self.to(p[0], p[1], p[3], 0, 2.2), .8, 3)
            for t in range(7):
                self.ring(*self.to(x, z, yaw, r.uniform(-13, 13), r.uniform(-4, 8)), .85, int(r.integers(2, 5)))
            self.stand2("bench", *self.to(x, z, yaw, 4, 4), yaw, 3)
            self.stand2("bench", *self.to(x, z, yaw, -4, 4), yaw, 3)
            self.take(x, z, yaw, 13.5, 9.5, 0)
        for row, off in ((0, 3.4), (1, 17.0), (2, 31.0)):
            for side in (1.0, -1.0):
                u = -R + row * 9 + r.uniform(0, 5)
                while u < R - row * 9:
                    kind = self.pick(kinds)
                    a = self.kinds[kind]["size"]
                    wide = a[1] - a[0]
                    done = False
                    for back in (0.0, 1.6, 4.0):
                        x, z, yaw = self.beside(idx(u + wide / 2), side, off + back + a[3] + (r.uniform(0, .4) if row == 0 else r.uniform(0, 4)))
                        q = yaw + (0 if row == 0 else r.normal(0, .12) + (math.pi if r.random() < .3 else 0))
                        y = self.fit(kind, x, z, q, .05 if row == 0 else 1.2, 2.6, 2.9)
                        if y is not None:
                            self.put(kind, x, z, q, self.pick(HOTS), 1.0, y, pad=.05)
                            made += 1
                            done = True
                            if row == 0:                     # who lives there looks on from the door
                                if r.random() < .55:
                                    f = self.to(x, z, yaw, r.uniform(-wide / 3, wide / 3), a[3] + .55)
                                    if self.d(*f)[0] > 1.7:
                                        self.people.append([round(f[0], 2), round(f[1], 2), round(yaw, 2), "fan", 0.0])
                            elif r.random() < .35:
                                self.stand2(self.pick(["laundry", "laundry2", "woodpile", "crates", "pots"]), *self.to(x, z, q, r.uniform(-3, 3), a[3] + 2.6), q, 3, "", 1.0, .2)
                            break
                    u += (wide + (.12 if r.random() < .72 else r.uniform(2.6, 6.0))) if done and row == 0 else (wide + r.uniform(2, 9) if done else 4.0)
        # people in the gaps and along the walls, washing over the alleys
        for m in np.arange(-R, R, 9.0):
            for side in (1.0, -1.0):
                if r.random() < .6:
                    self.crowd(idx(m), side, r.uniform(3, 7), 1, 2.1, .7)
        self.flags(idx(-R - 6), sq, 3.2, 8, 7.0)
        self.flags(idx(R + 6), -sq, 3.2, 8, 7.0)
        a, b = self.beside(idx(-R), sq, 15.4)[:2], self.beside(idx(R), sq, 15.4)[:2]
        self.path([a] + [self.beside(idx(m), sq, 15.4)[:2] for m in np.linspace(-R * .7, R * .7, 7)] + [b], 2.6, "lane")
        print("  street village: %d houses, square %s" % (made, y is not None))

    def terrace(self, k):
        """guests at the tables of the k-th cafe"""
        c = [t for t in self.things if t[0] == "cafe"]
        if not c:
            return
        _, x, z, y, yaw = c[k][:5]
        for t, (u, w) in enumerate(((-2.7, 1.2), (2.7, 1.2), (-2.7, -1.6), (2.7, -1.6))):
            for j in range(4):
                if self.rng.random() < .62:
                    a = j * 1.57 + t
                    p = self.to(x, z, yaw, u + .85 * math.cos(a), w + .85 * math.sin(a))
                    self.person(*p, yaw + math.atan2(-math.cos(a), -math.sin(a)), "sit", max(0.0, y - self.hi(*p)))

    def mark_castle(self, s):
        p = self.search("chateau", s["x"], s["z"], s["yaw"], s["r"], .3, 90, 0, 9.0) or self.search("chateau", s["x"], s["z"], s["yaw"], 90, .6, 200, 0, 14.0)
        if p is None:
            print("  !! no place for the castle")
            return
        h = self.h(*self.corners(p[0], p[1], p[2], 21, 16, 5))
        self.put("chateau", p[0], p[1], p[2], "", 1.25, float(np.percentile(h, 60)), pad=3)
        self.clear.append([round(p[0], 1), round(p[1], 1), 82.0])      # no tree on the hill's top hides it
        self.drive(*self.to(p[0], p[1], p[2], 0, 24), 4.5, "lane")
        self.visitors(p[0], p[1], p[2], 24, 3, 3)
        self.birds.append(["crow", round(p[0], 1), 38, round(p[1], 1), 26, 12])

    def mark_winery(self, s):
        r = self.rng
        p = self.search("winery", s["x"], s["z"], s["yaw"], s["r"] * .9, .1, 90, 1.5, 3.2) or self.search("winery", s["x"], s["z"], s["yaw"], 90, .2, 200, 1.0, 4.0)
        if p is None:
            print("  !! no place for the winery")
            return
        x, z, yaw = p[0], p[1], p[2]
        self.put("winery", x, z, yaw, "", 1.0, p[3], pad=1.5)
        for u, w in ((-16, 10), (-9, 13)):
            self.stand2("casks", *self.to(x, z, yaw, u, w), yaw + r.uniform(-.3, .3), 6, "", 1.2)
        g = self.stand2("grapecart", *self.to(x, z, yaw, -3, 14), yaw + .3, 7, "", 1.4)
        if g:
            self.stand2("tractor", *self.to(g[0], g[1], g[3], 4.4, 0), g[3], 3, RED, 1.4, .1)
        for k in range(5):
            self.ring(*self.to(x, z, yaw, r.uniform(-12, 14), 9 + r.uniform(0, 5)), .85, int(r.integers(2, 5)))
        self.ring(*self.to(x, z, yaw, -4, 11), 1.1, 4, "work")
        self.stand2("van", *self.to(x, z, yaw, -20, 8), yaw + .4, 8, "7a2430")
        for k in range(5):
            self.car(*self.to(x, z, yaw, 8 + 3 * k, 18), yaw + 1.57, 6)
        self.drive(*self.to(x, z, yaw, -2, 13), 4.5, "lane")

    def pickers(self, n):
        """the harvest: people between the rows, a cart with a tractor, baskets"""
        r, got = self.rng, 0
        for t in range(n * 12):
            i = int(r.integers(0, self.road.count))
            side = r.choice([-1.0, 1.0])
            x, z, yaw = self.beside(i, side, r.uniform(7, 26))
            if self.d(x, z)[0] < 6 or self.wet(x, z, False)[0] > .3 or self.cov(x, z, 0)[0] > .4 or self.steep(x, z, 6)[0] > .4 or not self.free(x, z, yaw, 6, 6, 1):
                continue
            along = yaw + math.pi / 2
            for k in range(int(r.integers(4, 8))):
                q = self.to(x, z, yaw, r.uniform(-7, 7), 2.4 * int(r.integers(-2, 3)))
                self.person(*q, along + r.choice([0, math.pi]) + r.normal(0, .5), "work")
            g = self.stand2("grapecart", *self.to(x, z, yaw, 9, 0), along, 6, "", 1.6)
            if g and r.random() < .7:
                self.stand2("tractor", *self.to(g[0], g[1], g[3], 4.4, 0), g[3], 2, self.pick([RED, GREEN, BLUE]), 1.6, .1)
            self.stand2("crates", *self.to(x, z, yaw, -5, 1), yaw, 4, "", 1.0)
            got += 1
            if got == n:
                break

    # ---- the quarry ------------------------------------------------------------------------------------------------------------------
    def mark_crusher(self, s):
        p = self.search("crusher", s["x"], s["z"], s["yaw"], s["r"] * .8, .3, 90, 0, 7.0) or self.search("crusher", s["x"], s["z"], s["yaw"], 120, .8, 260, 0, 11.0)
        if p is None:
            print("  !! no place for the crusher")
            return
        x, z, yaw = p[0], p[1], p[2]
        y = float(np.median(self.h(*self.corners(x, z, yaw, 24, 8, 5))))
        self.put("crusher", x, z, yaw, "", 1.0, y, pad=1.0)
        for u, w in ((-14.6, 0), (4, 21), (18, 19)):
            q = self.to(x, z, yaw, u, w)
            self.dust.append([round(q[0], 1), round(y + (6.5 if w == 0 else 7.0), 1), round(q[1], 1), 7.0, 1.6])
        for k, (u, w) in enumerate(((-6, 12), (0, 14))):
            self.stand2("sitehut", *self.to(x, z, yaw, u - 14, w), yaw + .1, 8, ["4f7f9e", "c9a13a"][k], 1.6)
        self.stand2("dumper", *self.to(x, z, yaw, 28, 8), yaw + 1.0, 12, "", 1.8)
        self.stand2("shovel", *self.to(x, z, yaw, 10, 30), yaw + 2.2, 12, "", 1.8)
        for k in range(3):
            self.car(*self.to(x, z, yaw, -24 + 4 * k, 16), yaw, 8, ["pickup", "jeep", "van"])
        self.ring(*self.to(x, z, yaw, -10, 9), 1.0, 4, "work")
        self.drive(*self.to(x, z, yaw, -20, 10), 6, "lane")

    def mark_digger(self, s):
        r = self.rng
        x, z, yaw = s["x"], s["z"], s["yaw"]
        p = self.search("digger", x, z, yaw + .5, s["r"], .4, 90, 6.0, 2.4) or self.search("digger", x, z, yaw + .5, 90, .4, 200, 4.0, 4.0)
        if p is None:
            print("  !! no place for the digger")
            return
        self.put("digger", p[0], p[1], p[2], "", 1.0, float(np.median(self.h(*self.corners(p[0], p[1], p[2], 4, 2.5)))) + .02, pad=1.0)
        q = self.to(p[0], p[1], p[2], 9.5, -1)
        self.dust.append([round(q[0], 1), round(self.hi(*q) + 1.0, 1), round(q[1], 1), 6.0, 1.5])
        self.stand2("dumper", *self.to(p[0], p[1], p[2], 5, 10.5), p[2] + .3, 7, "", 2.4, .6)
        self.stand2("heap_a", *self.to(p[0], p[1], p[2], 15, -9), yaw, 9, "", 3.2, 0)
        self.stand2("heap_c", *self.to(p[0], p[1], p[2], -10, -6), yaw, 8, "", 2.4, 0)
        self.ring(*self.to(p[0], p[1], p[2], -8, 9), 1.0, 3, "work")

    def mark_lake(self, s):
        """somebody always swims in a quarry's lake"""
        r = self.rng
        for w in self.site.get("water", []):
            if w["kind"] != "lake":
                continue
            P = np.array(w["poly"])
            c = P.mean(0)
            for k in range(26):
                q = P[int(r.integers(0, len(P)))]
                v = (q - c) / max(np.hypot(*(q - c)), 1e-6)
                a = q + v * r.uniform(1.5, 6)
                if self.d(*a)[0] > 6 and self.steep(*a)[0] < .5 and self.free(*a, 0, .8, .8, .5):
                    self.ring(*a, .9, int(r.integers(1, 4)))
                    if r.random() < .4:
                        self.stand2("bathers_d", *(a + v * 3), math.atan2(-v[0], -v[1]), 4, "", 1.2)

    def quarry(self):
        r = self.rng
        for s in self.scan(15, 24, 95, 3, 120, slope=.13):
            if self.d(s["x"], s["z"])[0] > 30:
                self.stand2("heap_b", s["x"], s["z"], s["yaw"], 1, "", 3.0, 0.0)
                self.loop([("dumper", 6.0, ""), ("shovel", 4.5, "")][: 1 + int(r.random() < .5)], s["x"], s["z"], 13, 1.7, s["yaw"])
                self.take(s["x"], s["z"], s["yaw"], 26, 17, 1)
                self.dust.append([round(s["x"], 1), round(s["y"] + .8, 1), round(s["z"], 1), 5.0, 1.8])
        self.sideroad([("dumper", 9.0, ""), ("dumper", 9.0, ""), ("pickup", 13.0, "e4e0d2")], (18, 60), 260, 160, slope=.36)
        n = 0
        for t in range(300):
            i = int(r.integers(0, self.road.count))
            x, z, yaw = self.beside(i, r.choice([-1.0, 1.0]), r.uniform(9, 46))
            k = self.pick(["heap_a", "heap_b", "heap_c", "heap_c", "heap_a", "sitehut", "tank", "barrels", "pickup"])
            if self.steep(x, z, 7)[0] < .22 and self.stand2(k, x, z, yaw + r.uniform(-.5, .5), 3, self.pick(["4f7f9e", "c9a13a", "e4e0d2"]), 3.4 if "heap" in k else 1.4, 1.5):
                n += 1
                if n == 26:
                    break

    # ---- the speedway ------------------------------------------------------------------------------------------------------------------
    def mark_infield(self, s):
        """the infield: rows of motor homes with their awnings out, tents, grills smoking, people on the roofs, team lorries, cars"""
        r = self.rng
        x, z, yaw, R = s["x"], s["z"], s["yaw"], max(s["r"], 50) * 1.5
        n = 0
        for a, w in enumerate(np.arange(-R, R + 1, 14.5)):
            for u in np.arange(-R, R + 1, 12.5):
                if math.hypot(u, w) > R * 1.08 or r.random() < .13:
                    continue
                px, pz = self.to(x, z, yaw, u + r.uniform(-1, 1), w)
                if not self.on_map(px, pz, 12) or self.d(px, pz)[0] < 9:
                    continue
                k = self.pick(["motorhome_a", "motorhome_b", "camper", "motorhome_a", "motorhome_b", "dometent2", "van"])
                q = self.stand2(k, px, pz, yaw + (math.pi if a % 2 else 0) + r.normal(0, .05), 2.5, self.pick(TEAM + SHADES + CARS), 1.6, .4)
                if not q:
                    continue
                n += 1
                if "motorhome" in k and r.random() < .5:
                    for t in range(int(r.integers(2, 5))):
                        p = self.to(q[0], q[1], q[3], r.uniform(-3.6, 1.5), r.uniform(-.8, .8))
                        self.people.append([round(p[0], 2), round(p[1], 2), round(yaw + r.normal(0, .6), 2), "roof", round(q[2] + 3.16 - self.hi(*p), 2)])
                if r.random() < .5:
                    self.stand2(self.pick(["grill", "gazebo", "picnic", "dometent"]), *self.to(q[0], q[1], q[3], r.uniform(-3, 3), 6), q[3], 3, self.pick(SHADES), 1.2, .2)
                if r.random() < .7:
                    self.ring(*self.to(q[0], q[1], q[3], r.uniform(-3, 3), 4.6), .9, int(r.integers(2, 6)))
                if r.random() < .30:
                    p = self.to(q[0], q[1], q[3], 5.6, -1.4)
                    self.poles.append([round(p[0], 1), round(p[1], 1), round(float(r.uniform(6, 9)), 1), 1.9])
        for k in range(4):
            self.stand2("foodstand", *self.to(x, z, yaw, r.uniform(-R, R), r.uniform(-R, R)), yaw, 14, self.pick(SHADES), 1.4)
            self.stand2("loos", *self.to(x, z, yaw, r.uniform(-R, R), r.uniform(-R, R)), yaw, 14, "", 1.4)
        print("  infield: %d campers" % n)

    def rail_side(self, side, off, share=.75, least=430.0):
        """camping along the track, at the inside wall of the bends and the back straight: motor homes in groups, their owners on the roofs and at the grill"""
        r, road = self.rng, self.road
        lap = road.count * road.seg_len
        m, n, group = least, 0, 0
        while m < lap - least:
            if group <= 0:                               # a gap, then the next group
                m += r.uniform(9, 34) if r.random() < .9 else 90
                group = int(r.integers(4, 10))
                across = r.random() < .6
                continue
            group -= 1
            k = self.pick(["motorhome_a", "motorhome_b", "motorhome_a", "camper", "motorhome_b"])
            x, z, yaw = self.beside(self.i_at(m), side, off + (4 if across else 0) + r.uniform(-.6, .6))
            m += 7.4 if across else 13.0
            if r.random() > share + .2:
                continue
            q = self.stand2(k, x, z, yaw + (math.pi / 2 * r.choice([-1, 1]) if across else 0) + r.normal(0, .06), 2.0, self.pick(TEAM + SHADES + CARS), 2.0, .4)
            if not q:
                continue
            n += 1
            if "motorhome" in k:
                for t in range(int(r.integers(2, 6))):
                    p = self.to(q[0], q[1], q[3], r.uniform(-3.6, 1.5), r.uniform(-.8, .8))
                    self.people.append([round(p[0], 2), round(p[1], 2), round(yaw + r.normal(0, .4), 2), "roof", round(q[2] + 3.16 - self.hi(*p), 2)])
            if not across or r.random() < .4:
                g = self.to(x, z, yaw, r.uniform(-3, 3), 5.5)
                self.ring(*g, .9, int(r.integers(2, 6)))
                if r.random() < .5:
                    self.stand2(self.pick(["grill", "gazebo", "picnic"]), *self.to(x, z, yaw, r.uniform(-5, 5), 6), yaw, 3, self.pick(SHADES), 1.4, .2)
            if r.random() < .35:
                p = self.to(x, z, yaw, r.uniform(-3, 3), -4)
                self.poles.append([round(p[0], 1), round(p[1], 1), round(float(r.uniform(6, 9)), 1), 1.9])
        print("  at the rail: %d campers" % n)

    def lorries(self, s, n=8):
        """the teams' lorries side by side"""
        x, z, yaw = s["x"], s["z"], s["yaw"]
        for k in range(n):
            c = self.pick(TEAM + SHADES)
            q = self.stand2("hauler", *self.to(x, z, yaw, (k - n / 2) * 6.2, -6), yaw + math.pi / 2, 5, c, 2.0, .6)
            if q:
                g = self.stand2("gazebo2", *self.to(q[0], q[1], q[3], -13.5, 0), q[3] + math.pi / 2, 3, c, 1.4, .2)
                if g:
                    self.ring(g[0], g[1], 1.2, 3, "mech")

    # ---- the coast -----------------------------------------------------------------------------------------------------------------------
    def mark_lighthouse(self, s):
        p = self.search("lighttower", s["x"], s["z"], s["yaw"], max(s["r"], 26), .2, 120, 0, 4.0) or self.search("lighttower", s["x"], s["z"], s["yaw"], 80, .5, 260, 0, 8.0)
        if p is None:
            print("  !! no place for the lighthouse")
            return
        h = self.h(*self.corners(p[0], p[1], p[2], 14, 6, 5))
        self.put("lighttower", p[0], p[1], p[2], "", 1.0, float(np.percentile(h, 70)), pad=2)
        self.drive(*self.to(p[0], p[1], p[2], 0, 10), 2.8)
        self.visitors(p[0], p[1], p[2], 9, 3, 2)
        self.stand2("coasthut", *self.to(p[0], p[1], p[2], 32, -2), p[2], 24, "", 2.6, 2)
        self.birds.append(["gull", round(p[0], 1), 24, round(p[1], 1), 26, 16])

    def mark_harbour(self, s):
        """bay: the marina is town.py's, the fishermen's corner ours; cliffs: the whole small harbour"""
        p = self.shore_at(s["x"], s["z"])
        if p is None:
            self.pond_harbour(s)
            return
        r = self.rng
        x, z, nx, nz, d, k = p
        tx, tz = -nz, nx
        lvl = self.sea["level"]
        P = lambda u, w: (x + tx * u + nx * w, z + tz * u + nz * w)  # noqa: E731    u along the shore, w out to sea
        yaw = lambda ax, az: math.atan2(-az, ax)  # noqa: E731                       a thing's +x along (ax, az)
        if self.biome == "cliffs":
            base = max(lvl, min(s["y"] - 2.3, lvl + 1.6))                                # their top is as high as the land behind the quay
            g = 1.0 if (self.sea["out"][0] * tx + self.sea["out"][1] * tz) >= 0 else -1.0
            pts = [P(-g * 34, w) for w in np.arange(-3, 38, 9.6)]                        # out from the shore, then along it
            a = [(q, yaw(nx, nz) + (math.pi if g > 0 else 0)) for q in pts]
            e = P(-g * 34, 35.4)
            v = (g * tx * .94 + nx * .34, g * tz * .94 + nz * .34)
            a += [((e[0] + v[0] * w, e[1] + v[1] * w), yaw(*v) + (0 if g > 0 else math.pi)) for w in np.arange(6, 46, 9.6)]
            for t, (q, w) in enumerate(a):
                self.put("quay_b" if t % 3 == 1 else "quay_a", q[0], q[1], w, "", 1.0, base, pad=-1)
                for m in range(int(r.integers(0, 3))):
                    f = self.to(q[0], q[1], w, r.uniform(-4, 4), r.uniform(-1.5, 1.5))
                    self.people.append([round(f[0], 2), round(f[1], 2), round(r.uniform(0, 6.28), 2), "talk", round(base + 2.32 - self.hi(*f), 2)])
                if r.random() < .55:
                    f = self.to(q[0], q[1], w, r.uniform(-2, 2), -1.3)
                    self.things.append([self.pick(["potstack", "nets", "fishboxes", "potstack"]), round(f[0], 2), round(f[1], 2), round(base + 2.31, 2), round(w, 3), 1.0, ""])
            f = (e[0] + v[0] * 53, e[1] + v[1] * 53)
            self.put("quay_c", f[0], f[1], 0, "", 1.0, base, pad=-1)
            for u in np.arange(-30, 40, 9.8):                                             # the quay along the shore
                q = P(g * u, 1.2)
                self.put("quay_d", q[0], q[1], yaw(tx, tz) + (0 if self._front(tx, tz, nx, nz) else math.pi), "", 1.0, base, pad=-1)
            basin = [(g * u, w) for u in np.arange(-24, 36, 8.5) for w in (9.5, 17, 25)]
        else:
            basin = [(u, w) for u in np.arange(-400, 401, 11.0) for w in (4.2, 9.5)]     # where the marina leaves the quay free
        r.shuffle(basin)
        n = 0
        for t, (u, w) in enumerate(basin):
            kind = ["trawler_a", "trawler_b", "coble", "trawler_b", "coble"][t % 5]
            q = P(u + r.uniform(-1, 1), w + r.uniform(-1, 1))
            n += self.afloat(kind, *q, yaw(tx, tz) + r.choice([0, math.pi]) + r.normal(0, .12), self.pick(HULLS), .5, .8)
            if n >= 15:
                break
        for t in range(9):                                   # gear on the quay's land side
            q = P(r.uniform(-34, 34), -r.uniform(6, 13))
            f = self.stand2(self.pick(["potstack", "nets", "fishboxes", "nets", "coble", "crates"]), *q, r.uniform(0, 6), 6, self.pick(HULLS), 1.6)
            if f and r.random() < .6:
                self.ring(f[0], f[1] + 2.4, .9, int(r.integers(1, 4)), "work" if r.random() < .5 else "talk")
        for t in range(3):
            self.stand2("fishboat", *P(r.uniform(-40, 40), -r.uniform(9, 18)), r.uniform(0, 6), 10, self.pick(HULLS), 1.8)
        for t in range(3 if self.biome == "cliffs" else 0):
            q = P(-14 + 13 * t, -14)
            self.stand2("stall", *q, math.atan2(nx, nz), 9, self.pick([RED, BLUE, "2d7a5a"]), 1.6)
        self.birds.append(["gull", round(x + nx * 12, 1), 12, round(z + nz * 12, 1), 24, 18])
        self.birds.append(["gull", round(x + nx * 30, 1), 20, round(z + nz * 30, 1), 38, 14])
        print("  harbour: %d boats" % n)

    @staticmethod
    def _front(tx, tz, nx, nz):
        """does a thing whose +x lies along t look out along n?"""
        y = math.atan2(-tz, tx)
        return math.sin(y) * nx + math.cos(y) * nz > 0

    def pond_harbour(self, s):
        for w in self.site.get("water", []):
            if w["kind"] == "lake":
                self.lakeside(s["x"], s["z"], 2, 5)
                break

    def sails(self, n, far=(120, 420), kinds=("yacht_a",), speed=2.6):
        """boats under sail out at sea, each on a long round"""
        if not len(self.shore):
            return
        r = self.rng
        for t in range(n):
            for q in range(30):
                x, z, nx, nz = self.shore[int(r.integers(0, len(self.shore)))]
                D = r.uniform(*far)
                cx, cz = x + nx * D, z + nz * D
                a, b = (r.uniform(50, 110), r.uniform(18, 36)) if far[1] > 200 else (r.uniform(28, 50), r.uniform(9, 15))
                A = np.linspace(0, 2 * math.pi, 15)[:-1]
                X, Z = cx - nz * a * np.cos(A) + nx * b * np.sin(A), cz + nx * a * np.cos(A) + nz * b * np.sin(A)
                m = self.on_map(X, Z, 4)
                if (self.under_sea(X, Z, .7) | ~m).all() and self.d(X, Z).min() > 14:
                    self.movers.append([self.pick(kinds), speed * r.uniform(.8, 1.2), [[round(float(u), 1), round(float(v), 1)] for u, v in zip(X, Z)], self.sea["level"], round(float(r.random()), 2), self.pick(SHADES)])
                    break

    def cliffs(self):
        r = self.rng
        self.meadows(5, [("sheep", 16), ("sheep", 13), ("sheep", 18), ("cow", 7)])
        self.dykes()
        for s in self.scan(9, 10, 70, 6, 120, slope=.22):
            self.stand2(self.pick(self.b["houses"]), s["x"], s["z"], s["yaw"], 6, self.pick(self.b["paints"]), 2.6, 2, .5)
        self.sails(4)
        self.sails(3, (60, 200), ("trawler_a", "trawler_b"), 2.2)

    def beach(self):
        """the sand between the road and the water: parasols, towels, bathers in the shallows, towers, kites, balls, boats drawn up"""
        r = self.rng
        S = self.shore
        if not len(S):
            return
        n = kites = towers = 0
        lvl = self.sea["level"]
        for k in range(0, len(S), 2):                        # every 8 m of the waterline
            x, z, nx, nz = S[k]
            face = math.atan2(nx, nz)
            q0 = self.near(x, z)
            if q0["d"][0] > 190 or q0["d"][0] < 6:
                continue
            i, side = int(q0["i"][0]), float(q0["side"][0])
            thick = .55 + .45 * math.sin(k * .05 + 1.3)       # crowded in places
            if (k // 2) % 26 == 9:
                p = self.stand2("lifeguard", x - nx * 13, z - nz * 13, face, 6, "", 1.8, .8)
                if p:
                    towers += 1
                    self.stand2("surfrack", p[0] + nz * 7, p[1] - nx * 7, face, 5, "", 1.4)
                    self.person(p[0] + nx * 5, p[1] + nz * 5, face, "marshal")
            if (k // 2) % 33 == 20:
                p = self.stand2("volley", x - nx * 22, z - nz * 22, face, 9, "", 1.6, 1.0)
                if p:
                    for t in range(8):
                        a = self.to(p[0], p[1], p[3], r.uniform(-3.4, 3.4), (3 if t % 2 else -3) + r.uniform(-1.6, 1.6))
                        self.people.append([round(a[0], 2), round(a[1], 2), round(p[3] + (math.pi if t % 2 else 0), 2), "bathe", 0.0])
                    self.take(p[0], p[1], p[3], 5, 9, 1)
            if (k // 2) % 29 == 14 and kites < 6:
                p = self.stand2("kite", x - nx * 9, z - nz * 9, r.uniform(0, 6.28), 5, self.pick(SHADES), 1.4, .6)
                if p:
                    kites += 1
                    self.people.append([round(p[0], 2), round(p[1] + .3, 2), round(p[3], 2), "bathe", 0.0])
            for w in np.arange(5.5, 62, 5.2):
                a, b = x - nx * w + nz * r.uniform(-3.4, 3.4), z - nz * w - nx * r.uniform(-3.4, 3.4)
                if r.random() > thick * (.85 if w < 30 else .45) or self.d(a, b)[0] < 6 or self.steep(a, b)[0] > .2 or self.hi(a, b) < lvl + .25 or self.cov(a, b, 0)[0] > .3:
                    continue
                kind = self.pick(["bathers_a", "bathers_b", "bathers_c", "bathers_a", "bathers_d", "bathers_b"])
                if self.stand2(kind, a, b, face + math.pi / 2 * 0 + r.normal(0, .5), 1.2, self.pick(SHADES), .9, .25):
                    n += 1
                    if r.random() < .55:
                        self.people.append([round(a + r.uniform(-1.8, 1.8), 2), round(b + r.uniform(-1.8, 1.8), 2), round(r.uniform(0, 6.28), 2), "bathe", 0.0])
            for t in range(int(r.integers(0, 4) * (thick > .4))):   # at the water's edge and in it
                w = r.uniform(-14, 3)
                a, b = x - nx * w + nz * r.uniform(-4, 4), z - nz * w - nx * r.uniform(-4, 4)
                h = self.hi(a, b)
                if lvl - 1.25 < h < lvl + 1.0 and self.d(a, b)[0] > 5:
                    self.people.append([round(a, 2), round(b, 2), round(r.uniform(0, 6.28), 2), "bathe", 0.0])
            if k % 34 == 6:
                for t in range(3):
                    self.stand2(["dinghy_a", "pedalo", "dinghy_a"][t], x - nx * 4 + nz * t * 4.5, z - nz * 4 - nx * t * 4.5, face + math.pi / 2 + r.normal(0, .2), 3, self.pick(SHADES), 1.2, .5)
            if k % 40 == 11:
                self.birds.append(["gull", round(x + nx * 8, 1), 13, round(z + nz * 8, 1), 26, 9])
        self.sails(5)
        self.sails(6, (45, 110), ("dinghy_b", "dinghy_b", "yacht_a"), 4.0)
        print("  beach: %d parasols and towels, %d kites, %d towers" % (n, kites, towers))

    def huts(self, s=None):
        """beach huts in a row beside the road, their fronts to it, a different colour each"""
        r = self.rng
        i0, side = (self.i_at(s["s"]), s["side"]) if s else (int(r.integers(0, self.road.count)), 1.0)
        n = 0
        for sd in (side, -side):
            for u in np.arange(-44, 45, 3.15):
                i = int(i0 + u / self.road.seg_len)
                if not (self.road.closed or 2 < i < self.road.count - 3):
                    continue
                for off in (7.5, 10.5, 14.0):
                    x, z, yaw = self.beside(i % self.road.count, sd, off)
                    k = "beachhut_" + "ab"[n % 3 == 2]
                    y = self.fit(k, x, z, yaw, .1, 3, 1.4)
                    if y is not None and not self.under_sea(x, z)[0]:
                        self.put(k, x, z, yaw, HUTS[n % 7], 1.0, y, pad=.1)
                        n += 1
                        if r.random() < .3:
                            self.ring(*self.to(x, z, yaw, r.uniform(-1, 1), 3.6), .8, int(r.integers(1, 4)), "bathe")
                        break
            if n > 9:
                break
        for t in range(2):
            x, z, yaw = self.beside(int(i0 + (50 - 100 * t) / self.road.seg_len) % self.road.count, side, 7)
            self.stand2("icevan", x, z, yaw, 10, ["e8909e", "8cc9d8"][t], 1.4)
        return n

    mark_huts = huts

    # ---- bay and city --------------------------------------------------------------------------------------------------------------------------
    def promenade(self, n, off=(5.5, 15.0)):
        """cafe terraces and market stalls along the road, walkers between them"""
        r, got = self.rng, 0
        for t in range(n * 25):
            i = int(r.integers(0, self.road.count))
            side = r.choice([-1.0, 1.0])
            x, z, yaw = self.beside(i, side, r.uniform(*off))
            if self.steep(x, z, 5)[0] > .16 or self.under_sea(x, z)[0]:
                continue
            if got % 3 < 2:
                if self.stand2("cafe", x, z, yaw, 2, self.pick([RED, "2d7a5a", YELLOW, "e9e1cf", "2f6fa0"]), 1.0, 1.0):
                    self.terrace(-1)
                    got += 1
            else:
                m = 0
                for u in np.arange(-9, 10, 3.6):
                    p = self.stand2("stall", *self.to(x, z, yaw, u, 0), yaw, 1.4, self.pick([RED, BLUE, GREEN, YELLOW, "e9e1cf"]), 1.1, .2)
                    if p:
                        m += 1
                        self.ring(*self.to(p[0], p[1], p[3], 0, 2.2), .8, int(r.integers(2, 5)))
                got += m > 1
            if got >= n:
                break
        for t in range(28):                                  # strolling: a way nobody sees, for life_folk's walkers
            i = int(r.integers(0, self.road.count))
            side, o = r.choice([-1.0, 1.0]), r.uniform(3.4, 6)
            m = int(16 / self.road.seg_len)
            if self.road.closed or i + m < self.road.count:
                self.path([self.beside(i, side, o)[:2], self.beside((i + m) % self.road.count, side, o)[:2]], 1.2, "walk")
        return got

    def front(self):
        """where the road runs along the water: one terrace after the other between it and the quay, stalls, people strolling"""
        r, n, road = self.rng, 0, self.road
        step = max(1, int(17 / road.seg_len))
        for i in range(0, road.count - step, step):
            for side in (-1.0, 1.0):
                far = self.beside(i, side, 52)
                x, z, yaw = self.beside(i, side, r.uniform(9.5, 13))
                if not self.under_sea(*far[:2])[0] or self.under_sea(x, z)[0]:
                    continue
                n += 1
                if n % 4 == 3:
                    for u in np.arange(-6, 7, 3.7):
                        p = self.stand2("stall", *self.to(x, z, yaw, u, 0), yaw, 1.4, self.pick([RED, BLUE, GREEN, YELLOW, "e9e1cf"]), 1.1, .2)
                        if p:
                            self.ring(*self.to(p[0], p[1], p[3], 0, 2.2), .8, int(r.integers(2, 5)))
                elif self.stand2("cafe", x, z, yaw, 2, self.pick([RED, "2d7a5a", YELLOW, "e9e1cf", "2f6fa0"]), 1.0, 1.0):
                    self.terrace(-1)
                if n % 5 == 2:
                    self.stand2("icevan" if n % 10 == 2 else "foodstand", *self.beside(i, side, 24), 5, self.pick([RED, "2f79b8", "3f9d78"]), 1.0, 1.0)
                if n % 3:
                    a, b = self.beside(i, side, 4.2), self.beside(i + step, side, 4.2)
                    self.path([a[:2], b[:2]], 1.2, "walk")
                else:
                    self.crowd(i, side, 9, 2, 3.0, .7, "stand")
        return n

    def stops(self, n):
        """bus stops with people waiting; steel barriers with people behind them at the corners"""
        r, got = self.rng, 0
        for t in range(n * 30):
            i = int(r.integers(0, self.road.count))
            if abs(self.bend[i]) > .006:
                continue
            side = r.choice([-1.0, 1.0])
            x, z, yaw = self.beside(i, side, r.uniform(4.2, 6.5))
            p = self.stand2("busstop", x, z, yaw, 2, "", 1.2, 1.0)
            if p:
                got += 1
                for k in range(3):
                    self.person(*self.to(p[0], p[1], p[3], -1.1 + 1.1 * k, -.4), p[3], "sit" if r.random() < .8 else "talk", max(0, p[2] - self.hi(p[0], p[1])))
                for k in range(5):
                    self.person(*self.to(p[0], p[1], p[3], r.uniform(-3.5, 4.5), r.uniform(.4, 1.4)), p[3] + r.normal(0, .7), "talk")
                if got == n:
                    break
        k = np.abs(self.bend)
        m = max(4, int(160 / self.road.seg_len))
        for i0 in range(0, self.road.count - m, m):
            j = i0 + int(np.argmax(k[i0:i0 + m]))
            side = float(-np.sign(self.bend[j]) or 1)
            w = int(14 / self.road.seg_len)
            pts = [self.beside((j + a) % self.road.count if self.road.closed else min(max(j + a, 0), self.road.count - 1), side, 2.6)[:2] for a in range(-w, w + 1, max(1, w // 5))]
            self.line("steelfence", pts)
            self.crowd(j, side, 24, 3, 3.5, .8)


# small scenes for the stretches where nothing else came to stand: [(kind, u along the road, w away from it, turn), ...], people, (their act)
SCENES = {
    "farmland": [([("bale_round2", 0, 0, 0), ("bale_round2", 5, -3, .6), ("bale_round2", -5, -2, 1.2)], 0, ""), ([("jeep", 0, 0, 1.4), ("picnic", 5, 2, .2)], 5, "talk"), ([("haywagon", 0, 0, 1.6), ("bale_round2", 7, -2, .3)], 1, "work"),
                 ([("trailer", 0, 0, 1.5), ("car_b", 6, 0, 1.5), ("gazebo", -5, 1, 0)], 5, "talk"), ([("tractor", 0, 0, 1.2), ("bales", 7, -3, 0)], 2, "work"), ([("dutchbarn", 0, -14, 0), ("woodpile2", 9, -4, 0)], 1, "work")],
    "vineyards": [([("casks", 0, 0, 0), ("haywagon", 6, -2, 1.4)], 2, "work"), ([("car_a", 0, 0, 1.4), ("picnic", 5, 1, 0), ("gazebo2", 5, 2, 0)], 4, "talk"), ([("mas_c", 0, -12, .1), ("pots", 5, -4, 0), ("bench", -4, -3, 0)], 2, "talk"), ([("shrine", 0, 0, 0)], 1, "stand"),
                  ([("woodcart", 0, 0, .4), ("crates", 3, 1, 0)], 2, "work"), ([("mas_a", 0, -11, -.1), ("laundry2", 9, -6, .3)], 1, "work"), ([("grapecart", 0, 0, 1.4), ("crates", 4, -1, .3)], 3, "work"), ([("mas_f", 0, -13, .2), ("casks", 8, -5, 0)], 2, "talk")],
    "speedway": [([("motorhome_a", 0, -4, 1.57), ("grill", 4, 1, 0)], 5, "talk"), ([("dometent2", 0, 0, .3), ("dometent", 5, -2, 1), ("car_a", -6, -2, 1.4)], 4, "talk"), ([("pickup", 0, 0, 1.5), ("gazebo", 5, 0, 0)], 6, "fan"),
                 ([("foodstand", 0, -3, 0), ("picnic", 5, 0, .2), ("picnic", -5, 0, -.1)], 8, "talk"), ([("motorhome_b", 0, -4, 1.57), ("camper", 9, -4, 1.5), ("grill", 5, 2, 0)], 5, "talk")],
    "quarry": [([("heap_a", 0, -8, 0), ("heap_c", 11, -4, 1)], 0, ""), ([("dumper", 0, -3, 1.4)], 2, "work"), ([("shovel", 0, -4, .8), ("heap_b", 11, -9, 0)], 1, "work"), ([("pickup", 0, 0, 1.5), ("barrels", 5, 0, 0), ("sitehut", -9, -3, 0)], 3, "talk"),
               ([("heap_c", 0, -3, 0), ("heap_c", 7, -5, 1), ("heap_a", 17, -10, 0)], 0, ""), ([("jeep", 0, 0, 1.4), ("crates", 4, 0, 0)], 3, "stand")],
    "cliffs": [([("car_a", 0, 0, 1.5), ("bench", 4, 1, 0)], 2, "stand"), ([("cairn", 0, 0, 0)], 1, "stand"), ([("camper", 0, 0, 1.5), ("picnic", 5, 1, 0)], 4, "talk"), ([("cottage_c", 0, -13, .1), ("potstack", 7, -5, 0), ("laundry", -9, -6, .3)], 2, "talk"),
               ([("coble", 0, -3, .4), ("nets", 5, -2, 0)], 1, "work"), ([("jeep", 0, 0, 1.5), ("gazebo", 5, 0, 0)], 4, "talk"), ([("cottage_a", 0, -14, -.1), ("woodpile", 8, -6, 0), ("bench", 0, -5, 0)], 1, "talk")],
    "beach": [([("camper", 0, 0, 1.5), ("surfrack", 6, 0, 0)], 4, "bathe"), ([("car_b", 0, 0, 1.5), ("picnic", 5, 1, 0), ("gazebo", 5, 1, 0)], 4, "talk"), ([("beachhut_a", 0, -4, 0), ("beachhut_b", 4, -4, 0), ("beachhut_a", 8, -4, 0)], 3, "bathe"),
              ([("van", 0, 0, 1.5), ("surfrack", -6, 1, .2), ("bathers_c", 6, 0, 0)], 3, "bathe"), ([("dinghy_a", 0, -3, .7), ("rowboat", 6, -3, .2)], 2, "work"), ([("camper", 0, -2, 1.5), ("van", 8, -2, 1.5), ("dometent2", 4, -8, 0)], 3, "talk")],
    "bay": [([("mas_b", 0, -13, .1), ("pots", 5, -5, 0), ("bench", -4, -5, 0)], 2, "talk"), ([("scooter", 0, 0, 1.2), ("bench", 3, 0, 0)], 2, "talk"), ([("mas_a", 0, -12, -.1), ("laundry2", 9, -7, .3)], 1, "work"), ([("car_c", 0, 0, 1.5), ("picnic", 5, 1, 0)], 4, "talk"),
            ([("mas_e", 0, -13, 0), ("scooter", 7, -4, .4)], 2, "talk")],
    "city": [([("van", 0, 0, 0), ("crates", 5, 0, 0)], 3, "talk"), ([("gazebo2", 0, 0, 0), ("steelfence", 5, 2, 0)], 6, "fan"), ([("foodstand", 0, -1, 0)], 6, "talk")],
}


def fill(p, step=62.0, reach=40.0):
    """nowhere is the roadside bare for long"""
    r, road = p.rng, p.road
    at = np.array([[t[1], t[2]] for t in p.things] + [[q[0], q[1]] for q in p.taken])
    m = max(3, int(step / road.seg_len))
    own, last, n = SCENES[p.biome], -1, 0
    paints = {"mas": HOTS, "cot": p.b["paints"], "bea": HUTS, "gaz": TEAM, "sur": [""], "din": HULLS, "cob": HULLS, "row": HULLS, "bat": SHADES, "tra": HUTS, "hea": [""], "sit": ["4f7f9e", "c9a13a", "e4e0d2"], "foo": [RED, BLUE, GREEN]}
    for i in range(int(m / 2), road.count - m // 2, m):
        side = r.choice([-1.0, 1.0])
        for s in (side, -side):
            x, z, yaw = p.beside(i, s, 12)
            if len(at) and np.hypot(at[:, 0] - x, at[:, 1] - z).min() < reach:
                continue
            k = int(r.integers(0, len(own)))
            k = (k + 1) % len(own) if k == last else k
            x, z, yaw = p.beside(i, s, r.uniform(5.5, 10))
            got = 0
            for kind, u, w, turn in own[k][0]:
                f = p.stand2(kind, *p.to(x, z, yaw, u, w), yaw + turn + r.normal(0, .08), 4, p.pick(paints.get(kind[:3], CARS)), 2.2, .5, .15)
                got += f is not None
                if f and kind[:3] in ("mas", "cot") and r.random() < .5:
                    p.drive(*p.to(f[0], f[1], f[3], 0, 6), 2.4)
            if got:
                last = k
                n += 1
                if own[k][1]:
                    p.ring(*p.to(x, z, yaw, 1.5, 3.2), 1.1, own[k][1], own[k][2])
                break
    return n


def paddock(p, s, k):
    """start and finish: the teams' tents, vans and cars, flags, a crowd at the barrier"""
    r = p.rng
    i, side = p.i_at(s["s"]), s["side"]
    x, z, yaw = s["x"], s["z"], s["yaw"]
    p.crowd(i, side, 46, 3, 2.3, .75)
    p.flags(i, side, 7.4, 44, 7.0, (5.5, 7.5), 1.7)
    if p.biome == "city":
        return
    n = 0
    for row, w in enumerate((4, -10, -24)):
        for u in (-24, -12, 0, 12, 24):
            c = p.pick(TEAM + SHADES)
            q = p.stand2(["gazebo2", "gazebo"][int(r.random() < .5)], *p.to(x, z, yaw, u, w), yaw + (0 if row else math.pi), 5, c, 1.7, 1.0)
            if q:
                n += 1
                p.stand2(p.pick(["van", "van", "camper", "jeep"]), *p.to(q[0], q[1], q[3], r.uniform(-1, 1), -5.0), q[3] + r.choice([0, math.pi]), 5, c, 1.6, .5)
                p.stand2("clubcar", *p.to(q[0], q[1], q[3], .4, 4.2), q[3] + 1.57, 3, c, 1.0, .3)
                p.ring(*p.to(q[0], q[1], q[3], 0, 1.4), .9, 3, "mech")
    for u in (-28, 28):
        p.stand2("foodstand" if p.biome not in ("beach", "bay") else "icevan", *p.to(x, z, yaw, u, 0), yaw, 10, p.pick(SHADES), 1.5)
    p.parking(*p.to(x, z, yaw, 0, -34), yaw, 3, 16)
    p.drive(x, z, 5, "lane")
    print("  %s: %d tents" % (s["kind"], n))


def build(tid):
    p = Walled(tid)
    r = p.rng
    print(tid)
    b = p.biome
    own = {"farmland": ("clubhouse", "windmill"), "vineyards": ("castle", "winery"), "speedway": ("infield",), "quarry": ("crusher", "digger", "lake"), "bay": ("harbour",), "cliffs": ("lighthouse", "harbour"), "beach": ("huts",), "city": ()}[b]
    for s in p.spots:
        if s["kind"].startswith("mark:") and s["kind"][5:] in own:
            getattr(p, "mark_" + s["kind"][5:])(s)
    for k, s in enumerate(p.by("village")):
        if b == "vineyards":
            p.street(s, k)
        elif b in ("cliffs", "farmland", "quarry", "beach"):
            p.village(s)
    # ---- each place its own country
    if b == "farmland":
        far = p.scan(60, 190, 400, 1, 300, slope=.14, seen=True) or p.scan(45, 130, 420, 1, 300, slope=.24)
        for s in far:
            p.hamlet(s, ["farmhouse_a", "farmhouse_b", "cottage_a", "cottage_b", "cottage_c"], 15)
        farms = p.by("farm") or p.scan(34, 48, 120, 3, 260, slope=.15) or p.scan(28, 42, 150, 2, 200, slope=.22)
        for k, s in enumerate(farms[:4]):
            p.bigfarm(s, k)
        p.meadows(7, [("cow", 13), ("horse", 5), ("cow", 11), ("sheep", 16)])
        p.bales(6)
        p.sideroad([("tractor", 6.0, "b3402e"), ("car_a", 13.0, "e4e0d2")])
        p.sideroad([("van", 12.0, "d8d6cc"), ("car_b", 13.0, "2d4f7c"), ("pickup", 12.0, "567049")], (60, 130))
    elif b == "vineyards":
        for s in (p.scan(40, 120, 380, 2, 500, slope=.2, seen=True)):
            p.hamlet(s, p.b["houses"], 13, "belfry", False)
        for k, s in enumerate((p.by("farm") + p.scan(16, 22, 90, 8, 260, slope=.18))[:8]):
            q = p.stand2(p.pick(["mas_c", "mas_f", "mas_a"]), s["x"], s["z"], s["yaw"], 8, p.pick(HOTS), 3.0, 2, .4)
            if q:
                p.stand2("casks" if k % 2 else "haywagon", *p.to(q[0], q[1], q[3], 9, 5), q[3], 6)
                p.stand2("laundry", *p.to(q[0], q[1], q[3], -9, 3), q[3] + .3, 5)
                p.drive(*p.to(q[0], q[1], q[3], 0, 7), 2.6)
                p.ring(*p.to(q[0], q[1], q[3], 2, 6.5), .8, 3)
        p.pickers(9)
        p.bales(3)
        p.meadows(3, [("horse", 5), ("sheep", 14), ("goat", 9)])
        p.sideroad([("tractor", 6.0, "2f5f9e"), ("car_c", 13.0, "c9c6bb")])
        p.sideroad([("van", 12.0, "7a2430"), ("car_a", 13.0, "9a2a22")], (50, 110))
    elif b == "quarry":
        p.quarry()
    elif b == "speedway":
        if not p.by("mark:infield"):
            for s in p.scan(50, 60, 160, 1, slope=.12):
                p.mark_infield(s)
        p.rail_side(p.by("start")[0]["side"] if p.by("start") else 1.0, 13.0)
        for s in p.scan(34, 45, 120, 2, 240, slope=.1):
            p.lorries(s, 9)
        for s in p.scan(38, 50, 160, 3, 200, slope=.1):
            p.parking(s["x"], s["z"], s["yaw"], 7, 18)
        p.sideroad([("motorhome_a", 11.0, "1f66b0"), ("car_b", 14.0, "9a2a22"), ("hauler", 11.0, "e08a12")], (70, 150), 380, 160)
    elif b == "cliffs":
        p.cliffs()
        p.sideroad([("car_a", 12.0, "e4e0d2"), ("tractor", 6.0, "3c6b45")], (30, 80), 240, 160)
    elif b == "beach":
        if not p.by("mark:huts"):
            q = p.scan(8, 8, 30, 1, slope=.12)
            p.huts(q[0] if q else None)
        p.beach()
        p.sideroad([("car_a", 12.0, "e4e0d2"), ("camper", 11.0, "3aa6c4"), ("car_b", 13.0, "9a2a22")], (30, 90), 280, 160)
    elif b == "bay":
        p.front()
        p.promenade(10)
        p.sails(5)
        p.sails(3, (60, 160), ("trawler_b", "coble"), 2.4)
    elif b == "city":
        p.stops(7)
    for k, s in enumerate(p.by("start", "finish")):
        paddock(p, s, k)
    for k, s in enumerate(p.by("lookout")):
        p.lookout(s, k)
    print("  %d small scenes where it was bare" % fill(p))
    p.edge()
    if b not in ("city",):
        p.moving()
    if b in ("beach", "bay", "city"):
        p.heli = p.heli or [round(float(p.road.px.mean()), 1), round(float(np.percentile(p.road.py, 80)) + 62, 1), round(float(p.road.pz.mean()), 1), 160.0]
    p.dry = set()
    return p.save()

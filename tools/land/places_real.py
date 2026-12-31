"""places_real.py (v8.4): what lies round the stands, camps and houses of the real circuits (town_real.py): animals in the meadows, bales,
haystacks and tractors in the fields, birds, the television helicopter, camp fires. No houses, no crowds: those are town_real.py's.

What stands already comes as a picture from town_real.py (.land/<id>.stands.png, 1 m a pixel). Nothing solid is set here: a car stays inside
the barriers (edges.json), and all of this lies well behind them.
"""
import math

import numpy as np
from PIL import Image

import lib
import places

#        herds: kind, how many in one; things in the fields: kind, how many, how far from the road; birds: kind, height, circle, flocks, birds in one
LAND = {
    "silverstone": dict(herds=[("sheep", 16, 4), ("cow", 9, 2), ("horse", 4, 1)], fields=[("bale_round", 34), ("bales", 5), ("haywagon", 2), ("trough", 4)], birds=[("crow", 24, 26, 3, 9), ("gull", 20, 30, 2, 8)], tractors=2),
    "spielberg": dict(herds=[("cow", 11, 5), ("horse", 5, 2), ("sheep", 11, 1)], fields=[("haystack", 22), ("bale_round2", 16), ("trough", 5), ("hives", 2), ("shrine", 2)], birds=[("crow", 26, 26, 3, 9), ("eagle", 60, 45, 1, 2)], tractors=2),
    "le-mans": dict(herds=[("cow", 9, 4), ("horse", 5, 3)], fields=[("bale_round", 30), ("bales", 6), ("haywagon", 2), ("trough", 5)], birds=[("crow", 24, 26, 4, 9)], tractors=3),
}


class RealPlaces(places.Places):
    def __init__(self, tid):
        places.Places.__init__(self, tid)
        im = np.asarray(Image.open(lib.work(tid, "stands.png"))) > 0
        # (6 m round everything is taken, too)
        k = 6
        c = np.cumsum(np.cumsum(np.pad(im, ((k + 1, k), (k + 1, k))).astype(np.int32), 0), 1)
        w = 2 * k + 1
        self.full = (c[w:, w:] - c[:-w, w:] - c[w:, :-w] + c[:-w, :-w]) > 0
        self.full = self.full[:im.shape[0], :im.shape[1]]

    def open_(self, x, z, r):
        """an open field of radius r there: no trees, houses, stands, water, steep ground; behind the barriers"""
        a = np.linspace(0, 2 * math.pi, 13)[:-1]
        X = np.r_[x, x + r * np.cos(a), x + .55 * r * np.cos(a + .2)]
        Z = np.r_[z, z + r * np.sin(a), z + .55 * r * np.sin(a + .2)]
        if not self.on_map(X, Z, 40).all() or self.d(X, Z).min() < 64:
            return False
        i, j = (X - self.g.x0).astype(int), (Z - self.g.z0).astype(int)
        i, j = np.clip(i, 0, self.full.shape[1] - 1), np.clip(j, 0, self.full.shape[0] - 1)
        return not self.full[j, i].any() and self.cov(X, Z, 0).max() < .35 and self.wet(X, Z).max() < .5 and self.steep(X, Z, 5).max() < .42

    def somewhere(self, r, near=70, far=330, tries=250):
        for _ in range(tries):
            i = int(self.rng.integers(0, self.road.count))
            x, z, yaw = self.beside(i, self.rng.choice([-1, 1]), self.rng.uniform(near + r, far))
            if self.open_(x, z, r) and self.free(x, z, 0, r, r, 2):
                return x, z, yaw
        return None

    def fill(self):
        q, r = LAND[self.tid], self.rng
        for kind, n, times in q["herds"]:
            for _ in range(times):
                p = self.somewhere(26)
                if p:
                    self.herd(kind, int(n * r.uniform(.7, 1.3)), p[0], p[1], 23, "graze", check=False)
                    self.take(p[0], p[1], 0, 26, 26, 1, clear=False)
        for kind, n in q["fields"]:
            many = kind.startswith("bale_round") or kind == "haystack"
            while n > 0:
                p = self.somewhere(30 if many else 6)
                if p is None:
                    break
                k = min(n, int(r.integers(6, 11))) if many else 1
                for j in range(k):                            # bales in the rows the machine left them in
                    e = self.to(p[0], p[1], p[2], (j % 4 - 1.5) * 13 + r.normal(0, 1.5), (j // 4 - .8) * 15 + r.normal(0, 1)) if many else p[:2]
                    if self.open_(e[0], e[1], 2):
                        self.put(kind, e[0], e[1], p[2] + r.normal(0, .3), "", r.uniform(.95, 1.05), self.hi(*e) - .04)
                self.take(p[0], p[1], 0, 26 if many else 6, 26 if many else 6, 1, clear=False)
                n -= k
        for kind, up, R, flocks, n in q["birds"]:
            for _ in range(flocks):
                x, z, _y = self.beside(int(r.integers(0, self.road.count)), r.choice([-1, 1]), r.uniform(30, 110))
                self.birds.append([kind, round(x, 1), round(up * r.uniform(.8, 1.3), 1), round(z, 1), round(R * r.uniform(.8, 1.3), 1), n])
        for _ in range(q["tractors"]):
            p = self.somewhere(30, 80, 260)
            if p:
                a = np.linspace(0, 2 * math.pi, 13)[:-1]
                self.movers.append(["tractor", 3.0, [[round(v, 1) for v in self.to(p[0], p[1], p[2], 24 * math.cos(t), 13 * math.sin(t))] for t in a], None])
                self.take(p[0], p[1], 0, 30, 30, 1, clear=False)
        # the helicopter with the cameras: over the start and the first bends
        s = next(s for s in self.spots if s["kind"] == "start")
        i = self.i_at(float(s.get("s", 0)) + 240)
        self.heli = [round(float(self.road.px[i]), 1), round(float(self.road.py[i]) + 74, 1), round(float(self.road.pz[i]), 1), 210.0]
        self.fire = [[x, z] for x, z in lib.read(lib.site(self.tid, "town.json")).get("fires", [])]


def build(tid):
    p = RealPlaces(tid)
    p.fill()
    return p.save()

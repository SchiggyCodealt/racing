"""places.py (v8.2): people's traces and life round a road -> places.json, and what of it is solid. By rules only: from the spots of
terrain.py, the ground, its cover and the road.

places.json (heights are looked up again in the game, except the buildings'):
  things   [kind, x, z, y, yaw, scale, paint "rrggbb"]     models of assets/real/models/wild/ that stay where they are
  lines    [kind, [[x, z], ...]]                           fences and walls, made of pieces
  soft     {kind: [[x, z, yaw, scale, paint], ...]}        things that give way to a car
  paths    [kind, width, [[x, z], ...]]                    worn ways
  people   [x, z, yaw, act, height above the ground]       act: fan talk work mech marshal photo sit
  animals  [kind, x, z, yaw, size, act, range (m)]         act: graze stand walk rest;  "file": [kind, x, z, radius, n]
  birds    [kind, x, height above the ground, z, radius, n]
  movers   [kind, speed (m/s), [[x, z], ...], height]      a closed course (tractor, boats, sledge)
  cables, trains, wires, poles, fire, heli                 see village.gd and life.gd
  clear    [x, z, radius]                                  no plants here
(v8.3) of the walled tracks (places_walled.py) also: people's acts "roof" (on a camper) and "bathe" (in the shallows); paths of the kind "walk"
  (nothing is drawn, people stroll there); movers with [.., where on the course (0 .. 1), paint]; and
  dust     [x, y, z, how high it rises, size]              over a crusher, where machines dig
"""
import math

import numpy as np

import lib
from places_kit import Land

RED, BLUE, GREEN, WHITE, YELLOW = "b3261e", "2f5f9e", "3c6b45", "ece8dc", "e0a526"
CARS = ["9a2a22", "2d4f7c", "c9c6bb", "3a3d40", "567049", "b98a3c", "7c8b95", "e4e0d2", "5b2b2f", "2f6a70"]
TEAM = ["c42a1c", "1f56a8", "e08a12", "20242a", "2c8a55", "d8d6cc"]

# houses: the village's; farm: main house, barn, small ones; loose: scattered instead of along a lane; garden: fence round a yard; pasture: the field's fence;
# herds: (animal, how many) on the pastures; wild: animals beside the road without a fence; birds; scenes: what else stands out there (weights);
# cars: what is parked; cold, wet: how people dress and what they stand under
B = {
    # (v8.4) the real circuits: only what places_real.py asks for
    "parkland": dict(houses=[], farm=[], birds=[], cars=["car_a", "van"], paints=["8c8a80"]),
    "styria": dict(houses=[], farm=[], birds=[], cars=["car_a", "van"], paints=["8c8a80"]),
    "sarthe": dict(houses=[], farm=[], birds=[], cars=["car_a", "van"], paints=["8c8a80"]),
    "alpine": dict(houses=["chalet_a", "chalet_b", "chalet_c", "chalet_d"], farm=["chalet_c", "alpbarn_a", "alpbarn_b"], loose=1, garden="fence_picket", pasture="fence_rail", paints=["4a7a50", "9a2f24", "3f6a80", "7a5a3a"],
                   herds=[("cow", 9), ("goat", 7), ("cow", 7)], wild=[("deer", 3)], birds=[("crow", 9), ("eagle", 2)], cars=["car_a", "car_c", "jeep", "van", "camper"],
                   scenes=dict(alpbarn_b=3, shrine=2, haystack=3, woodpile2=2, trough=2, hives=1, bench=2, logs=1, signpost=1), lamp="lantern", yard=["woodpile", "bench", "stumps", "laundry", "trough"]),
    "desert": dict(houses=["adobe_a", "tin_a", "adobe_b", "tin_c", "adobe_c", "tin_b"], farm=["adobe_b", "tin_b", "tin_c"], loose=1, garden="fence_wire", pasture="fence_wire", paints=["3f8f8c", "c0673a", "d9c08a", "7d9db0"],
                   herds=[("goat", 9), ("cow", 6)], wild=[("goat", 4)], birds=[("vulture", 5), ("vulture", 3)], cars=["pickup", "jeep", "pickup", "van"],
                   scenes=dict(windpump=3, tank_tower=2, wreckage=3, barrels=2, signpost=1, crates=1), lamp="lantern", yard=["tank", "barrels", "laundry2", "crates", "pots"]),
    "pass": dict(houses=["stone_a", "stone_c", "stone_b", "stone_d", "stone_c", "alpbarn_b"], farm=["stone_b", "alpbarn_a", "alpbarn_b"], loose=2, church="chapel", garden="wall_dry", pasture="fence_wire2", paints=["3a5a78", "7a2a24", "4f6a48", "5a4636"],
                 herds=[("sheep", 14), ("cow", 7), ("goat", 7)], wild=[("ibex", 4), ("ibex", 3)], birds=[("crow", 8), ("eagle", 2)], cars=["car_a", "jeep", "car_c", "camper"],
                 scenes=dict(cairn=4, alpbarn_b=2, shrine=2, woodpile=1, trough=1, signpost=2), lamp="lantern", yard=["woodpile2", "bench", "trough", "laundry", "stumps"]),
    "canyon": dict(houses=["tin_a", "cabin_b", "adobe_b"], farm=["cabin_b", "ranchbarn", "tin_c"], loose=1, garden="fence_board", pasture="fence_board", paints=["8a3324", "c7b48a", "5b7a86", "6b4a35"],
                   herds=[("cow", 9), ("horse", 6)], wild=[("horse", 4)], birds=[("vulture", 5), ("vulture", 4)], cars=["pickup", "jeep", "pickup", "haywagon"],
                   scenes=dict(windpump=3, tank_tower=2, wreckage=2, barrels=1, bales=1, crates=1, signpost=1), lamp="lantern_oil", yard=["tank", "woodpile", "barrels", "trough", "stumps"]),
    "autumn": dict(houses=["timber_a", "timber_b", "timber_c", "timber_d"], farm=["timber_b", "timberbarn", "alpbarn_b"], church="chapel", garden="fence_picket", pasture="fence_worm", paints=["6b3a2a", "4d6b55", "8f8a78", "3f5a70"],
                   herds=[("cow", 7), ("horse", 5), ("sheep", 10)], wild=[("deer", 3), ("deer", 2)], birds=[("crow", 12), ("geese", 11)], cars=["car_a", "car_b", "pickup", "jeep", "van"],
                   scenes=dict(logs=3, bale_round=3, woodpile2=2, hives=2, scarecrow=2, bench=1, stumps=1), lamp="lantern", yard=["woodpile2", "stumps", "laundry", "bench", "crates"]),
    "arctic": dict(houses=["nordic_a", "nordic_b", "nordic_c", "nordic_d"], farm=["nordic_b", "nordic_d", "nordic_d"], loose=1, garden="fence_rail2", pasture="fence_rail2", paints=["8f241c", "8f241c", "a5341f", "b98a2c", "7d1f1a"],
                   herds=[("reindeer", 12), ("reindeer", 9)], wild=[("reindeer", 5), ("reindeer", 3)], birds=[], cars=["snowmobile", "snowmobile", "jeep", "car_c"],
                   scenes=dict(woodpile2=3, sledge=2, cabin_d=2, logs=2, signpost=1), lamp="lantern", yard=["woodpile", "sledge", "snowmobile", "stumps", "woodpile2"], cold=1),
    "highland": dict(houses=["cottage_a", "cottage_b", "cottage_c", "stone_c", "cottage_a", "cottage_d"], farm=["cottage_c", "cottage_d", "cottage_b"], church="chapel", garden="wall_dry", pasture="wall_dry", paints=["2f4a63", "7a2822", "3f5f4a", "8c8a80"],
                     herds=[("sheep", 18), ("sheep", 13), ("cow", 7)], wild=[("sheep", 5), ("deer", 4)], birds=[("crow", 7), ("eagle", 1)], cars=["car_a", "jeep", "car_c", "camper"],
                     scenes=dict(cairn=2, woodpile=2, bale_round2=3, trough=2, signpost=1), lamp="lantern", yard=["woodpile", "bench", "laundry", "barrels", "crates"], cold=1),
    "pinewood": dict(houses=["cabin_a", "cabin_b", "cabin_c", "cabin_b"], farm=["cabin_b", "timberbarn", "cabin_c"], loose=1, garden="fence_rail", pasture="fence_worm", paints=["4d6b4a", "7a3a26", "3d5a6e", "8a6a42"],
                     herds=[("horse", 5), ("cow", 6)], wild=[("deer", 4), ("deer", 3)], birds=[("crow", 7), ("geese", 9), ("eagle", 1)], cars=["pickup", "jeep", "camper", "car_c"],
                     scenes=dict(logs=5, woodpile2=2, dometent2=3, picnic=2, signpost=1, cabin_d=1), lamp="lantern", yard=["woodpile2", "stumps", "rowboat", "picnic", "logs"]),
    "dunes": dict(houses=["mud_a", "mud_b", "mud_c", "mud_d"], farm=["mud_c", "mud_d", "mud_d"], loose=2, garden="wall_mud", pasture="fence_cane", paints=["2f7f86", "9c4a26", "3f6f9a", "7a5a3a"],
                  herds=[("goat", 8), ("camel", 6)], wild=[("camel", 4), ("camel", 3)], birds=[("vulture", 4)], cars=["jeep", "pickup", "jeep"],
                  scenes=dict(bedouin=3, wreckage=2, barrels=2, crates=1), lamp="lantern_oil", yard=["pots", "laundry2", "crates", "well", "woodcart"]),
    "frozen": dict(houses=["fish_a", "fish_b", "nordic_d", "fish_c", "nordic_b"], farm=["nordic_b", "nordic_d"], loose=1, garden="fence_rail2", pasture="fence_rail2", paints=["9a2a20", "b9852a", "2f5a78", "3f6a55", "c9c4b4"],
                   herds=[("reindeer", 8)], wild=[("dog", 5), ("reindeer", 4)], birds=[("gull", 12)], cars=["snowmobile", "pickup", "snowmobile", "car_c"],
                   scenes=dict(woodpile2=2, fishboat=3, logs=2, sledge=2, signpost=1), lamp="lantern", yard=["fishrack", "woodpile", "rowboat", "barrels", "crates"], cold=1),
    "jungle": dict(houses=["stilt_a", "stilt_b", "stilt_c", "stilt_a"], farm=["stilt_b", "stilt_d", "stilt_d"], loose=1, garden="fence_cane", pasture="fence_cane", paints=["7a5a3a", "8a6a42", "5f6f4a", "6f4a34"],
                   herds=[("buffalo", 6), ("buffalo", 5)], wild=[("buffalo", 3), ("goat", 4)], birds=[("egret", 9), ("egret", 7)], cars=["scooter", "pickup", "scooter", "jeep"],
                   scenes=dict(stilt_d=4, stall2=3, prayer=2, pots=1, crates=1, woodcart=2), lamp="lantern_paper", yard=["pots", "laundry2", "scooter", "crates", "stall2"], wet=1),
    # ---- (v8.3) the walled tracks: placed by places_walled.py
    "farmland": dict(houses=["farmhouse_a", "farmhouse_b", "cottage_b", "cottage_a", "cottage_c"], farm=["farmhouse_a", "barnbig", "silos"], church="church", garden="fence_picket", pasture="fence_rail", paints=["2f4a63", "7a2822", "3f5f4a", "8c8a80"],
                     herds=[("cow", 12), ("horse", 5), ("sheep", 15)], wild=[("deer", 3)], birds=[("crow", 11), ("crow", 9)], cars=["car_a", "car_b", "car_c", "van", "jeep"],
                     scenes=dict(bale_round2=4, haywagon=2, trough=2, hives=1, scarecrow=1, bench=1), lamp="lantern", yard=["laundry", "bench", "crates", "woodpile2", "trough"]),
    "vineyards": dict(houses=["mas_a", "mas_b", "mas_c", "mas_d", "mas_e", "mas_a", "mas_d", "mas_f"], farm=["mas_c", "mas_f", "mas_a"], church="belfry", garden="wall_dry", pasture="fence_rail", paints=["e8d9b8", "efe3cc", "e6c79a", "d9b98a"],
                      herds=[("sheep", 14), ("horse", 5), ("goat", 9)], wild=[("deer", 3)], birds=[("crow", 10), ("eagle", 2)], cars=["car_a", "car_b", "car_c", "van", "scooter"],
                      scenes=dict(casks=3, haywagon=2, hives=2, shrine=1, woodcart=1), lamp="lantern", yard=["pots", "laundry2", "bench", "crates", "barrels"]),
    "speedway": dict(houses=["tin_a", "tin_b", "cabin_b"], farm=["ranchbarn", "silos", "tin_c"], loose=1, garden="fence_board", pasture="fence_board", paints=["8a3324", "c7b48a", "5b7a86", "6b4a35"],
                     herds=[("cow", 9)], wild=[("deer", 3)], birds=[("crow", 9), ("geese", 11)], cars=["car_a", "car_b", "pickup", "jeep", "van", "car_c"], scenes=dict(logs=1, bench=1), lamp="lantern", yard=["barrels", "crates"]),
    "quarry": dict(houses=["sitehut"], farm=["sitehut", "tank", "sitehut"], loose=1, garden="fence_wire2", pasture="fence_wire2", paints=["4f7f9e", "c9a13a", "e4e0d2"], herds=[("goat", 7)], wild=[("goat", 5)], birds=[("crow", 8), ("eagle", 2)],
                   cars=["pickup", "jeep", "van", "car_c"], scenes=dict(heap_c=3, tank=1, barrels=1), lamp="lantern", yard=["barrels", "crates", "tank"]),
    "bay": dict(houses=["mas_a", "mas_b", "mas_e"], farm=["mas_c", "mas_f", "mas_a"], garden="wall_dry", pasture="fence_rail", paints=["e8d9b8", "efe3cc", "e6c79a", "e3b98e"], herds=[("goat", 7)], wild=[], birds=[("gull", 14), ("gull", 11)],
                cars=["car_a", "car_b", "car_c", "van", "scooter"], scenes=dict(bench=1), lamp="lantern", yard=["pots", "laundry2", "bench"]),
    "city": dict(houses=["mas_e"], farm=["mas_c", "mas_f"], garden="steelfence", pasture="steelfence", paints=["c9c6bb"], herds=[("dog", 2)], wild=[], birds=[], cars=["car_a", "car_b", "car_c", "van"], scenes=dict(bench=1), lamp="lantern", yard=["bench"]),
    "cliffs": dict(houses=["cottage_a", "cottage_c", "cottage_b", "cottage_a", "cottage_d", "fish_b"], farm=["cottage_c", "cottage_d", "cottage_b"], church="church", garden="wall_dry", pasture="wall_dry", paints=["2f5a78", "9a2a20", "3f6a55", "c9c4b4"],
                   herds=[("sheep", 16), ("sheep", 13), ("cow", 7)], wild=[("sheep", 5), ("goat", 4)], birds=[("gull", 14), ("gull", 12), ("gull", 10)], cars=["car_a", "jeep", "car_c", "camper", "van"],
                   scenes=dict(bench=2, cairn=1, trough=1, coble=1), lamp="lantern", yard=["potstack", "laundry", "bench", "nets", "woodpile", "rowboat"]),
    "beach": dict(houses=["mas_a", "mas_d", "mas_b", "mas_e", "mas_f"], farm=["mas_c", "mas_a"], garden="fence_picket", pasture="fence_rail", paints=["7fa9b8", "e9dcc0", "d98f78", "9db98f", "e6c56e", "f0ebe0"], herds=[("dog", 2)], wild=[], birds=[("gull", 14), ("gull", 11), ("gull", 9)],
                  cars=["car_a", "car_b", "camper", "van", "car_c", "scooter"], scenes=dict(bench=1), lamp="lantern", yard=["surfrack", "bench"]),
}


class Places(Land):
    def __init__(self, tid):
        super().__init__(tid)
        self.b = B[self.site["biome"]]
        self.biome = self.site["biome"]
        self.dry = set(self.b["houses"] + self.b["farm"])

    def pick(self, a):
        return a[int(self.rng.integers(0, len(a)))]

    def car(self, x, z, yaw, reach=6.0, kinds=None):
        k = self.pick(kinds or self.b["cars"])
        return self.stand(k, x, z, yaw + math.pi / 2 + self.rng.normal(0, 0.12), reach, self.pick(CARS), drop=1.3, pad=0.7)

    # ---- the landmarks ----------------------------------------------------------------------------------------------------
    def marks(self):
        for s in self.spots:
            if s["kind"].startswith("mark:"):
                name = s["kind"][5:]
                getattr(self, "mark_" + name)(s)

    def mark(self, s, kind=None, reach=None, drop=5.0, turn=0.0, y=None, clear=None, u=0.0, w=0.0):
        kind = kind or s["kind"][5:]
        x, z = self.to(s["x"], s["z"], s["yaw"], u, w)
        p = None
        for d in (drop, drop + 3, drop + 7):
            p = p or self.search(kind, x, z, s["yaw"] + turn, reach or s["r"] * 0.9, drop=d, tries=90, clear=clear)
        if p is None:
            print("  !! no place for", kind)
            return None
        ys = self.h(*self.corners(p[0], p[1], p[2], *self.rect(kind)[2:]))
        return self.put(kind, p[0], p[1], p[2], "", 1.0, float(np.median(ys)) + 0.05 if y is None else y, pad=1.5)

    def drive(self, x, z, wide=3.4, kind="track", s=None):
        """a way from the road to a place"""
        q = self.near(x, z)
        i = int(q["i"][0])
        r = self.road
        side = float(q["side"][0])
        a = r.point(i, side * (r.hw[i] + 0.3))
        b = r.point(i, side * (r.hw[i] + 7))
        self.path([a, b, ((b[0] + x) / 2 + self.rng.uniform(-3, 3), (b[1] + z) / 2 + self.rng.uniform(-3, 3)), (x, z)], wide, kind)

    def visitors(self, x, z, yaw, w, n=2, cars=2):
        """a few people and cars before a place whose front is w m ahead"""
        for k in range(n):
            a, b = self.to(x, z, yaw, self.rng.uniform(-9, 9), w + 2.5 + self.rng.uniform(0, 5))
            self.ring(a, b, 0.75, int(self.rng.integers(2, 5)))
        for k in range(cars):
            a, b = self.to(x, z, yaw, (-1) ** k * (7 + 3.2 * k), w + 5)
            self.car(a, b, yaw, 8)

    def mark_chapel(self, s):
        p = self.mark(s)
        if p:
            f = self.to(p[0], p[1], p[3], 0, 9.5)
            self.drive(*f, 1.6, "foot")
            self.visitors(p[0], p[1], p[3], 9, 2, 1)
            self.add("bench", *self.to(p[0], p[1], p[3], 5, 10.2), p[3] + math.pi)

    def mark_cablecar(self, s):
        """the station's back (its ropes) looks to where a hillside takes them up best, over the road if need be"""
        best = None
        for t in np.linspace(0, 2 * math.pi, 72, endpoint=False):
            dx, dz = -math.sin(t), -math.cos(t)
            for L in range(280, 700, 30):
                x, z = s["x"] + dx * L, s["z"] + dz * L
                if not self.on_map(x, z, 60) or self.steep(x, z, 10)[0] > 0.75 or self.d(x, z)[0] < 40:
                    continue
                up = self.hi(x, z) - s["y"]
                u = np.linspace(30, L - 20, 24)
                rise = self.h(s["x"] + dx * u, s["z"] + dz * u) - (s["y"] + 9 + (up + 6) * u / L)
                over = self.d(s["x"] + dx * u, s["z"] + dz * u)
                c = -min(up, 170) - 0.3 * min(L, 500) / 10 + 3 * max(rise.max() + 6, 0) - 22 * (over.min() < 0)
                if best is None or c < best[0]:
                    best = (c, t, L, x, z, up)
        _, t, L, tx, tz, up = best
        s = dict(s, yaw=t)
        p = self.mark(s, "cablecar", 20)
        if not p:
            return
        x, z, y, yaw = p
        ty = self.hi(tx, tz)
        self.put("cablecar", tx, tz, yaw + math.pi, "", 1.0, ty + 0.3)
        a, b = self.to(x, z, yaw, 0, -8.6), self.to(tx, tz, yaw + math.pi, 0, -8.6)
        A, C = np.array([a[0], y + 9.45, a[1]]), np.array([b[0], ty + 0.3 + 9.45, b[1]])
        # towers where the straight rope would come too near to the ground or the road
        n = 60
        u = np.linspace(0, 1, n + 1)
        P = A + (C - A) * u[:, None]
        g = self.h(P[:, 0], P[:, 2])
        d = self.d(P[:, 0], P[:, 2])
        need = g + 13.5
        need[:4] = need[-4:] = -99
        stops, at = [(0.0, A[1])], []
        ok = [k for k in range(5, n - 4) if d[k] > lib.CLEAR + 4]
        pts = [0]
        while pts[-1] < n:                   # the farthest next tower whose rope stays clear of everything between
            i0 = pts[-1]
            y0 = A[1] if i0 == 0 else g[i0] + 16.5
            nxt = None
            for k in [n] + sorted(ok, reverse=True):
                if k <= i0 + 5 and k != n:
                    break
                y1 = C[1] if k == n else g[k] + 16.5
                m = np.arange(i0 + 1, k)
                f = (m - i0) / max(k - i0, 1)
                sag = 4 * f * (1 - f) * (k - i0) / n * 14
                if (y0 + (y1 - y0) * f - sag >= need[m] - (9 if k == n or i0 == 0 else 0)).all():
                    nxt = k
                    break
            if nxt is None:
                later = [k for k in ok if k > i0 + 5]
                nxt = later[min(5, len(later) - 1)] if later else n
            pts.append(nxt)
        line = [A.tolist()]
        for k in pts[1:-1]:
            self.put("cable_pylon", P[k, 0], P[k, 2], yaw, "", 1.0, float(g[k]) - 0.2)
            line.append([P[k, 0], g[k] - 0.2 + 16.5, P[k, 2]])
        line.append(C.tolist())
        self.cables.append(dict(line=[[round(float(v), 2) for v in q] for q in line], yaw=round(yaw, 3), gap=4.0, sag=0.02, cabins=4, speed=6.0))
        f = self.to(x, z, yaw, 0, 12)
        self.drive(*f, 4.0)
        self.visitors(x, z, yaw, 9, 3, 3)

    def mark_fuel(self, s):
        p = self.mark(s)
        if p:
            for u in (-9, 9):
                self.drive(*self.to(p[0], p[1], p[3], u, 6), 4.5, "lane")
            self.visitors(p[0], p[1], p[3], 5, 2, 3)
            self.add("barrels", *self.to(p[0], p[1], p[3], -8.4, -6), p[3])
            self.stand("tank_tower", *self.to(p[0], p[1], p[3], 16, -9), p[3], 10)
            self.dog(*self.to(p[0], p[1], p[3], 4, 6))

    def mark_dish(self, s):
        p = self.mark(s)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 12), 3.6)
            self.visitors(p[0], p[1], p[3], 9, 1, 2)
            q = [self.to(p[0], p[1], p[3], a, b) for a, b in ((-20, 14), (-20, -16), (24, -16), (24, 14))]
            self.line("fence_wire2", [self.to(p[0], p[1], p[3], 4, 14)] + q[3:] + q[2:3] + q[1:2] + q[:1] + [self.to(p[0], p[1], p[3], -4, 14)])

    def mark_hospice(self, s):
        p = self.mark(s)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 11), 5, "lane")
            for u in (-6, -3, 0, 3):
                self.add("picnic", *self.to(p[0], p[1], p[3], u, 9.5 + self.rng.uniform(-.3, .3)), p[3], drop=1)
                self.ring(*self.to(p[0], p[1], p[3], u + 1.4, 10.8), 0.8, 3)
            self.visitors(p[0], p[1], p[3], 13, 2, 4)
            for u in (-9, 9):
                self.poles.append([*[round(v, 1) for v in self.to(p[0], p[1], p[3], u, 9)], 7.0, 1.6])
            self.dog(*self.to(p[0], p[1], p[3], 6, 10))

    def mark_dam(self, s):
        """no valley to dam up here: a railway viaduct where the land allows it, and a hut by the lake"""
        self.viaduct(s)
        p = self.stand("chalet_d", s["x"], s["z"], s["yaw"], 24, self.pick(self.b["paints"]), 3.5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 8), 3)
            self.yard("chalet_d", *p)
            self.visitors(p[0], p[1], p[3], 7, 1, 2)
        self.lakeside(s["x"], s["z"], 1, 2)

    def viaduct(self, s):
        """arches of 14 m over a hollow, both ends in the hillside, a train on it now and then"""
        rng = self.rng
        n = 26000
        i = rng.integers(0, self.road.count, n)
        side = rng.choice([-1.0, 1.0], n)
        off = rng.uniform(26, 210, n)
        x, z = self.road.point(i, side * (self.road.hw[i] + off))
        th = rng.uniform(0, math.pi, n)
        k = rng.integers(6, 15, n)
        L = k * 14.0
        c, sn = np.cos(th), -np.sin(th)
        ok = self.on_map(x, z, 160)
        def at(t):
            return self.g.height(np.where(ok, x + c * t, self.g.x0 + 9), np.where(ok, z + sn * t, self.g.z0 + 9))
        e0, e1 = np.minimum(at(-L / 2 - 9), at(-L / 2 - 14)), np.minimum(at(L / 2 + 9), at(L / 2 + 14))
        deck = np.minimum(e0, e1) - 3.2
        f = np.linspace(-0.47, 0.47, 13)
        D = np.stack([deck - at(L * a) for a in f])
        near = np.stack([self.g.height(np.where(ok, x + c * L * a, self.g.x0 + 9), np.where(ok, z + sn * L * a, self.g.z0 + 9), self.far()) for a in np.linspace(-0.66, 0.66, 9)])
        cost = -1.2 * D.mean(0) - 0.05 * L + 3 * np.maximum(D.max(0) - 25, 0) + 6 * np.maximum(2.0 - D.min(0), 0) + 0.10 * off + 0.35 * np.abs(e0 - e1)
        cost[~ok | (near.min(0) < 16) | (D.max(0) > 30) | (D.mean(0) < 7)] = np.inf
        for t in range(40):
            j = int(np.argmin(cost))
            if not np.isfinite(cost[j]):
                print("  !! no hollow for a viaduct")
                return
            if self.free(x[j], z[j], th[j], L[j] / 2 + 16, 5, 2):
                break
            cost[j] = np.inf
        y = float(deck[j])
        yaw = float(th[j])
        X, Z, LL = float(x[j]), float(z[j]), float(L[j])
        for a in range(int(k[j])):
            q = self.to(X, Z, yaw, -LL / 2 + 7 + 14 * a, 0)
            self.put("viaduct_arch", q[0], q[1], yaw, "", 1.0, y - 20.0, take=False)
        q = self.to(X, Z, yaw, LL / 2, 0)
        self.put("viaduct_end", q[0], q[1], yaw, "", 1.0, y - 20.0, take=False)
        q = self.to(X, Z, yaw, -LL / 2, 0)
        self.put("viaduct_end", q[0], q[1], yaw + math.pi, "", 1.0, y - 20.0, take=False)
        self.take(X, Z, yaw, LL / 2 + 16, 6, 2)
        a, b = self.to(X, Z, yaw, -LL / 2 - 15, 0), self.to(X, Z, yaw, LL / 2 + 15, 0)
        self.trains.append(dict(a=[round(a[0], 2), round(y, 2), round(a[1], 2)], b=[round(b[0], 2), round(y, 2), round(b[1], 2)], cars=5, speed=13.0, wait=14.0))
        print("  viaduct: %d arches, %.0f m from the road, up to %.0f m high" % (k[j], off[j], D[:, j].max()))

    def far(self):
        """metres to the road on the ground's grid"""
        if not hasattr(self, "_far"):
            gx, gz = self.g.mesh()
            self._far = self.road.near(gx, gz)["d"].astype(np.float32)
        return self._far

    def mark_mine(self, s):
        p = self.mark(s, drop=5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 6, 9), 4.5)
            self.visitors(p[0], p[1], p[3], 9, 1, 1)
            self.stand("wreckage" if "wreckage" in self.kinds else "barrels", *self.to(p[0], p[1], p[3], 18, 6), p[3], 10)
            self.stand("truck", *self.to(p[0], p[1], p[3], -18, 12), p[3] + 1.4, 14, "8a4a22")
            for u in range(3):
                a, b = self.to(p[0], p[1], p[3], -6 + 5 * u, 11)
                self.ring(a, b, 0.8, 2, "work")

    def mark_arch(self, s):
        p = self.mark(s, drop=7)
        if p:
            self.visitors(p[0], p[1], p[3], 10, 3, 2)
            self.path([self.to(p[0], p[1], p[3], 0, 14), self.to(p[0], p[1], p[3], -1, -10)], 1.4, "foot")
            self.add("signpost", *self.to(p[0], p[1], p[3], 6, 13), p[3])

    def mark_sawmill(self, s):
        p = self.mark(s, drop=5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 14), 5, "lane")
            t = self.stand("truck", *self.to(p[0], p[1], p[3], -4, 19), p[3], 12, "2d5a3c")
            self.stand("logs", *self.to(p[0], p[1], p[3], 22, 8), p[3], 14)
            self.stand("logs", *self.to(p[0], p[1], p[3], -24, 9), p[3], 14)
            for u in (-8, 2, 10):
                self.ring(*self.to(p[0], p[1], p[3], u, 7.0), 0.8, 2, "work")
            self.dog(*self.to(p[0], p[1], p[3], 7, 13))

    def mark_mill(self, s):
        """the wheel (its +x side) stands in the stream when one is near"""
        q = self.stream(s["x"], s["z"], 60)
        if q:
            x, z, half, nx, nz = q
            yaw = math.atan2(nz, -nx)                       # +x looks at the water
            for off in (half + 5.6, half + 8, half + 11, half + 15):
                a, b = x + nx * off, z + nz * off
                y = self.fit("mill", a, b, yaw, 1.0, None, 5.0)
                if y is not None:
                    self.put("mill", a, b, yaw, "", 1.0, y)
                    p = (a, b, y, yaw)
                    break
            else:
                q = None
        if not q:
            p = self.mark(s, "mill")
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 6), 3)
            self.yard("mill", *p)
            self.visitors(p[0], p[1], p[3], 5, 2, 1)

    def stream(self, x, z, reach):
        """the bank of the nearest running water: the point of its middle, its half width, the way to (x, z)"""
        best = None
        for w in self.site.get("water", []):
            if w["kind"] != "lake":
                L = np.array(w["line"])
                d = np.hypot(L[:, 0] - x, L[:, 1] - z)
                j = int(d.argmin())
                if d[j] < reach and (best is None or d[j] < best[0]):
                    best = (d[j], L[j, 0], L[j, 1], L[j, 3], (x - L[j, 0]) / d[j], (z - L[j, 1]) / d[j], L[j, 2])
        return best[1:6] if best else None

    def mark_lodge(self, s):
        p = self.mark(s, drop=4)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 13), 5, "lane")
            n = 0
            for u, w in ((-17, 4), (17, 4), (-21, 12), (21, 12), (-24, -3), (24, -3)):
                q = self.stand("igloo", *self.to(p[0], p[1], p[3], u, w), p[3] + self.rng.uniform(-.3, .3), 6)
                n += q is not None
            f = self.to(p[0], p[1], p[3], 6, 19)
            if self.add("campfire", *f, p[3]):
                self.fire.append([round(f[0], 2), round(f[1], 2)])
                self.ring(*f, 2.6, 7, "talk")
            self.visitors(p[0], p[1], p[3], 13, 2, 2)
            self.stand("snowmobile", *self.to(p[0], p[1], p[3], -8, 16), p[3], 8, RED)
            self.stand("snowmobile", *self.to(p[0], p[1], p[3], -10.4, 16), p[3], 8, BLUE)
            for u in (-9, 9):
                self.add("lantern", *self.to(p[0], p[1], p[3], u, 15), 0)
            self.herd("dog", 7, *self.to(p[0], p[1], p[3], 13, 18), 3, "rest")

    def mark_mast(self, s):
        p = self.mark(s, drop=6)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 3, 5), 2.6)

    def mark_observatory(self, s):
        p = self.mark(s, drop=6)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 4, 11), 4, "lane")
            self.visitors(p[0], p[1], p[3], 10, 2, 3)

    def mark_castle(self, s):
        p = self.mark(s, drop=7)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], -3, 21), 2, "foot")
            self.visitors(p[0], p[1], p[3], 20, 3, 2)
            self.herd("sheep", 7, *self.to(p[0], p[1], p[3], 12, 24), 7, "graze")
            self.birds.append(["crow", round(p[0], 1), 24, round(p[1], 1), 18, 9])

    def mark_firetower(self, s):
        p = self.mark(s, drop=5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 6), 1.8, "foot")
            self.visitors(p[0], p[1], p[3], 5, 2, 1)
            self.stand("cabin_c", *self.to(p[0], p[1], p[3], 14, -4), p[3], 12, GREEN)

    def mark_logging(self, s):
        p = self.mark(s, drop=5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 12), 5, "lane")
            self.stand("truck", *self.to(p[0], p[1], p[3], -3, 16), p[3], 12, "8a2f1e")
            for u in (-6, 4, 9):
                self.ring(*self.to(p[0], p[1], p[3], u, 8), 0.8, 2, "work")

    def mark_oasis(self, s):
        """tents beside the pond, a market, camels that drink"""
        pond = s.get("pond", 15)
        p = None
        for a in (1, -1):
            x, z = self.to(s["x"], s["z"], s["yaw"], a * (pond + 24), 4)
            p = p or self.search("oasis", x, z, s["yaw"] - a * 0.5, 16, drop=2.6)
        if p:
            self.put("oasis", p[0], p[1], p[2], "", 1.0, p[3])
            self.visitors(p[0], p[1], p[2], 8, 2, 0)
            self.drive(*self.to(p[0], p[1], p[2], 0, 10), 3)
            f = self.to(p[0], p[1], p[2], 5.5, 8.5)
            self.fire.append([round(f[0], 2), round(f[1], 2)])
        for k in range(5):
            a = s["yaw"] + 0.9 - 0.55 * k
            x, z = s["x"] + math.sin(a) * (pond + 6.5), s["z"] + math.cos(a) * (pond + 6.5)
            self.stand(self.pick(["stall", "stall2"]), x, z, a, 5, self.pick([RED, "2f7f86", YELLOW]), 1.4)
            self.ring(*self.to(x, z, a, 0, 2.6), 0.8, 3)
        for k in range(8):
            a = s["yaw"] + math.pi + self.rng.uniform(-1.1, 1.1)
            x, z = s["x"] + math.sin(a) * (pond + 2.5), s["z"] + math.cos(a) * (pond + 2.5)
            if self.free(x, z, 0, 1.2, 1.2, 0.3):
                self.animals.append(["camel", round(x, 1), round(z, 1), round(a + math.pi, 2), round(self.rng.uniform(.92, 1.08), 2), "graze", 0.0])
        self.car(*self.to(s["x"], s["z"], s["yaw"], -pond - 14, pond), s["yaw"], 14)
        self.car(*self.to(s["x"], s["z"], s["yaw"], -pond - 20, pond), s["yaw"], 14)

    def mark_fort(self, s):
        p = self.mark(s, drop=5)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 23), 5, "lane")
            self.visitors(p[0], p[1], p[3], 22, 3, 2)
            for u in (-13, -9, 9, 13):
                self.stand(self.pick(["stall", "stall2"]), *self.to(p[0], p[1], p[3], u, 25), p[3], 5, self.pick([RED, "2f7f86", YELLOW]), 1.4)
            self.herd("camel", 5, *self.to(p[0], p[1], p[3], 20, 27), 5, "rest")

    def mark_icecamp(self, s):
        p = self.mark(s, drop=2)
        if p:
            self.visitors(p[0], p[1], p[3], 9, 2, 0)
            self.fire.append([round(p[0], 2), round(p[1], 2)])
            for k in range(9):
                a, r = self.rng.uniform(0, 6.28), self.rng.uniform(17, 34)
                x, z = p[0] + r * math.cos(a), p[1] + r * math.sin(a)
                if self.add("icehole", x, z, a, clear=12):
                    self.person(*self.to(x, z, a, 0, 0.72), a + math.pi, "sit")
            for k in range(4):
                self.car(*self.to(p[0], p[1], p[3], -20 + 4 * k, 12), p[3], 10, ["snowmobile", "pickup", "snowmobile"])
            self.herd("dog", 6, *self.to(p[0], p[1], p[3], 14, 14), 3, "rest")

    def mark_lighthouse(self, s):
        p = self.mark(s, drop=4)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 3, 6), 2.4)
            self.visitors(p[0], p[1], p[3], 5, 1, 1)
            self.birds.append(["gull", round(p[0], 1), 17, round(p[1], 1), 16, 10])

    def mark_temple(self, s):
        p = self.mark(s, drop=6)
        if p:
            self.drive(*self.to(p[0], p[1], p[3], 0, 26), 3, "foot")
            self.visitors(p[0], p[1], p[3], 25, 3, 1)
            for u in (-7, 7):
                self.add("prayer", *self.to(p[0], p[1], p[3], u * 2.2, 27), p[3])
                for w in (26, 30):
                    self.add("lantern_paper", *self.to(p[0], p[1], p[3], u * 0.4, w), p[3])
            self.birds.append(["egret", round(p[0], 1), 22, round(p[1], 1), 24, 7])

    def mark_bridge(self, s):
        """over the river where it is near, else over a hollow beside the road"""
        q = self.stream(s["x"], s["z"], 160)
        if q:
            x, z, half, nx, nz = q
            yaw = math.atan2(-nz, nx)
            a, b = self.to(x, z, yaw, 20, 0), self.to(x, z, yaw, -20, 0)
            y = min(self.hi(*a), self.hi(*b))
            for t in (a, b):
                if self.d(*t)[0] < 14:
                    q = None
            if q:
                self.put("bridge", x, z, yaw, "", 1.0, y + 0.05)
                self.drive(*(a if self.d(*a)[0] < self.d(*b)[0] else b), 1.8, "foot")
                self.ring(*self.to(a[0], a[1], yaw, 4, 2), 0.8, 4)
                self.path([b, self.to(*b, yaw, -14, 5)], 1.4, "foot")
        if not q:
            self.mark(s, "bridge", drop=6)
        self.stand("stilt_d", s["x"], s["z"], s["yaw"], 20, "", 3.5)
        self.stand("stall2", *self.to(s["x"], s["z"], s["yaw"], 8, 14), s["yaw"], 10, RED)

    # ---- villages and farms --------------------------------------------------------------------------------------------------
    def yard(self, kind, x, z, y, yaw, much=0.75):
        """what stands about a house: wood along its wall, washing, a car, a garden"""
        u, w, hu, hw = self.rect(kind)
        r = self.rng
        for t in self.b["yard"]:
            if r.random() > much:
                continue
            s = r.choice([-1, 1])
            paint = self.pick(CARS)
            if t.startswith("woodpile"):
                a = self.to(x, z, yaw, u + s * (hu + 0.7), w + r.uniform(-1, 1))
                self.add(t, *a, yaw + s * math.pi / 2, paint, drop=1.0)
            elif t in ("bench", "pots", "crates", "barrels"):
                a = self.to(x, z, yaw, u + s * r.uniform(1.8, max(hu - 1, 2)), w + hw + 0.9)
                self.add(t, *a, yaw, paint, drop=0.8)
            else:
                a = self.to(x, z, yaw, u + s * (hu + r.uniform(3, 6)), w + r.uniform(-hw, hw))
                self.add(t, *a, yaw + r.uniform(-.3, .3), paint, drop=1.0)
        if r.random() < 0.6:
            self.car(*self.to(x, z, yaw, u + r.choice([-1, 1]) * (hu + 3), w + hw * 0.5), yaw, 5)
        if r.random() < 0.5:
            self.ring(*self.to(x, z, yaw, u + r.uniform(-3, 3), w + hw + 3), 0.75, int(r.integers(1, 4)), "talk")

    def house(self, x, z, yaw, kinds=None, reach=9.0, much=0.6, turn=0.25, drop=2.4):
        k = self.pick(kinds or self.b["houses"])
        p = self.stand(k, x, z, yaw, reach, self.pick(self.b["paints"]), drop, turn=turn, pad=3.0)
        if p:
            self.yard(k, *p, much)
            return k, p
        return None

    def village(self, s):
        r = self.rng
        x, z, yaw, R = s["x"], s["z"], s["yaw"], s["r"]
        made = []
        lane = [self.to(x, z, yaw, u, 6 * math.sin(u / 34.0)) for u in np.linspace(-R * 1.15, R * 1.15, 17)]
        lane = [q for q in lane if self.d(*q)[0] > 9 and self.wet(*q)[0] < 0.7]
        if len(lane) > 2:
            self.take_line(lane, 2.4)
            self.path(lane, 5.0, "lane")
        self.square(x, z, yaw)
        if self.b.get("church"):                             # its tower is what one sees of the village from afar
            self.stand(self.b["church"], *self.to(x, z, yaw, -16, -15), yaw + r.uniform(-.2, .2), 14, "", 3.2, pad=3.0)
        if self.b.get("loose"):
            n = 0
            turn = math.pi / 2 if self.b["loose"] == 2 else math.pi          # 2: gables and long sides by turns
            for t in range(90):
                q = R * 1.15 * math.sqrt((t + 0.5) / 90)
                a = t * 2.39996 + 0.5
                p = self.house(x + q * math.cos(a), z + q * math.sin(a), yaw + r.normal(0, 0.35 if turn > 2 else 0.18) + (r.choice([-1, 1]) * turn if r.random() < (0.2 if turn > 2 else 0.45) else 0), reach=2.0, much=0.55)
                if p:
                    made.append(p)
                    n += 1
                    f = self.to(p[1][0], p[1][1], p[1][3], 0, self.kinds[p[0]]["size"][3] + 0.5)
                    if lane:
                        e = min(lane, key=lambda v: math.hypot(v[0] - f[0], v[1] - f[1]))
                        self.path([f, e], 1.5, "foot")
                if n >= 15:
                    break
        else:
            for row, off in ((1, 0), (-1, 0), (1, 30), (-1, 30)):
                u = -R * 1.05
                while u < R * 1.05:
                    k = self.pick(self.b["houses"])
                    a = self.kinds[k]["size"]
                    wide = a[1] - a[0]
                    c = u + wide / 2 - (a[0] + a[1]) / 2 * row
                    deep = a[3]
                    got = None
                    for back in (4.2, 6.0, 9.0):
                        px, pz = self.to(x, z, yaw, c, 6 * math.sin(c / 34.0) - row * (back + deep + off))
                        q = yaw + (0 if row > 0 else math.pi) + r.normal(0, 0.06)
                        y = self.fit(k, px, pz, q, 0.8, None, 2.6)
                        if y is not None:
                            self.put(k, px, pz, q, self.pick(self.b["paints"]), 1.0, y, pad=0.8)
                            got = (k, (px, pz, y, q))
                            break
                    if got:
                        made.append(got)
                        u += wide + r.uniform(1.2, 6.5) + (6 if off else 0)
                    else:
                        u += 4.0
            for k, p in made:
                self.yard(k, *p, 0.45)
        for k, p in made:                                    # gardens with a fence, some
            if r.random() < 0.45:
                self.garden(k, *p)
        # lamps along the lane, wires overhead, carts and cars
        for j, q in enumerate(lane[1:-1]):
            if j % 2 == 0:
                self.add(self.b["lamp"], *self.to(*q, yaw, 0, 3.1 * (1 if j % 4 else -1)), yaw, drop=0.8, pad=0.15)
        if len(lane) > 6 and self.biome not in ("dunes",):
            self.power([self.to(*q, yaw, 0, -4.2) for q in lane[::4]], direct=True)
        if self.biome == "jungle":
            self.terraces(s)
        i = self.i_at(s["s"])
        a = self.beside(i, s["side"], 0.3)
        e = min(lane, key=lambda v: math.hypot(v[0] - a[0], v[1] - a[1])) if lane else (x, z)
        self.path([a[:2], self.beside(i, s["side"], 8)[:2], e], 4.6, "lane")
        # people by the road's side of the village, and in it
        f = self.beside(i, s["side"], 13.5)
        self.stand_of(f[0], f[1], f[2], 16, 2, 0.8, fans=True)
        for t in range(7):
            q = self.pick(lane) if lane else (x, z)
            self.ring(q[0] + r.uniform(-3, 3), q[1] + r.uniform(-3, 3), 0.75, int(r.integers(1, 5)), "talk")
        self.dog(x + 5, z + 4)
        self.dog(x - 15, z - 4)
        print("  village: %d houses" % len(made))

    def garden(self, k, x, z, y, yaw):
        a = self.kinds[k]["size"]
        q = [self.to(x, z, yaw, u, w) for u, w in ((1.2, a[3] + 5), (a[1] + 1.5, a[3] + 5), (a[1] + 1.5, a[3] - 1), (a[0] - 1.5, a[3] - 1), (a[0] - 1.5, a[3] + 5), (-1.2, a[3] + 5))]
        g = self.b["garden"]
        s = {"wall_dry": (0.35, 1.1), "wall_mud": (0.3, 1.8)}.get(g)
        self.line(g, q[:3], solid=s)
        self.line(g, q[3:], solid=s)

    def square(self, x, z, yaw):
        """the middle of a village: a well, stalls, benches"""
        w = self.stand("well", *self.to(x, z, yaw, 3, 9), yaw, 8, drop=1.4)
        for u in (-9, -5, 9):
            if self.rng.random() < 0.75:
                p = self.stand("stall2" if self.biome in ("jungle", "dunes") and self.rng.random() < .6 else "stall", *self.to(x, z, yaw, u, 9), yaw + math.pi, 6, self.pick([RED, BLUE, GREEN, YELLOW]), 1.3)
                if p:
                    self.ring(*self.to(p[0], p[1], p[3], 0, 2.4), 0.8, 3)
        self.add("bench", *self.to(x, z, yaw, 0, 8.5), yaw + math.pi, drop=0.9)

    def farm(self, s, n=0):
        r = self.rng
        x, z, yaw = s["x"], s["z"], s["yaw"]
        k = self.b["farm"]
        h = self.stand(k[0], *self.to(x, z, yaw, -9, -6), yaw, 14, self.pick(self.b["paints"]), 3.0, pad=2.5)
        b = self.stand(k[1], *self.to(x, z, yaw, 13, -2), yaw - math.pi / 2 + r.normal(0, .08), 16, self.pick(["7d2a20", "6b5a48", "8a3324"]), 3.0, pad=2.5)
        c = self.stand(k[2], *self.to(x, z, yaw, 4, -20), yaw + r.normal(0, .1), 14, "", 3.0, pad=2.0) if len(k) > 2 else None
        if h:
            self.yard(k[0], *h, 0.8)
            self.drive(*self.to(h[0], h[1], h[3], 4, 9), 3.2)
            self.path([self.to(h[0], h[1], h[3], 4, 9), (x, z), self.to(x, z, yaw, 8, 0)], 7, "lane")
        for t, u, w, turn in ((["tractor", "tractor", "woodcart"][n % 3] if self.biome not in ("arctic", "frozen", "dunes") else "snowmobile", 3, 3, 0.4), ("haywagon" if self.biome in ("alpine", "autumn", "canyon", "highland", "pinewood", "pass") else "woodcart", 7, 8, 2.7),
                              ("bales" if self.biome not in ("arctic", "frozen", "dunes", "jungle", "desert") else "crates", 17, 9, 1.2), ("trough", -2, 9, 0.2), ("well", -15, 6, 0)):
            self.stand(t, *self.to(x, z, yaw, u, w), yaw + turn, 9, self.pick([RED, GREEN, BLUE]), 1.6, pad=0.8)
        self.ring(*self.to(x, z, yaw, 0, 5), 0.8, 3, "work")
        self.dog(*self.to(x, z, yaw, -4, 6))
        self.herd("hen", 9, *self.to(x, z, yaw, 2, -4), 5, "graze")
        kind, m = self.b["herds"][n % len(self.b["herds"])]
        i = self.i_at(s["s"])
        for di in (28, -28, 46, -46):
            if self.pasture(i + di, s["side"], kind, m):
                break

    def pasture(self, i, side, kind, n, long=None, deep=None, off=None):
        """a fenced field beside the road with animals in it"""
        r = self.rng
        long = long or r.uniform(42, 74)
        deep = deep or r.uniform(26, 44)
        off = off or r.uniform(13.5, 20)
        c = self.road.count
        a0 = i - int(long / 2 / self.road.seg_len)
        a1 = i + int(long / 2 / self.road.seg_len)
        if not self.road.closed and (a0 < 3 or a1 > c - 4):
            return False
        ks = [int(k) % c for k in np.linspace(a0, a1, 6)]
        if self.snowy(ks):
            return False
        near = [self.beside(k, side, off + r.uniform(-1, 1))[:2] for k in ks]
        back = [self.beside(k, side, off + deep + r.uniform(-4, 4))[:2] for k in ks]
        P = np.array(near + back)
        X = np.concatenate([P[:, 0], (P[:6, 0] + P[6:, 0]) / 2])
        Z = np.concatenate([P[:, 1], (P[:6, 1] + P[6:, 1]) / 2])
        cx, cz = X.mean(), Z.mean()
        yaw = math.atan2(-(near[-1][1] - near[0][1]), near[-1][0] - near[0][0])
        L = math.hypot(near[-1][0] - near[0][0], near[-1][1] - near[0][1])
        if not self.on_map(X, Z).all() or self.d(X, Z).min() < off - 3 or self.wet(X, Z).max() > 0.6 or self.steep(X, Z, 6).max() > 0.42 or L < long * 0.55:
            return False
        if self.cov(X, Z, 0).mean() > 0.55 or not self.free(cx, cz, yaw, L / 2, deep / 2, 2):
            return False
        f = self.b["pasture"]
        self.line(f, near + back[::-1], True, {"wall_dry": (0.35, 1.1)}.get(f), 11 if f == "wall_dry" else 9)
        self.take(cx, cz, yaw, L / 2 + 1, deep / 2 + 1, 1, clear=False)
        for a in np.linspace(-.8, .8, 5):
            q = self.to(cx, cz, yaw, a * L / 2, 0)
            self.clear.append([round(q[0], 1), round(q[1], 1), round(deep * 0.55, 1)])
        self.herd(kind, n, cx, cz, min(L, deep) * 0.42, "graze", inside=(yaw, L / 2 - 3, deep / 2 - 5), check=False)
        q = self.to(cx, cz, yaw, r.uniform(-.3, .3) * L, r.uniform(-.2, .2) * deep)
        self.put("trough", q[0], q[1], r.uniform(0, 3)) if self.d(*q)[0] > 13 else None
        return True

    def snowy(self, ks):
        """does the road lie under snow there, in a country that is green below? No grass, no bales, no cows"""
        return self.biome in ("alpine", "pass", "highland") and bool((self.road.surface[ks] == "snow").any())

    def herd(self, kind, n, x, z, R, act="graze", inside=None, check=True):
        r = self.rng
        face = r.uniform(0, 6.28)
        for k in range(n):
            for t in range(6):
                if inside:
                    a, b = self.to(x, z, inside[0], r.uniform(-1, 1) * inside[1], r.uniform(-1, 1) * inside[2])
                else:
                    q, v = R * math.sqrt(r.random()), r.uniform(0, 6.28)
                    a, b = x + q * math.cos(v), z + q * math.sin(v)
                if self.d(a, b)[0] < 11 or self.wet(a, b)[0] > 0.75 or self.steep(a, b)[0] > 0.8:
                    continue
                if check and not self.free(a, b, 0, .8, .8, .3):
                    continue
                if any(math.hypot(a - o[1], b - o[2]) < (0.5 if kind in ("hen", "dog") else 1.9) for o in self.animals[-n:]):
                    continue
                if kind not in ("hen", "dog") or r.random() < .5:
                    face += r.normal(0, .3)
                yaw = face + r.normal(0, .7) + (math.pi if r.random() < .25 else 0)
                do = act if act != "graze" else ("graze" if r.random() < .72 else ("stand" if r.random() < .7 else "rest"))
                self.animals.append([kind, round(a, 1), round(b, 1), round(yaw % 6.283, 2), round(r.uniform(.9, 1.08), 2), do, round(float(r.uniform(.5, 2.4)), 1) if do == "graze" else 0.0])
                break

    def dog(self, x, z):
        self.herd("dog", 1, x, z, 4, "stand" if self.rng.random() < .5 else "rest")

    def terraces(self, s):
        """people in the rice"""
        for k in range(8):
            a, r = self.rng.uniform(0, 6.28), self.rng.uniform(s["r"], s["r"] + 45)
            x, z = s["x"] + r * math.cos(a), s["z"] + r * math.sin(a)
            if self.on_map(x, z) and self.d(x, z)[0] > 14 and self.steep(x, z)[0] < .5 and self.free(x, z, 0, .5, .5):
                self.person(x, z, self.rng.uniform(0, 6.28), "work")

    def lakeside(self, x, z, jetties=1, boats=3):
        """jetties and boats at the nearest shore"""
        for w in self.site.get("water", []):
            if w["kind"] != "lake":
                continue
            P = np.array(w["poly"])
            c = P.mean(0)
            order = np.argsort(np.hypot(P[:, 0] - x, P[:, 1] - z))
            if np.hypot(*(P[order[0]] - (x, z))) > 190:
                continue
            done = []
            for j in order[:40]:
                if len(done) >= jetties + boats:
                    break
                p = P[j]
                if any(math.hypot(*(p - q)) < 9 for q in done) or self.d(*p)[0] < 14:
                    continue
                v = p - c
                v = v / max(np.hypot(*v), 1e-6)
                if len(done) < jetties:
                    a = p + v * 1.0
                    if self.wet(*(p - v * 9))[0] > .7:
                        self.things.append(["jetty", round(float(a[0]), 2), round(float(a[1]), 2), round(w["level"] + 0.05, 2), round(math.atan2(v[0], v[1]), 3), 1.0, ""])
                        done.append(p)
                        self.person(*(a - v * 6), math.atan2(-v[0], -v[1]), "stand", 0.6)
                        q = a - v * 7 + np.array([-v[1], v[0]]) * 1.9
                        self.things.append(["rowboat", round(float(q[0]), 2), round(float(q[1]), 2), round(w["level"] - 0.12, 2), round(math.atan2(v[0], v[1]) + 1.5, 3), 1.0, self.pick(CARS)])
                else:
                    a = p + v * 3.2
                    if self.add("rowboat", float(a[0]), float(a[1]), float(self.rng.uniform(0, 6.28)), self.pick(CARS), drop=1.6):
                        done.append(p)
            if self.biome != "frozen":
                q = c + (P - c) * 0.55
                step = max(1, len(q) // 14)
                L = np.hypot(*(np.roll(q, -1, 0) - q).T).sum()
                if L > 160:
                    self.movers.append(["rowboat", 1.6, [[round(float(a), 1), round(float(b), 1)] for a, b in q[::step]], round(w["level"] - 0.1, 2)])
            return

    # ---- the event ------------------------------------------------------------------------------------------------------------
    def stand_of(self, x, z, yaw, wide, rows, share, fans=False):
        """spectators behind a tape"""
        a, b = self.to(x, z, yaw, -wide / 2 - 1, 1.25), self.to(x, z, yaw, wide / 2 + 1, 1.25)
        m = self.to(x, z, yaw, 0, 1.5)
        self.line("snownet" if self.b.get("cold") and self.rng.random() < .4 else "tape", [a, m, b], clear=9.5)
        n = self.fans(x, z, yaw, wide, rows, share)
        self.clear.append([round(x, 1), round(z, 1), round(wide * 0.6, 1)])
        return n

    def lookout(self, s, k):
        r = self.rng
        x, z, yaw = s["x"], s["z"], s["yaw"]
        f = self.to(x, z, yaw, 0, s["r"] - 2.2)
        self.stand_of(f[0], f[1], yaw, 17, 4, 0.85)
        g = self.to(x, z, yaw, 11.5, s["r"] - 1.0)
        if self.add("board_marshal", *self.to(x, z, yaw, 13.5, s["r"] - 2.5), yaw, clear=11):
            self.person(*g, yaw, "marshal")
        self.person(*self.to(x, z, yaw, -11.0, s["r"] - 0.8), yaw + .2, "photo")
        for t in range(3):                                   # what they came with
            self.car(*self.to(x, z, yaw, -9 + 8 * t + r.uniform(-1, 1), -5 - r.uniform(0, 5)), yaw + math.pi / 2 * r.choice([0, 1, 2]), 9)
        kind = ["gazebo", "dometent", "campfire", "dometent2", "picnic"][k % 5]
        for t, kk in enumerate((kind, ["dometent2", "picnic", "gazebo", "campfire", "dometent"][k % 5])):
            p = self.to(x, z, yaw, (-1) ** t * 8.5, 0.5)
            q = self.search(kk, *p, yaw + r.uniform(-.3, .3), 8, drop=1.2, pad=0.6)
            if q and self.add(kk, q[0], q[1], q[2], self.pick(TEAM), drop=1.5):
                if kk == "campfire":
                    self.fire.append([round(q[0], 2), round(q[1], 2)])
                    self.ring(q[0], q[1], 2.4, 5)
                else:
                    self.ring(*self.to(q[0], q[1], q[2], 0, 3.4), .8, 3)
        for u in (-9, -3, 4, 9.5):
            q = self.to(x, z, yaw, u, s["r"] - 8 + r.uniform(-1, 1))
            if self.d(*q)[0] > 12:
                self.poles.append([round(q[0], 1), round(q[1], 1), round(float(r.uniform(4.2, 6.5)), 1), 1.5])
        self.drive(x, z, 2.8)

    def event(self, s, k):
        """start and finish: the teams' tents and vans, a crowd by the road, flags, a board"""
        r = self.rng
        x, z, yaw, R = s["x"], s["z"], s["yaw"], s["r"]
        f = self.to(x, z, yaw, 0, R - 2.0)
        self.stand_of(f[0], f[1], yaw, 44, 4, 0.82)
        n = 0
        for row, w in enumerate((8, -9, -23)):
            for u in (-22, -11, 0, 11, 22):
                if (row + k) % 2 and abs(u) > 20:
                    continue
                c = self.pick(TEAM)
                p = self.stand(["gazebo2", "gazebo"][int(r.random() < .5)], *self.to(x, z, yaw, u, w), yaw + (0 if row else math.pi), 5, c, 1.7, pad=1.2)
                if p:
                    n += 1
                    v = self.stand(self.pick(["van", "van", "jeep", "camper"]), *self.to(p[0], p[1], p[3], r.uniform(-2, 2), -5.2), p[3] + r.choice([0, math.pi]), 5, c, 1.5, pad=.6)
                    self.ring(*self.to(p[0], p[1], p[3], 0, 1.2), .9, 3, "mech")
                    if r.random() < .6:
                        self.ring(*self.to(p[0], p[1], p[3], 1, 4), .8, 3)
        for u in range(-24, 25, 6):
            q = self.to(x, z, yaw, u, R - 7.6)
            self.poles.append([round(q[0], 1), round(q[1], 1), 6.5, 1.7])
        for u, b in ((-16, "board_rally"), (16, "board_service")):
            self.add(b, *self.to(x, z, yaw, u, R - 0.2), yaw, clear=9)
        self.person(*self.to(x, z, yaw, -24, R - 1.5), yaw, "marshal")
        self.person(*self.to(x, z, yaw, 24, R - 1.5), yaw, "marshal")
        self.person(*self.to(x, z, yaw, 20, R - 1.2), yaw + .3, "photo")
        self.person(*self.to(x, z, yaw, -19, R - 1.2), yaw - .3, "photo")
        self.drive(*self.to(x, z, yaw, 0, 0), 5, "lane")
        self.path([self.to(x, z, yaw, -24, 0), self.to(x, z, yaw, 0, 1), self.to(x, z, yaw, 24, 0)], 6, "lane")
        print("  %s: %d tents" % (s["kind"], n))

    def groups(self):
        """a few people outside every corner that has nobody yet, and here and there on the straights"""
        road, r = self.road, self.rng
        k = np.abs(self.bend)
        step = int(70 / road.seg_len)
        n = 0
        for i0 in range(step, road.count - step, step):
            j = i0 + int(np.argmax(k[i0:i0 + step]))
            corner = k[j] > 1 / 170
            if r.random() > (0.8 if corner else 0.3):
                continue
            side = -np.sign(self.bend[j]) if r.random() < .75 else np.sign(self.bend[j])
            for t in range(6):
                off = r.uniform(12.8, 21)
                x, z, yaw = self.beside(j, side, off)
                if self.d(x, z)[0] > 12.3 and self.steep(x, z)[0] < .55 and self.wet(x, z)[0] < .6 and self.free(x, z, yaw, 3, 2, 1):
                    m = int(r.integers(3, 9))
                    self.fans(x, z, yaw, m * .85, 2, .8, clear=12.0)
                    self.take(x, z, yaw, 3, 1.6, .5)
                    if r.random() < .3:
                        q = self.to(x, z, yaw, r.choice([-1, 1]) * 4.2, -1)
                        self.poles.append([round(q[0], 1), round(q[1], 1), 4.6, 1.4])
                    if r.random() < .45:
                        self.car(*self.to(x, z, yaw, r.uniform(-5, 5), -r.uniform(6, 12)), yaw + r.choice([0, 1.57]), 8)
                    n += 1
                    break
                side = -side
        # photographers and marshals at the jumps
        for q in road.kickers:
            j = int(q[1]) + 6
            for side, act in ((1, "photo"), (-1, "marshal")):
                x, z, yaw = self.beside(j % road.count, side, 13.0)
                if self.d(x, z)[0] > 12 and self.free(x, z, yaw, .5, .5, .3):
                    self.person(x, z, yaw, act)
        return n

    # ---- the country between ------------------------------------------------------------------------------------------------------
    def power(self, pts, direct=False):
        """poles with wires"""
        last, line = None, []
        for x, z in pts:
            ok = self.d(x, z)[0] > lib.CLEAR + 1.2 and self.wet(x, z, False)[0] < .7 and self.free(x, z, 0, .3, .3, .3)
            if not ok:
                for a, b in ((3, 0), (-3, 0), (0, 3), (0, -3), (5, 5), (-5, -5)):
                    if self.d(x + a, z + b)[0] > lib.CLEAR + 1.2 and self.wet(x + a, z + b, False)[0] < .7 and self.free(x + a, z + b, 0, .3, .3, .3):
                        x, z, ok = x + a, z + b, True
                        break
            line.append((x, z) if ok else None)
        line = [q for q in line if q]
        prev = None
        for j, q in enumerate(line):
            a, b = line[max(j - 1, 0)], line[min(j + 1, len(line) - 1)]
            yaw = math.atan2(-(b[1] - a[1]), b[0] - a[0])
            kind = "pole2" if j % 6 == 2 else "pole"
            self.put(kind, q[0], q[1], yaw, "", 1.0, self.hi(*q), pad=.3)
            ends = [(*self.to(q[0], q[1], yaw, 0, w), self.hi(*q) + 8.24) for w in (-.9, .02, .9)]
            if prev and math.hypot(q[0] - prev[1][0], q[1] - prev[1][1]) < 75:
                for e, f in zip(prev[0], ends):
                    self.wires.append([round(float(v), 2) for v in (e[0], e[2], e[1], f[0], f[2], f[1])])
            prev = (ends, q)

    def country(self):
        """beside the road every now and then: a field, a herd, a barn, something left there; a line of poles for a while"""
        road, r = self.road, self.rng
        b = self.b
        n = road.count
        L = n * road.seg_len
        kinds, w = list(b["scenes"]), np.array(list(b["scenes"].values()), float)
        w /= w.sum()
        herds = list(b["herds"])
        fields = 0
        every = 75.0
        for t in range(int(L / every)):
            i = int((t + r.uniform(.15, .85)) * every / road.seg_len) % n
            side = r.choice([-1.0, 1.0])
            v = r.random()
            if v < .34 and fields < 9:
                kind, m = herds[fields % len(herds)]
                if self.pasture(i, side, kind, m) or self.pasture(i, -side, kind, m):
                    fields += 1
                    continue
            if v < .50 and b["wild"]:
                kind, m = b["wild"][t % len(b["wild"])]
                x, z, yaw = self.beside(i, side, r.uniform(20, 48))
                if self.d(x, z)[0] > 17 and self.steep(x, z, 6)[0] < .5:
                    self.herd(kind, m, x, z, 6, "graze")
                    continue
            for q in range(4):                               # something that stands there
                k = str(r.choice(kinds, p=w))
                x, z, yaw = self.beside(i, side, r.uniform(13, 34))
                yaw += r.normal(0, .35)
                if self.scene(k, x, z, yaw):
                    break
                side = -side
        if self.biome in ("alpine", "autumn", "highland", "pass"):
            for t in range(4):                               # bales over a meadow
                self.bale_field(int(r.integers(0, n)), r.choice([-1.0, 1.0]))
        if self.biome == "highland":
            self.dykes()
        # a line of poles along a stretch
        if self.biome not in ("dunes", "arctic"):
            for a, c in ((.08, .36), (.55, .82)):
                side = r.choice([-1.0, 1.0])
                pts = [self.beside(int(k) % n, side, 13.5 + r.uniform(0, 1.5))[:2] for k in np.arange(a * n, c * n, 44 / road.seg_len)]
                self.power(pts)

    def scene(self, k, x, z, yaw):
        if not self.on_map(x, z):
            return False
        r = self.rng
        paint = self.pick(self.b["paints"])
        if k == "wreckage":
            return self.stand("wreck", x, z, yaw + 1.3, 4, drop=1.0) is not None
        if k == "bedouin":
            p = self.stand("tent_black", x, z, yaw, 5, drop=1.6)
            if p:
                f = self.to(p[0], p[1], p[3], 3.5, 6)
                self.add("campfire", *f, yaw)
                self.fire.append([round(f[0], 2), round(f[1], 2)])
                self.ring(*f, 2.4, 4)
                self.herd("camel", 3, *self.to(p[0], p[1], p[3], -9, 3), 4, "rest")
            return p is not None
        if k in ("bale_round", "bale_round2"):
            m = 0
            for a in range(7):
                m += self.add(k, x + r.uniform(-9, 9), z + r.uniform(-9, 9), r.uniform(0, 3.1), drop=.8, clear=10)
            return m > 0
        if k in ("dometent2", "picnic"):
            if not self.add(k, x, z, yaw, self.pick(TEAM), drop=1.0):
                return False
            self.car(*self.to(x, z, yaw, 5, -3), yaw, 6)
            self.ring(*self.to(x, z, yaw, 0, 3), .9, 3)
            return True
        solid = self.kinds[k]["box"] or self.kinds[k]["round"]
        p = self.stand(k, x, z, yaw, 4, paint, 2.6 if self.kinds[k]["size"][4] > 4 else 1.2) if solid else self.add(k, x, z, yaw, paint, drop=.9)
        if not p:
            return False
        if k in ("windpump", "tank_tower"):
            kind, m = self.b["herds"][0]
            self.herd(kind, m, *self.to(x, z, yaw, 0, 9), 8, "graze")
        elif k == "stall2":
            self.ring(*self.to(x, z, yaw, 0, 2.6), .8, 3)
            self.add("scooter", *self.to(x, z, yaw, 3.4, 2), yaw + 1, self.pick(CARS))
        elif k in ("cabin_d", "stilt_d", "alpbarn_b"):
            self.add("woodpile", *self.to(x, z, yaw, 5.2, 0), yaw)
        return True

    def bale_field(self, i, side):
        r = self.rng
        x, z, yaw = self.beside(i, side, 34)
        if self.snowy([i]) or self.d(x, z)[0] < 20 or self.cov(x, z, 0)[0] > .5 or not self.on_map(x, z, 60):
            return
        k = "bale_round2" if self.biome == "highland" else "bale_round"
        for a in range(-3, 4):
            for b in range(-1, 3):
                p = self.to(x, z, yaw, a * 13 + r.uniform(-3, 3), -b * 12 + r.uniform(-3, 3))
                if self.steep(*p)[0] < .3 and self.cov(*p, 0)[0] < .5:
                    self.add(k, *p, yaw + r.uniform(-.5, .5), drop=.8, clear=10)

    def dykes(self):
        """the long dry stone walls of the glens, up and down the slopes"""
        road, r = self.road, self.rng
        n = road.count
        for i in np.arange(0, n, 130 / road.seg_len):
            side = r.choice([-1.0, 1.0])
            i = int(i)
            if self.hi(*road.point(i, 0)) > road.py.min() + 85:
                continue
            a = [self.beside((i + int(k / road.seg_len)) % n if road.closed else min(i + int(k / road.seg_len), n - 1), side, 24 + 3 * math.sin(k / 17.0))[:2] for k in range(0, 100, 5)]
            self.line("wall_dry", a, solid=(.35, 1.1), clear=16)
            up = [self.beside(i, side, 24 + k)[:2] for k in range(0, 170, 5)]
            self.line("wall_dry", up, solid=(.35, 1.1), clear=16)

    # ---- what moves out there --------------------------------------------------------------------------------------------------------
    def moving(self):
        r, road = self.rng, self.road
        cx, cz = float(road.px.mean()), float(road.pz.mean())
        s = next(s for s in self.spots if s["kind"] == "start")
        self.heli = [round(s["x"] * .4 + cx * .6, 1), round(float(np.percentile(road.py, 80)) + 62, 1), round(s["z"] * .4 + cz * .6, 1), round(min(230.0, 0.32 * max(np.ptp(road.px), np.ptp(road.pz))), 1)]
        n = road.count
        for kind, m in self.b["birds"]:
            for t in range(3 if kind != "geese" else 2):
                i = int(r.integers(0, n))
                x, z, _ = self.beside(i, r.choice([-1, 1]), r.uniform(10, 70))
                up = {"vulture": 55, "eagle": 62, "geese": 48, "crow": 20, "gull": 16, "egret": 11}[kind]
                self.birds.append([kind, round(x, 1), round(up * r.uniform(.8, 1.3), 1), round(z, 1), round({"vulture": 38, "eagle": 45, "geese": 150, "crow": 20, "gull": 24, "egret": 26}[kind] * r.uniform(.8, 1.3), 1), m])
        # a tractor (or a snowmobile) at work in a field no race car can reach
        want = {"alpine": "tractor", "autumn": "tractor", "highland": "tractor", "canyon": "pickup", "desert": "pickup", "arctic": "snowmobile", "frozen": "snowmobile", "pinewood": "tractor", "pass": "tractor", "dunes": "jeep"}.get(self.biome)
        if want:
            made = 0
            for t in range(500):
                i = int(r.integers(0, n))
                x, z, yaw = self.beside(i, r.choice([-1, 1]), r.uniform(84, 115))
                R = r.uniform(12, 18)
                a = np.linspace(0, 2 * math.pi, 13)[:-1]
                p = [self.to(x, z, yaw, 1.6 * R * math.cos(v), R * math.sin(v)) for v in a]
                X, Z = np.array([q[0] for q in p]), np.array([q[1] for q in p])
                if self.on_map(X, Z).all() and self.d(X, Z).min() > 64 and self.wet(X, Z).max() < .6 and self.steep(X, Z, 5).max() < .3 and self.cov(X, Z, 0).max() < .75 and self.free(x, z, yaw, 1.6 * R, R, 2):
                    self.movers.append([want, 3.0 if want == "tractor" else 8.0, [[round(float(u), 1), round(float(v), 1)] for u, v in p], None])
                    self.take(x, z, yaw, 1.6 * R + 2, R + 2, 1)
                    made += 1
                    if made == 2:
                        break
        if self.biome == "dunes":                            # caravans over the sand
            for t in range(400):
                i = int(r.integers(0, n))
                x, z, yaw = self.beside(i, r.choice([-1, 1]), r.uniform(75, 120))
                R = 40.0
                a = np.linspace(0, 2 * math.pi, 16)
                X, Z = x + R * np.cos(a), z + R * np.sin(a)
                if self.on_map(X, Z).all() and self.d(X, Z).min() > 30:
                    self.animals.append(["camel", round(x, 1), round(z, 1), R, 9, "file", 1.1])
                    if len([q for q in self.animals if q[5] == "file"]) == 3:
                        break
        for w in self.site.get("water", []):                  # boats on open water
            if w["kind"] == "river" and self.biome == "jungle":
                L = np.array(w["line"])
                d = self.d(L[:, 0], L[:, 1])
                j = int(np.argmin(np.where(self.on_map(L[:, 0], L[:, 1], 80), d, 1e9)))
                a, b = max(0, j - 12), min(len(L), j + 13)
                m = L[a:b]
                t = np.gradient(m[:, :2], axis=0)
                t /= np.linalg.norm(t, axis=1, keepdims=True)
                q = np.stack([-t[:, 1], t[:, 0]], 1) * (m[:, 3:4] * .4)
                way = np.concatenate([m[:, :2] + q, (m[:, :2] - q)[::-1]])[::2]
                self.movers.append(["longboat", 3.2, [[round(float(u), 1), round(float(v), 1)] for u, v in way], round(float(m[:, 2].mean()) - .12, 2)])


def build(tid):
    if tid in lib.WALLED:
        import places_walled                                 # (it builds on this file)
        return places_walled.build(tid)
    if tid in lib.REAL:                                      # (v8.4) the real circuits
        import places_real
        return places_real.build(tid)
    p = Places(tid)
    print(tid)
    by = lambda k: [s for s in p.spots if s["kind"] == k]  # noqa: E731
    p.marks()
    for k, s in enumerate(by("start") + by("finish")):
        p.event(s, k)
    for s in by("village"):
        p.village(s)
        p.lakeside(s["x"], s["z"], 2, 5)
    for k, s in enumerate(by("farm")):
        p.farm(s, k)
    for k, s in enumerate(by("lookout")):
        p.lookout(s, k)
    p.groups()
    p.country()
    p.moving()
    return p.save()

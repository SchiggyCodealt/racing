"""town.py (v8.3): what is built and is not a village -> town.json (docs/3d-walled.md; area city), and for places with streets of
houses city.bin / city.json (by tools/real/city/plan.py, as Monaco's).

All by rules from the road as built, the cover map, the slope, the water and the spots (mark:*, start, finish, lookout); no coordinates.
A rule that misses its spot makes one up near the road, so every road gets a whole town. Angles: yaw turns +z to (sin yaw, cos yaw).

town.json: light "day" | "dusk" | "night"; areas [[x, z, radius]] (nothing else may stand there);
  stands [{kind, x, z, y, yaw, n, tint}], pits {x, z, y, yaw, n, lane}, tower {x, z, y, yaw, h}, pylon {...}, screens [[x, z, y, yaw, w, picture]];
  towers [[x, z, y, yaw, w, d, h, style, seed, lit]], lots, streets [[x, z, x, z, w]], ways [{kind, pts [[x, y, z]], half, lanes, closed, deck}],
  station, bridge, cranes, boards, signs, lamps, tubs, boats, jetties, mole, church, fair, pier, people [[x, y, z, yaw, act]].
"""
import json
import os
import shutil
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import lib

HERE = os.path.dirname(os.path.abspath(__file__))
THEME = {"farmland": "club", "speedway": "speedway", "quarry": "trial", "vineyards": "sprint", "bay": "harbour", "city": "city", "cliffs": "coast", "beach": "resort",
         "parkland": "circuit", "styria": "circuit", "sarthe": "circuit"}


class Town:
    def __init__(s, tid):
        s.id = tid
        s.road = r = lib.Road(tid)
        s.g = lib.Ground.load(tid)
        s.rng = np.random.default_rng(lib.seed(tid, "town"))
        s.info = lib.read(lib.site(tid, "site.json"))
        s.spots = lib.read(lib.site(tid, "spots.json"), [])
        x, z = s.g.mesh()
        s.X, s.Z = x, z
        s.D = r.near(x, z)["d"].astype(np.float32)          # m beyond the road's edge
        img = Image.open(lib.site(tid, "cover.png")).convert("RGBA").resize((s.g.nx, s.g.nz))
        cover = np.asarray(img, dtype=np.float32) / 255.0
        s.wet = np.zeros_like(s.D)
        s.wet[cover[..., 2] > 0.55] = 1
        s.sea = None
        pic = Image.new("L", (s.g.nx, s.g.nz), 0)
        d = ImageDraw.Draw(pic)
        q = lambda p: ((p[0] - s.g.x0) / s.g.step, (p[1] - s.g.z0) / s.g.step)
        s.lakes, s.rivers = [], []
        for w in s.info.get("water", []):
            if w["kind"] == "sea":
                s.sea = w
                s.wet[s.g.h < w["level"] - 0.05] = 1
            elif w["kind"] == "lake":
                d.polygon([q(p) for p in w["poly"]], fill=255)
                s.lakes.append(w)
            else:
                pts = w["line"]
                s.rivers.append(w)
                for a, b in zip(pts, pts[1:]):
                    d.line([q(a), q(b)], fill=255, width=max(1, int((a[3] + b[3]) / s.g.step)))
        s.wet = np.maximum(s.wet, np.asarray(pic) / 255.0)
        s.steep = s.g.steep()
        s.k = 2                                              # the raster of what stands: 2 m a cell
        s.mask = Image.new("L", (s.g.nx * 2, s.g.nz * 2), 0)
        s.draw = ImageDraw.Draw(s.mask)
        s.taken = None
        s.o = dict(light="day", areas=[], stands=[], screens=[], towers=[], ways=[], boards=[], signs=[], lamps=[], people=[], boats=[], streets=[], fronts=[], parked=[], cranes=[], props=[], parks=[])
        s.houses = []
        dx = np.hypot(np.gradient(r.tx), np.gradient(r.tz)) / r.seg_len
        s.bend = np.convolve(np.r_[dx[-8:], dx, dx[:8]], np.ones(17) / 17, "valid")
        for p in s.spots:                                   # other people's places
            if p["kind"] not in ("start", "finish", "lookout", "stand") and not p["kind"].startswith("mark:"):
                s.block([[p["x"], p["z"]]], p["r"] + 6)

    # ---- the ground
    def leave(s):
        """Once stands and pits have their places: no houses on the camp at the start and the finish, nor on the lookouts."""
        for p in s.spots:
            if p["kind"] in ("start", "finish", "lookout"):
                s.block([[p["x"], p["z"]]], p["r"] + (1 if p["kind"] == "lookout" else 4))

    def h(s, x, z):
        return s.at(s.g.h, x, z)

    def at(s, a, x, z):
        fx = np.clip((np.asarray(x, float) - s.g.x0) / s.g.step, 0, s.g.nx - 1.001)
        fz = np.clip((np.asarray(z, float) - s.g.z0) / s.g.step, 0, s.g.nz - 1.001)
        i, k = np.int64(fx), np.int64(fz)
        fx, fz = fx - i, fz - k
        return (a[k, i] * (1 - fx) + a[k, i + 1] * fx) * (1 - fz) + (a[k + 1, i] * (1 - fx) + a[k + 1, i + 1] * fx) * fz

    def spot(s, *kinds):
        return [p for k in kinds for p in s.spots if p["kind"] == k]

    def area(s, x, z, r):
        s.o["areas"].append([round(float(x), 1), round(float(z), 1), round(float(r), 1)])

    def _px(s, p):
        return ((p[0] - s.g.x0) / s.k, (p[1] - s.g.z0) / s.k)

    def block(s, pts, r):
        """Nothing else within r m of this line or point."""
        w = max(1, int(2 * r / s.k))
        q = [s._px(p) for p in pts]
        if len(q) > 1:
            s.draw.line(q, fill=1, width=w)
        for a in q:
            s.draw.ellipse([a[0] - w / 2, a[1] - w / 2, a[0] + w / 2, a[1] + w / 2], fill=1)
        s.taken = None

    def rect(s, x, z, yaw, w, d, grow=0.0):
        """Corners of a rectangle: w along its x, d along its z (yaw turns +z to (sin, cos))."""
        c, n = np.cos(yaw), np.sin(yaw)
        w, d = w / 2 + grow, d / 2 + grow
        return [(x + c * a * w + n * b * d, z - n * a * w + c * b * d) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]

    def free(s, x, z, yaw, w, d, off=8.0, grow=0.3, steep=9.0, wet=0.05):
        """May a rectangle stand here: off the road, on dry ground, on nothing else, the ground under it no more than `steep` m uneven?"""
        nu, nv = max(2, int(w / 5) + 1), max(2, int(d / 5) + 1)
        c, n = np.cos(yaw), np.sin(yaw)
        a, b = np.meshgrid(np.linspace(-w / 2 - grow, w / 2 + grow, nu), np.linspace(-d / 2 - grow, d / 2 + grow, nv))
        px, pz = (x + c * a + n * b).ravel(), (z - n * a + c * b).ravel()
        if px.min() < s.g.x0 + 9 or pz.min() < s.g.z0 + 9 or px.max() > s.g.x0 + s.g.nx * 4 - 13 or pz.max() > s.g.z0 + s.g.nz * 4 - 13:
            return False
        if s.at(s.D, px, pz).min() < off or s.at(s.wet, px, pz).max() > wet:
            return False
        y = s.h(px, pz)
        if y.max() - y.min() > steep:
            return False
        if s.taken is None:
            s.taken = np.asarray(s.mask)
        i = np.clip(((px - s.g.x0) / s.k).astype(int), 0, s.taken.shape[1] - 1)
        k = np.clip(((pz - s.g.z0) / s.k).astype(int), 0, s.taken.shape[0] - 1)
        return s.taken[k, i].max() == 0

    def take(s, x, z, yaw, w, d, grow=0.0):
        s.draw.polygon([s._px(p) for p in s.rect(x, z, yaw, w, d, grow)], fill=1)
        s.taken = None

    # ---- the road
    def i(s, m):
        k = int(round(m / s.road.seg_len)) + s.road.start_line
        return k % s.road.count if s.road.closed else min(max(k, 0), s.road.count - 1)

    def edge(s, i, side, off=0.0):
        r = s.road
        lat = side * (r.hw[i] + off)
        return np.array([r.px[i] + r.nx[i] * lat, r.pz[i] + r.nz[i] * lat])

    def edge_y(s, i, side):
        r = s.road
        return float(r.py[i] - side * r.hw[i] * np.tan(r.bank[i]))

    def straight(s, least=0.0, near_start=False):
        """The longest stretch that hardly bends: samples (from, to)."""
        n = s.road.count
        ok = s.bend < 0.0022
        best, run = (0, 0), 0
        for q in range(n * (2 if s.road.closed else 1)):
            run = run + 1 if ok[q % n] else 0
            if run > best[1] - best[0] and run <= n:
                best = (q - run + 1, q + 1)
        return best

    def beside(s, i0, i1, side, off, deep):
        """A straight line along the road's edge from sample i0 to i1: (middle of its front, yaw with z away from the road, length, highest edge)."""
        ks = np.arange(i0, i1 + 1)
        ks = ks % s.road.count if s.road.closed else np.clip(ks, 0, s.road.count - 1)
        p = np.array([s.edge(k, side) for k in ks])
        a, b = p[0], p[-1]
        u = (b - a) / max(1e-6, np.hypot(*(b - a)))
        o = np.array([s.road.nx[ks[len(ks) // 2]], s.road.nz[ks[len(ks) // 2]]]) * side
        n = np.array([-u[1], u[0]])
        if n @ o < 0:
            n = -n
        out = ((p - a) @ n).max()
        m = (a + b) / 2 + n * (out + off)
        return m, float(np.arctan2(n[0], n[1])), float(np.hypot(*(b - a))), max(s.edge_y(k, side) for k in ks), n

    def stand(s, m, side, kind, bays, gap=5.0, tint=0, off=2.5):
        """A grandstand along the road round m (metres from the line), as long as it fits, never more than `bays`."""
        deep = {"wood": 5.5, "scaffold": 10.0, "steel": 18.0, "giant": 44.0}[kind]
        for n in range(bays, 2, -1):
            half = n * 3.0 / s.road.seg_len
            c = m / s.road.seg_len + s.road.start_line
            i0, i1 = int(c - half), int(c + half)
            if not s.road.closed and (i0 < 0 or i1 >= s.road.count):
                continue
            p, yaw, long, top, nn = s.beside(i0, i1, side, gap, deep)
            mid = p + nn * deep / 2
            if s.free(mid[0], mid[1], yaw, n * 6.0 + 2, deep, off=off, steep=14.0):
                ks = np.linspace(-n * 3.0, n * 3.0, n + 1)
                u = np.array([np.cos(yaw), -np.sin(yaw)])
                rise = {"wood": .42, "scaffold": .52, "steel": .56, "giant": .55}[kind]
                floor = top + 0.75
                for q in ks:
                    for v in np.arange(0, deep, 4.0):
                        w = p + u * q + nn * v
                        floor = max(floor, float(s.h(*w)) + 0.3 - v * rise)
                if floor > top + 6.0:
                    continue
                s.o["stands"].append(dict(kind=kind, x=round(p[0], 2), z=round(p[1], 2), y=round(floor, 2), yaw=round(yaw, 4), n=n, tint=tint))
                s.take(mid[0], mid[1], yaw, n * 6 + 2, deep + 3)
                for q in np.arange(-n * 3, n * 3 + 1, deep * 0.8):
                    w = p + u * q + nn * deep / 2
                    s.area(w[0], w[1], deep * 0.62 + 1)
                return dict(p=p, yaw=yaw, n=nn, u=u, deep=deep, bays=n, y=floor)
        return None

    def pits(s, m, side, garages=10, tower=22.0, lane=15.0):
        """The pit building along the start straight, race control at its end."""
        for n in range(garages, 3, -1):
            half = (n * 3.5 + 12) / s.road.seg_len
            c = m / s.road.seg_len + s.road.start_line
            i0, i1 = int(c - half), int(c + half)
            if not s.road.closed and (i0 < 0 or i1 >= s.road.count):
                continue
            p, yaw, long, top, nn = s.beside(i0, i1, side, 1.6 + lane, 18)
            mid = p + nn * (18 - lane) / 2
            if s.free(mid[0], mid[1], yaw, n * 7 + 26, 18 + lane, off=1.0, steep=9.0):
                u = np.array([np.cos(yaw), -np.sin(yaw)])
                y = top + 0.12
                for q in np.linspace(-n * 3.5, n * 3.5, 9):
                    for v in (-lane, -lane / 2, 0, 8, 16):
                        w = p + u * q + nn * v
                        y = max(y, float(s.h(*w)) + 0.06)
                if y > top + 2.5:
                    continue
                s.o["pits"] = dict(x=round(p[0], 2), z=round(p[1], 2), y=round(y, 2), yaw=round(yaw, 4), n=n, lane=lane)
                s.take(mid[0], mid[1], yaw, n * 7 + 26, 20 + lane)
                for q in np.arange(-n * 3.5 - 6, n * 3.5 + 7, 14):
                    w = p + u * q + nn * 2
                    s.area(w[0], w[1], 19)
                if tower:
                    for e in (1, -1):
                        w = p + u * e * (n * 3.5 + 9) + nn * 7
                        s.o["tower"] = dict(x=round(w[0], 2), z=round(w[1], 2), y=round(y, 2), yaw=round(yaw, 4), h=tower)
                        break
                for q in range(n * 2):                       # mechanics in the lane, guests on the balcony
                    a = p + u * s.rng.uniform(-n * 3.4, n * 3.4) - nn * s.rng.uniform(0.8, 5)
                    s.o["people"].append([round(a[0], 2), round(y + 0.05, 2), round(a[1], 2), round(yaw + s.rng.uniform(-2.5, 2.5), 2), "mech"])
                for q in range(n * 3):
                    a = p + u * s.rng.uniform(-n * 3.4, n * 3.4) - nn * 0.7
                    s.o["people"].append([round(a[0], 2), round(y + 4.35, 2), round(a[1], 2), round(yaw + np.pi, 2), "fan"])
                return dict(p=p, yaw=yaw, n=nn, u=u, y=y, garages=n)
        return None

    def screen(s, m, side, w=10.0, off=9.0, picture=10):
        """A big screen the drivers and the stands across see: turned a little against the traffic."""
        i = s.i(m)
        for o in (off, off + 5, off + 11, off + 18):
            p = s.edge(i, side, o)
            yaw = float(np.arctan2(s.road.nx[i] * side, s.road.nz[i] * side)) - side * 0.75
            if s.free(p[0], p[1], yaw, w + 1, 5, off=4.0):
                s.o["screens"].append([round(p[0], 2), round(p[1], 2), round(float(s.h(*p)), 2), round(yaw, 3), w, picture])
                s.take(p[0], p[1], yaw, w + 2, 7)
                s.area(p[0], p[1], w * 0.6)
                return True
        return False

    def side_of(s, p):
        n = s.road.near(np.array([p["x"]]), np.array([p["z"]]))
        return float(n["side"][0]), float(s.road.s(n["i"][0]))

    # ---- lines through the town (railway, motorway)
    def carry(s, pts, clear, low, grade, over=8.6, wide=6.0, road_d=None):
        """Heights of a deck along points 4 m apart: `low` above the ground, `over` above the race road where it crosses, never steeper than `grade`."""
        p = np.asarray(pts, float)
        n = s.road.near(p[:, 0], p[:, 1])
        need = s.h(p[:, 0], p[:, 1]) + low
        hit = n["d"] < clear
        need[hit] = np.maximum(need[hit], s.road.py[n["i"][hit]] + over)
        l = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
        for _ in range(2):
            for k in range(1, len(need)):
                need[k] = max(need[k], need[k - 1] - grade * (l[k] - l[k - 1]))
            need = need[::-1]
            l = l[-1] - l[::-1]
        f = np.convolve(np.r_[[need[0]] * 12, need, [need[-1]] * 12], np.hanning(25) / np.hanning(25).sum(), "valid")
        return np.maximum(f, need - 0.4), hit

    def through(s, x, z, yaw, out=700.0):
        """A straight line through a point, as far as the land goes, points 4 m apart."""
        d = np.array([np.sin(yaw), np.cos(yaw)])
        t = np.arange(-2400, 2400, 4.0)
        p = np.array([x, z]) + t[:, None] * d
        ok = (p[:, 0] > s.g.x0 + 24) & (p[:, 0] < s.g.x0 + s.g.nx * 4 - 28) & (p[:, 1] > s.g.z0 + 24) & (p[:, 1] < s.g.z0 + s.g.nz * 4 - 28)
        return p[ok]

    def grazes(s, p, clear):
        """How badly a line runs along the race road instead of across it."""
        n = s.road.near(p[:, 0], p[:, 1])
        d = (p[1] - p[0]) / np.hypot(*(p[1] - p[0]))
        c = np.abs(s.road.tx[n["i"]] * d[0] + s.road.tz[n["i"]] * d[1])
        return float(((n["d"] < clear) * np.clip(c - 0.5, 0, 1)).sum()), n

    def way(s, kind, pts, y, half, closed=False, **more):
        s.o["ways"].append(dict(kind=kind, pts=[[round(float(a[0]), 2), round(float(b), 2), round(float(a[1]), 2)] for a, b in zip(pts, y)], half=half, closed=closed, **more))


def ring(t, side, off, half):
    """The other carriageway: beside the race road, `off` m from its edge to its middle. (points, heights, closed) of every piece."""
    r = t.road
    p = np.stack([r.px + r.nx * side * (r.hw + off), r.pz + r.nz * side * (r.hw + off)], 1)
    n = r.near(p[:, 0], p[:, 1])
    ok = n["d"] > off - 1.2
    for a, b, *_ in t.info.get("tunnels") or []:            # (it has a tunnel of its own there)
        ok[np.arange(a - 8, b + 9) % len(ok)] = False
    ok &= (t.at(t.wet, p[:, 0], p[:, 1]) < 2)
    y = r.py - side * r.hw * np.tan(r.bank)
    w = np.stack([r.nx, r.nz], 1) * side
    for q in (-half, 0, half):
        e = p + w * q
        y = np.maximum(y, t.h(e[:, 0], e[:, 1]) + 0.25)
    m = len(y)
    if ok.all():
        l = 0.05 * r.seg_len
        z = np.r_[y, y, y]
        for _ in range(2):
            for k in range(1, len(z)):
                z[k] = max(z[k], z[k - 1] - l)
            z = z[::-1]
        z = np.convolve(z, np.hanning(41) / np.hanning(41).sum(), "same")[m:2 * m]
        return [(p[::2], z[::2], True)]
    out = []
    k0 = int(np.argmin(ok))
    run = []
    for q in range(m + 1):
        k = (k0 + q) % m
        if ok[k] and q < m:
            run.append(k)
            continue
        if len(run) * r.seg_len > 260:
            a = np.array(run)
            z = y[a].copy()
            for _ in range(2):
                for j in range(1, len(z)):
                    z[j] = max(z[j], z[j - 1] - 0.05 * r.seg_len)
                z = z[::-1]
            f = np.convolve(np.r_[[z[0]] * 20, z, [z[-1]] * 20], np.hanning(41) / np.hanning(41).sum(), "valid")
            out.append((p[a][::2], f[::2], False))
        run = []
    return out


# ---------------------------------------------------------------- places

def start_line(t, stand, bays, garages, tower=20.0, both=True):
    """Pits on one side of the start straight, a grandstand on the other."""
    s0 = t.spot("start")
    want = [p for p in t.spot("mark:grandstand", "mark:stand") if abs(p["s"]) < 260]
    side = -t.side_of(want[0])[0] if want else (s0[0]["side"] if s0 else 1.0)
    got = None
    for sd in (side, -side):
        for m in (30, 60, 0, 100, -40):
            got = t.pits(m, sd, garages, tower)
            if got:
                side = sd
                break
        if got:
            break
    for m in (20, 60, -30, 110, 160):
        if t.stand(m, -side, stand, bays):
            break
    return side, got


def marked_stands(t, kind, bays, look=0):
    """A stand at every mark:stand, and at the best `look` lookouts."""
    k = 1
    for p in t.spot("mark:stand", "stand"):
        side, m = t.side_of(p)
        t.stand(m, side, kind, bays, tint=k % 5)
        k += 1
    for p in t.spot("lookout")[:look]:
        side, m = t.side_of(p)
        t.stand(m, side, kind, bays, tint=k % 5) or t.stand(m, -side, kind, bays, tint=k % 5)
        k += 1


def club(t):
    """Small wooden stands, so that from the grid the way to the clubhouse stays open: one behind it on its side, one opposite."""
    p = t.spot("mark:clubhouse") or t.spot("start")
    side, m = t.side_of(p[0]) if p else (1.0, 20.0)
    for q in (62, 80, 100, -90, 25, 0):
        if t.stand(m + q, side, "wood", 6, gap=4.5):
            break
    for q in (-6, 12, 30, 60):
        if t.stand(m + q, -side, "wood", 5, gap=4.5):
            break
    t.screen(m - 52, -side, 6.0) or t.screen(m + 40, -side, 6.0)


def speedway(t):
    want = t.spot("mark:grandstand") or t.spot("start")
    side, _ = t.side_of(want[0]) if want else (-1.0, 0)
    a, b = t.straight()
    # the giants: pieces of 15 bays along the start straight, each following the road
    r = t.road
    n = 0
    for m in range(-330, 420, 96):
        i = t.i(m)
        if t.bend[i] < 0.004 and t.stand(m, side, "giant", 15, gap=6.0, tint=(0, 3, 1, 3)[n % 4]):
            n += 1
    if n == 0:
        t.stand(40, side, "steel", 20)
    got = None
    for m in (30, 60, 0, 100):
        got = t.pits(m, -side, 14, 26.0)
        if got:
            break
    p = t.spot("mark:tower")
    if p:
        q = p[0]
        t.o["pylon"] = dict(x=q["x"], z=q["z"], y=round(float(t.h(q["x"], q["z"])), 2), yaw=q["yaw"], h=44.0)
        t.take(q["x"], q["z"], 0, 14, 14)
        t.area(q["x"], q["z"], 8)
    elif got:
        w = got["p"] + got["u"] * -(got["garages"] * 3.5 + 26) + got["n"] * 6
        t.o["pylon"] = dict(x=round(w[0], 2), z=round(w[1], 2), y=round(float(t.h(*w)), 2), yaw=got["yaw"], h=44.0)
        t.take(w[0], w[1], 0, 14, 14)
        t.area(w[0], w[1], 8)
    L = r.length
    for f in (0.27, 0.5, 0.74):                              # smaller ones round the bends
        t.stand(L * f, side, "steel", 14, tint=1) or t.stand(L * f, -side, "steel", 12, tint=1)
    for k, f in enumerate((0.205, 0.335, 0.67, 0.81)):       # and between them, so that the bowls are full of people
        t.stand(L * f, side, "steel", 11, tint=(3, 0, 3, 0)[k])
    for m, sd in ((150, -side), (-140, -side), (L * 0.33, -side), (L * 0.62, -side)):
        t.screen(m, sd, 15.0, off=16.0, picture=(10, 0, 5, 7)[int(m) % 4])
    t.o["flashes"] = 1


def trial(t):
    marked_stands(t, "scaffold", 8, 2)
    t.stand(30, 1.0, "scaffold", 8) or t.stand(30, -1.0, "scaffold", 8)
    t.screen(-40, 1.0, 7.0) or t.screen(-40, -1.0, 7.0)


def sprint(t):
    L = (t.road.count - 1 - t.road.start_line) * t.road.seg_len
    marked_stands(t, "scaffold", 8)
    f = getattr(t.road, "finish_idx", None)
    end = float(t.road.s(f)) if f is not None and f > 0 else L - 60
    for m in (25, end - 35):
        t.stand(m, 1.0, "scaffold", 8, tint=1) or t.stand(m, -1.0, "scaffold", 8, tint=1)
    t.screen(end - 90, 1.0, 7.0) or t.screen(end - 90, -1.0, 7.0)


def coast(t):
    marked_stands(t, "scaffold", 8, 1)
    t.stand(25, 1.0, "scaffold", 9) or t.stand(25, -1.0, "scaffold", 9)
    t.screen(-50, 1.0, 7.0) or t.screen(-50, -1.0, 7.0)


def circuit(t):
    """(v8.4) the real circuits: town_real.py"""
    import town_real
    print("   ", t.id, town_real.build(t), flush=True)


# ---- the city at night

def rowhouses(t, side, off, s0, s1, floors, kinds, wide=(16, 34), deep=(14, 20), gap=0.12, limit=None):
    """Houses wall to wall along the race road, their fronts `off` m from its edge."""
    m = s0
    n = 0
    while m < s1:
        w = t.rng.uniform(*wide)
        d = t.rng.uniform(*deep)
        i = t.i(m + w / 2)
        if t.bend[i] > 0.05:
            m += w
            continue
        half = w / 2 / t.road.seg_len
        p, yaw, long, top, nn = t.beside(int(i - half), int(i + half) + 1, side, off, d)
        c = p + nn * d / 2
        if (limit is None or limit(c)) and t.free(c[0], c[1], yaw, w, d, off=off - 1.0, grow=0.0, steep=8.0):
            house(t, c, yaw, w, d, floors, kinds)
            n += 1
        m += w + (t.rng.uniform(7, 13) if t.rng.random() < gap else 0.15)
    return n


def house(t, c, yaw, w, d, floors, kinds, grow=-1.0):
    f = int(t.rng.integers(floors[0], floors[1] + 1))
    t.houses.append((t.rect(c[0], c[1], yaw, w, d), f, str(t.rng.choice(kinds))))
    t.take(c[0], c[1], yaw, w, d, grow)


def tower(t, c, yaw, w, d, h, lit=None):
    y = float(min(t.h(*np.array(t.rect(c[0], c[1], yaw, w, d)).T)))
    style = int(t.rng.choice([0, 0, 1, 1, 2, 3, 3]))
    t.o["towers"].append([round(float(c[0]), 1), round(float(c[1]), 1), round(y, 2), round(float(yaw), 4), round(float(w), 1), round(float(d), 1),
                          round(float(h), 1), style, round(float(t.rng.random()), 4), round(float(lit if lit is not None else t.rng.uniform(.25, .8)), 2)])
    t.take(c[0], c[1], yaw, w, d, 0.0)


def city(t):
    o = t.o
    o["light"] = "night"
    r = t.road
    a, b = t.straight()
    m = (a + b) // 2 % r.count
    along = float(np.arctan2(r.tx[m], r.tz[m]))
    ahead = b % r.count
    far = t.spot("mark:towers")
    if far:
        down = np.array([[p["x"], p["z"]] for p in far], float)
    else:
        e = np.array([r.px[ahead], r.pz[ahead]]) + np.array([r.tx[ahead], r.tz[ahead]]) * 380
        down = np.array([e])
    start_line(t, "steel", 14, 9)
    marked_stands(t, "steel", 10)
    t.screen(-90, 1.0, 12.0) or t.screen(-90, -1.0, 12.0)
    # ---- the other carriageway
    best = max((1.0, -1.0), key=lambda sd: sum(len(q[0]) for q in ring(t, sd, 13.0, 6.5)))
    if o.get("pits") or o["stands"]:
        pass
    for pts, y, closed in ring(t, best, 13.0, 6.5):
        busy = np.array([not t.free(p[0], p[1], 0, 3, 3, off=2.0, grow=0, steep=99, wet=9) for p in pts])
        if busy.any():                                      # pits or a stand in the way: leave it out there
            k = np.flatnonzero(busy)
            if closed:
                pts, y = np.roll(pts, -k[-1] - 1, 0), np.roll(y, -k[-1] - 1)
                busy = np.roll(busy, -k[-1] - 1)
            cut = np.split(np.arange(len(pts)), np.flatnonzero(np.diff(busy.astype(int))) + 1)
            for c in cut:
                if not busy[c[0]] and len(c) > 60:
                    c = c[5:-5]
                    t.way("motorway", pts[c], y[c], 6.5, False, lanes=3, side=best)
                    t.block(pts[c], 9)
        else:
            t.way("motorway", pts, y, 6.5, closed, lanes=3, side=best)
            t.block(pts, 9)
    for w in o["ways"]:
        for p in w["pts"][::3]:
            t.area(p[0], p[2], 9)
    t.leave()
    # ---- the flyover with the cable-stayed bridge over the water
    q = t.spot("mark:bridge")
    if (t.wet > .5).any():                                  # over the water a good way off the race road's own bridge, in sight of it
        a = np.array([q[0]["x"], q[0]["z"]]) if q else np.array([r.px[m], r.pz[m]])
        far_ = np.hypot(t.X - a[0], t.Z - a[1])
        ok = (t.wet > .5) & (t.D > 110) & (t.D < 330) & (far_ < 1400)
        k = np.argmin(np.where(ok, np.abs(t.D - 170) + np.maximum(0, far_ - 260), 1e9))
        bx, bz = float(t.X.ravel()[k]), float(t.Z.ravel()[k])
    else:
        bx, bz = float(down[0][0]) + 200, float(down[0][1])
    best = None
    for k in range(36):
        yaw = k * np.pi / 36
        p = t.through(bx, bz, yaw)
        bad, n = t.grazes(p, 14)
        wet = t.at(t.wet, p[:, 0], p[:, 1]) > 0.5
        c = int(np.argmin(np.hypot(p[:, 0] - bx, p[:, 1] - bz)))
        i0 = i1 = c
        while i0 > 0 and wet[i0 - 1]:
            i0 -= 1
        while i1 < len(p) - 1 and wet[i1 + 1]:
            i1 += 1
        span = (i1 - i0) * 4.0
        dist = min(np.hypot(p[:, 0] - d[0], p[:, 1] - d[1]).min() for d in down)
        score = bad * 40 + abs(span - 60) * 1.2 + max(0, 110 - dist) * 0.6
        if best is None or score < best[0]:
            best = (score, p, i0, i1, yaw)
    _, p, i0, i1, yaw = best
    y, hit = t.carry(p, 11, 8.0, 0.045)
    c = (i0 + i1) // 2
    y = np.maximum(y, 0)
    half = max(24, min(45, (i1 - i0) // 2 + 6))              # pylons on the banks, 96..180 m to each side of the middle
    lo, hi = max(0, c - half), min(len(p) - 1, c + half)
    y[lo:hi + 1] = max(y[lo:hi + 1].max(), y[lo], y[hi])
    y, _ = np.convolve(np.r_[[y[0]] * 12, y, [y[-1]] * 12], np.hanning(25) / np.hanning(25).sum(), "valid"), 0
    o["bridge"] = dict(x=round(float(p[c][0]), 2), z=round(float(p[c][1]), 2), y=round(float(y[c]), 2), yaw=round(float(yaw), 4), span=round(half * 4.0, 1), foot=round(float(t.h(*p[c])), 2))
    n = t.road.near(p[:, 0], p[:, 1])
    t.way("flyover", p, y, 8.0, False, lanes=4, keep=[int(k) for k in np.flatnonzero(n["d"] < 5)], bridge=[lo, hi])
    t.block(p, 13)
    for w in p[::4]:
        t.area(w[0], w[1], 12)
    # ---- the railway on its viaduct, the station
    st = t.spot("mark:station")
    best = None
    mid = np.array([r.px[m], r.pz[m]])
    left = np.array([r.nx[m], r.nz[m]])
    for sd in (1, -1):
        for off in (46, 58, 72, 90, 120):
            for turn in (0, .05, -.05, .12, -.12, .22, -.22):
                c0 = np.array([st[0]["x"], st[0]["z"]]) if st else mid + left * sd * (r.hw[m] + off)
                p = t.through(c0[0], c0[1], along + turn)
                bad, n = t.grazes(p, 9)
                busy = sum(not t.free(w[0], w[1], 0, 2, 2, off=-99, grow=0, steep=99, wet=9) for w in p[::6])
                score = bad * 30 + busy * 1.5 + off * 0.1 + abs(turn) * 20
                if best is None or score < best[0]:
                    best = (score, p, c0, along + turn)
    _, p, c0, yaw = best
    y, hit = t.carry(p, 9, 6.5, 0.03, over=8.4)
    n = t.road.near(p[:, 0], p[:, 1])
    fly = np.array(o["ways"][-1]["pts"])
    dd = np.hypot(p[:, 0][:, None] - fly[None, :, 0], p[:, 1][:, None] - fly[None, :, 2])
    j = np.argmin(dd, 1)
    cross = dd[np.arange(len(p)), j] < 14
    if cross.any():
        top = fly[j[cross], 1].max() + 8.0                   # over the flyover
        q = np.where(cross)[0]
        l = np.arange(len(p)) * 4.0
        y = np.maximum(y, top - 0.03 * np.minimum(np.abs(l - l[q[0]]), np.abs(l - l[q[-1]])) * (1 - ((l >= l[q[0]]) & (l <= l[q[-1]]))))
    k = int(np.argmin(np.hypot(p[:, 0] - c0[0], p[:, 1] - c0[1])))
    k0, k1 = max(0, k - 18), min(len(p) - 1, k + 18)
    y[k0:k1 + 1] = y[k0:k1 + 1].max()
    y = np.convolve(np.r_[[y[0]] * 12, y, [y[-1]] * 12], np.hanning(25) / np.hanning(25).sum(), "valid")
    t.way("rail", p, y, 4.6, False, lanes=2, keep=[int(q) for q in np.flatnonzero(n["d"] < 4)], station=[k0 + 2, k1 - 2])
    t.block(p, 9)
    t.block(p[k0:k1], 16)
    for w in p[::3]:
        t.area(w[0], w[1], 8)
    o["station"] = dict(x=round(float(p[k][0]), 2), z=round(float(p[k][1]), 2), y=round(float(y[k]), 2), yaw=round(float(yaw), 4), long=128.0, foot=round(float(t.h(*p[k])), 2))
    # ---- a square before the station, open to the road; a gap in the houses where the bridge lies ahead of the cars
    c0 = np.array([o["station"]["x"], o["station"]["z"]])
    i = int(np.argmin(np.hypot(r.px - c0[0], r.pz - c0[1])))
    e = np.array([r.px[i], r.pz[i]])
    if np.hypot(*(e - c0)) < 220:
        w = np.array([r.tx[i], r.tz[i]])
        for q in (-30, 0, 30):
            t.block([c0 + w * q, e + w * q], 17)
        mid_ = c0 + (e - c0) * .52                          # lawns and old trees in its middle, lanterns and benches round them
        yw = float(np.arctan2(w[0], w[1]))
        long_, deep_ = 66.0, max(20.0, float(np.hypot(*(e - c0))) - 72.0)
        o["parks"].append([round(float(mid_[0]), 1), round(float(mid_[1]), 1), long_, round(deep_, 1), round(yw, 4)])
        v_ = (e - c0) / np.hypot(*(e - c0))
        for q in np.arange(-long_ / 2 - 3, long_ / 2 + 4, 12.0):
            for sd in (-1, 1):
                a = mid_ + w * q + v_ * sd * (deep_ / 2 + 3.0)
                if float(t.at(t.D, *a)) > 5:
                    o["lamps"].append([round(float(a[0]), 2), round(float(a[1]), 2), round(float(t.h(*a)), 2), round(yw, 3)])
                    a = a + w * 5.0
                    o["props"].append(["bench", round(float(a[0]), 2), round(float(a[1]), 2), round(float(t.h(*a)), 2), round(yw + np.pi / 2 * sd, 3)])
        for q in range(46):
            a = c0 + (e - c0) * t.rng.uniform(.18, .72) + w * t.rng.uniform(-40, 40)
            if float(t.at(t.D, *a)) > 27:
                o["people"].append([round(float(a[0]), 2), round(float(t.h(*a)), 2), round(float(a[1]), 2), round(float(t.rng.uniform(0, 6.28)), 2), "talk"])
    c0 = np.array([o["bridge"]["x"], o["bridge"]["z"]])
    to = np.stack([c0[0] - r.px, c0[1] - r.pz], 1)
    far_ = np.hypot(to[:, 0], to[:, 1])
    ahead_ = (to[:, 0] * r.tx + to[:, 1] * r.tz) / far_
    k = np.argmin(np.abs(ahead_ - .86) + np.maximum(0, 200 - far_) * .01 + np.maximum(0, far_ - 420) * .01)
    if ahead_[k] > .7 and far_[k] < 700:
        for q in (0, 14, 28):
            a = np.array([r.px[k] + r.tx[k] * q, r.pz[k] + r.tz[k] * q])
            t.block([a, a + (c0 - a) * .9], 15)
    # ---- houses along the road, then blocks between streets, higher towards the middle of the town
    near_down = lambda x, z: min(np.hypot(x - d[0], z - d[1]) for d in down)
    L = r.count * r.seg_len
    for q in down:                                          # the skyline: a crown of towers round every mark:towers
        k = 0
        for x, z in sorted(zip(*lib.scatter(t.rng, q[0] - 330, q[1] - 330, q[0] + 330, q[1] + 330, 58)), key=lambda w: np.hypot(w[0] - q[0], w[1] - q[1])):
            e = np.hypot(x - q[0], z - q[1])
            if e > 330 or k > 46:
                break
            w, d = t.rng.uniform(24, 40), t.rng.uniform(24, 38)
            yw = along + (np.pi / 2 if t.rng.random() < .5 else 0)
            if t.free(x, z, yw, w + 6, d + 6, off=24, steep=12):
                h = (90 + 165 * np.exp(-(e / 150) ** 2)) * t.rng.uniform(.62, 1.16)
                tower(t, (x, z), yw, w, d, h)
                k += 1
    rowhouses(t, 1.0, 26.0, 0, L, (4, 8), ["brick", "brick", "belle_town", "modern", "civic"], gap=0.22)
    rowhouses(t, -1.0, 26.0, 0, L, (4, 8), ["brick", "brick", "belle_town", "modern", "civic"], gap=0.22)
    u, v = np.array([np.sin(along), np.cos(along)]), np.array([np.cos(along), -np.sin(along)])
    x0, x1, z0, z1 = r.px.min() - 420, r.px.max() + 420, r.pz.min() - 420, r.pz.max() + 420
    c = np.array([(x0 + x1) / 2, (z0 + z1) / 2])
    reach = np.hypot(x1 - x0, z1 - z0) / 2
    A, B = 92.0, 66.0                                       # a block with its street, m
    for ka in range(-int(reach / A) - 1, int(reach / A) + 2):
        for kb in range(-int(reach / B) - 1, int(reach / B) + 2):
            e = c + u * (ka + .5) * A + v * (kb + .5) * B
            if not (x0 < e[0] < x1 and z0 < e[1] < z1):
                continue
            dist = float(t.at(t.D, e[0], e[1]))
            if dist > 400:
                continue
            dd = near_down(e[0], e[1])
            green = (ka * 5 + kb * 3) % 13 == 0 and dist < 260      # a park now and then: lawns and trees (plants.py), paths
            if green and all(t.free(*(e + u * qa + v * qb), along, 5, 5, off=12, grow=0, steep=6) for qa in (-18, 0, 18) for qb in (-12, 12)):
                o["parks"].append([round(float(e[0]), 1), round(float(e[1]), 1), A - 13, B - 13, round(along, 4)])
                t.block([e - u * 14, e + u * 14], (B - 13) / 2)
                continue
            back = dist > 170
            if back or t.rng.random() < .24 + .5 * np.exp(-(dd / 420) ** 2):
                for qa, qb in ((-.25, -.0), (.25, .0)) if not back else ((0, 0),):         # office buildings, one or two a block
                    w, d = t.rng.uniform(26, 38), t.rng.uniform(26, 44)
                    if back:
                        w, d = t.rng.uniform(34, 70), t.rng.uniform(24, 46)
                    p = e + u * qa * (A - 14) * 1.0 + v * qb * B
                    h = t.rng.uniform(26, 58) + 70 * np.exp(-(dd / 330) ** 2) * t.rng.uniform(.4, 1.2) + (t.rng.uniform(20, 60) if t.rng.random() < .16 else 0)
                    if t.free(p[0], p[1], along, d, w, off=30, steep=10):
                        tower(t, p, along, d, w, h, lit=t.rng.uniform(.15, .6))
            else:                                           # older houses round a yard: two rows, wall to wall
                for sb in (-1, 1):
                    m0 = -(A - 14) / 2
                    while m0 < (A - 14) / 2 - 12:
                        w = min(t.rng.uniform(15, 30), (A - 14) / 2 - m0)
                        d = t.rng.uniform(15, 20)
                        p = e + u * (m0 + w / 2) + v * sb * ((B - 14) / 2 - d / 2)
                        if t.free(p[0], p[1], along + np.pi / 2, w, d, off=30, grow=0, steep=8):
                            house(t, p, along + np.pi / 2, w, d, (4, 8), ["brick", "brick", "brick", "belle_town", "civic", "modern"])
                            m0 += w + .12
                        else:
                            m0 += 4.0
    # ---- streets between the blocks, where nothing stands
    for ka in range(-int(reach / A) - 1, int(reach / A) + 2):
        street(t, c + u * ka * A, v, reach, 9.0)
    for kb in range(-int(reach / B) - 1, int(reach / B) + 2):
        street(t, c + v * kb * B, u, reach, 9.0)
    for sd in (1.0, -1.0):
        frontage(t, sd, 18.4, 25.6)
    # ---- billboards at the bends and on roofs, neon, cranes
    s = 60.0
    k = 0
    while s < L - 40:
        i = t.i(s)
        for sd in ((1.0, -1.0) if k % 2 else (-1.0, 1.0)):
            p = t.edge(i, sd, 23.5)
            yaw = float(np.arctan2(-r.tx[i], -r.tz[i])) + sd * 0.30
            if t.free(p[0], p[1], yaw, 11, 2, off=8, grow=0):
                o["boards"].append([round(p[0], 2), round(p[1], 2), round(max(float(t.h(*p)), r.py[i]), 2), round(yaw, 3), 12.0, int(t.rng.integers(0, 16))])
                t.take(p[0], p[1], yaw, 12, 4)
                t.area(p[0], p[1], 5)
                break
        s += t.rng.uniform(120, 230)
        k += 1
    k = 0
    for x, z in zip(*lib.scatter(t.rng, x0, z0, x1, z1, 150)):
        if 60 < float(t.at(t.D, x, z)) < 330 and near_down(x, z) < 900 and k < 7 and t.rng.random() < .3 and t.free(x, z, along, 26, 26, off=40):
            o["cranes"].append([round(x, 1), round(z, 1), round(float(t.h(x, z)), 2), round(float(t.rng.uniform(0, 6.28)), 2), round(float(t.rng.uniform(52, 96)), 1)])
            t.take(x, z, along, 28, 28)
            k += 1
    o["downtown"] = [[round(float(q[0]), 1), round(float(q[1]), 1)] for q in down]
    ground(t, 0, 8.0, True)
    plan(t, (55, 150, 300), 0.95)


def frontage(t, side, mid, house):
    """The street before the houses along the race road (its middle `mid` m from the road's edge), a pavement up to `house` m, cars parked at its kerb."""
    r = t.road
    n = r.count
    ks = list(range(0, n, max(1, int(round(5.0 / r.seg_len)))))
    ok = []
    for k in ks:
        p = t.edge(k, side, mid)
        yaw = float(np.arctan2(r.tx[k], r.tz[k]))
        ok.append(t.bend[k] < .03 and t.free(p[0], p[1], yaw, 7.4, 4.0, off=mid - 5.0, grow=0, steep=2.5) and abs(float(t.h(*p)) - r.py[k]) < 3.5)
    run = []
    for j in range(len(ks) + 1):
        if j < len(ks) and ok[j]:
            run.append(ks[j])
            continue
        if len(run) > 9:
            t.o["fronts"].append(dict(half=3.4, kind=3, pts=[[round(float(q), 2) for q in t.edge(k, side, mid)] for k in run]))
            a, b = mid + 3.4, house
            t.o["fronts"].append(dict(half=round((b - a) / 2, 2), kind=4, pts=[[round(float(q), 2) for q in t.edge(k, side, (a + b) / 2)] for k in run]))
            for k in run[::3]:
                t.area(*t.edge(k, side, mid + 1.5), 7.5)
            for k in run[2:-2]:
                if t.rng.random() < .62:
                    p = t.edge(k, side, mid + 2.3)
                    yaw = float(np.arctan2(r.tx[k], r.tz[k])) + (np.pi if side > 0 else 0)
                    t.o["parked"].append([round(float(p[0]), 2), round(float(p[1]), 2), round(yaw, 3)])
        run = []


def paved(t, side, a, b, near=45.0, parked=0.0, where=None):
    """Paving along the race road from `a` to `b` m off its edge where houses stand within `near` m; with parked > 0 a street in the middle of it."""
    r = t.road
    ks = list(range(0, r.count, max(1, int(round(4.0 / r.seg_len)))))
    h = np.array([np.mean(q[0], axis=0) for q in t.houses]) if t.houses else np.zeros((0, 2))
    run = []
    for j in range(len(ks) + 1):
        good = False
        if j < len(ks):
            k = ks[j]
            p = t.edge(k, side, (a + b) / 2)
            yaw = float(np.arctan2(r.tx[k], r.tz[k]))
            good = t.bend[k] < .05 and (where(p) if where else len(h) and np.hypot(*(h - p).T).min() < near) and t.free(p[0], p[1], yaw, b - a - .3, 3.0, off=a - 1.0, grow=0, steep=2.2) and abs(float(t.h(*p)) - r.py[k]) < 3.0
        if good:
            run.append(ks[j])
            continue
        if len(run) > 7:
            lay = lambda x, y, kind: t.o["fronts"].append(dict(half=round((y - x) / 2, 2), kind=kind, pts=[[round(float(q), 2) for q in t.edge(k, side, (x + y) / 2)] for k in run]))
            if parked:
                lay(a, a + 6.4, 3)
                lay(a + 6.4, b, 4)
                for k in run[2:-2]:
                    if t.rng.random() < parked:
                        p = t.edge(k, side, a + 5.3)
                        yaw = float(np.arctan2(r.tx[k], r.tz[k])) + (np.pi if side > 0 else 0)
                        t.o["parked"].append([round(float(p[0]), 2), round(float(p[1]), 2), round(yaw, 3)])
            else:
                lay(a, b, 5 if where else 4)
            for k in run[::3]:
                t.area(*t.edge(k, side, (a + b) / 2), (b - a) * .5 + 2.5)
        run = []


def street(t, p, d, reach, w):
    """A street through the blocks: pieces of a straight line where the way is free."""
    q = np.arange(-reach, reach, 6.0)
    run = None
    for a in np.r_[q, 1e9]:
        e = p + d * a
        ok = a < 1e8 and t.free(e[0], e[1], 0, 4, 4, off=22, grow=0, steep=3) and float(t.at(t.D, e[0], e[1])) < 330
        if ok and run is None:
            run = a
        elif not ok and run is not None:
            if a > 1e8 or a - run > 50:
                b = min(a, reach) - 6
                f, g = p + d * run, p + d * b
                t.o["streets"].append([round(float(f[0]), 1), round(float(f[1]), 1), round(float(g[0]), 1), round(float(g[1]), 1), w])
            run = None


# ---- the harbour town

def shoreline(t, want):
    """The shore's point nearest to `want`, the way out to sea, and the waterline's points (every ~4 m) round it."""
    if t.sea:
        s = np.array(t.sea["shore"], float)
        l = np.r_[0, np.cumsum(np.hypot(*np.diff(s, axis=0).T))]
        q = np.arange(0, l[-1], 4.0)
        s = np.stack([np.interp(q, l, s[:, 0]), np.interp(q, l, s[:, 1])], 1)
        out = np.array(t.sea["out"], float)
        lev = float(t.sea["level"])
    else:                                                   # no sea yet: the nearest lake will do
        w = max(t.lakes, key=lambda w: len(w["poly"])) if t.lakes else None
        if w is None:
            return None
        s = np.array(w["poly"], float)
        c = s.mean(0)
        k = np.argmin(np.hypot(*(s - want).T))
        out = (c - s[k]) / np.hypot(*(c - s[k]))
        lev = float(w["level"])
    k = int(np.argmin(np.hypot(*(s - want).T)))
    return s, k, out, lev


def harbour(t):
    o = t.o
    o["light"] = "dusk"
    r = t.road
    start_line(t, "steel", 12, 9, 18.0)
    marked_stands(t, "steel", 9)
    t.leave()
    t.screen(-80, 1.0, 9.0) or t.screen(-80, -1.0, 9.0)
    q = t.spot("mark:harbour")
    if q:
        c = np.array([q[0]["x"], q[0]["z"]])
    else:
        n = np.argmin([np.abs(t.at(t.wet, r.px, r.pz)).sum()])
        c = np.array([r.px.mean(), r.pz.mean()])
    sh = shoreline(t, c)
    if sh is None:
        return plan(t, (60, 150, 320), 0.6)
    line, k, out, lev = sh
    marina(t, line, k, out, lev)
    # the church and the grand hotel first, then the houses round them
    base = line[k]
    for name, w, d in (("church", 17.0, 34.0), ("hotel", 64.0, 20.0)):
        p = t.spot("mark:" + name)
        at = None
        if p:
            at, yaw = (p[0]["x"], p[0]["z"]), p[0]["yaw"]
        else:
            for dist in (70, 110, 150, 200, 260):
                for a in np.linspace(-1.2, 1.2, 13):
                    di = -out * np.cos(a) + np.array([-out[1], out[0]]) * np.sin(a)
                    e = base + di * dist
                    yaw = float(np.arctan2(out[0], out[1]))
                    if at is None and t.free(e[0], e[1], yaw, w, d, off=12, steep=9):
                        at = (float(e[0]), float(e[1]))
        if at:
            y = float(t.h(*np.array(t.rect(at[0], at[1], yaw, w, d)).T).max())
            low = float(t.h(*np.array(t.rect(at[0], at[1], yaw, w, d)).T).min())
            o[name] = dict(x=round(at[0], 2), z=round(at[1], 2), y=round(y, 2), low=round(low, 2), yaw=round(float(yaw), 4))
            if name == "hotel":
                t.houses.append((t.rect(at[0], at[1], yaw, w, d), 7, "belle_grand", dict(roof="mansard", gf="cafe")))
            t.take(at[0], at[1], yaw, w + 5, d + 5)
            t.area(at[0], at[1], max(w, d) * .55)
    L = r.count * r.seg_len
    town_r = 520.0
    shore = line[::3]
    inside = lambda p: np.hypot(*(p - base)) < town_r and np.hypot(*(shore - p).T).min() > 58
    pastel = ["harbour"] * 6 + ["belle_grand", "riviera"]
    for side in (1.0, -1.0):
        rowhouses(t, side, 10.5, 0, L, (3, 5), pastel, (9, 17), (10, 14), 0.16, inside)
        paved(t, side, 4.6, 10.4, 14.0)
    # rows along the slope, one over the other
    u = np.array([-out[1], out[0]])
    yaw = float(np.arctan2(out[0], out[1]))
    for row in range(1, 40):
        d0 = 14 + row * 17.5 + (row // 2) * 5.5
        if d0 > town_r + 80:
            break
        a = -town_r
        while a < town_r:
            w = t.rng.uniform(8, 15)
            d = t.rng.uniform(9.5, 13)
            # each row follows the shore a little: its distance is counted from the waterline there
            p = base + u * (a + w / 2)
            j = int(np.argmin(np.abs((line - p) @ u) + np.maximum(0, np.abs((line - base) @ out) - 260) * 10))
            e = p + out * ((line[j] - p) @ out * np.exp(-row / 14.0) - d0 + t.rng.uniform(-.8, .8))
            dist = np.hypot(*(e - base))
            keep = 1.0 if dist < 330 else max(0.0, 1 - (dist - 330) / 230)
            tilt = yaw + 0.06 * np.sin(a * .021 + row)
            if t.rng.random() > keep * .95:
                a += w
                continue
            if not (t.free(e[0], e[1], tilt, w, d, off=11, grow=-.6, steep=7.5) and float(t.at(t.D, *e)) < 420):
                a += 2.0                                    # a little on: wall to wall wherever there is room
                continue
            house(t, e, tilt, w, d, (2, 5) if dist < 300 else (2, 3), pastel if dist < 260 else ["harbour", "harbour", "villa"])
            a += w + (t.rng.uniform(4, 9) if t.rng.random() < .17 else 0.1)
    # lamps, benches, tubs with palms along the promenade
    by_water = lambda p: np.hypot(*(shore - p).T).min() < 48 and np.hypot(*(p - base)) < 380
    for side in (1.0, -1.0):                                # the quay is paved from the road to the water
        for q in range(8):
            paved(t, side, 4.6 + q * 6, 10.6 + q * 6, where=by_water)
        k0 = 0
        while k0 < r.count:                                 # cars side by side along the road, in groups
            p = t.edge(k0, side, 9.5)
            yw = float(np.arctan2(r.nx[k0], r.nz[k0])) + 0.12 * side
            if t.rng.random() < .72 and by_water(p) and t.bend[k0] < .02 and t.free(p[0], p[1], yw, 2.2, 5, off=5, grow=0, steep=1.2):
                o["parked"].append([round(float(p[0]), 2), round(float(p[1]), 2), round(yw + (np.pi if t.rng.random() < .3 else 0), 3)])
            k0 += max(1, int(round(3.0 / r.seg_len))) if t.rng.random() < .93 else int(24 / r.seg_len)
    promenade(t, line, k, out, lev, 340)
    ground(t, .16, 8.0)
    plan(t, (70, 170, 330), 0.55)


def promenade(t, line, k, out, lev, reach):
    o = t.o
    last = -99.0
    l = 0.0
    n = 0
    for j in range(max(0, k - int(reach / 4)), min(len(line) - 1, k + int(reach / 4))):
        l += float(np.hypot(*(line[j + 1] - line[j])))
        if l - last < 13:
            continue
        p = line[j] - out * 7.0
        if float(t.at(t.D, *p)) < 3.4 or not t.free(p[0], p[1], 0, 1, 1, off=3.2, grow=0, steep=9):
            continue
        last = l
        y = float(t.h(*p))
        yaw = float(np.arctan2(out[0], out[1]))
        o["lamps"].append([round(p[0], 2), round(p[1], 2), round(y, 2), round(yaw, 3)])
        for q, kind in ((4.2, "bench"), (8.4, "tub")):
            e = p + np.array([-out[1], out[0]]) * q
            if float(t.at(t.D, *e)) > 3.4 and t.free(e[0], e[1], 0, 1, 1, off=3.2, grow=0):
                o["props"].append([kind, round(e[0], 2), round(e[1], 2), round(float(t.h(*e)), 2), round(yaw, 3)])
        if t.rng.random() < .75:
            e = p + out * t.rng.uniform(1, 4) + np.array([-out[1], out[0]]) * t.rng.uniform(-5, 5)
            if float(t.at(t.D, *e)) > 4 and float(t.at(t.wet, *e)) < .2:
                o["people"].append([round(e[0], 2), round(float(t.h(*e)), 2), round(e[1], 2), round(yaw + float(t.rng.uniform(-1, 1)), 2), "fan"])
        n += 1
    return n


def marina(t, line, k, out, lev):
    """Jetties out from the quay with boats on both sides, a breakwater round them with a light at its head."""
    o = t.o
    u = np.array([-out[1], out[0]])
    base = line[k]
    yaw = float(np.arctan2(out[0], out[1]))
    o["level"] = lev
    o["jetties"] = []
    wet = lambda p: float(t.at(t.wet, *p)) > .5 and float(t.at(t.D, *p)) > 9 or not (t.g.x0 < p[0] < t.g.x0 + t.g.nx * 4 and t.g.z0 < p[1] < t.g.z0 + t.g.nz * 4)
    yachts = ["sail14", "sail14", "sail14", "open12", "open12", "fly18", "sail14"]
    size = dict(sail14=(14, 5.2), open12=(12, 3.9), fly18=(18, 6.2), cruiser28=(28, 7.8))
    turn = lambda v: round(float(np.degrees(np.arctan2(-v[1], v[0]))), 1)      # (the boats' bow is their +x)
    for q in range(-4, 5):
        c = base + u * q * 40.0
        j = int(np.argmin(np.hypot(*(line - c).T)))
        a = line[j] - out * 2.0
        long = 0.0
        while long < 92 and wet(a + out * (long + 12)):
            long += 4.0
        if long < 24:
            continue
        o["jetties"].append([round(float(a[0]), 2), round(float(a[1]), 2), round(yaw, 4), round(long + 6, 1), 2.6])
        for sd in (-1, 1):
            m = 12.0
            while m < long - 3:
                kind = str(t.rng.choice(yachts))
                l, w = size[kind]
                if t.rng.random() < .86:
                    p = a + out * (m + w / 2) + u * sd * 2.0
                    if wet(p) and wet(p + u * sd * l):
                        o["boats"].append([kind, round(float(p[0]), 2), round(float(p[1]), 2), turn(u * sd), int(t.rng.integers(0, 9))])
                m += w + 1.2
        e = a + out * (long + 6)
        if q % 3 == 1 and wet(e + out * 28):                # a big one across the jetty's head
            o["boats"].append(["cruiser28", round(float(e[0] - u[0] * 13), 2), round(float(e[1] - u[1] * 13), 2), turn(u), int(t.rng.integers(0, 9))])
    # the breakwater: from the shore out, then along, a green and a red light
    a = base + u * 205
    j = int(np.argmin(np.hypot(*(line - a).T)))
    pts = [line[j] - out * 6, line[j] + out * 80, line[j] + out * 128 - u * 40, line[j] + out * 140 - u * 215]
    o["mole"] = dict(pts=[[round(float(p[0]), 2), round(float(p[1]), 2)] for p in pts], y=round(lev + 2.6, 2), low=round(lev - 5.0, 2))
    for q in range(4):                                      # a few at anchor outside
        p = base + out * t.rng.uniform(210, 330) + u * t.rng.uniform(-260, 220)
        if wet(p):
            o["boats"].append([["ketch", "sail36", "super60", "sail14"][q], round(float(p[0]), 2), round(float(p[1]), 2), round(float(t.rng.uniform(0, 360)), 1), int(t.rng.integers(0, 9))])


# ---- the seaside resort

def resort(t):
    o = t.o
    r = t.road
    marked_stands(t, "scaffold", 9, 3)
    t.stand(30, 1.0, "scaffold", 9) or t.stand(30, -1.0, "scaffold", 9)
    f = getattr(r, "finish_idx", None)
    end = float(r.s(f)) if f is not None and f > 0 else (r.count - 40) * r.seg_len
    t.stand(end - 40, 1.0, "steel", 9, tint=1) or t.stand(end - 40, -1.0, "steel", 9, tint=1)
    t.screen(end - 110, 1.0, 9.0) or t.screen(end - 110, -1.0, 9.0)
    # the funfair
    q = t.spot("mark:funfair")
    if q:
        c, yaw = np.array([q[0]["x"], q[0]["z"]]), q[0]["yaw"]
    else:
        c, yaw = None, 0.0
        for m in np.arange(300, end, 60):
            for side in (1.0, -1.0):
                i = t.i(m)
                e = t.edge(i, side, 78)
                if c is None and t.free(e[0], e[1], 0, 110, 110, off=16, steep=9):
                    c, yaw = e, float(np.arctan2(-r.nx[i] * side, -r.nz[i] * side))
    if c is not None:
        c = fair(t, c, yaw)
        i = int(np.argmin(np.hypot(r.px - c[0], r.pz - c[1])))
        e = np.array([r.px[i], r.pz[i]])
        for u in (-34, 0, 34):                              # nothing tall between it and the road, nor in the way of those who come along
            w = np.array([r.tx[i], r.tz[i]]) * u
            t.block([c + w, e + w], 26)
            t.area(*(c * .35 + e * .65 + w), 15)
    t.leave()
    # the pier, out from the shore
    q = t.spot("mark:pier")
    w = np.array([q[0]["x"], q[0]["z"]]) if q else (c if c is not None else np.array([r.px.mean(), r.pz.mean()]))
    sh = shoreline(t, w)
    if sh is not None:
        line, k, out, lev = sh
        a = line[k] - out * 26.0
        while float(t.at(t.D, *a)) < 5.5 and float(t.at(t.D, *(a + out * 2))) >= float(t.at(t.D, *a)):
            a = a + out * 2
        top = max(lev + 5.2, float(t.h(*a)) + 0.5)
        o["pier"] = dict(x=round(float(a[0]), 2), z=round(float(a[1]), 2), y=round(top, 2), yaw=round(float(np.arctan2(out[0], out[1])), 4), long=230.0 if t.sea else 110.0, half=5.0, level=lev)
        t.block([a, a + out * 240], 14)
        for m in range(0, 230, 14):
            t.area(*(a + out * m), 15 if m > 170 else 9)
        for m in range(60):
            e = a + out * t.rng.uniform(5, 170 if t.sea else 70) + np.array([-out[1], out[0]]) * t.rng.uniform(-4.2, 4.2)
            o["people"].append([round(e[0], 2), round(top, 2), round(e[1], 2), round(float(t.rng.uniform(0, 6.28)), 2), "talk" if m % 3 else "fan"])
        o["level"] = lev
        promenade(t, line, k, out, lev, 700)
    # hotels behind the front: on the side away from the sea, big white slabs with balconies
    side = 1.0
    if t.sea:
        out = np.array(t.sea["out"], float)
        side = 1.0 if (r.nx.mean() * out[0] + r.nz.mean() * out[1]) < 0 else -1.0
    for sd in (side, -side):
        s = 40.0
        while s < end:
            w, d = t.rng.uniform(26, 58), t.rng.uniform(15, 19)
            i = t.i(s)
            sea_way = 1.0
            if t.sea:
                sea_way = (r.nx[i] * sd * out[0] + r.nz[i] * sd * out[1])
            if sea_way < .35 or not t.sea and sd == side:
                p, yaw, _, top, nn = t.beside(int(i - w / 4), int(i + w / 4), sd, t.rng.uniform(16, 30), d)
                e = p + nn * d / 2
                if t.free(e[0], e[1], yaw, w, d, off=13, steep=8):
                    house(t, e, yaw, w, d, (4, 8), ["riviera", "riviera", "riviera", "belle_grand"], 1.0)
                    t.area(e[0], e[1], w * .5)
            s += w + t.rng.uniform(8, 46)
        for k in range(3):                                  # smaller houses behind them
            rowhouses(t, sd, 58 + k * 24, 0, end, (2, 4), ["villa", "harbour", "low", "villa"], (10, 18), (9, 13), .6,
                      (lambda p: t.rng.random() < .5) if not t.sea else (lambda p: t.rng.random() < .6 and float(t.h(*p)) > t.sea["level"] + 2.2 and
                                                                                 min(np.hypot(*(np.array(t.sea["shore"], float) - p).T)) > 70))
    for sd in (side, -side):
        paved(t, sd, 5.0, 14.6, 42.0, .4)
    ground(t, .10, 9.0)
    plan(t, (75, 170, 330), 0.5)


def fair(t, c, yaw):
    """Rides round an open middle: the wheel at the back, the coaster along one side, small things and booths towards the road."""
    o = t.o
    n = np.array([np.sin(yaw), np.cos(yaw)])                # towards the road
    u = np.array([np.cos(yaw), -np.sin(yaw)])
    d = float(t.at(t.D, *c))                                # the front row of booths stands 10 m behind the barrier: the rides are to be seen from the road
    c = c + n * max(0.0, d - 50.0)
    at = lambda a, b: c + u * a + n * b
    y = lambda p: round(float(t.h(*p)), 2)
    f = dict(yaw=round(float(yaw), 4))
    def ok(a, b, r):
        p = at(a, b)
        return t.free(p[0], p[1], yaw, r * 2, r * 2, off=6, steep=12)
    def put(name, a, b, r, **more):
        for da, db in ((0, 0), (0, -8), (8, 0), (-8, 0), (0, -16), (14, -8), (-14, -8)):
            if ok(a + da, b + db, r):
                p = at(a + da, b + db)
                f[name] = dict(x=round(p[0], 2), z=round(p[1], 2), y=y(p), r=r, **more)
                t.take(p[0], p[1], yaw, r * 2, r * 2)
                t.area(p[0], p[1], r + 2)
                return True
        return False
    i = int(np.argmin(np.hypot(t.road.px - c[0], t.road.pz - c[1])))   # the wheel looks half to the road, half to those who come along it
    come = np.array([-t.road.tx[i], -t.road.tz[i]])
    face = n * .55 + come * .85
    turn = float(np.arctan2(face[0], face[1]))
    put("wheel", -30, 4, 24.0, high=33.0, yaw=round(turn, 4)) or put("wheel", -30, 0, 20.0, high=27.0, yaw=round(turn, 4))
    put("carousel", 6, 22, 8.0)
    put("swing", 28, 14, 11.0)
    put("drop", 48, 24, 5.0)
    # the coaster: a closed course in a field 96 x 44 m behind the middle
    best = None
    for a, b, sw in ((12, -26, 0), (20, -34, 0), (0, -50, 0), (34, -20, 1), (40, -40, 0), (-10, -62, 0), (20, -30, 0)):
        p = at(a, b)
        for q, w, d in ((sw, 92, 40), (sw, 74, 34)):
            if best is None and t.free(p[0], p[1], yaw + q * np.pi / 2, w, d, off=6, steep=14):
                best = (p, yaw + q * np.pi / 2, w, d)
    if best:
        p, yw, w, d = best
        cu, cn = np.array([np.cos(yw), -np.sin(yw)]), np.array([np.sin(yw), np.cos(yw)])
        ctl = [(-.44, .10, 3.2), (-.46, -.30, 3.4), (-.30, -.46, 7), (-.02, -.46, 20), (.16, -.46, 24.5), (.30, -.44, 22), (.43, -.32, 9), (.46, -.05, 4.2), (.42, .25, 11), (.26, .43, 15.5),
               (.05, .40, 6), (-.08, .16, 4.4), (.08, -.08, 9), (.24, -.16, 6.2), (.16, -.30, 4.6), (-.08, -.26, 9.5), (-.22, -.10, 5.4), (-.14, .22, 8.2), (-.26, .44, 5.2), (-.40, .34, 3.6)]
        ctl = [(a, b, h * (d / 40) ** .5) for a, b, h in ctl]
        lo = float(t.h(*np.array(t.rect(p[0], p[1], yw, w, d)).T).max())
        f["coaster"] = dict(y=round(lo, 2), pts=[[round(float(q[0]), 2), round(lo + h, 2), round(float(q[1]), 2)] for a, b, h in ctl for q in [p + cu * a * w + cn * b * d]],
                            feet=round(float(t.h(*np.array(t.rect(p[0], p[1], yw, w, d)).T).min()) - 1, 2))
        t.take(p[0], p[1], yw, w + 3, d + 3)
        for q in np.linspace(-.4, .4, 5):
            e = p + cu * q * w
            t.area(e[0], e[1], d * .56)
    f["booths"] = []
    for a in range(-46, 50, 9):
        for b, turn in ((36, 0.0), (7, 0.0), (-8, 0.0)):
            p = at(a, b)
            if t.rng.random() < .9 and t.free(p[0], p[1], yaw, 6.5, 4, off=5):
                f["booths"].append([round(p[0], 2), round(p[1], 2), y(p), round(float(yaw + turn + t.rng.uniform(-.06, .06)), 3), int(t.rng.integers(0, 99))])
                t.take(p[0], p[1], yaw, 7.5, 5)
                t.area(p[0], p[1], 5)
    for m in range(420):
        p = at(t.rng.uniform(-52, 56), 44 - 56 * t.rng.random() ** 1.5)
        if t.free(p[0], p[1], 0, .6, .6, off=5, grow=0):
            o["people"].append([round(p[0], 2), y(p), round(p[1], 2), round(float(t.rng.uniform(0, 6.28)), 2), "talk" if m % 4 else "fan"])
    t.area(c[0], c[1], 44)
    o["fair"] = f
    return c


# ---- the ground between the houses

def ground(t, gardens, reach, all_=False):
    """.land/<id>.paved.npy, for look.py and plants.py: what the ground between the houses is, every grid point: 1 paving, 2 asphalt, 3 lawn
    (0: as the land is). reach: m round every house; gardens: share of the yards that stay green; all_: paved everywhere up to 380 m from the road."""
    k = 2
    pic = Image.new("L", (t.g.nx * k, t.g.nz * k), 0)
    d = ImageDraw.Draw(pic)
    q = lambda p: ((p[0] - t.g.x0) / t.g.step * k, (p[1] - t.g.z0) / t.g.step * k)
    for c in [h[0] for h in t.houses] + [t.rect(w[0], w[1], w[3], w[4], w[5]) for w in t.o["towers"]]:
        d.polygon([q(p) for p in c], fill=1)
    fair_ = t.o.get("fair", {})
    for v in list(fair_.values()):
        if isinstance(v, dict) and "r" in v:
            d.polygon([q(p) for p in t.rect(v["x"], v["z"], fair_["yaw"], v["r"] * 2, v["r"] * 2)], fill=1)
    for b in fair_.get("booths", []):
        d.polygon([q(p) for p in t.rect(b[0], b[1], b[3], 6, 5)], fill=1)
    if "coaster" in fair_:
        d.polygon([q((p[0], p[2])) for p in fair_["coaster"]["pts"]], fill=1)
    m = t.g.step / k
    built = np.asarray(pic) > 0
    far = ndimage.distance_transform_edt(~built) * m
    fill = 9.0                                              # yards narrower than this between two houses are closed
    near = ndimage.distance_transform_edt(far < reach + fill) * m > fill
    near |= far < reach
    code = np.where(near, 1, 0).astype(np.uint8)
    code = np.stack([code[a::k, b::k] for a in range(k) for b in range(k)]).max(0)
    if all_:
        code[(t.D < 380) & (t.D > 4)] = 1
    if gardens:                                             # the odd garden among them, away from the road
        n = ndimage.gaussian_filter(t.rng.random(code.shape), 2.2)
        n = (n - n.mean()) / n.std()
        far = far[::k, ::k][:code.shape[0], :code.shape[1]]
        code[(n > np.interp(1 - gardens, [0, .5, .7, .85, 1], [-3, 0, .52, 1.04, 3])) & (t.D > 14) & (far > 3)] = 0
    pic = Image.fromarray(code)
    d = ImageDraw.Draw(pic)
    q = lambda p: ((p[0] - t.g.x0) / t.g.step, (p[1] - t.g.z0) / t.g.step)
    for x0, z0, x1, z1, w in t.o["streets"]:
        d.line([q((x0, z0)), q((x1, z1))], fill=2 if all_ else 1, width=max(1, int(round(w / t.g.step))))
    for x, z, a, b, yaw in t.o["parks"]:
        d.polygon([q(p) for p in t.rect(x, z, yaw, b, a)], fill=3)
    code = np.array(pic)
    code[(t.wet > .3) | (t.D < 2.0)] = 0
    if t.sea:
        code[t.g.h < t.sea["level"] + 1.2] = 0
    np.save(lib.work(t.id, "paved.npy"), code)


# ---- the houses' plan, by Monaco's planner

def plan(t, reach, street):
    if not t.houses:
        return
    d = os.path.join(lib.ROOT, ".land", "town", t.id)
    os.makedirs(d, exist_ok=True)
    r = t.road
    pts = [[float(r.px[i]), float(r.pz[i]), float(r.py[i]), 0.0, float(r.hw[i] * 2)] for i in range(0, r.count, 3)]
    if not r.closed:
        pts = pts + pts[-2:0:-1]
    b, sets = [], {}
    for k, (c, f, kind, *more) in enumerate(t.houses):
        i = "h%05d" % k
        b.append(dict(id=i, ring=[[round(float(p[0]), 2), round(float(p[1]), 2)] for p in c], floors=f, d=0.0))
        sets[i] = dict(kind=kind, floors=f, **(more[0] if more else {}))
    lib.write(os.path.join(d, "buildings.json"), dict(buildings=b))
    lib.write(os.path.join(d, "road.json"), dict(points=pts))
    lib.write(os.path.join(d, "city_rules.json"), dict(sea=-1e9, reach=list(reach), skip=[], names={}, modern_ids=[], set=sets, zones=[dict(
        name="town", poly=[[-1e5, -1e5], [1e5, -1e5], [1e5, 1e5], [-1e5, 1e5]], floors=[3, 6], plus=0, mix={"belle_town": 1}, street=street)]))
    for f in ("ground.json", "ground.bin"):
        shutil.copy(lib.site(t.id, f), os.path.join(d, f))
    shutil.copy(os.path.join(lib.ROOT, "data", "sites", "city_kinds.json"), os.path.join(d, "..", "city_kinds.json"))
    q = subprocess.run([sys.executable, os.path.join(lib.ROOT, "tools", "real", "city", "plan.py"), d], capture_output=True, text=True)
    if q.returncode:
        raise RuntimeError(q.stderr[-2000:])
    for f in ("city.bin", "city.json"):
        shutil.copy(os.path.join(d, f), lib.site(t.id, f))


def build(tid):
    t = Town(tid)
    for f in (lib.site(tid, "city.bin"), lib.site(tid, "city.json"), lib.work(tid, "paved.npy")):
        if os.path.exists(f):
            os.remove(f)
    what = THEME.get(getattr(t.road, "theme", ""), None)
    if what is None:
        return "nothing"
    globals()[what](t)
    t.o["built"] = t.o.get("built", []) + [[round(float(v), 1) for v in np.mean(c, 0)] + [round(float(np.hypot(*(np.array(c[a]) - np.array(c[b])))) / 2, 1) for a, b in ((0, 1), (1, 2))] +
                    [round(float(np.arctan2(c[0][1] - c[1][1], c[1][0] - c[0][0])), 3)] for c, *_ in t.houses] + [[w[0], w[1], w[4] / 2, w[5] / 2, w[3]] for w in t.o["towers"]]
    lib.write(lib.site(tid, "town.json"), t.o)
    return "%s: %d stands, %d houses, %d towers, %d ways, %d areas" % (what, len(t.o["stands"]), len(t.houses), len(t.o["towers"]), len(t.o["ways"]), len(t.o["areas"]))


if __name__ == "__main__":
    import time
    for a in sys.argv[1:]:
        q = time.time()
        print(a, build(a), "%.1f s" % (time.time() - q))

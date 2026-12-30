"""sheet.py (v8.2): the roads from above, for judging a layout: height as colour, 100 m squares, surfaces, jumps; and their numbers.

  /opt/bpyenv/bin/python tools/land/sheet.py [track ...] [json=/tmp/draft.json] [out=/tmp/roads.png] [land=1] [cols=4] [size=520]

Reads data/tracks.json or a draft of it (tools/gen_tracks.gd -- --tracks=a,b --out=...); land=1 draws data/sites/<id>/ground.bin with
hills' shadows, the spots, the woods and the water under the road.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib  # noqa: E402

SURF = {"asphalt": (40, 40, 44), "dirt": (150, 95, 45), "snow": (250, 250, 255), "gravel": (165, 160, 150), "sand": (235, 200, 120),
        "ice": (120, 215, 245), "mud": (95, 60, 35)}


class Way:
    """a track's middle line from its control points, every 2 m"""

    def __init__(self, d):
        self.d = d
        p = np.array([[q[0], q[1], q[2]] for q in d["points"]], dtype=float)
        self.closed = d["type"] != "sprint"
        w = np.array([q[4] if len(q) > 4 else d["width"] for q in d["points"]], dtype=float)
        n = len(p)
        if self.closed:
            p, w = np.vstack([p, p[:1]]), np.append(w, w[:1])
        c = np.append(0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T)))
        self.length = c[-1]
        s = np.arange(0, c[-1], 2.0)
        self.s, self.x, self.z, self.y, self.w = s, np.interp(s, c, p[:, 0]), np.interp(s, c, p[:, 1]), np.interp(s, c, p[:, 2]), np.interp(s, c, w)
        self.surface = np.array(["asphalt"] * len(s), dtype=object)
        for kind, a, b in d.get("surfaces", []):
            sa, sb = (np.interp(v, np.arange(len(c)), c) for v in (a, b))
            self.surface[(s >= sa) & (s < sb) if sa <= sb else (s >= sa) | (s < sb)] = kind
        self.cps = [c[min(int(k), n - 1)] for k in d["checkpoints"]]
        g = 5
        x, z = (np.pad(v, g, mode="wrap") for v in (self.x, self.z)) if self.closed else (np.pad(v, g, mode="reflect", reflect_type="odd") for v in (self.x, self.z))
        yaw = np.unwrap(np.arctan2(x[g:] - x[:-g], z[g:] - z[:-g]))
        self.k = np.append(np.diff(yaw), 0)[:len(s)]
        self.k = (yaw[g:] - yaw[:-g])[:len(s)] / (2.0 * g)
        self.grade = np.gradient(self.y, 2.0)

    def corners(self):
        """[(s, degrees, + left, tightest radius)] of every bend of 12 degrees or more"""
        out, i, k = [], 0, self.k
        turning = np.abs(k) > 1 / 700.0
        while i < len(k):
            if not turning[i]:
                i += 1
                continue
            j = i
            while j < len(k) and turning[j] and np.sign(k[j]) == np.sign(k[i]):
                j += 1
            deg = np.degrees(k[i:j].sum() * 2.0)
            if abs(deg) >= 12:
                out.append((self.s[(i + j) // 2], deg, 1 / np.abs(k[i:j]).max()))
            i = j
        return out

    def numbers(self):
        d = self.d
        race = self.length if self.closed else self.length - d["runOff"] - d["startAt"]
        up = np.clip(np.diff(self.y), 0, None).sum()
        c = self.corners()
        share = {k: (self.surface == k).mean() for k in sorted(set(self.surface))}
        near = lambda a, b: sum(1 for q in c if a <= q[2] < b)  # noqa: E731
        return "%-16s %.2f km  %3.0f..%3.0f m  up %3.0f m  max %+.0f/%+.0f %%  corners %2d (r <30: %d, <60: %d, <110: %d, wider: %d)  straight %2.0f %%  %s" % (
            d["id"], race / 1000, self.y.min(), self.y.max(), up, self.grade.max() * 100, self.grade.min() * 100, len(c), near(0, 30), near(30, 60), near(60, 110),
            near(110, 9999), (np.abs(self.k) < 1 / 700).mean() * 100, " ".join("%s %.0f%%" % (k, v * 100) for k, v in share.items()))


def ramp(t):
    """low green - yellow - brown - white"""
    t = np.clip(t, 0, 1)
    ks = np.array([[60, 120, 70], [150, 175, 90], [205, 175, 105], [165, 115, 80], [200, 190, 190], [250, 250, 255]], dtype=float)
    f = t * (len(ks) - 1)
    i = np.minimum(f.astype(int), len(ks) - 2)
    return ks[i] + (ks[i + 1] - ks[i]) * (f - i)[..., None]


def shade(g, h=None):
    h = g.h if h is None else h
    gz, gx = np.gradient(h.astype(float), g.step)
    n = np.stack([-gx, -gz, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.clip(n @ (np.array([-0.55, -0.55, 0.63])), 0, 1)


def picture(w, size, land):
    m = 60.0
    x0, x1, z0, z1 = w.x.min() - m, w.x.max() + m, w.z.min() - m, w.z.max() + m
    g = None
    if land and os.path.exists(lib.site(w.d["id"], "ground.json")):
        g = lib.Ground.load(w.d["id"])
        x0, x1, z0, z1 = g.x0, g.x0 + (g.nx - 1) * g.step, g.z0, g.z0 + (g.nz - 1) * g.step
    sc = size / max(x1 - x0, z1 - z0)
    W, H = int((x1 - x0) * sc), int((z1 - z0) * sc)
    im = Image.new("RGB", (size, size), (28, 30, 34))
    if g is not None:
        t = (g.h - np.percentile(g.h, 1)) / max(np.ptp(g.h), 1)
        c = ramp(t)
        cov = np.asarray(Image.open(lib.site(w.d["id"], "cover.png")), dtype=float) / 255
        c = c * (1 - 0.45 * cov[..., :1]) + np.array([20, 60, 25]) * 0.45 * cov[..., :1]
        c = c * (1 - 0.5 * cov[..., 1:2]) + np.array([130, 125, 120]) * 0.5 * cov[..., 1:2]
        c = c * (1 - cov[..., 2:3] * 0.8) + np.array([50, 100, 170]) * cov[..., 2:3] * 0.8
        c = c * (0.35 + 0.9 * shade(g)[..., None])
        a = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((W, H), Image.LANCZOS)
        im.paste(a, (0, 0))
    dr = ImageDraw.Draw(im)
    P = lambda x, z: ((x - x0) * sc, (z - z0) * sc)  # noqa: E731
    if g is None:
        for v in range(int(x0 // 100) * 100, int(x1) + 100, 100):
            dr.line([P(v, z0), P(v, z1)], fill=(70, 72, 78) if v == 0 else (45, 47, 52))
            dr.text(P(v, z0), str(v), fill=(110, 112, 118))
        for v in range(int(z0 // 100) * 100, int(z1) + 100, 100):
            dr.line([P(x0, v), P(x1, v)], fill=(70, 72, 78) if v == 0 else (45, 47, 52))
            dr.text(P(x0, v), str(v), fill=(110, 112, 118))
    col = ramp((w.y - w.y.min()) / max(np.ptp(w.y), 8.0)).astype(int)
    pts = [P(a, b) for a, b in zip(w.x, w.z)]
    r0, r1 = max(2.0, 9 * sc), max(1.2, 5.5 * sc)
    for i, (a, b) in enumerate(pts):
        dr.ellipse([a - r0, b - r0, a + r0, b + r0], fill=SURF[w.surface[i]])
    for i, (a, b) in enumerate(pts):
        dr.ellipse([a - r1, b - r1, a + r1, b + r1], fill=tuple(col[i]) if g is None else SURF[w.surface[i]])
    for i in range(1, len(w.s) - 1):
        if w.grade[i] > 0.12:
            a, b = pts[i]
            dr.ellipse([a - 3, b - 3, a + 3, b + 3], fill=(255, 60, 40))
    for s in range(200, int(w.length), 200):
        i = min(int(s / 2), len(pts) - 1)
        dr.text((pts[i][0] + 5, pts[i][1] - 5), "%d:%.0f" % (s, w.y[i]) if size > 600 else str(s), fill=(230, 230, 120))
    marks = [(0 if w.closed else 36, (0, 255, 0))] + ([] if w.closed else [(w.length - 250, (255, 0, 0))])
    for s, c2 in marks:
        a, b = pts[int(s / 2)]
        dr.ellipse([a - 5, b - 5, a + 5, b + 5], fill=c2)
    if g is not None:
        for s in lib.read(lib.site(w.d["id"], "spots.json"), []):
            a, b = P(s["x"], s["z"])
            q = s["r"] * sc
            dr.ellipse([a - q, b - q, a + q, b + q], outline=(255, 90, 220), width=2)
            dr.text((a + q, b - 5), s["kind"], fill=(255, 170, 240))
    dr.text((6, size - 14), "%s  %.2f km  %.0f..%.0f m" % (w.d["id"], w.length / 1000, w.y.min(), w.y.max()), fill=(255, 255, 255))
    return im


def main():
    kv = dict(a.split("=", 1) for a in sys.argv[1:] if "=" in a)
    ids = [a for a in sys.argv[1:] if "=" not in a]
    defs = [d for d in json.load(open(kv.get("json", os.path.join(lib.ROOT, "data", "tracks.json")))) if (d["id"] in ids if ids else d["id"] in lib.WILD)]
    size, cols = int(kv.get("size", 520)), min(int(kv.get("cols", 4)), len(defs))
    rows = -(-len(defs) // cols)
    sheet = Image.new("RGB", (cols * size, rows * size))
    for k, d in enumerate(defs):
        w = Way(d)
        print(w.numbers())
        if "corners" in kv:
            print("   " + "  ".join("%.0f:%s%.0f r%.0f" % (s, "L" if a > 0 else "R", abs(a), r) for s, a, r in w.corners()))
        sheet.paste(picture(w, size, "land" in kv), (k % cols * size, k // cols * size))
    sheet.save(kv.get("out", "/tmp/roads.png"))


if __name__ == "__main__":
    main()

"""wild_leaves.py (v8.2): the texture array of the wild plants (world/wild/plants.gd): bark, branches, leaves, fronds, grass, dead wood.
  python3 tools/real/plants/fetch.py ; python3 tools/real/plants/wild_fetch.py
  /opt/bpyenv/bin/python tools/real/plants/wild_leaves.py [layer ...: only these new] [preview=/tmp/x.jpg]
-> assets/real/models/plants/wild/leaves_albedo.png (RGB, A = cut-out), leaves_normal.png (RGB = normal, OpenGL, A = shade), a 6 x 8
grid of 512 px layers (normals 256), imported as Texture2DArrays. LAYERS is the order; wild_trees.py uses the names.

Every branch is built in 3D out of single leaves, needles and twigs (photographed ones of leaves.py, or drawn here) and
photographed from above with shoot.py, so that leaves lie over each other, turn away and shade each other as on a real branch.
A branch's stem comes in from the middle of the lower edge and points up; fronds and grass stand in halves of their layer."""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import leaves as old  # noqa: E402
from shoot import Part, fill, frame, gltf, lin, nz, shoot, srgb, show  # noqa: E402

SRC = "/tmp/plants_src/"
PH = "/tmp/plants/ph/"
OUT = "assets/real/models/plants/wild"
PX = 512
GRID = (6, 8)
LAYERS = ["bark_spruce", "bark_scots", "bark_beech", "bark_birch", "bark_oak", "bark_jungle",
          "bark_dry", "bark_palm", "spruce", "spruce_snow", "larch", "pine",
          "beech", "maple", "oak", "birch", "twigs", "leafy",
          "dark", "scrub", "juniper", "feather", "frond_date", "frond_fern",
          "banana", "bamboo", "grass", "grass_dry", "heather", "gorse",
          "flowers", "blade", "liana", "wood_a", "wood_b", "wood_c",
          "cypress", "olive", "plane", "fan", "oleander", "bougain",          # (v8.3: wild_crops.py)
          "bark_plane", "hedge", "vine", "grain", "blooms", "flowers2"]


# ---- single leaves --------------------------------------------------------------------------------
def noise(r, h, w, s):
    n = nd.gaussian_filter(r.standard_normal((h, w)), s, mode="wrap")
    return n / max(n.std(), 1e-6)


def drawn(kind, seed=0, col=(.30, .38, .10), edge=(.35, .22, .06), rust=.35):
    """A leaf from its outline: colour (linear), cut-out, normal; stem at the bottom middle, tip at the top. Veins, spots, browner edges."""
    r = np.random.default_rng(seed + 977 * sum(map(ord, kind)))
    H, W, S = 256, 256, 4
    v = np.linspace(0, 1, 90)
    veins = []
    if kind == "maple":
        A = np.radians([0, 7, 13, 18, 26, 33, 40, 47, 55, 60, 67, 80, 90, 103, 115, 135, 160, 180])
        R = np.array([.74, .54, .57, .42, .30, .44, .57, .74, .56, .55, .40, .26, .36, .47, .33, .22, .14, .10])
        R = R * (1 + r.normal(0, .04, R.size))
        c = np.array([.5, .30])
        right = [(c[0] + math.sin(a) * q, c[1] + math.cos(a) * q) for a, q in zip(A, R)]
        left = [(c[0] - math.sin(a) * q * (1 + r.normal(0, .03)), c[1] + math.cos(a) * q) for a, q in zip(A, R)][::-1]
        line = right + left
        for a, q in ((0, .70), (47, .70), (-47, .70), (103, .44), (-103, .44)):
            a = math.radians(a)
            veins.append((c, c + np.array([math.sin(a), math.cos(a)]) * q, 3.2))
            for k in (.35, .55, .72):
                for sg in (-1, 1):
                    p = c + np.array([math.sin(a), math.cos(a)]) * q * k
                    veins.append((p, p + np.array([math.sin(a + sg * .7), math.cos(a + sg * .7)]) * q * .25, 1.4))
        veins.append((np.array([.5, .0]), c, 3.4))
    else:
        w = {"beech": lambda v: .31 * np.sin(np.pi * v ** .82) ** .75 * (1 + .03 * np.cos(v * 50)),
             "birch": lambda v: .36 * np.clip(v / .22, 0, 1) ** .7 * np.clip(1 - (v - .12) / .88, 0, 1) ** .95 * (1 + .09 * (np.modf(v * 13)[0] - .5)),
             "oak": lambda v: .25 * np.clip(v / .66, 0, 1) ** .8 * np.clip((1 - v) / .2, 0, 1) ** .5 * (1 + .42 * np.cos(2 * np.pi * (4.3 * v + .1))) + .02,
             "round": lambda v: .36 * np.sin(np.pi * v ** .9) ** .62,
             "lance": lambda v: .10 * np.sin(np.pi * v ** .75) ** .8,
             "small": lambda v: .24 * np.sin(np.pi * v ** 1.25) ** .8,
             "big": lambda v: .40 * np.clip(v / .16, 0, 1) ** .45 * np.clip(1 - (v - .1) / .9, 0, 1) ** .72}[kind](v)
        q = r.normal(0, .006, v.size)
        line = [(.5 + a + b, y) for a, b, y in zip(w, q, v)] + [(.5 - a + b, y) for a, b, y in zip(w, q, v)][::-1]
        veins.append((np.array([.5, 0]), np.array([.5, .97]), 3.0))
        n = {"beech": 8, "birch": 6, "oak": 6, "round": 6, "lance": 0, "small": 4, "big": 7}[kind]
        for k in range(n):
            y = .10 + .74 * k / n
            for sg in (-1, 1):
                x = float(np.interp(min(y + .13, 1), v, w)) * .92
                veins.append((np.array([.5, y]), np.array([.5 + sg * x, y + .13]), 1.5))
    im = Image.new("L", (W * S, H * S))
    ImageDraw.Draw(im).polygon([(x * W * S, (1 - .02 - y * .96) * H * S) for x, y in line], fill=255)
    dv = Image.new("L", (W * S, H * S))
    d = ImageDraw.Draw(dv)
    for a, b, t in veins:
        d.line([(a[0] * W * S, (.98 - a[1] * .96) * H * S), (b[0] * W * S, (.98 - b[1] * .96) * H * S)], fill=255, width=int(t * S * .8))
    if kind != "maple":
        ImageDraw.Draw(im).line([(.5 * W * S, H * S), (.5 * W * S, .9 * H * S)], fill=255, width=4 * S)
    A = np.asarray(im.resize((W, H), Image.BOX)).astype(np.float32) / 255
    V = np.asarray(dv.resize((W, H), Image.BOX)).astype(np.float32) / 255 * (A > .3)
    n1, n2 = noise(r, H, W, 14), noise(r, H, W, 3)
    col, edge = np.array(col), np.array(edge)
    inner = np.clip(nd.distance_transform_edt(A > .5) / 26, 0, 1)
    m = np.clip((1 - inner) * .55 + n1 * .22, 0, 1)[..., None] * rust * 2
    m = np.clip(m, 0, 1)
    rgb = (col * (1 - m) + edge * m) * (1 + .09 * n1 + .07 * n2)[..., None]
    rgb = rgb * (1 + .55 * V[..., None])
    hgt = nd.gaussian_filter(-V * 1.0 + .10 * n2, 1.0)
    gy, gx = np.gradient(hgt * 2.6)
    N = nz(np.dstack([-gx, gy, np.ones_like(gx)]))
    return dict(d=np.clip(rgb, .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def photo(k, tint=(1, 1, 1), sat=1.0):
    """A photographed leaf or twig of leaves.py's LEAF, cut out and upright; returns the texture and its width / height."""
    old.SRC = SRC
    p, s, t = old.sprite(k)
    L = np.hypot(*(t - s))
    H = 256
    ang = math.atan2(t[0] - s[0], -(t[1] - s[1]))
    scale = H * .96 / L
    # corners: the stem at the bottom middle, the tip at the top middle
    wide = max(p.shape[:2]) * 1.0
    yy, xx = np.mgrid[0:H, 0:H].astype(np.float32)
    X, Y = (xx - H / 2) / scale, (yy - H * .98) / scale
    sx = s[0] + X * math.cos(ang) - Y * math.sin(ang)
    sy = s[1] + X * math.sin(ang) + Y * math.cos(ang)
    q = np.dstack([nd.map_coordinates(p[..., c], [sy, sx], order=1, mode="constant") for c in range(7)])
    A = q[..., 6]
    rgb = q[..., :3] / np.maximum(A, 1e-3)[..., None]
    nor = q[..., 3:6] / np.maximum(A, 1e-3)[..., None]
    c, sn = math.cos(ang), math.sin(ang)
    nx, ny = nor[..., 0] * c - nor[..., 1] * sn, nor[..., 0] * sn + nor[..., 1] * c
    N = nz(np.dstack([nx, ny, np.maximum(nor[..., 2], .2)]))
    rgb = fill(rgb, A, .8)
    lum = (rgb @ np.array([.21, .72, .07]))[..., None]
    rgb = (lum + (rgb - lum) * sat) * np.array(tint)
    del wide
    return dict(d=np.clip(rgb, 0, 1).astype(np.float32), a=A.astype(np.float32), n=(fill(N, A, .8) * .5 + .5).astype(np.float32), alpha=True)


def plain(col):
    return dict(d=np.tile(np.array(col, np.float32), (4, 4, 1)), n=None, alpha=False)


def rod(col, seed=3):
    """bark for thin twigs: streaky"""
    r = np.random.default_rng(seed)
    n = noise(r, 64, 64, (6, 1.2))
    return dict(d=np.clip(np.array(col) * (1 + .22 * n[..., None]), .001, 1).astype(np.float32), n=None, alpha=False)


# ---- a branch in 3D -------------------------------------------------------------------------------
class Sprig:
    """Collects leaves (bent strips with a picture) and twigs (tubes); parts() for shoot()."""

    def __init__(s, seed=0):
        s.r = np.random.default_rng(seed)
        s.q = {}
        s.tex = {}

    def _add(s, key, tex, P, N, UV, I):
        s.tex[key] = tex
        L = s.q.setdefault(key, [[], [], [], [], 0])
        L[0].append(P), L[1].append(N), L[2].append(UV), L[3].append(I + L[4])
        L[4] += len(P)

    def leaf(s, name, tex, base, d, n, length, width=None, tint=0, bend=0., fold=0., seg=3, twist=0.):
        """From `base` along d, facing n; bend: how far it curls down (rad over its length); fold: along the middle."""
        d, base = nz(d), np.asarray(base, float)
        n = nz(np.asarray(n, float) - d * (np.asarray(n, float) @ d))
        w = (width or length) / 2
        P, N, U = [], [], []
        p = base.copy()
        for k in range(seg + 1):
            v = k / seg
            sd = np.cross(d, n)
            for u in (-1, 0, 1):
                P.append(p + sd * u * w + n * abs(u) * w * fold)
                N.append(nz(n - sd * u * fold))
                U.append((.5 + u * .5, 1 - v))
            a = bend / seg
            d2 = d * math.cos(a) - n * math.sin(a)
            n = n * math.cos(a) + d * math.sin(a)
            d = d2
            if twist:
                n = nz(n + np.cross(d, n) * twist / seg)
            p = p + d * length / seg
        I = []
        for k in range(seg):
            for j in (0, 1):
                a = 3 * k + j
                I += [(a, a + 1, a + 3), (a + 1, a + 4, a + 3)]
        t = dict(tex)
        if not np.isscalar(tint):
            t["tint"] = np.asarray(tint, np.float32)
            name = name + str(np.round(tint, 3))
        s._add(name, t, np.array(P), np.array(N), np.array(U), np.array(I))

    def twig(s, pts, r0, r1, tex, name="twig", sides=5):
        pts = np.asarray(pts, float)
        T = np.gradient(pts, axis=0)
        n = len(pts)
        ax = np.array([.3, .2, 1.])
        P, N, U = [], [], []
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
        for i in range(n):
            t = nz(T[i])
            a = nz(np.cross(ax, t))
            b = np.cross(t, a)
            rr = r0 + (r1 - r0) * i / (n - 1)
            for j in range(sides + 1):
                q = 2 * math.pi * j / sides
                d = a * math.cos(q) + b * math.sin(q)
                P.append(pts[i] + d * rr), N.append(d), U.append((j / sides, L[i] * 8))
        I = []
        for i in range(n - 1):
            for j in range(sides):
                a = i * (sides + 1) + j
                I += [(a, a + 1, a + sides + 1), (a + 1, a + sides + 2, a + sides + 1)]
        s._add(name, tex, np.array(P), np.array(N), np.array(U), np.array(I))

    def parts(s):
        return [Part(np.concatenate(L[0]), np.concatenate(L[1]), np.concatenate(L[2]), np.concatenate(L[3]), s.tex[k]) for k, L in s.q.items()]


def curve(r, p, d, length, n=8, wob=.12, pull=(0, 0, 0)):
    """a crooked line from p along d; pull: what bends it, all along"""
    p, d = np.asarray(p, float), nz(d)
    out = [p.copy()]
    for _ in range(n):
        d = nz(d + r.normal(0, wob, 3) * [1, 1, .6] + np.asarray(pull, float) / n)
        p = p + d * length / n
        out.append(p.copy())
    return np.array(out)


def on(pts, f):
    x = np.clip(f, 0, 1) * (len(pts) - 1)
    i = min(int(x), len(pts) - 2)
    return pts[i] * (1 - (x - i)) + pts[i + 1] * (x - i), nz(pts[i + 1] - pts[i])


def rz(d, a):
    c, s = math.cos(a), math.sin(a)
    return np.array([d[0] * c - d[1] * s, d[0] * s + d[1] * c, d[2]])


def tone(r, base, var=.14, hue=.05):
    return np.round(np.array(base) * (1 + r.choice([-1.4, -.7, 0, .7, 1.4]) * var * .7) * (1 + r.choice([-1, 0, 1], 3) * hue), 3)


FRONT = frame((0, 0, 1))


def take(parts, box=(-.5, 0, .5, 1), px=PX, ss=3, ao=14, reach=.12, eye=(0, 0, 1)):
    return shoot(parts, frame(eye) if eye != (0, 0, 1) else FRONT, box, px, ss=ss, ao=ao, reach=reach)


def layer(o, dark=.42):
    """an o of shoot() -> (rgba, normal + shade), sRGB, 0..1; some of the shade goes into the colour"""
    rgb = fill(o.rgb * (1 - dark + dark * o.ao[..., None]), o.a, .5)
    n = fill(o.n, o.a, .5)
    ao = fill(o.ao, o.a, .5)
    return np.dstack([srgb(rgb), o.a]), np.dstack([nz(n) * .5 + .5, ao])


def paste(*halves):
    return tuple(np.concatenate([h[k] for h in halves], 1) for k in (0, 1))


def stack(*halves):
    return tuple(np.concatenate([h[k] for h in halves], 0) for k in (0, 1))


def broad(seed, pics, tints, leaf, twigs=9, per=11, length=.98, spread=1.0, pull=(0, 0, 0), flat=.30, bend=.5, bark=(.10, .075, .05), aspect=1.0,
          petiole=.25, sub=3, side=.62, extra=None, jit=.14, thin=1.0, px=PX, room=1.10, ragged=0.):
    """A leafy branch end 1 x 1 (units of the card): an axis, side twigs in one plane, leaves alternating along them, facing the eye."""
    s = Sprig(seed)
    r = s.r
    axis = curve(r, (0, 0, 0), (r.normal(0, .05), 1, 0), length * .90, 10, .07, pull)
    wood = rod(bark)
    s.twig(axis, .0085 * thin, .003 * thin, wood)
    lines = [(axis, .25)]
    for k in range(twigs):
        f = .06 + .80 * (k + r.uniform(.2, .8)) / twigs
        p, d = on(axis, f)
        sg = 1 if k % 2 else -1
        a = sg * (.95 - .35 * f + r.normal(0, .10)) * spread
        L = length * side * (1 - .55 * abs(f - .3) / .7) * (.85 + .3 * r.random()) * (1 - ragged * r.random() * 1.4)
        q = curve(r, p, rz(d, a) + [0, 0, r.normal(0, .12)], L, 7, .10, np.array(pull) + np.array([0, .35, 0]))
        s.twig(q, .0055 * thin, .002 * thin, wood)
        lines.append((q, .10))
        for m in range(sub):
            f2 = .25 + .6 * (m + r.random()) / sub
            p2, d2 = on(q, f2)
            q2 = curve(r, p2, rz(d2, (1 if (m + k) % 2 else -1) * (.7 + r.normal(0, .15))) + [0, 0, r.normal(0, .15)], L * (.42 - .15 * f2), 5, .12, pull)
            s.twig(q2, .003 * thin, .0015 * thin, wood)
            lines.append((q2, .05))
    for q, f0 in lines:
        Lq = np.linalg.norm(np.diff(q, axis=0), axis=1).sum()
        n = max(3, int(per * Lq / (length * .5)))
        for k in range(n):
            f = f0 + (1 - f0) * (k + .5 + r.normal(0, .15)) / n
            p, d = on(q, f)
            sg = 1 if k % 2 else -1
            L = leaf * (.72 + .5 * r.random())
            a = sg * (.75 + r.normal(0, .3)) * (1 if k < n - 1 else .1)
            dd = nz(rz(d, a) + np.array(pull) * .5 + [0, 0, r.normal(0, .18)])
            z = nz([r.normal(0, flat), r.normal(0, flat) + .12, 1])
            i = r.integers(len(pics))
            s.leaf("l%d" % i, pics[i], p + dd * L * petiole * .3 + [0, 0, r.uniform(0, .02)], dd, z, L, L * aspect, tone(r, tints[r.integers(len(tints))], jit), bend * r.uniform(.2, 1.4), .15 * r.random())
    if extra:
        extra(s, lines)
    return layer(take(s.parts(), box=(-.5 * room, 0, .5 * room, room), px=px))


# ---- conifers -------------------------------------------------------------------------------------
def needles(s, name, tex, q, size, width, step, tint, r, droop=0., cone=.55, plane=.35):
    """Shoots with needles (pictures of twigs) along a line, left, right and on top."""
    Lq = np.linalg.norm(np.diff(q, axis=0), axis=1).sum()
    n = max(2, int(Lq / step))
    for k in range(n + 1):
        f = min(k / n, .999)
        p, d = on(q, f)
        L = size * (.75 + .45 * r.random()) * (1.0 - .35 * f)
        a = (1 if k % 2 else -1) * cone * (1 + r.normal(0, .25)) if k < n else 0
        dd = nz(rz(d, a) + [0, -droop, r.normal(0, .15)])
        i = r.integers(len(tex))
        s.leaf(name + str(i), tex[i], p, dd, nz([r.normal(0, plane), r.normal(0, plane), 1]), L, L * width, tone(r, tint, .16, .04), r.normal(0, .2), 0, seg=2)


def spruce(snow=False):
    """A branch of a Norway spruce from above, 2 m long: side shoots like a comb, drooping, thick with needles."""
    s = Sprig(61)
    r = s.r
    tw = [photo(k, (.62, .95, .72), .85) for k in ("fir_a", "fir_b", "fir_c", "fir_d")]
    wood = rod((.085, .058, .040))
    axis = curve(r, (0, 0, 0), (0, 1, 0), .93, 12, .035)
    s.twig(axis, .010, .003, wood)
    needles(s, "n", tw, axis[4:], .10, .62, .030, (1, 1, 1), r)
    n = 46
    for k in range(n):
        f = .05 + .91 * k / n
        p, d = on(axis, f)
        sg = 1 if k % 2 else -1
        env = math.sin(min(1, (1 - f) / .72) * math.pi / 2) * min(1, .50 + f * 1.5)
        L = .385 * env * (.78 + .36 * r.random())
        q = curve(r, p, rz(d, sg * (.98 - .30 * f + r.normal(0, .09))) + [0, 0, -.12], L, 6, .05, (0, .30, -.1))
        s.twig(q, .0045, .002, wood)
        needles(s, "n", tw, q[1:], .115, .66, .022, (1, 1, 1), r)
        for m in range(int(L / .060)):
            f2 = .10 + .78 * (m + r.random() * .6) / max(1, int(L / .060))
            p2, d2 = on(q, f2)
            q2 = curve(r, p2, rz(d2, (1 if m % 2 else -1) * .85) + [0, 0, r.normal(0, .1)], L * (.36 - .16 * f2) + .02, 4, .06, (0, .1, -.1))
            needles(s, "n", tw, q2, .090, .66, .022, (1.08, 1.08, 1), r)
    o = take(s.parts(), ao=18, box=(-.44, 0, .44, 1), px=(PX, PX))   # (its card: 0.88 as wide as long)
    if snow:
        # lumps of snow on the shoots: the filled-up shape of the branch, bulging
        r = np.random.default_rng(6)
        a = o.a
        body = nd.gaussian_filter(a, 3.6)
        wide = nd.gaussian_filter(a, 11)
        n = noise(r, PX, PX, 7) * .6 + noise(r, PX, PX, 22) * .6 + noise(r, PX, PX, 2.5) * .22
        t = np.clip((body - wide * .62 - .20 + n * .16) * 5.0, 0, 1)   # (more on each shoot, less between them)
        t = nd.gaussian_filter(t, .8) * (nd.gaussian_filter(a, 1.6) > .15)
        hgt = nd.gaussian_filter(np.sqrt(np.clip(t * body, 0, 1)), 2.6) * 26 + n * .6
        gy, gx = np.gradient(hgt)
        N = nz(np.dstack([-gx * .55, gy * .55, np.ones_like(gx)]))
        w = t[..., None]
        white = np.array([.78, .83, .90]) * (.90 + .10 * np.clip(N[..., 1:2] + .6, 0, 1))
        o.rgb = o.rgb * (1 - w) + white * w
        o.n = nz(o.n * (1 - w) + N * w)
        o.ao = o.ao * (1 - t) + t * np.clip(.80 + .2 * body, 0, 1)
        o.a = np.maximum(o.a, np.clip(t * 1.6, 0, 1))
    return layer(o, .35)


def larch():
    """Larch: long thin hanging shoots with tufts of soft needles; pale, the shader makes them green or gold."""
    s = Sprig(62)
    r = s.r
    wood = rod((.17, .115, .07))
    pic = tuft(34, .020, (.50, .52, .16))
    pics = [pic, tuft(26, .022, (.56, .52, .15), 5)]
    axis = curve(r, (0, 0, 0), (0, 1, 0), .95, 12, .05)
    s.twig(axis, .008, .003, wood)
    lines = [axis[2:]]
    for k in range(24):
        f = .05 + .88 * k / 24
        p, d = on(axis, f)
        sg = 1 if k % 2 else -1
        L = .50 * math.sin(min(1, (1 - f) / .65) * math.pi / 2) * (.65 + .5 * r.random()) + .05
        q = curve(r, p, rz(d, sg * (1.0 + r.normal(0, .18))) + [0, 0, -.1], L, 7, .10, (0, .3, -.1))
        s.twig(q, .0042, .0018, wood)
        lines.append(q)
        for m in range(3):
            p2, d2 = on(q, r.uniform(.2, .85))
            q2 = curve(r, p2, rz(d2, r.choice([-1, 1]) * .8), L * .35 * r.uniform(.6, 1.2), 5, .1)
            s.twig(q2, .0028, .0014, wood)
            lines.append(q2)
    for q in lines:
        Lq = np.linalg.norm(np.diff(q, axis=0), axis=1).sum()
        n = max(2, int(Lq / .021))
        for k in range(n):
            p, d = on(q, (k + r.random()) / n)
            L = .040 * r.uniform(.7, 1.25)
            i = r.integers(2)
            z = nz([r.normal(0, .5), r.normal(0, .5), 1])
            up = nz([r.normal(0, 1), r.normal(0, 1), 0])
            s.leaf("t%d" % i, pics[i], p - up * L * .5 + [0, 0, .006 * r.random()], up, z, L, L, tone(r, (1, 1, 1), .15, .06), seg=1)
    return layer(take(s.parts(), ao=14, reach=.08), .30)


def tuft(n, thick, col, seed=1):
    """A rosette of needles seen from its tip."""
    r = np.random.default_rng(seed)
    S = 512
    im = Image.new("L", (S, S))
    dr = ImageDraw.Draw(im)
    for k in range(n):
        a = 2 * math.pi * (k + r.random() * .8) / n
        L = S * .48 * r.uniform(.70, 1)
        dr.line([(S / 2, S / 2), (S / 2 + math.cos(a) * L, S / 2 + math.sin(a) * L)], fill=255, width=max(2, int(S * thick * r.uniform(.8, 1.3))))
    A = np.asarray(im.resize((128, 128), Image.BOX)).astype(np.float32) / 255
    y, x = np.mgrid[0:128, 0:128] / 64 - 1
    q = np.hypot(x, y)
    rgb = np.array(col) * (.55 + .6 * np.clip(q, 0, 1))[..., None] * (1 + .15 * noise(r, 128, 128, 3))[..., None]
    N = nz(np.dstack([x * .8, -y * .8, np.ones_like(x)]))
    return dict(d=rgb.astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def brush(n, L, w, col, seed=2, splay=.55, tip=(1.25, 1.2, 1.1)):
    """Long needles standing round the end of a shoot, seen from the side: pines."""
    r = np.random.default_rng(seed)
    S = 768
    rgb = np.zeros((S, S, 3), np.float32)
    A = np.zeros((S, S), np.float32)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    for k in range(n):
        f = (k + r.random()) / n
        b = np.array([S / 2 + r.normal(0, 4), S * (.98 - .52 * f)])
        a = r.normal(0, splay * (1.25 - .75 * f))
        l = S * L * r.uniform(.75, 1.1)
        e = b + np.array([math.sin(a), -math.cos(a)]) * l
        c = np.array(col) * r.uniform(.62, 1.35) * (1 + r.normal(0, .05, 3))
        lo, hi = np.minimum(b, e) - 6, np.maximum(b, e) + 6
        sl = np.s_[max(int(lo[1]), 0):max(int(hi[1]), 0), max(int(lo[0]), 0):max(int(hi[0]), 0)]
        x, y = xx[sl], yy[sl]
        if x.size == 0:
            continue
        d = e - b
        t = np.clip(((x - b[0]) * d[0] + (y - b[1]) * d[1]) / (d @ d), 0, 1)
        q = np.hypot(x - b[0] - t * d[0], y - b[1] - t * d[1])
        m = np.clip(S * w * (1 - .6 * t) - q + .5, 0, 1)
        rgb[sl] = rgb[sl] * (1 - m[..., None]) + (c * (1 + (np.array(tip) - 1) * t[..., None])) * m[..., None]
        A[sl] = np.maximum(A[sl], m)

    def down(x):
        return x.reshape(256, 3, 256, 3, -1).mean((1, 3))
    a = down(A)[..., 0]
    c = down(rgb) / np.maximum(a, 1e-3)[..., None]
    y, x = np.mgrid[0:256, 0:256] / 128 - 1
    N = nz(np.dstack([x * 1.2, np.zeros_like(x) + .15, np.ones_like(x)]))
    return dict(d=fill(c, a, .5).astype(np.float32), a=a, n=(N * .5 + .5).astype(np.float32), alpha=True)


def pine():
    """The end of a pine's branch, a metre long: forking shoots, each with a brush of needles of 6 cm round its last hand's breadth, bare behind."""
    s = Sprig(63)
    r = s.r
    wood = rod((.20, .115, .062))
    pics = [brush(150, .34, .0050, (.105, .160, .072), k, .62) for k in (2, 3, 4)]
    axis = curve(r, (0, 0, 0), (0, 1, 0), .80, 9, .08)
    s.twig(axis, .012, .005, wood)
    lines = [(axis, .55)]
    for k in range(17):
        f = .14 + .84 * k / 17
        p, d = on(axis, f)
        L = (.50 - .26 * f) * r.uniform(.55, 1.2)
        q = curve(r, p, rz(d, (1 if k % 2 else -1) * (1.10 - .45 * f + r.normal(0, .15))) + [0, 0, r.normal(0, .2)], L, 6, .10, (0, .5, 0))
        s.twig(q, .0070, .0035, wood)
        lines.append((q, .45))
        for m in range(4):
            p2, d2 = on(q, r.uniform(.30, .92))
            q2 = curve(r, p2, rz(d2, r.choice([-1, 1]) * r.uniform(.5, 1.0)), L * r.uniform(.28, .55), 4, .09, (0, .4, 0))
            s.twig(q2, .0045, .0025, wood)
            lines.append((q2, .35))
    for q, f0 in lines:
        Lq = np.linalg.norm(np.diff(q, axis=0), axis=1).sum()
        for f in np.linspace(f0, 1, max(2, int(Lq * (1 - f0) / .045))):
            p, d = on(q, f)
            for m in range(2):
                L = .150 * r.uniform(.75, 1.2)
                dd = nz(rz(d, r.normal(0, .40)) + [0, .1, r.normal(0, .4)])
                i = r.integers(3)
                s.leaf("b%d" % i, pics[i], p - dd * L * .35, dd, nz([r.normal(0, .4), r.normal(0, .4), 1]), L, L, tone(r, (1, 1, 1), .20, .06), r.normal(0, .3), 0, seg=2)
    return layer(take(s.parts(), ao=16, reach=.08), .45)


def juniper():
    """Scale-leaved foliage: juniper, cypress, thuja; bluish green."""
    s = Sprig(64)
    r = s.r
    tw = [photo(k, (.60, .78, .66), .75) for k in ("fir_a", "fir_c", "fir_d")]
    wood = rod((.13, .09, .06))
    axis = curve(r, (0, 0, 0), (0, 1, 0), .85, 9, .08)
    s.twig(axis, .010, .004, wood)
    for k in range(26):
        f = .05 + .93 * k / 26
        p, d = on(axis, f)
        L = (.46 - .30 * f) * r.uniform(.7, 1.2)
        q = curve(r, p, rz(d, (1 if k % 2 else -1) * (.85 - .4 * f + r.normal(0, .15))) + [0, 0, r.normal(0, .25)], L, 6, .10, (0, .7, 0))
        s.twig(q, .005, .002, wood)
        needles(s, "n", tw, q, .075, .40, .020, (1, 1, 1), r, cone=.6)
        for m in range(4):
            p2, d2 = on(q, r.uniform(.2, .9))
            q2 = curve(r, p2, rz(d2, r.choice([-1, 1]) * .7) + [0, 0, r.normal(0, .2)], L * .4, 4, .08, (0, .5, 0))
            needles(s, "n", tw, q2, .065, .38, .020, (1.1, 1.1, 1), r, cone=.6)
    return layer(take(s.parts(), ao=16), .45)


# ---- bare, dry, heath -----------------------------------------------------------------------------
def twigs():
    s = Sprig(65)
    r = s.r
    wood = rod((.19, .145, .11))

    def go(p, d, L, w, n):
        q = curve(r, p, d, L, 7, .09, (0, .35, 0))
        s.twig(q, w, w * .45, wood, sides=4)
        if n == 0:
            return
        for k in range([0, 4, 6, 9][n]):
            f = .15 + .83 * (k + r.random()) / [0, 4, 6, 9][n]
            p2, d2 = on(q, f)
            go(p2, rz(d2, (1 if k % 2 else -1) * (.75 + r.normal(0, .15))) + [0, 0, r.normal(0, .2)], L * (.60 - .28 * f) * r.uniform(.8, 1.2), max(w * .52, .0011), n - 1)
    go((0, 0, 0), (0, 1, 0), .90, .0095, 3)
    return layer(take(s.parts(), ao=8, ss=4), .25)


def scrub():
    """Small grey-green leaves on wiry twigs: sagebrush, tamarisk, desert shrubs."""
    pics = [drawn("small", k, (.255, .275, .175), (.30, .26, .17), .3) for k in range(2)]
    return broad(66, pics, [(1, 1, 1), (.85, .9, .8), (1.15, 1.1, 1.0)], .036, twigs=13, per=26, side=.60, sub=5, bark=(.20, .155, .115), flat=.7, bend=.4, aspect=.75, jit=.2)


def feather():
    """An acacia's twice-feathered leaves."""
    leaflet = pinna(26, (.13, .20, .055))
    return broad(67, [leaflet], [(1, 1, 1), (1.2, 1.1, .8), (.8, .9, .9)], .125, twigs=11, per=9, side=.60, sub=3, bark=(.17, .125, .085), flat=.35, bend=.35, aspect=.42, jit=.18)


def pinna(n, col, wide=.36, seed=4, tip=.35):
    """A feathered leaf: leaflets left and right of a rib."""
    r = np.random.default_rng(seed)
    S = 768
    im, sh = Image.new("L", (S, S)), Image.new("L", (S, S), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    d.line([(S / 2, S), (S / 2, S * .04)], fill=255, width=7)
    for k in range(n):
        f = (k + .5) / n
        y = S * (.95 - .90 * f)
        L = S * wide * (.55 + .45 * math.sin(min(f / .35, 1) * math.pi / 2)) * (1 - max(0, f - .45) / .55 * (1 - tip))
        for sg in (-1, 1):
            a = sg * (1.25 - .35 * f + r.normal(0, .05))
            c = np.array([S / 2 + math.sin(a) * L * .5, y - math.cos(a) * L * .5])
            w = S * .90 / n * .46
            u = np.array([math.sin(a), -math.cos(a)])
            v = np.array([-u[1], u[0]])
            P = [tuple(c + u * L * .5 * math.cos(t) + v * w * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 18)]
            d.polygon(P, fill=255)
            e.polygon(P, fill=int(np.clip(128 + r.normal(0, 26) + sg * 14, 20, 250)))
    A = np.asarray(im.resize((256, 256), Image.BOX)).astype(np.float32) / 255
    t = np.asarray(sh.resize((256, 256), Image.BOX)).astype(np.float32) / 128
    rgb = np.array(col) * t[..., None] * (1 + .10 * noise(r, 256, 256, 6))[..., None]
    N = np.dstack([np.zeros((256, 256)), np.zeros((256, 256)), np.ones((256, 256))])
    return dict(d=np.clip(rgb, .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def frond(tints, seed, bend=.35, n=30, wide=.44, col=(.12, .20, .045)):
    """A fern's frond from above, half a layer wide: pinnae made of leaflets, longest in the lower third, arching away at the tip."""
    s = Sprig(seed)
    r = s.r
    pics = [pinna(17, col, .30, k, .2) for k in (1, 2)]
    rib = curve(r, (0, 0, 0), (0, 1, .10), .985, 14, .012, (0, 0, -.25))
    s.twig(rib, .0065, .0018, rod((.16, .13, .05)))
    for k in range(n):
        f = .10 + .89 * k / n
        p, d = on(rib, f)
        L = wide * .5 * math.sin(min(1, (f - .02) / .30) * math.pi / 2) ** .7 * (1 - max(0, f - .35) / .65) ** .8 + .012
        for sg in (-1, 1):
            a = sg * (1.38 - .45 * f + r.normal(0, .04))
            L2 = L * r.uniform(.92, 1.08)
            s.leaf("p%d" % r.integers(2), pics[r.integers(2)], p, rz(d, a) + [0, 0, .06], nz([r.normal(0, .14), r.normal(0, .14), 1]), L2, max(L2 * .40, .035), tone(r, tints[r.integers(len(tints))], .10, .04), bend * r.uniform(.5, 1.5), .1, seg=3)
    return layer(take(s.parts(), box=(-.25, 0, .25, 1), px=(PX // 2, PX), ao=12, reach=.06), .35)


def banana():
    """Left: a banana leaf, 2 m, torn along its veins. Right: an elephant ear."""
    r = np.random.default_rng(71)
    W, H, S = 256, 512, 3
    im, sh = Image.new("L", (W * S, H * S)), Image.new("L", (W * S, H * S), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    env = lambda f: .43 * math.sin(math.pi * min(1, max(0, f)) ** .62) ** .55   # noqa: E731
    for sg in (-1, 1):
        f = .055
        while f < .985:
            df = r.choice([.02, .035, .06, .10, .16])
            g = min(f + df, .99)
            gap = .006 + .016 * r.random()
            lift = r.normal(.05, .02)
            P = [(.5, f)]
            for q in np.linspace(f, g - gap, 7):
                P.append((.5 + sg * env(q) * r.uniform(.97, 1.0), min(.995, q + lift + .02)))
            P.append((.5, g))
            Q = [(x * W * S, (1 - y) * H * S) for x, y in P]
            d.polygon(Q, fill=255)
            e.polygon(Q, fill=int(np.clip(128 + r.normal(0, 20), 40, 220)))
            f = g
    d.line([(W * S / 2, H * S), (W * S / 2, H * S * .02)], fill=255, width=6 * S)
    A = np.asarray(im.resize((W, H), Image.BOX)).astype(np.float32) / 255
    t = np.asarray(sh.resize((W, H), Image.BOX)).astype(np.float32) / 128
    y, x = np.mgrid[0:H, 0:W]
    u = (x + .5) / W * 2 - 1
    v = 1 - y / H
    ve = np.sin((v - np.abs(u) * .10) * 2 * np.pi * 62)
    n = noise(r, H, W, 9)
    rgb = np.array([.135, .235, .040]) * (t * (1 + .07 * ve + .10 * n))[..., None]
    dry = np.clip((np.abs(u) - .60) * 2.0 + n * .25 - .1, 0, 1)[..., None]
    rgb = rgb * (1 - dry * .75) + np.array([.28, .19, .075]) * dry * .75
    rib = np.clip(1 - np.abs(u) / .035, 0, 1)[..., None]
    rgb = rgb * (1 - rib) + np.array([.30, .36, .13]) * rib
    N = nz(np.dstack([np.sign(u) * .35 * (1 - np.abs(u)) + 0 * u, ve * .16, np.ones_like(u)]))
    ao = np.clip(.75 + .3 * np.abs(u), 0, 1)
    a1 = (np.dstack([srgb(fill(rgb, A)), A]), np.dstack([N * .5 + .5, ao]))
    # the elephant ear, from a drawn leaf
    L = drawn("big", 3, (.075, .165, .040), (.12, .17, .05), .3)
    s = Sprig(72)
    s.leaf("e", L, (0, .02, 0), (0, 1, .12), (0, 0, 1), .96, 1.10, 0, .30, .10, seg=6)
    a2 = layer(take(s.parts(), box=(-.25, 0, .25, 1), px=(PX // 2, PX), ao=8), .3)
    # (squeezed into its half: twice as high as wide)
    s2 = Sprig(72)
    s2.leaf("e", L, (0, .02, 0), (0, 1, .12), (0, 0, 1), .96, .56, 0, .30, .10, seg=6)
    a2 = layer(take(s2.parts(), box=(-.25, 0, .25, 1), px=(PX // 2, PX), ao=8), .3)
    return paste(a1, a2)


def bamboo():
    pics = [drawn("lance", k, (.19, .27, .062), (.33, .29, .11), .25) for k in range(3)]
    return broad(73, pics, [(1, 1, 1), (.8, .92, .9), (1.25, 1.1, .8)], .185, twigs=12, per=9, side=.62, sub=3, pull=(0, -.5, 0), flat=.45, bend=.7, bark=(.20, .21, .08), aspect=.72, jit=.17)


# ---- grass and flowers ----------------------------------------------------------------------------
def blades(seed, n, h, w, tints, box, px, lean=.35, bend=.8, heads=None, stalks=0, clump=1.0, thin=.0035, short=0.):
    """A strip of standing grass: blades from the lower edge, curling over; heads: (picture, length, how many)."""
    s = Sprig(seed)
    r = s.r
    ph = [photo(k, (1, 1, 1), .8) for k in ("blade_a", "blade_b")]
    for t in ph:
        t["d"] = np.clip(t["d"] / t["d"][t["a"] > .5].mean(0) * .25, 0, 1)
    X = (box[2] - box[0]) / 2
    H = box[3]
    for k in range(n):
        c = r.normal(0, X * .42) * clump if clump < 1 else r.uniform(-X * .93, X * .93)
        c = float(np.clip(c, -X * .93, X * .93))
        L = h * H * (.45 + .6 * r.random()) * (1 - short * r.random() ** .7)   # (most are short, a few stand out)
        a = r.normal(0, lean) + (c / X) * lean * .5
        i = r.integers(2)
        s.leaf("g%d" % i, ph[i], (c, -.01 * H, r.uniform(-.1, .1)), (math.sin(a), math.cos(a), r.normal(0, .12)), nz([math.cos(a) * r.choice([-1, 1]) * r.uniform(.2, 1.3), .1, 1]), L,
               L * w * 24 * r.uniform(.75, 1.3), tone(r, tints[r.integers(len(tints))], .18, .06), bend * r.uniform(.1, 1.3), 0, seg=6)
    if heads:
        pics, HL, m, wide = heads
        for k in range(m):
            c = r.uniform(-X * .86, X * .86)
            L = H * r.uniform(.62, .86)
            q = curve(r, (c, 0, .05), (r.normal(0, .10) + c / X * .08, 1, 0), L, 8, .03, (r.normal(0, .25), -.1, 0))
            s.twig(q, thin * H, thin * .6 * H, rod(np.array(tints[r.integers(len(tints))]) * .28), sides=4)
            p, d = on(q, .999)
            i = r.integers(len(pics))
            s.leaf("h%d" % i, pics[i], p - d * HL * H * .15, d, (r.normal(0, .3), .1, 1), HL * H * r.uniform(.8, 1.2), HL * H * wide, tone(r, (1, 1, 1), .14, .05), r.normal(.2, .3), 0, seg=3)
    del stalks
    return layer(take(s.parts(), box=box, px=px, ao=10, reach=.12 * H), .45)


def plume(col, seed=5, n=80):
    """A grass's seed head."""
    r = np.random.default_rng(seed)
    S = 512
    im = Image.new("L", (S, S))
    d = ImageDraw.Draw(im)
    for k in range(n):
        f = (k + r.random()) / n
        y = S * (.97 - .92 * f)
        L = S * .20 * math.sin(math.pi * min(.96, .10 + f * .9)) ** .7
        a = r.choice([-1, 1]) * r.uniform(.25, .6)
        d.line([(S / 2, y), (S / 2 + math.sin(a) * L, y - math.cos(a) * L)], fill=255, width=int(r.uniform(5, 11)))
    A = np.asarray(im.resize((128, 128), Image.BOX)).astype(np.float32) / 255
    rgb = np.array(col) * (1 + .22 * noise(r, 128, 128, 2))[..., None]
    y, x = np.mgrid[0:128, 0:128] / 64 - 1
    N = nz(np.dstack([x * 1.5, 0 * x, np.ones_like(x)]))
    return dict(d=np.clip(rgb, .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def grass():
    """Upper half: a meadow's short grass, a metre wide, half a metre high: thin blades of every length, green and straw, seen through;
    lower half: tall grass with seed heads, thin."""
    H = (PX, PX // 2)
    g = [(.50, .74, .20), (.62, .80, .26), (.40, .62, .18), (.56, .72, .24), (1.02, .92, .44), (1.25, 1.05, .58)]
    a = blades(81, 460, .82, .024, g, (-1, 0, 1, 1), H, .42, 1.0, short=.62)
    b = blades(82, 260, .80, .020, [(.50, .72, .20), (.60, .76, .26), (.95, .86, .42), (1.25, 1.06, .60)], (-1, 0, 1, 1), H, .26, .8,
               ([plume((.36, .28, .15)), plume((.27, .22, .11), 6, 50), plume((.42, .33, .20), 9, 60)], .17, 26, .40), thin=.0036, short=.6)
    return stack(a, b)


def grass_dry():
    """Upper half: a tuft of marram or desert grass, bleached; lower half: the tan grass of moors and high meadows, thin, with heads."""
    H = (PX, PX // 2)
    a = blades(83, 260, .92, .017, [(1.6, 1.38, .86), (1.3, 1.16, .66), (1.8, 1.58, 1.04), (.92, .98, .52)], (-1, 0, 1, 1), H, .50, 1.0, clump=.72)
    b = blades(84, 320, .84, .019, [(1.55, 1.22, .70), (1.30, 1.02, .55), (1.80, 1.48, .92), (.80, .86, .38), (.62, .74, .28)], (-1, 0, 1, 1), H, .34, .9,
               ([plume((.46, .36, .22)), plume((.38, .29, .17), 7), plume((.30, .22, .13), 8, 50)], .17, 28, .40), thin=.0036, short=.6)
    return stack(a, b)


def spike(col, leafc, seed=5):
    """A sprig of heather: little bells along the stem over tiny leaves."""
    r = np.random.default_rng(seed)
    S = 512
    rgb = np.zeros((S, S, 3), np.float32) + np.array(leafc)
    im = Image.new("L", (S, S))
    cl = Image.new("RGB", (S, S))
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(cl)
    c8 = lambda c: tuple(int(x * 255) for x in np.clip(c, 0, 1))   # noqa: E731
    d.line([(S / 2, S), (S / 2, S * .05)], fill=255, width=7)
    for k in range(150):
        f = k / 150
        y = S * (.98 - .93 * f)
        flower = f > .38 and r.random() < .9
        a = r.normal(0, 1.0)
        L = S * (.075 if flower else .06) * (1.25 - .6 * f)
        x = S / 2 + math.sin(a) * L
        q = S * (.024 if flower else .011) * r.uniform(.7, 1.3)
        c = np.array(col if flower else leafc) * r.uniform(.55, 1.5)
        for D, v in ((d, 255), (e, c8(srgb(c)))):
            if flower:
                D.ellipse([x - q, y - q * 1.3, x + q, y + q * 1.3], fill=v)
            else:
                D.line([(S / 2, y + 6), (x, y - L * .8)], fill=v, width=max(3, int(q)))
    A = np.asarray(im.resize((128, 128), Image.BOX)).astype(np.float32) / 255
    c = lin(np.asarray(cl.resize((128, 128), Image.BOX)).astype(np.float32) / 255) / np.maximum(A, .05)[..., None]
    y, x = np.mgrid[0:128, 0:128] / 64 - 1
    N = nz(np.dstack([x * 1.5, 0 * x, np.ones_like(x)]))
    del rgb
    return dict(d=fill(np.clip(c, .002, 1), A, .6).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def heather():
    """Upper half: heather in flower; lower half: rushes with brown heads."""
    s = Sprig(85)
    r = s.r
    pics = [spike((.150, .078, .112), (.066, .080, .036), 5), spike((.120, .070, .062), (.070, .080, .036), 6), spike((.075, .080, .036), (.070, .086, .036), 7)]
    wood = rod((.12, .08, .05))
    for k in range(105):
        c = r.uniform(-.94, .94)
        L = r.uniform(.28, .92) * (1 - .30 * abs(c))
        q = curve(r, (c * .9, 0, r.uniform(-.1, .1)), (r.normal(0, .20) + c * .2, 1, 0), L, 6, .08)
        s.twig(q, .006, .003, wood, sides=4)
        for f in (.45, .62, .80, .999):
            p, d = on(q, f)
            i = r.choice([0, 1, 2])
            l = .34 * r.uniform(.7, 1.1)
            s.leaf("s%d" % i, pics[i], p - d * l * .4, nz(d + [r.normal(0, .35), 0, r.normal(0, .3)]), (r.normal(0, .4), .2, 1), l, l * .85, tone(r, (1, 1, 1), .18, .08), seg=2)
    a = layer(take(s.parts(), box=(-1, 0, 1, 1), px=(PX, PX // 2), ao=12, reach=.12), .45)
    b = blades(86, 170, .92, .016, [(.42, .62, .24), (.52, .70, .26), (.80, .70, .34)], (-1, 0, 1, 1), (PX, PX // 2), .20, .35,
               ([plume((.17, .10, .05), 8, 40)], .10, 30, .9), thin=.006)
    return stack(a, b)


def gorse():
    """Spiny green shoots thick with yellow flowers."""
    s = Sprig(87)
    r = s.r
    tw = [brush(130, .13, .0045, (.095, .135, .045), k, 1.2) for k in (2, 3)]
    fl = drawn("round", 5, (.72, .47, .015), (.60, .33, .01), .4)
    wood = rod((.12, .10, .05))
    axis = curve(r, (0, 0, 0), (0, 1, 0), .85, 9, .08)
    s.twig(axis, .010, .004, wood)
    for k in range(34):
        f = .05 + .93 * k / 34
        p, d = on(axis, f)
        L = (.48 - .30 * f) * r.uniform(.6, 1.2)
        q = curve(r, p, rz(d, (1 if k % 2 else -1) * (.9 - .45 * f + r.normal(0, .2))) + [0, 0, r.normal(0, .3)], L, 6, .08, (0, .8, 0))
        s.twig(q, .005, .002, wood)
        for m in range(max(3, int(L / .045))):
            p2, d2 = on(q, .15 + .85 * r.random())
            l = .13 * r.uniform(.8, 1.3)
            s.leaf("t%d" % r.integers(2), tw[r.integers(2)], p2 - d2 * .03, nz(rz(d2, r.normal(0, .5)) + [0, 0, r.normal(0, .3)]), (r.normal(0, .5), r.normal(0, .5), 1), l, l, tone(r, (1, 1, 1), .18, .05), seg=1)
        for m in range(int(L / .016)):
            if r.random() < .35:
                continue
            p2, d2 = on(q, .35 + .65 * r.random())
            l = .026 * r.uniform(.8, 1.3)
            s.leaf("f", fl, p2 + [r.normal(0, .014), r.normal(0, .014), .012 + .02 * r.random()], (r.normal(0, 1), r.normal(0, 1), .2), (r.normal(0, .5), r.normal(0, .5) + .2, 1), l, l, tone(r, (1, 1, 1), .14, .06), .5, .2, seg=2)
    return layer(take(s.parts(), ao=14, reach=.08), .4)


def bloom(petals, col, eye, seed=1, narrow=.5):
    """A flower from above."""
    r = np.random.default_rng(seed)
    S = 384
    im, sh = Image.new("L", (S, S)), Image.new("L", (S, S), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    for k in range(petals):
        a = 2 * math.pi * (k + r.normal(0, .08)) / petals
        u, v = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
        L, w = S * .46 * r.uniform(.88, 1.0), S * .46 * narrow
        P = [tuple(np.array([S / 2, S / 2]) + u * L * t + v * w * .5 * math.sin(math.pi * t ** 1.5) ** .8 * sg) for sg, T in ((1, np.linspace(0, 1, 12)), (-1, np.linspace(1, 0, 12))) for t in T]
        d.polygon(P, fill=255)
        e.polygon(P, fill=int(np.clip(128 + r.normal(0, 18), 60, 200)))
    A = np.asarray(im.resize((96, 96), Image.BOX)).astype(np.float32) / 255
    t = np.asarray(sh.resize((96, 96), Image.BOX)).astype(np.float32) / 128
    y, x = np.mgrid[0:96, 0:96] / 48 - 1
    q = np.hypot(x, y)
    rgb = np.array(col) * (t * (.7 + .4 * q))[..., None]
    m = np.clip((.24 - q) * 20, 0, 1)[..., None]
    rgb = rgb * (1 - m) + np.array(eye) * m
    A = np.maximum(A, m[..., 0])
    N = nz(np.dstack([x * .5, -y * .5, np.ones_like(x)]))
    return dict(d=np.clip(rgb, .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def bed(seed, pics, size, n, leafpics, tints, tall=.8, spire=False, many=70):
    """Flowers over their leaves and grass, a quarter of a layer."""
    s = Sprig(seed)
    r = s.r
    ph = photo("blade_a", (1, 1, 1), .8)
    ph["d"] = np.clip(ph["d"] / ph["d"][ph["a"] > .5].mean(0) * .25, 0, 1)
    for k in range(many):
        c = r.uniform(-.46, .46)
        L = r.uniform(.35, .75) * tall
        a = r.normal(0, .3)
        s.leaf("g", ph, (c, -.01, r.uniform(-.05, .05)), (math.sin(a), math.cos(a), 0), nz([r.normal(0, .8), .1, 1]), L, L * 1.1, tone(r, tints[r.integers(len(tints))], .18, .05), r.uniform(.2, 1), 0, seg=5)
    for k in range(many // 2):
        c = r.uniform(-.44, .44)
        i = r.integers(len(leafpics))
        a = r.normal(0, .9)
        l = r.uniform(.12, .24)
        s.leaf("l%d" % i, leafpics[i], (c, r.uniform(0, .30) * tall, 0), (math.sin(a), math.cos(a), .2), (r.normal(0, .4), .4, 1), l, l * .8, tone(r, (1, 1, 1), .15), .5, .1)
    stem = rod((.10, .15, .05))
    for k in range(n):
        c = r.uniform(-.42, .42)
        L = r.uniform(.5, 1.0) * tall
        q = curve(r, (c, 0, .05), (r.normal(0, .12), 1, .03), L * .93, 7, .05)
        s.twig(q, .0055, .003, stem, sides=4)
        if spire:
            for f in np.linspace(.50, 1, 16):
                p, d = on(q, f)
                for m in range(2):
                    i = r.integers(len(pics))
                    l = size * (1.25 - .75 * f) * r.uniform(.8, 1.2)
                    s.leaf("b%d" % i, pics[i], p + [r.normal(0, .028) * (1.4 - f) - l * .5, r.normal(0, .01) - l * .5, .02 + r.random() * .02], (r.normal(0, .3), 1, 0), (r.normal(0, .5), .2, 1), l, l, tone(r, (1, 1, 1), .16, .06), seg=1)
        else:
            p, d = on(q, .999)
            i = r.integers(len(pics))
            l = size * r.uniform(.75, 1.2)
            z = nz([r.normal(0, .45), .55 + r.normal(0, .3), 1])
            u = nz(np.cross(z, [1, 0, 0]))
            s.leaf("b%d" % i, pics[i], p - u * l * .5 + z * .01, u, z, l, l, tone(r, (1, 1, 1), .10, .04), seg=1)
    o = take(s.parts(), box=(-.5, 0, .5, 1), px=PX // 2, ao=10, reach=.08)
    o.a[:3] = 0
    o.a[:, :3] = 0
    o.a[:, -3:] = 0
    return layer(o, .4)


def flowers():
    """Quarters, half a metre each: a few blue flowers on thin stalks among thin grass; daisies; yellow hawkbit; blueberry bushes."""
    lf = [drawn("small", 3, (.075, .125, .035), (.11, .14, .045), .2), drawn("round", 4, (.070, .120, .035), (.10, .13, .045), .2)]
    g = [(.50, .74, .20), (.62, .80, .26), (.42, .62, .18), (1.05, .92, .46)]
    a = bed(91, [bloom(5, (.105, .085, .42), (.40, .38, .25), 1, .75), bloom(5, (.20, .12, .42), (.40, .35, .2), 2, .8)], .052, 9, lf, g, .80, many=26)
    b = bed(92, [bloom(17, (.66, .66, .62), (.55, .34, .02), 3, .28), bloom(15, (.62, .62, .59), (.52, .32, .02), 4, .30)], .060, 7, lf, g, .84, many=26)
    c = bed(93, [bloom(24, (.66, .40, .012), (.55, .27, .01), 5, .26), bloom(20, (.62, .43, .02), (.52, .29, .01), 6, .30)], .052, 8, lf, g, .80, many=26)
    s = Sprig(94)
    r = s.r
    lv = [drawn("round", 7, (.062, .115, .032), (.12, .105, .035), .3), drawn("round", 8, (.080, .125, .034), (.20, .085, .030), .45)]
    wood = rod((.085, .080, .035))
    for k in range(30):
        c0 = r.uniform(-.44, .44)
        q = curve(r, (c0, 0, r.uniform(-.1, .1)), (r.normal(0, .25) + c0 * .2, 1, 0), r.uniform(.30, .88), 6, .12)
        s.twig(q, .005, .003, wood, sides=4)
        for f in np.linspace(.22, 1, 15):
            p, d = on(q, f)
            l = r.uniform(.040, .070)
            s.leaf("b%d" % (i := int(r.random() < .3)), lv[i], p, nz(rz(d, r.choice([-1, 1]) * r.uniform(.4, 1.4)) + [0, 0, r.normal(0, .5)]), (r.normal(0, .5), .5, 1), l, l * .72, tone(r, (1, 1, 1), .22, .06), .3, .15, seg=2)
    o = take(s.parts(), box=(-.5, 0, .5, 1), px=PX // 2, ao=12, reach=.10)
    o.a[:3] = 0
    o.a[:, :3] = 0
    o.a[:, -3:] = 0
    return stack(paste(a, b), paste(c, layer(o, .45)))


def blade():
    """Left: a yucca's or agave's stiff leaf. Right: the green ribbed skin of a cactus, with spines."""
    r = np.random.default_rng(95)
    H, W = PX, PX // 2
    y, x = np.mgrid[0:H, 0:W]
    u, v = (x + .5) / W * 2 - 1, 1 - y / H
    st = noise(r, H, W, (50, 1.6)) * .10 + noise(r, H, W, (20, 8)) * .08
    base = np.array([.20, .245, .135]) * (1 + st)[..., None]
    e = np.clip((np.abs(u) - .82) / .18, 0, 1)[..., None]
    base = base * (1 - e) + np.array([.36, .31, .16]) * e
    t = np.clip((v - .90) / .1, 0, 1)[..., None]
    base = base * (1 - t) + np.array([.20, .12, .06]) * t
    f = np.clip((.10 - v) / .1, 0, 1)[..., None]
    base = base * (1 - f) + np.array([.42, .38, .24]) * f
    N = nz(np.dstack([u * .7, 0 * u, np.ones_like(u)]))
    a = (np.dstack([srgb(base), np.ones((H, W))]), np.dstack([N * .5 + .5, np.ones((H, W)) * .95]))
    k = 5
    ph = np.modf((u * .5 + .5) * k)[0] * 2 - 1
    c = np.array([.105, .155, .060]) * (1 + .13 * noise(r, H, W, 5) + .35 * (np.abs(ph) ** 2 * -1 + .3))[..., None]
    sp = (np.abs(ph) < .12) & (np.modf(v * 22)[0] < .28)
    c = np.where(nd.gaussian_filter(sp.astype(float), 1.2)[..., None] > .3, np.array([.50, .43, .30]), c)
    N = nz(np.dstack([ph * .95, 0 * u, np.ones_like(u)]))
    b = (np.dstack([srgb(np.clip(c, .002, 1)), np.ones((H, W))]), np.dstack([N * .5 + .5, np.clip(1 - .55 * np.abs(ph) ** 3, 0, 1)]))
    return paste(a, b)


def liana():
    """Left: a curtain of creepers hanging from the upper edge (upside down in the array: it hangs from the card's base).
    Right: a rope of twisted lianas with a few leaves."""
    out = []
    for h, (n, m) in enumerate(((13, 34), (3, 9))):
        s = Sprig(96 + h)
        r = s.r
        pics = [drawn("big", 1, (.085, .155, .038), (.14, .17, .05), .3), drawn("round", 2, (.10, .17, .045), (.15, .17, .05), .3)]
        wood = rod((.13, .095, .060))
        for k in range(n):
            x = (k + .5) / n * .44 - .22 + r.normal(0, .01) if h == 0 else r.normal(0, .012)
            L = r.uniform(.45, 1.0) if h == 0 else 1.02
            q = curve(r, (x, 0, r.normal(0, .02)), (r.normal(0, .06), 1, 0), L, 14, .07 if h == 0 else .10, (-x * 1.5, 0, 0))
            s.twig(q, .0035 if h == 0 else .013, .002 if h == 0 else .010, wood)
            for j in range(int(m * L)):
                p, d = on(q, r.random())
                l = r.uniform(.05, .095)
                a = r.choice([-1, 1]) * r.uniform(.4, 1.5)
                i = r.integers(2)
                # (they hang: their tips point to the lower end, which is up in the picture)
                s.leaf("l%d" % i, pics[i], p, nz(rz(d, a * .8) + [0, .5, .1]), (r.normal(0, .5), r.normal(0, .4), 1), l, l * .9, tone(r, (1, 1, 1), .22, .06), .5, .1)
        o = take(s.parts(), box=(-.25, 0, .25, 1), px=(PX // 2, PX), ao=12, reach=.08)
        o.a[:, :2] = 0
        o.a[:, -2:] = 0
        out.append(layer(o, .4))
    return paste(*out)


def birchbark():
    r = np.random.default_rng(97)
    n1, n2 = noise(r, PX, PX, (30, 60)), noise(r, PX, PX, (1.2, 14))
    base = np.array([.62, .59, .53]) * (1 + .07 * n1 + .05 * n2)[..., None]
    pink = np.clip(noise(r, PX, PX, (24, 70)) - .7, 0, 1)[..., None]
    base = base * (1 - pink * .5) + np.array([.52, .38, .28]) * pink * .5
    m = np.zeros((PX, PX))
    hgt = n2 * .15
    for k in range(230):
        y, x = r.integers(PX), r.integers(PX)
        w, h = r.uniform(6, 34), r.uniform(1.0, 2.6)
        if r.random() < .09:
            w, h = r.uniform(26, 60), r.uniform(7, 18)   # (black scars)
        Y, X = np.mgrid[0:PX, 0:PX]
        dy, dx = (Y - y + PX // 2) % PX - PX // 2, (X - x + PX // 2) % PX - PX // 2
        q = np.clip(1.25 - np.hypot(dx / w, dy / (h * (1 + .35 * np.sin(dx * .21 + k)))), 0, 1)
        m = np.maximum(m, np.clip(q * 3, 0, 1))
    m = np.clip(m * (1 + .25 * noise(r, PX, PX, 1.5)), 0, 1)[..., None]
    rgb = base * (1 - m) + np.array([.055, .048, .042]) * m
    gy, gx = np.gradient(nd.gaussian_filter(hgt - m[..., 0] * 1.2, 1.0, mode="wrap") * 1.6)
    N = nz(np.dstack([-gx, gy, np.ones_like(gx)]))
    return np.dstack([srgb(np.clip(rgb, 0, 1)), np.ones((PX, PX))]), np.dstack([N * .5 + .5, 1 - .5 * m[..., 0]])


def bark(name, tint=(1, 1, 1), sat=1.0, mean=None, moss=0.0):
    """A photographed bark; mean: the colour it shall have on average (linear)."""
    d = lin(np.asarray(Image.open(SRC + name + "_d.jpg").convert("RGB").resize((PX, PX), Image.LANCZOS)).astype(np.float32) / 255)
    n = np.asarray(Image.open(SRC + name + "_n.jpg").convert("RGB").resize((PX, PX), Image.LANCZOS)).astype(np.float32) / 255
    a = np.asarray(Image.open(SRC + name + "_r.jpg").convert("RGB").resize((PX, PX), Image.LANCZOS)).astype(np.float32)[..., 0] / 255
    lum = (d @ np.array([.2126, .7152, .0722]))[..., None]
    d = (lum + (d - lum) * sat) * np.array(tint)
    lum = d @ np.array([.2126, .7152, .0722])
    d = d * (lum.mean() / np.maximum(nd.gaussian_filter(lum, 38, mode="wrap"), .01))[..., None] ** .85
    if mean is not None:
        d = d / d.mean((0, 1)) * np.array(mean)
    if moss:
        r = np.random.default_rng(3)
        m = np.clip((noise(r, PX, PX, 30) * .5 + noise(r, PX, PX, 5) * .4 + moss) * 1.3, 0, .85)[..., None]
        d = d * (1 - m) + np.array([.075, .105, .030]) * (1 + .35 * noise(r, PX, PX, 1.6)[..., None]) * m
    return np.dstack([srgb(np.clip(d, .001, 1)), np.ones((PX, PX))]), np.dstack([n, a])


def scan(name, tint=(1, 1, 1)):
    """The picture of a scanned stump or trunk as it is; its model keeps its own UV (wild_wood.py)."""
    d = f"{PH}{name}/textures/{name}_"
    a, n, m = [np.asarray(Image.open(f"{d}{k}_1k.jpg").convert("RGB").resize((PX, PX), Image.LANCZOS)).astype(np.float32) / 255 for k in ("diff", "nor_gl", "arm")]
    return np.dstack([srgb(lin(a) * np.array(tint)), np.ones((PX, PX))]), np.dstack([n, m[..., 0]])


def fronds_date():
    old.SRC = SRC
    a, n = old.fronds()
    return a, n


def make(name):
    import wild_crops
    if name in wild_crops.PICTURES:
        return wild_crops.PICTURES[name]()
    A = lambda k, c, e, rust=.45, n=3: [drawn(k, i, c, e, rust) for i in range(n)]   # noqa: E731
    return {
        "bark_spruce": lambda: bark("bark_brown", sat=.8, mean=(.150, .115, .088)),
        "bark_scots": lambda: bark("bark_pine", sat=1.0, mean=(.235, .125, .070)),
        "bark_beech": lambda: bark("bark_smooth", sat=.45, mean=(.215, .205, .180)),
        "bark_birch": birchbark,
        "bark_oak": lambda: bark("bark_oak", sat=.7, mean=(.165, .135, .105)),
        "bark_jungle": lambda: bark("bark_smooth", sat=.8, mean=(.185, .150, .110), moss=.25),
        "bark_dry": lambda: bark("bark_cedar", sat=.55, mean=(.225, .175, .135)),
        "bark_palm": lambda: bark("bark_palm", sat=.8, mean=(.175, .135, .10)),
        "spruce": spruce, "spruce_snow": lambda: spruce(True), "larch": larch, "pine": pine, "juniper": juniper,
        "beech": lambda: broad(12, A("beech", (.42, .205, .040), (.27, .095, .025)), [(1, 1, 1), (1.15, 1.25, .9), (.8, .72, .7), (1.05, .85, .8), (.62, .95, .7)], .066, twigs=16, per=23, side=.78, sub=5, flat=.42, aspect=.80, bend=.45, bark=(.14, .115, .095), thin=.8, ragged=.35),
        "maple": lambda: broad(13, A("maple", (.52, .235, .035), (.42, .080, .020), .5), [(1, 1, 1), (1.12, 1.35, .8), (.92, .62, .8), (.75, .45, .9), (1.05, .9, .9)], .090, twigs=14, per=16, side=.68, sub=4, flat=.46, aspect=1.0, bend=.6, bark=(.15, .115, .085), petiole=.8, thin=.8, ragged=.35),
        "oak": lambda: broad(14, A("oak", (.285, .175, .045), (.20, .095, .030)), [(1, 1, 1), (.78, 1.0, .7), (1.2, 1.1, .9), (.85, .72, .75)], .080, twigs=16, per=20, side=.76, sub=5, flat=.5, aspect=.85, bend=.5, bark=(.13, .105, .08), thin=.85, ragged=.40),
        "birch": lambda: broad(15, A("birch", (.52, .36, .045), (.40, .21, .035), .35), [(1, 1, 1), (1.1, 1.05, .8), (.72, .86, .8), (1.05, .82, .8)], .050, twigs=17, per=27, side=.76, sub=5, pull=(0, -.35, 0), flat=.5, aspect=.95, bend=.4, bark=(.085, .055, .045), thin=.65, ragged=.45),
        "twigs": twigs,
        "leafy": lambda: broad(17, A("round", (.125, .205, .045), (.17, .19, .05), .3), [(1, 1, 1), (1.25, 1.2, .9), (.78, .85, .9), (1.1, 1.1, .7)], .066, twigs=15, per=22, side=.66, sub=4, flat=.48, aspect=.88, bend=.5, thin=.8, ragged=.40),
        "dark": lambda: broad(18, A("beech", (.062, .115, .030), (.095, .125, .035), .3), [(1, 1, 1), (1.3, 1.25, .9), (.75, .82, .9), (1.45, 1.5, .9)], .088, twigs=14, per=18, side=.70, sub=4, flat=.5, aspect=.75, bend=.6, thin=.85, ragged=.35),
        "scrub": scrub, "feather": feather, "frond_date": fronds_date,
        "frond_fern": lambda: paste(frond([(1, 1, 1), (1.12, 1.1, .9), (.88, .92, .95)], 23), frond([(1.0, .9, 1.0), (1.35, .85, .9), (.9, .75, .9)], 24, .5, 27, col=(.26, .155, .050))),
        "banana": banana, "bamboo": bamboo, "grass": grass, "grass_dry": grass_dry, "heather": heather, "gorse": gorse, "flowers": flowers, "blade": blade, "liana": liana,
        "wood_a": lambda: scan("dead_tree_trunk_02"), "wood_b": lambda: scan("dead_tree_trunk"), "wood_c": lambda: scan("tree_stump_01")}[name]()


def imp(p, high=True, w=GRID[0], h=GRID[1]):
    open(p + ".import", "w").write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://{os.path.relpath(p, '.')}"

[params]

compress/mode=2
compress/high_quality={"true" if high else "false"}
compress/channel_pack=0
mipmaps/generate=true
slices/horizontal={w}
slices/vertical={h}
''')


def main(only, prev):
    import time
    os.makedirs(OUT, exist_ok=True)
    cache = "/tmp/plants/layers"
    os.makedirs(cache, exist_ok=True)
    W, H = GRID
    A, M = np.zeros((H * PX, W * PX, 4), np.float32), np.zeros((H * PX // 2, W * PX // 2, 4), np.float32)
    A[..., 3], M[..., :3] = 0, (.5, .5, 1)
    for k, n in enumerate(LAYERS):
        f = f"{cache}/{n}.npz"
        if n in only or not os.path.exists(f):
            t = time.time()
            a, m = make(n)
            np.savez_compressed(f, a=(np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), m=(np.clip(m, 0, 1) * 255 + .5).astype(np.uint8))
            s = a[..., 3] > .5
            print(k, n, "covers %.0f%%" % (s.mean() * 100), "colour", lin(a[..., :3][s]).mean(0).round(3), "%.0f s" % (time.time() - t), flush=True)
        z = np.load(f)
        a, m = z["a"].astype(np.float32) / 255, z["m"].astype(np.float32) / 255
        y, x = k // W, k % W
        A[y * PX:(y + 1) * PX, x * PX:(x + 1) * PX] = a
        m = m.reshape(PX // 2, 2, PX // 2, 2, 4).mean((1, 3))
        M[y * PX // 2:(y + 1) * PX // 2, x * PX // 2:(x + 1) * PX // 2] = m
    for n, d in (("albedo", A), ("normal", M)):
        p = f"{OUT}/leaves_{n}.png"
        Image.fromarray((np.clip(d, 0, 1) * 255 + .5).astype(np.uint8)).save(p, optimize=True)
        print(p, os.path.getsize(p) // 1024, "KB")
        imp(p)
    if prev:
        q = [LAYERS.index(n) for n in only] or range(len(LAYERS))
        T = []
        bg = np.array([.45, .55, .72])
        for k in q:
            y, x = (k // W) * PX, (k % W) * PX
            a = A[y:y + PX, x:x + PX]
            T.append(np.pad(a[..., :3] * a[..., 3:] + bg * (1 - a[..., 3:]), ((3, 3), (3, 3), (0, 0))))
        c = min(len(T), 4 if len(T) < 13 else 6)
        T += [np.zeros_like(T[0])] * (-len(T) % c)
        im = np.vstack([np.hstack(T[i:i + c]) for i in range(0, len(T), c)])
        im = Image.fromarray((im * 255).astype(np.uint8))
        if im.width > 1560:
            im = im.resize((1560, 1560 * im.height // im.width), Image.LANCZOS)
        im.save(prev, quality=90)


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if "=" not in x]
    o = dict(x.split("=", 1) for x in sys.argv[1:] if "=" in x)
    main(a, o.get("preview"))

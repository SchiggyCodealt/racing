"""wild_crops.py (v8.3): what people plant: vines, wheat, maize, sunflowers, lavender, hedges, and Monaco's garden trees for the wild kit.
Two halves of wild_leaves.py and wild_trees.py that would make those too long:
  PICTURES   {layer: maker} of the layers 36 .. 47 of the wild texture array (six of them are Monaco's own, taken over as they are)
  row(), tile()   models that stand side by side in fields: a piece of a row LONG m long (vines, lavender, hedges), a square SIDE m wide (corn).
Fields: the pieces lie along x; world/wild/plants.gd turns them with the field and draws a plain ridge or slab of their colour far away."""
import math
import os

import numpy as np
from PIL import Image, ImageDraw

LONG, SIDE = 8.0, 8.0
UP = np.array([0., 1, 0])
MONACO = ["bark_palm", "bark_pine", "bark_plane", "bark_olive", "frond_date", "fan", "pine", "plane", "dark", "olive", "cypress", "oleander", "bougain", "hedge", "blade", "flowers", "grass", "scrub", "feather", "light"]


# ---- pictures -------------------------------------------------------------------------------------
def taken(name):
    """a layer of Monaco's array (leaves.py; 5 x 4 of 512 px)"""
    d = "assets/real/models/plants/leaves_"
    k = MONACO.index(name)
    box = (k % 5 * 512, k // 5 * 512, k % 5 * 512 + 512, k // 5 * 512 + 512)
    a, n = [np.asarray(Image.open(d + q + ".png").convert("RGBA").crop(box)).astype(np.float32) / 255 for q in ("albedo", "normal")]
    return a, n


def round_strip(s, W, box, px, ao=10, reach=.12, dark=.45):
    """a picture W m wide whose left and right edges meet: every part once more on either side"""
    import wild_leaves as L
    P = s.parts()
    P = P + [p.moved(t=(W, 0, 0)) for p in P] + [p.moved(t=(-W, 0, 0)) for p in P]
    return L.layer(L.take(P, box=box, px=px, ao=ao, reach=reach), dark)


def ear(seed, col):
    """an ear of wheat, its awns spread"""
    import wild_leaves as L
    r = np.random.default_rng(seed)
    S = 512
    im, sh = Image.new("L", (S, S)), Image.new("L", (S, S), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    for k in range(26):
        f = k / 26
        y = S * (.98 - .62 * f)
        for sg in (-1, 1):
            a = sg * r.uniform(.12, .42) * (1.1 - .5 * f)
            q = S * r.uniform(.30, .42)
            d.line([(S / 2, y), (S / 2 + math.sin(a) * q, y - math.cos(a) * q)], fill=190, width=3)
            c = np.array([S / 2 + sg * S * .035, y - S * .02])
            u = np.array([math.sin(a), -math.cos(a)])
            v = np.array([-u[1], u[0]])
            P = [tuple(c + u * S * .050 * math.cos(t) + v * S * .026 * math.sin(t)) for t in np.linspace(0, 6.283, 14)]
            d.polygon(P, fill=255)
            e.polygon(P, fill=int(np.clip(128 + r.normal(0, 24) - sg * 14, 40, 220)))
    A = np.asarray(im.resize((128, 128), Image.BOX)).astype(np.float32) / 255
    t = np.asarray(sh.resize((128, 128), Image.BOX)).astype(np.float32) / 128
    y, x = np.mgrid[0:128, 0:128] / 64 - 1
    N = L.nz(np.dstack([x * 3, 0 * x, np.ones_like(x)]))
    return dict(d=np.clip(np.array(col) * t[..., None], .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def grain():
    """Upper half: ripe wheat, 1.8 m of it, 0.9 m high; lower half: maize in the tassel, 4.4 m wide, 2.2 m high. Both go on to the left and right."""
    import wild_leaves as L
    s = L.Sprig(201)
    r = s.r
    W = 2.0
    pics = [ear(1, (.52, .37, .14)), ear(2, (.60, .43, .17)), ear(3, (.42, .31, .11))]
    ph = L.photo("blade_a", (1, 1, 1), .8)
    ph["d"] = np.clip(ph["d"] / ph["d"][ph["a"] > .5].mean(0) * .25, 0, 1)
    for k in range(330):
        z = r.uniform(-.3, .3)
        c, h = r.uniform(-W / 2, W / 2), r.uniform(.66, .86) * (1 - .10 * (z < 0))
        col = np.array([(.50, .37, .15), (.42, .33, .12), (.58, .43, .19), (.33, .32, .12)][r.integers(4)])
        q = L.curve(r, (c, 0, z), (r.normal(0, .07), 1, 0), h, 6, .025, (r.normal(0, .12), 0, 0))
        s.twig(q, .0050, .0030, L.rod(L.tone(r, col, .16)), name="st%d" % (k % 9), sides=3)
        p, d = L.on(q, .999)
        l = r.uniform(.17, .23)
        i = r.integers(3)
        s.leaf("e%d" % i, pics[i], p - d * .02, L.nz(d + [r.normal(0, .35), 0, 0]), (r.normal(0, .4), .1, 1), l, l * .85, L.tone(r, (1, 1, 1), .16, .05), r.uniform(0, 1.1), 0, seg=3)
        if k % 3 == 0:
            p, d = L.on(q, r.uniform(.2, .6))
            a = r.choice([-1, 1]) * r.uniform(.4, 1.1)
            l = r.uniform(.2, .4)
            s.leaf("b", ph, p, (math.sin(a), math.cos(a), 0), (.3, .4, 1), l, l * .35, L.tone(r, (1.9, 1.45, .70), .2, .08), r.uniform(.6, 1.8), 0, seg=4)
    a = round_strip(s, W, (-1, 0, 1, 1), (512, 256))
    s = L.Sprig(202)
    r = s.r
    W = 4.4
    leafpic = L.photo("blade_b", (1, 1, 1), .8)
    leafpic["d"] = np.clip(leafpic["d"] / leafpic["d"][leafpic["a"] > .5].mean(0) * .25, 0, 1)
    tassel = L.plume((.50, .38, .17), 11, 46)
    for k in range(22):
        c, z, h = (k + r.uniform(.25, .75)) / 22 * W - W / 2, r.uniform(-.35, .35), r.uniform(1.72, 2.0)
        q = L.curve(r, (c, 0, z), (r.normal(0, .04), 1, 0), h, 8, .02)
        s.twig(q, .017, .009, L.rod(L.tone(r, (.17, .24, .07), .1)), name="ms%d" % (k % 5), sides=5)
        for m in range(11):
            f = .06 + .90 * m / 11
            p, d = L.on(q, f)
            sg = 1 if m % 2 else -1
            l = (.55 + .45 * math.sin(math.pi * min(1, f * 1.1))) * r.uniform(.75, 1.05)
            col = (.40, .62, .18) if f > .22 else (.95, .78, .34)
            s.leaf("ml", leafpic, p, L.nz([sg * r.uniform(.5, .9), .95, r.normal(0, .35)]), (-sg * .7, .5, r.uniform(.6, 1.3)), l, l * 2.4, L.tone(r, col, .18, .05), r.uniform(1.3, 2.4), 0, seg=7)
        p, d = L.on(q, .999)
        s.leaf("mt", tassel, p, d, (r.normal(0, .3), .1, 1), .36, .22, L.tone(r, (1, 1, 1), .14), .3, 0, seg=2)
        if r.random() < .8:
            p, d = L.on(q, .5)
            s.leaf("mc", leafpic, p, L.nz([r.choice([-1, 1]) * .25, 1, .2]), (0, 0, 1), .30, .9, L.tone(r, (.70, .80, .30), .1), .1, .5, seg=3)
    b = round_strip(s, W, (-2.2, 0, 2.2, 2.2), (512, 256), reach=.3)
    return L.stack(a, b)


def disc(seed, petals=34):
    """a sunflower's head from the front"""
    import wild_leaves as L
    r = np.random.default_rng(seed)
    S = 512
    im, sh = Image.new("L", (S, S)), Image.new("L", (S, S), 128)
    d, e = ImageDraw.Draw(im), ImageDraw.Draw(sh)
    for ring in (0, 1):
        for k in range(petals // 2 + 6):
            a = 6.283 * (k + ring * .5 + r.normal(0, .12)) / (petals // 2 + 6)
            u, v = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
            l, w = S * .47 * r.uniform(.82, 1.0), S * .060
            P = [tuple(np.array([S / 2, S / 2]) + u * l * t + v * w * math.sin(math.pi * t ** 1.4) ** .8 * g) for g, T in ((1, np.linspace(0, 1, 10)), (-1, np.linspace(1, 0, 10))) for t in T]
            d.polygon(P, fill=255)
            e.polygon(P, fill=int(np.clip(128 + r.normal(0, 16) - 26 * (1 - ring), 50, 200)))
    A = np.asarray(im.resize((160, 160), Image.BOX)).astype(np.float32) / 255
    t = np.asarray(sh.resize((160, 160), Image.BOX)).astype(np.float32) / 128
    y, x = np.mgrid[0:160, 0:160] / 80 - 1
    q = np.hypot(x, y)
    rgb = np.array([.80, .44, .012]) * (t * (.72 + .36 * q))[..., None]
    m = np.clip((.50 - q) * 24, 0, 1)[..., None]
    core = np.array([.060, .034, .014]) * (1 + .5 * L.noise(r, 160, 160, 1.4))[..., None] + np.array([.15, .085, .015]) * np.exp(-((q - .40) / .08) ** 2)[..., None] + np.array([.035, .040, .008]) * np.exp(-(q / .16) ** 2)[..., None]
    rgb = rgb * (1 - m) + core * m
    A = np.maximum(A, m[..., 0])
    N = L.nz(np.dstack([x * .5 * (q < .5), -y * .5 * (q < .5), np.ones_like(x)]))
    return dict(d=np.clip(rgb, .002, 1).astype(np.float32), a=A, n=(N * .5 + .5).astype(np.float32), alpha=True)


def sunflower(s, x, h, seed, side, leafy):
    """one plant standing at x; side: 1 its face, -1 its back, 0 no head"""
    import wild_leaves as L
    r = np.random.default_rng(seed)
    lv = [L.drawn("big", 11, (.115, .190, .040), (.16, .18, .05), .25), L.drawn("big", 12, (.090, .160, .036), (.13, .15, .04), .25)]
    q = L.curve(r, (x, 0, 0), (r.normal(0, .02), 1, 0), h, 8, .018)
    s.twig(q, .014, .010, L.rod((.17, .23, .08)), name="sw", sides=6)
    for m in range(leafy):
        f = .16 + .78 * m / leafy
        p, d = L.on(q, f)
        a = m * 2.4 + r.normal(0, .3)
        l = (.31 + .10 * math.sin(math.pi * f)) * r.uniform(.85, 1.15)
        o = L.nz([math.cos(a), .35, math.sin(a)])
        i = r.integers(2)
        c = L.tone(r, (1, 1, 1) if f > .28 else (1.7, 1.2, .8), .16)
        s.twig([p, p + o * .10], .005, .004, L.rod((.17, .23, .08)), name="sw", sides=3)
        s.leaf("sl%d" % i, lv[i], p + o * .09, L.nz(o + [0, -.35, 0]), L.nz([0, .8, .7]), l, l * .95, c, .9, .1, seg=4)
    if side:
        p, d = L.on(q, .999)
        l = r.uniform(.36, .42)
        z = L.nz([r.normal(0, .18), -.20 + r.normal(0, .12), 1.])
        u = L.nz(np.cross(z, [1, 0, 0]))
        if side > 0:
            s.leaf("sd%d" % (seed % 2), disc(seed % 2), p - u * l * .5 + z * .05, u, z, l, l, L.tone(r, (1, 1, 1), .08, .03), 0, 0, seg=1)
        else:   # (green behind, the petals' tips round it)
            s.leaf("sd%d" % (seed % 2), disc(seed % 2), p - u * l * .5 + z * .03, u, z, l, l, (.55, .50, .8), 0, 0, seg=1)
            s.leaf("sb", L.drawn("round", 9, (.17, .235, .075), (.15, .19, .06), .2), p - u * l * .33 + z * .06, u, z, l * .66, l * .92, 0, 0, 0, seg=1)


def blooms():
    """Upper half, in quarters 0.85 m wide and 1.7 m high: a sunflower, another, one from behind, one without a head.
    Lower half: lavender in flower, 1.6 m of it, 0.8 m high, going on to the left and right."""
    import wild_leaves as L
    out = []
    for k, (side, leafy, h) in enumerate(((1, 15, 1.47), (1, 13, 1.36), (-1, 15, 1.44), (0, 19, 1.38))):
        s = L.Sprig(210 + k)
        sunflower(s, 0, h, 220 + k, side, leafy)
        o = L.take(s.parts(), box=(-.425, 0, .425, 1.7), px=(128, 256), ao=12, reach=.2)
        o.a[:, :1] = 0
        o.a[:, -1:] = 0
        out.append(L.layer(o, .45))
    upper = L.paste(*out)
    s = L.Sprig(230)
    r = s.r
    W = 2.0
    pics = [L.spike((.140, .085, .300), (.090, .100, .110), 21), L.spike((.175, .110, .360), (.095, .105, .110), 22), L.spike((.105, .065, .235), (.085, .095, .100), 23)]
    ph = L.photo("blade_a", (1, 1, 1), .3)
    ph["d"] = np.clip(ph["d"] / ph["d"][ph["a"] > .5].mean(0) * .25, 0, 1)
    for k in range(300):   # (grey-green leaves below)
        c, l, a = r.uniform(-1, 1), r.uniform(.25, .52), r.normal(0, .5)
        s.leaf("g", ph, (c, -.02, r.uniform(-.25, .25)), (math.sin(a), math.cos(a), 0), (r.normal(0, .5), .2, 1), l, l * .35, L.tone(r, (.56, .64, .46), .18, .05), r.uniform(0, .5), 0, seg=3)
    for k in range(400):
        c = r.uniform(-1, 1)
        l = r.uniform(.58, .95) * r.uniform(.85, 1)
        q = L.curve(r, (c, 0, r.uniform(-.3, .3)), (r.normal(0, .16), 1, 0), l * .82, 5, .03)
        s.twig(q, .0035, .0028, L.rod((.15, .18, .10)), sides=3)
        p, d = L.on(q, .999)
        i = r.integers(3)
        h = r.uniform(.15, .24)
        s.leaf("v%d" % i, pics[i], p - d * h * .25, L.nz(d + [r.normal(0, .12), 0, 0]), (r.normal(0, .3), .1, 1), h, h * .42, L.tone(r, (1, 1, 1), .20, .07), .15, 0, seg=2)
    return L.stack(upper, round_strip(s, W, (-1, 0, 1, 1), (512, 256)))


def vine():
    """A vine's shoots: lobed leaves, green, some yellowing, dark grapes under them."""
    import wild_leaves as L
    A = [L.drawn("maple", i, (.150, .220, .040), (.24, .22, .045), .30) for i in range(3)]
    berry = L.drawn("round", 31, (.040, .022, .060), (.055, .040, .085), .4)

    def grapes(s, lines):
        r = s.r
        for q, _ in lines[1:11]:
            if r.random() < .55:
                p, _d = L.on(q, r.uniform(.2, .8))
                for k in range(26):
                    f = r.random()
                    c = p + [r.normal(0, .020) * (1 - f * .7), -.02 - .13 * f, .10 + r.uniform(0, .02)]
                    s.leaf("gr", berry, c, (0, 1, 0), (r.normal(0, .3), r.normal(0, .3), 1), .028, .027, L.tone(r, (1, 1, 1), .25, .1), .3, 0, seg=1)
    return L.broad(240, A, [(1, 1, 1), (1.18, 1.12, .8), (.80, .86, .9), (1.45, 1.15, .7)], .118, twigs=13, per=11, side=.66, sub=3, flat=.52, aspect=1.05, bend=.6, bark=(.16, .12, .06), petiole=.7, ragged=.35, extra=grapes)


def flowers2():
    """Quarters, half a metre each: thrift (pink heads over a cushion), poppies, cow parsley, willowherb."""
    import wild_leaves as L
    g = [(.50, .74, .20), (.62, .80, .26), (.42, .62, .18), (1.05, .92, .46)]
    fine = [(.34, .54, .20), (.42, .60, .22), (.30, .46, .18)]
    lf = [L.drawn("small", 3, (.075, .125, .035), (.11, .14, .045), .2), L.drawn("lance", 4, (.080, .130, .036), (.10, .13, .045), .2)]
    pom = [L.bloom(26, (.56, .20, .34), (.46, .15, .27), k, .34) for k in (41, 42)]
    a = L.bed(241, pom, .085, 24, lf[1:], fine, .66, many=130)
    b = L.bed(242, [L.bloom(5, (.60, .035, .014), (.020, .014, .014), 43, 1.25), L.bloom(4, (.66, .055, .018), (.018, .012, .012), 44, 1.5)], .105, 9, lf, g, .84, many=34)
    # umbels: many tiny heads on rays
    s = L.Sprig(243)
    r = s.r
    ph = L.photo("blade_a", (1, 1, 1), .8)
    ph["d"] = np.clip(ph["d"] / ph["d"][ph["a"] > .5].mean(0) * .25, 0, 1)
    fern = L.pinna(9, (.110, .180, .045), .34, 5, .3)
    dot = L.bloom(9, (.62, .62, .56), (.50, .52, .36), 45, .5)
    for k in range(26):
        c, l, an = r.uniform(-.46, .46), r.uniform(.3, .62), r.normal(0, .3)
        s.leaf("g", ph, (c, -.01, 0), (math.sin(an), math.cos(an), 0), (r.normal(0, .8), .1, 1), l, l * 1.1, L.tone(r, g[r.integers(4)], .18, .05), r.uniform(.2, 1), 0, seg=4)
    for k in range(20):
        c, l, an = r.uniform(-.42, .42), r.uniform(.18, .30), r.normal(0, .8)
        s.leaf("f", fern, (c, r.uniform(0, .25), 0), (math.sin(an), math.cos(an), .2), (r.normal(0, .4), .4, 1), l, l * .8, L.tone(r, (1, 1, 1), .15), .4, .1)
    stem = L.rod((.13, .19, .07))
    for k in range(7):
        q = L.curve(r, ((k + r.random()) / 7 * .84 - .42, 0, .05), (r.normal(0, .10), 1, .03), r.uniform(.55, .80), 7, .04)
        s.twig(q, .0050, .003, stem, sides=4)
        for f in (.999, r.uniform(.6, .8)):
            p, d = L.on(q, f)
            R = .085 * (1 if f > .9 else .6)
            off = np.zeros(3) if f > .9 else np.array([r.choice([-1, 1]) * .10, .11, 0])
            if f < .9:
                s.twig([p, p + off], .003, .002, stem, sides=3)
            for m in range(15):
                t, w = m * 2.4, R * math.sqrt((m + .5) / 15)
                e = p + off + np.array([math.cos(t) * w, .055 - w * w * 2.2, math.sin(t) * w])
                s.twig([p + off, e], .0014, .001, stem, sides=3)
                s.leaf("d", dot, e + [0, -.018, .01], (0, 1, 0), (0, .8, 1), .036, .040, L.tone(r, (1, 1, 1), .10, .03), 0, 0, seg=1)
    o = L.take(s.parts(), box=(-.5, 0, .5, 1), px=256, ao=10, reach=.08)
    o.a[:3] = 0
    o.a[:, :3] = 0
    o.a[:, -3:] = 0
    c = L.layer(o, .4)
    d = L.bed(244, [L.bloom(4, (.42, .070, .27), (.50, .30, .40), 46, 1.2), L.bloom(4, (.50, .10, .33), (.50, .30, .40), 47, 1.1)], .050, 9, lf[1:], g, .95, spire=True, many=30)
    return L.stack(L.paste(a, b), L.paste(c, d))


PICTURES = {"cypress": lambda: taken("cypress"), "olive": lambda: taken("olive"), "plane": lambda: taken("plane"), "fan": lambda: taken("fan"), "oleander": lambda: taken("oleander"), "bougain": lambda: taken("bougain"),
            "bark_plane": lambda: taken("bark_plane"), "hedge": lambda: taken("hedge"), "vine": vine, "grain": grain, "blooms": blooms, "flowers2": flowers2}


# ---- pieces of a field -----------------------------------------------------------------------------
def strip(m, a, b, h, layer, u, v, up=UP, n=UP, ao=(.45, 1), flex=(0, 1), phase=0.):
    """a standing picture from a to b (on the ground), h high along `up`; u: from, to (goes on beyond 1); v: foot, top"""
    a, b, up = np.asarray(a, float), np.asarray(b, float), np.asarray(up, float)
    m.add([a, b, a + up * h, b + up * h], [n] * 4, [(u[0], v[0]), (u[1], v[0]), (u[0], v[1]), (u[1], v[1])], layer,
          [(ao[0], phase, flex[0], 1)] * 2 + [(ao[1], phase, flex[1], 1)] * 2, [0, 2, 1, 1, 2, 3])


def bed_of(m, y, layer, u, v, k, shade, S):
    """what one sees between the plants from above: the picture's part v, to and fro in k strips, lying at y (without holes)"""
    z = np.linspace(-S, S, k + 1)
    for i in range(k):
        q = (v[0], v[1]) if i % 2 else (v[1], v[0])
        m.add([(-S, y, z[i]), (S, y, z[i]), (-S, y, z[i + 1]), (S, y, z[i + 1])], [UP] * 4, [(u[0], q[0]), (u[1], q[0]), (u[0], q[1]), (u[1], q[1])], layer, [(shade, .1, 0, 0)] * 4, [0, 2, 1, 1, 2, 3])


def tile(sp, seed, lod):
    """SIDE x SIDE m (or side) of corn, maize or sunflowers in rows along x."""
    import wild_trees as W
    r = np.random.default_rng(seed)
    m = W.Mesh()
    side, what = sp.get("side", SIDE), sp["crop"]
    S, few = side / 2, side / SIDE
    if what == "sunflower":
        la = W.LA["blooms"]
        rows = round(9 * few)
        for i in range(rows):
            z = -S + (i + .5) * side / rows
            if lod == 0:
                n = round(14 * few)
                for k in range(n):
                    x = -S + (k + r.uniform(.25, .75)) * side / n
                    h, w = 1.75 * r.uniform(.86, 1.10), .88 * r.uniform(.9, 1.1)
                    c = r.integers(2) * .25
                    a = r.normal(0, .16)
                    d = np.array([math.cos(a), 0, math.sin(a)]) * w / 2
                    t = W.nz(UP + [r.normal(0, .04), 0, r.normal(0, .04)])
                    o = np.array([x, -.03, z + r.normal(0, .06)])
                    ph = r.random()
                    strip(m, o - d, o + d, h, la, (c, c + .25), (.497, .008), t, W.nz([0, .7, .8]), (.40, 1), (0, .8), ph)
                    a += 1.57 + r.normal(0, .3)
                    d = np.array([math.cos(a), 0, math.sin(a)]) * w / 2
                    strip(m, o - d, o + d, h * .98, la, (.75, 1.), (.497, .008), t, W.nz([math.cos(a) * .3, .9, .3]), (.35, .85), (0, .8), ph)
            elif i % 2 == 0:
                for k in range(round(5 * few)):
                    x = -S + (k + r.uniform(.3, .7)) * side / round(5 * few)
                    o, d = np.array([x, 0, z + r.normal(0, .15)]), np.array([.88, 0, r.normal(0, .08)])
                    strip(m, o - d, o + d, 1.75 * r.uniform(.92, 1.05), la, (0, .5), (.497, .008), UP, W.nz([0, .8, .6]), (.45, 1), (0, .6), r.random())
        bed_of(m, .95 if lod == 0 else 1.25, la, (0, .25) if lod == 0 else (0, .25), (.17, .20), 1, .34 if lod == 0 else .60, S)
        return m
    la = W.LA["grain"]
    wheat = what == "wheat"
    H, wide = (.98, 2.0) if wheat else (2.35, 4.4)
    foot, top = (.496, .006) if wheat else (.996, .508)
    rows, across = ((13, 5) if lod == 0 else (5, 2)) if wheat else ((10, 4) if lod == 0 else (4, 2))
    rows, across = max(2, round(rows * few)), max(1, round(across * few))
    for i in range(rows):
        z = -S + (i + .5) * side / rows
        for k in range(2):
            u = r.random()
            q = z + r.normal(0, .10)
            a, b = np.array([-S + k * S, -.03, q + r.normal(0, .08)]), np.array([-S + (k + 1) * S, -.03, q + r.normal(0, .08)])
            t = W.nz(UP + [0, 0, r.normal(0, .12)])
            strip(m, a, b, H * r.uniform(.90, 1.06), la, (u, u + S / wide), (foot, top), t, W.nz([0, 1, t[2] * 2]), (.38, 1), (0, .8 if wheat else .6), r.random())
    for i in range(across):
        x = -S + (i + r.uniform(.3, .7)) * side / across
        u = r.random()
        strip(m, (x, -.03, -S), (x + r.normal(0, .3), -.03, S), H * r.uniform(.90, 1.02), la, (u, u + side / wide), (foot, top), UP, W.nz([r.normal(0, .3), 1, 0]), (.38, 1), (0, .8 if wheat else .6), r.random())
    if wheat:
        bed_of(m, .62 if lod == 0 else .80, la, (0, side / 1.33), (.17, .04), 8 if lod == 0 else 4, .55 if lod == 0 else .85, S)
    else:
        bed_of(m, 1.15 if lod == 0 else 1.75, la, (0, side / 1.6), (.90, .68), 4, .30 if lod == 0 else .55, S)
    return m


def row(sp, seed, lod):
    """LONG m (or long) of a row along x: vines on their wires, lavender, a country hedge; far fields: several rows, step m apart."""
    import wild_trees as W
    m = W.Mesh()
    n = sp.get("rows", 1)
    for i in range(n):
        o = one_row(sp, seed + i, max(lod, int(n > 1)))
        m.add([np.array(p) + [0, 0, (i - (n - 1) / 2) * sp.get("step", 0)] for p in o.P], o.N, o.U, 0, o.C, o.I)
        m.L[-len(o.L):] = o.L
    return m


def one_row(sp, seed, lod):
    import wild_trees as W
    r = np.random.default_rng(seed)
    m = W.Mesh()
    long, what = sp.get("long", LONG), sp["crop"]
    S, few = long / 2, long / LONG
    if what == "vine":
        la, bark = W.LA["vine"], W.LA["bark_dry"]
        for x in np.arange(-S + .02, S - .5, 4.0):   # posts
            m.tube([(x, -.1, 0), (x, 1.62, 0)], [.045, .04], 5 if lod == 0 else 3, bark, .7, ao=[.6, 1], flex=(0, 0))
        if lod == 0:
            for i in range(round(7 * few)):
                x = -S + (i + .5) * long / round(7 * few) + r.normal(0, .06)
                m.tube([(x, -.05, 0), (x + r.normal(0, .06), .35, r.normal(0, .04)), (x + r.normal(0, .10), .75, 0)], [.036, .026, .030], 4, bark, .4, ao=[.5, .7, .5], flex=(0, .1))
        n, s0 = (round(sp["cards"] * few), .66) if lod == 0 else (round(15 * few), 1.30)
        for i in range(n):
            x = -S + (i + r.uniform(0, 1)) * long / n
            f = r.random() if lod == 0 else .35 + .3 * r.random()   # (0 low .. 1 the shoots on top)
            y = .52 + .92 * f
            z = r.normal(0, .13)
            d = W.nz([r.normal(0, .5), .9 if f > .55 else r.uniform(-.2, .9), r.normal(0, .35)])
            face = np.array([r.normal(0, .45), .25, 1. if r.random() < .5 else -1.])
            sd = W.nz(np.cross(d, face))
            s = s0 * r.uniform(.8, 1.2) * (1 if f < .8 else .85)
            lit = .40 + .60 * f
            m.card(np.array([x, y, z]) - d * s * .45, d, sd, s, s, la, centre=np.array([x, .75, -z * 2]), round_=.6, ao=(lit * .75, lit), flex=(.2, .3 + .5 * f), phase=r.random(), bend=.2, seg=1)
        return m
    if what == "lavender":
        la = W.LA["blooms"]
        v = (.994, .520)
        if lod:
            for sg in (-1, 1):
                u = r.random()
                strip(m, (-S, 0, sg * .12), (S, 0, sg * .12), .66, la, (u, u + 5 * few), v, W.nz([0, 1, sg * .42]), W.nz([0, .9, sg * .5]), (.5, 1), (0, .6), r.random())
            u = r.random()
            strip(m, (-S, 0, 0), (S, 0, 0), .74, la, (u, u + 5 * few), v, UP, UP, (.5, 1), (0, .6), r.random())
            return m
        for i in range(round(11 * few)):
            x = -S + (i + .5) * long / round(11 * few) + r.normal(0, .04)
            k = r.uniform(.86, 1.12)
            for j in range(6):
                a = j * 1.047 + r.normal(0, .2)
                o = np.array([math.cos(a), 0, math.sin(a)])
                d = np.array([-o[2], 0, o[0]]) * .42 * k
                u = r.random()
                e = .52 if j % 2 else .20
                c = np.array([x, -.03, 0]) + o * .10
                strip(m, c - d, c + d, .70 * k, la, (u, u + .42), v, W.nz(UP + o * e), W.nz(UP + o * .55), (.42, 1), (0, .8), r.random())
        return m
    # a hedge: a closed body, uneven, and twigs standing out of it all over
    la = W.LA["hedge"]
    H, D = sp["h"], sp["deep"] / 2
    k = round((6 if lod == 0 else 3) * few + .1)
    X = np.linspace(-S, S, k + 1)
    q = [1.] + list(1 + r.normal(0, sp.get("uneven", .07), k - 1)) + [1.]
    pr = [(-D * .92, 0), (-D, H * .55), (-D * .62, H * .93), (D * .62, H * .93), (D, H * .55), (D * .92, 0)]
    if lod:
        pr = [(-D * .95, 0), (-D * .8, H * .9), (D * .8, H * .9), (D * .95, 0)]
    c = np.array([0, H * .45, 0])
    P, N, U, C, I = [], [], [], [], []
    for i, x in enumerate(X):
        run = 0
        for j, (z, y) in enumerate(pr):
            run += 0 if j == 0 else math.hypot(z - pr[j - 1][0], y - pr[j - 1][1])
            p = np.array([x, y * q[i], z * (2 - q[i])])
            P.append(p)
            N.append(W.nz([0, (y - c[1]) * .9 + .15, z]))
            U.append((x / 1.3 - 1, run / 1.3))   # (never beyond 2.5: that means bamboo to the shader)
            C.append((.22 + .48 * min(1, y / H), .1, 0, 0))
    w = len(pr)
    for i in range(k):
        for j in range(w - 1):
            a = i * w + j
            I += [a, a + 1, a + w, a + 1, a + w + 1, a + w]
    m.add(P, N, U, la, C, I)
    leaves = [W.LA[x] for x in sp["leaf"]]
    n, s0 = (round(sp["cards"] * few), sp["card"]) if lod == 0 else (round(sp["cards"] * few / 6), sp["card"] * 1.9)
    for i in range(n):
        x = r.uniform(-S, S)
        a = r.uniform(-.25, math.pi + .25)
        o = np.array([0, max(math.sin(a), -.1), math.cos(a)])
        y = H * (.42 + .52 * o[1]) if r.random() < .8 else H * r.uniform(.05, .4)
        p = np.array([x, y, o[2] * D * .95])
        d = W.nz(o * .8 + UP * sp.get("up", .5) + r.normal(0, .35, 3))
        s = s0 * r.uniform(.6, 1.3)
        lit = .45 + .55 * min(1, y / H)
        m.card(p - d * s * .45, d, W.nz(np.cross(d, r.normal(0, 1, 3) + [0, 0, .5])), s, s, leaves[r.integers(len(leaves))], centre=np.array([x, H * .35, 0]), round_=.75, ao=(lit * .7, lit), flex=(.1, .5), phase=r.random(), bend=.2, seg=1)
    return m


# far: what is left of it beyond the light model: [width, height, length, rows, m between them] of its ridges, or of its slab [side, height, side].
# Variants: 0 the usual piece, 1 half of it (to fill a field to its edge), 2 a large one for fields that are always far away, 3 (corn) a quarter, for the edge by the road
def pieces(wide, high, step, **o):
    return dict(o, kind="row", far=[wide, high, LONG, 1, step], vary=[dict(long=LONG / 2, far=[wide, high, LONG / 2, 1, step]),
                                                                       dict(long=LONG * 2, rows=3, step=step, far=[wide, high, LONG * 2, 3, step])])


def squares(high, **o):
    return dict(o, kind="tile", far=[SIDE, high, SIDE], vary=[dict(side=SIDE / 2, far=[SIDE / 2, high, SIDE / 2]), dict(side=SIDE * 2, far=[SIDE * 2, high, SIDE * 2]),
                                                                         dict(side=SIDE / 4, far=[SIDE / 4, high, SIDE / 4])])


FIELD = {
    "vine": pieces(.74, 1.55, 2.4, crop="vine", cards=78),
    "lavender": pieces(1.15, .60, 1.7, crop="lavender"),
    "wheat": squares(.90, crop="wheat"),
    "maize": squares(2.05, crop="maize"),
    "sunflower": squares(1.62, crop="sunflower"),
    # (hedges: 0, 1 a trimmed one and half of it, 2, 3 a wild one)
    "hedge": dict(kind="row", crop="hedge", h=1.75, deep=1.35, cards=120, card=.50, leaf=["leafy", "leafy", "dark"], far=[1.45, 1.80, LONG, 1, 0],
                  vary=[dict(long=LONG / 2, far=[1.45, 1.80, LONG / 2, 1, 0]), dict(h=2.3, deep=1.7, uneven=.13, cards=130, card=.72, up=.8, far=[1.9, 2.5, LONG, 1, 0]),
                        dict(h=2.3, deep=1.7, uneven=.13, cards=130, card=.72, up=.8, long=LONG / 2, far=[1.9, 2.5, LONG / 2, 1, 0])]),
    "hedge_clipped": dict(kind="row", crop="hedge", h=1.15, deep=.85, uneven=.0, cards=70, card=.26, leaf=["dark"], far=[.9, 1.15, LONG, 1, 0],
                          vary=[dict(long=LONG / 2, far=[.9, 1.15, LONG / 2, 1, 0])]),
}

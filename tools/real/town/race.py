"""race.py (v8.4): what stands at a real circuit, built of parts (geo.py): grandstands along any line, pit buildings, the landmarks of Silverstone,
Spielberg and Le Mans, footbridges, and the light models of what stands there by the hundred (cars, tents, campers, lorries, racing cars).
Buildings: in a frame whose x runs along the road, +z away from it, y = 0 the ground at their front. No real marks anywhere.
"""
import numpy as np

from geo import *  # noqa: F401,F403
from geo import Geo, V, hex

CONC, DARK, STEELC = (.42, .41, .39), (.05, .055, .065), (.55, .56, .57)
TEAMS = [hex(c) for c in ("b3202a", "1d4f9e", "e0a018", "20242a", "2a8a6a", "d8d8d4", "d8601c", "5a2a7a", "3f9ac8", "c8d23a")]
SEATC = dict(blue=hex("1d4f9e"), red=hex("b3202a"), green=hex("2a7a4c"), white=hex("d9d9d4"), orange=hex("d88a18"), grey=hex("8a9098"), navy=hex("16284a"))


def endwall(g, p, t, o, pts, low, both=True):
    """the side of a stand: p (x, z) the end of its front line, o the way out; pts [(v, y)], down to low"""
    for (v0, y0), (v1, y1) in zip(pts, pts[1:]):
        a, b = (p[0] + o[0] * v0, p[1] + o[1] * v0), (p[0] + o[0] * v1, p[1] + o[1] * v1)
        A, B, C, D = V(a[0], low, a[1]), V(a[0], y0, a[1]), V(b[0], y1, b[1]), V(b[0], low, b[1])
        u = ((v0, low), (v0, y0), (v1, y1), (v1, low))
        g.quad(A, B, C, D, *u)
        g.quad(D, C, B, A, *u[::-1])


def shorter(line, out, by):
    """a line without `by` m at both its ends"""
    line = np.array(line, float)
    a, b = line[1] - line[0], line[-2] - line[-1]
    line[0] += a / np.hypot(*a) * by
    line[-1] += b / np.hypot(*b) * by
    return line


def stand(g, line, out, deep, y0, low, o, first, last):
    """One block of a grandstand. line: its front (x, z), out: the way away from the road at each point; y0 the floor of the first row, low the ground.
    o: rise, row, seat, roof (None | cover | curve | shell), under (scaffold | concrete | hill), printed (rows from which the crowd is a picture), tint.
    -> rows of real seats [((x, z), (x, z), y, v)]"""
    row, rise = o["row"], o["rise"]
    rows = max(3, int((deep - .8) / row))
    top = y0 + rows * rise
    line, out = np.asarray(line, float), np.asarray(out, float)
    conc = o["under"] != "scaffold"
    prof = [(-1.0, y0), (0, y0)]
    for r in range(rows):
        prof += [((r + 1) * row, y0 + r * rise)]
        if r < rows - 1:
            prof += [((r + 1) * row, y0 + (r + 1) * rise)]
    g.look(CONCRETE if conc else STEEL, CONC if conc else (.32, .33, .34), .4)
    g.sweep(line, prof, out)
    li = shorter(line, out, .65)
    seats = []
    n0 = o.get("printed", 999)
    for r in range(rows):
        y, z = y0 + r * rise, r * row
        if r >= n0:
            g.look(PEOPLE, o["seat"], 0, 0, .88)
            g.sweep(li, [(z + .42, y + .1), (z + .42, y + 1.02)], out, unit=True, u0=(r * 17) % 230 + o.get("tint", 0) * 31)
        else:
            g.look(SEATS, o["seat"], 0)
            g.sweep(li, [(z + .5, y + .12), (z + .62, y + .82)], out, unit=True)
            seats.append((y, z + .5))
    # the front: a wall with boards on it, a rail
    g.look(CONCRETE if conc else STEEL, CONC if conc else (.09, .1, .11), .5)
    g.sweep(line, [(-1.0, low), (-1.0, y0 + .95), (-.82, y0 + .95), (-.82, y0)], out, both=False)
    if o.get("boards", True):
        long = 0.0
        g.look(SIGN, (1, 1, 1), .1, .3, 0)
        for k in range(len(line) - 1):
            p, q = line[k] - out[k] * 1.03, line[k + 1] - out[k + 1] * 1.03
            l = np.hypot(*(q - p))
            n = max(1, int(l / 5.2))
            for i in range(n):
                a, b = p + (q - p) * (i + 1) / n, p + (q - p) * i / n
                if (i + o.get("tint", 0)) % 3 != 2:
                    g.sign((a[0], y0 - 1.35, a[1]), (b[0] - a[0], 0, b[1] - a[1]), (0, 2.15, 0), o.get("tint", 0) * 3 + i // 3 + 1)
            long += l
    g.look(CHROME, (.6, .6, .6), 0)
    for k in range(len(line) - 1):
        p, q = line[k] - out[k] * .9, line[k + 1] - out[k + 1] * .9
        g.beam((p[0], y0 + 1.25, p[1]), (q[0], y0 + 1.25, q[1]), .05, .05)
    back = rows * row
    ends = [(-1.0, y0 + .95), (back, top + 1.0)]
    g.look(CONCRETE if conc else STEEL, CONC if conc else o.get("cloth", (.04, .085, .16)), .55)
    if first:
        endwall(g, line[0], None, out[0], ends, low)
    if last:
        endwall(g, line[-1], None, out[-1], ends, low)
    # posts, what is under it and behind it
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
    many = max(1, int(round(l[-1] / 6.0)))
    posts = []
    for i in range(many + 1):
        s = l[-1] * i / many
        p = np.array([np.interp(s, l, line[:, 0]), np.interp(s, l, line[:, 1])])
        q = np.array([np.interp(s, l, out[:, 0]), np.interp(s, l, out[:, 1])])
        posts.append((p, q / np.hypot(*q)))
    at = lambda i, v, y: (posts[i][0][0] + posts[i][1][0] * v, y, posts[i][0][1] + posts[i][1][1] * v)
    if o["under"] == "scaffold":
        g.look(STEEL, STEELC, .5)
        for i in range(many + 1):
            for f in (.35, .68, 1.0):
                g.beam(at(i, back * f + .15, low - .5), at(i, back * f + .15, y0 + rows * rise * f - .15), .08, .08, False)
            if i < many:
                g.beam(at(i, back + .2, low), at(i + 1, back + .2, top - .4), .06, .06, False)
                g.beam(at(i, back + .2, (low + top) / 2), at(i + 1, back + .2, (low + top) / 2), .06, .06, False)
        g.look(SLATS, o.get("cloth", (.04, .085, .16)), .4, 0, 1.1)
        g.sweep(line, [(back + .12, top + 1.1), (back + .12, max(low + 2.6, (low + top) * .5))], out)
        g.look(STEEL, (.1, .1, .11), .4)
        g.sweep(line, [(back, y0 + (rows - 1) * rise), (back, top + 1.1)], out)
    else:
        g.look(CONCRETE, CONC, .5)
        g.sweep(line, [(back, y0 + (rows - 1) * rise), (back, top + 1.1), (back + .25, top + 1.1), (back + .25, top - 2.4)], out)
        g.look(WINDOWS if o.get("glass") else SLATS, (.36, .37, .38), .4, 1.0, 3.0 if o.get("glass") else 2.8, 3.2)
        g.sweep(line, [(back + .1, top - 2.4), (back + .1, low)], out)
        g.look(CONCRETE, CONC, .5)
        for i in range(many + 1):
            g.beam(at(i, back + .3, low - .5), at(i, back + .3, top + 1.0), .5, .7, False)
    # the roof
    roof = o.get("roof")
    if roof:
        pale, under = o.get("roofc", (.72, .73, .73)), (.42, .44, .47)
        if roof == "curve":
            f, b, h = -1.5, back + 2.2, 7.0
            c = [(b + (f - b) * t, top + 2.6 + h * np.sin(np.clip(t * 1.25, 0, 1) * np.pi / 2) ** .8 + 1.6 * max(0, t - .6)) for t in np.linspace(0, 1, 8)]
        elif roof == "shell":
            f, b = 1.0, back + 1.5
            c = [(b + (f - b) * t, top + 3.2 + 3.4 * t - 2.0 * np.sin(np.pi * t)) for t in np.linspace(0, 1, 6)]
        else:
            f, b = min(3.0, back * .3), back + 1.0
            c = [(b, top + 3.9), (f, top + 5.6)]
        g.look(SEAM, pale, .3, 0, .6)
        g.sweep(line, c[::-1], out)
        g.look(SHEET, under, .2)
        g.sweep(line, [(v, y - .28) for v, y in c], out)
        g.look(STEEL, o.get("edge", (.75, .76, .77)), .15)
        fv, fy = c[-1]
        g.sweep(line, [(fv + .3, fy - .7), (fv - .05, fy - .7), (fv - .05, fy + .2), (fv + .2, fy + .2)], out)
        g.sweep(line, [(b, c[0][1] + .1), (b, c[0][1] - .5)], out)
        g.look(STEEL, (.6, .62, .64), .3)
        for i in range(0, many + 1, 1 if roof == "cover" else 2):
            g.beam(at(i, back + .3, top), at(i, back + .3, c[0][1]), .35, .35, False)
            for (v0, h0), (v1, h1) in zip(c, c[1:]):
                g.beam(at(i, v0, h0 - .5), at(i, v1, h1 - .5), .2, .45, False)
            if roof == "cover":
                g.beam(at(i, back * .62, low), at(i, back * .62, np.interp(back * .62, [f, b], [c[1][1], c[0][1]]) - .6), .3, .3, False)
        g.look(LAMP, (1, .93, .8), 0, 3.0, .1)
        for i in range(many):
            a, b_ = at(i, back * .45, np.interp(back * .45, *zip(*c[::-1])) - .36), None
            g.box((a[0], a[1], a[2]), (1.4, .08, .3), 0, "t")
    if first or last:
        for i, on in ((0, first), (many, last)):
            if on and o.get("flags", True):
                pass
    return seats


# ---- pits ------------------------------------------------------------------------------------------------------------------

def garages(g, L, h, deep, rng, w=6.0, x0=0.0, wall=(.68, .69, .69), z=0.0, open_=.8, number=True):
    """A row of pit garages, open fronts with what is in them; centred on x0."""
    n = max(1, int(L / w))
    w = L / n
    for i in range(n):
        a = x0 - L / 2 + i * w
        c = TEAMS[(i // 2 * 3 + 1) % len(TEAMS)]
        g.look(PLASTER, wall, .2)
        g.box((a, 0, z + .3), (.6, h, .6), 0, "bt")
        g.face((a + w - .3, h - .9, z + .02), (-w + .6, 0, 0), (0, .9, 0))
        if rng.random() < open_:
            g.look(PLASTER, (.62, .63, .63), .1)
            g.face((a + w - .3, .03, z + deep), (-w + .6, 0, 0), (0, h - .9, 0))
            g.look(STEEL, (.23, .23, .24), .1)
            g.face((a + .3, .04, z + deep), (w - .6, 0, 0), (0, 0, -deep))
            g.look(STEEL, c, .05)
            g.face((a + .31, .03, z), (0, 0, deep), (0, h - .9, 0), True)
            g.face((a + w - .31, .03, z), (0, 0, deep), (0, h - .9, 0), True)
            g.face((a + w - .8, 1.1, z + deep - .03), (-w + 1.6, 0, 0), (0, 1.5, 0))
            g.look(PLASTER, (.7, .7, .7), .1)
            g.face((a + .3, h - .92, z), (w - .6, 0, 0), (0, 0, deep))
            g.look(LAMP, (1, .98, .92), 0, 2.4, .6)
            for q in (.25, .62):
                g.face((a + w * q, h - .95, z + 1.0), (w * .16, 0, 0), (0, 0, deep - 2))
            g.look(STEEL, (.25, .26, .28), .1)
            g.box((a + 1.1, .03, z + deep - .7), (1.4, 1.0, .7))
            g.box((a + w - 1.0, .03, z + deep - 1.0), (.8, 1.6, 1.2))
            g.look(STEEL, c, .1)
            g.box((a + w - 1.05, .03, z + 1.2), (.7, 1.1, .9))
        else:
            g.look(SHEET, (.55, .56, .57), .3)
            g.face((a + w - .3, 0, z + .3), (-w + .6, 0, 0), (0, h - .9, 0))
        g.look(STEEL, c, .05)
        g.face((a + w - .4, h - .62, z - .01), (-w + .8, 0, 0), (0, .42, 0))
    g.look(PLASTER, wall, .2)
    g.box((x0 + L / 2, 0, z + .3), (.6, h, .6), 0, "bt")
    return n, w


def shell(g, L, D, y0, y1, front, back, ends=None, x0=0.0):
    """a storey: looks of its front, back and ends"""
    g.look(*front)
    g.face((x0 + L / 2, y0, 0), (-L, 0, 0), (0, y1 - y0, 0))
    g.look(*back)
    g.face((x0 - L / 2, y0, D), (L, 0, 0), (0, y1 - y0, 0))
    g.look(*(ends or back))
    g.face((x0 - L / 2, y0, 0), (0, 0, D), (0, y1 - y0, 0))
    g.face((x0 + L / 2, y0, D), (0, 0, -D), (0, y1 - y0, 0))


def rail(g, a, b, h=1.05, step=2.4):
    a, b = V(*a), V(*b)
    n = max(1, int(np.linalg.norm(b - a) / step))
    g.look(CHROME, (.7, .7, .7), 0)
    for y in (h, h * .55):
        g.beam(a + V(0, y, 0), b + V(0, y, 0), .05, .05, False)
    for i in range(n + 1):
        p = a + (b - a) * i / n
        g.beam(p, p + V(0, h, 0), .05, .05, False)


GLASS_F = (GLASS, (.5, .52, .55), 0, 1.3, 1.9, .6)


def wing(g, L, D, rng):
    """Silverstone's pit building: garages, a glass storey, a terrace, and over it the long roof of sharp folded planes, rising and falling."""
    white = (.74, .75, .76)
    garages(g, L - 4, 4.6, 8.0, rng, 8.2, wall=(.62, .63, .64), open_=.86)
    shell(g, L, D, 0.0, 4.6, (PLASTER, (.3, .31, .32), .1), (WINDOWS, (.60, .61, .62), .2, 1, 4.0, 4.6), (SEAM, (.6, .61, .62), .2, 0, 1.2))
    # what fills the ground floor's front is drawn by garages(); the storey behind the glass
    g.look(CONCRETE, (.62, .63, .63), .2)
    g.box((0, 4.6, D / 2 - 1.8), (L + 2, .5, D + 3.6))
    s = np.array([-.035, .0, .10, .16, .26, .335, .345, .44, .52, .60, .665, .675, .78, .86, .94, 1.0, 1.045]) * L - L / 2
    F = np.array([15.5, 13.2, 14.2, 18.4, 13.6, 15.0, 21.0, 16.2, 13.6, 14.8, 17.4, 22.5, 16.8, 13.8, 16.0, 21.5, 25.0])
    W = np.array([12.6, 12.2, 13.4, 14.6, 12.8, 14.6, 16.6, 14.6, 12.9, 13.9, 15.8, 17.6, 15.0, 13.0, 14.4, 16.8, 18.0])
    M = np.array([12.0, 13.0, 15.6, 14.4, 13.4, 16.0, 15.2, 13.4, 14.8, 16.4, 15.6, 15.6, 13.6, 14.6, 15.8, 15.0, 15.0])
    B = np.array([11.4, 11.4, 11.6, 12.4, 11.8, 12.4, 13.0, 12.0, 11.8, 12.6, 13.0, 13.4, 12.0, 11.8, 12.2, 13.0, 13.0])
    zF = np.array([-3, -6.0, -6.6, -9.0, -6.2, -6.8, -10.0, -7.5, -6.0, -6.6, -8.0, -10.5, -7.6, -6.0, -7.0, -9.5, -11.0])
    zs = [zF, np.full(len(s), .6), np.full(len(s), D * .52), np.full(len(s), D + 2.5)]
    hs = [F, W, M, B]
    for i in range(len(s) - 1):
        for j in range(3):
            p = lambda k, q: (s[k], hs[q][k], zs[q][k])
            a, b, c, d = p(i, j + 1), p(i, j), p(i + 1, j), p(i + 1, j + 1)
            t = [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]
            for tri in t:
                g.look(SEAM, white if (i + j) % 2 else (.66, .67, .69), .25, 0, .9)
                g.flat(*tri)
                low = [(q[0], q[1] - .55, q[2]) for q in tri]
                g.look(STEEL, (.50, .52, .54), .1)
                g.flat(low[0], low[2], low[1])
        a, b = (s[i], F[i], zF[i]), (s[i + 1], F[i + 1], zF[i + 1])
        g.look(STEEL, (.8, .81, .82), .1)
        g.flat((b[0], b[1] - .55, b[2]), b, a, (a[0], a[1] - .55, a[2]))
        c, d = (s[i], B[i], D + 2.5), (s[i + 1], B[i + 1], D + 2.5)
        g.flat((c[0], c[1] - .55, c[2]), c, d, (d[0], d[1] - .55, d[2]))
    for k, e in ((0, 1), (len(s) - 1, -1)):
        for j in range(3):
            a, b = (s[k], hs[j][k], zs[j][k]), (s[k], hs[j + 1][k], zs[j + 1][k])
            g.look(STEEL, (.8, .81, .82), .1)
            g.flat((a[0], a[1] - .55, a[2]), a, b, (b[0], b[1] - .55, b[2]), True)
    # glass from the terrace up to the roof, a fin at every fold
    x = np.linspace(-L / 2, L / 2, 66)
    hw = np.interp(x, s, W) - .5
    hb = np.interp(x, s, B) - .5
    for a, b, h0, h1, b0, b1 in zip(x, x[1:], hw, hw[1:], hb, hb[1:]):
        g.look(*GLASS_F)
        g.quad(V(b, 5.1, .6), V(b, h1, .6), V(a, h0, .6), V(a, 5.1, .6), (-b, 0), (-b, h1 - 5.1), (-a, h0 - 5.1), (-a, 0))
        g.look(GLASS, (.62, .63, .65), 0, 1.0, 2.4, .5) if int(a / 24) % 3 else g.look(SEAM, (.68, .69, .7), .2, 0, 1.2)
        g.quad(V(a, 5.1, D), V(a, b0, D), V(b, b1, D), V(b, 5.1, D), (a, 0), (a, b0 - 5.1), (b, b1 - 5.1), (b, 0))
    for e in (-1, 1):
        i = 0 if e < 0 else -1
        g.look(*GLASS_F)
        zz = np.linspace(.6, D, 6)
        k = np.interp(e * L / 2, s, np.arange(len(s)))
        roof = lambda z: np.interp(z, [.6, D * .52, D + 2.5], [np.interp(e * L / 2, s, h) for h in (W, M, B)]) - .5
        for a, b in zip(zz, zz[1:]):
            q = [V(e * L / 2, 5.1, a), V(e * L / 2, roof(a), a), V(e * L / 2, roof(b), b), V(e * L / 2, 5.1, b)]
            u = [(a, 0), (a, roof(a) - 5), (b, roof(b) - 5), (b, 0)]
            g.quad(*q, *u) if e < 0 else g.quad(*q[::-1], *u[::-1])
    g.look(STEEL, (.82, .83, .84), .1)
    for i in range(1, len(s) - 1):
        g.beam((s[i], 5.1, .2), (s[i], F[i] - .7, zF[i] + .5), .4, .55, False)
        g.beam((s[i], 5.1, -3.0), (s[i], np.interp(-3.0, [zF[i], .6], [F[i], W[i]]) - .6, -3.0), .22, .22, False)
    rail(g, (L / 2, 5.1, -3.4), (-L / 2, 5.1, -3.4))
    g.look(SIGN, (1, 1, 1), 0, .8, .2)
    for q in (-.3, .02, .33):
        g.sign((q * L + 8, 6.1, .5), (-16, 0, 0), (0, 3.4, 0), 10)


def plain_pits(g, L, D, rng, storeys=1, wall=(.66, .67, .66), band=hex("16407a"), w=6.0):
    """An older pit building: garages, a storey or two of windows, a terrace behind a rail on the flat roof."""
    garages(g, L, 4.0, 6.5, rng, w, wall=wall, open_=.7)
    shell(g, L, D, 0, 4.0, (PLASTER, (.3, .3, .3), .1), (WINDOWS, wall, .4, 1, 3.6, 4.0))
    y = 4.0
    for k in range(storeys):
        g.look(CONCRETE, wall, .3)
        g.box((0, y, D / 2 - .7), (L + .6, .35, D + 2.4))
        shell(g, L, D, y + .35, y + 3.6, (GLASS, (.5, .52, .55), 0, 1.2, 2.2, .5), (WINDOWS, wall, .4, 1, 3.6, 3.25), (PLASTER, wall, .3))
        rail(g, (L / 2, y + .35, -1.7), (-L / 2, y + .35, -1.7))
        y += 3.6
    g.look(STEEL, band, .2)
    g.box((0, y, D / 2 - .5), (L + 1.2, .7, D + 2.2), 0, "bt")
    g.look(CONCRETE, (.36, .36, .35), .5)
    g.face((-L / 2 - .6, y + .3, D + .6), (L + 1.2, 0, 0), (0, 0, -D - 2.2))
    g.look(SHEET, (.4, .41, .42), .2)
    g.face((-L / 2 - .6, y, -1.6), (L + 1.2, 0, 0), (0, 0, D + 2.2))
    rail(g, (L / 2, y + .35, -1.3), (-L / 2, y + .35, -1.3))
    return y


def aero(g, xs, y, z0, z1, thick, look, lift=0.0, n=9):
    """A roof like an aeroplane's wing: xs along it, y(x) its height, z0(x) .. z1(x) from the nose to the tail."""
    t = np.linspace(0, 1, n)
    cam = lambda q: np.sin(np.pi * q ** .72) * .5
    up = [[V(x, y(x) + lift * (1 - q) + thick * (cam(q) + .10 * (1 - q)), z0(x) + (z1(x) - z0(x)) * q) for q in t] for x in xs]
    dn = [[V(x, y(x) + lift * (1 - q) - thick * .42 * np.sin(np.pi * q ** .5), z0(x) + (z1(x) - z0(x)) * q) for q in t] for x in xs]
    for i in range(len(xs) - 1):
        for j in range(n - 1):
            g.look(SEAM, look, .2, 0, 1.0)
            a, b, c, d = up[i][j + 1], up[i][j], up[i + 1][j], up[i + 1][j + 1]
            u = lambda p: (p[0], p[2])
            g.quad(a, b, c, d, u(a), u(b), u(c), u(d))
            g.look(STEEL, (.55, .57, .59), .1)
            a, b, c, d = dn[i][j], dn[i][j + 1], dn[i + 1][j + 1], dn[i + 1][j]
            g.quad(a, b, c, d, u(a), u(b), u(c), u(d))
    g.look(STEEL, look, .1)
    for i, e in ((0, 1), (-1, -1)):
        for j in range(n - 1):
            q = [dn[i][j], up[i][j], up[i][j + 1], dn[i][j + 1]]
            g.quad(*(q if e > 0 else q[::-1]))


def styria_pits(g, L, D, rng, control=1):
    """Spielberg's pit building: garages, a glass storey, a silver roof like a wing that sweeps out over the lane, and at one end race control,
    a glass bridge deck two storeys higher under a wing of its own."""
    garages(g, L - 2, 4.4, 7.0, rng, 7.0, wall=(.60, .61, .62), open_=.86)
    shell(g, L, D, 0, 4.4, (PLASTER, (.3, .3, .3), .1), (SEAM, (.42, .43, .45), .3, 0, 1.2), (CONCRETE, (.5, .5, .49), .3))
    g.look(CONCRETE, (.58, .58, .57), .2)
    g.box((0, 4.4, D / 2 - 1.5), (L + 1, .45, D + 3))
    shell(g, L, D, 4.85, 8.9, GLASS_F, (GLASS, (.5, .52, .55), 0, 1.0, 2.6, .5))
    rail(g, (L / 2, 4.85, -2.7), (-L / 2, 4.85, -2.7))
    rise = lambda x: 9.6 + 2.6 * np.cos((x / L) * np.pi) ** 2
    aero(g, np.linspace(-L / 2 - 5, L / 2 + 5, 25), rise, lambda x: -8.5 - 2.5 * np.cos(x / L * np.pi), lambda x: D + 2.5, 1.7, (.66, .68, .70), 1.6)
    g.look(STEEL, (.7, .72, .74), .2)
    for x in np.linspace(-L / 2 + 4, L / 2 - 4, 22):
        g.beam((x, 4.85, -.3), (x, rise(x) + .8, -4.5), .26, .26, False)
        g.beam((x, 8.8, D * .5), (x, rise(x) + .3, D * .5), .3, .3, False)
    # race control: on two raking legs, over the building's end
    x0 = control * (L / 2 - 26)
    g.look(CONCRETE, (.62, .62, .61), .2)
    for e in (-15, 15):
        g.box((x0 + e, 4.4, D * .55), (3.2, 12.0, 7.0))
    for y in (13.8, 17.9, 22.0):
        g.look(STEEL, (.75, .76, .77), .1)
        g.box((x0, y, 3.6), (45, .5, 17.2), 0, "")
    g.look(GLASS, (.45, .5, .55), 0, 1.5, 1.5, .75)
    for y in (14.3, 18.4):
        k = -4.6 if y > 16 else -3.8
        g.face((x0 + 21.5, y, k + .9), (-43, 0, 0), (0, 3.6, -.8))
        g.face((x0 - 21.5, y, 11.4), (43, 0, 0), (0, 3.6, 0))
        g.face((x0 - 21.5, y, k + .9), (0, 0, 10.5 - k), (0, 3.6, 0))
        g.face((x0 + 21.5, y, 11.4), (0, 0, k - 10.5), (0, 3.6, 0))
    aero(g, np.linspace(x0 - 27, x0 + 27, 12), lambda x: 23.6 + (x - x0) * .045 * control, lambda x: -9.0, lambda x: 14.0, 1.5, (.74, .75, .76), 1.8)
    g.look(STEEL, (.6, .6, .6), .2)
    g.beam((x0 + 12, 24, 9), (x0 + 12, 36, 9), .2, .2)
    g.look(SIGN, (1, 1, 1), 0, 1.0, .25)
    g.sign((x0 + 7.5, 9.6, -.4), (-15, 0, 0), (0, 3.6, 0), 10)


def lemans_pits(g, L, D, rng, o):
    """Le Mans' pit building: garages, two storeys of white bands and glass, and a grandstand on its roof looking at the start straight.
    -> the rows of its seats (y, v)"""
    garages(g, L, 4.4, 7.5, rng, 5.7, wall=(.62, .62, .60), open_=.92)
    shell(g, L, D, 0, 4.4, (PLASTER, (.3, .3, .3), .1), (WINDOWS, (.58, .58, .56), .4, 1, 4.0, 4.4))
    y = 4.4
    for k in range(2):
        g.look(CONCRETE, (.70, .70, .68), .3)
        g.box((0, y, D / 2 - 1.3), (L + .8, .95, D + 2.6))
        shell(g, L, D, y + .95, y + 3.7, (GLASS, (.5, .52, .55), 0, 1.6, 1.9, .8), (WINDOWS, (.62, .62, .6), .4, 1.2, 3.2, 2.75), (PLASTER, (.66, .66, .64), .3))
        y += 3.7
        rail(g, (L / 2, y - 2.75, -2.4), (-L / 2, y - 2.75, -2.4))
    g.look(CONCRETE, (.70, .70, .68), .3)
    g.box((0, y, D / 2 - 1.3), (L + .8, .7, D + 2.6))
    seats = []
    n = int(L / 26)
    for i in range(n):
        a, b = -L / 2 + L * i / n + .4, -L / 2 + L * (i + 1) / n - .4
        q = stand(g, [(a, -1.6), (b, -1.6)], [(0, 1), (0, 1)], D - 1, y + .8, y + .4, dict(o, tint=i % 5), i == 0, i == n - 1)
        seats += [((a + .7, -1.6 + v), (b - .7, -1.6 + v), h) for h, v in q]
    return seats


def tower(g, h, w=9.0, storeys=2, c=(.6, .6, .59)):
    """race control or a scoring tower: a shaft with glass decks on top"""
    g.look(CONCRETE, c, .4)
    g.box((0, -3, 0), (w * .62, h + 3, w * .62))
    g.look(GLASS, (.5, .52, .55), 0, 1.3, 1.3, .6)
    g.box((0, .2, -w * .31 - .03), (w * .34, h, .12), 0, "bk")
    for i in range(storeys + 1):
        g.look(STEEL, (.75, .76, .77), .2)
        g.box((0, h + i * 4, 0), (w * 1.28 + 1.2, .5, w * 1.28 + 1.2), 0, "")
        if i < storeys:
            g.look(GLASS, (.5, .52, .55), 0, 1.5, 1.7, .85)
            g.box((0, h + .5 + i * 4, 0), (w * 1.28, 3.5, w * 1.28), 0, "bt")
    g.look(STEEL, (.5, .5, .5), .2)
    g.beam((0, h + storeys * 4, 0), (0, h + storeys * 4 + 9, 0), .18, .18)


# ---- over the road -----------------------------------------------------------------------------------------------------------

def bridge(g, L, y, wide=3.4, c=(.72, .73, .74), sign=10, roof=False, high=2.6, feet=0.0):
    """A footbridge along x from -L/2 to L/2, its floor y above the ground: two trusses, towers with stairs at the ends, a board to both sides."""
    g.look(STEEL, (.35, .36, .37), .3)
    g.box((0, y - .35, 0), (L, .35, wide), 0, "")
    g.look(STEEL, c, .2)
    n = max(4, int(L / 3.2))
    for z in (-wide / 2, wide / 2):
        for h in (0.0, high):
            g.beam((-L / 2, y + h, z), (L / 2, y + h, z), .22, .26, False)
        for i in range(n):
            a, b = -L / 2 + L * i / n, -L / 2 + L * (i + 1) / n
            g.beam((a, y, z), (a, y + high, z), .12, .12, False)
            g.beam((a, y + (0 if i % 2 else high), z), (b, y + (high if i % 2 else 0), z), .1, .1, False)
        g.look(SLATS, (.45, .46, .47), .2, 0, .12)
        g.face((-L / 2, y, z), (L, 0, 0), (0, 1.15, 0), True)
        g.look(STEEL, c, .2)
    if roof:
        g.look(SEAM, (.7, .71, .72), .3, 0, .8)
        g.box((0, y + high, 0), (L + .6, .16, wide + .8), 0, "")
    g.look(SIGN, (1, 1, 1), 0, .7, .15)
    for q in ((-.17, .17) if L > 34 else (0,)):
        g.sign((q * L + 5.2, y - .1, -wide / 2 - .16), (-10.4, 0, 0), (0, 2.3, 0), sign)
        g.sign((q * L - 5.2, y - .1, wide / 2 + .16), (10.4, 0, 0), (0, 2.3, 0), sign)
    for e in (-1, 1):
        x = e * (L / 2 + 1.6)
        g.look(STEEL, c, .25)
        for a in (-1.4, 1.4):
            for b in (-wide / 2, wide / 2 + 7):
                g.beam((x + a, feet - 1.5, b), (x + a, y + (high if b < 0 else 1.1), b), .24, .24, False)
        g.look(STEEL, (.35, .36, .37), .3)
        g.box((x, y - .35, 0), (3.2, .35, wide + .4), 0, "")
        # stairs: two flights along z
        m = 12
        for i in range(m):
            t = i / m
            g.box((x - .8, feet + (y - feet) * .5 * (1 - t) + (y - feet) * .5 - .2, wide / 2 + .3 + t * 6.0), (1.4, .16, .5), 0, "")
            g.box((x + .8, feet + (y - feet) * .5 * t, wide / 2 + .3 + t * 6.0), (1.4, .16, .5), 0, "")
        g.box((x, feet + (y - feet) * .5 - .2, wide / 2 + 6.9), (3.2, .2, 1.4), 0, "")
        g.look(SLATS, (.45, .46, .47), .2, 0, .12)
        g.flat((x - 1.5, y, wide / 2), (x - 1.5, y + 1.0, wide / 2), (x - 1.5, (y + feet) / 2 + 1.0, wide / 2 + 6.4), (x - 1.5, (y + feet) / 2, wide / 2 + 6.4), True)
        g.flat((x + 1.5, feet, wide / 2), (x + 1.5, feet + 1.0, wide / 2), (x + 1.5, (y + feet) / 2 + 1.0, wide / 2 + 6.4), (x + 1.5, (y + feet) / 2, wide / 2 + 6.4), True)


def tyre(g, R, r, wide, deck):
    """The upper half of a huge tyre standing over the road, a footbridge through it. x across the road, plain: no name on it."""
    n = 40
    t = np.linspace(-.06, np.pi + .06, n + 1)
    c, s = np.cos(t), np.sin(t)
    rub, wall = (.022, .022, .024), (.03, .03, .033)
    p = lambda q, k, z: V(c[k] * q, s[k] * q, z)
    w = wide / 2
    for k in range(n):
        g.look(STEEL, rub, .5)
        for a, b in ((-1.0, -.52), (-.44, -.06), (.06, .44), (.52, 1.0)):              # ribs of the tread, the grooves between them deeper
            g.quad(p(R, k, w * b), p(R, k + 1, w * b), p(R, k + 1, w * a), p(R, k, w * a))
            for z, e in ((a, -1), (b, 1)):
                q = [p(R - .35, k, w * z), p(R, k, w * z), p(R, k + 1, w * z), p(R - .35, k + 1, w * z)]
                g.quad(*(q if e < 0 else q[::-1]))
        g.look(STEEL, (.012, .012, .013), .3)
        g.quad(p(R - .35, k, w), p(R - .35, k + 1, w), p(R - .35, k + 1, -w), p(R - .35, k, -w))
        for z in (-w, w):
            e = -1 if z < 0 else 1
            rings = [(r, .86), (r + .5, 1.0), (R * .5 + r * .5, 1.12), (R - .9, 1.08), (R, 1.0)]
            for i, ((a, za), (b, zb)) in enumerate(zip(rings, rings[1:])):
                g.look(STEEL, (.62, .42, .03) if i == 1 else wall, .25)
                q = [p(a, k, z * za), p(b, k, z * zb), p(b, k + 1, z * zb), p(a, k + 1, z * za)]
                g.quad(*(q if e < 0 else q[::-1]))
        g.look(STEEL, (.45, .46, .47), .3)
        g.quad(p(r, k, -w * .86), p(r, k + 1, -w * .86), p(r, k + 1, w * .86), p(r, k, w * .86))
    h = Geo()
    bridge(h, 2 * R + 5, deck, 2.8, (.70, .71, .70), 10, False, 1.2)
    g.q += [tuple(g.R @ v + g.o for v in q) for q in h.q]
    g.uv += h.uv
    g.m += h.m


def ribbon(g, path, wide, thick, turn):
    """A bent plate or beam of rusty steel along a path; wide and thick per point, turn = how it is twisted."""
    P = [V(*p) for p in path]
    out = []
    for i, p in enumerate(P):
        d = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        x = np.cross(V(0, 0, 1), d)
        x /= max(1e-6, np.linalg.norm(x))
        z = np.cross(d, x)
        a = turn[i]
        u, v = x * np.cos(a) + z * np.sin(a), z * np.cos(a) - x * np.sin(a)
        out.append([p + u * wide[i] / 2 * e + v * thick[i] / 2 * f for e, f in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    l = 0.0
    for i, (a, b) in enumerate(zip(out, out[1:])):
        w = np.linalg.norm(P[i + 1] - P[i])
        for q in range(4):
            r = (q + 1) % 4
            e = np.linalg.norm(a[q] - a[r])
            g.quad(a[q], b[q], b[r], a[r], (0, l), (0, l + w), (e, l + w), (e, l))
        l += w
    g.quad(*out[-1])
    g.quad(*out[0][::-1])


def sculpture(g):
    """Rusty steel on the meadow, 17 m high: two leaping deer drawn as ribbons, whose bodies cross and whose antlers meet over an arch."""
    g.look(RUST, (.3, .12, .05), .3)
    for e in (1, -1):
        z = e * 1.5
        # hind foot, haunch, back, breast, neck, head
        body = [(-13.5, -1, z * 1.6), (-11.6, 2.6, z * 1.5), (-12.2, 5.2, z * 1.4), (-9.6, 8.0, z * 1.2), (-5.4, 9.6, z * .8), (-1.0, 10.8, z * .2), (3.2, 11.6, -z * .5),
                (5.6, 13.0, -z * .9), (7.0, 15.0, -z * 1.0), (8.8, 15.8, -z * 1.0), (11.0, 15.0, -z * 1.0)]
        t = np.linspace(0, len(body) - 1, 44)
        k = np.arange(len(body))
        sm = np.array([[np.interp(q, k, [b[j] for b in body]) for j in range(3)] for q in t])
        for _ in range(3):
            sm[1:-1] = (sm[:-2] + 2 * sm[1:-1] + sm[2:]) / 4
        sm[:, 0] *= e
        wide = np.interp(t, k, [.8, 1.1, 1.9, 3.1, 2.7, 2.6, 3.0, 2.0, 1.4, 1.5, .5])
        ribbon(g, sm, wide, np.interp(t, k, [.5, .5, .6, .8, .8, .8, .8, .6, .5, .5, .3]), np.linspace(-.5, .7, 44) * e)
        for leg in ([(3.4, 10.8, -z * .6), (7.4, 9.4, -z * .9), (9.0, 6.4, -z * 1.1), (7.6, 4.9, -z * 1.2)], [(2.2, 10.6, -z * .2), (5.2, 8.2, -z * .4), (6.6, 5.2, -z * .5), (5.0, 3.6, -z * .5)],
                    [(-9.4, 7.6, z), (-7.6, 4.4, z * .7), (-9.0, 1.8, z * .6), (-8.2, -1, z * .5)]):
            q = np.array(leg, float)
            q = np.array([[np.interp(a, range(len(q)), q[:, j]) for j in range(3)] for a in np.linspace(0, len(q) - 1, 12)])
            q[:, 0] *= e
            ribbon(g, q, np.linspace(1.1, .42, 12), np.linspace(.6, .3, 12), np.zeros(12))
        for a in (0, 1):                                     # antlers, sweeping back over the other's
            q = np.array([(8.0, 16.0, -z * (1.0 + a * .5)), (6.6, 18.0, -z * (1.3 + a * .7)), (4.0, 19.4, -z * (1.4 + a)), (1.4, 19.6, -z * (1.2 + a))])
            q = np.array([[np.interp(c, range(4), q[:, j]) for j in range(3)] for c in np.linspace(0, 3, 10)])
            q[:, 0] *= e
            ribbon(g, q, np.linspace(.42, .12, 10), np.linspace(.3, .12, 10), np.zeros(10))
            for c in (3, 5, 7):
                p = q[c]
                ribbon(g, [p, p + V(e * .7, 1.0, 0), p + V(e * .9, 1.9, 0)], [.24, .18, .08], [.2, .16, .08], [0, 0, 0])
    g.look(CONCRETE, (.45, .44, .42), .5)
    for e in (-1, 1):
        g.box((e * 13.3, -2, e * 2.4), (4.2, 2.5, 3.4))
        g.box((e * 8.2, -2, e * .8), (3.0, 2.4, 2.4))


def screen(g, w, sign):
    h = w * .56
    y = 3.4
    g.look(STEEL, DARK, .2)
    g.box((0, y - .3, .45), (w + .6, h + .6, .8), 0, "")
    g.look(SIGN, (1, 1, 1), 0, 2.2, .8)
    g.sign((w / 2, y, .02), (-w, 0, 0), (0, h, 0), sign)
    g.look(STEEL, (.5, .51, .52), .4)
    for e in (-w * .42, 0, w * .42):
        g.beam((e, -2, .4), (e, y + h, .7), .18, .18, False)
        g.beam((e, -2, 4.0), (e, y + h * .75, .9), .14, .14, False)
    g.box((0, 0, 2.6), (w * .8, 1.1, 1.2))


# ---- things that stand there by the hundred ---------------------------------------------------------------------------------

def loft(g, sec, cap=True):
    """a body through cross-sections [(x, [(z, y), ...])], every one with as many points, clockwise seen from +x"""
    R = [[V(x, y, z) for z, y in p] for x, p in sec]
    n = len(R[0])
    for a, b in zip(R, R[1:]):
        for q in range(n - 1):
            g.flat(a[q], a[q + 1], b[q + 1], b[q]) if np.linalg.norm(a[q] - a[q + 1]) + np.linalg.norm(b[q] - b[q + 1]) > 1e-4 else None
    return R


def wheels(g, xs, z, r=.32, w=.22, sides=8):
    for x in xs:
        for e in (-1, 1):
            g.look(STEEL, (.018, .018, .02), .2)
            t = np.arange(sides + 1) * 2 * np.pi / sides
            P = [V(x + np.cos(a) * r, r + np.sin(a) * r, 0) for a in t]
            o = V(0, 0, e * z)
            i = V(0, 0, e * (z - w))
            for a, b in zip(P, P[1:]):
                q = [a + o, b + o, b + i, a + i]
                g.quad(*(q if e > 0 else q[::-1]))
            for k in range(0, sides, 2):
                q = [V(x, r, e * z), P[k] + o, P[k + 1] + o, P[k + 2] + o]
                g.quad(*(q if e < 0 else q[::-1]))
            g.look(CHROME, (.5, .5, .52), .1)
            q = [V(x + a * r * .55, r + b * r * .55, e * (z + .012)) for a, b in ((-1, 0), (0, 1), (1, 0), (0, -1))]
            g.quad(*(q if e < 0 else q[::-1]))


def car(kind=0):
    """A parked car, about 75 quads: hatchback, saloon, estate; x its length, white where the place's paint goes."""
    g = Geo()
    L, tail, h = [(3.95, .10, 1.46), (4.55, .85, 1.42), (4.6, .06, 1.52)][kind]
    a, b = L / 2, -L / 2
    w = .88
    g.look(STEEL, (.75, .75, .75), .12)
    # lower body: sections from the tail to the nose; its sides
    low, belt = .28, .92
    xs = [b, b + .12, b + .6, .2, a - .75, a - .12, a]
    tops = [.72, belt - .02, belt, belt - .02, .80, .66, .5]
    ws = [w - .14, w - .03, w, w, w - .02, w - .10, w - .22]
    for i in range(len(xs) - 1):
        for e in (-1, 1):
            q = [(xs[i], low, e * ws[i]), (xs[i], tops[i], e * (ws[i] - .04)), (xs[i + 1], tops[i + 1], e * (ws[i + 1] - .04)), (xs[i + 1], low, e * ws[i + 1])]
            g.flat(*(q if e > 0 else q[::-1]))
        g.flat((xs[i], tops[i], ws[i] - .04), (xs[i], tops[i], -ws[i] + .04), (xs[i + 1], tops[i + 1], -ws[i + 1] + .04), (xs[i + 1], tops[i + 1], ws[i + 1] - .04))
    g.flat((b, low, -ws[0]), (b, tops[0], -ws[0] + .04), (b, tops[0], ws[0] - .04), (b, low, ws[0]))
    g.flat((a, low, ws[-1]), (a, tops[-1], ws[-1] - .04), (a, tops[-1], -ws[-1] + .04), (a, low, -ws[-1]))
    # the cabin: glass, a roof
    c0, c1 = b + tail, b + tail + .55
    d1, d0 = a - 1.75, a - .95
    t = .60
    P = dict(c0=(c0, belt, .80), c1=(c1, h, t), d1=(d1, h, t), d0=(d0, .82, .78))
    m = lambda p: (p[0], p[1], -p[2])
    g.look(STEEL, (.02, .024, .028), 0)
    g.flat(P["c0"], P["c1"], P["d1"], P["d0"])
    g.flat(m(P["d0"]), m(P["d1"]), m(P["c1"]), m(P["c0"]))
    g.flat(m(P["c0"]), m(P["c1"]), P["c1"], P["c0"])
    g.flat(P["d0"], P["d1"], m(P["d1"]), m(P["d0"]))
    g.look(STEEL, (.75, .75, .75), .12)
    g.flat(P["c1"], m(P["c1"]), m(P["d1"]), P["d1"])
    mid = (c1 + d1) / 2
    for e in (-1, 1):                                        # a door post
        q = [(mid - .05, belt, e * .815), (mid - .03, h, e * (t + .01)), (mid + .05, h, e * (t + .01)), (mid + .07, belt - .02, e * .815)]
        g.flat(*(q if e > 0 else q[::-1]))
    g.look(STEEL, (.03, .03, .03), .3)
    g.box((0, .16, 0), (L - .5, .14, 1.5), 0, "t")
    g.look(STEEL, (.35, .02, .02), 0)
    for e in (-1, 1):
        g.box((b + .02, .62, e * .62), (.1, .16, .26), 0, "bt")
    g.look(STEEL, (.6, .62, .62), 0)
    for e in (-1, 1):
        g.box((a - .16, .52, e * .56), (.2, .13, .3), 0, "b")
    wheels(g, (b + .78, a - .8), .87, .31)
    return g


def van(kind=0):
    """0 a delivery van, 1 a camper van with a high roof and an awning, 2 a caravan"""
    g = Geo()
    if kind == 2:
        g.look(STEEL, (.74, .73, .70), .2)
        prof = [(-2.6, .5), (-2.75, 1.4), (-2.2, 2.55), (1.9, 2.6), (2.6, 1.6), (2.5, .5)]
        wide = 1.1
    else:
        prof = [(-2.7, .35), (-2.72, 2.1 if not kind else 2.5), (-2.6, 2.35 if not kind else 2.95), (.95, 2.35 if not kind else 2.95), (1.75, 1.45), (2.6, 1.05), (2.7, .35)]
        wide = .98
        g.look(STEEL, (.76, .76, .75), .15)
    for (x0, y0), (x1, y1) in zip(prof, prof[1:]):
        g.flat((x0, y0, wide), (x0, y0, -wide), (x1, y1, -wide), (x1, y1, wide))
    c = (-.2, .35)
    for e in (-1, 1):
        for (x0, y0), (x1, y1) in zip(prof, prof[1:]):
            q = [(c[0], .35, e * wide), (x0, y0, e * wide), (x1, y1, e * wide)]
            g.flat(*(q if e > 0 else q[::-1]))
        g.look(STEEL, (.02, .024, .028), 0)
        for x0, x1 in (((-1.7, -.6), (0, 1.0)) if kind == 2 else (((.35, 1.25),) if kind == 0 else ((-1.9, -.9), (.45, 1.2)))):
            q = [(x0, 1.4, e * (wide + .012)), (x0, 2.0, e * (wide + .012)), (x1 - .15, 2.0, e * (wide + .012)), (x1, 1.4, e * (wide + .012))]
            g.flat(*(q if e > 0 else q[::-1]))
        g.look(STEEL, [(.76, .76, .75), (.20, .30, .42), (.42, .16, .12)][kind], .15)
        q = [(-2.5, .95, e * (wide + .01)), (-2.5, 1.12, e * (wide + .01)), (1.7, 1.12, e * (wide + .01)), (1.7, .95, e * (wide + .01))]
        g.flat(*(q if e > 0 else q[::-1]))
        g.look(STEEL, (.76, .76, .75), .15)
    if kind != 2:
        g.look(STEEL, (.02, .024, .028), 0)
        g.flat((1.02, 2.27 if not kind else 2.82, .82), (1.02, 2.27 if not kind else 2.82, -.82), (1.74, 1.5, -.88), (1.74, 1.5, .88))
        g.flat((1.05, 2.31 if not kind else 2.85, .8), (1.05, 2.31 if not kind else 2.85, -.8), (1.78, 1.5, -.88), (1.78, 1.5, .88))
    if kind:                                                # an awning on one side
        g.look(CLOTH, TEAMS[1 if kind == 1 else 4], .2, 0, .35)
        g.flat((-2.3, 2.35, wide), (.6, 2.35, wide), (.6, 2.05, wide + 2.3), (-2.3, 2.05, wide + 2.3), True)
        g.look(STEEL, STEELC, .3)
        for x in (-2.25, .55):
            g.beam((x, 0, wide + 2.25), (x, 2.05, wide + 2.25), .05, .05, False)
    wheels(g, (-1.7, 1.75) if kind != 2 else (-.25,), wide - .02, .34)
    return g


def tent(kind=0):
    """0 a dome, 1 a tunnel, 2 a big family tent, 3 a small ridge tent; white where the paint goes"""
    g = Geo()
    c = (.75, .75, .75)
    if kind in (0, 1):
        r, h, l = (1.25, 1.2, 1.25) if kind == 0 else (1.3, 1.45, 2.3)
        t = np.linspace(0, np.pi, 6)
        k = np.linspace(-1, 1, 5)
        f = (lambda q: max(.06, 1 - q * q) ** .5) if kind == 0 else (lambda q: 1 if abs(q) < .75 else .25)
        P = [[V(q * l, np.sin(a) * h * f(q), -np.cos(a) * r * (f(q) if kind == 0 else (1 if abs(q) < .75 else .7))) for a in t] for q in k]
        for i in range(4):
            g.look(STEEL, c if (i % 2 or kind == 0) else (.62, .62, .6), .1)
            for j in range(5):
                g.flat(P[i][j], P[i][j + 1], P[i + 1][j + 1], P[i + 1][j])
        g.look(STEEL, (.05, .05, .06), .1)
        q = [V(.35 * l, .02, r * .9), V(.2 * l, h * .62, r * .74), V(-.2 * l, h * .62, r * .74), V(-.35 * l, .02, r * .9)]
        g.flat(*q, both=True)
    elif kind == 2:
        for a, b, y in ((0, 0, 0),):
            g.look(STEEL, c, .1)
            w, d, e, h = 2.6, 1.9, 1.7, 2.5
            for s in (-1, 1):
                q = [(-w * s, 0, d * s), (-w * s * .94, e, d * s), (w * s * .94, e, d * s), (w * s, 0, d * s)]
                g.flat(*q)
                g.flat((-w * s * .94, e, d * s), (-w * s * .7, h, 0), (w * s * .7, h, 0), (w * s * .94, e, d * s))
                g.look(STEEL, (.62, .62, .6), .1)
                g.flat((w * s, 0, d * s), (w * s * .94, e, d * s), (w * s * .94, e, -d * s), (w * s, 0, -d * s))
                g.flat((w * s * .94, e, d * s), (w * s * .7, h, 0), (w * s * .94, e, -d * s))
                g.look(STEEL, c, .1)
            g.look(STEEL, (.04, .04, .05), .1)
            g.face((.8, .02, -d - .02), (-1.6, 0, 0), (0, 1.5, 0))
    else:
        g.look(STEEL, c, .1)
        for s in (-1, 1):
            g.flat((-1.3 * s, 0, 1.0 * s), (-1.2 * s, 1.35, 0), (1.2 * s, 1.35, 0), (1.3 * s, 0, 1.0 * s))
            g.look(STEEL, (.45, .45, .44), .1)
            g.flat((1.3 * s, 0, 1.0 * s), (1.2 * s, 1.35, 0), (1.3 * s, 0, -1.0 * s))
            g.look(STEEL, c, .1)
    return g


def pagoda(w=5.0, sides=False):
    """a white event tent with a peak; its rim takes the paint"""
    g = Geo()
    h = w / 2
    g.look(STEEL, (.8, .8, .78), .12)
    peak = V(0, 4.6, 0)
    for i in range(4):
        a = i * np.pi / 2
        R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
        p, q = R @ V(h, 2.5, -h), R @ V(-h, 2.5, -h)
        m0, m1 = p * .45 + V(0, 3.05 - 2.5 * .45, 0), q * .45 + V(0, 3.05 - 2.5 * .45, 0)
        g.flat(p, m0, m1, q)
        g.flat(m0, peak, m1)
        g.flat(p - V(0, .35, 0), p, q, q - V(0, .35, 0), True)
        g.beam(R @ V(h - .05, 0, -h + .05), R @ V(h - .05, 2.5, -h + .05), .09, .09, False)
        if sides and i != 0:
            g.flat(p * V(1, 0, 1), p, q, q * V(1, 0, 1), True)
    g.look(STEEL, (.75, .7, .6), .3)
    if not sides:
        g.box((0, 0, 1.2), (3.6, 1.0, .7))
    return g


def hospitality(k=0):
    """a team's house in the paddock: two storeys of glass, a terrace, a flat roof; 14 x 9 m; its bands take the paint"""
    g = Geo()
    g.look(STEEL, (.18, .185, .2), .1)
    g.box((0, 0, 0), (14, .3, 9))
    g.look(GLASS, (.45, .47, .5), 0, 1.3, 1.75, .8)
    g.box((0, .3, .6), (13.4, 3.0, 7.4), 0, "bt")
    g.look(STEEL, (.8, .8, .8), .1)
    g.box((0, 3.3, 0), (14, .7, 9), 0, "")
    g.look(GLASS, (.45, .47, .5), 0, 1.3, 1.75, .8)
    g.box((1.4, 4.0, 1.0), (10.4, 2.8, 6.4), 0, "bt")
    g.look(STEEL, (.8, .8, .8), .1)
    g.box((.6, 6.8, .4), (12.6, .45, 8.2), 0, "")
    rail(g, (7, 4.0, -4.4), (-7, 4.0, -4.4))
    rail(g, (-7, 4.0, -4.4), (-7, 4.0, 4.4))
    g.look(STEEL, (.05, .05, .055), .1)
    g.box((4.4, .3, -3.2), (2.2, 2.4, .2), 0, "")
    return g


def lorry():
    """a team's lorry: tractor and a long trailer that takes the paint; x its length"""
    g = Geo()
    g.look(STEEL, (.78, .78, .78), .08)
    g.box((-1.9, 1.05, 0), (13.2, 2.95, 2.5), 0, "")
    g.look(STEEL, (.10, .10, .11), .1)
    for e in (-1, 1):
        q = [(-8.4, 1.6, e * 1.262), (-8.4, 1.95, e * 1.262), (4.6, 3.2, e * 1.262), (4.6, 2.2, e * 1.262)]
        g.flat(*(q if e > 0 else q[::-1]))
    g.box((-1.9, .55, 0), (12.4, .5, 1.2), 0, "t")
    g.look(STEEL, (.78, .78, .78), .08)
    g.box((6.3, .55, 0), (2.1, 2.9, 2.46), 0, "")
    g.look(STEEL, (.02, .024, .028), 0)
    g.flat((7.37, 1.75, 1.1), (7.37, 2.85, 1.05), (7.37, 2.85, -1.05), (7.37, 1.75, -1.1))
    for e in (-1, 1):
        q = [(5.9, 1.8, e * 1.24), (5.9, 2.7, e * 1.24), (7.0, 2.7, e * 1.24), (7.2, 1.8, e * 1.24)]
        g.flat(*(q if e > 0 else q[::-1]))
    wheels(g, (-7.0, -5.8, -4.6, 4.3, 6.6), 1.22, .5, .32)
    return g


def single_seater():
    """an open-wheeled racing car, x forward, 5.4 m; the paint on its body"""
    g = Geo()
    body = (.75, .75, .75)
    g.look(STEEL, body, .02)
    # nose, chassis, engine cover as boxes that taper
    S = [(2.75, .10, .18, .10), (2.1, .16, .30, .12), (1.0, .26, .58, .10), (.45, .34, .66, .08), (-.4, .36, .66, .08), (-.55, .30, 1.0, .08), (-1.5, .20, .74, .10), (-2.35, .10, .5, .2)]
    for (x0, w0, h0, l0), (x1, w1, h1, l1) in zip(S, S[1:]):
        for e in (-1, 1):
            q = [(x1, l1, e * w1), (x1, h1, e * w1 * .7), (x0, h0, e * w0 * .7), (x0, l0, e * w0)]
            g.flat(*(q if e > 0 else q[::-1]))
        if not (x0 == .45):
            g.flat((x1, h1, w1 * .7), (x1, h1, -w1 * .7), (x0, h0, -w0 * .7), (x0, h0, w0 * .7))
    for e in (-1, 1):                                        # side pods
        q = [(.35, .12, .34), (.35, .52, .34), (-1.6, .30, .24), (-1.6, .12, .24)]
        o = [(.35, .12, .72), (.35, .52, .70), (-1.6, .28, .36), (-1.6, .12, .36)]
        q, o = [(a, b, e * c) for a, b, c in q], [(a, b, e * c) for a, b, c in o]
        f = o[::-1] if e > 0 else o
        g.flat(*(o[3], o[2], o[1], o[0]) if e > 0 else (o[0], o[1], o[2], o[3]))
        t = [q[1], o[1], o[2], q[2]]
        g.flat(*(t if e < 0 else t[::-1]))
        g.look(STEEL, (.02, .02, .02), 0)
        t = [q[0], q[1], o[1], o[0]]
        g.flat(*(t if e < 0 else t[::-1]))
        g.look(STEEL, body, .02)
    g.look(STEEL, (.03, .03, .032), .05)
    g.box((-.1, .06, 0), (3.6, .05, 1.35), 0, "")
    g.box((-.1, .55, 0), (.8, .1, .44), 0, "b")
    g.look(STEEL, (.8, .8, .8), .05)
    g.lathe((-.25, .62, 0), [(.13, 0), (.15, .12), (.12, .24), (.01, .29)], 7)
    g.look(STEEL, (.03, .03, .032), .05)
    g.tube([(.35, .72, 0), (.2, .90, .0), (-.1, .93, .22), (-.45, .84, .3)], .03, 4)
    g.tube([(.2, .90, 0), (-.1, .93, -.22), (-.45, .84, -.3)], .03, 4)
    g.look(STEEL, body, .02)
    g.box((2.55, .12, 0), (.42, .04, 1.86), 0, "")
    g.box((-2.35, .86, 0), (.34, .05, 1.0), 0, "")
    for e in (-1, 1):
        g.box((2.5, .08, e * .93), (.6, .22, .03), 0, "")
        g.box((-2.3, .42, e * .5), (.55, .55, .03), 0, "")
    g.look(STEEL, (.05, .05, .055), .1)
    for x in (1.65, -1.6):
        for y in (.24, .42):
            g.beam((x - .1, y, -.7), (x - .1, y, .7), .04, .03, False)
    wheels(g, (1.65,), .95, .34, .32, 12)
    wheels(g, (-1.6,), .97, .35, .40, 12)
    return g


def prototype():
    """a closed long-distance racing car, x forward, 4.7 m; the paint on its body, a fin, a wing, lit lamps"""
    g = Geo()
    c = (.75, .75, .75)
    xs = [2.35, 2.1, 1.5, .8, .1, -.9, -1.7, -2.3]
    side = [.30, .52, .72, .52, .55, .62, .76, .60]
    mid = [.24, .36, .50, .66, .70, .66, .56, .52]
    w = [.80, .95, .98, .92, .92, .96, .99, .94]
    g.look(STEEL, c, .02)
    for i in range(len(xs) - 1):
        a, b = i + 1, i
        for e in (-1, 1):
            q = [(xs[a], .1, e * w[a]), (xs[a], side[a], e * w[a] * .97), (xs[b], side[b], e * w[b] * .97), (xs[b], .1, e * w[b])]
            g.flat(*(q if e > 0 else q[::-1]))
            q = [(xs[a], side[a], e * w[a] * .97), (xs[a], side[a], e * w[a] * .62), (xs[b], side[b], e * w[b] * .62), (xs[b], side[b], e * w[b] * .97)]
            g.flat(*(q if e > 0 else q[::-1]))
            q = [(xs[a], side[a], e * w[a] * .62), (xs[a], mid[a], e * .42), (xs[b], mid[b], e * .42), (xs[b], side[b], e * w[b] * .62)]
            g.flat(*(q if e > 0 else q[::-1]))
        g.flat((xs[a], mid[a], .42), (xs[a], mid[a], -.42), (xs[b], mid[b], -.42), (xs[b], mid[b], .42))
    g.look(STEEL, (.03, .03, .035), .05)
    g.flat((-2.3, .1, -.94), (-2.3, .55, -.92), (-2.3, .55, .92), (-2.3, .1, .94))
    g.flat((2.35, .06, .8), (2.35, .3, .78), (2.35, .3, -.78), (2.35, .06, -.8))
    # the cockpit
    g.look(STEEL, (.02, .024, .03), 0)
    P = [(.95, .62, .40), (.25, 1.02, .28), (-.45, 1.04, .26), (-1.3, .72, .34)]
    m = lambda p: (p[0], p[1], -p[2])
    g.flat(P[0], P[1], m(P[1]), m(P[0]))
    for e in (0, 1):
        q = [P[3], P[2], P[1], P[0]]
        q = q if e == 0 else [m(p) for p in q[::-1]]
        g.flat(*q)
    g.look(STEEL, c, .02)
    g.flat(P[2], m(P[2]), m(P[1]), P[1])
    g.flat(P[3], m(P[3]), m(P[2]), P[2])
    g.box((-1.55, .60, 0), (1.3, .42, .03), 0, "b")
    g.box((-2.2, .98, 0), (.36, .04, 1.8), 0, "")
    g.look(STEEL, (.03, .03, .035), .05)
    for e in (-1, 1):
        g.box((-2.2, .55, e * .45), (.3, .44, .03), 0, "b")
        g.box((-2.2, .82, e * .9), (.4, .26, .03), 0, "")
    g.look(LAMP, (1.0, .97, .85), 0, 4.0, .6)
    for e in (-1, 1):
        q = [(2.12, .44, e * .88), (1.95, .56, e * .86), (1.97, .56, e * .64), (2.14, .44, e * .62)]
        g.flat(*(q if e < 0 else q[::-1]))
    wheels(g, (1.42, -1.45), .985, .35, .3, 10)
    return g


def helicopter():
    g = Geo()
    g.look(STEEL, (.75, .75, .75), .08)
    S = [(2.4, .1, .9, .7), (1.9, .55, 1.35, .45), (1.0, .8, 1.9, .4), (-.6, .8, 2.1, .45), (-1.7, .45, 1.9, .9), (-6.0, .1, 1.75, 1.45)]
    for (x0, w0, h0, l0), (x1, w1, h1, l1) in zip(S, S[1:]):
        g.look(STEEL, (.02, .024, .03) if x0 > .9 else (.75, .75, .75), .05)
        for e in (-1, 1):
            q = [(x1, l1, e * w1), (x1, h1, e * w1 * .7), (x0, h0, e * w0 * .7), (x0, l0, e * w0)]
            g.flat(*(q if e > 0 else q[::-1]))
        g.look(STEEL, (.75, .75, .75), .05)
        g.flat((x1, h1, w1 * .7), (x1, h1, -w1 * .7), (x0, h0, -w0 * .7), (x0, h0, w0 * .7))
        g.flat((x0, l0, w0), (x0, l0, -w0), (x1, l1, -w1), (x1, l1, w1))
    g.box((-5.9, 1.3, 0), (.7, 1.6, .08), 0, "")
    g.look(STEEL, (.06, .06, .065), .1)
    g.box((-.4, 2.1, 0), (.3, .5, .3))
    for a in range(3):
        d = V(np.cos(a * 2.094 + .4), 0, np.sin(a * 2.094 + .4))
        g.beam(V(-.4, 2.55, 0), V(-.4, 2.45, 0) + d * 5.2, .28, .04)
    for e in (-1, 1):
        g.beam((-1.6, .06, e * 1.0), (1.7, .06, e * 1.0), .08, .08)
        for x in (-.9, 1.0):
            g.beam((x, .06, e * 1.0), (x, .6, e * .6), .06, .06, False)
    return g


def stall():
    """a food van's little brother: a trailer with an open flap, a striped awning, a lit counter"""
    g = Geo()
    g.look(STEEL, (.76, .76, .76), .15)
    g.box((0, .5, .3), (4.6, 2.2, 2.1), 0, "f")
    g.look(STEEL, (.76, .76, .76), .15)
    g.face((2.3, .5, -.75), (-4.6, 0, 0), (0, .75, 0))
    g.look(PLASTER, (.55, .5, .42), .1)
    g.face((2.2, 1.25, .5), (-4.4, 0, 0), (0, 1.4, 0))
    g.look(LAMP, (1, .85, .6), 0, 3.0, .45)
    g.face((2.0, 2.35, .45), (-4.0, 0, 0), (0, .2, 0))
    g.look(CLOTH, (.45, .05, .04), .1, 0, .3)
    g.flat((2.4, 2.75, -.75), (-2.4, 2.75, -.75), (-2.4, 2.35, -2.3), (2.4, 2.35, -2.3), True)
    g.look(STEEL, (.6, .58, .5), .2)
    g.box((0, 1.2, -.95), (4.4, .06, .4), 0, "")
    g.look(SIGN, (1, 1, 1), 0, .8, .3)
    g.sign((1.6, 2.72, -.7), (-3.2, 0, 0), (0, .9, 0), 9)
    wheels(g, (0,), .9, .3, .2)
    return g


def mast(h=26.0):
    """a floodlight mast"""
    g = Geo()
    g.look(STEEL, (.55, .56, .57), .3)
    g.lathe((0, -1, 0), [(.42, 0), (.18, h + 1)], 8)
    g.box((0, h - .2, 0), (4.4, 2.2, .3), 0, "")
    g.look(LAMP, (1, .95, .82), 0, 9.0, .15)
    for i in range(4):
        for j in range(2):
            g.face((-1.0 + i * 1.05 + .4, h + .1 + j * 1.0, -.17), (-.85, 0, 0), (0, .8, 0))
    return g


def pitwall(g, L):
    """the teams' stands on the pit wall: roofs, screens, seats; x along it, the wall at z = 0, the lane on +z"""
    g.look(CONCRETE, (.58, .58, .57), .4)
    g.box((0, -.6, 0), (L, 1.75, .3))
    g.look(CHROME, (.6, .6, .6), 0)
    g.beam((-L / 2, 1.5, 0), (L / 2, 1.5, 0), .05, .05, False)
    n = int(L / 15)
    for i in range(n):
        x = -L / 2 + (i + .5) * L / n
        c = TEAMS[(i * 3 + 1) % len(TEAMS)]
        g.look(STEEL, c, .15)
        g.box((x, 0, .75), (4.2, 1.25, .8))
        g.box((x, 2.75, .7), (4.8, .16, 2.0), 0, "")
        g.look(STEEL, (.2, .2, .21), .15)
        for e in (-2.1, 2.1):
            g.beam((x + e, 0, 1.4), (x + e, 2.8, 1.3), .09, .09, False)
        g.look(LAMP, (.6, .8, 1), 0, 1.4, .5)
        g.face((x + 1.7, 1.45, .35), (-3.4, 0, 0), (0, .55, .05), True)


def gantry(g, w, y=6.2):
    """a light portal over the pit lane; x across it"""
    g.look(STEEL, (.6, .61, .62), .2)
    for e in (-w / 2, w / 2):
        g.beam((e, -.5, 0), (e, y + .8, 0), .3, .3)
    g.box((0, y, 0), (w, .8, .5), 0, "")
    g.look(SIGN, (1, 1, 1), 0, 1.0, .3)
    g.sign((3.2, y - .2, -.27), (-6.4, 0, 0), (0, 1.3, 0), 10)

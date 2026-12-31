"""wild_trees.py (v8.2): the models of the wild plants, grown from numbers: SPECIES below says how each one grows.
  /opt/bpyenv/bin/python tools/real/plants/wild_trees.py [id ...]          -> /tmp/plants/mesh/<id>_<variant>_<lod>.bin + meshes.json
  godot --headless --path . --script res://tools/real/plants/wild_pack.gd  -> assets/real/models/plants/wild/*.res + kit.json
  xvfb-run ... godot --path . --script res://tools/real/plants/wild_far.gd -> their pictures for far away
Like trees.py (the vertex layout is its): 1 unit = 1 m, y up, the foot at 0; model 0 near, 1 middle distance. UV2.x = layer of wild_leaves.py.
kind: conifer (a trunk with branches as folded cards), crown (limbs grown to the tips of a crown of sprays), palm (fronds from one point:
palms, ferns, bananas), bamboo, joshua, cactus, patch (standing cards), ball, scan (a photographed log or stump, thinned)."""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trees as T  # noqa: E402
from shoot import circles  # noqa: E402
from trees import Mesh, nz, rot  # noqa: E402
from wild_leaves import LAYERS  # noqa: E402

LA = {n: i for i, n in enumerate(LAYERS)}
T.LA = LA
UP = np.array([0., 1, 0])
OUT = "/tmp/plants/mesh"


def ribbon(m, pts, side, w, layer, u=(0, .5, 1), v=(1, 0), fold=0., normal=None, ao=(1, 1), flex=(.3, 1), phase=0., taper=None):
    """A strip of pictures along pts (from its base outwards): u across, v along; fold: how far its edges hang (m per m of half width)."""
    n = len(pts)
    P, N, U, C = [], [], [], []
    t = np.gradient(np.asarray(pts, float), axis=0)
    mid = (u[0] + u[-1]) / 2
    half = max(abs(u[-1] - mid), 1e-6)
    for i in range(n):
        f = i / (n - 1)
        sd = nz(side - nz(t[i]) * (np.asarray(side) @ nz(t[i])))
        nn = nz(np.cross(sd, t[i]))
        nn = nn if nn[1] >= 0 or fold is None else -nn
        ww = w * (1 if taper is None else taper(f))
        for a in u:
            q = (a - mid) / half
            P.append(pts[i] + sd * ww * .5 * q - nn * abs(q) * ww * .5 * (fold or 0))
            N.append(normal(P[-1], nn, f) if normal else nn)
            U.append((a, v[0] + (v[1] - v[0]) * f))
            C.append((ao[0] + (ao[1] - ao[0]) * f, phase, flex[0] + (flex[1] - flex[0]) * f, 1))
    k = len(u)
    I = []
    for i in range(n - 1):
        for j in range(k - 1):
            a = i * k + j
            I += [a, a + 1, a + k, a + 1, a + k + 1, a + k]
    m.add(P, N, U, layer, C, I)


def fin(m, pts, down, w, layer, half, normal, ao, flex, phase, v=(1, 0)):
    """Half of a branch's picture hanging from its rib."""
    n = len(pts)
    P, N, U, C = [], [], [], []
    for i in range(n):
        f = i / (n - 1)
        for a in (0, 1):
            P.append(pts[i] + down[i] * w * .5 * a)
            N.append(normal(P[-1], UP, f))
            U.append((.5 + half * .5 * a, v[0] + (v[1] - v[0]) * f))
            C.append(((ao[0] + (ao[1] - ao[0]) * f) * (1 - .35 * a), phase, min(1, flex[0] + (flex[1] - flex[0]) * f + .15 * a), 1))
    I = []
    for i in range(n - 1):
        a = i * 2
        I += [a, a + 1, a + 2, a + 1, a + 3, a + 2]
    m.add(P, N, U, layer, C, I)


# ---- conifers -------------------------------------------------------------------------------------
def conifer(sp, seed, lod):
    r = np.random.default_rng(seed)
    m = Mesh()
    H, R, y0 = sp["h"], sp["r"], sp["clear"]
    lean = np.array([r.normal(), 0, r.normal()]) * sp.get("lean", .012)
    wob = np.cumsum(r.normal(0, sp.get("crook", .006), (12, 3)), 0) * [1, 0, 1] * H
    at = lambda y: np.array([0, y, 0]) + lean * H * (y / H) ** 2 + wob[min(int(y / H * 11), 10)] * (1 - (y / H * 11) % 1) + wob[min(int(y / H * 11) + 1, 11)] * ((y / H * 11) % 1)   # noqa: E731
    k = 12 if lod == 0 else 5
    F = np.linspace(0, 1, k) ** 1.15
    g = sp["girth"]
    m.tube([at(H * f) for f in F], [max(g * (1 - f) ** .9 * (1 + .45 * max(0, 1 - f * 22)), .012) for f in F], 9 if lod == 0 else 5, LA[sp["bark"]], sp.get("bark_tile", 1.1),
           ao=[(.85 if H * f < y0 * .8 else .5) * (.7 + .3 * min(1, f * H / .6)) for f in F], flex=(0, .25), phase=.3)
    n = sp["n"] if lod == 0 else int(sp["n"] * sp.get("mid", .36))
    grow = 1.0 if lod == 0 else sp.get("grow", 1.32)
    leaf = LA[sp["leaf"]]
    seg = 3 if lod == 0 else 2
    el0, el1 = sp.get("el0", -.18), sp.get("el1", .85)
    bend, lift = sp.get("bend", .35), sp.get("lift", .35)
    a0 = r.random() * 6.28
    gaps = [(r.random() * 6.28, r.uniform(.1, .8), r.uniform(.25, .5)) for _ in range(sp.get("gaps", 4))]
    for i in range(n):
        t = ((i + r.uniform(.1, .9)) / n) ** sp.get("dense", .88)
        y = y0 + (H - y0) * t * .975
        a = a0 + i * 2.39996 + r.normal(0, .28)
        o = np.array([math.cos(a), 0, math.sin(a)])
        L = R * (1 - t) ** sp.get("cone", .66) * min(1, sp.get("foot", .72) + t * 2.2) * r.uniform(1 - sp.get("rough", .30), 1.12) * (1 if lod == 0 else 1.03)
        for ga, gt, gw in gaps:   # (a side that has lost some branches)
            if abs((a - ga + math.pi) % 6.283 - math.pi) < .55 and abs(t - gt) < gw * .3:
                L *= .62
        L = max(L, sp.get("least", .34) + .035 * H * (1 - t) ** .5 * sp.get("least", .34) * 2)
        el = el0 + (el1 - el0) * t ** sp.get("elp", 2.2) + r.normal(0, .09)
        d = o * math.cos(el) + UP * math.sin(el)
        p = at(y) + o * g * (1 - y / H) * .5
        pts = [p.copy()]
        for q in range(seg):
            f = (q + .5) / seg
            e2 = el - bend * math.sin(f * math.pi) * (1 - t * .6) + lift * f * f * (1 - t * .5)
            d = o * math.cos(e2) + UP * math.sin(e2)
            pts.append(pts[-1] + d * L / seg)
        pts = np.array(pts)
        ph = (i * .137) % 1
        sd = nz(np.cross(d, UP)) if abs(d[1]) < .98 else np.cross(o, UP)
        sd = rot(sd, d, r.normal(0, .22))
        w = L * sp.get("wide", .86) * grow * r.uniform(.9, 1.15)
        low = .72 + .28 * t
        sh = lambda P, nn, f: nz(o * .75 + UP * (.35 + .3 * t) + nn * (.55 if nn[1] > 0 else 0) + (np.asarray(P) - at(y)) * .12)   # noqa: E731
        fl = (.15 + .25 * t, .55 + .35 * t)
        ribbon(m, pts, sd, w, leaf, (0, .5, 1) if lod == 0 else (0, .5, 1), fold=sp.get("fold", .45), normal=sh, ao=(.30 * low, low), flex=fl, phase=ph)
        if sp.get("fins", 1) and (lod == 0 or i % 2 == 0):
            dn = [nz(-UP * 1.0 + rot(sd, UP, 0) * r.normal(0, .35) + o * .12) for _ in range(seg + 1)]
            fin(m, pts, dn, w * sp.get("hang", .8), leaf, r.choice([-1, 1]), sh, (.22 * low, .70 * low), fl, ph)
    # the leader: the last shoot, upright
    s = sp.get("tip", 1.0) * (1.0 if lod == 0 else 1.25)
    b = at(H) - UP * s * .8
    for a in ((0, 1.57) if lod == 0 else (.7,)):
        ribbon(m, [b, b + UP * s * .55, b + UP * s * 1.05], np.array([math.cos(a), 0, math.sin(a)]), s * .55, leaf, (0, .5, 1), fold=None, normal=lambda P, nn, f: nz(np.asarray(P) - b + UP * .4), ao=(.8, 1), flex=(.6, 1), phase=.5)
    if lod == 0:   # dead lower branches
        for i in range(sp.get("dead", 0)):
            y = max(.8, y0 * r.uniform(.25, 1.05))
            a = r.random() * 6.28
            o = np.array([math.cos(a), r.normal(-.15, .15), math.sin(a)])
            L = r.uniform(.5, 1.3)
            p = at(y) + o * g * .5
            ribbon(m, [p, p + nz(o) * L], np.cross(nz(o), [r.normal(0, .3), 1, r.normal(0, .3)]), L * .8, LA["twigs"], (0, 1), normal=lambda P, nn, f: nz(o * .5 + UP * .5), ao=(.5, .8), flex=(0, .2), phase=.1)
    return m


# ---- crowns of sprays -----------------------------------------------------------------------------
def clouds(r, sp):
    """A crown is a few boughs, each a flat cloud of foliage with gaps between: [(centre, radius, half height)], and the tips of its twigs."""
    low, H, R = sp.get("low", sp["trunk"] * .9), sp["h"], sp["r"]
    n, cr, flat = sp["boughs"], sp.get("bough_r", .42) * R, sp.get("bough_h", .55)
    form = sp.get("form", "round")
    C = []
    k = 0
    while len(C) < n and k < 4000:
        k += 1
        q = cr * r.uniform(.68, 1.2)
        a = r.random() * 6.28
        f = (len(C) + r.random()) / n
        if form == "umbrella":
            rr = max(R - q * .9, 0) * math.sqrt(r.random())
            y = H - q * flat - (H - low - 2 * q * flat) * ((rr / R) ** 2 * .75 + .25 * r.random())
        else:
            y = low + q * flat + (H - low - 2 * q * flat) * f
            u = (y - low) / (H - low)
            env = math.sin(math.pi * min(1, max(0, u)) ** sp.get("belly", .72)) ** .55
            rr = max(R * env - q * .9, 0) * (r.uniform(.55, 1) if f < .85 else r.uniform(0, .5))
        c = np.array([math.cos(a) * rr, y, math.sin(a) * rr])
        room = sp.get("room", .80) * (1 if k < 2500 else .6)
        if all(np.linalg.norm((c - o) / [1, max(flat, .5), 1]) > (q + p) * room for o, p, _ in C):
            C.append((c, q, q * flat))
    per = max(3, int(sp["tips"] / max(len(C), 1)))
    tips, own = [], []
    for i, (c, q, h) in enumerate(C):
        got, k = 0, 0
        m = max(3, int(per * (q / cr) ** 2))
        while got < m and k < 500:
            k += 1
            d = nz(r.normal(0, 1, 3)) * r.uniform(.35, 1) ** .5
            d[1] = abs(d[1]) if r.random() < .72 else d[1] * .7
            t = c + d * [q, h, q]
            if all(np.linalg.norm(t - o) > sp["gap"] for o in tips):
                tips.append(t)
                own.append(i)
                got += 1
    return C, tips, own


def limbs(r, sp, C, tips, own):
    """The skeleton: a trunk with a leader, a limb to each bough, twigs to the tips. -> nodes, parents, tips' nodes, top of the trunk"""
    P, par = [np.zeros(3)], [-1]
    ht, H = sp["trunk"], sp["h"]
    lean = np.array([r.normal(), 0, r.normal()]) * sp.get("lean", .04)
    end = ht + (H - ht) * sp.get("lead", .55)
    k = max(4, int(end / .9))
    wob = np.zeros(3)
    for i in range(1, k + 1):
        f = i / k
        wob = wob * .8 + np.array([r.normal(), 0, r.normal()]) * sp.get("crook", .02) * end * .35 * (1 if f * end > ht * .6 else .45)
        P.append(np.array([0, end * f, 0]) + lean * end * f * f + wob * f)
        par.append(i - 1)
    lead = len(P) - 1
    top = max(1, min(range(1, lead + 1), key=lambda i: abs(P[i][1] - ht)))
    hub = {}
    for b in sorted(range(len(C)), key=lambda b: C[b][0][1]):
        c, q, h = C[b]
        rr = math.hypot(c[0], c[2])
        ys = c[1] - rr * sp.get("rise", .75) - h * .5
        s0 = min(range(top, lead + 1), key=lambda i: abs(P[i][1] - ys))
        p0, e = P[s0], c - UP * h * .45
        m = max(2, int(np.linalg.norm(e - p0) / .8))
        last = s0
        for i in range(1, m + 1):
            f = i / m
            x = p0 + (e - p0) * f
            x[1] = p0[1] + (e[1] - p0[1]) * f ** sp.get("limb_curve", .8)
            P.append(x + r.normal(0, .05, 3) * sp["r"] * .35 * math.sin(f * 3.14) * sp.get("gnarl", 1))
            par.append(last)
            last = len(P) - 1
        hub[b] = last
    n0 = len(P)
    ends = []
    order = np.argsort([np.linalg.norm(t - C[o][0]) for t, o in zip(tips, own)])
    lists = {b: [h, par[h]] for b, h in hub.items()}
    for i in order:
        t, b = tips[i], own[i]
        J = lists[b]
        A = np.array([P[j] for j in J])
        d = np.linalg.norm(A - t, axis=1) + np.where(A[:, 1] > t[1] + .3, 1.2, 0)
        j = J[int(np.argmin(d))]
        L = np.linalg.norm(t - P[j])
        m = max(1, int(L / .7))
        p0, last = P[j].copy(), j
        for q in range(1, m + 1):
            f = q / m
            x = p0 + (t - p0) * f
            x[1] -= sp.get("sag", .05) * L * math.sin(f * 3.14)
            P.append(x + r.normal(0, .03, 3) * L * (f < 1))
            par.append(last)
            last = len(P) - 1
            J.append(last)
        ends.append((last, b))
    del n0
    return np.array(P), np.array(par), ends, top, lead


def roots(m, r, sp, lod, y0):
    """Buttresses round the foot and creepers up the trunk of a jungle tree."""
    bark = LA[sp["bark"]]
    if sp.get("buttress"):
        k = sp["buttress"]
        g = sp["girth"]
        for i in range(k):
            a = 6.283 * i / k + r.normal(0, .15)
            o = np.array([math.cos(a), 0, math.sin(a)])
            s = np.cross(o, UP)
            hh, L = sp["fin_h"] * r.uniform(.7, 1.15), sp["fin_r"] * r.uniform(.75, 1.15)
            th = g * .22
            pr = [(0, 1), (.12, .72), (.30, .40), (.55, .18), (.8, .07), (1, -.02)] if lod == 0 else [(0, 1), (.3, .36), (1, -.02)]
            for sg in (-1, 1):
                Q, N, U, C = [], [], [], []
                for f, y in pr:
                    base = o * (g * .75 + L * f)
                    for y2 in (y * hh, -.35):
                        Q.append(base + UP * y2 + s * sg * th * (1 - .75 * f) * (.35 if y2 > 0 else 1.0))
                        N.append(nz(s * sg * 1.0 + o * .25 + UP * (.25 if y2 > 0 else .05)))
                        U.append((f * L * .7, -y2 * .6))
                        C.append(((.9 if y2 > 0 else .45), .1, 0, 0))
                I = []
                for z in range(len(pr) - 1):
                    b = 2 * z
                    I += [b, b + 1, b + 2, b + 1, b + 3, b + 2] if sg > 0 else [b, b + 2, b + 1, b + 1, b + 2, b + 3]
                m.add(Q, N, U, bark, C, I)
    if sp.get("wrap") and lod == 0:   # creepers up the trunk
        for i in range(sp["wrap"]):
            a = r.random() * 6.28
            o = np.array([math.cos(a), 0, math.sin(a)])
            y = r.uniform(.5, y0 * .75)
            L = r.uniform(1.6, 3.2)
            rr = sp["girth"] * 1.12
            ribbon(m, [o * rr + UP * y, o * rr * 1.05 + UP * (y + L)], np.cross(o, UP), 1.3, LA["liana"], (0, .5), fold=None, normal=lambda Q, nn, f: nz(o + UP * .3), ao=(.8, .9), flex=(0, .1), phase=r.random())


def crown(sp, seed, lod):
    r = np.random.default_rng(seed)
    m = Mesh()
    boughs = "boughs" in sp
    if boughs:
        C, tips, own = clouds(r, sp)
        P, par, ends, top, _ = limbs(r, sp, C, tips, own)
        own = dict(ends)
        ends = [e for e, _ in ends]
    else:
        tips = T.shape_points(r, sp, sp["tips"])
        P, par, ends, top = T.grow(r, sp, tips)
    n = len(P)
    kids = [[] for _ in range(n)]
    for i in range(1, n):
        kids[par[i]].append(i)
    w = np.zeros(n)
    for i in range(n - 1, -1, -1):
        w[i] = max(1.0, sum(w[k] for k in kids[i]))
    rad = np.maximum(sp["girth"] * (w / w[0]) ** sp.get("pipe", .5), .012)
    rad[0] *= sp.get("foot", 1.45)
    bark, y0, H = LA[sp["bark"]], sp["trunk"], sp["h"]
    done = set()
    flexof = lambda i: min(1, max(0, (np.linalg.norm(P[i] - P[top]) if P[i][1] > y0 * .8 else 0) / (sp["r"] * 1.6))) * .55   # noqa: E731
    for i in range(n):
        for k in kids[i]:
            if k in done or (i > 0 and k == max(kids[i], key=lambda q: w[q])):
                continue
            chain = [i, k]
            done.add(k)
            while kids[chain[-1]]:
                j = max(kids[chain[-1]], key=lambda q: w[q])
                chain.append(j)
                done.add(j)
            Rr = rad[chain]
            Rr[0] = min(Rr[0], Rr[1] * 1.3)
            big = Rr[1]
            if big < (sp.get("fine", .018) if lod == 0 else .07):
                continue
            if lod == 1 and len(chain) > 4:
                q = list(range(0, len(chain), 2))
                q = q if q[-1] == len(chain) - 1 else q + [len(chain) - 1]
                chain = [chain[x] for x in q]
                Rr = Rr[q]
            sides = (10 if big > .16 else 6 if big > .07 else 4 if big > .035 else 3) if lod == 0 else (6 if big > .16 else 3)
            m.tube(P[chain], Rr, sides, bark, sp.get("bark_tile", 1.0), ao=[.60 + .40 * min(1, x[1] / .7) if x[1] < y0 else sp.get("bark_in", .70) for x in P[chain]],
                   flex=(flexof(chain[0]), flexof(chain[-1])), phase=(chain[-1] * .137) % 1)
    c = np.array([P[top][0], y0 + (H - y0) * .38, P[top][2]])
    leaves = [LA[x] for x in (sp["leaf"] if isinstance(sp["leaf"], (list, tuple)) else [sp["leaf"]])]
    S, per = sp["card"], sp["per"]
    E = ends
    if lod == 1:
        E = sorted(ends, key=lambda e: own[e])[::sp.get("skip", 3)] if boughs else ends[::sp.get("skip", 3)]
        S = S * sp.get("grow", 1.55)
        per = max(1, per - 1)
    low = sp.get("low", y0 * .9)
    half = np.array([sp["r"], (H - low) / 2, sp["r"]])
    mid = np.array([P[top][0], low + half[1], P[top][2]])
    droop = sp.get("droop", 0.)
    flat = sp.get("flat", .3)
    for e in E:
        t = P[e]
        out = nz(t - c)
        go = nz(t - P[par[e]])
        cc = c - np.array([0, (H - y0) * .15, 0])
        if boughs:   # (each bough is lit as a thing of its own: bright on top, dark below)
            bc, bq, bh = C[own[e]]
            up = (t[1] - bc[1]) / bh
            cc = cc * .35 + (bc - UP * bh * 1.2) * .65
            out = nz(out * .5 + nz(t - bc + UP * bh * .4) * .8)
        ph = (e * .317) % 1
        for q in range(per):
            d = nz(go * .6 + out * .7 + r.normal(0, sp.get("mess", .5), 3) + np.array([0, sp.get("up", .2) - droop, 0]))
            # the spray's face: a little up (leaves are spread to the light), a little anywhere
            f = nz(UP * flat + r.normal(0, 1, 3) * (1 - flat) + out * .3)
            sd = np.cross(d, f)
            sd = nz(sd) if np.linalg.norm(sd) > .1 else nz(np.cross(d, r.normal(0, 1, 3)))
            s = S * r.uniform(.66, 1.22)
            b = t - d * s * r.uniform(.25, .55)
            depth = np.linalg.norm((b + d * s * .6 - mid) / half)
            a1 = np.clip(.28 + .74 * depth ** 1.5, 0, 1) * (.78 + .22 * np.clip(.5 + (t[1] - c[1]) / max(H - c[1], .1), 0, 1))
            if boughs:
                a1 = np.clip(a1 * .55 + .45 * np.clip(.52 + .50 * up + .25 * (np.linalg.norm((t - bc) * [1, 0, 1]) / bq - .5), 0, 1), .10, 1)
            m.card(b, d, sd, s * sp.get("aspect", 1.0), s, leaves[r.integers(len(leaves))], centre=cc, round_=sp.get("round", .68), ao=(a1 * .62, a1),
                   flex=(.5, .95), phase=ph, bend=.28 + droop * .6, seg=2 if lod == 0 else 1)
    for i in range(int(sp.get("bare", 0) * len(E))):   # bare twigs showing in a thinning crown
        t = P[E[r.integers(len(E))]]
        d = nz(nz(t - c) + r.normal(0, .3, 3) + UP * .3)
        s = S * 1.05
        m.card(t - d * s * .45, d, nz(np.cross(d, r.normal(0, 1, 3))), s, s, LA["twigs"], centre=c, round_=.6, ao=(.5, .85), flex=(.4, .8), phase=.4, bend=.1, seg=1)
    roots(m, r, sp, lod, y0)
    for i in range(sp.get("lianas", 0) if lod == 0 else sp.get("lianas", 0) // 3):
        t = P[ends[r.integers(len(ends))]]
        L = min(t[1] * r.uniform(.35, .85), 9.0)
        rope = r.random() < .5
        x = np.array([t[0], t[1], t[2]]) * [.8, 1, .8]
        sway = np.array([r.normal(0, .3), 0, r.normal(0, .3)])
        pts = [x, x - UP * L * .5 + sway, x - UP * L + sway * .4]
        a = r.random() * 6.28
        ww = (.55 if rope else 1.5) * (1 if lod == 0 else 1.4)
        ribbon(m, pts, np.array([math.cos(a), 0, math.sin(a)]), ww, LA["liana"], (.5, 1) if rope else (0, .5), (1, 0) if L < 5 else (1, 0), fold=None,
               normal=lambda Q, nn, f: nz(np.array([Q[0], 0, Q[2]]) + [0.01, 3, 0]), ao=(.6, .85), flex=(.1, .8), phase=r.random())
    return m


# ---- broad-leaved trees ---------------------------------------------------------------------------
def lumps(r, n, deep):
    """An uneven outline: how far the crown reaches in the direction (azimuth, height 0..1): round lumps with creases between them."""
    c = np.stack([r.random(n) * 6.283, r.random(n) ** .8, r.uniform(-.6, 1, n)], 1)

    def f(a, u):
        d = np.hypot(np.abs((c[:, 0] - a + math.pi) % 6.283 - math.pi) * .62, (c[:, 1] - u) * 1.5)
        i = int(np.argmin(d))
        return 1 + deep * (.45 * c[i, 2] + .35 - 1.1 * min(d[i], .7))
    return f


def broad(sp, seed, lod):
    """A trunk that goes on up through the crown; branches all the way, steeper towards the top, each to the crown's outline and with
    twigs left and right; the leaves hang on the twigs as sprays. So the crown is one body, uneven, with light between the branches."""
    r = np.random.default_rng(seed)
    m = Mesh()
    H, R, y0, g = sp["h"], sp["r"], sp["clear"], sp["girth"]
    lead = sp.get("lead", .86)
    lean = np.array([r.normal(), 0, r.normal()]) * sp.get("lean", .03)
    wob = np.cumsum(r.normal(0, sp.get("crook", .012), (14, 3)), 0) * [1, 0, 1] * H * .5
    wob -= wob[:1]

    def at(y):
        q = min(max(y / H, 0), .999) * 13
        i = int(q)
        return np.array([0, y, 0]) + lean * H * (y / H) ** 2 + wob[i] * (1 - q + i) + wob[min(i + 1, 13)] * (q - i)
    out = lumps(r, sp.get("lumps", 15), sp.get("uneven", .34))
    belly, dome = sp.get("belly", .42), sp.get("dome", .62)
    off = np.array([r.normal(), 0, r.normal()]) * R * sp.get("off", .10)   # (more crown to one side)

    def reach(a, y):
        """m from the trunk to the crown's outline"""
        u = (y - y0) / (H - y0)
        if u <= 0 or u >= 1.05:
            return .15
        v = (math.sin(math.pi / 2 * min(1, u / belly)) ** .6 * (1 - sp.get("foot", .35)) + sp.get("foot", .35)) if u < belly else max(0, 1 - ((u - belly) / (1.03 - belly)) ** 2) ** dome
        return max(.15, R * v * out(a, u) + off[0] * math.cos(a) + off[2] * math.sin(a))
    n = sp["branches"]
    a0 = r.random() * 6.28
    top = H * lead
    bark = LA[sp["bark"]]
    F = np.linspace(0, 1, 11 if lod == 0 else 5) ** 1.1
    m.tube([at(top * f) for f in F], [max(g * (1 - f * .90) ** sp.get("taper", .8) * (1 + .5 * max(0, 1 - f * 20)), .012) for f in F], (10 if g > .2 else 7) if lod == 0 else 5, bark, sp.get("bark_tile", 1.),
           ao=[(.62 + .38 * min(1, f * top / .8)) * (1 if f * top < y0 else sp.get("bark_in", .62)) for f in F], flex=(0, .22), phase=.3)
    sprays = []   # (where it hangs, its direction, how far out 0..1, up in the crown 0..1, branch, scale)
    droop, S = sp.get("droop", .0), sp["card"]
    for i in range(n):
        r = np.random.default_rng([seed, i])   # (so that both models have the same branches)
        t = (i + r.uniform(.15, .85)) / n
        y = y0 + (top - y0) * t ** sp.get("dense", 1.12)
        a = a0 + i * 2.39996 + r.normal(0, .30)
        el = sp.get("el0", .45) + (sp.get("el1", 1.15) - sp.get("el0", .45)) * t ** 1.3 + r.normal(0, .10)
        o = np.array([math.cos(a), 0, math.sin(a)])
        p = at(y)
        L = .3   # how far it goes: to the outline
        while L < R * 2.2:
            q = np.array([math.cos(a) * L * math.cos(el), y + L * math.sin(el), 0])
            if L * math.cos(el) > reach(a, q[1]) or q[1] > H * .985:
                break
            L += .15
        L = max(.6, L * r.uniform(.84, 1.06))
        k = 6
        pts, d, bow = [p.copy()], None, r.normal(0, .25)
        for j in range(k):
            f = (j + .5) / k
            e2 = el + sp.get("arch", .30) * (.5 - f) * 2 * (1 - .5 * t) - droop * f * f * .8
            d = rot(o, UP, bow * (f - .3)) * math.cos(e2) + UP * math.sin(e2) + r.normal(0, sp.get("gnarl", .06), 3)
            pts.append(pts[-1] + nz(d) * L / k)
        pts = np.array(pts)
        rb = (.010 + .0155 * L) * sp.get("thick", 1.) * (1 - .25 * t)
        ph = (i * .137) % 1
        if lod == 0 or rb > .055:
            q = list(range(k + 1)) if lod == 0 else [0, 2, 4, 6]
            m.tube(pts[q], [max(rb * (1 - .82 * j / k), .009) for j in q], (5 if rb > .06 else 4) if lod == 0 else 3, bark, sp.get("bark_tile", 1.), ao=sp.get("bark_in", .62), flex=(.05 + .1 * t, .5), phase=ph)

        def on(f):
            x = min(max(f, 0), .9999) * k
            j = int(x)
            return pts[j] + (pts[j + 1] - pts[j]) * (x - j), nz(pts[j + 1] - pts[j])
        tw = max(2, int(L / sp.get("step", .50)))
        for j in range(tw):
            f = sp.get("bare_in", .28) + (1 - sp.get("bare_in", .28)) * (j + r.uniform(.2, .9)) / tw
            q, d = on(f)
            sd = nz(np.cross(d, UP)) if abs(d[1]) < .97 else np.cross(o, UP)
            turn = (1 if j % 2 else -1) * r.uniform(.65, 1.25)
            d2 = nz(nz(np.cross(sd, d)) * r.normal(.10, .30) + d * math.cos(turn) + sd * math.sin(turn))
            L2 = (sp.get("twig", .42) * L * (1.05 - f) + .45) * r.uniform(.7, 1.2)
            e = q + d2 * L2 + UP * (.12 * L2 - droop * L2 * .5)
            if lod == 0 and L2 > .5:
                m.tube([q, (q + e) / 2 + UP * .05 * L2, e], [max(rb * .32, .009), .008, .005], 3, bark, 1., ao=sp.get("bark_in", .62), flex=(.3, .65), phase=ph)
            for z in range(max(1, int(L2 / (S * .40)))):
                f2 = (z + r.uniform(.45, 1.1)) / max(1, int(L2 / (S * .40)))
                sprays.append((q + (e - q) * f2 + r.normal(0, .06, 3), d2, i, 1.))
        sprays.append((pts[-1], nz(pts[-1] - pts[-2]), i, 1.05))
    r = np.random.default_rng([seed, 999])
    for j in range(sp.get("crest", 5)):   # the last shoots of the leader
        f = r.uniform(.72, 1)
        a = r.random() * 6.28
        sprays.append((at(top * f) + UP * (H - top) * r.uniform(.2, .75) * f, nz([math.cos(a) * .6, 1, math.sin(a) * .6]), n + j, 1.))
    roots(m, r, sp, lod, y0)
    for i in range(sp.get("stubs", 0) if lod == 0 else 0):   # dead branches below the crown
        y = y0 * r.uniform(.35, 1.0)
        a = r.random() * 6.28
        o = nz([math.cos(a), r.normal(-.05, .2), math.sin(a)])
        L = r.uniform(.3, 1.5)
        p = at(y)
        if L > .8:
            ribbon(m, [p, p + o * L], np.cross(o, [r.normal(0, .3), 1, r.normal(0, .3)]), L * .8, LA["twigs"], (0, 1), normal=lambda Q, nn, f: nz(o * .5 + UP * .5), ao=(.5, .8), flex=(0, .2), phase=.1)
        else:
            m.tube([p, p + o * L], [.022, .008], 3, bark, 1., ao=.7, flex=(0, .1), phase=.1)
    leaves = [LA[x] for x in (sp["leaf"] if isinstance(sp["leaf"], (list, tuple)) else [sp["leaf"]])]
    order = np.arange(len(sprays))
    if lod == 1:
        order = np.linspace(0, len(sprays) - 1, int(len(sprays) * sp.get("mid", .30))).astype(int)
        S = S * sp.get("grow", 1.62)
    flat, round_ = sp.get("flat", .55), sp.get("round", .55)
    core = lambda y: at(min(max(y, y0 + (H - y0) * .15), H * .8))   # noqa: E731
    for z in order:
        p, d, i, k = sprays[z]
        r = np.random.default_rng([seed, 1000 + int(z)])
        for q in range(sp.get("per", 1) if lod == 0 else 1):
            d3 = nz(d + r.normal(0, sp.get("mess", .45), 3) - UP * droop * r.uniform(.5, 1.6) + UP * sp.get("up", 0.))
            f = nz(UP * flat + r.normal(0, 1, 3) * (1 - flat) * .8)
            sd = np.cross(d3, f)
            sd = nz(sd) if np.linalg.norm(sd) > .1 else nz(np.cross(d3, r.normal(0, 1, 3)))
            s = S * k * r.uniform(.72, 1.22)
            b = p - d3 * s * r.uniform(.30, .50)
            c = b + d3 * s * .5
            u = np.clip((c[1] - y0) / (H - y0), 0, 1)
            w = c - at(c[1])
            depth = math.hypot(w[0], w[2]) / max(reach(math.atan2(w[2], w[0]), c[1]), .4)
            depth = max(depth, 1 - (H - c[1]) / (R * .9))
            a1 = np.clip(.16 + .84 * np.clip((depth - .15) / .75, 0, 1) ** 1.4, 0, 1) * (.70 + .30 * u)
            m.card(b, d3, sd, s * sp.get("aspect", 1.), s, leaves[r.integers(len(leaves))], centre=core(c[1] - (H - y0) * .22), round_=round_, ao=(a1 * .72, a1), flex=(.45, .95),
                   phase=(i * .137 + z * .0531) % 1, bend=.22 + droop * .5, seg=2 if lod == 0 and s > S * 1.02 else 1)
    r = np.random.default_rng([seed, 998])
    for i in range(sp.get("lianas", 0) if lod == 0 else sp.get("lianas", 0) // 3):
        t = sprays[r.integers(len(sprays))][0]
        L = min(t[1] * r.uniform(.35, .85), 9.0)
        rope = r.random() < .5
        x = t * [.8, 1, .8]
        sway = np.array([r.normal(0, .3), 0, r.normal(0, .3)])
        a = r.random() * 6.28
        ribbon(m, [x, x - UP * L * .5 + sway, x - UP * L + sway * .4], np.array([math.cos(a), 0, math.sin(a)]), (.55 if rope else 1.5) * (1 if lod == 0 else 1.4), LA["liana"], (.5, 1) if rope else (0, .5), (1, 0), fold=None,
               normal=lambda Q, nn, f: nz(np.array([Q[0], 0, Q[2]]) + [0.01, 3, 0]), ao=(.6, .85), flex=(.1, .8), phase=r.random())
    return m


def shrub(sp, seed, lod):
    """Many stems from one root, of every length, leaning out, more to one side than to the other; leaves along their outer part."""
    r = np.random.default_rng(seed)
    m = Mesh()
    H, R, n, S = sp["h"], sp["r"], sp["stems"], sp["card"]
    bark = LA[sp["bark"]]
    a1, a2 = r.random() * 6.28, r.random() * 6.28
    odd = sp.get("odd", .38)
    side = lambda a: 1 + odd * math.cos(a - a1) + odd * .7 * math.cos(2 * a - a2)   # noqa: E731
    sprays = []
    g = sp.get("girth", .03)
    for i in range(n):
        r = np.random.default_rng([seed, i])
        f = (i + r.uniform(.2, .8)) / n   # (from the middle outwards)
        a = i * 2.39996 + r.normal(0, .4)
        o = np.array([math.cos(a), 0, math.sin(a)])
        k = max(side(a), .3)
        el = sp.get("el0", 1.45) - (sp.get("el0", 1.45) - sp.get("el1", .45)) * f ** .8 + r.normal(0, .10)
        reach = math.hypot(H * math.sin(el), R * k * math.cos(el)) * (r.uniform(.70, 1.12) if i % 4 else r.uniform(.30, .60))
        p = o * R * .16 * f + r.normal(0, .02, 3) * [1, 0, 1]
        p[1] = -.05
        seg = 4
        pts = [p.copy()]
        for j in range(seg):
            e2 = el + .25 * (.5 - (j + .5) / seg) - sp.get("droop", 0.) * ((j + 1) / seg) ** 2
            d = nz(o * math.cos(e2) + UP * math.sin(e2) + r.normal(0, sp.get("gnarl", .10), 3))
            pts.append(pts[-1] + d * reach / seg)
        pts = np.array(pts)
        ph = (i * .137) % 1
        if lod == 0 or g > .06:
            q = list(range(seg + 1)) if lod == 0 else [0, 2, 4]
            m.tube(pts[q], [max(g * (1 - .8 * j / seg), .006) for j in q], 5 if g > .05 and lod == 0 else 3, bark, sp.get("bark_tile", 1.), ao=[.35 + .4 * j / seg for j in q], flex=(.0, .6), phase=ph)

        def on(x):
            x = min(max(x, 0), .9999) * seg
            j = int(x)
            return pts[j] + (pts[j + 1] - pts[j]) * (x - j), nz(pts[j + 1] - pts[j])
        f0 = sp.get("bare_in", .06)
        tw = max(2, int(reach * (1 - f0) / sp.get("step", .30) * 1.5))
        for j in range(tw):
            x = f0 + (1 - f0) * (j + r.uniform(.2, 1)) / tw
            q, d = on(x)
            v = nz(np.cross(d, r.normal(0, 1, 3)))
            d2 = nz(d * r.uniform(.5, 1.1) + v * r.uniform(.4, 1.0) + UP * sp.get("up", .15) - UP * sp.get("droop", 0.) * .5)
            L2 = sp.get("twig", .38) * reach * (1.1 - x * .7) * r.uniform(.5, 1.2)
            e = q + d2 * L2
            if lod == 0 and L2 > .22 and sp.get("twigs", 1):
                m.tube([q, e], [max(g * .28, .006), .004], 3, bark, 1., ao=.55, flex=(.3, .8), phase=ph)
            sprays.append((e, d2, i, 1.))
            if L2 > S * .8:
                sprays.append(((q + e) / 2, d2, i, .9))
        sprays.append((pts[-1], nz(pts[-1] - pts[-2]), i, 1.05))
    leaves = [LA[x] for x in (sp["leaf"] if isinstance(sp["leaf"], (list, tuple)) else [sp["leaf"]])]
    order = np.arange(len(sprays))
    if lod == 1:
        order = np.linspace(0, len(sprays) - 1, max(6, int(len(sprays) * sp.get("mid", .36)))).astype(int)
        S = S * sp.get("grow", 1.6)
    flat = sp.get("flat", .3)
    for z in order:
        p, d, i, k = sprays[z]
        r = np.random.default_rng([seed, 1000 + int(z)])
        d3 = nz(d + r.normal(0, sp.get("mess", .35), 3))
        f = nz(UP * flat + r.normal(0, 1, 3) * (1 - flat) * .8)
        sd = np.cross(d3, f)
        sd = nz(sd) if np.linalg.norm(sd) > .1 else nz(np.cross(d3, r.normal(0, 1, 3)))
        s = S * k * r.uniform(.65, 1.25)
        b = p - d3 * s * r.uniform(.40, .60)
        b[1] = max(b[1], .0)
        c = b + d3 * s * .5
        a = math.atan2(c[2], c[0])
        depth = max(math.hypot(c[0], c[2]) / (R * max(side(a), .3)), c[1] / H)
        a1b = np.clip((.18 + .82 * np.clip((depth - .15) / .8, 0, 1) ** 1.3) * (.55 + .45 * min(1, c[1] / (H * .6))), 0, 1)
        m.card(b, d3, sd, s * sp.get("aspect", 1.), s, leaves[r.integers(len(leaves))], centre=np.array([0, -H * .15, 0]), round_=sp.get("round", .5), ao=(a1b * .6, a1b), flex=(.4, .95),
               phase=(i * .137 + z * .0531) % 1, bend=.25, seg=2 if lod == 0 and s > S * 1.1 else 1)
    return m


# ---- fronds from one point ------------------------------------------------------------------------
def palm(sp, seed, lod):
    r = np.random.default_rng(seed)
    m = Mesh()
    H = sp["trunk"]
    lean = np.array([r.normal(), 0, r.normal()]) * sp.get("lean", .03)
    g = sp["girth"]
    at = lambda f: np.array([0, H * f, 0]) + lean * H * f * f   # noqa: E731
    fat = sp.get("fat", 0)
    if H > .2:
        F = np.linspace(0, 1, 10 if lod == 0 else 4)
        m.tube([at(f) for f in F], [g * (1 + .55 * max(0, 1 - f * 9) + fat * np.exp(-((f - .97) / .09) ** 2) + .03 * math.sin(i * 2.1)) for i, f in enumerate(F)], 10 if lod == 0 else 6,
               LA[sp["bark"]], sp.get("bark_tile", .9), ao=[.6 + .4 * min(1, f * 4) - .35 * max(0, f - .9) * 10 * .6 for f in F], flex=(0, .12), phase=0)
    n = sp["fronds"] if lod == 0 else max(3, int(sp["fronds"] * sp.get("mid", .5)))
    leaf = LA[sp["leaf"]]
    top = at(1)
    wide = 1.0 if lod == 0 else sp.get("grow", 1.25)
    for i in range(n):
        f = (i + .5) / n
        a = i * 2.399963 + r.normal(0, .12)
        el = sp.get("el0", 1.35) - (sp.get("el0", 1.35) + sp.get("el1", .55)) * f ** sp.get("elp", .85) + r.normal(0, .07)
        o = np.array([math.cos(a), 0, math.sin(a)])
        d = o * math.cos(el) + UP * math.sin(el)
        ph = (i * .618) % 1
        L = sp["long"] * r.uniform(.78, 1.1) * (1 if f > .12 else .82)
        shade = .45 + .55 * np.clip(1.15 - f * .9, 0, 1)
        dead = sp.get("dead", 0) > 0 and f > 1 - sp["dead"]
        half = sp.get("half", None)
        u0 = (.5 if half == 1 else 0) if half is not None else (0 if r.random() < (.78 if f < .75 else .35) else .5)
        base = top + UP * .25 * (1 - f) * g * 2 + o * g * .55
        if sp.get("spread"):   # (several plants close together)
            q = sp["spread"] * math.sqrt(r.random())
            b = r.random() * 6.28
            base = base + np.array([math.cos(b) * q, 0, math.sin(b) * q])
        seg = sp.get("seg", 6) if lod == 0 else 3
        w = L * sp.get("wide", .235) * wide
        stem = L * sp.get("stem", 0)
        dd, p = d.copy(), base.copy()
        if stem > 0:
            e = base + d * stem
            m.tube([base, (base + e) / 2 + UP * stem * .04, e], [sp.get("thick", .02), sp.get("thick", .02) * .8, sp.get("thick", .02) * .5], 4 if lod == 0 else 3, LA[sp.get("stalk", "blade")], 1.0, ao=.7 * shade, flex=(.0, .4), phase=ph, around=1)
            p = e
            dd = nz(d + o * .25)
        pts, dirs = [p.copy()], [dd.copy()]
        for z in range(seg):
            dd = nz(dd + np.array([0, -sp.get("droop", .23) * 7 / seg * (.55 + .9 * z / seg), 0]) * max(math.cos(math.asin(np.clip(dd[1], -1, 1))), .15))
            p = p + dd * L / seg
            pts.append(p.copy())
            dirs.append(dd.copy())
        twist = r.normal(0, .3)
        v0 = sp.get("v0", .985)
        for h in (-1, 1):
            P, N, U, C = [], [], [], []
            for z in range(seg + 1):
                v = z / seg
                sd = nz(np.cross(UP, dirs[z] * [1, .2, 1] + o * .2))
                nn = nz(np.cross(dirs[z], sd))
                sd, nn = rot(sd, dirs[z], twist * v), rot(nn, dirs[z], twist * v)
                q = nz(sd * h + nn * (sp.get("vee", .62) - sp.get("open", .75) * v))
                for uu in (0, 1):
                    x = pts[z] + q * w * uu
                    P.append(x)
                    U.append((u0 + .25 + h * .247 * uu, 1 - v * v0))
                    N.append(nz(nn * .75 + nz(x - top + [0, .9, 0]) * .7))
                    C.append((shade * (.45 + .55 * v ** .6) * (1 if uu else .85) * (.6 if dead else 1), ph, .12 + .88 * v ** 1.3, 1))
            I = []
            for z in range(seg):
                b = 2 * z
                I += [b, b + 1, b + 2, b + 1, b + 3, b + 2] if h > 0 else [b, b + 2, b + 1, b + 1, b + 2, b + 3]
            m.add(P, N, U, leaf, C, I)
    return m


def bamboo(sp, seed, lod):
    r = np.random.default_rng(seed)
    m = Mesh()
    n = sp["culms"] if lod == 0 else int(sp["culms"] * .55)
    for i in range(n):
        a = i * 2.4 + r.normal(0, .3)
        q = sp["r"] * .42 * math.sqrt((i + .5) / n)
        o = np.array([math.cos(a), 0, math.sin(a)])
        H = sp["h"] * r.uniform(.68, 1.0)
        arch = r.uniform(.10, .30)
        at = lambda f: o * q + UP * H * (f - .10 * arch * 3 * f ** 3) + o * H * arch * f ** 2.6   # noqa: E731
        F = np.linspace(0, 1, 6 if lod == 0 else 4)
        g = sp["girth"] * r.uniform(.7, 1.1) * (1 if lod == 0 else 1.3)
        m.tube([at(f) for f in F], [g * (1 - .8 * f) for f in F], 5 if lod == 0 else 3, LA["bamboo"], 1.0, ao=[.45 + .4 * f for f in F], flex=(0, .8), phase=(i * .37) % 1, around=1)
        # (UV.x beyond 2: the shader paints a culm: green, with rings)
        k = len(F) * ((5 if lod == 0 else 3) + 1)
        m.U[-k:] = [(3.0, -y / g / 14 * sp["girth"]) for y in (p[1] for p in m.P[-k:])]
        for z in range(len(m.C) - k, len(m.C)):
            m.C[z] = m.C[z][:3] + (0,)
        c = np.array([0, H * .6, 0])
        for j in range(sp["sprays"] if lod == 0 else max(2, sp["sprays"] // 4)):
            f = r.uniform(.30, 1.0)
            b2 = r.random() * 6.28
            d = nz(np.array([math.cos(b2), .15, math.sin(b2)]) + o * .5)
            s = sp["card"] * r.uniform(.75, 1.25) * (1 if lod == 0 else 1.8)
            p = at(f)
            sh = np.clip(.45 + .5 * f, 0, 1)
            m.card(p, d, np.cross(d, UP + r.normal(0, .4, 3)), s, s, LA["bamboo"], centre=c, round_=.55, ao=(sh * .7, sh), flex=(.4 + .3 * f, .95), phase=(i * .37 + j * .05) % 1, bend=.55, seg=2 if lod == 0 else 1)
    return m


# ---- the desert -----------------------------------------------------------------------------------
def joshua(sp, seed, lod):
    """Thick arms that fork again and again, each with a head of stiff blades; dead leaves hang under them."""
    r = np.random.default_rng(seed)
    m = Mesh()
    heads = []

    def arm(p, d, L, g, k):
        q = [p]
        for _ in range(3):
            d = nz(d + r.normal(0, .16, 3) + UP * .12)
            q.append(q[-1] + d * L / 3)
        m.tube(q, [g, g * .95, g * .88, g * .8], 7 if lod == 0 else 4, LA[sp["bark"]], .8, ao=.75, flex=(0, .1), phase=r.random())
        if k == 0:
            heads.append((q[-1], d))
            return
        for j in range(r.choice([2, 2, 3])):
            a = r.random() * 6.28
            arm(q[-1], nz(d * .7 + np.array([math.cos(a), .35, math.sin(a)]) * .75), L * r.uniform(.6, .9), g * .78, k - 1)
        if r.random() < .5:
            heads.append((q[2], nz(d + r.normal(0, .6, 3))))
    arm(np.zeros(3), nz(UP + r.normal(0, .08, 3)), sp["trunk"], sp["girth"], sp["forks"])
    n = sp["blades"] if lod == 0 else sp["blades"] // 3
    for p, d in heads:
        for i in range(n):
            f = (i + .5) / n
            a = i * 2.4
            s1 = nz(np.cross(d, [.3, 1, .2]))
            s2 = np.cross(d, s1)
            o = s1 * math.cos(a) + s2 * math.sin(a)
            el = 1.45 - 2.5 * f
            u = nz(d * math.sin(el) + o * math.cos(el))
            L = sp["long"] * r.uniform(.8, 1.15)
            sd = nz(np.cross(u, d + o * .1))
            w = L * sp.get("wide", .11) * (1 if lod == 0 else 1.9)
            b = p + o * sp["girth"] * .3 - d * f * .25
            sh = .95 - .55 * f
            e = b + u * L
            nn = nz(o * .5 + d * .6)
            m.add([b - sd * w * .5, b + sd * w * .5, b + u * L * .5 + sd * w * .42, b + u * L * .5 - sd * w * .42, e], [nn] * 5, [(.02, 1), (.48, 1), (.48, .5), (.02, .5), (.25, .02)], LA["blade"],
                  [(sh * .5, .2, 0, 0), (sh * .5, .2, 0, 0), (sh, .2, .1, 0), (sh, .2, .1, 0), (sh, .2, .15, 0)], [0, 1, 2, 0, 2, 3, 3, 2, 4])
    return m


def cactus(sp, seed, lod):
    r = np.random.default_rng(seed)
    m = Mesh()
    H, g = sp["h"], sp["girth"]
    s = 12 if lod == 0 else 7

    def rib(pts, R):
        c0 = len(m.U)
        m.tube(pts, R, s, LA["blade"], 1.0, ao=[.7 + .3 * min(1, q[1]) for q in pts], flex=(0, 0), phase=0, around=1)
        for z in range(c0, len(m.U)):
            u, v = m.U[z]
            m.U[z] = (.5 + (abs((u * 2 * 2) % 2 - 1)) * .5, v * .35)
    F = np.linspace(0, 1, 8 if lod == 0 else 5)
    cap = lambda f: math.sqrt(max(0, 1 - max(0, (f - .93) / .07) ** 2))   # noqa: E731
    rib([UP * H * f for f in F], [max(g * (.82 + .22 * math.sin(f * 2.6)) * cap(f), .01) for f in F])
    for i in range(sp["arms"]):
        a = r.random() * 6.28 if i == 0 else a + 2.2 + r.normal(0, .4)   # noqa: F821
        o = np.array([math.cos(a), 0, math.sin(a)])
        y = H * r.uniform(.32, .55)
        h2 = H * r.uniform(.22, .42)
        x = g * 2.7
        pts = [UP * y, UP * (y + .05) + o * x * .6, UP * (y + .3) + o * x, UP * (y + .3 + h2 * .5) + o * x * 1.04, UP * (y + .3 + h2 * .93) + o * x, UP * (y + .34 + h2) + o * x]
        k = g * .62
        rib(pts, [k * .8, k * .9, k, k, k * .8, .01])
    return m


def ball(sp, seed, lod):
    """Tumbleweed: a loose ball of twigs."""
    r = np.random.default_rng(seed)
    m = Mesh()
    R = sp["r"]
    for i in range(sp["cards"] if lod == 0 else sp["cards"] // 3):
        d = nz(r.normal(0, 1, 3))
        s = R * 1.15 * r.uniform(.8, 1.1)
        b = UP * R * .92 - d * R * .15
        m.card(b, d, nz(np.cross(d, r.normal(0, 1, 3))), s, s, LA[["twigs", "scrub"][i % 3 == 0]], centre=UP * R * .8, round_=.7, ao=(.45, .95), flex=(.2, .4), phase=r.random(), bend=.6, seg=2 if lod == 0 else 1)
    return m


def patch(sp, seed, lod):
    """Standing cards, `cards` of them on a ragged piece of ground about `size` m wide: heather, rushes, grass. uv: the picture's part;
    heaps: round how many middles they stand (1: a tuft)."""
    r = np.random.default_rng(seed)
    m = Mesh()
    S = sp["size"] / 2
    k = sp.get("heaps", 4)
    a0 = r.random() * 6.28
    mid = [np.zeros(2)] + [np.array([math.cos(a0) * q, math.sin(a0) * q]) + r.normal(0, .25, 2) * S for q in np.linspace(-.7, .7, k - 1) * S] if k > 1 else [np.zeros(2)]
    big = r.uniform(.6, 1.15, k) if k > 1 else [1.]
    n = sp["cards"] if lod == 0 else max(3, int(sp["cards"] * .4))
    g = 1 if lod == 0 else 1.45
    for i in range(n):
        j = i % k
        c = mid[j] + r.normal(0, sp.get("loose", .30), 2) * S * big[j]
        b2 = r.random() * 6.28
        x = np.array([math.cos(b2), 0, math.sin(b2)])
        t = np.array([r.normal(0, .22), 1, r.normal(0, .22)])
        h = sp["h"] * r.uniform(.55, 1.2) * big[j]
        w = sp["w"] * g * r.uniform(.75, 1.2)
        u = sp["uv"]
        u = (u[2], u[1], u[0], u[3]) if r.random() < .5 else u
        m.card([c[0], -.05, c[1]], t, x, w, h, LA[sp["leaf"]], uv=u, centre=np.array([0, -2.5, 0]), round_=.9, ao=(.50, 1), flex=(0, 1), phase=r.random(), bend=.22, seg=1)
    return m


def sticks(sp, seed, lod):
    """A dead branch on the ground, or a dead tree standing (h > 3)."""
    r = np.random.default_rng(seed)
    m = Mesh()
    H = sp["h"]
    up = sp.get("standing", False)
    d = UP if up else nz(np.array([1, .06, 0]))
    g = sp["girth"]
    p = np.zeros(3) if up else np.array([-H / 2, g * .8, 0])
    q = [p]
    k = 9 if lod == 0 else 4
    for i in range(k):
        d = nz(d + r.normal(0, .05 if up else .10, 3) * ([1, 0, 1] if up else [1, .4, 1]))
        q.append(q[-1] + d * H / k)
    q = np.array(q)
    if not up:
        q[:, 1] = np.maximum(q[:, 1] * .5, g * .5)
    R = [g * (1 - (.72 if up else .8) * i / k) * (1 + (.5 if up and i == 0 else 0)) for i in range(k + 1)]
    m.tube(q, R, 8 if lod == 0 else 5, LA[sp["bark"]], sp.get("bark_tile", .8), ao=.85, flex=(0, 0), phase=.2)
    for i in range(sp["arms"] if lod == 0 else sp["arms"] // 3):
        f = r.uniform(.25 if up else .2, .98)
        x = f * k
        j = min(int(x), k - 1)
        b = q[j] * (1 - x + j) + q[j + 1] * (x - j)
        a = r.random() * 6.28
        o = nz(np.array([math.cos(a), .25 + .4 * r.random(), math.sin(a)]) if up else np.array([.6, abs(math.sin(a)) * .9 + .1, math.cos(a)]))
        L = sp["arm"] * r.uniform(.4, 1.1) * (1 - .5 * f)
        g2 = max(R[j] * .32, .012)
        e = b + o * L
        mid = (b + e) / 2 + r.normal(0, .06, 3) * L
        m.tube([b, mid, e], [g2, g2 * .7, g2 * .3], 4 if lod == 0 else 3, LA[sp["bark"]], .6, ao=.8, flex=(0, .1), phase=.5)
        if sp.get("twiggy", 0) > r.random():
            s = L * 1.1
            m.card(mid, nz(o + r.normal(0, .3, 3)), nz(np.cross(o, r.normal(0, 1, 3))), s, s, LA["twigs"], centre=np.zeros(3), round_=.4, ao=(.7, .9), flex=(0, .3), phase=r.random(), bend=.1, seg=1)
    return m


def scan(sp, seed, lod):
    """A scanned log or stump, thinned (Blender's decimate), with its own picture."""
    import bpy
    from shoot import gltf
    p = list(gltf("/tmp/plants/ph/" + sp["model"]).values())[0][0]
    P, N, UV, I = p.P.copy(), p.N, p.UV, p.I
    if "cut" in sp:   # only the wood, without the ground it was scanned with
        c = P[I].mean(1)
        x, z, rr = sp["cut"]
        I = I[np.hypot(c[:, 0] - x, c[:, 2] - z) < rr]
    me = bpy.data.meshes.new("s")
    me.from_pydata(P.tolist(), [], I.tolist())
    uv = me.uv_layers.new()
    uv.data.foreach_set("uv", UV[I.ravel()].ravel())
    ob = bpy.data.objects.new("s", me)
    bpy.context.scene.collection.objects.link(ob)
    w = ob.modifiers.new("w", "WELD")
    w.merge_threshold = 1e-4
    md = ob.modifiers.new("d", "DECIMATE")
    md.ratio = min(1, sp["tris"][lod] / len(I))
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    e = ev.to_mesh()
    e.calc_loop_triangles()
    L = len(e.loops)
    vi = np.zeros(L, int)
    e.loops.foreach_get("vertex_index", vi)
    co = np.zeros(len(e.vertices) * 3)
    e.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3)
    u = np.zeros(L * 2)
    e.uv_layers[0].data.foreach_get("uv", u)
    u = u.reshape(-1, 2)
    li = np.zeros(len(e.loop_triangles) * 3, int)
    e.loop_triangles.foreach_get("loops", li)
    from scipy.spatial import cKDTree
    key, k = np.unique(np.c_[vi, np.round(u * 4096).astype(int)], axis=0, return_inverse=True)
    k = k.ravel()
    first = np.zeros(len(key), int)
    first[k] = np.arange(L)
    X, U = co[vi[first]], u[first]
    Q = N[cKDTree(P).query(X, 6)[1]].mean(1)
    bpy.data.objects.remove(ob)
    s = sp.get("scale", 1.0)
    q = sp.get("turn", 0)
    X, Q = [np.stack([a[:, 0] * math.cos(q) - a[:, 2] * math.sin(q), a[:, 1], a[:, 0] * math.sin(q) + a[:, 2] * math.cos(q)], 1) for a in (X, Q)]
    X = (X - [(X[:, 0].max() + X[:, 0].min()) / 2, sp.get("sink", 0) + X[:, 1].min(), (X[:, 2].max() + X[:, 2].min()) / 2]) * s
    m = Mesh()
    hh = X[:, 1].max()
    m.add(X, Q, U, LA[sp["tex"]], [(np.clip(.55 + .6 * y / max(hh, .1), 0, 1), .1, 0, 0) for y in X[:, 1]], k[li].tolist())
    return m


# How each species grows. n: variants; vary: what the second (third) one changes. Lengths in metres.
SP, CR, PA = dict(kind="conifer"), dict(kind="crown"), dict(kind="palm")
HALF_UP, HALF_LOW = (.0, .008, 1., .497), (.0, .508, 1., .997)
BR, SH = dict(kind="broad", mid=.25, grow=1.7), dict(kind="shrub")
SPECIES = {
    # -- conifers
    "spruce": dict(SP, cone=0.56, elp=2.0, h=21, r=3.3, clear=.9, girth=.27, n=150, leaf="spruce", bark="bark_spruce", el0=-.20, el1=0.5, bend=.42, lift=.45, fold=.50, hang=.75, wide=.80, dead=5,
                   vary=[dict(h=16, r=2.8, clear=.5, n=130, girth=.21), dict(h=24, r=3.1, clear=1.8, n=165, cone=.72, rough=.42, girth=.30)]),
    "spruce_tall": dict(SP, cone=0.52, elp=2.0, h=25, r=2.5, clear=10.5, girth=.24, n=112, leaf="spruce", bark="bark_spruce", el0=-.25, el1=0.5, bend=.35, lift=.35, fold=.5, hang=.7, wide=.84, dead=26, rough=.42, foot=.5,
                        vary=[dict(h=22, r=2.2, clear=8.0, n=104)]),
    "spruce_young": dict(SP, cone=0.8, h=4.6, r=1.4, clear=.12, girth=.06, n=62, leaf="spruce", bark="bark_spruce", el0=.05, el1=0.6, bend=.25, lift=.35, fold=.35, hang=.5, wide=.86, tip=.6, bark_tile=.6, gaps=1,
                         vary=[dict(h=2.7, r=.9, n=44, tip=.45)]),
    "spruce_snow": dict(SP, cone=0.55, h=18, r=3.0, clear=.5, girth=.25, n=128, leaf="spruce_snow", bark="bark_spruce", el0=-.52, el1=0.35, bend=.30, lift=.10, fold=.85, hang=.55, wide=0.95, elp=2.8, rough=.35,
                        vary=[dict(h=12.5, r=2.0, n=104, girth=.18), dict(h=22, r=2.5, clear=1.6, n=140, cone=.7, girth=.28)]),
    "spruce_snow_young": dict(SP, cone=0.8, h=3.8, r=1.25, clear=.05, girth=.05, n=50, leaf="spruce_snow", bark="bark_spruce", el0=-.45, el1=0.5, bend=.2, lift=.1, fold=.8, hang=.4, wide=.92, tip=.45, bark_tile=.6, gaps=1),
    "larch": dict(SP, h=20, r=3.6, clear=2.2, girth=.26, n=165, leaf="larch", bark="bark_spruce", el0=-.12, el1=0.45, bend=.30, lift=.40, fold=.30, hang=1.15, wide=.86, rough=.42, dead=8, gaps=6, cone=0.6,
                  vary=[dict(h=15, r=2.8, clear=1.2, n=140, girth=.20)]),
    "stone_pine": dict(SP, h=13, r=2.4, clear=1.3, girth=.25, n=150, leaf="pine", bark="bark_spruce", el0=.10, el1=0.95, bend=.15, lift=.85, fold=-.20, hang=.7, wide=.95, cone=.42, foot=.62, rough=.35, gaps=6, tip=1.2, elp=1.4,
                       vary=[dict(h=9.5, r=1.9, n=120, girth=.2)]),
    "scots_pine": dict(BR, h=22, clear=13.5, r=2.9, girth=.165, branches=22, card=1.05, leaf="pine", bark="bark_scots", bark_tile=1.1, el0=-.05, el1=.95, arch=-.10, gnarl=.16, thick=1.15, flat=.45, up=.55, belly=.45, foot=.45, dome=.55, uneven=.55, lumps=9,
                       lead=.95, step=.52, twig=.40, bare_in=.45, lean=.025, crook=.004, round=.5, taper=.62, bark_in=.95, mid=.26, stubs=9, dense=1.0,
                       vary=[dict(h=19, clear=9.5, r=3.3, girth=.17, branches=25, lean=.04, crook=.006), dict(h=26, clear=17.5, r=2.7, girth=.185, branches=19)]),
    "scots_pine_low": dict(BR, h=8.5, clear=1.3, r=2.9, girth=.13, branches=22, card=.95, leaf="pine", bark="bark_scots", bark_tile=1.0, el0=.05, el1=1.0, arch=-.15, gnarl=.16, flat=.4, up=.6, belly=.36, foot=.65, dome=.6, uneven=.5, lumps=9, lead=.93, step=.5, twig=.42,
                           bare_in=.4, lean=.08, crook=.012, round=.5, bark_in=.9, mid=.28),
    "mugo": dict(SH, h=1.7, r=1.9, stems=19, girth=.05, card=.62, leaf="pine", bark="bark_dry", el0=1.35, el1=.30, up=.8, step=.26, gnarl=.16, round=.5, odd=.35, vary=[dict(h=1.15, r=2.2, stems=17, el1=.15)]),
    # -- broad-leaved, autumn; the shader turns their colours (green .. gold .. red)
    "beech": dict(BR, h=23, clear=8.5, r=4.3, girth=.24, branches=30, card=1.30, leaf="beech", bark="bark_beech", bark_tile=2.0, el0=.35, el1=1.15, arch=.25, flat=.62, belly=.45,
                  vary=[dict(h=18, clear=.9, r=5.4, girth=.30, branches=38, el0=.02, belly=.30, foot=.85, dense=1.3), dict(h=25.5, clear=12.5, r=3.7, girth=.23, branches=24)]),
    "beech_young": dict(BR, h=4.6, clear=.35, r=1.5, girth=.035, branches=17, card=.75, leaf="beech", bark="bark_beech", el0=.35, el1=1.1, belly=.32, foot=.6, uneven=.55, step=.34, thick=.6, bare_in=.15, crest=3, mid=.34, grow=1.5,
                        vary=[dict(h=2.9, r=1.25, branches=13, clear=.15)]),
    "maple": dict(BR, h=19, clear=5.5, r=4.4, girth=.22, branches=28, card=1.30, leaf="maple", bark="bark_oak", bark_tile=1.4, el0=.5, el1=1.2, arch=.15, flat=.5, belly=.42,
                  vary=[dict(h=14.5, clear=.9, r=4.9, girth=.25, branches=34, el0=.10, belly=.30, foot=.85, dense=1.3)]),
    "oak": dict(BR, h=17, clear=2.8, r=6.4, girth=.40, branches=30, card=1.30, leaf="oak", bark="bark_oak", bark_tile=1.5, el0=.10, el1=1.05, arch=.35, gnarl=.20, thick=1.35, flat=.45, belly=.45, foot=.6, lead=.76, crook=.02, uneven=.42,
                vary=[dict(h=20, clear=7.5, r=4.6, girth=.29, branches=23, el0=.35)]),
    "birch": dict(BR, h=17, clear=4.5, r=2.7, girth=.125, branches=32, card=1.10, leaf="birch", bark="bark_birch", el0=.75, el1=1.25, arch=.30, droop=.42, flat=.25, belly=.34, foot=.5, dome=.9, step=.52, twig=.40, thick=.8, bark_in=.95, lean=.05, crook=.014, lead=.92, uneven=.40,
                  vary=[dict(h=13, clear=2.6, r=2.4, girth=.10, branches=22, lean=.10)]),
    "birch_young": dict(BR, h=4.4, clear=.5, r=1.05, girth=.028, branches=16, card=.66, leaf="birch", bark="bark_birch", el0=.80, el1=1.25, droop=.25, belly=.32, foot=.5, dome=.9, uneven=.55, step=.32, thick=.5, bark_in=.9, bare_in=.15, crest=3, lean=.08, mid=.34, grow=1.5,
                        vary=[dict(h=2.8, r=.85, branches=12, clear=.2)]),
    "beech_bare": dict(BR, h=21, clear=7.0, r=4.4, girth=.24, branches=28, card=1.45, leaf="twigs", bark="bark_beech", bark_tile=2.0, el0=.45, el1=1.2, arch=.2, flat=.3, round=.35, belly=.42, bark_in=.9, mid=.45, grow=1.4, step=.62,
                       vary=[dict(h=16, clear=1.8, r=4.8, el0=.2, belly=.34, foot=.7)]),
    "birch_bare": dict(BR, h=12.5, clear=2.8, r=2.4, girth=.10, branches=28, card=1.05, leaf="twigs", bark="bark_birch", el0=.80, el1=1.25, arch=.25, droop=.28, flat=.15, round=.35, belly=.34, foot=.5, dome=.9, thick=.75, bark_in=.95, lean=.06, crook=.014, lead=.93, uneven=.45, step=.50, mid=.45, grow=1.4,
                       vary=[dict(h=7.5, clear=.8, r=2.1, girth=.07, branches=22, lean=.12, crook=.03)]),
    # -- bushes
    "hazel": dict(SH, h=3.6, r=2.0, stems=15, girth=.035, card=.72, leaf="leafy", bark="bark_beech", el0=1.5, el1=.75, step=.36, flat=.5, odd=.32, droop=.25, vary=[dict(h=1.9, r=1.5, stems=12, card=.58, el1=.5)]),
    "maple_bush": dict(SH, h=2.6, r=1.4, stems=9, girth=.025, card=.72, leaf="maple", bark="bark_oak", el0=1.5, el1=.75, step=.36, flat=.55, odd=.45, vary=[dict(h=1.5, r=1.1, stems=7, card=.55)]),
    "gorse": dict(SH, h=1.5, r=1.35, stems=24, girth=.022, card=.44, leaf="gorse", bark="bark_dry", el0=1.45, el1=.40, step=.20, up=.5, odd=.42, twigs=0, vary=[dict(h=.95, r=1.6, stems=22, el1=.2)]),
    "juniper": dict(SH, h=4.2, r=2.0, stems=22, girth=.075, card=.80, leaf="juniper", bark="bark_dry", el0=1.40, el1=.25, step=.24, up=.35, gnarl=.20, odd=.35, bare_in=.12, round=.55, bark_tile=.7, twig=.45,
                    vary=[dict(h=5.6, r=1.9, stems=22, el1=.5), dict(h=.95, r=1.7, stems=22, girth=.03, card=.55, el0=1.3, el1=.08, step=.24)]),
    "sage": dict(SH, h=1.05, r=.85, stems=20, girth=.020, card=.36, leaf="scrub", bark="bark_dry", el0=1.45, el1=.55, step=.16, up=.5, odd=.35, twigs=0, vary=[dict(h=.60, r=.65, stems=15, card=.29, el1=.4)]),
    "drybush": dict(SH, h=1.25, r=1.1, stems=17, girth=.014, card=.52, leaf=["twigs", "twigs", "scrub"], bark="bark_dry", el0=1.45, el1=.45, step=.22, up=.3, odd=.45, round=.3, twigs=0, vary=[dict(h=.70, r=.85, stems=13, card=.40)]),
    "tamarisk": dict(SH, h=3.6, r=2.1, stems=17, girth=.045, card=.80, leaf="scrub", bark="bark_dry", el0=1.45, el1=.75, step=.34, droop=.45, odd=.35, flat=.15, round=.5),
    "tumbleweed": dict(kind="ball", r=.42, cards=26),
    # -- desert trees
    "acacia": dict(BR, h=6.6, clear=2.3, r=4.2, girth=.14, branches=19, card=1.0, leaf="feather", bark="bark_dry", el0=.55, el1=.75, arch=.30, gnarl=.12, thick=1.1, flat=.75, round=.5, belly=.62, foot=.25, dome=.35, lead=.55, uneven=.35, dense=.8, step=.42, twig=.45,
                   bare_in=.5, lean=.10, crook=.03, mid=.30, grow=1.6, vary=[dict(h=5.0, clear=1.6, r=3.3, girth=.12, branches=17)]),
    "joshua": dict(kind="joshua", h=5, trunk=1.7, girth=.21, forks=2, blades=46, long=.42, wide=.13, bark="bark_dry", vary=[dict(trunk=1.2, forks=3, girth=.19, blades=30), dict(trunk=1.5, forks=0, blades=80, long=.55)]),
    "saguaro": dict(kind="cactus", h=6.2, girth=.25, arms=3, vary=[dict(h=4.2, arms=1, girth=.21), dict(h=7.0, arms=4)]),
    # -- fronds
    "date_palm": dict(PA, trunk=8.6, girth=.23, fronds=54, long=3.7, leaf="frond_date", bark="bark_palm", fat=.42, el0=1.40, el1=.72, elp=.8, droop=.23, wide=.24, lean=.05,
                      vary=[dict(trunk=5.4, lean=.12, fronds=48), dict(trunk=1.0, girth=.26, fronds=36, long=3.1, el1=.1)]),
    "tree_fern": dict(PA, trunk=3.4, girth=.13, fronds=24, long=2.7, leaf="frond_fern", half=0, bark="bark_palm", fat=.25, el0=1.10, el1=.35, droop=.26, wide=.22, open=.5, lean=.08, seg=6, vary=[dict(trunk=1.6, fronds=20, long=2.3)]),
    "fern": dict(PA, trunk=0, girth=.05, fronds=15, long=.95, leaf="frond_fern", half=0, bark="bark_palm", el0=1.20, el1=-.25, droop=.25, wide=.21, open=.5, seg=4, mid=.6, vary=[dict(fronds=11, long=.7)]),
    "bracken": dict(PA, trunk=0, girth=.3, fronds=16, long=.95, leaf="frond_fern", half=1, bark="bark_palm", el0=1.15, el1=-.35, droop=.28, wide=.24, open=.4, seg=4, mid=.6, spread=.55, stem=.4, thick=.008),
    "banana": dict(PA, trunk=2.4, girth=.12, fronds=11, long=2.6, leaf="banana", half=0, bark="blade", el0=1.35, el1=.15, droop=.22, wide=.17, vee=.35, open=.55, lean=.06, stem=.14, thick=.05, seg=6, mid=.8,
                   vary=[dict(trunk=1.3, fronds=9, long=2.1)]),
    "taro": dict(PA, trunk=0, girth=.12, fronds=11, long=.95, leaf="banana", half=1, bark="blade", el0=1.25, el1=-.35, droop=.42, wide=.42, vee=.15, open=.35, stem=1.0, thick=.022, seg=4, mid=.7, spread=.35,
                 vary=[dict(fronds=9, long=.65, spread=.45)]),
    # -- jungle
    "jungle_giant": dict(BR, h=33, clear=19, r=9.0, girth=.58, branches=24, card=2.1, leaf="dark", bark="bark_jungle", bark_tile=2.4, el0=.40, el1=1.05, arch=.35, gnarl=.10, thick=1.4, flat=.55, belly=.55, foot=.5, dome=.5, lead=.80, uneven=.50, step=.80, twig=.45, lean=.03, crook=.008,
                         buttress=6, fin_h=3.6, fin_r=2.0, lianas=22, wrap=7, crest=8, mid=.30, vary=[dict(h=27, clear=14.5, r=7.6, buttress=5, girth=.46, branches=22)]),
    "jungle_tree": dict(BR, h=15.5, clear=4.6, r=4.6, girth=.19, branches=27, card=1.45, leaf="dark", bark="bark_jungle", bark_tile=1.4, el0=.40, el1=1.1, arch=.3, flat=.5, belly=.45, dome=.55, lean=.07, crook=.02, uneven=.45, lianas=9, wrap=2,
                        vary=[dict(h=10.5, clear=.9, r=4.0, girth=.14, branches=27, el0=.15, belly=.32, foot=.8, leaf="leafy", card=1.25)]),
    "jungle_bush": dict(SH, h=2.9, r=1.8, stems=16, girth=.03, card=.90, leaf="dark", bark="bark_jungle", el0=1.45, el1=.55, step=.38, flat=.5, odd=.38, droop=.3, vary=[dict(h=1.7, r=1.5, stems=13, card=.66, leaf="leafy")]),
    "bamboo": dict(kind="bamboo", h=9.5, r=1.6, culms=17, girth=.045, sprays=9, card=1.15, vary=[dict(h=7, culms=12, r=1.2)]),
    # -- low things
    "heather": dict(kind="patch", size=2.3, cards=22, h=.52, w=.85, leaf="heather", uv=HALF_UP, vary=[dict(size=1.4, cards=13, h=.42, w=.75, heaps=3)]),
    "rushes": dict(kind="patch", size=1.3, cards=12, h=.95, w=.62, heaps=3, leaf="heather", uv=HALF_LOW),
    "marram": dict(kind="patch", size=.8, cards=9, h=.85, w=1.0, heaps=1, loose=.22, leaf="grass_dry", uv=HALF_UP, vary=[dict(size=.5, cards=6, h=.58, w=.72)]),
    "tall_grass": dict(kind="patch", size=2.0, cards=15, h=.90, w=1.0, leaf="grass", uv=HALF_LOW),
    "tall_dry": dict(kind="patch", size=2.0, cards=15, h=.80, w=1.0, leaf="grass_dry", uv=HALF_LOW),
    # -- dead wood
    "snag": dict(kind="sticks", standing=True, h=9.5, girth=.17, arms=26, arm=1.7, twiggy=.35, bark="bark_dry", bark_tile=1.2, vary=[dict(h=6, girth=.20, arms=12, arm=1.1)]),
    "branch": dict(kind="sticks", h=2.6, girth=.055, arms=9, arm=1.0, twiggy=.8, bark="bark_dry", bark_tile=.5),
    "log": dict(kind="scan", model="dead_tree_trunk_02", tris=(1100, 260), tex="wood_a", scale=1.0, sink=.10, vary=[dict(model="dead_tree_trunk", tex="wood_b", scale=1.7, sink=.03, tris=(700, 180))]),
    "stump": dict(kind="scan", model="tree_stump_01", tris=(900, 220), tex="wood_c", scale=1.0, sink=.10),
    # -- (v8.3) gardens, towns, coasts
    "olive": dict(BR, h=5.4, clear=1.25, r=2.9, girth=.24, branches=21, card=.80, leaf="olive", bark="bark_dry", bark_tile=.8, el0=.35, el1=1.1, arch=.35, gnarl=.24, thick=1.5, flat=.35, round=.6, belly=.42, foot=.6, dome=.55, uneven=.5, lead=.62, crook=.05, lean=.10, step=.36, twig=.45, bare_in=.30, up=.25, bark_in=.8, mid=.30,
                  vary=[dict(h=4.6, clear=.9, r=2.7, girth=.28, branches=19, lean=.16)]),
    "plane": dict(BR, h=15.5, clear=4.2, r=5.6, girth=.30, branches=30, card=1.50, leaf="plane", bark="bark_plane", bark_tile=1.6, el0=.40, el1=1.1, arch=.30, gnarl=.12, thick=1.25, flat=.55, belly=.45, foot=.6, dome=.55, lead=.80, uneven=.38, step=.62, bark_in=.95,
                  vary=[dict(h=10.5, clear=3.4, r=4.0, girth=.24, branches=26, card=1.3, uneven=.25, crook=.006, lean=.01)]),
    "poplar": dict(BR, h=23, clear=1.6, r=1.75, girth=.26, branches=52, card=1.05, leaf="leafy", bark="bark_oak", bark_tile=1.3, el0=1.12, el1=1.35, arch=.10, gnarl=.05, thick=.7, flat=.3, belly=.30, foot=.55, dome=.75, lead=.95, uneven=.35, step=.52, twig=.30, lean=.015, crook=.006, mid=.28,
                   vary=[dict(h=18, r=1.5, girth=.20, branches=44)]),
    "umbrella_pine": dict(kind="old_tree", form="umbrella", h=12.0, trunk=7.4, low=7.8, r=5.4, girth=.30, tips=150, gap=.66, limbs=7, limb_r=.62, limb_to=.42, limb_curve=.6, inner=.74, card=1.10, per=5, leaf="pine", bark="bark_scots", bark_tile=1.5, lean=.06, crook=.04, sag=-.05, up=.55, round=.66, skip=3,
                          vary=[dict(h=9.0, trunk=5.0, low=5.4, r=4.6, lean=.10, tips=125, girth=.26)]),
    "cypress": dict(kind="column", h=11.5, trunk=.6, r=.88, girth=.17, cards=330, card=1.08, leaf="cypress", vary=[dict(h=8.2, r=.72, cards=260, card=.95)]),
    "palm_slim": dict(PA, trunk=10.5, girth=.17, fronds=40, long=2.9, leaf="frond_date", bark="bark_palm", fat=.25, el0=1.35, el1=.45, droop=.30, wide=.25, lean=.05, seg=6, vary=[dict(trunk=7.6, lean=.09)]),
    "fan_palm": dict(kind="old_palm", trunk=9.5, girth=.21, fronds=34, long=1.30, leaf="fan", bark="bark_palm", fat=.35, el0=1.40, el1=.80, elp=.9, stem=1.10, skirt=14, lean=.03, vary=[dict(trunk=1.6, girth=.17, fronds=24, long=.9, skirt=0, el1=.3)]),
    "oleander": dict(SH, h=2.7, r=1.5, stems=16, girth=.03, card=.78, leaf="oleander", bark="bark_beech", el0=1.5, el1=.70, step=.32, up=.3, flat=.3, odd=.25, round=.6, twigs=0, vary=[dict(h=1.8, r=1.2, stems=13, card=.62)]),
    "bougain": dict(SH, h=2.6, r=1.7, stems=16, girth=.03, card=.74, leaf=["bougain", "bougain", "leafy"], bark="bark_dry", el0=1.45, el1=.45, step=.30, droop=.35, flat=.4, odd=.30, round=.6, twigs=0),
    "thrift": dict(kind="patch", size=1.3, cards=15, h=.34, w=.46, leaf="flowers2", uv=(.01, .02, .49, .497), vary=[dict(size=.8, cards=9, h=.28, w=.40, heaps=2)]),
    "poppies": dict(kind="patch", size=2.2, cards=15, h=.66, w=.60, leaf="flowers2", uv=(.51, .02, .99, .497)),
    "cow_parsley": dict(kind="patch", size=2.2, cards=15, h=.95, w=.80, leaf="flowers2", uv=(.01, .52, .49, .996)),
    "willowherb": dict(kind="patch", size=1.8, cards=14, h=1.30, w=.90, leaf="flowers2", uv=(.51, .52, .99, .996)),
}
import wild_crops  # noqa: E402

SPECIES.update(wild_crops.FIELD)
for _to, _of in (("bark_olive", "bark_dry"), ("bark_pine", "bark_scots")):   # (trees.py's names)
    LA[_to] = LA[_of]
KIND = {"row": wild_crops.row, "tile": wild_crops.tile, "old_tree": T.tree, "old_palm": T.palm, "column": T.column,
        "broad": broad, "shrub": shrub, "conifer": conifer, "crown": crown, "palm": palm, "bamboo": bamboo, "joshua": joshua, "cactus": cactus, "ball": ball, "patch": patch, "sticks": sticks, "scan": scan}


def job(a):
    k, v, q = a
    seed = sum(map(ord, k)) * 7 + v * 17
    e = []
    for lod in (0, 1):
        m = KIND[q["kind"]](q, seed, lod)
        if q["kind"] in ("row", "tile", "old_tree", "old_palm", "column") or k == "olive":   # (u beyond 2.5 means a bamboo's culm to plants.gdshader; whole pictures further on it looks the same)
            u = np.array(m.U)[:, 0].max()
            if u > 2.4:
                m.U = [(a - math.ceil(u - 2.4), b) for a, b in m.U]
        m.save(f"{OUT}/{k}_{v}_{lod}.bin")
        e.append(m.tris())
        P = np.array(m.P)
        if lod == 0:
            out = dict(h=round(float(P[:, 1].max()), 2), r=round(float(np.percentile(np.hypot(P[:, 0], P[:, 2]), 97)), 2))
    out["tris"] = e
    if "far" in q:   # (wild_crops.py)
        out["far"] = q["far"]
    out["leaf"] = q["leaf"] if isinstance(q.get("leaf"), str) else ""
    if q["kind"] == "scan":   # (a car runs into it)
        out["solid"] = circles(P, .3, .5)
    return k, v, out


if __name__ == "__main__":
    from multiprocessing import Pool
    only = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    info = json.load(open(OUT + "/meshes.json")) if os.path.exists(OUT + "/meshes.json") else {}
    info = {k: v for k, v in info.items() if (only and k in SPECIES) or v[0]["kind"] == "rock"} # the rocks are wild_rocks.py's
    jobs = []
    for k, sp in SPECIES.items():
        if only and k not in only:
            continue
        info[k] = [None] * (1 + len(sp.get("vary", [])))
        for v, more in enumerate([{}] + sp.get("vary", [])):
            q = dict(sp)
            q.update(more)
            jobs.append((k, v, q))
    slow = [j for j in jobs if j[2]["kind"] == "scan"]
    with Pool(3) as p:
        for k, v, o in list(p.imap_unordered(job, [j for j in jobs if j not in slow])) + [job(j) for j in slow]:
            info[k][v] = o
    for k in info:
        if k in SPECIES:
            info[k][0]["kind"] = SPECIES[k]["kind"]
            info[k][0]["girth"] = SPECIES[k].get("girth", 0)
            print(k, [(o["tris"], o["h"], o["r"]) for o in info[k]])
    json.dump(info, open(OUT + "/meshes.json", "w"), indent=1)

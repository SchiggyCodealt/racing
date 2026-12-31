"""seen.py (v8.2): leaves out the trees and bushes nobody can see.

A wood of 40,000 trees costs a graphics card more than anything else on a track, and nearly all of it is drawn behind other trees. The camera never gets
farther from the road than a car (lib.LIMIT), so from eyes all along the road and beside it seen.cpp works out how much of each plant is ever to be
seen past the ones before it and the ground; what never shows more than LEAST of itself is not planted. Nearer to the road than KEEP all stays."""
import ctypes
import os
import subprocess

import numpy as np
from PIL import Image

import lib

DIR = os.path.join(lib.ROOT, "assets/real/models/plants/wild")
KEEP = lib.LIMIT + 6.0
LEAST = .10
ROWS = 16


def native():
    so = os.path.join(lib.ROOT, ".land", "seen.so")
    src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "seen.cpp")
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(src):
        tmp = "%s.%d" % (so, os.getpid())
        subprocess.run(["g++", "-O3", "-march=native", "-ffast-math", "-shared", "-fPIC", src, "-o", tmp], check=True)
        os.replace(tmp, so)
    return ctypes.CDLL(so)


def pictures():
    """{(species, variant): (w, h, share covered in each of ROWS rows from the foot up)} from the pictures of the far trees"""
    f = lib.read(os.path.join(DIR, "far.json"))
    a = np.asarray(Image.open(os.path.join(DIR, "far_albedo.png")).convert("RGBA"), dtype=np.float32)[..., 3] / 255
    cw, ch = f["px"]
    out = {}
    for id, of in f["of"].items():
        for v, p in enumerate(of):
            if p is None:
                continue
            c = []
            for side in range(4):
                n = int(p["i"]) * 4 + side
                x, y = n % int(f["cells"][0]) * int(cw), n // int(f["cells"][0]) * int(ch)
                c.append(a[y:y + int(ch), x:x + int(cw)])
            c = np.mean(c, 0)[::-1]
            out[id, v] = (p["w"], p["h"], np.array([r.mean() for r in np.array_split(c, ROWS)]))
    return out


def eyes(s):
    """where the camera may be: all along the road, higher (jumps) now and then, and beside it"""
    r, g = s.road, s.g
    E = []
    walled = getattr(s, "walled", False)   # (there the camera stays over the road)
    for every, lat, up in ((12, 0, 2.6), (48, 0, 8.0), (24, 9, 3.2), (24, -9, 3.2)) if walled else ((12, 0, 2.6), (48, 0, 8.0), (36, 28, 2.6), (36, -28, 2.6), (60, 55, 2.6), (60, -55, 2.6)):
        i = np.arange(0, r.count, max(1, int(round(every / r.seg_len))))
        x, z = r.point(i, lat + np.sign(lat) * r.hw[i])
        E.append(np.stack([x, np.maximum(r.py[i] if lat == 0 else -1e9, g.height(x, z)) + up, z], 1))
    return np.concatenate(E)


def hidden(s, names):
    """for the plants of the classes `names`: {class: keep it? (bool array over np.concatenate(s.out[class]))}"""
    pics = pictures()
    A, cls = [], []
    for name in names:
        if s.out[name]:
            a = np.concatenate(s.out[name])
            A.append(a)
            cls += [name] * len(a)
    if not A:
        return {}
    a, cls = np.concatenate(A), np.array(cls)
    size = np.ones((len(s.models), 2))
    rows = np.zeros((len(s.models), ROWS), np.float32)
    known = np.zeros(len(s.models), bool)
    for m, (id, v, _) in enumerate(s.models):
        if (id, v) in pics:
            size[m] = pics[id, v][:2]
            rows[m] = pics[id, v][2]
            known[m] = True
    m = a[:, 0].astype(int)
    f = lambda v: np.ascontiguousarray(v, np.float32)   # noqa: E731
    p = lambda v: v.ctypes.data_as(ctypes.c_void_p)   # noqa: E731
    E = eyes(s)
    x, y, z = f(a[:, 1]), f(a[:, 3]), f(a[:, 2])
    h, w = f(size[m, 1] * a[:, 4]), f(size[m, 0] * a[:, 4])
    ex, ey, ez = f(E[:, 0]), f(E[:, 1]), f(E[:, 2])
    pic, best, ground = m.astype(np.int32), np.zeros(len(a), np.float32), f(s.g.h)
    fl = ctypes.c_float
    native().seen(len(a), p(x), p(y), p(z), p(h), p(w), p(pic), p(rows), len(E), p(ex), p(ey), p(ez), fl(s.g.x0), fl(s.g.z0), fl(s.g.step),
                  s.g.nx, s.g.nz, p(ground), fl(960.0), p(best))
    keep = (best >= LEAST) | (s.at(s.d, a[:, 1], a[:, 2]) < (16.0 if getattr(s, "walled", False) else KEEP)) | ~known[m]
    return {name: keep[cls == name] for name in names if (cls == name).any()}


def prune(s, names=("tree", "bush")):
    was, now = 0, 0
    for name, keep in hidden(s, names).items():
        a = np.concatenate(s.out[name])
        s.out[name] = [a[keep]]
        was, now = was + len(a), now + int(keep.sum())
    return was, now

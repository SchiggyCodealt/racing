"""wild_far.py (v8.2): the pictures of the wild plants that stand in for them far away (world/wild/plants_far.gdshader).
  /opt/bpyenv/bin/python tools/real/plants/wild_far.py [id ...: only these, the others stay as they are] [preview=/tmp/x.jpg]   (after wild_leaves.py and wild_trees.py)
-> assets/real/models/plants/wild/far_albedo.png (colour, A = cut-out), far_normal.png (half as large: x, y of the normal seen from the
camera, B = shade, A = 1 leaf / 0 bark) and far.json {id: [{i, w, h} or null, ...]}: i the model's number, w and h the picture's size in metres.
Four sides of each model, 45 degrees apart (the other four are their mirror images), CELL px each, ACROSS in a row."""
import json
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shoot import Part, fill, frame, lin, nz, shoot, srgb  # noqa: E402
from wild_leaves import LAYERS  # noqa: E402

CELL, ACROSS, OUT = (96, 192), 20, "assets/real/models/plants/wild"
NONE = {"patch", "ball", "scan", "row", "tile"}
_tex = {}


def tex(k):
    if k not in _tex:
        z = np.load(f"/tmp/plants/layers/{LAYERS[k]}.npz")
        a, m = z["a"].astype(np.float32) / 255, z["m"].astype(np.float32) / 255
        _tex[k] = dict(d=lin(a[..., :3]).astype(np.float32), a=a[..., 3], n=m, alpha=a[..., 3].min() < .9)
    return _tex[k]


def model(k, v, lod=0):
    f = open(f"/tmp/plants/mesh/{k}_{v}_{lod}.bin", "rb")
    nv, ni = np.fromfile(f, np.int32, 2)
    get = lambda n: np.fromfile(f, np.float32, nv * n).reshape(-1, n)   # noqa: E731
    P, N, U, L, C = get(3).astype(float), get(3).astype(float), get(2).astype(float), get(1)[:, 0], get(4)
    I = np.fromfile(f, np.int32, ni).reshape(-1, 3).astype(int)
    leaf = C[I[:, 0], 3] > .5
    out = []
    for a in np.unique(L):
        for g in (True, False):   # (bark in a layer with holes has none)
            s = (L[I[:, 0]] == a) & (leaf == g)
            if s.any():
                out.append(Part(P, N, U, I[s], {**tex(int(a)), "alpha": g and tex(int(a))["alpha"]}, C))
    return out


def job(a):
    k, v = a
    ps = model(k, v)
    P = ps[0].P
    r = np.hypot(P[:, 0], P[:, 2]).max() + .06
    h = P[:, 1].max() + .08
    out = []
    for side in range(4):
        q = side * np.pi / 4
        F = frame((np.sin(q), 0, np.cos(q)))
        o = shoot(ps, F, (-r, 0, r, h), CELL, ss=5, ao=0, cut=.42)
        A = np.clip(o.a * 1.12, 0, 1)
        rgb = fill(o.rgb, o.a, .35)
        n = fill(np.dstack([o.n[..., :2] * .5 + .5, o.more[..., 0] * (.2 + .8 * o.more[..., 4]), o.more[..., 3]]), o.a, .35)
        n = n.reshape(CELL[1] // 2, 2, CELL[0] // 2, 2, 4).mean((1, 3))
        out.append((np.dstack([srgb(rgb), A]), n))
    return k, v, dict(w=round(2 * r, 2), h=round(float(h), 2)), out


if __name__ == "__main__":
    info = json.load(open("/tmp/plants/mesh/meshes.json"))
    jobs = [(k, v) for k in info for v in range(len(info[k])) if info[k][0]["kind"] not in NONE and info[k][v]["h"] > 1.0 and k not in ("taro", "bracken", "branch")]
    only = [a for a in sys.argv[1:] if "=" not in a]
    old = json.load(open(OUT + "/far.json")) if only else dict(of={})
    first = 0
    if only:
        first = 1 + max(p["i"] for k, v in old["of"].items() for p in v if p is not None and k not in only)
        jobs = [j for j in jobs if j[0] in only]
    down = -(-(first + len(jobs)) * 4 // ACROSS)
    A, N = np.zeros((down * CELL[1], ACROSS * CELL[0], 4), np.float32), np.zeros((down * CELL[1] // 2, ACROSS * CELL[0] // 2, 4), np.float32)
    N[..., :2] = .5
    if only:
        for nm, d, q in (("albedo", A, 1), ("normal", N, 2)):
            x = np.asarray(Image.open(f"{OUT}/far_{nm}.png").convert("RGBA")).astype(np.float32) / 255
            n = min(-(-first * 4 // ACROSS) * CELL[1] // q, len(x))
            d[:n] = x[:n]
    far = {k: old["of"][k] if only and k not in only and k in old["of"] else [None] * len(info[k]) for k in info}
    with Pool(3) as p:
        for i, (k, v, f, out) in enumerate(p.imap(job, jobs), first):
            far[k][v] = dict(i=i, **f)
            for s, (a, n) in enumerate(out):
                y, x = (i * 4 + s) // ACROSS, (i * 4 + s) % ACROSS
                A[y * CELL[1]:(y + 1) * CELL[1], x * CELL[0]:(x + 1) * CELL[0]] = a
                N[y * CELL[1] // 2:(y + 1) * CELL[1] // 2, x * CELL[0] // 2:(x + 1) * CELL[0] // 2] = n
    for nm, d in (("albedo", A), ("normal", N)):
        q = f"{OUT}/far_{nm}.png"
        Image.fromarray((np.clip(d, 0, 1) * 255 + .5).astype(np.uint8)).save(q, optimize=True)
        open(q + ".import", "w").write(f'''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{q}"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map=2
mipmaps/generate=true
process/fix_alpha_border=false
detect_3d/compress_to=0
''')
        print(q, d.shape, os.path.getsize(q) // 1024, "KB")
    json.dump(dict(cells=[ACROSS, down], px=list(CELL), of=far), open(OUT + "/far.json", "w"), separators=(",", ":"))
    prev = [a[8:] for a in sys.argv[1:] if a.startswith("preview=")]
    if prev:
        im = A[..., :3] * A[..., 3:] + np.array([.5, .6, .72]) * (1 - A[..., 3:])
        im = Image.fromarray((im * 255).astype(np.uint8))
        im.resize((1500, 1500 * im.height // im.width), Image.LANCZOS).save(prev[0], quality=88)
    print(len(jobs), "models")

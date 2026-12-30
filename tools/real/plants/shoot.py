"""shoot.py (v8.2): pictures of 3D models, straight on and without perspective: colour, cut-out, normal, shade between the leaves.
The wild plants' leaf cards (wild_leaves.py) are photographs of Poly Haven's scanned plants, a branch at a time, taken with this.

  m = gltf("/tmp/plants/ph/fir_sapling")          {part name: [Part, ...one a material]}
  a = shoot(parts, frame(eye, up), box, px)       a.rgb (linear), a.a, a.n (x right, y up, z to the eye), a.ao, a.z (m towards the eye)
Rays by embree (embreex); /opt/bpyenv/bin/python has it."""
import json
import os

import numpy as np
from PIL import Image

_img = {}


def lin(a):
    return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4)


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055)


def nz(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


class Part:
    """One mesh with one material: P, N, UV per vertex, I (triangles, 3); tex: d, n, a (files, or pictures made here), alpha, tint."""

    def __init__(s, P, N, UV, I, tex, C=None):
        s.P, s.N, s.UV, s.I, s.tex, s.C = P, N, UV, I, tex, C

    def moved(s, R=np.eye(3), t=(0, 0, 0)):
        return Part(s.P @ np.asarray(R).T + np.asarray(t), s.N @ np.asarray(R).T, s.UV, s.I, s.tex)

    def only(s, keep):
        """the triangles where keep is true"""
        I = s.I[keep]
        u, k = np.unique(I, return_inverse=True)
        return Part(s.P[u], s.N[u], s.UV[u], k.reshape(-1, 3), s.tex)

    def islands(s, weld=True):
        """the number of the connected piece each triangle belongs to"""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        I = s.I
        if weld:
            _, k = np.unique(np.round(s.P * 1e4).astype(np.int64), axis=0, return_inverse=True)
            I = k.ravel()[I]
        n = int(I.max()) + 1
        g = coo_matrix((np.ones(len(I) * 2), (np.r_[I[:, 0], I[:, 1]], np.r_[I[:, 1], I[:, 2]])), (n, n))
        return connected_components(g, directed=False)[1][I[:, 0]]


def picture(path, linear):
    if not isinstance(path, str):   # (one made here, linear already)
        return path
    if path not in _img:
        im = Image.open(path)
        if im.mode in ("I;16", "I"):
            a = np.asarray(im).astype(np.float32) / 65535
        else:
            a = np.asarray(im.convert("RGBA" if "A" in im.mode else "RGB")).astype(np.float32) / 255
        if linear:
            a = np.dstack([lin(a[..., :3]).astype(np.float32), a[..., 3:]]) if a.ndim == 3 else a
        _img[path] = a
    return _img[path]


def sample(a, uv):
    h, w = a.shape[:2]
    x, y = uv[:, 0] * w - .5, uv[:, 1] * h - .5
    i, k = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - i), (y - k)
    if a.ndim == 3:
        fx, fy = fx[:, None], fy[:, None]
    i0, i1, k0, k1 = i % w, (i + 1) % w, k % h, (k + 1) % h
    return (a[k0, i0] * (1 - fx) + a[k0, i1] * fx) * (1 - fy) + (a[k1, i0] * (1 - fx) + a[k1, i1] * fx) * fy


def gltf(folder):
    name = os.path.basename(folder.rstrip("/"))
    g = json.load(open(f"{folder}/{name}.gltf"))
    bufs = [np.fromfile(f"{folder}/{b['uri']}", np.uint8) for b in g["buffers"]]

    def acc(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        st = v.get("byteStride", 0)
        size = n * np.dtype(t).itemsize
        raw = bufs[v["buffer"]]
        if st and st != size:
            d = np.stack([raw[o + k * st:o + k * st + size] for k in range(a["count"])]).copy().view(t)
        else:
            d = raw[o:o + size * a["count"]].copy().view(t)
        d = d.reshape(-1, n) if n > 1 else d
        return d.astype(np.float64) if t == np.float32 else d

    def tex(m, key):
        t = m.get("pbrMetallicRoughness", {}).get(key) if key == "baseColorTexture" else m.get(key)
        return f"{folder}/{g['images'][g['textures'][t['index']]['source']]['uri']}" if t else None

    mats = []
    for m in g["materials"]:
        d = tex(m, "baseColorTexture")
        mats.append(dict(name=m["name"], d=d, n=tex(m, "normalTexture"), alpha=m.get("alphaMode", "OPAQUE") != "OPAQUE"))
        q = os.path.dirname(d) + "/alpha.png"
        if os.path.exists(q) and "A" not in Image.open(d).mode:   # (the cut-out comes as its own picture: wild_fetch.py)
            mats[-1].update(a=q, alpha=True)
    out = {}
    for n in g["nodes"]:
        if "mesh" not in n:
            continue
        s = np.array(n.get("scale", [1, 1, 1]), float)
        q = n.get("rotation", [0, 0, 0, 1])
        x, y, z, w = q
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        parts = []
        for p in g["meshes"][n["mesh"]]["primitives"]:
            A = p["attributes"]
            parts.append(Part((acc(A["POSITION"]) * s) @ R.T, acc(A["NORMAL"]) @ R.T, acc(A["TEXCOORD_0"]), acc(p["indices"]).reshape(-1, 3).astype(np.int64), mats[p["material"]]))
        out[n.get("name", str(len(out)))] = parts   # (each at its own origin; the nodes only stand side by side)
    return out


def frame(eye, up=(0, 1, 0)):
    """rows: right, up, towards the eye"""
    e = nz(eye)
    r = np.cross(up, e)
    r = nz(r) if np.linalg.norm(r) > 1e-6 else np.array([1., 0, 0])
    return np.stack([r, np.cross(e, r), e])


class Shot:
    pass


def shoot(parts, F, box, px, ss=3, ao=16, cut=.5, reach=.35):
    """parts seen along -F[2]: box = (x0, y0, x1, y1) in F's right and up; px = (w, h) or w; ss x ss samples a pixel; ao: rays for the shade, `reach` m long."""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    w, h = (px, int(round(px * (box[3] - box[1]) / (box[2] - box[0])))) if np.isscalar(px) else px
    W, H = w * ss, h * ss
    Q = [p.P @ F.T for p in parts]
    scene = rtcs.EmbreeScene()
    for p, q in zip(parts, Q):
        TriangleMesh(scene, q.astype(np.float32), p.I.astype(np.int32))
    zmax = max(q[:, 2].max() for q in Q) + 1
    X, Y = np.meshgrid(box[0] + (np.arange(W) + .5) / W * (box[2] - box[0]), box[3] - (np.arange(H) + .5) / H * (box[3] - box[1]))
    O = np.stack([X.ravel(), Y.ravel(), np.full(X.size, zmax)], 1).astype(np.float32)
    D = np.tile(np.array([0, 0, -1], np.float32), (len(O), 1))
    more = np.zeros((len(O), 5), np.float32) if any(p.C is not None for p in parts) else None
    rgb, nor, a, z = np.zeros((len(O), 3), np.float32), np.zeros((len(O), 3), np.float32), np.zeros(len(O), np.float32), np.full(len(O), -1e9, np.float32)
    idx = np.arange(len(O))
    for _ in range(60):
        if not len(idx):
            break
        r = scene.run(O[idx], D[idx], output=True)
        hit = r["primID"] >= 0
        idx, prim, geo, u, v, t = idx[hit], r["primID"][hit], r["geomID"][hit], r["u"][hit], r["v"][hit], r["tfar"][hit]
        ok = np.zeros(len(idx), bool)
        for g, p in enumerate(parts):
            s = np.nonzero(geo == g)[0]
            if not len(s):
                continue
            I = p.I[prim[s]]
            b = np.stack([1 - u[s] - v[s], u[s], v[s]], 1)
            uv = (p.UV[I] * b[..., None]).sum(1)
            d = sample(picture(p.tex["d"], True), uv)
            al = np.ones(len(s))
            if p.tex["alpha"]:
                if "a" in p.tex:
                    q = picture(p.tex["a"], False)
                    al = sample(q if q.ndim == 2 else q[..., 0], uv)
                elif d.shape[1] > 3:
                    al = d[:, 3]
            o = al > cut
            ok[s] = o
            s, I, b, uv, d = s[o], I[o], b[o], uv[o], d[o]
            N = nz((p.N[I] * b[..., None]).sum(1) @ F.T)
            q = Q[g][I]
            e1, e2 = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]
            t1, t2 = p.UV[I][:, 1] - p.UV[I][:, 0], p.UV[I][:, 2] - p.UV[I][:, 0]
            G = np.cross(e1, e2)
            N = np.where((N * G).sum(1, keepdims=True) * np.sign(G[:, 2:3]) < 0, -N, N)   # the side one sees
            if more is not None:   # (the vertex colours, and the shade in the normal map's alpha)
                more[idx[s], :4] = (p.C[I] * b[..., None]).sum(1)
                q4 = picture(p.tex["n"], False)
                more[idx[s], 4] = sample(q4[..., 3], uv) if q4.shape[-1] > 3 else 1
            if p.tex["n"] is not None:
                det = t1[:, 0] * t2[:, 1] - t2[:, 0] * t1[:, 1]
                det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
                T = (e1 * t2[:, 1:2] - e2 * t1[:, 1:2]) / det
                B = -(e2 * t1[:, 0:1] - e1 * t2[:, 0:1]) / det   # (glTF: v goes down, normal maps have +Y up)
                m = sample(picture(p.tex["n"], False), uv)[:, :3] * 2 - 1
                T, B = nz(T - N * (T * N).sum(1, keepdims=True)), nz(B - N * (B * N).sum(1, keepdims=True))
                N = nz(T * m[:, 0:1] + B * m[:, 1:2] + N * np.maximum(m[:, 2:3], .1))
            k = idx[s]
            rgb[k], nor[k], a[k], z[k] = d[:, :3] * p.tex.get("tint", 1.0), N, 1, O[k, 2] - t[s]
        O[idx, 2] -= t + 1e-5   # on through the holes
        idx = idx[~ok]
    shade = np.ones(len(O), np.float32)
    s = np.nonzero(a > 0)[0]
    if ao and len(s):
        rng = np.random.default_rng(5)
        s = s[rng.random(len(s)) < min(1, 4.0 / (ss * ss))] if ss > 2 else s
        P0 = np.stack([X.ravel()[s], Y.ravel()[s], z[s]], 1)
        free = np.zeros(len(s), np.float32)
        for _ in range(ao):
            d = nz(rng.normal(0, 1, (len(s), 3)) + [0, .5, 0.9])
            d *= np.where((d * [0, .3, 1]).sum(1, keepdims=True) < 0, -1, 1)
            r = scene.run((P0 + d * .008).astype(np.float32), d.astype(np.float32), output=True)
            free += np.where(r["primID"] < 0, 1, np.clip(r["tfar"] / reach, 0, 1))
        shade[:] = np.nan
        shade[s] = free / ao
    o = Shot()

    def down(x, wt):
        x, wt = x.reshape(h, ss, w, ss, -1), wt.reshape(h, ss, w, ss, 1)
        return (x * wt).sum((1, 3)) / np.maximum(wt.sum((1, 3)), 1e-6)

    o.a = a.reshape(h, ss, w, ss).mean((1, 3))
    o.rgb, o.n, o.z = down(rgb, a), down(nor, a), down(np.where(a > 0, z, 0), a)[..., 0]
    o.more = down(more, a) if more is not None else None
    o.ao = down(np.nan_to_num(shade), a * np.isfinite(shade))[..., 0]
    return o


def fill(x, a, at=.5):
    """The colours carried on into the empty parts around, for the mipmaps."""
    from scipy import ndimage as nd
    s = a > at
    if not s.any() or s.all():
        return x
    ix = nd.distance_transform_edt(~s, return_indices=True)[1]
    return x[ix[0], ix[1]]


def show(o, bg=(.25, .33, .45), light=True):
    """An 8-bit picture to look at."""
    c = o.rgb * (.35 + .65 * o.ao[..., None])
    if light:
        c = c * (.45 + .9 * np.clip((o.n * nz([.4, .7, .6])).sum(-1), 0, 1))[..., None]
    return (srgb(c * o.a[..., None] + np.array(bg) * (1 - o.a[..., None])) * 255).astype(np.uint8)


def box_of(parts, F, pad=.02):
    q = np.concatenate([p.P[np.unique(p.I)] @ F.T for p in parts])
    lo, hi = q.min(0) - pad, q.max(0) + pad
    return lo[0], lo[1], hi[0], hi[1]


def circles(P, r, top):
    """Up to three circles [x, z, radius] that cover the outline of what stands between the ground and `top` m (what a car runs into); r: about its size."""
    band = P[(P[:, 1] > .02 * r) & (P[:, 1] < top)]
    c = band[:, [0, 2]]
    m = c.mean(0)
    u = np.linalg.svd((c - m)[::max(1, len(c) // 4000)], full_matrices=False)[2]
    q = (c - m) @ u.T
    lo, hi = np.percentile(q, 3, 0), np.percentile(q, 97, 0)
    half = (hi - lo) / 2
    mid = m + ((hi + lo) / 2) @ u
    k = 1 if half[0] < half[1] * 1.25 else 2 if half[0] < half[1] * 2.3 else max(3, int(np.ceil(half[0] / half[1] / 1.6)))
    rr = half[1] * (1.0 if k > 1 else 1.05)
    return [[round(float(v), 2) for v in (*(mid + u[0] * o), rr)] for o in np.linspace(-1, 1, k) * (half[0] - rr) * (k > 1)]

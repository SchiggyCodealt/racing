"""wild_rocks.py (v8.2): the loose rocks of invented land: scanned boulders (Poly Haven, CC0), thinned, and four kinds of rock to paint them with.
  python3 tools/real/plants/wild_fetch.py
  /opt/bpyenv/bin/python tools/real/plants/wild_rocks.py [mesh|tex]
-> /tmp/plants/mesh/<rock|stone|stones>_<variant>_<lod>.bin, entries in meshes.json (wild_pack.gd makes .res files of them), and
assets/real/models/plants/wild/rock_albedo.png, rock_normal.png (2 x 2 layers: 0 grey alpine, 1 red sandstone, 2 pale desert, 3 dark mossy).

A rock: about 1.2 m from its middle to its side at scale 1, y = 0 where the ground meets it (the rest is under it). COLOR: r shade, g worn
edges (light) and cracks (dark). "solid": the circles [x, z, radius] a car runs into, for scale 1 (tools/land/plants.py)."""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shoot import circles, gltf, nz  # noqa: E402

OUT, PIC, SRC = "/tmp/plants/mesh", "assets/real/models/plants/wild", "/tmp/plants_src/"
SIZE = 1.2
# (folder, part, share of its height under the ground, turned about x (radians))
ROCKS = [("namaqualand_boulder_04", 0, .12, 0), ("rock_moss_set_01", 0, .30, 0), ("namaqualand_boulder_03", 0, .10, 0), ("rock_moss_set_01", 3, .28, 0), ("boulder_01", 0, .12, 0),
         ("rock_moss_set_02", 5, .20, 0), ("rock_moss_set_01", 4, .28, 0), ("rock_moss_set_02", 3, .32, 0)]
STONES = [("rock_moss_set_02", 0, .25, 0), ("namaqualand_boulder_06", 0, .25, 0), ("namaqualand_boulder_05", 0, .2, 0), ("rock_moss_set_02", 2, .25, 0), ("namaqualand_rocks_01", 1, .25, 0)]


def thin(P, N, I, tris):
    """Blender's decimate, on the welded scan -> points, normals (the scan's own, close by), triangles"""
    import bpy
    me = bpy.data.meshes.new("s")
    me.from_pydata(P.tolist(), [], I.tolist())
    ob = bpy.data.objects.new("s", me)
    bpy.context.scene.collection.objects.link(ob)
    w = ob.modifiers.new("w", "WELD")
    w.merge_threshold = 1e-4
    md = ob.modifiers.new("d", "DECIMATE")
    md.ratio = min(1, tris / len(I))
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    e.calc_loop_triangles()
    co = np.zeros(len(e.vertices) * 3)
    e.vertices.foreach_get("co", co)
    t = np.zeros(len(e.loop_triangles) * 3, np.int32)
    e.loop_triangles.foreach_get("vertices", t)
    bpy.data.objects.remove(ob)
    return co.reshape(-1, 3), t.reshape(-1, 3)


def shade(X, Q, P, I, size):
    """How much of the sky a point sees among the scan's own bumps, and whether it is an edge (1) or a crack (0)."""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, P.astype(np.float32), I.astype(np.int32))
    rng = np.random.default_rng(1)
    free = np.zeros(len(X))
    n = 48
    for _ in range(n):
        d = nz(rng.normal(0, 1, (len(X), 3)))
        d *= np.where((d * Q).sum(1, keepdims=True) < 0, -1, 1)
        r = sc.run((X + Q * .02 * size).astype(np.float32), d.astype(np.float32), output=True)
        free += np.where(r["primID"] < 0, 1, np.clip(r["tfar"] / size, 0, 1)) * np.where(d[:, 1] < -.2, .55, 1)
    free /= n
    return np.clip(.25 + .9 * free, 0, 1)


def rock(src, tris, r):
    folder, part, sink, _ = src
    p = list(gltf("/tmp/plants/ph/" + folder).values())[part][0]
    P = p.P - [(p.P[:, 0].max() + p.P[:, 0].min()) / 2, 0, (p.P[:, 2].max() + p.P[:, 2].min()) / 2]
    h = P[:, 1].max() - P[:, 1].min()
    s = r / (np.ptp(P[:, 0]) * np.ptp(P[:, 2])) ** .5 * 2
    P = (P - [0, P[:, 1].min() + sink * h, 0]) * s
    tree = cKDTree(P)
    lods = []
    for t in tris:
        X, T = thin(P, p.N, p.I, t)
        near = tree.query(X, max(6, len(P) // len(X) // 3))[1]
        Q = nz(p.N[near].mean(1))
        a = shade(X, Q, P, p.I, r)
        # an edge stands out over the mean of the scan round it, a crack lies under it
        far = tree.query(X, max(12, len(P) // len(X) * 2))[1]
        e = np.clip(.5 + ((X - P[far].mean(1)) * Q).sum(1) / r * 9, 0, 1)
        lods.append((X, Q, T, a, e))
    return lods, circles(P, r, .75 * r)


def save(path, X, Q, T, a, e):
    n = len(X)
    with open(path, "wb") as f:
        np.array([n, T.size], np.int32).tofile(f)
        for v in (X, Q, np.zeros((n, 2)), np.zeros(n), np.stack([a, e, np.zeros(n), np.zeros(n)], 1)):
            np.asarray(v, np.float32).tofile(f)
        T.astype(np.int32).tofile(f)


def meshes():
    info = json.load(open(OUT + "/meshes.json"))
    info["rock"], info["stone"], info["stones"] = [], [], []
    for name, L, tris, r in (("rock", ROCKS, (1100, 170), SIZE), ("stone", STONES, (190, 44), .30)):
        for v, src in enumerate(L):
            lods, solid = rock(src, tris, r)
            for l, m in enumerate(lods):
                save(f"{OUT}/{name}_{v}_{l}.bin", *m)
            X = lods[0][0]
            info[name].append(dict(kind="rock", h=round(float(X[:, 1].max()), 2), r=round(float(np.percentile(np.hypot(X[:, 0], X[:, 2]), 97)), 2), tris=[len(m[2]) for m in lods], solid=solid))
            print(name, v, info[name][-1], flush=True)
    # a handful of stones lying together, one model
    parts = [rock(src, (60, 22), 1.0)[0] for src in STONES]
    for v in range(3):
        rng = np.random.default_rng(50 + v)
        where = []
        for l in (0, 1):
            out, n = [[], [], [], [], []], 0
            for i in range(9):
                if l == 0:
                    s = .07 * (4.2 ** rng.random()) * (1.25 if i == 0 else 1)
                    b, q = rng.random() * 6.28, 1.05 * rng.random() ** .6 * (i > 0)
                    where.append((rng.integers(len(parts)), rng.random() * 6.28, s, np.cos(b) * q, np.sin(b) * q))
                k, a, s, x, z = where[i]
                if l and s < .10:
                    continue
                X, Q, T, sh, e = parts[k][l]
                R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
                for o, w in zip(out, (X @ R.T * s + [x, 0, z], Q @ R.T, T + n, sh, e)):
                    o.append(w)
                n += len(X)
            m = [np.concatenate(o) for o in out]
            save(f"{OUT}/stones_{v}_{l}.bin", *m)
            if l == 0:
                info["stones"].append(dict(kind="rock", h=round(float(m[0][:, 1].max()), 2), r=1.1, tris=[]))
            info["stones"][v]["tris"].append(len(m[2]))
        print("stones", v, info["stones"][v])
    json.dump(info, open(OUT + "/meshes.json", "w"), indent=1)


def textures():
    A, N = np.zeros((1024, 1024, 3)), np.zeros((1024, 1024, 4))
    for i, (n, grey, tone, flat) in enumerate((("alpine", .82, (.96, 1.0, 1.06), .35), ("red", .25, (1.16, .80, .62), .30), ("pale", .30, (1.06, 1.0, .90), .45), ("moss", .45, (.95, 1.0, .92), .15))):
        d = np.asarray(Image.open(f"{SRC}rock_{n}_d.jpg").convert("RGB").resize((512, 512), Image.LANCZOS), np.float32) / 255
        lum = (d @ [.3, .59, .11])[..., None]
        d = lum * grey + d * (1 - grey)
        # large blotches flattened: they are what one sees repeat
        soft = np.dstack([nd.gaussian_filter(d[..., c], 60, mode="wrap") for c in range(3)])
        d = d - (soft - soft.mean((0, 1))) * flat * 2
        m = d.mean()
        d = d / m * {"alpine": .50, "red": .50, "pale": .60, "moss": .40}[n] * np.array(tone)
        nr = np.asarray(Image.open(f"{SRC}rock_{n}_n.jpg").convert("RGB").resize((512, 512), Image.LANCZOS), np.float32) / 255
        ao = np.asarray(Image.open(f"{SRC}rock_{n}_r.jpg").convert("RGB").resize((512, 512), Image.LANCZOS), np.float32)[..., 0] / 255
        y, x = i // 2 * 512, i % 2 * 512
        A[y:y + 512, x:x + 512] = d
        N[y:y + 512, x:x + 512] = np.dstack([nr, np.clip(ao * ao, 0, 1)])
    for nm, d, hq in (("albedo", A, 0), ("normal", N, 1)):
        q = f"{PIC}/rock_{nm}.png"
        Image.fromarray((np.clip(d, 0, 1) * 255 + .5).astype(np.uint8)).save(q, optimize=True)
        open(q + ".import", "w").write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://{q}"

[params]

compress/mode=2
compress/high_quality={"true" if hq else "false"}
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
slices/horizontal=2
slices/vertical=2
''')
        print(q, os.path.getsize(q) // 1024, "KB")


if __name__ == "__main__":
    what = sys.argv[1:] or ["mesh", "tex"]
    if "mesh" in what:
        meshes()
    if "tex" in what:
        textures()

"""The wild lands' texture arrays (v8.2): Poly Haven's CC0 photos and a few made here -> assets/real/tex/tr_wild/.

  /opt/bpyenv/bin/python tools/real/wild_land/textures.py [preview | woods]

albedo.jpg  LAYERS pictures of 1024 px in 2 columns; colour, evened out (no light side, no big stain that would show as a tile)
detail.png  the same of 512 px: R roughness, G normal y, B height (for blending), A normal x (packs best as DXT5)
noise.png   one tiling 512 px picture of soft noises: R G slope of the lumps, B big clouds, A finer clouds
woods.png   16 pieces of a wood's edge seen from the side (4 x 4, 56 x 28 m; two rows of spruces, two of round crowns):
            R light and dark, G how far to the right the leaves face, B how far up, A where there is something
means       printed: the mean colour of every layer (linear) for land_biomes.gd (the shader divides by it, so that a biome
            names the colour it wants and the photo only gives the pattern)
"""
import io
import json
import os
import sys
import urllib.request

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUT = os.path.join(ROOT, "assets/real/tex/tr_wild")
TMP = os.environ.get("TMP_LAND", "/tmp/ground") + "/tex"
S, D = 1024, 512

# name, Poly Haven id or a function here, share of the low frequencies that stays, contrast, saturation
LAYERS = [
    ("grass", "leafy_grass", 0.35, 1.45, 0.6), ("straw", "withered_grass", 0.4, 1.5, 0.7),
    ("leaves", "leaves_forest_ground", 0.5, 1.0, 0.75), ("litter", "forest_leaves_02", 0.4, 1.2, 0.6),
    ("mud", "brown_mud_03", 0.4, 1.2, 1.0), ("earth", "dry_ground_rocks", 0.5, 1.25, 0.6),
    ("scree", "rocks_ground_01", 0.5, 1.05, 0.8), ("rock", "rock_face_03", 0.6, 1.35, 0.6),
    ("strata", "cliff_side", 0.8, 1.05, 0.55), ("sand", "dense_sand", 0.1, 0.55, 0.6),
    ("clay", "mud_cracked_dry_03", 0.4, 1.0, 0.8), ("snow", "make:snow", 1, 1, 1),
    ("ice", "make:ice", 1, 1, 1), ("moor", "aerial_rocks_02", 0.7, 1.0, 0.5),
    ("spruce", "make:spruce", 1, 1, 1), ("crowns", "make:crowns", 1, 1, 1),
    # from the air, for the middle distance: 15, 20, 80 and 20 m wide
    ("tussock", "aerial_grass_rock", 0.45, 1.25, 0.35), ("waste", "aerial_ground_rock", 0.45, 1.5, 0.5),
    ("boulders", "aerial_rocks_01", 0.6, 1.0, 0.5), ("crag", "marble_cliff_05", 0.7, 1.5, 0.5),
    # (v8.3) the walled tracks' places
    ("turf", "make:turf", 1, 1, 1), ("asphalt", "asphalt_02", 0.5, 1.0, 0.8),
    ("paving", "rectangular_paving", 0.6, 1.1, 0.6), ("quarry", "marble_cliff_03", 0.6, 1.1, 0.8),
    ("seacliff", "marble_cliff_01", 0.6, 1.15, 0.45), ("damp", "damp_beach_sand", 0.35, 1.2, 0.8),
]


def get(u):
    return urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "asset-fetch/1.0"}), timeout=120).read()


def photo(i):
    """albedo, normal, arm, height as float arrays 0..1 (1024 px)"""
    os.makedirs(TMP, exist_ok=True)
    files = None
    out = []
    for key in ("Diffuse", "nor_gl", "arm", "Displacement"):
        p = "%s/%s_%s.jpg" % (TMP, i, key)
        if not os.path.exists(p):
            files = files or json.loads(get("https://api.polyhaven.com/files/" + i))
            open(p, "wb").write(get(files[key]["1k"]["jpg"]["url"]))
        im = Image.open(p)
        im = im.convert("L") if key == "Displacement" else im.convert("RGB")
        out.append(np.asarray(im.resize((S, S), Image.LANCZOS), np.float32) / 255.0)
    return out


def even(a, low, sigma=90):
    lo = np.stack([ndimage.gaussian_filter(a[..., k], sigma, mode="wrap") for k in range(a.shape[-1])], -1)
    return a - lo * (1 - low) + a.mean((0, 1)) * (1 - low)


def spectrum(rng, n, fn):
    """tiling noise from a spectrum: fn(kx, ky, |k|) -> amplitude; mean 0, deviation 1"""
    k = np.fft.fftfreq(n) * n
    kx, ky = np.meshgrid(k, k)
    r = np.hypot(kx, ky)
    r[0, 0] = 1
    amp = fn(kx, ky, r)
    amp[0, 0] = 0
    f = np.fft.ifft2(amp * np.exp(2j * np.pi * rng.random((n, n)))).real
    return (f / f.std()).astype(np.float32)


def fractal(rng, n, slope=1.8, lo=1.0, hi=1e9):
    return spectrum(rng, n, lambda kx, ky, r: r ** -slope * (r >= lo) * (r <= hi))


def normal_of(h, scale):
    """OpenGL normals (y up the picture) of a tiling height in pixels x scale"""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * scale
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * scale
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def unit(h, a=1.0, b=99.0):
    lo, hi = np.percentile(h, [a, b])
    return np.clip((h - lo) / (hi - lo), 0, 1)


def make_snow(rng):
    """wind-packed snow: long low waves across the wind, crusts and fine grain (tile 4 m)"""
    n = S
    warp = fractal(rng, n, 2.2, 1, 12)
    base = spectrum(rng, n, lambda kx, ky, r: r ** -1.7 * np.exp(-(ky / (np.abs(kx) * 0.9 + 1.5)) ** 2) * (r > 1))
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    base = ndimage.map_coordinates(base, [yy + warp * 18, xx + np.roll(warp, 300, 0) * 18], order=1, mode="wrap")
    crust = np.maximum(base - 0.35, 0) ** 0.7
    grain = fractal(rng, n, 0.2, 90, 400)
    h = base * 0.55 + crust * 0.5 + fractal(rng, n, 1.5, 4, 200) * 0.25 + grain * 0.035
    nm = normal_of(ndimage.gaussian_filter(h, 0.7, mode="wrap"), 7.0)
    hh = unit(h)
    a = 0.90 + 0.05 * (hh - 0.5) + 0.012 * np.clip(grain, -2.5, 2.5)
    a = np.stack([a * 0.985, a * 0.995, a * 1.0], -1)
    return a, nm, 0.62 + 0.2 * hh, hh


def crack_lines(rng, n, count, length, wander, width):
    """tiling polylines, drawn 3 x 3 times; returns a soft mask"""
    from PIL import ImageDraw
    im = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = rng.random(2) * n
        a = rng.random() * 2 * np.pi
        m = int(rng.uniform(0.4, 1.0) * length / 12)
        pts = [(x, y)]
        for _ in range(m):
            a += rng.normal(0, wander)
            if rng.random() < 0.05:
                a += rng.choice([-1, 1]) * rng.uniform(0.4, 1.0)
            pts.append((pts[-1][0] + np.cos(a) * 12, pts[-1][1] + np.sin(a) * 12))
        v = int(rng.uniform(90, 255))
        w = max(1, int(round(rng.uniform(0.6, 1.6) * width)))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                d.line([((p[0] + ox) * 2, (p[1] + oy) * 2) for p in pts], fill=v, width=w)
    return np.asarray(im.resize((n, n), Image.LANCZOS), np.float32) / 255.0


def make_ice(rng):
    """clear lake ice: black water below, white cracks with depth, strings of bubbles, scuffed top (tile 9 m)"""
    n = S
    big = crack_lines(rng, n, 9, 1500, 0.10, 5)
    mid = crack_lines(rng, n, 34, 620, 0.16, 2.6)
    fine = crack_lines(rng, n, 130, 260, 0.22, 1.2)
    # a crack is a sheet going down: beside the bright line a wide pale veil on one side
    veil = ndimage.shift(ndimage.gaussian_filter(big, 7, mode="wrap"), (6, 4), mode="wrap") * 1.5
    veil += ndimage.shift(ndimage.gaussian_filter(mid, 3, mode="wrap"), (2, 3), mode="wrap") * 0.7
    cloud = unit(fractal(rng, n, 1.9, 1, 60))
    bub = np.zeros((n, n), np.float32)
    for _ in range(260):
        x, y, r = rng.integers(0, n), rng.integers(0, n), rng.uniform(1.0, 5.0)
        if cloud[y, x] < 0.55:
            continue
        s = int(r * 2 + 3)
        q, p = np.mgrid[-s:s + 1, -s:s + 1]
        m = np.clip(r - np.hypot(p, q) + 0.5, 0, 1) * rng.uniform(0.25, 0.8)
        np.maximum.at(bub, ((y + q) % n, (x + p) % n), m)
    white = np.clip(big * 0.95 + mid * 0.75 + fine * 0.38 + veil * 0.5 + bub * 0.5 + cloud ** 3 * 0.14, 0, 1)
    dark = np.array([0.055, 0.125, 0.155]) * (0.75 + 0.6 * cloud[..., None])
    a = dark * (1 - white[..., None]) + np.array([0.70, 0.80, 0.84]) * white[..., None]
    scuff = unit(fractal(rng, n, 1.0, 6, 300))
    h = -(big * 1.6 + mid * 0.8) + 0.12 * fractal(rng, n, 1.5, 3, 80)
    rough = 0.10 + 0.22 * scuff ** 2 + 0.35 * np.clip(big + mid * 0.6, 0, 1)
    return np.sqrt(np.clip(a, 0, 1)), normal_of(ndimage.gaussian_filter(h, 0.8, mode="wrap"), 0.9), rough, unit(-white + 0.3 * cloud)


def make_turf(rng):
    """short mown grass from above (tile 1.5 m): some 60,000 blades of 2 to 5 cm, clover between them"""
    from PIL import ImageDraw
    n, k = S, 2
    im = Image.new("RGB", (n * k, n * k), (30, 26, 18))
    hi = Image.new("L", (n * k, n * k), 0)
    d, dh = ImageDraw.Draw(im), ImageDraw.Draw(hi)
    thin = unit(fractal(rng, n, 1.6, 3, 60))
    tone = unit(fractal(rng, n, 1.5, 2, 60))
    for j in range(62000):
        x, y = rng.random(2) * n
        t = j / 62000  # later ones lie on top
        if thin[int(y), int(x)] < 0.22 and rng.random() < 0.7:
            continue
        a, l = rng.random() * 2 * np.pi, rng.uniform(9, 30)
        b = a + rng.normal(0, 0.5)
        dead = rng.random() < 0.10
        v = (0.30 + 0.62 * t) * rng.uniform(0.78, 1.18) * (0.86 + 0.28 * tone[int(y), int(x)])
        c = np.array([168, 150, 98] if dead else [112 + 26 * rng.random(), 134 + 16 * rng.random(), 62]) * v
        p = [(x, y), (x + np.cos(a) * l * 0.5, y + np.sin(a) * l * 0.5)]
        p.append((p[1][0] + np.cos(b) * l * 0.5, p[1][1] + np.sin(b) * l * 0.5))
        for ox in ((0, -n) if max(q[0] for q in p) > n else (0, n) if min(q[0] for q in p) < 0 else (0,)):
            for oy in ((0, -n) if max(q[1] for q in p) > n else (0, n) if min(q[1] for q in p) < 0 else (0,)):
                q = [((u + ox) * k, (w + oy) * k) for u, w in p]
                w = 5 if rng.random() < 0.4 else 4
                d.line(q, fill=tuple(int(u) for u in np.clip(c, 0, 255)), width=w)
                dh.line(q, fill=int(60 + 190 * t), width=w)
    a = np.asarray(im.resize((n, n), Image.LANCZOS), np.float32) / 255
    h = ndimage.gaussian_filter(np.asarray(hi.resize((n, n), Image.LANCZOS), np.float32) / 255, 0.6, mode="wrap")
    g = a.mean(-1, keepdims=True)  # (the biome gives the colour: only a hint of it here)
    a = g + (a - g) * 0.32
    return a, normal_of(h, 2.2), np.full_like(h, 0.92), unit(h)


def trees(rng, spacing, kind):
    """the roof of a wood from above (tile 64 m): heights and colours of single crowns"""
    n = S
    m = int(64 / spacing)
    h = np.zeros((n, n), np.float32)
    tint = np.zeros((n, n), np.float32)
    px = n / 64.0
    lumps = fractal(rng, n, 1.0, 20, 200)
    big = unit(fractal(rng, n, 2.0, 1, 8))
    for i in range(m):
        for k in range(m):
            x = (i + 0.5 * (k % 2) + rng.uniform(0.0, 0.8)) * spacing * px
            y = (k + rng.uniform(0.0, 0.8)) * spacing * px
            r = spacing * px * rng.uniform(0.62, 1.05)
            top = rng.uniform(0.55, 1.0) * (0.8 + 0.4 * big[int(y) % n, int(x) % n])
            s = int(r * 1.2)
            q, p = np.mgrid[-s:s + 1, -s:s + 1]
            yy, xx = (int(y) + q) % n, (int(x) + p) % n
            rr = np.hypot(p, q) / r * (1 + 0.16 * lumps[yy, xx])
            if kind == "spruce":
                ang = np.arctan2(q, p)
                rr = rr * (1 + 0.10 * np.sin(ang * 7 + rng.uniform(0, 6)))
                prof = top * np.clip(1 - rr * 0.92, 0, 1)
            else:
                prof = top * np.sqrt(np.clip(1 - rr * rr, 0, 1)) * 0.75 + 0.05 * (rr < 1)
            prof = prof.astype(np.float32)
            up = prof > h[yy, xx]
            h[yy[up], xx[up]] = prof[up]
            tint[yy[up], xx[up]] = rng.uniform(-1, 1)
    h = h + 0.035 * lumps * (h > 0.02)
    return np.clip(h, 0, 1.2), tint, lumps


def make_spruce(rng):
    h, tint, lumps = trees(rng, 4.2, "spruce")
    lit = 0.08 + 1.1 * unit(h, 2, 99.5) ** 1.2
    a = np.array([0.105, 0.150, 0.075]) * lit[..., None] * (1 + 0.22 * tint[..., None]) * (1 + 0.10 * lumps[..., None])
    a = a * (1 + tint[..., None] * np.array([0.10, 0.0, -0.05]))
    return np.sqrt(np.clip(a, 0, 1)), normal_of(h * 60, 0.32), np.full_like(h, 0.9), unit(h)


def make_crowns(rng):
    h, tint, lumps = trees(rng, 7.0, "round")
    leaf = fractal(rng, S, 0.5, 60, 420)
    lit = 0.08 + 1.05 * unit(h, 2, 99.5) ** 1.1
    a = np.array([0.20, 0.22, 0.09]) * lit[..., None] * (1 + 0.16 * lumps[..., None] + 0.12 * leaf[..., None])
    a = a * (1 + tint[..., None] * np.array([0.32, 0.10, -0.12]))
    return np.sqrt(np.clip(a, 0, 1)), normal_of(h * 60 + leaf * 0.6, 0.30), np.full_like(h, 0.85), unit(h)


def make_noise(rng):
    n = 512
    lumps = fractal(rng, n, 1.75, 3, 160)
    nm = normal_of(lumps * 6.0, 0.5)
    return np.stack([nm[..., 0], nm[..., 1], unit(fractal(rng, n, 1.7, 1, 90), 0.5, 99.5), unit(fractal(rng, n, 1.3, 5, 200), 0.5, 99.5)], -1)


def make_woods(rng):
    """trees from the side, the ones behind darker; the edges of a piece run out in smaller trees"""
    w, h, k = 512, 256, 2  # drawn at twice the size
    out = np.zeros((4 * h // k, 4 * w // k, 4), np.float32)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    m = 56.0 / w
    X, Y = xx * m, (h - 0.5 - yy) * m
    for c in range(16):
        spruce = c < 8
        pic = np.zeros((h, w, 4), np.float32)
        lum = fractal(rng, 512, 0.6, 24, 250)[:h, :w]
        big = fractal(rng, 512, 1.2, 6, 60)[:h, :w]
        n = 30 if spruce else 17
        for j in range(n):
            back = 1 - j / (n - 1)  # 1 = furthest
            x0 = rng.uniform(4, 52) if spruce else rng.uniform(7, 49)
            rim = np.clip(min(x0, 56 - x0) / 13.0, 0.3, 1)
            H = rng.uniform(14, 25) * (0.45 + 0.55 * rim) * (0.84 + 0.2 * back)
            tone = rng.uniform(-0.12, 0.12)
            if spruce:
                R = H * rng.uniform(0.14, 0.20) + 0.4
                t = np.clip((H - Y) / H, 0, 1)
                lay = 0.5 + 0.5 * np.sin(t * H * 5.2 + big * 1.6 + rng.uniform(0, 6))
                wide_ = R * t ** 0.9 * (0.62 + 0.30 * lay + 0.22 * lum) + 0.05
                u = (X - x0) / wide_
                on = (np.abs(u) < 1) & (Y < H)
                shade = (0.40 + 0.62 * (1 - t) ** 0.8 + 0.20 * lay) * (0.80 + 0.13 * lum)
                gx, gy = np.clip(u, -1, 1) * 0.85, np.full_like(u, 0.35) + 0.3 * lay
            else:
                R = H * rng.uniform(0.24, 0.33)
                cy = H - R * 1.15
                u = (X - x0) / R
                v = (Y - cy) / (R * 1.15)
                v = np.where(v < 0, v * 0.42, v)
                r = np.hypot(u, v) + 0.13 * big + 0.05 * lum
                on = r < 1
                on |= (np.abs(X - x0) < 0.32) & (Y < cy)
                shade = (0.62 + 0.42 * np.clip(v, -1, 1) + 0.16 * big) * (0.84 + 0.16 * lum)
                gx, gy = np.clip(u, -1, 1) * 0.8, np.clip(v * 0.8 + 0.25, -0.2, 1)
            shade = shade * (1 - 0.42 * back) * np.clip(0.55 + 0.45 * Y / (H * 0.5), 0.5, 1) + tone * 0.6
            for q, a in enumerate((shade, gx * 0.5 + 0.5, gy * 0.5 + 0.5, np.ones_like(shade))):
                pic[..., q] = np.where(on, a, pic[..., q])
        a = pic[..., 3:4]
        # colour outside: the mean, so that the smaller pictures don't darken
        mean = (pic[..., :3] * a).sum((0, 1)) / a.sum()
        pic[..., :3] = np.where(a > 0, pic[..., :3], mean)
        pic = np.clip(pic, 0, 1).reshape(h // k, k, w // k, k, 4).mean((1, 3))
        y, x = c // 4 * h // k, c % 4 * w // k
        out[y:y + h // k, x:x + w // k] = pic
    return out


def sheet(pics, n):
    rows = (len(pics) + 1) // 2
    out = np.zeros((rows * n, 2 * n, pics[0].shape[-1]), np.float32)
    for i, p in enumerate(pics):
        out[i // 2 * n:(i // 2 + 1) * n, i % 2 * n:(i % 2 + 1) * n] = p
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype("u1"))


def imp(path, kind, rows):
    if kind == "dxt":
        head, tail = "texture\"\ntype=\"CompressedTexture2D", "process/fix_alpha_border=false\ndetect_3d/compress_to=0\n"
    elif kind == "array":
        head, tail = "2d_array_texture\"\ntype=\"CompressedTexture2DArray", "slices/horizontal=2\nslices/vertical=%d\n" % rows
    else:
        head, tail = "texture\"\ntype=\"CompressedTexture2D", "process/fix_alpha_border=false\ndetect_3d/compress_to=0\n"
    open(path + ".import", "w").write('[remap]\n\nimporter="%s"\n\n[deps]\n\nsource_file="res://%s"\n\n[params]\n\ncompress/mode=%d\ncompress/high_quality=false\n'
                                      'compress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/normal_map=2\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\n%s'
                                      % (head, os.path.relpath(path, ROOT), 0 if kind == "plain" else 2, tail))


def woods():
    Image.fromarray((np.clip(make_woods(np.random.default_rng(12)), 0, 1) * 255 + 0.5).astype("u1"), "RGBA").save(OUT + "/woods.png", optimize=True)
    imp(OUT + "/woods.png", "dxt", 1)


def main():
    os.makedirs(OUT, exist_ok=True)
    woods()
    if "woods" in sys.argv:
        return
    A, N = [], []
    for k, (name, src, low, con, sat) in enumerate(LAYERS):
        rng = np.random.default_rng(100 + k)
        if src.startswith("make:"):
            a, nm, rough, h = globals()["make_" + src[5:]](rng)
        else:
            a, nm, arm, h = photo(src)
            h = unit(h if h.ndim == 2 else h[..., 0])
            g = a.mean(-1, keepdims=True)
            a = even(g + (a - g) * sat, low)
            a = (a - a.mean((0, 1))) * con + a.mean((0, 1))
            a = a * (0.62 + 0.38 * arm[..., 0:1])
            rough = arm[..., 1]
        a = np.clip(a, 0, 1)
        lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).mean((0, 1))
        A.append(a)
        d = np.stack([rough, nm[..., 1], h, nm[..., 0]], -1)
        N.append(np.asarray(Image.fromarray((np.clip(d, 0, 1) * 255).astype("u1"), "RGBA").resize((D, D), Image.BOX), np.float32) / 255.0)
        print("%2d %-7s Vector3(%.4f, %.4f, %.4f)  rough %.2f" % (k, name, *lin, rough.mean()), flush=True)
    rows = (len(LAYERS) + 1) // 2
    sheet(A, S).save(OUT + "/albedo.jpg", quality=93, subsampling=0)
    sheet(N, D).save(OUT + "/detail.png", optimize=True)
    imp(OUT + "/albedo.jpg", "array", rows)
    imp(OUT + "/detail.png", "array", rows)
    Image.fromarray((np.clip(make_noise(np.random.default_rng(9)), 0, 1) * 255).astype("u1")).save(OUT + "/noise.png", optimize=True)
    imp(OUT + "/noise.png", "plain", 1)
    for f in ("albedo.jpg", "detail.png", "noise.png"):
        print(f, os.path.getsize(OUT + "/" + f) // 1024, "KB")
    if "preview" in sys.argv:
        w = Image.new("RGB", (4 * 256, 2 * 4 * 256))
        for i, a in enumerate(A):
            im = Image.fromarray((a * 255).astype("u1"))
            t = Image.new("RGB", (512, 512))
            for x in (0, 256):
                for y in (0, 256):
                    t.paste(im.resize((256, 256), Image.LANCZOS), (x, y))
            w.paste(t.resize((256, 256), Image.LANCZOS), (i % 4 * 256, i // 4 * 256))
            nn = N[i]
            z = np.stack([nn[..., 3], nn[..., 1], nn[..., 2]], -1)
            w.paste(Image.fromarray((z * 255).astype("u1")).resize((256, 256)), (i % 4 * 256, 1024 + i // 4 * 256))
        w.save(TMP + "/preview.png")


if __name__ == "__main__":
    main()

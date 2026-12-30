"""textures.py (v8.2): the materials of everything people built in the wild lands: one texture array, so that a whole house is one surface.
   /opt/bpyenv/bin/python tools/real/wild_places/textures.py [folder for the downloads]      (from the project's root)
Writes assets/real/tex/tr_wildplaces/: albedo.jpg and nr.jpg, 6 x 6 layers of 512 px (nr: R, G = normal, B = roughness), and cut.png
(railings, wire, tape, fronds: alpha, 8 strips). The layers' names and numbers are in wkit.py (LAYERS).
Photos: Poly Haven (CC0), assets/real/CREDITS.places.md; the rest is drawn here."""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

sys.path.insert(0, 'tools/site')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from polyhaven import api, get  # noqa: E402
from wkit import LAYERS, SIGNS  # noqa: E402

N = 512
SRC = sys.argv[1] if len(sys.argv) > 1 else '/tmp/places/src'
OUT = 'assets/real/tex/tr_wildplaces/'
os.makedirs(SRC, exist_ok=True)
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)
random.seed(11)
A, NR = {}, {}


def photo(i):
    r = []
    for key, n in (('Diffuse', 'albedo'), ('nor_gl', 'normal'), ('arm', 'arm')):
        p = '%s/%s_%s.jpg' % (SRC, i, n)
        if not os.path.exists(p):
            f = api('files/' + i)
            if key not in f:
                key = 'Rough'
            open(p, 'wb').write(get(f[key]['1k']['jpg']['url']))
        r.append(np.asarray(Image.open(p).convert('RGB').resize((1024, 1024)), dtype=np.float32) / 255)
    return r[0], r[1], r[2][..., 1]


def small(a):
    return np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((N, N), Image.LANCZOS), dtype=np.float32) / 255


def tone(a, mean, sat=1.0, contrast=1.0, even=0.0):
    """brought to a mean brightness (sRGB), its colour and contrast calmed; even: large light and dark patches taken out"""
    if even:
        low = nd.gaussian_filter(a.mean(2), 90, mode='wrap')
        a = a * (1 - even + even * low.mean() / np.maximum(low, 0.02))[..., None]
    g = a.mean(2, keepdims=True)
    a = g + (a - g) * sat
    m = a.mean((0, 1), keepdims=True)
    k = mean / m.mean()
    return np.clip((m + (a - m) * contrast) * k, 0, 1)


def noise(size=N, octaves=5, first=4):
    o = np.zeros((size, size))
    amp = 1.0
    for k in range(octaves):
        n = first * 2 ** k
        if n > size:
            break
        g = np.pad(rng.random((n, n)), ((2, 2), (2, 2)), mode='wrap')
        z = nd.zoom(g, size / n, order=3, mode='grid-wrap', grid_mode=True)
        c = int(2 * size / n)
        o += amp * z[c:c + size, c:c + size]
        amp *= 0.5
    return (o - o.min()) / (o.max() - o.min())


def from_height(h, strength=2.0):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def rgb(c, s=1.0):
    return np.ones((N, N, 3)) * np.array(c) * s


def put(name, al, nm, ro):
    A[name] = np.clip(al, 0, 1)
    ro = ro if isinstance(ro, np.ndarray) else np.full((N, N), ro)
    NR[name] = np.dstack([np.clip(nm[..., 0], 0, 1), np.clip(nm[..., 1], 0, 1), np.clip(ro, 0.13, 1)])


def shot(name, i, mean, sat=1.0, contrast=1.0, rough=1.0, cut=None, even=0.0, turn=False, tint=None):
    a, n, r = photo(i)
    if cut:
        y0, y1, x0, x1 = cut
        a, n, r = a[y0:y1, x0:x1], n[y0:y1, x0:x1], r[y0:y1, x0:x1]
    a, n, r = small(a), small(n), small(np.dstack([r] * 3))[..., 0]
    if turn:
        a, r = np.rot90(a), np.rot90(r)
        n = np.rot90(n)
        n = np.dstack([1 - n[..., 1], n[..., 0], n[..., 2]])
    a = tone(a, mean, sat, contrast, even)
    if tint:
        a = np.clip(a * np.array(tint), 0, 1)
    put(name, a, n, r * rough)


# wood
shot('boards', 'wooden_planks', 0.60, 0.8, 1.35)
shot('oldwood', 'weathered_planks', 0.44, 0.75, 1.25)
shot('siding', 'brown_planks_05', 0.70, 0.35, 1.1)
shot('vboard', 'brown_planks_03', 0.55, 0.4, 1.2)
shot('beam', 'rough_wood', 0.55, 0.7, 1.1, turn=True)
shot('logwall', 'beam_wall_01', 0.52, 0.45, 1.05)
shot('door', 'wooden_gate', 0.40, 0.75, 1.1, cut=(40, 980, 20, 1004))
shot('bark', 'pine_bark', 0.36, 0.75, 1.1)
# walls
shot('plaster', 'painted_plaster_wall', 0.80, 0.1, 1.6)
shot('oldplaster', 'plaster_stone_wall_01', 0.72, 0.45, 1.1)
shot('mudbrick', 'clay_block_wall', 0.54, 0.5, 1.2)
shot('rubble', 'castle_wall_varriation', 0.52, 0.55, 1.0)
shot('fieldstone', 'stone_wall', 0.56, 0.5, 1.05)
shot('blocks', 'old_stone_wall', 0.55, 0.7, 1.1)
shot('drystone', 'rock_wall_10', 0.46, 0.35, 1.0)
shot('ashlar', 'large_sandstone_blocks', 0.48, 0.55, 0.9, cut=(210, 790, 0, 1024), even=0.4)
shot('concrete', 'concrete_wall_008', 0.68, 0.3, 1.5)
# roofs
shot('slate', 'roof_slates_02', 0.42, 0.4, 1.1)
shot('tiles', 'roof_07', 0.42, 0.95, 1.05)
shot('slabs', 'grey_roof_tiles', 0.42, 0.6, 1.1)
shot('iron', 'worn_corrugated_iron', 0.58, 0.55, 1.1)
shot('rustiron', 'rusty_corrugated_iron', 0.30, 0.55, 1.2)
shot('thatch', 'reed_roof_04', 0.50, 0.75, 1.1, cut=(120, 1000, 0, 880))
shot('palm', 'thatch_roof_angled', 0.42, 0.6, 1.5, tint=(1.12, 1.0, 0.78))
# metal, rock, cloth
shot('rust', 'rusty_metal_04', 0.34, 0.8, 1.0)
shot('paint', 'green_metal_rust', 0.80, 0.12, 1.3)
NR['paint'][..., 2] = 0.34 + 0.25 * (1 - A['paint'].mean(2))
shot('rock', 'rock_08', 0.52, 0.45, 1.15)
shot('redrock', 'cliff_side', 0.45, 0.85, 1.0)
shot('canvas', 'hessian_230', 0.74, 0.12, 0.7)
w = noise(first=5, octaves=5)
fine = rng.random((N, N))
put('snow', rgb([0.86, 0.89, 0.94]) * (0.96 + 0.05 * w + 0.03 * (nd.gaussian_filter(fine, 1, mode='wrap') - 0.5) * 6)[..., None], from_height(w * 6 + nd.gaussian_filter(fine, 1.2, mode='wrap') * 1.2, 0.7), 0.62)


# the ends of split logs, stacked: 1.6 m a tile
def log_ends(n, size, split):
    im = np.zeros((size, size, 3)) + np.array([0.055, 0.042, 0.030])
    h = np.zeros((size, size))
    pts = []
    for it in range(26000):
        t = 1 - min(it / 16000, 1)
        r = (0.020 + 0.034 * t * rng.random() + 0.012 * t) if split else (0.035 + 0.055 * t + 0.03 * t * rng.random())
        x, y = rng.random(2)
        if all(math.hypot((x - a + 0.5) % 1 - 0.5, (y - b + 0.5) % 1 - 0.5) > (r + c) * 0.90 for a, b, c in pts):
            pts.append((x, y, r))
    yy, xx = np.mgrid[0:size, 0:size] / size
    for x, y, r in pts:
        dx, dy = (xx - x + 0.5) % 1 - 0.5, (yy - y + 0.5) % 1 - 0.5
        a = rng.uniform(0, 6.3)
        d = np.hypot(dx, dy)
        t = np.arctan2(dy, dx)
        rr = r * (1 + 0.05 * np.sin(3 * t + a) + 0.03 * np.sin(5 * t + 2 * a))
        m = d < rr
        cut = np.zeros_like(m)
        if split and rng.random() < 0.45:    # a wedge: half or quarter of a log
            u = dx * np.cos(a) + dy * np.sin(a)
            v = -dx * np.sin(a) + dy * np.cos(a)
            cut = u < -rng.uniform(0.1, 0.6) * r
        ring = 0.93 + 0.07 * np.sin(d / r * 34 + 0.8 * np.sin(2 * t + a))
        base = np.array([[0.74, 0.55, 0.34], [0.66, 0.47, 0.28], [0.60, 0.46, 0.33], [0.52, 0.42, 0.33]][int(rng.integers(4))]) * rng.uniform(0.8, 1.05)
        crack = np.exp(-(np.abs(np.sin(t * 0.5 + a)) * d / r * 9) ** 2) * 0.35
        c = base * (ring * (1 - 0.18 * (d / r) ** 2) - crack)[..., None]
        c = np.where((d > rr * 0.90)[..., None], np.array([0.17, 0.12, 0.085]), c)
        m &= ~cut
        im[m] = c[m]
        h[m] = (1.0 - 0.35 * (d / r) ** 4 + rng.uniform(-0.2, 0.2))[m]
    return im, h


a, h = log_ends(1, 768, True)
put('firewood', small(a), from_height(small(np.dstack([nd.gaussian_filter(np.clip(h, 0, 1), 1)] * 3))[..., 0], 2.4), 0.9)
a, h = log_ends(1, 768, False)
put('logends', small(a), from_height(small(np.dstack([nd.gaussian_filter(np.clip(h, 0, 1), 1)] * 3))[..., 0], 2.4), 0.9)
# grime: soft patches in R, rain streaks in G, fine grain in B
w = noise(first=3, octaves=6)
st = nd.gaussian_filter(rng.random((N, N)), (45, 1.5), mode='wrap')
st = (st - st.min()) / (st.max() - st.min())
put('grime', np.dstack([w, st, noise(first=16)]), rgb([0.5, 0.5, 1]), 1.0)


# windows: 2 x 2 frames, light grey (the corners' tint paints them), black panes: the shader puts rooms behind them
def panes(al, hh, ro, x0, y0, cols, rows, fr, bar):
    S = 512
    al[y0:y0 + S, x0:x0 + S] = 0.80
    hh[y0:y0 + S, x0:x0 + S] = 1.0
    ro[y0:y0 + S, x0:x0 + S] = 0.55
    mid = fr if cols[0] > 1 else 0
    leaf = (S - 2 * fr - (cols[0] - 1) * mid) / cols[0]
    for c in range(cols[0]):
        lx = x0 + fr + c * (leaf + mid)
        for i in range(cols[1]):
            w1 = (leaf - (cols[1] - 1) * bar) / cols[1]
            for j in range(rows):
                h1 = (S - 2 * fr - (rows - 1) * bar) / rows
                a0, b0 = int(lx + i * (w1 + bar)), int(y0 + fr + j * (h1 + bar))
                a1, b1 = int(lx + i * (w1 + bar) + w1), int(y0 + fr + j * (h1 + bar) + h1)
                al[b0:b1, a0:a1] = 0.02
                hh[b0:b1, a0:a1] = 0.0
                ro[b0:b1, a0:a1] = 0.05


al, hh, ro = np.zeros((1024, 1024, 3)), np.zeros((1024, 1024)), np.zeros((1024, 1024))
panes(al, hh, ro, 0, 0, (2, 1), 3, 34, 14)
panes(al, hh, ro, 512, 0, (1, 2), 2, 40, 16)
panes(al, hh, ro, 0, 512, (1, 3), 4, 32, 12)
panes(al, hh, ro, 512, 512, (2, 1), 1, 44, 0)
put('win', small(al), from_height(small(np.dstack([nd.gaussian_filter(hh, 1.0)] * 3))[..., 0], 1.6), small(np.dstack([ro] * 3))[..., 0])
NR['win'][..., 2] = np.minimum(NR['win'][..., 2], small(np.dstack([ro] * 3))[..., 0])
NR['win'][..., 2] = np.where(small(np.dstack([ro] * 3))[..., 0] < 0.2, 0.04, NR['win'][..., 2])

# signs: 2 x 8 plates (4 : 1), the clock's face takes two
im = Image.new('RGB', (1024, 1024), (200, 196, 186))
d = ImageDraw.Draw(im)
SERIF, SANS = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf', '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
for name, (k, text, bg, fg, font) in SIGNS.items():
    x, y = (k % 2) * 512, (k // 2) * 128
    if name == 'clock':
        d.rectangle((x, y, x + 512, y + 256), fill=(206, 200, 184))
        d.ellipse((x + 8, y + 8, x + 248, y + 248), fill=(236, 232, 218), outline=(40, 36, 30), width=10)
        f = ImageFont.truetype(SERIF, 30)
        for i, t in enumerate(['XII', 'I', 'II', 'III', 'IIII', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI']):
            q = math.radians(i * 30 - 90)
            d.text((x + 128 + math.cos(q) * 90, y + 128 + math.sin(q) * 90), t, fill=(30, 28, 26), font=f, anchor='mm')
        for q, l, ww in ((math.radians(30 * 10.2 - 90), 52, 9), (math.radians(12 * 6 - 90), 80, 6)):
            d.line((x + 128, y + 128, x + 128 + math.cos(q) * l, y + 128 + math.sin(q) * l), fill=(25, 22, 20), width=ww)
        d.rectangle((x + 256, y, x + 512, y + 256), fill=(150, 20, 24))
        d.rectangle((x + 256, y + 100, x + 512, y + 156), fill=(236, 236, 230))
        continue
    d.rectangle((x, y, x + 512, y + 128), fill=bg)
    d.rectangle((x + 6, y + 6, x + 505, y + 121), outline=fg, width=4)
    size = 84
    while ImageFont.truetype(SERIF if font else SANS, size).getlength(text) > 450:
        size -= 2
    d.text((x + 256, y + 64), text, fill=fg, font=ImageFont.truetype(SERIF if font else SANS, size), anchor='mm')
a = np.asarray(im.resize((N, N), Image.LANCZOS), dtype=np.float32) / 255
put('signs', a * (0.80 + 0.22 * noise(first=6)[..., None]), rgb([0.5, 0.5, 1]), 0.55)



def adobe():
    """earth and straw, smoothed by hand: 2.4 m a tile"""
    global rng
    keep, rng = rng, np.random.default_rng(21)
    r = random.Random(21)
    low, mid, grain = noise(first=3, octaves=4), noise(first=8, octaves=5), rng.random((N, N))
    sweeps = np.zeros((N, N))
    for a in range(6):                                      # the hands' strokes, a few directions, in patches
        t = nd.gaussian_filter1d(rng.random((N, N)), 1.6, axis=0, mode='wrap')
        t = nd.gaussian_filter1d(t, 26, axis=1, mode='wrap')
        t = (t - t.mean()) / t.std()
        t = nd.shift(nd.rotate(np.tile(t, (2, 2)), a * 30 + r.uniform(-9, 9), reshape=False, order=1, mode='wrap'), 0)[N // 2:N // 2 + N, N // 2:N // 2 + N]
        sweeps += t * np.clip(noise(first=4, octaves=2) * 3 - 1.4, 0, 1)
    S = 2 * N
    im = Image.new('L', (S, S), 128)
    d = ImageDraw.Draw(im)
    for i in range(2600):                                   # straw, some of it only its hollow
        x, y, a, l = r.uniform(0, S), r.uniform(0, S), r.uniform(0, math.pi), r.uniform(10, 34)
        c = r.choice([205, 185, 170, 92, 75])
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                if -50 < x + ox < S + 50 and -50 < y + oy < S + 50:
                    d.line((x + ox, y + oy, x + ox + math.cos(a) * l, y + oy + math.sin(a) * l), fill=c, width=2)
    straw = np.asarray(im.resize((N, N), Image.LANCZOS), dtype=np.float32) / 128 - 1
    cr = np.abs(noise(first=5, octaves=4) - 0.5)            # fine cracks where it has dried
    crack = np.clip(1 - cr / 0.006, 0, 1) * np.clip(noise(first=3, octaves=2) * 4 - 2.2, 0, 1)
    v = 1 + 0.13 * (low - 0.5) + 0.10 * (mid - 0.5) + 0.020 * sweeps + 0.16 * straw + 0.05 * (grain - 0.5) - 0.30 * crack
    warm = (low - 0.5) * 0.05
    put('mud', np.dstack([0.665 * v + warm * 0.4, 0.618 * v, 0.572 * v - warm * 0.5]), from_height(low * 9 + mid * 4 + sweeps * 0.30 + straw * 0.5 + nd.gaussian_filter(grain, 1, mode='wrap') * 1.2 - crack * 0.9, 0.9), 0.94)
    rng = keep


adobe()
assert set(A) == set(LAYERS), set(A) ^ set(LAYERS)
cols = rows = 6
ga, gn = np.zeros((rows * N, cols * N, 3)), np.zeros((rows * N, cols * N, 3))
for n, i in LAYERS.items():
    x, y = (i % cols) * N, (i // cols) * N
    ga[y:y + N, x:x + N] = A[n]
    gn[y:y + N, x:x + N] = NR[n]
Image.fromarray((ga * 255 + 0.5).astype(np.uint8)).save(OUT + 'albedo.jpg', quality=93, subsampling=0)
Image.fromarray((gn * 255 + 0.5).astype(np.uint8)).save(OUT + 'nr.jpg', quality=94, subsampling=0)
for f in ('albedo', 'nr'):
    open(OUT + f + '.jpg.import', 'w').write('[remap]\n\nimporter="2d_array_texture"\ntype="CompressedTexture2DArray"\n\n[deps]\n\nsource_file="res://%s%s.jpg"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\ncompress/hdr_compression=1\ncompress/channel_pack=1\nmipmaps/generate=true\nmipmaps/limit=-1\nslices/horizontal=%d\nslices/vertical=%d\n' % (OUT, f, cols, rows))

# cut.png: 8 strips of 128 px, 1024 px long (drawn twice as large): 0 carved boards of a balcony, 1 plain wooden bars, 2 wire of a
# fence, 3 wire netting, 4 red and white tape, 5 fronds hanging from a roof, 6 lattice of steel, 7 ropes of a bridge
W2, H = 2048, 256
im = Image.new('RGBA', (W2, 8 * H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)


def wood(k, s=1.0):
    r = random.Random(k)
    f = s * r.uniform(0.82, 1.05)
    return (int(196 * f), int(176 * f), int(150 * f), 255)


for i in range(16):      # carved: a board every 0.16 m with a heart and a waist
    x = i * 128
    d.rectangle((x + 5, 0, x + 122, H), fill=wood(i))
    for s in (-1, 1):
        d.ellipse((x + 64 + s * 64 - 26, 96, x + 64 + s * 64 + 26, 176), fill=(0, 0, 0, 0))
    d.ellipse((x + 48, 40, x + 66, 60), fill=(0, 0, 0, 0))
    d.ellipse((x + 62, 40, x + 80, 60), fill=(0, 0, 0, 0))
    d.polygon([(x + 48, 53), (x + 80, 53), (x + 64, 78)], fill=(0, 0, 0, 0))
for i in range(32):
    x = i * 64
    d.rectangle((x + 20, H, x + 44, 2 * H), fill=wood(40 + i))
y = 2 * H
for v in (30, 92, 154, 216):
    d.rectangle((0, y + v, W2, y + v + 5), fill=(120, 118, 114, 255))
    for i in range(16):
        d.line((i * 128 + 60, y + v - 8, i * 128 + 68, y + v + 12), fill=(110, 105, 100, 255), width=4)
y = 3 * H
for i in range(-8, 72):
    d.line((i * 32, y, i * 32 + 256, y + 256), fill=(150, 152, 152, 255), width=5)
    d.line((i * 32 + 256, y, i * 32, y + 256), fill=(150, 152, 152, 255), width=5)
y = 4 * H
d.rectangle((0, y + 84, W2, y + 172), fill=(232, 232, 228, 255))
for i in range(16):
    d.polygon([(i * 128, y + 172), (i * 128 + 64, y + 172), (i * 128 + 108, y + 84), (i * 128 + 44, y + 84)], fill=(200, 24, 26, 255))
y = 5 * H
r = random.Random(5)
for i in range(900):
    x, l = r.uniform(0, W2), r.uniform(90, 250)
    f = r.uniform(0.55, 1.0)
    d.line((x, y, x + r.uniform(-26, 26), y + l), fill=(int(172 * f), int(146 * f), int(98 * f), 255), width=r.randint(4, 9))
d.rectangle((0, y, W2, y + 60), fill=(150, 126, 84, 255))
y = 6 * H
for v in (0, 234):
    d.rectangle((0, y + v, W2, y + v + 22), fill=(186, 188, 190, 255))
for i in range(8):
    d.line((i * 256, y + 240, i * 256 + 128, y + 16), fill=(186, 188, 190, 255), width=20)
    d.line((i * 256 + 128, y + 16, i * 256 + 256, y + 240), fill=(186, 188, 190, 255), width=20)
y = 7 * H
for v, ww in ((6, 22), (120, 10), (234, 18)):
    d.rectangle((0, y + v, W2, y + v + ww), fill=(176, 150, 108, 255))
for i in range(32):
    d.line((i * 64, y + 10, i * 64 + 64, y + 246), fill=(166, 140, 98, 255), width=8)
    d.line((i * 64 + 64, y + 10, i * 64, y + 246), fill=(150, 126, 88, 255), width=8)
a = np.asarray(im).astype(np.float32)
al = a[..., 3:] / 255
fill = np.zeros_like(a[..., :3])
for k in range(8):       # colour under the holes, or the mipmaps get dark edges
    s = slice(k * H, (k + 1) * H)
    fill[s] = (a[s][..., :3] * al[s]).sum((0, 1)) / max(al[s].sum(), 1)
a[..., :3] = a[..., :3] * al + fill * (1 - al)
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA').resize((1024, 1024), Image.LANCZOS).save(OUT + 'cut.png')
open(OUT + 'cut.png.import', 'w').write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://%scut.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=false\nmipmaps/generate=true\ndetect_3d/compress_to=0\n' % OUT)
print('written', OUT, sum(os.path.getsize(OUT + f) for f in os.listdir(OUT)) // 1024, 'KB')

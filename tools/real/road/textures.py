"""Makes the road's and trackside's own textures: python3 tools/real/road/textures.py [macro|trim|decals|banners|net|signs|all]
From Poly Haven photos (CC0: fetched into $SRC, default /tmp/road/src) and noise; writes assets/real/tex/tr_*/ with .import files.
  tr_road_macro  30 m of road, RGBA: R tone, old tyre marks and stains (aerial_asphalt_01), G rubber streaks (stretched along v),
                 B hairline cracks, A soft noise
  tr_trackside   the trim sheet of the trackside kit: strips that repeat along u (4 m), v from the top; see STRIPS
  tr_road_decals manhole covers, gratings, drains, cracks, oil (RGBA + normal), see DECALS
  tr_banners     invented sponsors for barriers and stands, 8 m a row
  tr_signs       road signs, street names, the LED boards over the line, the big screen's picture
  tr_fence       debris fence: 2 m x 2.8 m of wire mesh with cables (RGBA)"""
import os, sys, json, io, urllib.request
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy import ndimage as nd
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '../../site'))
from polyhaven import get, api, imp
SRC = os.environ.get('SRC', '/tmp/road/src'); OUT = 'assets/real/tex'
FONT = 'assets/fonts/BarlowCondensed-Bold.woff2'
rng = np.random.default_rng(7)

def photo(i, m='Diffuse', res='1k', size=None):
    p = f'{SRC}/{i}_{m}_{res}.jpg'
    if not os.path.exists(p):
        os.makedirs(SRC, exist_ok=True); open(p, 'wb').write(get(api('files/' + i)[m][res]['jpg']['url']))
    a = Image.open(p).convert('RGB')
    if size: a = a.resize(size, Image.LANCZOS)
    return np.asarray(a).astype(np.float32) / 255
def lum(a): return a @ np.array([.3, .59, .11], np.float32)
def flat(a, s):
    """without its large tones: ~1 on average"""
    return a / np.maximum(nd.gaussian_filter(a, s, mode='wrap'), 1e-3)
def noise(h, w, sy, sx, seed=0, octaves=4):
    """seamless noise 0..1; sy, sx: size of the blobs in px"""
    r = np.random.default_rng(seed); o = np.zeros((h, w), np.float32); a = 1.0
    for k in range(octaves):
        n = nd.gaussian_filter(r.standard_normal((h, w)).astype(np.float32), (max(sy / 2 ** k, .3), max(sx / 2 ** k, .3)), mode='wrap')
        o += a * n / n.std(); a *= .55
    o = (o - o.mean()) / o.std()
    return np.clip(.5 + o * .2, 0, 1)
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def normal(hgt, k):
    """normal map (OpenGL, +Y up) of a height field in px"""
    dx = (np.roll(hgt, -1, 1) - np.roll(hgt, 1, 1)) * .5 * k; dy = (np.roll(hgt, -1, 0) - np.roll(hgt, 1, 0)) * .5 * k
    n = np.stack([-dx, dy, np.ones_like(dx)], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5
def save(a, name, file, nrm=False, q=92):
    os.makedirs(f'{OUT}/{name}', exist_ok=True); p = f'{OUT}/{name}/{file}'
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)); im.save(p, quality=q) if p.endswith('jpg') else im.save(p, optimize=True)
    imp(p, nrm); print(p, im.size, os.path.getsize(p) // 1024, 'KB')

def macro():
    S = 1024; a = nd.gaussian_filter(lum(photo('aerial_asphalt_01', res='2k', size=(S, S))), 1.3, mode='wrap')
    r = np.clip(.5 + (a / nd.gaussian_filter(a, 160, mode='wrap') - 1) * 2.2, 0, 1)
    # streaks: long along v (the driving direction), of many widths
    g = np.zeros((S, S), np.float32)
    for k, (w, l) in enumerate(((1.2, 90), (2.5, 160), (6, 220), (14, 260))):
        n = nd.gaussian_filter(rng.standard_normal((S, S)).astype(np.float32), (l, w), mode='wrap'); g += n / n.std() * (.9, 1, .8, .6)[k]
    g = np.clip(.5 + g / g.std() * .2, 0, 1)
    # cracks: ridges of two noises, only here and there
    n1 = noise(S, S, 46, 46, 5, 5); n2 = noise(S, S, 60, 60, 9, 5)
    c = np.maximum(1 - np.abs(n1 - .5) * 95, 1 - np.abs(n2 - .5) * 130) * smooth(.55, .68, noise(S, S, 90, 90, 12, 2))
    save(np.dstack([r, g, np.clip(c, 0, 1), noise(S, S, 60, 60, 3, 6)]), 'tr_road_macro', 'map.png')

# name: (top, bottom) px of 2048; 512 px a metre
STRIPS = {'galv': (0, 256), 'paint': (256, 512), 'concrete': (512, 1024), 'rubber': (1024, 1280), 'belt': (1280, 1408), 'plastic': (1408, 1664), 'wood': (1664, 1792), 'fabric': (1792, 1920), 'plate': (1920, 2048)}
def trim():
    W = 2048; alb = np.zeros((W, W, 3), np.float32); hgt = np.zeros((W, W), np.float32); arm = np.zeros((W, W, 3), np.float32); arm[..., 0] = 1
    worn = flat(lum(photo('concrete_floor_worn_001', res='2k')), 60); worn = worn / worn.mean()
    layers = photo('concrete_layers_02', res='2k'); rough_l = photo('concrete_layers_02', 'Rough', '2k')[..., 0]; disp_l = photo('concrete_layers_02', 'Displacement', '2k')[..., 0]
    grime = noise(W, W, 40, 160, 21, 6); fine = noise(W, W, 2, 2, 22, 3); drip = nd.gaussian_filter1d(noise(W, W, 60, 3, 23, 4), 10, axis=0, mode='wrap')
    def put(n, a, h, r, m=0.):
        y0, y1 = STRIPS[n]; s = slice(y0, y1); f = lambda v: v[s] if np.ndim(v) >= 2 and v.shape[0] == W else v
        a = f(a); alb[s] = a if np.ndim(a) == 3 else np.dstack([a] * 3); hgt[s] = f(h); arm[s, :, 1] = f(r); arm[s, :, 2] = f(m)
    # galvanised steel: spangle, dull patches, streaks of dirt, a touch of rust
    sp = noise(W, W, 7, 7, 31, 1); sp = np.round(sp * 9) / 9
    g = .60 + (sp - .5) * .10 + (grime - .5) * .22 + (worn - 1) * .5 - np.clip(drip - .66, 0, 1) * .5
    rust = smooth(.92, 1.0, noise(W, W, 6, 5, 33, 5)) * .35
    ga = np.dstack([g * 1.0, g * 1.005, g * 1.02]); ga = ga * (1 - rust[..., None]) + np.array([.34, .19, .10], np.float32) * rust[..., None] * (.7 + fine[..., None] * .6)
    put('galv', ga, worn * .8, np.clip(.60 + (grime - .5) * .35 + (sp - .5) * .12 + rust * .4, .35, 1), np.clip(.50 - rust - np.clip(grime - .55, 0, 1) * .8, 0, 1))
    # paint on steel or plastic: near white (tinted by the mesh), scuffs, chips down to primer
    chip = smooth(.97, 1.0, noise(W, W, 3, 4, 41, 4)) * .6
    p = .90 + (grime - .5) * .10 + (worn - 1) * .30 - np.clip(drip - .80, 0, 1) * .35
    put('paint', np.dstack([p, p, p * .99]) * (1 - chip[..., None]) + np.array([.30, .27, .25], np.float32) * chip[..., None], worn * .7 - chip * 1.6, np.clip(.42 + (grime - .5) * .3 + chip * .3, .2, 1))
    # concrete with formwork marks and pores
    c = layers * 1.12; c = c / np.maximum(nd.gaussian_filter(lum(c), 200, mode='wrap'), .01)[..., None] * .50
    put('concrete', np.clip(c - np.clip(drip - .72, 0, 1)[..., None] * .5, 0, 1), disp_l * 14, np.clip(rough_l * 1.05, .5, 1))
    # rubber: near black, grey with dust and scuffs
    r = .055 + (grime - .5) * .05 + np.clip(worn - 1, 0, 1) * .30 + np.clip(fine - .6, 0, 1) * .12
    put('rubber', np.dstack([r * 1.03, r, r * .98]), worn * 1.2 + fine * .4, np.clip(.78 - (grime - .5) * .3, .4, 1))
    b = .075 + (grime - .5) * .07 + np.clip(worn - 1.02, 0, 1) * .7 + .012 * np.sin(np.arange(W) / 4 * np.pi)[None, :] * np.ones((W, 1))
    put('belt', np.dstack([b * 1.03, b, b * .97]).astype(np.float32), worn * 1.0 + .5 * np.sin(np.arange(W) / 4 * np.pi)[None, :] * np.ones((W, 1)), np.clip(.7 - (grime - .5) * .3, .4, 1))
    q = .88 + (grime - .5) * .16 + (worn - 1) * .55 + (fine - .5) * .05 - np.clip(drip - .75, 0, 1) * .4
    put('plastic', np.dstack([q, q, q * .985]), worn * .5 + fine * .8, np.clip(.55 + (grime - .5) * .3 + (fine - .5) * .1, .3, 1))
    gr = noise(W, W, 1.5, 120, 51, 5); w = .62 + (gr - .5) * .5 + (grime - .5) * .2
    wa = np.dstack([w * .86, w * .70, w * .50]); wa *= (1 - .75 * ((np.arange(W) % 1024) < 3))[None, :, None]
    put('wood', wa.astype(np.float32), gr * 2, np.clip(.72 + (gr - .5) * .3, .4, 1))
    wv = .5 + .25 * np.sin(np.arange(W) * np.pi / 2.0)[None, :] + .25 * np.sin(np.arange(W) * np.pi / 2.0)[:, None]
    folds = noise(W, W, 40, 14, 61, 3); fb = .86 + (folds - .5) * .10 + (grime - .5) * .10 + (wv - .5) * .05
    put('fabric', np.dstack([fb, fb, fb]).astype(np.float32), folds * 14 + wv * .3, .82)
    pl = photo('metal_plate', res='1k', size=(512, 512)); pn = lum(photo('metal_plate', 'Displacement', '1k', (512, 512))); y0, y1 = STRIPS['plate']
    L = np.tile(pn, (4, 4)); lo = flat(lum(pl), 40); L2 = np.tile(lo, (4, 4)); d = .30 * L2 * (1 + (L - .4) * .6) + (grime - .5) * .1
    put('plate', np.dstack([d, d, d * 1.02]).astype(np.float32), L * 10, np.clip(.55 - (L - .5) * .4 + (grime - .5) * .3, .2, 1), .75)
    n = np.zeros((W, W, 3), np.float32)
    for y0, y1 in STRIPS.values(): n[y0:y1] = normal(hgt[y0:y1], .55)
    save(alb, 'tr_trackside', 'albedo.jpg'); save(n, 'tr_trackside', 'normal.jpg', True); save(arm, 'tr_trackside', 'arm.jpg')

# name: x, y, w, h px of 1024; 512 px a metre (the marks: stretched)
DECALS = {'cover': (0, 0, 340, 340), 'hatch': (340, 0, 340, 340), 'grate': (680, 0, 340, 340), 'oil': (0, 340, 340, 340), 'drips': (340, 340, 340, 340), 'spill': (680, 340, 340, 340),
    'crack': (0, 684, 1024, 100), 'skid': (0, 788, 1024, 236)}
def decals():
    S = 1024; K = 2; T = S * K; col = np.zeros((T, T, 3), np.float32); al = np.zeros((T, T), np.float32); hg = np.zeros((T, T), np.float32)
    gr = noise(T, T, 30, 30, 71, 6); fi = noise(T, T, 3, 3, 72, 3)
    def box(n): x, y, w, h = [v * K for v in DECALS[n]]; return slice(y, y + h), slice(x, x + w), w, h
    # round cover: cast iron with a chequer of studs, a ring, its frame set in tar
    for n in ('cover', 'hatch', 'grate'):
        sy, sx, w, h = box(n); y, x = np.mgrid[0:h, 0:w]; u = (x - w / 2) / w * 2; v = (y - h / 2) / h * 2
        d = np.hypot(u, v) if n == 'cover' else np.maximum(np.abs(u), np.abs(v))
        iron = d < .84; frame = (d >= .84) & (d < .92); gap = np.abs(d - .84) < .012; tar = (d >= .92)
        if n == 'grate':
            stud = ((np.abs(u) < .72) & (np.abs(v) < .74)); slot = stud & (np.mod(x, 44) < 24) & (np.abs(v) > .04); H = np.where(slot, -10., 0.); C = np.where(slot, .012, .20)
        else:
            cc = 36 if n == 'cover' else 44; a1 = np.mod(x + y, cc) / cc; b1 = np.mod(x - y, cc) / cc; odd = (np.floor((x + y) / cc) + np.floor((x - y) / cc)) % 2
            st = np.where(odd > 0, (np.abs(a1 - .5) < .17) & (np.abs(b1 - .5) < .4), (np.abs(b1 - .5) < .17) & (np.abs(a1 - .5) < .4)); st = st & (d < .74)
            H = nd.gaussian_filter(st.astype(np.float32) * 6, 1.5); C = .15 + .10 * st; C = np.where((d > .30) & (d < .33) & (n == 'cover'), .10, C)
        C = np.where(frame, .22, C); C = np.where(gap, .02, C); H = np.where(gap, -4, H); C = C * (.8 + gr[sy, sx] * .4) + (fi[sy, sx] - .5) * .05
        ed = 1 - smooth(.94, .99, d + (gr[sy, sx] - .5) * .05); C = np.where(tar, .045, C)
        col[sy, sx] = np.dstack([C * 1.04, C, C * .95]); al[sy, sx] = np.where(tar, ed * .9, 1); hg[sy, sx] = H
    for n, k in (('oil', 0), ('drips', 1), ('spill', 2)):
        sy, sx, w, h = box(n); y, x = np.mgrid[0:h, 0:w]; d = np.hypot((x - w / 2) / w * 2, (y - h / 2) / h * 2); q = noise(h, w, 60, 60, 80 + k, 5)
        if k == 0: a = smooth(.35, .75, (1 - d) + (q - .5) * 1.1) * .75
        elif k == 1: a = smooth(.80, .92, noise(h, w, 13, 13, 90, 3) + (.35 - d) * .3) * .7
        else: a = smooth(.25, .5, (.9 - d) + (q - .5) * 1.6) * .45 * (1 - .5 * smooth(.45, .8, (.9 - d) + (q - .5) * 1.6))
        al[sy, sx] = a * (d < .98); col[sy, sx] = np.array([.022, .021, .022])
    sy, sx, w, h = box('crack'); y, x = np.mgrid[0:h, 0:w]; path = h / 2 + (noise(2, w, .3, 90, 95, 6)[0] - .5) * h * .9; dd = np.abs(y - path[None, :]) * .6
    wd = 2.5 + 6 * noise(2, w, .3, 60, 96, 4)[0]; al[sy, sx] = (1 - smooth(wd * .5, wd, dd)) * .95 * np.minimum(1, np.minimum(x, w - x) / 120); hg[sy, sx] = -3 * al[sy, sx]; col[sy, sx] = .03
    sy, sx, w, h = box('skid'); y, x = np.mgrid[0:h, 0:w]; st = nd.gaussian_filter(rng.standard_normal((h, w)).astype(np.float32), (2.2, 300), mode='wrap'); st = np.clip(.5 + st / st.std() * .3, 0, 1)
    v = y / h; tyre = smooth(.04, .09, v) * (1 - smooth(.30, .35, v)) + smooth(.65, .70, v) * (1 - smooth(.91, .96, v)); fade = smooth(0, .25, x / w) * (1 - smooth(.55, 1, x / w))
    al[sy, sx] = tyre * fade * (.35 + .65 * st) * .8; col[sy, sx] = .018
    n = normal(hg, .5); small = lambda a: np.asarray(a).reshape(S, K, S, K, -1).mean((1, 3))
    # (colour spreads under the clear parts, so the mip levels don't get a dark rim)
    save(np.dstack([small(col), small(al)]), 'tr_road_decals', 'albedo.png'); save(small(n), 'tr_road_decals', 'normal.jpg', True)

def net():
    S = 1024; K = 2; T = S * K; im = Image.new('L', (T, T), 0); d = ImageDraw.Draw(im); px = T / 2.0   # px a metre across; 2.8 m up
    py = T / 2.8; step = .05
    for k in range(int(2 / step)): d.line([(k * step * px + px * step / 2, 0), (k * step * px + px * step / 2, T)], fill=150, width=3)
    for k in range(int(2.8 / .10) + 1): d.line([(0, k * .10 * py), (T, k * .10 * py)], fill=160, width=3)
    a = np.asarray(im).astype(np.float32) / 255; c = np.full((T, T), .55, np.float32); y = np.arange(T)
    for h in (.12, .60, 1.08, 1.56, 2.04, 2.52):
        dd = np.abs(y - (T - h * py)) / py; m = dd < .009; a[m] = 1.; c[m] = (.75 - dd[m] / .009 * .4)[:, None]
    g = np.asarray(Image.fromarray(a).resize((S, S), Image.BOX)); cc = np.asarray(Image.fromarray(c).resize((S, S), Image.BOX))
    save(np.dstack([cc, cc, cc * 1.02, g]), 'tr_fence', 'albedo.png')

# text, background (left, right), text colour, accent
SPONSORS = [('TRACK RUSH', '#0f2f7d', '#1c5bd0', '#ffffff', '#ffc83d'), ('NEURO RACING', '#f3c200', '#ffd640', '#111111', '#111111'), ('GRIP+ TYRES', '#a90f18', '#dd2430', '#ffffff', '#ffffff'),
    ('FULL THROTTLE', '#101216', '#22262e', '#ffffff', '#2ed15a'), ('RIVIERA WATER', '#f4f6f8', '#e6ebf0', '#0b4f8a', '#1c9ad6'), ('VOLTAGE FUEL', '#0c7a43', '#14a35c', '#ffffff', '#e8f24a'),
    ('PAPERPLANE AIR', '#d9e7f2', '#ffffff', '#1a2c5b', '#e0383e'), ('SOLEADA', '#e2571b', '#f27b2c', '#ffffff', '#ffffff')]
def banners():
    W, H = 2048, 1792; RH = 224; im = Image.new('RGB', (W, H)); d = ImageDraw.Draw(im)   # a row: 8 m x 0.875 m
    def text(xy, s, size, fill, anchor='mm', slant=.18):
        f = ImageFont.truetype(io.BytesIO(woff(FONT)), size); w = int(f.getlength(s)) + 60; t = Image.new('L', (w, size * 2), 0); ImageDraw.Draw(t).text((30, size), s, font=f, fill=255, anchor='lm')
        t = t.transform(t.size, Image.AFFINE, (1, slant, -slant * size, 0, 1, 0), Image.BICUBIC); im.paste(Image.new('RGB', t.size, fill), (int(xy[0] - w / 2), int(xy[1] - size)), t); return w - 60
    for k, (s, a, b, fg, ac) in enumerate(SPONSORS):
        y = k * RH; A = np.array([int(a[i:i + 2], 16) for i in (1, 3, 5)]); B = np.array([int(b[i:i + 2], 16) for i in (1, 3, 5)]); v = np.linspace(0, 1, RH)[:, None, None]
        im.paste(Image.fromarray(np.broadcast_to(A * v + B * (1 - v), (RH, W, 3)).astype(np.uint8).copy()), (0, y))
        for c in range(2):
            x = 512 + c * 1024; w = text((x, y + RH / 2), s, 150 if len(s) < 13 else 128, fg)
            for m in (-1, 1):
                e = x + m * (w / 2 + 40)
                if k % 4 == 0: [d.polygon([(e + m * q, y + 60), (e + m * (q + 22), y + 60), (e + m * (q + 22) - 30, y + 164), (e + m * q - 30, y + 164)], fill=ac) for q in (0, 34, 68)]
                elif k % 4 == 1: d.rectangle([min(e, e + m * 110), y + 100, max(e, e + m * 110), y + 124], fill=ac)
                elif k % 4 == 2: d.ellipse([e + m * 50 - 36, y + 76, e + m * 50 + 36, y + 148], outline=ac, width=14)
                else: [d.line([(e + m * q, y + 76), (e + m * (q + 34), y + 112), (e + m * q, y + 148)], fill=ac, width=14) for q in (0, 34, 68)]
        d.rectangle([0, y, W, y + 5], fill=tuple(int(q * .75) for q in A)); d.rectangle([0, y + RH - 6, W, y + RH], fill=tuple(int(q * .6) for q in A))
        # eyelets
        for x in range(32, W, 128): d.ellipse([x - 5, y + 10, x + 5, y + 20], fill=(150, 150, 150)); d.ellipse([x - 5, y + RH - 22, x + 5, y + RH - 12], fill=(150, 150, 150))
    a = np.asarray(im).astype(np.float32) / 255; g = noise(H, W, 30, 90, 101, 6); dirt = np.clip(np.tile(np.linspace(0, 1, RH), 8) - .6, 0, 1)[:, None] * (.3 + g)
    a = a * (1 - .10 * (g[..., None] - .3)) * (1 - dirt[..., None] * .5) + dirt[..., None] * .05
    save(a, 'tr_banners', 'albedo.jpg')
def signs():
    """an atlas of 8 x 8 cells of 128 px (RGBA). Rows 0, 1: the LED boards over the line (8 cells); 2-4: the big screen (5 x 3 cells), beside it round and square road signs;
    5, 6: direction boards (4 cells each); 7: street name plates (4 x half a row)"""
    C = 128; K = 4; im = Image.new('RGBA', (1024 * K, 1024 * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im); w = woff(FONT); F = lambda px: ImageFont.truetype(io.BytesIO(w), int(px * K)); r = lambda *v: [q * K for q in v]
    T = lambda x, y, t, px, c, a='mm': d.text((x * K, y * K), t, font=F(px), fill=c, anchor=a)
    for y, bg, fg, t in ((0, (4, 5, 8), (255, 176, 40), 'TRACK RUSH   GRAND PRIX'), (128, (4, 5, 8), (255, 255, 255), 'START  -  FINISH')):
        d.rectangle(r(0, y, 1024, y + 128), fill=bg + (255,)); T(512, y + 66, t, 92, fg)
        if y: [d.rectangle(r(x0 + i * 16, y + j * 16, x0 + i * 16 + 15, y + j * 16 + 15), fill=(240, 240, 240, 255)) for x0 in (0, 896) for i in range(8) for j in range(8) if (i + j) % 2]
    # the big screen: the tower of names and a car's-eye strip of colour
    d.rectangle(r(0, 256, 640, 640), fill=(10, 60, 92, 255)); [d.rectangle(r(0, 256 + i, 640, 257 + i), fill=(int(40 + i * .35), int(110 + i * .3), int(165 + i * .1), 255)) for i in range(210)]
    d.polygon(r(180, 640, 330, 440, 420, 440, 640, 600, 640, 640), fill=(84, 84, 88, 255)); d.polygon(r(0, 466, 640, 440, 640, 470, 0, 520), fill=(196, 176, 150, 255)); d.polygon(r(330, 440, 180, 640, 150, 640, 318, 440), fill=(200, 40, 40, 255)); d.polygon(r(420, 440, 640, 600, 640, 570, 432, 440), fill=(225, 225, 225, 255))
    d.polygon(r(340, 560, 372, 520, 428, 520, 470, 560, 470, 590, 340, 590), fill=(190, 20, 26, 255)); d.rectangle(r(330, 566, 352, 600), fill=(15, 15, 17, 255)); d.rectangle(r(458, 566, 480, 600), fill=(15, 15, 17, 255))
    d.rectangle(r(14, 270, 170, 626), fill=(12, 14, 20, 235))
    for k, (n, g) in enumerate((('RUSH', 'LAP 12'), ('NOVA', '+1.204'), ('ORSA', '+3.871'), ('KETO', '+5.310'), ('LUMI', '+9.042'), ('DARI', '+11.70'), ('VEGA', '+14.25'), ('SOLO', '+15.03'), ('PIKO', '+21.66'))): y = 296 + k * 37; T(24, y, str(k + 1), 24, (255, 200, 60), 'lm'); T(48, y, n, 26, (255, 255, 255), 'lm'); T(164, y, g, 20, (190, 200, 210), 'rm')
    T(560, 290, 'LIVE', 34, (255, 80, 70)); T(330, 292, 'TRACK RUSH TV', 34, (255, 255, 255), 'lm')
    cell = lambda x, y: (x * C + 64, y * C + 64)
    def ring(x, y, fill, rim=(190, 16, 20), w=12): cx, cy = cell(x, y); d.ellipse(r(cx - 60, cy - 60, cx + 60, cy + 60), fill=rim + (255,)); d.ellipse(r(cx - 60 + w, cy - 60 + w, cx + 60 - w, cy + 60 - w), fill=fill + (255,)); return cx, cy
    cx, cy = ring(5, 2, (24, 74, 160)); d.line(r(cx - 34, cy - 34, cx + 34, cy + 34), fill=(190, 16, 20, 255), width=11 * K)                                   # no parking
    cx, cy = ring(6, 2, (24, 74, 160)); d.line(r(cx - 34, cy - 34, cx + 34, cy + 34), fill=(190, 16, 20, 255), width=11 * K); d.line(r(cx + 34, cy - 34, cx - 34, cy + 34), fill=(190, 16, 20, 255), width=11 * K)
    cx, cy = ring(7, 2, (190, 16, 20)); d.rectangle(r(cx - 40, cy - 9, cx + 40, cy + 9), fill=(245, 245, 245, 255))                                           # no entry
    cx, cy = ring(5, 3, (246, 246, 246)); T(cx, cy + 2, '50', 66, (12, 12, 12)); cx, cy = ring(6, 3, (246, 246, 246)); T(cx, cy + 2, '30', 66, (12, 12, 12))
    def square(x, y, c): cx, cy = cell(x, y); d.rounded_rectangle(r(cx - 58, cy - 58, cx + 58, cy + 58), 10 * K, fill=(245, 245, 245, 255)); d.rounded_rectangle(r(cx - 54, cy - 54, cx + 54, cy + 54), 8 * K, fill=c + (255,)); return cx, cy
    cx, cy = square(7, 3, (20, 80, 170)); T(cx, cy + 2, 'P', 96, (250, 250, 250))
    cx, cy = square(5, 4, (20, 80, 170)); d.polygon(r(cx, cy - 40, cx + 42, cy + 34, cx - 42, cy + 34), fill=(250, 250, 250, 255)); d.ellipse(r(cx - 5, cy - 18, cx + 5, cy - 8), fill=(10, 10, 10, 255)); d.line(r(cx, cy - 8, cx, cy + 10), fill=(10, 10, 10, 255), width=7 * K); d.line(r(cx, cy + 8, cx - 11, cy + 27), fill=(10, 10, 10, 255), width=6 * K); d.line(r(cx, cy + 8, cx + 11, cy + 27), fill=(10, 10, 10, 255), width=6 * K)
    cx, cy = square(6, 4, (20, 80, 170)); d.rectangle(r(cx - 9, cy - 10, cx + 9, cy + 42), fill=(250, 250, 250, 255)); d.polygon(r(cx, cy - 44, cx + 34, cy - 8, cx - 34, cy - 8), fill=(250, 250, 250, 255))
    cx, cy = cell(7, 4); d.polygon(r(cx, cy + 56, cx + 62, cy - 50, cx - 62, cy - 50), fill=(190, 16, 20, 255)); d.polygon(r(cx, cy + 32, cx + 40, cy - 37, cx - 40, cy - 37), fill=(246, 246, 246, 255))
    for k, (t, c, fg, a) in enumerate((('MONTE-CARLO', (16, 92, 60), (250, 250, 250), 1), ('LARVOTTO', (22, 78, 160), (250, 250, 250), 1), ('LA CONDAMINE', (244, 244, 244), (15, 15, 15), -1), ('NICE   MENTON', (16, 92, 60), (250, 250, 250), -1))):
        x = (k % 2) * 512; y = 640 + (k // 2) * 128; d.rounded_rectangle(r(x + 3, y + 3, x + 509, y + 125), 10 * K, fill=fg + (255,)); d.rounded_rectangle(r(x + 9, y + 9, x + 503, y + 119), 7 * K, fill=c + (255,)); T(x + 256 - a * 34, y + 66, t, 70, fg)
        cx = x + 256 + a * 196; cy = y + 64; d.polygon(r(cx + a * 36, cy, cx + a * 2, cy - 30, cx + a * 2, cy + 30), fill=fg + (255,)); d.rectangle(sorted(r(cx + a * 4, cx - a * 34))[:1] + [(cy - 10) * K] + sorted(r(cx + a * 4, cx - a * 34))[1:] + [(cy + 10) * K], fill=fg + (255,))
    for k, t in enumerate(('BOULEVARD ALBERT Ier', "AVENUE D'OSTENDE", 'PLACE DU CASINO', 'QUAI DES ETATS-UNIS')):
        x = (k % 2) * 512; y = 896 + (k // 2) * 64; d.rectangle(r(x + 2, y + 2, x + 510, y + 62), fill=(245, 245, 242, 255)); d.rectangle(r(x + 6, y + 6, x + 506, y + 58), outline=(20, 60, 140, 255), width=3 * K); T(x + 256, y + 33, t, 36, (20, 50, 120))
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS)).astype(np.float32) / 255
    save(a, 'tr_signs', 'albedo.png')
def woff(p):
    """a .woff2 as the .ttf that PIL reads"""
    from fontTools.ttLib import TTFont
    f = TTFont(p); f.flavor = None; b = io.BytesIO(); f.save(b); return b.getvalue()

if __name__ == '__main__':
    which = sys.argv[1:] or ['all']
    for f in ('macro', 'trim', 'decals', 'banners', 'net', 'signs'):
        if (f in which or 'all' in which) and f in globals(): globals()[f]()

"""Makes the walled tracks' road textures: python3 tools/real/wild_road/textures_race.py [setts|masonry|boards|names|all]
Everything is made here (numpy, PIL, the font of tools/real/road/textures.py); writes assets/real/tex/wr_*/ with .import files.
  wr_setts    2.4 m of village cobbles: R, G = normal, B = height, A = how light (0.5 = the mean), as the other wr_ maps
  wr_masonry  4 m of coursed stone (bridges, quay and village walls), the same channels
  wr_boards   8 x 8 cells of 256 px: hoardings of invented brands (4 x 2 cells), motorway signs, matrix signs
  wr_names    the circuits' names, 8 rows of 16 : 1, for the gantry over the line"""
import importlib.util, io, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from textures import noise, normal, save, blur, smooth, imp, OUT
W = (240, 240, 236); K = (17, 18, 20); R = (190, 24, 28); Y = (244, 188, 22); B = (18, 54, 130); G = (14, 98, 56); O = (232, 98, 24); C = (24, 150, 176)


def setts():
    S = 1024; rng = np.random.default_rng(4); h = np.zeros((S, S), np.float32); a = np.ones((S, S), np.float32) * .5; rows = 18; y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    x = (x + 5 * noise(S, 60, 60, 5, 2)) % S; y = (y + 5 * noise(S, 60, 60, 6, 2)) % S
    for r in range(rows):
        n = 13; w = rng.uniform(.8, 1.2, n); e = np.r_[0, np.cumsum(w / w.sum())] * S; sh = rng.uniform(0, S); m = (y >= r * S / rows) & (y < (r + 1) * S / rows); u = (x + sh) % S; v = (y - r * S / rows) / (S / rows)
        k = np.clip(np.searchsorted(e, u) - 1, 0, n - 1); w0 = e[k]; w1 = e[k + 1]; f = (u - w0) / (w1 - w0); dx = np.minimum(f, 1 - f) * (w1 - w0); dy = np.minimum(v, 1 - v) * S / rows
        d = np.minimum(dx, dy) - 2.2 + rng.normal(0, .8, n)[k]; c = 1 - np.exp(-np.maximum(d, 0) / 7.); q = c * (1 + rng.normal(0, .10, n)[k]) + (f - .5) * rng.normal(0, .10, n)[k] * (c > 0); h[m] = q[m]
        t = np.where(d > 0, .52 + rng.normal(0, .085, n)[k], .24); a[m] = t[m]
    f = noise(S, 3, 3, 7, 3); h = blur(h, 1.2) + .035 * f; a = blur(a, .8) * (1 + .10 * f + .10 * noise(S, 130, 130, 8, 3)); nx, ny = normal(h * 9., 1.); save('wr_setts', nx, ny, np.clip(h / 1.2, 0, 1), np.clip(a / a.mean() * .5, 0, 1))
def masonry():
    S = 1024; rng = np.random.default_rng(9); h = np.zeros((S, S), np.float32); a = h + .5; hs = rng.uniform(.75, 1.3, 11); ys = np.r_[0, np.cumsum(hs / hs.sum())] * S; y, x = np.mgrid[0:S, 0:S].astype(np.float32); y0 = y; x = x + 3 * noise(S, 40, 40, 15, 2)
    for r in range(len(hs)):
        n = int(rng.integers(6, 10)); w = rng.uniform(.6, 1.5, n); e = np.r_[0, np.cumsum(w / w.sum())] * S; sh = rng.uniform(0, S); m = (y0 >= ys[r]) & (y0 < ys[r + 1]); u = (x + sh) % S
        k = np.clip(np.searchsorted(e, u) - 1, 0, n - 1); dx = np.minimum(u - e[k], e[k + 1] - u); dy = np.minimum(y0 - ys[r], ys[r + 1] - y0); d = np.minimum(dx, dy) - 2.5; c = 1 - np.exp(-np.maximum(d, 0) / 5.); h[m] = (c * (1 + rng.normal(0, .12, n)[k]))[m]; a[m] = np.where(d > 0, .52 + rng.normal(0, .075, n)[k], .40)[m]
    f = noise(S, 14, 14, 17, 5, .7); h = blur(h, 1.) + .11 * f; run = noise(S, 160, 9, 19, 3); a = blur(a, 1.) * (1 + .11 * f + .10 * noise(S, 150, 150, 18, 3) - .10 * np.clip(run, 0, 2)); nx, ny = normal(h * 10., 1.); save('wr_masonry', nx, ny, np.clip(h / 1.3, 0, 1), np.clip(a / a.mean() * .5, 0, 1))


def font():
    sp = importlib.util.spec_from_file_location('road_tex', os.path.join(os.path.dirname(os.path.abspath(__file__)), '../road/textures.py')); rt = importlib.util.module_from_spec(sp); sp.loader.exec_module(rt); return rt.woff(rt.FONT)
FONT = None
def text(im, xy, s, px, fill, anchor='mm', slant=0.):
    global FONT
    FONT = FONT or font(); f = ImageFont.truetype(io.BytesIO(FONT), int(px)); b = f.getbbox(s, anchor='ls'); w = b[2] - b[0] + 40; h = b[3] - b[1] + 40; t = Image.new('L', (int(w + h), int(h)), 0); ImageDraw.Draw(t).text((20 - b[0], 20 - b[1]), s, font=f, fill=255, anchor='ls')
    if slant: t = t.transform(t.size, Image.AFFINE, (1, slant, -slant * h, 0, 1, 0), Image.BICUBIC)
    x = xy[0] - (w / 2 if anchor[0] == 'm' else 0) ; im.paste(fill, (int(x), int(xy[1] - h / 2)), t)
def age(im, seed, k=1.):
    a = np.asarray(im).astype(np.float32) / 255; H, V = a.shape[:2]; g = np.tile(noise(1024, 60, 40, seed, 6), (2, 2))[:H, :V]; f = np.tile(noise(1024, 2, 2, seed + 1, 3), (2, 2))[:H, :V]; run = np.tile(noise(1024, 200, 5, seed + 2, 3), (2, 2))[:H, :V]
    return Image.fromarray((np.clip(a * (.95 + k * (.030 * g + .010 * f - .035 * np.clip(run, 0, 2)))[..., None], 0, 1) * 255).astype(np.uint8))
def put(im, name, file='albedo.jpg'):
    d = f'{OUT}/{name}'; os.makedirs(d, exist_ok=True); p = f'{d}/{file}'; im.save(p, quality=92); imp(p); print(p, im.size, os.path.getsize(p) // 1024, 'KB')
def boards():
    S = 256; im = Image.new('RGB', (S * 8, S * 8), (60, 62, 66)); d = ImageDraw.Draw(im)
    def box(x, y, w, h, c): d.rectangle([x * S, y * S, (x + w) * S - 1, (y + h) * S - 1], fill=c)
    def poly(p, c): d.polygon([(a * S, b * S) for a, b in p], fill=c)
    # hoardings
    box(0, 0, 4, 2, W); poly([(0, 1.35), (4, .75), (4, 2), (0, 2)], R); poly([(0, 1.22), (4, .62), (4, .72), (0, 1.32)], K); text(im, (2 * S, .55 * S), 'ORSA', 210, K, slant=.2); text(im, (2.1 * S, 1.52 * S), 'MOTOR OIL', 150, W, slant=.2)
    box(4, 0, 4, 2, B)
    for k in range(7): poly([(4 + k * .13, 2), (4.07 + k * .13, 2), (5.4 + k * .13, 0), (5.33 + k * .13, 0)], C)
    text(im, (6.35 * S, .75 * S), 'NOVA', 230, W); text(im, (6.35 * S, 1.45 * S), 'telecom', 120, (150, 220, 235))
    box(0, 2, 4, 2, (250, 214, 60)); d.ellipse([.25 * S, 2.3 * S, 1.65 * S, 3.7 * S], fill=O); d.ellipse([.5 * S, 2.55 * S, 1.4 * S, 3.45 * S], fill=(252, 232, 140)); text(im, (2.75 * S, 2.8 * S), 'SOLEADA', 150, (150, 40, 10), slant=.1); text(im, (2.75 * S, 3.45 * S), 'COLD ORANGE', 78, (150, 40, 10))
    box(4, 2, 4, 2, K); poly([(4.35, 2.4), (5.25, 3.0), (4.35, 3.6), (4.6, 3.0)], (40, 220, 90)); poly([(4.85, 2.4), (5.75, 3.0), (4.85, 3.6), (5.1, 3.0)], (40, 220, 90)); text(im, (6.7 * S, 2.8 * S), 'VOLTAGE', 150, W, slant=.15); text(im, (6.7 * S, 3.42 * S), 'CHARGE & GO', 86, (40, 220, 90))
    # motorway signs, seen from the road: white on blue, arrows down to the lanes
    def sign(x, y, w, h, c): box(x, y, w, h, (40, 42, 46)); d.rounded_rectangle([x * S + 6, y * S + 6, (x + w) * S - 7, (y + h) * S - 7], 26, fill=c, outline=W, width=9)
    def down(x, y, z=.30): poly([(x - .06, y - z), (x + .06, y - z), (x + .06, y - .02), (x + .19, y - .02), (x, y + .22), (x - .19, y - .02), (x - .06, y - .02)], W)
    sign(0, 4, 4, 2, (16, 72, 160)); text(im, (2 * S, 4.42 * S), 'City Centre', 120, W); text(im, (2 * S, 4.95 * S), 'Harbour', 120, W); down(1, 5.62); down(3, 5.62); d.rounded_rectangle([3.35 * S, 4.72 * S, 3.85 * S, 5.12 * S], 12, fill=R); text(im, (3.6 * S, 4.92 * S), 'A8', 70, W)
    sign(4, 4, 4, 2, (16, 104, 60)); text(im, (6 * S, 4.42 * S), 'Airport', 120, W); text(im, (6 * S, 4.95 * S), 'North Ring', 120, W); down(5, 5.62); down(7, 5.62); d.rounded_rectangle([4.2 * S, 4.72 * S, 4.7 * S, 5.12 * S], 12, fill=(16, 72, 160)); text(im, (4.45 * S, 4.92 * S), 'R1', 70, W)
    # 6: matrix signs: a speed, an arrow, a cross; an exit; tunnel signs
    def led(x, y, s, c):
        t = Image.new('RGB', (S, S), (8, 8, 9)); e = ImageDraw.Draw(t); e.ellipse([26, 26, 230, 230], outline=(255, 40, 24), width=22) if s not in 'vX' else None
        if s == 'X': e.line([50, 50, 206, 206], fill=c, width=30); e.line([206, 50, 50, 206], fill=c, width=30)
        elif s == 'v': e.polygon([(108, 40), (148, 40), (148, 130), (200, 130), (128, 220), (56, 130), (108, 130)], fill=c)
        else: text(t, (128, 128), s, 118, c)
        q = np.asarray(t).astype(np.float32); m = (np.hypot(*(np.mgrid[0:S, 0:S] % 8 - 3.5)) < 3.3)[..., None]; im.paste(Image.fromarray(np.clip(q * m * 1.15 + 6, 0, 255).astype(np.uint8)), (int(x * S), int(y * S)))
    led(0, 6, '80', (255, 255, 240)); led(1, 6, '60', (255, 255, 240)); led(2, 6, 'v', (60, 255, 110)); led(3, 6, 'X', (255, 50, 30))
    sign(4, 6, 2, 1, (16, 72, 160)); text(im, (4.75 * S, 6.5 * S), 'Exit 7', 84, W); poly([(5.55, 6.2), (5.85, 6.2), (5.85, 6.5), (5.75, 6.4), (5.5, 6.72), (5.4, 6.62), (5.65, 6.3)], W)
    sign(6, 6, 1, 1, (16, 72, 160)); poly([(6.2, 6.8), (6.2, 6.5), (6.3, 6.3), (6.5, 6.22), (6.7, 6.3), (6.8, 6.5), (6.8, 6.8)], K); poly([(6.42, 6.8), (6.58, 6.8), (6.53, 6.45), (6.47, 6.45)], W)
    box(7, 6, 1, 1, (10, 120, 66)); d.ellipse([7.48 * S, 6.14 * S, 7.64 * S, 6.30 * S], fill=W); d.line([(7.5 * S, 6.36 * S), (7.42 * S, 6.6 * S), (7.25 * S, 6.82 * S)], fill=W, width=24); d.line([(7.42 * S, 6.6 * S), (7.6 * S, 6.68 * S), (7.58 * S, 6.88 * S)], fill=W, width=24); d.line([(7.3 * S, 6.44 * S), (7.5 * S, 6.38 * S), (7.68 * S, 6.52 * S)], fill=W, width=20)
    # 7: long boards for bridges and ramps
    box(0, 7, 4, 1, O); text(im, (2 * S, 7.5 * S), 'STUNT SHOW', 170, W, slant=.18); [poly([(x, 7), (x + .14, 7), (x - .06, 8), (x - .2, 8)], K) for x in (.25, .5, 3.7, 3.95)]
    box(4, 7, 4, 1, B); text(im, (6 * S, 7.5 * S), 'TRACK RUSH', 170, W, slant=.18); [poly([(x, 7), (x + .14, 7), (x - .06, 8), (x - .2, 8)], Y) for x in (4.25, 4.5, 7.7, 7.95)]
    put(age(im, 41), 'wr_boards')
def names():
    im = Image.new('RGB', (2048, 1024)); d = ImageDraw.Draw(im); L = [('ROOKIE OVAL', 'club circuit', G, W, Y), ('BANKED SPEEDWAY', 'night race', K, W, R), ('TECHNICAL TRIAL', 'the old quarry', (70, 64, 56), W, O), ('GRAND MARATHON', 'through the vineyards', (92, 18, 44), W, (226, 190, 96)),
        ('COASTAL GRAND PRIX', '', B, W, C), ('NIGHT HIGHWAY', 'city ring', (12, 14, 24), (120, 235, 255), (255, 60, 150)), ('LIGHTHOUSE BAY', 'cliff race', W, B, R), ('SEASIDE STUNTS', 'summer show', (252, 206, 40), R, B)]
    for k, (a, b, bg, fg, ac) in enumerate(L):
        y = k * 128; d.rectangle([0, y, 2048, y + 128], fill=bg)
        for x in range(0, 200, 50): d.polygon([(x + 60, y), (x + 84, y), (x + 40, y + 128), (x + 16, y + 128)], fill=ac); d.polygon([(2048 - x - 60, y), (2048 - x - 84, y), (2048 - x - 128, y + 128), (2048 - x - 104, y + 128)], fill=ac)
        t = a if not b else a; text(im, (1024, y + 64), t, 104, fg, slant=.12)
        for i in range(2): [d.rectangle([232 + j * 16 + (2048 - 464 - 64) * i, y + 32 + q * 16, 247 + j * 16 + (2048 - 464 - 64) * i, y + 47 + q * 16], fill=W if (j + q) % 2 else K) for j in range(4) for q in range(4)]
    put(age(im, 51, .6), 'wr_names')


if __name__ == '__main__':
    what = sys.argv[1:] or ['all']
    for n in ('setts', 'masonry', 'boards', 'names'):
        if n in what or 'all' in what: globals()[n]()

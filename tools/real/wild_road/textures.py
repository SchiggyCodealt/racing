"""Makes the off-road tracks' road textures: python3 tools/real/wild_road/textures.py [tracks|dirt|gravel|sand|snow|ice|mud|cracks|trim|signs|all]
From Poly Haven photos (CC0: fetched into $SRC, default /tmp/road/src) and noise; writes assets/real/tex/wr_*/ with .import files.
Detail maps (map.webp, RGBA, kept linear): R, G = the normal (OpenGL: x to the right, y up the picture), B = height, A = how light
the ground is there (0.5 = its mean). The colour comes from the place (world/wild/road_look.gd), so one photo serves every biome.
  wr_tracks  8 m of tyre tracks in mud, running up the picture (aerial_mud_1): the ruts and treads of every loose surface;
             A = how smooth the photo's ground is (pressed, wet)
  wr_dirt    2 m of a trodden, stony earth road (rocky_trail_02)
  wr_gravel  1.5 m of loose stones on earth (red_dirt_mud_01), + albedo.jpg: the stones' own hues, the mean taken out
  wr_mud     1.3 m of wet clods (brown_mud_03)
  wr_sand    3 m of fine sand (dense_sand) with wind ripples of about 12 cm
  wr_snow    3 m of snow, pressed in places, crumbs lying on it (made here)
  wr_ice     6 m of lake ice, not a normal map: R = scratches (up the picture), G = cracks, B = frost and drifted snow, A = depth, bubbles
  wr_trim    the strips of the road's kit that tr_trackside hasn't: dry stone, bark, straw, sawn ends (kit.py)
  wr_signs   signs, arrows, boards, tape and net (RGBA, 8 x 8 cells of 128 px): SIGNS in world/wild/road_kit.gd
  wr_cracks  12 m of old road: R = cracks, G = alligator cracks and lost chips, B = streaks up the picture, A = blotches
"""
import os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../site'))
from polyhaven import get, api, imp
SRC = os.environ.get('SRC', '/tmp/road/src'); OUT = 'assets/real/tex'


def photo(i, m='Diffuse', res='1k', size=None, mode='RGB'):
    p = f'{SRC}/{i}_{m}_{res}.jpg'
    if not os.path.exists(p):
        os.makedirs(SRC, exist_ok=True); open(p, 'wb').write(get(api('files/' + i)[m][res]['jpg']['url']))
    a = Image.open(p).convert(mode)
    if size: a = a.resize((size, size), Image.LANCZOS)
    return np.asarray(a).astype(np.float32) / 255
def height(i, res='1k', size=None):
    return photo(i, 'Displacement', res, size, 'RGB')[..., 0]
def linear(a): return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4).astype(np.float32)
def lum(a): return a @ np.array([.2126, .7152, .0722], np.float32)
def blur(a, s): return nd.gaussian_filter(a, s, mode='wrap')
def noise(S, sy, sx=None, seed=0, octaves=4, gain=.55):
    """seamless noise, mean 0, deviation 1; sy, sx: size of the blobs in px"""
    sx = sy if sx is None else sx; r = np.random.default_rng(seed); o = np.zeros((S, S), np.float32); a = 1.
    for k in range(octaves):
        n = nd.gaussian_filter(r.standard_normal((S, S)).astype(np.float32), (max(sy / 2 ** k, .4), max(sx / 2 ** k, .4)), mode='wrap'); o += a * n / n.std(); a *= gain
    return (o - o.mean()) / o.std()
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def rank(a):
    """the same picture with every value equally common, 0..1"""
    q = np.quantile(a, np.linspace(0, 1, 257)); return np.interp(a, q, np.linspace(0, 1, 257)).astype(np.float32)
def stretch(a, lo=.5, hi=99.5): p, q = np.percentile(a, [lo, hi]); return np.clip((a - p) / (q - p), 0, 1)
def normal(h, k):
    """h: height in px; -> x, y (OpenGL) in 0..1"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * k; w = np.sqrt(dx * dx + dy * dy + 1)
    return -dx / w * .5 + .5, dy / w * .5 + .5
def mean_half(a):
    """scaled so that 0.5 is the mean, and nothing lost at the ends"""
    a = a / a.mean() * .5; return np.where(a > .5, .5 + .5 * np.tanh((a - .5) * 2) , a)
def save(name, r, g, b, a, file='map.webp', best=True, exact=False):
    d = f'{OUT}/{name}'; os.makedirs(d, exist_ok=True); p = f'{d}/{file}'
    im = Image.fromarray((np.clip(np.dstack([r, g, b, a]), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA'); im.save(p, lossless=exact, quality=93, alpha_quality=95, exact=True, method=6)  # (exact: channels that have nothing to do with each other)
    done(p, best)
def done(p, best=True):
    imp(p); s = open(p + '.import').read().replace('compress/high_quality=false', f'compress/high_quality={"true" if best else "false"}'); open(p + '.import', 'w').write(s)
    print(p, Image.open(p).size, os.path.getsize(p) // 1024, 'KB')


def tracks():
    S = 1024; h = np.rot90(height('aerial_mud_1', '2k', S * 2)); a = np.rot90(lum(linear(photo('aerial_mud_1', res='2k', size=S * 2)))); ro = np.rot90(photo('aerial_mud_1', 'Rough', '2k', S * 2)[..., 0])
    h = h - blur(h, 260) * .6  # (the photo's wide hollows go: the road has its own)
    x, y = normal(h * 2048 * .055, .55)
    half = lambda q: q.reshape(S, 2, S, 2).mean((1, 3))
    wet = 1 - stretch(ro); save('wr_tracks', half(x), half(y), stretch(half(h)), np.clip(half(wet) * .5 + half(1 - rank(blur(a, 3))) * .5, 0, 1))
def ground(name, src, k, m, S=1024, res='2k'):
    h = height(src, res, S * 2); a = lum(linear(photo(src, res=res, size=S * 2))); n = photo(src, 'nor_gl', res, S * 2); half = lambda q: q.reshape(S, 2, S, 2).mean((1, 3))
    n = n * 2 - 1; n[..., :2] *= k; n /= np.linalg.norm(n, axis=-1, keepdims=True); a = a / blur(a, S / 3) * a.mean()
    h = stretch(h - blur(h, S / 2.5) * .8); save(name, half(n[..., 0]) * .5 + .5, half(n[..., 1]) * .5 + .5, half(h), half(mean_half(a)))
def dirt(): ground('wr_dirt', 'rocky_trail_02', 1.15, 2.)
def mud(): ground('wr_mud', 'brown_mud_03', 1., 1.3)
def gravel():
    ground('wr_gravel', 'red_dirt_mud_01', 1.1, 1.5); S = 1024
    # the hue of each stone against the mean: grey gravel, red gravel ... by the tint
    a = linear(photo('red_dirt_mud_01', res='2k', size=S * 2)).reshape(S, 2, S, 2, 3).mean((1, 3)); a = a / np.dstack([blur(a[..., c], 200) for c in range(3)]); g = lum(a)[..., None]
    a = np.clip((g + (a - g) * .55) * .42, 0, 1); a = np.where(a <= .0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - .055); p = f'{OUT}/wr_gravel/albedo.jpg'
    Image.fromarray((a * 255 + .5).astype(np.uint8)).save(p, quality=90); done(p, False)
def sand():
    S = 512; px = S / 3.; y, x = np.mgrid[0:S, 0:S] / S; warp = noise(S, 60, 60, 4, 3) * .020 + noise(S, 17, 17, 5, 2) * .0035
    p = (y + warp) * 25 + x * 2; q = p % 1; rip = np.where(q < .68, q / .68, (1 - q) / .32)  # (long windward, short lee sides)
    rip = blur(rip.astype(np.float32), 1.6) * smooth(-1.2, .3, noise(S, 70, 70, 6, 2)); a = lum(linear(photo('dense_sand', res='1k', size=S))); a = a / blur(a, 90); g = noise(S, 1.0, 1.0, 8, 2)
    h = rip * .012 * px * 1.0 + g * .10 + noise(S, 9, 9, 9, 3) * .22; X, Y = normal(h, 1.25); save('wr_sand', X, Y, stretch(rip * .7 + noise(S, 9, 9, 9, 3) * .10), mean_half(a * (1 + g * .10) * (.93 + .14 * rip)))
def snow():
    S = 1024; r = np.random.default_rng(2); fine = noise(S, 2.2, 2.2, 11, 2); mid = noise(S, 14, 14, 12, 4); wide = noise(S, 60, 60, 13, 3)
    # crumbs: little clods thrown about, each a dome, thicker in some places
    n = 5200; P = r.random((n, 2)) * S; R = np.exp(r.normal(np.log(3.4), .55, n)).clip(1.6, 17); keep = smooth(-.6, 1.2, wide[P[:, 0].astype(int), P[:, 1].astype(int)]) > r.random(n) * .9; h = np.zeros((S, S), np.float32)
    for (cy, cx), q in zip(P[keep], R[keep]):
        m = int(q * 1.5) + 2; yy, xx = np.mgrid[-m:m + 1, -m:m + 1]; u = r.uniform(.7, 1.35); an = r.uniform(0, 3.1); c, s = np.cos(an), np.sin(an); th = np.arctan2(yy, xx); f1, f2 = r.uniform(0, 6.3, 2); e = np.hypot((xx * c + yy * s) * u, (yy * c - xx * s) / u) / q * (1 + .10 * np.sin(th * 3 + f1) + .10 * np.sin(th * 5 + f2))
        d = np.sqrt(np.clip(1 - e * e, 0, 1)) * q * .75; iy = (int(cy) + yy) % S; ix = (int(cx) + xx) % S; h[iy, ix] = np.maximum(h[iy, ix], d)
    c = blur(h, .7); base = mid * 1.6 + fine * .38 + wide * 2.0; X, Y = normal(base + c * 1.3, .55); al = 1 - .10 * smooth(.3, 2, blur(c, 5)) * (c < .4) + .02 * fine; sp = noise(S, .5, .5, 17, 1)
    save('wr_snow', X, Y, stretch(base * .5 + c * 1.1), np.clip(.5 * al + .06 * smooth(2.2, 3.4, sp), 0, 1))
def ice():
    S = 1024; r = np.random.default_rng(5); y, x = np.mgrid[0:S, 0:S].astype(np.float32)
    # cracks: edges between cells of a warped plane, at two sizes, some wide and white, many hairs
    def cells(n, sd, w):
        q = np.random.default_rng(sd).random((n, 2)) * S; q = np.concatenate([q + (i * S, j * S) for i in (-1, 0, 1) for j in (-1, 0, 1)]); t = cKDTree(q); yy = y + noise(S, 40, 40, sd + 1, 3) * w; xx = x + noise(S, 40, 40, sd + 2, 3) * w
        d, i = t.query(np.stack([yy.ravel(), xx.ravel()], 1), k=2, workers=4); a, b = q[i[:, 0]], q[i[:, 1]]; e = ((d[:, 1] ** 2 - d[:, 0] ** 2) / np.maximum(2 * np.hypot(*(a - b).T), 1e-3)).reshape(S, S)
        key = np.sort(i % n, 1); z = ((key[:, 0] * 7919 + key[:, 1] * 104729) % 1009 / 1009.).reshape(S, S); return e, z
    e1, z1 = cells(9, 21, 9); e2, z2 = cells(46, 31, 6); f = noise(S, 5, 5, 40, 3)
    c = np.exp(-(e1 / (1.0 + 3.0 * z1 ** 3)) ** 2) * (.55 + .45 * z1); c = np.maximum(c, np.exp(-(e2 / .9) ** 2) * (z2 > .55) * .55 * z2); feather = np.exp(-e1 / (5 + 22 * z1)) * (z1 > .5) * smooth(-.4, 1.6, f) * .5
    c = np.clip(np.maximum(c, feather), 0, 1)
    # scratches: long thin lines along the driving direction, a little askew
    s = np.zeros((S, S), np.float32); yy = np.arange(S)
    for k in range(230):
        L = int(r.uniform(90, 900)); y0 = r.integers(S); xs = r.random() * S + (np.arange(L) - L / 2) * r.normal(0, .035) + 6 * np.sin(np.arange(L) / L * 3.1) * r.normal(); v = np.sin(np.linspace(0, np.pi, L)) ** .4 * r.uniform(.25, 1.) ** 1.4
        i0 = np.floor(xs).astype(int); fr = xs - i0; Y0 = (y0 + np.arange(L)) % S
        np.maximum.at(s, (Y0, i0 % S), v * (1 - fr)); np.maximum.at(s, (Y0, (i0 + 1) % S), v * fr)
    frost = smooth(-.2, 1.9, noise(S, 70, 70, 50, 6, .62) + .35 * noise(S, 3, 3, 51, 2)); bub = np.zeros((S, S), np.float32)
    for k in range(900):
        q = r.uniform(1., 4.5); cy, cx = r.random(2) * S; m = int(q) + 2; yy, xx = np.mgrid[-m:m + 1, -m:m + 1]; e = np.hypot(yy, xx) / q; iy = (int(cy) + yy) % S; ix = (int(cx) + xx) % S; bub[iy, ix] = np.maximum(bub[iy, ix], np.clip(1.4 - e * 1.4, 0, 1) * r.uniform(.3, 1))
    gate = smooth(.2, 1.4, noise(S, 50, 50, 60, 2)); deep = .5 + noise(S, 110, 110, 61, 4) * .15 + bub * gate * .35; save('wr_ice', s, c, frost, np.clip(deep, 0, 1), exact=True)
def cracks():
    S = 1024; px = S / 12.; y, x = np.mgrid[0:S, 0:S].astype(np.float32); r = np.random.default_rng(9); wb = noise(S, 5, 5, 71, 3)
    # long cracks up the picture and across, where frost and wheels have pulled the road apart
    c = np.zeros((S, S), np.float32)
    for k in range(7):
        n = np.cumsum(r.standard_normal(S)); n -= np.linspace(n[0], n[-1], S); n = nd.gaussian_filter1d(n, 5, mode='wrap'); p = r.random() * S + n * r.uniform(.6, 1.6); g = smooth(-.5, .6, noise(S, 90, 90, 80 + k, 2)[:, 0])
        d = np.abs((x - p[:, None] + S / 2) % S - S / 2) + wb * .5; w = (.7 + 1.5 * smooth(-.5, 1.8, noise(S, 30, 30, 90 + k, 2)[:, 0]))[:, None]; q = np.exp(-(d / w) ** 2) * g[:, None]; c = np.maximum(c, q if k < 4 else q.T)
    # alligator cracks: small cells in a few places
    n = 2600; q = r.random((n, 2)) * S; Q = np.concatenate([q + (i * S, j * S) for i in (-1, 0, 1) for j in (-1, 0, 1)]); d, i = cKDTree(Q).query(np.stack([(y + wb * 1.6).ravel(), (x + noise(S, 5, 5, 72, 3) * 1.6).ravel()], 1), k=2, workers=4); a, b = Q[i[:, 0]], Q[i[:, 1]]
    e = ((d[:, 1] ** 2 - d[:, 0] ** 2) / np.maximum(2 * np.hypot(*(a - b).T), 1e-3)).reshape(S, S); where = smooth(.7, 1.5, noise(S, 60, 45, 73, 3)); al = np.exp(-(e / 1.1) ** 2) * where; lost = ((i[:, 0] % n) % 11 == 0).reshape(S, S) * smooth(1.3, 1.9, noise(S, 60, 45, 73, 3)) * smooth(.5, 2., e)
    st = sum(nd.gaussian_filter(r.standard_normal((S, S)).astype(np.float32), (l, w), mode='wrap') / k for w, l, k in ((1.5, 120, .0205), (4, 200, .0098), (11, 300, .0048))); st = np.clip(.5 + st / st.std() * .2, 0, 1)
    save('wr_cracks', c, np.clip(al * .8 + lost, 0, 1), st, np.clip(.5 + noise(S, 45, 45, 74, 6) * .2, 0, 1), exact=True)


# ---- the kit's own trim sheet and its signs --------------------------------------------------------------------------
# name: (top, bottom) px of 2048, 512 px a metre, 4 m along u: as tr_trackside has it (tools/real/road/meshes.py)
STRIPS = {'stone': (0, 1024), 'log': (1024, 1344), 'straw': (1344, 1792), 'cut': (1792, 2048)}
def trim():
    W = 2048; alb = np.zeros((W, W, 3), np.float32); hg = np.zeros((W, W), np.float32)
    def tile(a, y0, y1, scale):
        # (a picture `scale` m wide, laid over 4 m a whole number of times)
        k = max(1, round(4 / scale)); w = -(-W // k); f = lambda q, z: np.asarray(Image.fromarray((np.clip(q, 0, 1) * 255).astype(np.uint8)).resize(z, Image.LANCZOS)).astype(np.float32) / 255
        q = f(a, (w, w)); q = np.tile(q, (3, k, 1) if q.ndim == 3 else (3, k))[:y1 - y0]; return f(q, (W, y1 - y0))
    y0, y1 = STRIPS['stone']; a = linear(photo('stacked_stone_wall', res='2k')); g = lum(a)[..., None]; a = np.clip((g + (a - g) * .16) * np.array([1.95, 1.95, 1.82], np.float32), 0, 1); alb[y0:y1] = tile(a ** (1 / 2.2), y0, y1, 2.); hg[y0:y1] = tile(height('stacked_stone_wall', '2k'), y0, y1, 2.) * 26
    y0, y1 = STRIPS['log']; a = np.rot90(linear(photo('bark_brown_02', res='2k'))); g = lum(a)[..., None]; a = np.clip((g + (a - g) * .45) * 1.25, 0, 1); alb[y0:y1] = tile(a ** (1 / 2.2), y0, y1, 1.); hg[y0:y1] = tile(np.rot90(height('bark_brown_02', '2k')), y0, y1, 1.) * 14
    y0, y1 = STRIPS['straw']; a = np.rot90(lum(linear(photo('thatch_roof_angled', res='2k'))))[..., None]; a = a / a.mean(); a = np.clip(a ** 1.25 * np.array([.50, .35, .125], np.float32), 0, 1); alb[y0:y1] = tile(a ** (1 / 2.2), y0, y1, .8); hg[y0:y1] = tile(np.rot90(height('thatch_roof_angled', '2k')), y0, y1, .8) * 12
    # sawn ends of logs: rings, cracks, 8 of half a metre
    y0, y1 = STRIPS['cut']; h = y1 - y0; y, x = np.mgrid[0:h, 0:W]; k = x // 256; r = np.hypot((x % 256) - 128 + 6 * np.sin(y / 31 + k), y - h / 2 + 5 * np.sin(x / 27 + k)) / 128; n = noise(W, 3, 3, 201, 3)[:h]; th = np.arctan2(y - h / 2, (x % 256) - 128)
    c = .46 + .07 * np.sin(r * 58 + n * .8) + .03 * n - .28 * smooth(.82, .95, r) - .35 * np.exp(-((np.sin(th * 3 + k * 1.7) - .97) / .012) ** 2) * (r > .15); alb[y0:y1] = np.dstack([c * 1.06, c * .86, c * .62]); hg[y0:y1] = c * 4
    nx, ny = normal(hg, .8); nz = np.sqrt(np.clip(1 - (nx * 2 - 1) ** 2 - (ny * 2 - 1) ** 2, 0, 1)) * .5 + .5; d = f'{OUT}/wr_trim'; os.makedirs(d, exist_ok=True)
    for f, a, nrm in (('albedo', alb, False), ('normal', np.dstack([nx, ny, nz]), True)):
        p = f'{d}/{f}.jpg'; Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(p, quality=91); imp(p, nrm); print(p, os.path.getsize(p) // 1024, 'KB')

def signs():
    import importlib.util, io
    from PIL import ImageDraw, ImageFont
    sp = importlib.util.spec_from_file_location('road_tex', os.path.join(os.path.dirname(os.path.abspath(__file__)), '../road/textures.py')); rt = importlib.util.module_from_spec(sp); sp.loader.exec_module(rt)
    font = rt.woff(rt.FONT); K = 4; C = 128 * K; im = Image.new('RGBA', (C * 8, C * 8), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    F = lambda px: ImageFont.truetype(io.BytesIO(font), int(px * K)); WHITE = (238, 238, 232, 255); BLACK = (18, 18, 19, 255); RED = (184, 22, 26, 255); YEL = (240, 184, 20, 255); BLUE = (22, 62, 138, 255); GREEN = (20, 104, 58, 255); ORA = (226, 92, 22, 255)
    def P(cx, cy, pts, fill): d.polygon([((cx + .5 + x) * C, (cy + .5 + y) * C) for x, y in pts], fill=fill)
    def R(x0, y0, x1, y1, fill, r=0, out=None, w=0): d.rounded_rectangle([x0 * C, y0 * C, x1 * C - 1, y1 * C - 1], r * C, fill=fill, outline=out, width=int(w * C))
    def T(x, y, t, px, fill, a='mm'): d.text((x * C, y * C), t, font=F(px), fill=fill, anchor=a)
    def L(cx, cy, pts, fill, w): d.line([((cx + .5 + x) * C, (cy + .5 + y) * C) for x, y in pts], fill=fill, width=int(w * C), joint='curve')
    def arrow(cx, cy, pts, fill, w=.13, head=.17):
        L(cx, cy, pts, fill, w); (x0, y0), (x1, y1) = pts[-2], pts[-1]; u = np.array([x1 - x0, y1 - y0]); u = u / np.linalg.norm(u); n = np.array([-u[1], u[0]]); e = np.array([x1, y1]); P(cx, cy, [tuple(e + u * head * 1.05), tuple(e + n * head), tuple(e - n * head)], fill)
        x, y = pts[0]; d.ellipse([((cx + .5 + x) - w / 2) * C, ((cy + .5 + y) - w / 2) * C, ((cx + .5 + x) + w / 2) * C, ((cy + .5 + y) + w / 2) * C], fill=fill)
    # 0: boards of chevrons (red and white, yellow and black), rally arrows
    for k, (bg, fg) in enumerate(((RED, WHITE), (RED, WHITE), (YEL, BLACK), (YEL, BLACK))):
        R(k, 0, k + 1, 1, bg); m = 1 if k % 2 == 0 else -1
        for o in ((0,) if k > 1 else (-.25, .25)): z = 1.45 if k > 1 else 1; P(k, 0, [(m * (x * z + o), y) for x, y in ((-.21, -.42), (-.01, -.42), (.20, 0), (-.01, .42), (-.21, .42), (.0, 0))], fg)
        if k > 1: d.rectangle([k * C + 6 * K, 6 * K, (k + 1) * C - 6 * K, C - 6 * K], outline=BLACK, width=3 * K)
    for k in range(4):
        R(4 + k, 0, 5 + k, 1, WHITE, .06, RED, .055); m = 1 if k % 2 == 0 else -1
        arrow(4 + k, 0, [(m * x, y) for x, y in (((-.16, .30), (-.16, -.05), (-.10, -.15), (.0, -.18), (.12, -.18)) if k < 2 else ((-.20, .30), (-.20, -.08), (-.12, -.22), (.0, -.26), (.12, -.22), (.18, -.08), (.18, .08)))], BLACK)
    # 1: easy bends, caution, a crest, triangles
    for k in range(2): R(k, 1, k + 1, 2, WHITE, .06, RED, .055); m = 1 if k == 0 else -1; arrow(k, 1, [(m * x, y) for x, y in ((-.10, .31), (-.10, .08), (-.04, -.06), (.08, -.17))], BLACK)
    R(2, 1, 3, 2, YEL, .06, BLACK, .04); T(2.5, 1.5, '!!', 104, BLACK); R(3, 1, 4, 2, YEL, .06, BLACK, .04); P(3, 1, [(-.36, .26), (-.10, .22), (.04, -.02), (.16, -.04), (.16, .26)], BLACK); L(3, 1, [(.02, -.17), (.20, -.26), (.36, -.20)], BLACK, .05)
    def tri(cx, cy):
        q = [(0, -.44), (.47, .38), (-.47, .38)]; P(cx, cy, q, RED); P(cx, cy, [(0, -.29), (.335, .295), (-.335, .295)], WHITE)
    for k in range(4, 8): tri(k, 1)
    for m in (-1, 1): L(4, 1, [(m * .09 + .05 * np.sin(t * 9), .24 - t * .2) for t in np.linspace(0, 1, 14)], BLACK, .03)
    P(4, 1, [(-.12, .02), (-.09, -.10), (.09, -.10), (.12, .02), (.12, .07), (-.12, .07)], BLACK); P(5, 1, [(.20, .26), (.20, -.02), (.08, .02), (.02, .14), (-.04, .26)], BLACK); [P(5, 1, [(x - r, y), (x, y - r), (x + r, y + r * .3), (x, y + r)], BLACK) for x, y, r in ((-.06, .0, .045), (-.12, .10, .05), (-.16, .22, .05))]
    P(6, 1, [(-.15, .02), (-.05, -.03), (.08, -.04), (.13, -.15), (.18, -.15), (.17, -.08), (.12, .02), (.10, .10), (.15, .24), (.12, .25), (.06, .12), (-.06, .10), (-.12, .25), (-.15, .25), (-.12, .10)], BLACK); L(6, 1, [(.15, -.15), (.19, -.23)], BLACK, .015); L(6, 1, [(.15, -.15), (.11, -.23)], BLACK, .015)
    arrow(7, 1, [(-.06, .24), (-.06, .10), (.05, .0), (.05, -.10)], BLACK, .05, .06)
    # 2: distances, kilometres
    for k, t in enumerate(('300', '200', '100', '50')): R(k, 2, k + 1, 3, WHITE, .04, BLACK, .03); T(k + .5, 2.44, t, 74 if len(t) > 2 else 90, BLACK); [P(k, 2, [(-.38 + j * .20, .43), (-.30 + j * .20, .43), (-.22 + j * .20, .30), (-.30 + j * .20, .30)], RED) for j in range(4 - k if k < 3 else 1)]
    for k in range(4): R(4 + k, 2, 5 + k, 3, YEL, .10, BLACK, .025); T(4.5 + k, 2.42, str(k + 1), 86, BLACK); T(4.5 + k, 2.84, 'KM', 30, BLACK)
    # 3: start, finish, stop, time control
    R(0, 3, 2, 4, GREEN, .05); T(1, 3.52, 'START', 92, WHITE); R(2, 3, 4, 4, RED, .05); T(3, 3.52, 'FINISH', 88, WHITE); d.ellipse([4.02 * C, 3.02 * C, 4.98 * C, 3.98 * C], fill=RED); T(4.5, 3.51, 'STOP', 52, WHITE)
    d.ellipse([5.02 * C, 3.02 * C, 5.98 * C, 3.98 * C], fill=YEL); d.ellipse([5.20 * C, 3.20 * C, 5.80 * C, 3.80 * C], outline=BLACK, width=5 * K); L(5, 3, [(0, -.18), (0, 0), (.13, .08)], BLACK, .04)
    d.ellipse([6.02 * C, 3.02 * C, 6.98 * C, 3.98 * C], fill=RED); [R(6.26 + i * .12, 3.28 + j * .11, 6.38 + i * .12, 3.39 + j * .11, WHITE if (i + j) % 2 else BLACK) for i in range(4) for j in range(4)]; tri(7, 3); [L(7, 3, [(np.sin(a) * -.16, .10 - np.cos(a) * -.16), (np.sin(a) * .16, .10 - np.cos(a) * .16)], (40, 110, 170, 255), .03) for a in (0, np.pi / 3, 2 * np.pi / 3)]
    # 4: tapes: red and white, yellow and black
    for r, (a, b) in enumerate(((RED, WHITE), (YEL, BLACK))):
        R(0, 4 + r * .5, 8, 4.5 + r * .5, b)
        for k in range(-1, 16): d.polygon([((k + q) * .5 * C, y * C) for q, y in ((.25, 4.5 + r * .5), (.75, 4.5 + r * .5), (1.05, 4 + r * .5), (.55, 4 + r * .5))], fill=a)
    # 5: barrier net, boards for the spectators
    n = Image.new('RGBA', (2 * C, C), (226, 92, 22, 0)); e = ImageDraw.Draw(n)
    for k in range(17): x = k * C / 8; e.rectangle([x - 5, 0, x + 5, C], fill=ORA)
    for k in range(9): y = k * C / 8; e.rectangle([0, y - (11 if k % 8 == 0 else 6), 2 * C, y + (11 if k % 8 == 0 else 6)], fill=ORA)
    im.paste(n, (0, 5 * C)); R(2, 5, 4, 6, GREEN, .05); T(3, 5.36, 'SPECTATORS', 50, WHITE); arrow(2.5, 5.28, [(-.2, 0), (.25, 0)], WHITE, .07, .10); R(4, 5, 6, 6, RED, .05); T(5, 5.34, 'DANGER', 66, WHITE); T(5, 5.74, 'KEEP BEHIND THE TAPE', 25, WHITE); tri(6, 5); L(6, 5, [(-.2, .22), (-.05, .10), (.05, .16), (.2, .02)], (40, 110, 170, 255), .05); L(6, 5, [(-.2, .10), (-.05, -.02), (.05, .04), (.16, -.05)], (40, 110, 170, 255), .04)
    R(7, 5, 8, 6, BLUE, .05); T(7.5, 5.42, 'i', 100, WHITE)
    # 6, 7: cloth for the arches, 8 m a row
    R(0, 6, 8, 7, (14, 40, 104, 255)); T(4, 6.52, 'TRACK RUSH RALLY', 104, WHITE); [P(k, 6, [(q * .1 - .30, .30), (q * .1 - .18, .30), (q * .1 + .06, -.30), (q * .1 - .06, -.30)], YEL) for k in (0, 7) for q in (0, 2, 4)]
    R(0, 7, 4, 8, GREEN); T(2, 7.52, 'START', 108, WHITE); R(4, 7, 8, 8, RED); T(6, 7.52, 'FINISH', 108, WHITE); [R(x + i * .125, 7 + j * .125, x + .125 + i * .125, 7.125 + j * .125, WHITE if (i + j) % 2 else BLACK) for x in (0, 3.625, 4, 7.625) for i in range(3) for j in range(8)]
    a = np.asarray(im.resize((1024, 1024), Image.LANCZOS)).astype(np.float32) / 255; g = noise(1024, 30, 30, 301, 6); f = noise(1024, 2, 2, 302, 3)
    a[..., :3] = np.clip(a[..., :3] * (.93 + .035 * g[..., None] + .012 * f[..., None]) - .10 * np.clip(g - 1.5, 0, 1)[..., None], 0, 1)
    save('wr_signs', a[..., 0], a[..., 1], a[..., 2], a[..., 3], best=False)


if __name__ == '__main__':
    what = sys.argv[1:] or ['all']; names = ['tracks', 'dirt', 'gravel', 'sand', 'snow', 'ice', 'mud', 'cracks', 'trim', 'signs']
    for n in names:
        if n in what or 'all' in what: globals()[n]()

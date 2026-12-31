"""signs.py (v8.3): the picture of all signs of the towns -> assets/real/tex/tr_town/signs.png (2048 x 2048).

  /opt/bpyenv/bin/python tools/real/town/signs.py

Rows 0-3: 4 x 4 posters 512 x 256 (billboards, screens, banners); rows 4-7: 4 x 4 neon words 512 x 128 on black;
the lowest quarter: 16 upright signs 128 x 512. Every name is invented. Fonts: Inter, DejaVu, FreeFont (free licences).
"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/real/tex/tr_town/signs.png")
F = {"black": "/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf", "light": "/usr/share/fonts/opentype/inter/Inter-ExtraLight.otf",
     "bold": "/usr/share/fonts/opentype/inter/Inter-Bold.otf", "serif": "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
     "ital": "/usr/share/fonts/opentype/inter/Inter-SemiBoldItalic.otf", "script": "/usr/share/fonts/truetype/liberation/LiberationSerif-Italic.ttf"}


def fit(d, text, font, w, h):
    s = int(h)
    while s > 8:
        f = ImageFont.truetype(F[font], s)
        b = d.textbbox((0, 0), text, font=f)
        if b[2] - b[0] <= w and b[3] - b[1] <= h:
            return f, b
        s -= 2
    return f, b


def put(im, text, font, box, col):
    d = ImageDraw.Draw(im)
    f, b = fit(d, text, font, box[2] - box[0], box[3] - box[1])
    x = (box[0] + box[2] - b[2] - b[0]) / 2
    y = (box[1] + box[3] - b[3] - b[1]) / 2
    d.text((x, y), text, font=f, fill=col)


def shade(w, h, a, b, way=0):
    g = Image.linear_gradient("L").resize((w, h)) if way == 0 else Image.linear_gradient("L").rotate(90).resize((w, h))
    return Image.composite(Image.new("RGB", (w, h), b), Image.new("RGB", (w, h), a), g)


# name, line under it, colours from top to bottom, colour of the words, font, motif
POSTERS = [("VELTRA", "tyres that hold the line", (18, 20, 26), (54, 14, 18), (255, 214, 40), "black", "wheel"),
           ("Kolibri", "COLA  -  ice cold", (208, 24, 34), (140, 8, 20), (255, 255, 255), "ital", "bubbles"),
           ("ZEPHYRA AIR", "42 cities nonstop", (26, 96, 190), (150, 205, 240), (255, 255, 255), "bold", "clouds"),
           ("MERIDIO", "private bank since 1884", (12, 38, 34), (8, 22, 24), (214, 182, 110), "serif", "lines"),
           ("lumavo", "the phone that sees in the dark", (66, 20, 130), (232, 60, 130), (255, 255, 255), "black", "disc"),
           ("TORVANA", "time, exactly", (14, 14, 16), (44, 46, 52), (235, 235, 230), "light", "watch"),
           ("CASA ORIOLE", "furniture for life", (232, 222, 202), (214, 190, 150), (60, 40, 30), "serif", "lines"),
           ("NORTA", "clean power for the city", (0, 128, 92), (150, 220, 90), (255, 255, 255), "black", "bolt"),
           ("ORBIQ", "new season - every night 21:00", (8, 10, 40), (20, 90, 200), (120, 240, 255), "black", "disc"),
           ("BRISA", "ice tea with lemon", (250, 206, 40), (244, 140, 30), (120, 40, 20), "ital", "bubbles"),
           ("TRACK RUSH", "race weekend", (20, 22, 28), (20, 22, 28), (255, 255, 255), "ital", "flag"),
           ("GRANVIA", "hotels  *****", (90, 16, 32), (40, 6, 18), (240, 210, 160), "serif", "lines"),
           ("HALDEN", "tools for builders", (244, 150, 20), (236, 120, 10), (20, 20, 22), "black", "bolt"),
           ("Soleva", "sun cream", (90, 200, 220), (252, 230, 160), (20, 70, 120), "ital", "sun"),
           ("RADIO DRIFT", "98.4 fm", (240, 40, 90), (120, 20, 160), (255, 250, 230), "black", "wave"),
           ("PIXELHAUS", "play tonight", (10, 60, 60), (10, 10, 30), (80, 255, 170), "black", "grid")]
NEON = [("HOTEL AURORA", (255, 60, 70)), ("Bar Nocturne", (90, 200, 255)), ("CINEMA ROYAL", (255, 190, 60)), ("SUSHI KAZE", (255, 70, 60)),
        ("Club Ultramar", (230, 60, 255)), ("NOODLE MOON", (255, 150, 40)), ("OPEN 24 H", (60, 255, 140)), ("Karaoke Lola", (255, 80, 190)),
        ("PHARMA +", (50, 255, 110)), ("PIZZA BELLO", (255, 60, 40)), ("CASINO ORION", (255, 200, 80)), ("Jazz Cellar", (100, 140, 255)),
        ("GRAND HOTEL", (255, 214, 150)), ("CENTRAL", (240, 246, 255)), ("FUNLAND", (255, 220, 60)), ("PIER PAVILION", (255, 170, 90))]
UPRIGHT = [("HOTEL", (255, 50, 60)), ("BAR", (80, 200, 255)), ("CINEMA", (255, 180, 60)), ("RAMEN", (255, 90, 40)), ("CLUB", (230, 70, 255)),
           ("PARK", (60, 130, 255)), ("SAUNA", (255, 120, 60)), ("DINER", (255, 60, 90)), ("DISCO", (120, 90, 255)), ("CAFE", (255, 200, 130)),
           ("TAXI", (255, 215, 50)), ("GYM", (80, 255, 170)), ("ARCADE", (60, 240, 255)), ("BOWL", (255, 80, 60)), ("BOOKS", (255, 235, 190)), ("GRILL", (255, 110, 30))]


def motif(im, kind, col, rng):
    w, h = im.size
    o = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(o)
    c = lambda a: tuple(col) + (a,)
    if kind == "wheel":
        for r, a, t in ((118, 160, 26), (74, 110, 6), (20, 200, 20)):
            d.ellipse([w - 90 - r, h / 2 - r, w - 90 + r, h / 2 + r], outline=c(a), width=t)
    elif kind == "bubbles":
        for _ in range(46):
            r = rng.uniform(4, 26)
            x, y = rng.uniform(0, w), rng.uniform(0, h)
            d.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255, 90), fill=(255, 255, 255, 26), width=2)
    elif kind == "clouds":
        for _ in range(26):
            r = rng.uniform(16, 50)
            x, y = rng.uniform(0, w), h - rng.uniform(0, 60)
            d.ellipse([x - r * 1.6, y - r * .7, x + r * 1.6, y + r * .7], fill=(255, 255, 255, 70))
    elif kind == "lines":
        d.rectangle([14, 14, w - 15, h - 15], outline=c(190), width=3)
        d.rectangle([24, 24, w - 25, h - 25], outline=c(90), width=1)
    elif kind == "disc":
        for i in range(9):
            r = 20 + i * 18
            d.ellipse([w * .8 - r, h * .5 - r, w * .8 + r, h * .5 + r], outline=(255, 255, 255, 130 - i * 13), width=5)
    elif kind == "watch":
        d.ellipse([w - 190, 38, w - 10, 218], outline=c(200), width=9)
        d.line([w - 100, 128, w - 100, 66], fill=c(230), width=6)
        d.line([w - 100, 128, w - 58, 150], fill=c(230), width=6)
    elif kind == "bolt":
        d.polygon([(w - 120, 10), (w - 40, 10), (w - 86, 110), (w - 30, 110), (w - 140, 250), (w - 110, 146), (w - 160, 146)], fill=(255, 255, 255, 70))
    elif kind == "sun":
        d.ellipse([w - 150, -60, w + 40, 130], fill=(255, 240, 150, 220))
    elif kind == "wave":
        for x in range(0, w, 14):
            r = 20 + 80 * abs(rng.random() * rng.random() + .1)
            d.rectangle([x, h - r * .7, x + 8, h], fill=(255, 255, 255, 90))
    elif kind == "grid":
        for x in range(0, w, 32):
            for y in range(0, h, 32):
                if rng.random() < .28:
                    d.rectangle([x + 2, y + 2, x + 29, y + 29], fill=c(int(rng.uniform(20, 110))))
    elif kind == "flag":
        for x in range(0, w, 26):
            for k in range(2):
                for y0 in (0, h - 52):
                    if (x // 26 + k) % 2 == 0:
                        d.rectangle([x, y0 + k * 26, x + 25, y0 + k * 26 + 25], fill=(240, 240, 240, 230))
    im.paste(Image.alpha_composite(im.convert("RGBA"), o).convert("RGB"))


def neon(w, h, draw, col):
    """Words of light tubes: a bright line, a halo."""
    m = Image.new("L", (w, h), 0)
    draw(m)
    line = m.filter(ImageFilter.GaussianBlur(1.0))
    halo = m.filter(ImageFilter.GaussianBlur(9)).point(lambda v: min(255, int(v * 0.8)))
    im = Image.new("RGB", (w, h), (7, 7, 9))
    im = Image.composite(Image.new("RGB", (w, h), tuple(int(c * .55) for c in col)), im, halo)
    hot = tuple(int(c * .55 + 255 * .45) for c in col)
    return Image.composite(Image.new("RGB", (w, h), hot), im, line)


def main():
    rng = random.Random(4)
    im = Image.new("RGB", (2048, 2048), (0, 0, 0))
    for i, (name, line, a, b, col, font, mo) in enumerate(POSTERS):
        p = shade(512, 256, a, b)
        motif(p, mo, col, rng)
        put(p, name, font, (34, 58, 478, 160), col)
        put(p, line, "bold", (70, 176, 442, 206), col)
        im.paste(p, ((i % 4) * 512, (i // 4) * 256))
    for i, (name, col) in enumerate(NEON):
        n = neon(512, 128, lambda m: put(m, name, ["black", "script", "bold", "ital"][i % 4] if name.isupper() else "script", (26, 26, 486, 102), 255), col)
        im.paste(n, ((i % 4) * 512, 1024 + (i // 4) * 128))
    for i, (name, col) in enumerate(UPRIGHT):
        def letters(m):
            k = 460 / len(name)
            for j, ch in enumerate(name):
                put(m, ch, "black", (22, 26 + j * k, 106, 26 + (j + 1) * k - 10), 255)
        n = neon(128, 512, letters, col)
        ImageDraw.Draw(n).rectangle([5, 5, 122, 506], outline=col, width=3)
        im.paste(n, (i * 128, 1536))
    im.save(OUT)


main()

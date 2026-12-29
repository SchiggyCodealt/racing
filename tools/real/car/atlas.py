"""atlas.py: a car's texture (2048 x 1024): lettering, numbers, labels, the display. The Racer's is assets/real/cars/car_atlas.png;
every other car has its own, car_atlas_<car>.png, laid out alike, with its number, its driver's helmet and its tyres' names
(STYLE: what a car's script may change; `extra(tools)` draws into the free region EXTRA what only this car needs).
RGB = colour (sRGB), A = how much of it covers what lies under it. Regions are (u0, u1, v0, v1), v down as in Godot; they
are used by the parts' own UVs, by the paint's decals (car_real.gdshader `decal_*`, racer.py DECALS) and by the display.
Every name on it is invented: no real brand.      /opt/bpyenv/bin/python tools/real/car/atlas.py <out.png>"""
import math
import os
import sys

W, H = 2048, 1024
FONTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/fonts/")


def reg(x0, y0, x1, y1):
	return (x0 / W, x1 / W, y0 / H, y1 / H)


SIDEWALL = reg(0, 4, 2048, 124)
HELMET = reg(0, 128, 1024, 640)
ROUNDEL = reg(1024, 128, 1280, 384)       # the race number's disc
WORDMARK = reg(1284, 128, 2044, 224)      # TRACK RUSH, white
WORDMARK_DARK = reg(1284, 228, 2044, 324) # the same in near-black
TYRES = reg(1284, 328, 1660, 384)         # RUSH TYRES
OIL = reg(1664, 328, 2044, 384)           # RUSH OIL
TOW = reg(1024, 388, 1152, 452)
ESTOP = reg(1156, 388, 1220, 452)
KILL = reg(1224, 388, 1288, 452)
FUEL = reg(1292, 388, 1420, 452)
JACK = reg(1424, 388, 1488, 452)
LIFT = reg(1492, 388, 1620, 452)
CHECK = reg(1624, 388, 1752, 452)         # the scrutineers' sticker
WARN = reg(1756, 388, 2044, 452)
WHEEL_LABELS = reg(0, 640, 512, 848)
SWITCHES_R = reg(512, 640, 912, 842)
SWITCHES_L = reg(912, 640, 1312, 842)
EXTINGUISHER = reg(1312, 640, 1490, 842)
BOX_LABEL = reg(1490, 640, 1690, 752)
BELT_LABEL = reg(1690, 640, 1800, 752)
DIGITS = reg(0, 856, 1200, 1016)          # 0-9 N R, 12 cells
SCREEN_A = reg(1216, 850, 1576, 1022)     # the steering wheel's display: what never changes
SCREEN_B = reg(1580, 850, 1980, 990)      # the dash's
BLANK = (2016 / W, 1008 / H)
EXTRA = reg(1024, 456, 2044, 636)         # free: a car's own signs (STYLE["extra"])

STYLE = {"number": "1", "tyre": "GP SLICK", "size": "300/68 R18   SOFT",
	"disc": (244, 244, 242), "digits": (17, 17, 19),  # the number's disc
	# the helmet: its shell, the lower part, the band between, a fine line; and the pattern: "wings" (the Racer's), "halves", "bands", "arrow"
	"shell": (243, 243, 243), "lower": (22, 23, 27), "band": (205, 26, 44), "line": (170, 174, 182), "pattern": "wings", "letters": (243, 243, 243),
	# the tyre's lettering, and a coloured band beside it (its colour; None: none)
	"tyre_ink": (214, 214, 208), "tyre_band": None,
	# RUSH TYRES and RUSH OIL on the paint (dark ones for a light car)
	"tyres_ink": (244, 244, 242), "oil_ink": (255, 200, 61),
	"extra": None}

WHITE, INK, RED = (244, 244, 242), (17, 17, 19), (196, 24, 34)


def draw(path, style=None):
	st = {**STYLE, **(style or {})}
	from PIL import Image, ImageDraw, ImageFont, ImageFilter
	S = 2 # drawn twice as big
	im = Image.new("RGBA", (W * S, H * S), (128, 128, 128, 0))
	d = ImageDraw.Draw(im)
	bold = lambda px: ImageFont.truetype(FONTS + "BarlowCondensed-Bold.woff2", int(px * S))
	semi = lambda px: ImageFont.truetype(FONTS + "Barlow-SemiBold.woff2", int(px * S))

	def box(r):
		return r[0] * W * S, r[2] * H * S, r[1] * W * S, r[3] * H * S

	def text(x, y, s, f, fill, anchor="mm", skew=0.0, stretch=1.0, space=0):
		"""Text about (x, y) in atlas pixels, slanted and stretched."""
		if space:
			s = (" " * 0).join(s)
		x0, y0, x1, y1 = f.getbbox(s, anchor="ls")
		w, h = x1 - x0 + 8 * S, y1 - y0 + 8 * S
		t = Image.new("L", (int(w + abs(skew) * h) + 4, int(h)), 0)
		ImageDraw.Draw(t).text((4 * S - x0, 4 * S - y0), s, font=f, fill=255, anchor="ls")
		if skew:
			t = t.transform(t.size, Image.AFFINE, (1, skew, -skew * h + (0 if skew > 0 else 0), 0, 1, 0), Image.BICUBIC)
		if stretch != 1.0:
			t = t.resize((int(t.width * stretch), t.height), Image.LANCZOS)
		bx = x * S - {"m": t.width / 2, "l": 0, "r": t.width}[anchor[0]]
		by = y * S - t.height / 2
		im.paste(Image.new("RGBA", t.size, tuple(fill) + (255,)), (int(bx), int(by)), t)

	def under(r, col):
		"""The colour the clear parts of a region fade into (no dark fringes from filtering)."""
		x0, y0, x1, y1 = (int(q) for q in box(r))
		d.rectangle((x0, y0, x1 - 1, y1 - 1), fill=tuple(col) + (0,))

	# ---- the tyre's side: outer edge on top; twice round
	under(SIDEWALL, (205, 205, 200))
	for k in range(2):
		ox = k * 1024
		grey = tuple(st["tyre_ink"])
		text(ox + 330, 66, "TRACK RUSH", bold(80), grey, skew=.18, stretch=1.45)
		text(ox + 760, 52, st["tyre"], bold(46), grey, skew=.18, stretch=1.35)
		text(ox + 762, 88, st["size"], semi(20), tuple(st["tyre_band"]) if st["tyre_band"] else grey)
		# an arrow for the way it turns
		d.polygon([(q[0] * S, q[1] * S) for q in ((ox + 925, 58), (ox + 962, 58), (ox + 962, 46), (ox + 990, 66), (ox + 962, 86), (ox + 962, 74), (ox + 925, 74))], fill=grey + (255,))
	d.rectangle((0, 112 * S, W * S, 115 * S), fill=(150, 150, 146, 255))
	if st["tyre_band"]: # (two arcs near the tread, as the soft compound's sign, and a fine ring)
		for k in range(2):
			for a0, a1 in ((40, 610), (660, 1000)):
				d.rectangle(((k * 1024 + a0) * S, 13 * S, (k * 1024 + a1) * S, 27 * S), fill=tuple(st["tyre_band"]) + (255,))
	d.rectangle((0, 12 * S, W * S, 13.5 * S), fill=(120, 120, 116, 160))

	# ---- the helmet, unrolled: its middle ahead, 360 x 180 degrees
	x0, y0, x1, y1 = box(HELMET)
	hx = lambda deg: x0 + (deg / 360 + .5) * (x1 - x0)
	hy = lambda deg: y0 + (.5 - deg / 180) * (y1 - y0)
	shell, dark, red, silver = (tuple(st[k]) for k in ("shell", "lower", "band", "line"))
	d.rectangle((x0, y0, x1, y1), fill=shell + (255,))
	pts = lambda P: [(hx(a), hy(b)) for a, b in P]
	if st["pattern"] == "wings":
		for sx in (1, -1):
			d.polygon(pts([(sx * 180, 8), (sx * 128, 14), (sx * 78, -14), (sx * 40, -32), (sx * 0, -42), (sx * 0, -90), (sx * 180, -90)]), fill=dark + (255,))
			d.polygon(pts([(sx * 180, 26), (sx * 126, 30), (sx * 74, -4), (sx * 38, -24), (sx * 0, -35), (sx * 0, -42), (sx * 40, -32), (sx * 78, -14), (sx * 128, 14), (sx * 180, 8)]), fill=red + (255,))
			d.polygon(pts([(sx * 180, 31), (sx * 125, 35), (sx * 73, -.5), (sx * 74, -4), (sx * 126, 30), (sx * 180, 26)]), fill=silver + (255,))
		# the stripe over the top: a band of constant width on the sphere
		for sg, a0 in ((1, 0), (1, 180)):
			for w, c in ((11.5, silver), (9.5, red)):
				L, R = [], []
				for i in range(0, 50):
					b = 26 + i * 1.28
					k = min(180, math.degrees(2 * math.atan(math.tan(math.radians(w / 2)) / max(math.cos(math.radians(b)), 1e-3))) / 2 * 1.0)
					k = min(k, 90)
					L.append((a0 - k, b))
					R.append((a0 + k, b))
				for off in ((0,) if a0 == 0 else (0, -360)):
					d.polygon(pts([(a + off, b) for a, b in L + R[::-1]]), fill=c + (255,))
	elif st["pattern"] == "halves": # the crown and the chin in two colours, the band runs round under the visor and up at the back
		for sx in (1, -1):
			edge = [(sx * a, 4 + 24 * (a / 180) ** 2 - 46 * math.exp(-(a / 62) ** 2)) for a in range(0, 181, 6)]
			d.polygon(pts(edge + [(sx * 180, -90), (0, -90)]), fill=dark + (255,))
			d.polygon(pts([(a, b + 9) for a, b in edge] + [(a, b - 1) for a, b in edge[::-1]]), fill=red + (255,))
			d.polygon(pts([(a, b + 13) for a, b in edge] + [(a, b + 9) for a, b in edge[::-1]]), fill=silver + (255,))
	elif st["pattern"] == "bands": # rings round the crown, a dark chin
		d.polygon(pts([(-180, -20), (180, -20), (180, -90), (-180, -90)]), fill=dark + (255,))
		for lo, hi, c in ((-18, -13, silver), (40, 52, red), (55, 59, silver), (72, 90, dark)):
			d.polygon(pts([(-180, lo), (180, lo), (180, hi), (-180, hi)]), fill=c + (255,))
	else: # "arrow": a wedge from the forehead back over the crown
		d.polygon(pts([(-180, -14), (180, -14), (180, -90), (-180, -90)]), fill=dark + (255,))
		for w0, c in ((44, silver), (39, red)):
			for a0 in (-180, 0, 180):
				e = [(min(90.0, w0 * (.35 + .65 * (q - 26) / 62) * (1 if a0 == 0 else 1.15) / max(math.cos(math.radians(q)), .02)), q) for q in range(26, 91)] # (as wide everywhere on the sphere)
				d.polygon(pts([(a0 - w, q) for w, q in e] + [(a0 + w, q) for w, q in e[::-1]]), fill=c + (255,))
	text((hx(104) / S), hy(-24) / S, "TRACK RUSH", bold(34), st["letters"], skew=.18, stretch=1.25)
	text((hx(-104) / S), hy(-24) / S, "TRACK RUSH", bold(34), st["letters"], skew=.18, stretch=1.25)
	text((hx(0) / S), hy(-56) / S, "RUSH OIL", bold(26), st["letters"], skew=.18, stretch=1.3)

	# ---- the number's disc
	under(ROUNDEL, st["disc"])
	a, b, c, e = box(ROUNDEL)
	d.ellipse((a + 6 * S, b + 6 * S, c - 6 * S, e - 6 * S), fill=tuple(st["digits"]) + (255,))
	d.ellipse((a + 11 * S, b + 11 * S, c - 11 * S, e - 11 * S), fill=tuple(st["disc"]) + (255,))
	text(1152, 256, st["number"], bold(208 if len(st["number"]) < 2 else 168), st["digits"], stretch=1.12 if len(st["number"]) < 2 else 1.0)

	# ---- names
	under(WORDMARK, WHITE)
	text(1664, 176, "TRACK RUSH", bold(108), WHITE, skew=.18, stretch=1.42)
	under(WORDMARK_DARK, INK)
	text(1664, 276, "TRACK RUSH", bold(108), INK, skew=.18, stretch=1.42)
	under(TYRES, st["tyres_ink"])
	text(1472, 356, "RUSH TYRES", bold(58), st["tyres_ink"], skew=.18, stretch=1.35)
	under(OIL, st["oil_ink"])
	text(1854, 356, "RUSH OIL", bold(58), st["oil_ink"], skew=.18, stretch=1.35)
	# ---- stickers
	def sticker(r, col, edge=None):
		a, b, c, e = box(r)
		under(r, col)
		d.rounded_rectangle((a + 2 * S, b + 2 * S, c - 2 * S, e - 2 * S), 8 * S, fill=tuple(col) + (255,), outline=edge + (255,) if edge else None, width=3 * S)
	sticker(TOW, (210, 32, 32))
	text(1076, 420, "TOW", bold(40), WHITE)
	d.polygon([(q[0] * S, q[1] * S) for q in ((1112, 412), (1126, 412), (1126, 402), (1146, 420), (1126, 438), (1126, 428), (1112, 428))], fill=WHITE + (255,))
	under(ESTOP, WHITE)
	a, b, c, e = box(ESTOP)
	d.ellipse((a + 2 * S, b + 2 * S, c - 2 * S, e - 2 * S), fill=(210, 32, 32, 255))
	d.ellipse((a + 7 * S, b + 7 * S, c - 7 * S, e - 7 * S), fill=WHITE + (255,))
	text(1188, 421, "E", bold(46), (210, 32, 32))
	under(KILL, (40, 90, 200))
	a, b, c, e = box(KILL)
	d.polygon([((a + c) / 2, b + 3 * S), (c - 2 * S, e - 4 * S), (a + 2 * S, e - 4 * S)], fill=(40, 90, 200, 255), outline=WHITE + (255,), width=2 * S)
	d.polygon([(q[0] * S, q[1] * S) for q in ((1259, 408), (1249, 430), (1256, 430), (1252, 443), (1265, 423), (1257, 423))], fill=(220, 40, 40, 255))
	sticker(FUEL, (245, 200, 40))
	text(1356, 420, "FUEL", bold(44), INK)
	under(JACK, (245, 200, 40))
	d.polygon([(q[0] * S, q[1] * S) for q in ((1428, 392), (1484, 392), (1456, 448))], fill=(245, 200, 40, 255))
	sticker(LIFT, INK, WHITE)
	text(1556, 420, "LIFT", bold(40), WHITE)
	sticker(CHECK, (36, 140, 80))
	text(1688, 410, "CHECKED", bold(28), WHITE)
	text(1688, 434, "ROUND 1", semi(15), WHITE)
	sticker(WARN, (245, 200, 40), INK)
	text(1900, 412, "NO STEP", bold(30), INK)
	text(1900, 436, "CARBON FIBRE", semi(16), INK)

	# ---- the steering wheel's lettering: 0.21 x 0.085 m about (0, -0.038)
	def panel(r, w, h):
		a, b, c, e = r[0] * W, r[2] * H, r[1] * W, r[3] * H
		return lambda x, y: (a + (x / w + .5) * (c - a), b + (.5 - y / h) * (e - b))
	under(WHEEL_LABELS, WHITE)
	at = panel(WHEEL_LABELS, .21, .085)
	# (x runs from the driver's left to his right here)
	for x, y, s in ((-.040, -.034, "DIFF"), (0, -.034, "BIAS"), (.040, -.034, "TC"), (-.024, -.064, "MAP"), (.024, -.064, "FUEL"), (-.076, -.040, "RAD"), (.076, -.040, "PIT"), (-.070, -.062, "OK"), (.070, -.062, "MARK")):
		px, py = at(x, y + .038)
		text(px, py - (36 if y > -.05 and abs(x) < .05 else 31), s, bold(19), WHITE)
		if abs(x) < .05:
			for i in range(9):
				t = math.radians(-120 + i * 30)
				r0, r1 = (29, 34)
				d.line([((px + math.sin(t) * r0) * S, (py - math.cos(t) * r0) * S), ((px + math.sin(t) * r1) * S, (py - math.cos(t) * r1) * S)], fill=(220, 220, 218, 255), width=2 * S)
	# ---- the switch panels: 0.192 x 0.097 m
	def lines(r):
		a, b, c, e = box(r)
		under(r, WHITE)
		d.rounded_rectangle((a + 5 * S, b + 5 * S, c - 5 * S, e - 5 * S), 12 * S, outline=(150, 150, 150, 255), width=S)
	lines(SWITCHES_R)
	at = panel(SWITCHES_R, .192, .097)
	for i, s in enumerate(("IGN", "PUMP", "FAN", "LAMPS", "FIRE")):
		px, py = at(-.072 + i * .036, .022)
		text(px, py - 42, s, bold(18), WHITE)
	for i, s in enumerate(("START", "WIPE", "RAIN")):
		px, py = at(-.066 + i * .036, -.026)
		text(px, py - 33, s, bold(18), WHITE)
	px, py = at(.062, -.024)
	text(px, py - 46, "BOOST", bold(18), WHITE)
	lines(SWITCHES_L)
	at = panel(SWITCHES_L, .192, .097)
	for x, y, s, o in ((-.062, .010, "BRAKE BIAS", 58), (-.012, .010, "ABS", 46), (.036, .012, "RADIO", 38), (.060, .012, "DRINK", 38), (.084, .012, "COOL", 38), (.030, -.032, "EXTINGUISHER  PULL", 26)):
		px, py = at(x, y)
		text(px, py - o, s, bold(16), WHITE if o != 26 else (240, 90, 80))
	for cx, r in ((-.062, 47), (-.012, 38)):
		px, py = at(cx, .010)
		for i in range(11):
			t = math.radians(-135 + i * 27)
			d.line([((px + math.sin(t) * r) * S, (py - math.cos(t) * r) * S), ((px + math.sin(t) * (r + 6)) * S, (py - math.cos(t) * (r + 6)) * S)], fill=(220, 220, 218, 255), width=2 * S)
	# ---- the extinguisher, the electronics, the belts
	sticker(EXTINGUISHER, WHITE)
	text(1401, 668, "FIRE", bold(46), (210, 32, 32))
	text(1401, 704, "EXTINGUISHER", bold(26), (210, 32, 32))
	for i in range(3):
		d.rounded_rectangle(((1328 + i * 50) * S, 726 * S, (1328 + i * 50 + 44) * S, 772 * S), 5 * S, fill=(210, 32, 32, 255))
	for i, s in enumerate("ABC"):
		text(1350 + i * 50, 749, s, bold(34), WHITE)
	for i in range(5):
		d.rectangle((1330 * S, (786 + i * 9) * S, (1330 + 142 - (i % 3) * 18) * S, (789 + i * 9) * S), fill=(120, 120, 122, 255))
	sticker(BOX_LABEL, (205, 208, 212))
	text(1590, 668, "CONTROL UNIT", bold(26), INK)
	text(1590, 694, "TR-01  12 V", semi(17), INK)
	for i in range(34):
		w = 1 + (i * 7 % 3)
		d.rectangle(((1512 + i * 4.6) * S, 712 * S, (1512 + i * 4.6 + w) * S, 740 * S), fill=INK + (255,))
	sticker(BELT_LABEL, WHITE)
	text(1745, 668, "RUSH", bold(34), RED)
	text(1745, 694, "HARNESS", bold(20), INK)
	for i in range(4):
		d.rectangle((1702 * S, (710 + i * 8) * S, (1788 - (i % 2) * 16) * S, (712.5 + i * 8) * S), fill=(110, 110, 112, 255))

	# ---- the display: digits, and the frames that stay
	under(DIGITS, (255, 255, 255))
	for i, s in enumerate("0123456789NR"):
		text(i * 100 + 50, 936, s, bold(168), (255, 255, 255), stretch=1.08)
	def screen(r):
		a, b, c, e = box(r)
		d.rectangle((a, b, c, e), fill=(4, 6, 9, 255))
		return a / S, b / S
	x, y = screen(SCREEN_A)
	cy, wh, gr = (70, 200, 230), (225, 230, 235), (120, 130, 140)
	line = lambda *q, c=(48, 58, 68), w=1.5: d.line([(x + q[0]) * S, (y + q[1]) * S, (x + q[2]) * S, (y + q[3]) * S], fill=c + (255,), width=int(w * S))
	line(8, 34, 352, 34)
	line(124, 40, 124, 166)
	line(236, 40, 236, 166)
	line(8, 104, 118, 104)
	line(242, 104, 352, 104)
	text(x + 64, y + 48, "SPEED  KM/H", bold(15), gr)
	text(x + 294, y + 48, "BOOST", bold(15), gr)
	text(x + 64, y + 117, "WATER", bold(15), gr)
	text(x + 64, y + 145, "87°", bold(36), cy)
	text(x + 294, y + 117, "OIL", bold(15), gr)
	text(x + 294, y + 145, "4.6 bar", bold(30), cy)
	text(x + 180, y + 48, "GEAR", bold(15), gr)
	x, y = screen(SCREEN_B)
	line(140, 40, 140, 132)
	line(268, 40, 268, 132)
	line(8, 34, 392, 34)
	text(x + 74, y + 50, "TYRES °C", bold(15), gr)
	for i, (px, py, s) in enumerate(((44, 78, "88"), (104, 78, "89"), (44, 112, "92"), (104, 112, "91"))):
		d.rounded_rectangle(((x + px - 26) * S, (y + py - 14) * S, (x + px + 26) * S, (y + py + 14) * S), 4 * S, fill=(24, 110, 60, 255))
		text(x + px, y + py, s, bold(22), wh)
	text(x + 204, y + 50, "KM/H", bold(15), gr)
	text(x + 330, y + 50, "FUEL", bold(15), gr)
	text(x + 330, y + 80, "42 L", bold(36), cy)
	text(x + 330, y + 114, "MODE  RACE", bold(18), (240, 180, 40))
	if st["extra"]: # (it gets what it needs to draw: in atlas pixels, S times as big)
		st["extra"]({"image": im, "draw": d, "S": S, "text": text, "bold": bold, "semi": semi, "box": box, "under": under, "region": EXTRA})
	im = im.resize((W, H), Image.LANCZOS)
	# filtering keeps colour where alpha is 0
	im.save(path)
	return im


if __name__ == "__main__": # atlas.py <out.png> [car: its STYLE is ATLAS in <car>.py]
	draw(sys.argv[1], __import__(sys.argv[2]).ATLAS if len(sys.argv) > 2 else None)

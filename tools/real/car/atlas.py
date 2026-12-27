"""atlas.py: the car's one texture (assets/real/cars/car_atlas.png, 2048 x 1024): lettering, numbers, labels, patterns.
RGB = colour (sRGB), A = how much of it covers what lies under it (the tyre's side: grey letters on rubber).
Regions as (u0, u1, v0, v1), v down as in Godot. Everything on it is invented; no brand is real."""
W, H = 2048, 1024


def reg(x0, y0, x1, y1):
	return (x0 / W, x1 / W, y0 / H, y1 / H)


SIDEWALL = reg(0, 4, 2048, 124)
BLANK = (1990 / W, 1000 / H)
WHEEL_LABELS = reg(0, 640, 512, 848)
SWITCHES_R = reg(512, 640, 912, 842)
SWITCHES_L = reg(912, 640, 1312, 842)
EXTINGUISHER = reg(1312, 640, 1490, 842)
BOX_LABEL = reg(1490, 640, 1690, 752)
HELMET = reg(0, 128, 1024, 640)
NUMBERS = reg(1024, 128, 2048, 384)
STICKERS = reg(1024, 384, 2048, 640)
BELT_LABEL = reg(1690, 640, 1800, 752)

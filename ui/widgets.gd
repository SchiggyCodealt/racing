extends RefCounted
## widgets.gd
## ------------------------------------------------------------------
## Small drawing helpers shared by the custom-drawn widgets (track tiles, car cards, key
## caps, the HUD): CSS-like text placement, the arrow icon and the padlock. Preload it:
##   const W := preload("res://ui/widgets.gd")


## The baseline of a line of `size` px text in a CSS line box `line_h` px tall starting at
## `top` (the half-leading model browsers use), for draw_string.
static func baseline(font: Font, size: int, top: float, line_h: float) -> float:
	var asc := font.get_ascent(size)
	var desc := font.get_descent(size)
	return top + (line_h - (asc + desc)) * 0.5 + asc


## Draw `text` with its CSS line box at `top` (left aligned at x, or right aligned when `right`).
static func text(ci: CanvasItem, font: Font, size: int, x: float, top: float, line_h: float, s: String,
		color: Color, right: bool = false, max_w: float = -1.0) -> void:
	var y := baseline(font, size, top, line_h)
	if right:
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		ci.draw_string(font, Vector2(x - w, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	elif max_w >= 0.0:
		ellipsis(ci, font, size, Vector2(x, y), s, max_w, color)
	else:
		ci.draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## (v7.0) Draw one line of text with its capitals and figures centred on height `cy` (Barlow's are 0.7 em
## tall) from x on, or ending at x (`align` right), or around it (centre); cut with an ellipsis to `max_w`
## when that is > 0. Returns the width drawn.
static func mid(ci: CanvasItem, font: Font, size: int, x: float, cy: float, s: String, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_w: float = 0.0) -> float:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var y := cy + 0.35 * size
	if max_w > 0.0 and w > max_w:
		var at := x if align == HORIZONTAL_ALIGNMENT_LEFT else (x - max_w if align == HORIZONTAL_ALIGNMENT_RIGHT else x - max_w * 0.5)
		ellipsis(ci, font, size, Vector2(at, y), s, max_w, color)
		return max_w
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= w
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= w * 0.5
	ci.draw_string(font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w


## (v7.0) The size (at most `size`, at least `least`) at which `s` in face `kind` fits `max_w`.
static func fit_size(kind: String, s: String, size: int, max_w: float, least: int, spacing_em: float = 0.0) -> int:
	while size > least and UiStyle.text_width(s, kind, size, spacing_em) > max_w:
		size -= 1
	return size


## (v7.0) A solid leaning shape (buttons, tabs, tags) filling `r`, its edges smooth.
static func slab(ci: CanvasItem, r: Rect2, color: Color) -> void:
	ci.draw_style_box(UiStyle.slab_box(color), r)


## (v7.0) The outline round what the keys are on or what is picked: `w` px wide, `gap` px outside `r`.
static func ring(ci: CanvasItem, r: Rect2, color: Color, skewed: bool = false, gap: float = 0.0, w: float = UiStyle.RING) -> void:
	ci.draw_style_box(UiStyle.ring_box(color, skewed, w), r.grow(gap + w))


## (v7.0) A tick `s` px big centred on `c`.
static func tick(ci: CanvasItem, c: Vector2, s: float, color: Color) -> void:
	ci.draw_polyline(PackedVector2Array([c + Vector2(-0.42, 0.02) * s, c + Vector2(-0.1, 0.34) * s, c + Vector2(0.44, -0.32) * s]), color, maxf(1.5, 0.19 * s), true)


## (v7.1) A solid little triangle `s` px wide centred on `c`: up (a place gained, the car ahead) or down.
static func wedge(ci: CanvasItem, c: Vector2, s: float, up: bool, color: Color) -> void:
	var h := (-0.42 if up else 0.42) * s
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, h), c + Vector2(0.5 * s, -h), c + Vector2(-0.5 * s, -h)]), color)


## (v7.1) The chequered square of a car that has finished, `s` px big, centred on `c`.
static func chequer(ci: CanvasItem, c: Vector2, s: float) -> void:
	var q := s * 0.5
	ci.draw_rect(Rect2(c.x - q, c.y - q, s, s), UiStyle.TEXT)
	ci.draw_rect(Rect2(c.x - q, c.y - q, q, q), UiStyle.BG_0)
	ci.draw_rect(Rect2(c.x, c.y, q, q), UiStyle.BG_0)


## A driver's colour for the bar in a table: a very dark one a little lighter, so it shows on the dark rows.
static func bar_color(c: Color) -> Color:
	return c.lerp(Color("#8c93a0"), 0.55) if c.get_luminance() < 0.2 else c


## (v7.0) The settings gear, `s` px across, centred on `c`.
static func gear(ci: CanvasItem, c: Vector2, s: float, color: Color) -> void:
	for k in 8:
		var a := TAU * k / 8.0
		ci.draw_line(c + Vector2.from_angle(a) * 0.3 * s, c + Vector2.from_angle(a) * 0.5 * s, color, 0.17 * s, true)
	ci.draw_arc(c, 0.26 * s, 0, TAU, 24, color, 0.17 * s, true)


## Draw `s` on baseline `pos`, cut with an ellipsis to `max_w` px (CSS text-overflow: ellipsis).
static func ellipsis(ci: CanvasItem, font: Font, size: int, pos: Vector2, s: String, max_w: float, color: Color) -> void:
	var line := TextLine.new()
	line.add_string(s, font, size)
	line.width = maxf(0.0, max_w)
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.draw(ci.get_canvas_item(), Vector2(pos.x, pos.y - line.get_line_ascent()), color)


## The arrow icon of the key caps (index.html #i-arrow, a 12 x 12 up arrow) centred on `c`,
## rotated by `angle` (0 up, PI down, -PI/2 left, PI/2 right), `s` px big.
static func arrow(ci: CanvasItem, c: Vector2, angle: float, color: Color, s: float = 12.0) -> void:
	var k := s / 12.0
	var tf := Transform2D(angle, c)
	var p := func(x: float, y: float) -> Vector2: return tf * (Vector2(x - 6.0, y - 6.0) * k)
	var w := 1.8 * k
	ci.draw_line(p.call(6, 10.5), p.call(6, 2.6), color, w, true)
	ci.draw_polyline(PackedVector2Array([p.call(2.4, 5.8), p.call(6, 2.2), p.call(9.6, 5.8)]), color, w, true)


## A small padlock (the locked cars and tracks), 9 x 11 px at k = 1, its top left at `at`.
static func padlock(ci: CanvasItem, at: Vector2, col: Color, k: float = 1.0) -> void:
	ci.draw_arc(at + Vector2(4.5, 4.0) * k, 3.0 * k, PI, TAU, 8, col, 1.5 * k, true)
	ci.draw_line(at + Vector2(1.5, 4.0) * k, at + Vector2(1.5, 5.5) * k, col, 1.5 * k)
	ci.draw_line(at + Vector2(7.5, 4.0) * k, at + Vector2(7.5, 5.5) * k, col, 1.5 * k)
	ci.draw_rect(Rect2(at + Vector2(0, 5.0) * k, Vector2(9, 6.5) * k), col)


## (v6.14) A cup trophy, `h` px tall (and about 0.9 h wide), centred on `cx` with its top at `top`:
## a two-handled bowl on a stem and a base, filled with `col` (an empty place: a faint colour).
static func trophy(ci: CanvasItem, cx: float, top: float, h: float, col: Color) -> void:
	var rx := 0.3 * h
	var bowl := PackedVector2Array([Vector2(cx - rx, top)])
	for k in 9:
		var a := PI * float(k) / 8.0
		bowl.append(Vector2(cx - rx * cos(a), top + 0.48 * h * sin(a)))
	ci.draw_colored_polygon(bowl, col)
	for side in [-1.0, 1.0]:
		ci.draw_arc(Vector2(cx + side * rx, top + 0.17 * h), 0.13 * h, -PI * 0.5 if side > 0.0 else PI * 0.5, PI * 0.5 if side > 0.0 else PI * 1.5,
			8, col, maxf(1.0, 0.075 * h), true)
	ci.draw_rect(Rect2(cx - 0.05 * h, top + 0.46 * h, 0.1 * h, 0.26 * h), col)
	ci.draw_rect(Rect2(cx - 0.2 * h, top + 0.72 * h, 0.4 * h, 0.1 * h), col)
	ci.draw_rect(Rect2(cx - 0.27 * h, top + 0.84 * h, 0.54 * h, 0.16 * h), col)


## The menu's side view of a car (menu.js silhouette): the profile's parts and wheels, the same
## scale for every car (5.6 m x 1.72 m shown) so their sizes compare, fitted to `r`. A part
## with a `color` (the driver's helmet, a roll cage) is drawn in it; `rim` colours the wheels.
static func silhouette(ci: CanvasItem, r: Rect2, profile: Dictionary, paint: Color, accent: Color, livery: int = 0) -> void:
	const Z0 := -2.75
	const Z1 := 2.85
	const TOP := 1.72
	var k := minf(r.size.x / (Z1 - Z0), r.size.y / TOP)
	var o := r.position + (r.size - Vector2(Z1 - Z0, TOP) * k) * 0.5
	var trim: Color = Looks.trim(paint)
	if paint.get_luminance() < 0.2: # (v6.29: a near-black body, the Sarthe's, a little lighter, or it vanishes into the card)
		paint = paint.lerp(Color("#8c93a0"), 0.35)
	# (v6.41) the livery's shapes over the painted parts, in the profile's metres
	var liv: Array = livery_shapes(profile, livery, paint, accent, trim) if livery > 0 else []
	var fills := {"paint": paint, "accent": accent, "glass": Color("#2a3b52"), "carbon": Color("#121418"), "head": Color("#fff3d6")}
	for part in profile.get("parts", []):
		var src: PackedVector2Array = part.pts
		var pts := PackedVector2Array()
		for q in src:
			pts.append(o + Vector2(q.x - Z0, TOP - q.y) * k)
		var col: Color = part.color if part.has("color") else fills.get(part.mat, fills.carbon)
		if Geometry2D.triangulate_polygon(pts).size() > 0:
			ci.draw_colored_polygon(pts, col)
		else: # (a self-touching outline: fill its convex pieces)
			for piece in Geometry2D.decompose_polygon_in_convex(pts):
				ci.draw_colored_polygon(piece, col)
		var ring := pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, col, 0.8, true) # (soft edges: polygons are not anti-aliased)
		if part.get("mat") == "paint" and not liv.is_empty():
			for sh: Array in liv:
				for piece: PackedVector2Array in Geometry2D.intersect_polygons(src, sh[0]):
					var q2 := PackedVector2Array()
					for q in piece:
						q2.append(o + Vector2(q.x - Z0, TOP - q.y) * k)
					if q2.size() >= 3:
						ci.draw_colored_polygon(q2, sh[1])
	var rim: Color = profile.get("rim", Color("#a7adb8"))
	if rim.get_luminance() < 0.25: # (dark rims: a little lighter, or they vanish into the tyre at card size)
		rim = rim.lerp(Color("#a7adb8"), 0.3)
	for wh in profile.get("wheels", []):
		var c := o + Vector2(float(wh[0]) - Z0, TOP - float(wh[1])) * k
		ci.draw_circle(c, float(wh[1]) * k, Color("#0c0d10"), true, -1.0, true)
		ci.draw_circle(c, float(wh[1]) * 0.62 * k, rim, true, -1.0, true)
		ci.draw_circle(c, float(wh[1]) * 0.2 * k, Color("#0c0d10").lerp(rim, 0.4), true, -1.0, true)


## (v6.41) A livery (sim/looks.gd; the car shader draws the same in 3D) as side-view shapes over
## `profile`'s painted parts: [[PackedVector2Array of (z, y) m, Color]], drawn in order and clipped to
## each painted part. Laid out in the painted body's box, as CarBuild.body_box.
static func livery_shapes(profile: Dictionary, livery: int, paint: Color, accent: Color, trim: Color) -> Array:
	var z0 := INF
	var z1 := -INF
	var y0 := INF
	var y1 := -INF
	var polys: Array = []
	for part in profile.get("parts", []):
		if part.get("mat") != "paint":
			continue
		polys.append(part.pts)
		for q: Vector2 in part.pts:
			z0 = minf(z0, q.x)
			z1 = maxf(z1, q.x)
			y0 = minf(y0, q.y)
			y1 = maxf(y1, q.y)
	if polys.is_empty() or z1 <= z0 or y1 <= y0:
		return []
	var L := z1 - z0
	var H := y1 - y0
	var at := func(u: float, v: float) -> Vector2: return Vector2(z0 + u * L, y0 + v * H)
	var rect := func(ua: float, ub: float, va: float, vb: float) -> PackedVector2Array:
		return PackedVector2Array([at.call(ua, va), at.call(ub, va), at.call(ub, vb), at.call(ua, vb)])
	var out: Array = []
	match livery:
		1: # the stripes over the top: a thin band along the roofline (the side view's top edge) in its top half
			var top := PackedVector2Array()
			var low := PackedVector2Array()
			for i in 49:
				var z := z0 + L * i / 48.0
				var y := -INF
				for p: PackedVector2Array in polys:
					for seg: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(z, y0 - 1.0), Vector2(z, y1 + 1.0)]), p):
						for q in seg:
							y = maxf(y, q.y)
				if y > y0 + 0.45 * H:
					top.append(Vector2(z, y + 0.02))
					low.push_back(Vector2(z, y - 0.055))
				elif top.size() >= 2:
					break
			if top.size() >= 2:
				low.reverse()
				top.append_array(low)
				out.append([top, trim])
		2: # two-tone: the lower body in the accent
			out.append([rect.call(-0.1, 1.1, -0.2, 0.42), accent])
		3: # a band rising towards the nose, edged in the accent (u - 0.5 = (v - 0.5) × 0.9 ± d)
			for w: Array in [[0.11, accent], [0.085, trim]]:
				var d: float = w[0]
				out.append([PackedVector2Array([at.call(0.5 - 0.63 - d, -0.2), at.call(0.5 - 0.63 + d, -0.2), at.call(0.5 + 0.63 + d, 1.2),
					at.call(0.5 + 0.63 - d, 1.2)]), w[1]])
		4: # a chequered band (0.14 m squares in the car's frame)
			var vy0 := y0 + 0.2 * H
			var vy1 := y0 + 0.44 * H
			var zi := floori(z0 / 0.14)
			while zi * 0.14 < z1:
				var yi := floori(vy0 / 0.14)
				while yi * 0.14 < vy1:
					var c: Color = Color(0.93, 0.93, 0.93) if posmod(zi + yi, 2) == 0 else Color(0.06, 0.06, 0.07)
					var ya := maxf(yi * 0.14, vy0)
					var yb := minf((yi + 1) * 0.14, vy1)
					out.append([PackedVector2Array([Vector2(zi * 0.14, ya), Vector2((zi + 1) * 0.14, ya), Vector2((zi + 1) * 0.14, yb), Vector2(zi * 0.14, yb)]), c])
					yi += 1
				zi += 1
		5: # the paint fading into the accent towards the tail, in ten steps
			for i in 10:
				var ua := 0.065 * i - 0.01
				var t := 1.0 - smoothstep(0.12, 0.62, 0.065 * i + 0.0325)
				out.append([rect.call(ua - 0.1 if i == 0 else ua, ua + 0.066, -0.2, 1.2), paint.lerp(accent, t)])
	return out

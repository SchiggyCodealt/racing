// road.gdshaderinc (v8.2)
// ------------------------------------------------------------------
// The roads of the off-road tracks (world/wild/road.gd): worn country asphalt and two loose surfaces out of six (dirt,
// gravel, sand, snow, ice, mud), blended by the track's own weights with a ragged, dragged-out border. Shared by road.gdshader
// (the road) and road_verge.gdshader (the strip beside it, which thins out over the land).
// The detail maps (tools/real/wild_road/textures.py) lie in world space, seen from above, two shifted copies blended by soft noise
// so no tile ever shows; tyre tracks, cracks, patches and paint lie in the road's own space and follow the racing line.
// Mesh: UV = (m left of the middle, m along the road), TANGENT = the way to the left, UV2 = (how far the verge reaches out, its ridge)
//   CUSTOM0 = (racing line, m left of the middle; braking 0..1; accelerating 0..1; half the road's width)
//   CUSTOM1 = (share of slot 1, of slot 2; what lies beside the asphalt: slot 1, slot 2)
//   COLOR = (loose stuff carried onto the asphalt; how sharp the bend; snow about; 1)

global uniform float real_wet;
global uniform vec4 real_wind;   // w: seconds

uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;   // R tone, G streaks along v, B cracks, A soft noise
uniform sampler2D cracks_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tracks_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map_1 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D map_2 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind_1 = 0;   // 0 dirt, 1 gravel, 2 sand, 3 snow, 4 ice, 5 mud
uniform int kind_2 = 3;
uniform vec3 tint_1 : source_color = vec3(0.5, 0.4, 0.3);
uniform vec3 tint_2 : source_color = vec3(0.9);
uniform vec3 tone : source_color = vec3(0.40, 0.395, 0.385);
uniform vec3 paint : source_color = vec3(0.80, 0.80, 0.77);
uniform vec4 centre = vec4(3.0, 12.0, 0.055, 0.0);   // the middle line: dash, period (m), half its width, half the gap of a double line
uniform vec2 edge_line = vec2(0.35, 0.05);           // edge lines: m from the edge, half their width (0: none)
uniform float paint_worn = 0.42;
uniform vec2 gates = vec2(-1000.0);                  // start and finish line, m along the road
uniform vec4 seed = vec4(0.0);                       // this track's own four numbers, 0..1: nothing lies where it lies elsewhere
uniform vec4 lips = vec4(-1000.0);                   // the jumps: m along the road of each lip, and of each ramp's foot
uniform vec4 feet = vec4(-1000.0);
uniform vec3 spray : source_color = vec3(0.85);      // the line sprayed on a loose lip
uniform float aged = 0.5;                            // how cracked and mended its asphalt is

varying vec3 wpos;
varying vec2 q;
varying vec4 line;
varying vec4 share;
varying vec4 extra;
varying vec2 rim;
varying vec3 across;

struct Ground {
	vec3 c;
	float r;    // roughness
	vec2 n;     // slope of the surface, world x and z
	float h;    // height, about 0..1
	float s;    // specular
};

struct Shift {  // two shifted copies of a world-space map and how they mix
	vec2 a;
	vec2 b;
	float f;
	vec2 dx;
	vec2 dy;
};

struct Rut {
	float h;     // about -0.5..0.5
	vec2 n;      // left, along
	float press; // how much wheels have pressed and polished it
	float wet;   // the photo's smooth, wet places
};

vec4 two(sampler2D t, vec2 p, float tile, Shift s) {
	return mix(textureGrad(t, p / tile + s.a, s.dx / tile, s.dy / tile), textureGrad(t, p / tile + s.b, s.dx / tile, s.dy / tile), s.f);
}

vec2 rnd(float i) {
	i += floor(seed.x * 991.0);
	return fract(sin(vec2(i * 12.9898 + 3.1, i * 78.233 + 1.7)) * 43758.5453);
}

vec2 slope(vec4 m) {
	return vec2(m.r * 2.0 - 1.0, 1.0 - m.g * 2.0);
}

// Tyre tracks: the photo of real ones along the racing line, others' beside it, and the two deep ruts the line itself has worn.
Rut ruts(vec2 u, vec4 l, vec2 dx, vec2 dy) {
	Rut o;
	// (they wander, but as smoothly as a car does; every wave fits into the 240 m a lap is a multiple of)
	const float W = 6.28318 / 240.0;
	float wa = sin(u.y * W * 3.0 + 1.0) * 0.45 + sin(u.y * W * 7.0) * 0.22;
	float wb = sin(u.y * W * 2.0 + 4.0) * 0.6 + sin(u.y * W * 5.0 + 2.0) * 0.4;
	float x1 = u.x - l.x - wa;
	float x2 = u.x - l.x * 0.3 + wb * 1.6;
	float k = u.y / 20.0;
	float i = floor(k);
	float f = smoothstep(0.3, 0.7, fract(k));
	vec2 v = vec2(x1, u.y) / 8.0 + vec2(0.5, 0.0);
	vec4 a = textureGrad(tracks_tex, v + vec2(0.0, rnd(i).x), dx / 8.0, dy / 8.0);
	vec4 b = textureGrad(tracks_tex, v + vec2(0.0, rnd(i + 1.0).x), dx / 8.0, dy / 8.0);
	vec4 t1 = mix(a, b, f);
	vec4 t2 = textureGrad(tracks_tex, vec2(0.31 - x2 / 8.0, u.y / 8.0 + 0.43), dx / 8.0, dy / 8.0);
	float inside = 1.0 - smoothstep(-1.3, 0.1, abs(u.x) - l.w);
	float e1 = exp(-x1 * x1 / 6.0) * (0.35 + 0.65 * inside);
	float e2 = 0.62 * exp(-x2 * x2 / 16.0) * (1.0 - 0.75 * e1) * inside;
	float d = abs(x1) - 0.80;
	float w = 0.27 + 0.16 * extra.y;
	float pair = exp(-d * d / (w * w)) * (0.85 + 0.35 * wb);
	o.h = (t1.b - 0.5) * e1 + (t2.b - 0.5) * e2 - pair * 0.30 + exp(-pow((d - 0.42) / 0.22, 2.0)) * 0.12;
	o.n = slope(t1) * e1 + slope(t2) * vec2(-1.0, 1.0) * e2;
	o.n.x -= sign(x1) * d * pair * 1.5;
	o.press = clamp(pair * 0.75 + e1 * (0.75 - t1.b) * 0.9 + e2 * (0.65 - t2.b) * 0.8, 0.0, 1.0);
	o.wet = clamp(t1.a * e1 * 1.2 + t2.a * e2, 0.0, 1.0);
	return o;
}

// One of the loose surfaces. p world x, z; soft: noise 43 m (x), 9.7 m (y), 2.3 m (z); e: m beyond the road's edge.
Ground loose(int kind, sampler2D map, vec3 tint, vec2 p, vec2 u, Shift s, Rut t, vec3 soft, float streak, float e, vec4 l, vec2 left, vec2 ahead, vec2 dx, vec2 dy) {
	Ground g;
	vec2 tn = left * t.n.x + ahead * t.n.y;
	float push = clamp(l.y + l.z * 0.7, 0.0, 1.0);
	float edge = smoothstep(-1.6, 0.4, e + (soft.y - 0.5) * 1.6);
	g.s = 0.35;
	if (kind == 0) {
		// trodden earth: stones in it, dust on it, dark and smooth where the wheels run
		vec4 m = two(map, p, 2.0, s);
		float lum = m.a * 2.0;
		float stones = smoothstep(0.62, 0.85, m.b);
		g.h = m.b * 0.4 + t.h + 0.3;
		float dry = clamp(0.5 + (soft.x - 0.5) * 0.9 + (soft.y - 0.5) * 0.8 + t.h * 1.3 + edge * 0.35 - t.press * 0.7, 0.0, 1.0);
		g.c = tint * mix(0.52, 1.16, dry) * (0.30 + 0.70 * lum);
		g.c = mix(g.c, vec3(dot(g.c, vec3(0.33))) * 1.5, stones * 0.45 * (1.0 - t.press * 0.5));
		g.c *= 0.86 + 0.28 * streak;
		g.c *= 1.0 - 0.20 * push * t.press;
		g.n = slope(m) * mix(1.0, 0.42, t.press) + tn * 0.95;
		g.r = mix(0.96, 0.70, t.press * (0.45 + 0.55 * push));
	} else if (kind == 1) {
		// a gravel road: loose stones thrown aside, two cleaner tracks, washboard where the cars brake and pull away
		vec4 m = two(map, p, 1.5, s);
		vec3 st = two(stones_tex, p, 1.5, s).rgb / 0.40;
		float x = u.x - l.x;
		float bare = clamp(t.press * 1.25 - 0.10 + (0.45 - m.b) * 0.5 - edge * 0.8, 0.0, 1.0);
		float heap = clamp(-t.h * -1.6 + edge * 0.6 + (soft.y - 0.5) * 0.5, 0.0, 1.0);
		vec3 packed = tint * vec3(1.12, 1.08, 1.02) * (0.70 + 0.30 * m.a * 2.0);
		vec3 stones = tint * pow(st, vec3(1.25)) * mix(0.98, 0.80, heap);
		g.c = mix(stones, packed, bare * 0.9) * (0.78 + 0.44 * soft.x) * (0.84 + 0.32 * streak);
		float wave = 6.2832 / 0.72;
		float seen = 1.0 - smoothstep(0.10, 0.32, length(vec2(dx.y, dy.y)));
		float wash = smoothstep(0.15, 0.8, push) * exp(-x * x / 7.0) * seen * smoothstep(0.25, 0.6, soft.y);
		float ph = u.y * wave + (soft.z - 0.5) * 4.0 + sin(u.x * 1.7) * 0.8;
		g.c *= 1.0 + 0.10 * sin(ph) * wash;
		g.n = slope(m) * mix(1.5, 0.45, bare) + tn * 0.9 + ahead * cos(ph) * wash * 0.22;
		g.h = m.b * 0.6 + t.h + 0.2;
		g.r = mix(0.95, 0.80, bare);
	} else if (kind == 2) {
		// sand: wind ripples where nobody drives, soft deep furrows where they do
		vec4 m = two(map, p, 3.0, s);
		float used = clamp(t.press * 1.2 + exp(-pow((u.x - l.x) / 3.2, 2.0)) * 0.7, 0.0, 1.0) * (1.0 - smoothstep(-0.6, 0.8, e));
		g.c = tint * (0.58 + 0.42 * m.a * 2.0) * mix(0.97 + 0.06 * m.b, 0.86 + t.h * 0.35, used) * (0.90 + 0.20 * soft.x);
		g.c *= 0.93 + 0.14 * streak * used + 0.07 * (1.0 - used);
		g.n = slope(m) * mix(1.25, 0.25, used) + tn * 0.9;
		g.h = mix(m.b * 0.4 + 0.3, t.h + 0.45, used);
		g.r = 0.94;
		g.s = 0.3;
	} else if (kind == 3) {
		// packed snow: polished, greyish tracks, loose crumbs between them and at the sides, grit from the tyres
		vec4 m = two(map, p, 3.0, s);
		float grit = clamp(t.press * 0.8 + streak * 0.35 - 0.12, 0.0, 1.0) * (1.0 - edge);
		float used = 1.0 - smoothstep(-1.4, 0.2, e + (soft.y - 0.5) * 1.2);
		g.c = tint * (0.55 + 0.45 * m.a * 2.0) * (0.93 + 0.10 * soft.x);
		// (driven snow is greyer than what lies beside it, its tracks blue-grey and hard)
		g.c *= mix(vec3(1.0), vec3(0.80, 0.83, 0.87), used * (0.55 + 0.45 * soft.y + 0.35 * (streak - 0.5)));
		g.c *= mix(vec3(1.0), vec3(0.62, 0.71, 0.82), clamp(t.press * 1.25 - t.h * 0.5, 0.0, 1.0) * used);
		g.c = mix(g.c, vec3(0.26, 0.23, 0.19), grit * (0.16 + 0.34 * smoothstep(0.42, 0.8, streak)) + 0.10 * push * t.press);
		g.n = slope(m) * mix(1.0, 0.25, t.press) * (0.55 + 0.45 * edge + 0.3 * soft.y) + tn * 1.0;
		g.h = m.b * 0.5 + t.h * 0.8 + 0.25;
		g.r = mix(0.80, 0.34, t.press * (0.6 + 0.4 * push));
		// the bank the plough has thrown up: lumps, its foot grey with what the wheels threw there
		float bank = smoothstep(-0.10, 0.30, e) * (1.0 - smoothstep(1.4, 2.3, e)) * smoothstep(0.10, 0.35, rim.y);
		if (bank > 0.02) {
			vec4 k = two(map, p + 3.7, 0.9, s);
			float lump = smoothstep(0.35, 0.75, k.b * 0.7 + soft.z * 0.3);
			g.n += (slope(k) * 1.9 + (vec2(soft.z, soft.y) - 0.5) * 0.9) * bank;
			g.c *= 1.0 - bank * (0.26 * (1.0 - lump) + 0.05);
			g.c = mix(g.c, g.c * vec3(0.72, 0.70, 0.66), bank * (1.0 - smoothstep(0.15, 0.55, e + (soft.z - 0.5) * 0.5)) * 0.8);
			g.h += bank * (lump - 0.4) * 0.8;
		}
		g.s = 0.4;
	} else if (kind == 4) {
		// lake ice: dark and deep, white cracks, scratched by the studs along the line, frost and drifted snow off it
		vec4 m = two(map, p, 6.0, s);
		float wide = texture(map, p / 47.0 + 0.2).b;
		vec4 along = textureGrad(map, u.xy / vec2(5.0, 8.0), dx / vec2(5.0, 8.0), dy / vec2(5.0, 8.0));
		float x = u.x - l.x;
		float worn = clamp(exp(-x * x / 9.0) * 0.8 + t.press * 0.5, 0.0, 1.0);
		vec3 deep = mix(vec3(0.012, 0.035, 0.045), vec3(0.055, 0.125, 0.140), smoothstep(0.25, 0.75, m.a * 0.6 + soft.x * 0.4));
		float white = m.g * 0.75 + texture(map, p.yx / 19.0).g * 0.6;
		float scr = along.r * worn * (0.55 + 0.45 * push) + worn * 0.10 * streak;
		float rough_ice = smoothstep(0.35, 0.8, streak * 0.6 + soft.y * 0.6) * worn;
		float snow = clamp(m.b * (0.55 + wide * 1.5) * (1.0 - worn * 0.8) + smoothstep(-1.4, 0.3, e + (soft.y - 0.5) * 2.6 + (m.b - 0.5)) - worn * 0.10, 0.0, 1.0);
		g.c = deep;
		g.c = mix(g.c, vec3(0.42, 0.52, 0.56), clamp(white, 0.0, 0.85));
		g.c = mix(g.c, vec3(0.36, 0.43, 0.46), clamp(scr * 0.65 + rough_ice * 0.32, 0.0, 0.8));
		g.c = mix(g.c, vec3(0.80, 0.85, 0.90) * (0.9 + 0.2 * soft.z), snow);
		g.r = mix(mix(0.07, 0.30, clamp(scr + rough_ice * 0.7 + white * 0.4, 0.0, 1.0)), 0.85, snow);
		g.n = (left * (along.r - 0.5) * 0.05) * worn + tn * 0.10 * snow + (vec2(soft.y, soft.z) - 0.5) * 0.05;
		g.h = 0.3 + snow * 0.4;
		g.s = 0.5;
	} else {
		// mud: deep ruts, clods between them, water standing in the lowest of it
		vec4 m = two(map, p, 1.3, s);
		float h = t.h * 1.15 + (m.b - 0.5) * 0.30 * (1.0 - t.press * 0.6) + (soft.y - 0.5) * 0.55 + (soft.x - 0.5) * 0.25;
		float level = -0.30 + 0.13 * real_wet - edge * 0.5;
		float water = smoothstep(0.035, -0.02, h - level);
		float dry = smoothstep(-0.2, 0.42, h + edge * 0.15 - 0.10 * real_wet);
		g.c = tint * mix(0.40, 0.98, dry) * (0.42 + 0.58 * m.a * 2.0) * (0.86 + 0.28 * soft.x);
		g.n = slope(m) * mix(1.0, 0.35, t.press) + tn * 1.25;
		g.r = mix(0.38, 0.90, dry) - 0.12 * t.wet;
		g.c = mix(g.c, tint * vec3(0.52, 0.56, 0.60), water * 0.9);
		g.n = mix(g.n, (vec2(soft.z, soft.y) - 0.5) * 0.03, water);
		g.r = mix(g.r, 0.05, water);
		g.h = h + 0.5;
		g.s = mix(0.4, 0.5, water);
	}
	return g;
}

// What was mended in this piece of the road (cell m long): x inside, y its joint, z its shade. A strip across it where a pipe was
// laid, the whole width renewed, one lane of it, or a small square.
vec3 patched(vec2 u, float cell, float half_width, float wob, float chance, float salt) {
	float i = floor(u.y / cell);
	vec2 a = rnd(i + salt);
	if (a.x > chance) {
		return vec3(0.0, 0.0, 1.0);
	}
	vec2 b = rnd(i * 1.7 + salt + 31.0);
	vec2 c = rnd(i * 2.3 + salt + 67.0);
	float w = 2.0 * half_width + 2.0;
	float mid = 0.0;
	float len = 0.7 + 0.9 * b.x;
	if (c.x > 0.82) {
		len = cell * (0.35 + 0.5 * b.x);
	} else if (c.x > 0.50) {
		len = cell * (0.15 + 0.55 * b.x);
		w = half_width;
		mid = half_width * (b.y > 0.5 ? 0.5 : -0.5);
	} else if (c.x > 0.18) {
		len = 1.0 + 3.5 * b.x * b.x;
		w = 0.8 + 1.5 * b.y;
		mid = (c.y * 2.0 - 1.0) * (half_width - w * 0.6);
	}
	float s0 = i * cell + 1.0 + (cell - len - 2.0) * a.y;
	vec2 d = vec2(w * 0.5 - abs(u.x - mid), min(u.y - s0, s0 + len - u.y));
	float m = min(d.x, d.y) + wob;
	return vec3(smoothstep(0.0, 0.03, m), 1.0 - smoothstep(0.012, 0.030, abs(m - 0.008)), c.y > 0.3 ? mix(0.62, 0.86, b.y) : mix(1.06, 1.18, b.y));
}

// Rings of drops on standing water: the slope they give it.
vec2 drops(vec2 p) {
	vec2 n = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 g = p * (k == 0 ? 3.1 : 4.3) + float(k) * 7.3;
		vec2 c = floor(g);
		vec2 r = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		float t = fract(real_wind.w * 0.9 + r.x * 7.0 + r.y * 3.0);
		vec2 d = fract(g) - 0.3 - 0.4 * r;
		float l = length(d);
		float ring = sin((l - t * 0.42) * 46.0) * smoothstep(0.09, 0.0, abs(l - t * 0.42)) * (1.0 - t);
		n += d / max(l, 0.02) * ring;
	}
	return n;
}

float dash(float x, float half_width, float px) {
	return clamp((half_width - abs(x)) / px + 0.5, 0.0, 1.0);
}

// A country road's asphalt: old, patched, cracked, its paint worn off, the land's dust or snow on it.
Ground tarmac(vec2 p, vec2 u, Shift s, Rut t, vec3 soft, float streak, float e, vec4 l, vec2 left, vec2 ahead, vec2 dx, vec2 dy, vec3 dust, float snowy) {
	Ground g;
	float wide = max(length(dx), length(dy));
	float lum = dot(two(grain_tex, p, 2.0, s).rgb, vec3(0.33)) / 0.0455;
	vec2 gn = slope(two(grain_nrm, p, 2.0, s));
	vec4 old = texture(macro_tex, vec2(u.x / 15.0 + 0.21, u.y / 30.0) + seed.yz);
	// how broken this stretch is: long sound ones, then a bad one
	float bad = texture(macro_tex, vec2(u.x / 60.0 + seed.z, u.y / 240.0 + seed.w)).a * 0.65 + texture(macro_tex, vec2(seed.w, u.y / 80.0 + seed.y)).a * 0.35;
	bad = smoothstep(0.62, 0.40, bad + (aged - 0.5) * -0.3);
	// (every 24 m another piece of the cracks, mirrored now and then; the crazed places only here and there)
	float ci = floor(u.y / 24.0);
	float cf = fract(u.y / 24.0);
	vec2 cs = rnd(ci + 71.0);
	vec2 ct = rnd(ci + 193.0);
	vec2 cm = vec2(ct.x > 0.5 ? 1.0 : -1.0, ct.y > 0.5 ? 1.0 : -1.0) / mix(10.0, 15.0, cs.x);
	float ends = smoothstep(0.0, 0.06, cf) * smoothstep(1.0, 0.94, cf);
	vec4 ck = textureGrad(cracks_tex, u * cm + cs, dx * cm, dy * cm) * ends;
	ck.r *= smoothstep(0.15, 0.55, bad + (ct.x - 0.5) * 0.5);
	ck.g *= smoothstep(0.50, 0.64, soft.x * 0.5 + old.a * 0.35 + bad * 0.25);
	float ck2 = texture(cracks_tex, vec2(u.x, -u.y) / vec2(20.0, 24.0) + seed.zx).r * smoothstep(0.35, 0.8, bad);
	// cracks run full of tar: a dark shining band, as the road menders leave it
	float seal = 0.0;
	if (ct.x * 0.6 + ct.y * 0.4 < aged * 0.45) {
		seal = smoothstep(0.07, 0.14, textureGrad(cracks_tex, u * cm + cs, max(abs(dx * cm), vec2(0.0035)), max(abs(dy * cm), vec2(0.0035))).r * ends + (soft.z - 0.5) * 0.03);
	}
	float wob = (soft.z - 0.5) * 0.05;
	vec3 big = patched(u, 60.0, l.w, wob, 0.10 + 0.30 * aged, 5.0);
	vec3 small = patched(u, 20.0, l.w, wob, 0.03 + 0.16 * aged, 17.0);
	vec3 c = tone * (0.45 + 0.55 * clamp(lum, 0.0, 2.6)) * (0.78 + 0.44 * soft.x) * (0.90 + 0.20 * soft.y);
	float fresh = max(big.x, small.x);
	c *= mix(0.74 + 0.52 * old.r, 0.94 + 0.12 * old.r, fresh);
	c *= mix(1.0, big.z, big.x) * mix(1.0, small.z, small.x);
	float rough = 0.92 - 0.08 * fresh;
	// the wheels' two smooth lanes, rubber where they brake
	float x = u.x - l.x;
	float lane = exp(-pow((abs(x) - 0.8) / 0.5, 2.0));
	c *= 1.0 - 0.10 * lane;
	float s2 = texture(macro_tex, vec2(u.x / 1.7 + 0.37, u.y / 48.0) + seed.wx).g;
	float rubber = clamp((l.y * 0.9 + l.z * 0.35 + 0.12) * exp(-x * x / 5.0) * smoothstep(0.52, 0.85, s2 * 0.75 + 0.3 * lane), 0.0, 0.8);
	c = mix(c, vec3(0.018), rubber * 0.75);
	rough = mix(rough, 0.72, rubber);
	// cracks, the joint down the middle, crumbled places; tar in some of them
	float crack = max(max(ck.r, ck2 * 0.8), ck.g * 0.9) * (1.0 - 0.9 * fresh);
	float joint = exp(-pow((u.x + (soft.y - 0.5) * 0.10) / 0.014, 2.0)) * smoothstep(0.40, 0.75, old.a + bad * 0.2) * 0.8 * (1.0 - fresh);
	crack = clamp(max(crack, joint), 0.0, 1.0) * (1.0 - smoothstep(0.02, 0.12, wide) * 0.6);
	float seam = max(big.y, small.y) * (0.25 + 0.55 * smoothstep(0.35, 0.65, soft.y)) * (1.0 - smoothstep(0.01, 0.06, wide) * 0.5);
	seal *= 1.0 - fresh;
	c = mix(c, vec3(0.022, 0.021, 0.020), clamp(max(crack * 0.85, seam), 0.0, 1.0));
	c = mix(c, vec3(0.020), seal * 0.68);
	rough = mix(rough, 0.50, seal * 0.8);
	g.n = gn * 0.75;
	// paint
	float bend = extra.y;
	float solid = smoothstep(0.42, 0.55, bend);
	float dx_ = max(wide, 0.004);
	float mid = centre.w > 0.0 ? max(dash(u.x - centre.w, centre.z, dx_), dash(u.x + centre.w, centre.z, dx_)) : dash(u.x, centre.z, dx_);
	float on = max(solid, clamp((centre.x * 0.5 - abs(mod(u.y, centre.y) - centre.y * 0.5)) / max(wide, 0.02) + 0.5, 0.0, 1.0));
	float lines = mid * on * step(0.001, centre.z);
	lines = max(lines, dash(-e - edge_line.x, edge_line.y, dx_) * step(0.001, edge_line.y));
	float worn = paint_worn + lane * 0.12;
	float cover = smoothstep(worn - 0.12, worn + 0.12, soft.y * 0.5 + soft.z * 0.35 + 0.22 - (lum - 1.0) * 0.14) * (1.0 - 0.7 * crack) * (1.0 - 0.9 * fresh);
	// the lines across at the start and the finish: chequers
	float gd = min(abs(u.y - gates.x), abs(u.y - gates.y));
	float chk = step(gd, 0.60) * step(e, -0.15);
	float sq = mod(floor((u.x + 100.0) / 0.4) + floor((u.y + 100.0) / 0.4), 2.0);
	c = mix(c, paint * (0.84 + 0.16 * soft.z), lines * cover * 0.92);
	c = mix(c, mix(vec3(0.03), paint, sq), chk * (0.72 + 0.25 * cover) * (1.0 - smoothstep(0.1, 0.5, wide) * 0.0));
	rough = mix(rough, 0.72, max(lines * cover, chk));
	// what the land blows and the tyres carry onto it: film off the line, heaps at the edge, tongues along the wind
	float film = extra.x * (0.45 + 0.75 * smoothstep(0.35, 0.75, soft.y * 0.6 + streak * 0.5)) * (1.0 - 0.75 * lane);
	float side = smoothstep(-2.2, 0.1, e + (soft.y - 0.5) * 2.4 + (soft.z - 0.5) * 0.8);
	float d = clamp(film * 0.85 + side * (0.42 + 0.35 * extra.x) + 0.10 * (soft.x - 0.3) + (0.5 - clamp(lum, 0.0, 1.0)) * 0.12, 0.0, 1.0);
	float cov = mix(d * 0.80, smoothstep(0.30, 0.62, d + (soft.z - 0.5) * 0.45 + (1.0 - lum) * 0.10), snowy);
	c = mix(c, dust, cov);
	rough = mix(rough, 0.93, cov);
	g.n *= 1.0 - 0.5 * cov;
	g.c = c;
	g.r = rough;
	g.h = 0.5 - crack * 0.3;
	g.s = 0.42;
	return g;
}

// The whole road at this pixel. a: the verge's alpha (1 on the road).
void road(vec3 view, out vec3 albedo, out float rough, out vec2 tilted, out float spec, out float a) {
	vec2 p = wpos.xz + seed.xy * 97.0;
	Shift s;
	s.dx = dFdx(p);
	s.dy = dFdy(p);
	vec2 dx = dFdx(q);
	vec2 dy = dFdy(q);
	float k = texture(macro_tex, p.yx / 23.0).a * 9.0;
	float ki = floor(k);
	s.a = sin(vec2(3.1, 7.7) * ki);
	s.b = sin(vec2(3.1, 7.7) * (ki + 1.0));
	s.f = smoothstep(0.32, 0.68, fract(k));
	vec3 soft = vec3(texture(macro_tex, p / 43.0).a, texture(macro_tex, p / 9.7 + 0.3).a, texture(macro_tex, p / 2.3 + 0.7).a);
	float streak = texture(macro_tex, vec2(q.x / 6.0, q.y / 120.0) + seed.zy).g;
	float drag = texture(macro_tex, vec2(q.x / 7.0 + 0.4, q.y / 40.0) + seed.wz).a;
	float e = abs(q.x) - line.w;
	vec2 left = across.xz;
	vec2 ahead = vec2(-left.y, left.x);

	// who lies here: ragged borders, drawn out along the road
	float sa = clamp(1.0 - share.x - share.y, 0.0, 1.0);
	float ragged = (drag - 0.5) * 1.5 + (soft.z - 0.5) * 0.35;
	sa = smoothstep(0.38, 0.62, sa + ragged * 4.0 * sa * (1.0 - sa));
	float off = smoothstep(-0.05, 0.05, e + 0.10 + (soft.y - 0.5) * 0.7 + (soft.z - 0.5) * 0.35);
	float first = share.x + share.z * max(1.0 - share.x - share.y, 0.0);
	float second = share.y + share.w * max(1.0 - share.x - share.y, 0.0);
	float of1 = first / max(first + second, 1e-4);
	of1 = smoothstep(0.38, 0.62, of1 + ragged * 4.0 * of1 * (1.0 - of1));
	sa *= 1.0 - off;

	Rut t = ruts(q, line, dx, dy);
	float w1 = (1.0 - sa) * of1;
	float w2 = (1.0 - sa) * (1.0 - of1);
	albedo = vec3(0.0);
	rough = 0.0;
	tilted = vec2(0.0);
	spec = 0.0;
	float high = 0.0;
	float d1 = kind_1 >= 3 && kind_1 <= 4 ? 1.0 : 0.0;
	float d2 = kind_2 >= 3 && kind_2 <= 4 ? 1.0 : 0.0;
	if (sa > 0.004) {
		float v = share.z / max(share.z + share.w, 1e-4);
		vec3 dust = mix((kind_2 == 4 ? vec3(0.80, 0.85, 0.90) : tint_2), (kind_1 == 4 ? vec3(0.80, 0.85, 0.90) : tint_1), v) * (0.86 + 0.2 * soft.z);
		Ground g = tarmac(p, q, s, t, soft, streak, e, line, left, ahead, dx, dy, dust, mix(d2, d1, v));
		albedo += g.c * sa; rough += g.r * sa; tilted += g.n * sa; spec += g.s * sa; high += g.h * sa;
	}
	if (w1 > 0.004) {
		Ground g = loose(kind_1, map_1, tint_1, p, q, s, t, soft, streak, e, line, left, ahead, dx, dy);
		albedo += g.c * w1; rough += g.r * w1; tilted += g.n * w1; spec += g.s * w1; high += g.h * w1;
	}
	if (w2 > 0.004) {
		Ground g = loose(kind_2, map_2, tint_2, p, q, s, t, soft, streak, e, line, left, ahead, dx, dy);
		albedo += g.c * w2; rough += g.r * w2; tilted += g.n * w2; spec += g.s * w2; high += g.h * w2;
	}
	float all = sa + w1 + w2;
	// a jump: a line sprayed along the lip, the last metres driven bare; shark's teeth where an asphalt ramp begins
	vec4 to = lips - q.y;
	if (min(min(abs(to.x), abs(to.y)), min(abs(to.z), abs(to.w))) < 60.0) {
		vec4 ab = abs(to);
		float lip = ab.x < 40.0 ? to.x : (ab.y < 40.0 ? to.y : (ab.z < 40.0 ? to.z : to.w));
		vec4 tf = feet - q.y;
		vec4 af = abs(tf);
		float foot = af.x < 40.0 ? tf.x : (af.y < 40.0 ? tf.y : (af.z < 40.0 ? tf.z : tf.w));
		float inside = step(e, -0.35);
		float worn = smoothstep(0.30, 0.62, soft.z * 0.55 + soft.y * 0.45 - t.press * 0.25 + 0.10);
		float mark = (1.0 - smoothstep(0.10, 0.16, abs(lip - 0.45) + (soft.z - 0.5) * 0.10)) * inside * worn * (1.0 - sa);
		float up = foot + 2.4;
		float teeth = step(0.0, up) * step(up, 1.5) * step(abs(fract(q.x / 1.1) - 0.5) * 2.0, up / 1.5 * 0.8) * inside * sa * smoothstep(0.42, 0.58, soft.z * 0.5 + soft.y * 0.5 - t.press * 0.12 + 0.05);
		albedo = mix(albedo, spray * all, mark * 0.85);
		albedo = mix(albedo, vec3(0.56, 0.55, 0.52) * all, teeth * 0.75);
	}
	albedo /= all; rough /= all; tilted /= all; spec /= all; high /= all;
	// rain: darker, a film that shines, standing water in the hollows, in the wheels' lanes and along the edges
	if (real_wet > 0.01) {
		float snowy = w1 * d1 + w2 * d2;
		float wet = real_wet * (1.0 - 0.8 * snowy);
		float lane = abs(abs(q.x - line.x) - 0.8);
		float low = mix(high * 0.55 + soft.y * 0.45 + 0.12 * (1.0 - t.press),
			0.30 + soft.y * 0.40 + (soft.x - 0.5) * 0.55 + (drag - 0.5) * 0.25 - 0.10 * exp(-lane * lane * 6.0) - 0.16 * exp(-pow((e + 0.7) / 0.5, 2.0)) + (high - 0.5) * 0.2, sa);
		float hollow = smoothstep(0.47, 0.37, low + (0.75 - wet) * 0.12) * smoothstep(0.25, 0.7, wet) * (1.0 - smoothstep(-0.6, 0.3, e));
		float near = 1.0 - smoothstep(12.0, 34.0, length(view));
		albedo *= mix(1.0, mix(0.56, 0.42, sa), wet * smoothstep(0.4, 0.8, rough));
		rough = mix(rough, mix(0.34, 0.20 + 0.10 * soft.z, sa), wet * mix(0.75, 0.92, sa));
		tilted *= 1.0 - 0.55 * wet * sa;
		albedo = mix(albedo, albedo * 0.55, hollow);
		rough = mix(rough, 0.03, hollow);
		spec = mix(spec, 0.5, max(hollow, wet * sa));
		tilted *= 1.0 - 0.97 * hollow;
		if (near * wet > 0.05 && hollow + sa > 0.3) {
			tilted += drops(wpos.xz) * near * smoothstep(0.3, 0.8, wet) * (0.16 * hollow + 0.05 * sa);
		}
	}
	float reach = rim.x * (0.45 + 0.75 * soft.y) + (drag - 0.5) * 0.7;
	a = 1.0 - smoothstep(-0.10, 0.42, e - reach + (0.5 - high) * 0.75 + (soft.z - 0.5) * 0.5);
}

// (varyings may only be set in vertex() itself)
#define PLACE q = UV; rim = UV2; line = CUSTOM0; share = CUSTOM1; extra = COLOR; across = TANGENT.xyz;

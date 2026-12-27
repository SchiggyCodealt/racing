// landmarks.gdshaderinc (v8.0): the look of everything built with tools/real/landmarks/kit.py.
// Colour: rgb = tint / 2, a = layer of the texture array / 255. UV in tiles. UV2: x = how much sky the corner sees,
// y = 1 where a yacht takes its instance's paint, 0.5 where its accent colour (cushions, awnings).
uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nr_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
uniform bool rooms = true;             // rooms behind the windows (off at the lowest quality)
const float GRIME = 21.0;
varying flat float layer;
varying vec3 wpos;

#ifdef AFLOAT
instance uniform vec4 paint : source_color = vec4(1.0);
instance uniform float sway = 1.0;
instance uniform vec4 accent : source_color = vec4(0.1, 0.15, 0.3, 1.0);
#endif

float slot(float a) {
	return floor(a * 255.0 + 0.5);
}

// Tangents from the screen's derivatives: the meshes don't have to carry them.
vec3 bump(vec3 n, vec3 v, vec2 uv, vec2 xy) {
	vec3 px = dFdx(v);
	vec3 py = dFdy(v);
	vec2 tx = dFdx(uv);
	vec2 ty = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * tx.x + b * ty.x;
	vec3 s = a * tx.y + b * ty.y;
	float m = max(dot(t, t), dot(s, s));
	if (m < 1e-14) {
		return n;
	}
	m = inversesqrt(m);
	float z = sqrt(max(1.0 - dot(xy, xy), 0.05));
	return normalize(t * m * xy.x - s * m * xy.y + n * z);
}

#ifndef AFLOAT
// What stands behind a pane of the window layers: a room as deep as it is, some with their lamps on, curtains or nets; and
// what the glass mirrors. The texture gives the frame, the bars and the drawn curtains.
struct Pane {
	vec3 alb;
	vec3 lamp;
	vec3 lean;
};

float rnd(float a) {
	return fract(sin(a * 91.3458) * 47453.5453);
}

Pane pane(vec2 uv, float seed, vec3 v, vec3 n, vec3 view, vec3 tex) {
	Pane r;
	vec3 px = dFdx(v);
	vec3 py = dFdy(v);
	vec2 tx = dFdx(uv);
	vec2 ty = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	float det = dot(px, a);
	det = abs(det) < 1e-9 ? 1e-9 : det;
	vec3 gu = (a * tx.x + b * ty.x) / det;
	vec3 gv = (a * tx.y + b * ty.y) / det;
	float lu = max(length(gu), 0.02);
	float lv = max(length(gv), 0.02);
	vec2 cell = floor(uv * 2.0);
	vec2 c = fract(uv * 2.0);
	seed = floor(seed * 1000.0 + 0.5) * 0.001;                // interpolation leaves a trace that rnd() would blow up
	seed += dot(cell, vec2(0.37, 0.61)) + 0.013;
	float k1 = rnd(seed);
	float k2 = rnd(seed + 1.7);
	float k3 = rnd(seed + 5.1);
	vec2 size = 0.5 / vec2(lu, lv);
	float into = max(dot(view, n), 0.06);
	vec2 rd = -vec2(dot(view, gu) / lu, -dot(view, gv) / lv) / into;
	vec2 at = vec2((c.x - 0.5) * size.x, (1.0 - c.y) * size.y);
	// the box: walls beyond the window's sides, the ceiling a little above it
	vec3 room = vec3(size.x * 0.5 + 0.8 + k3, size.y + 0.35, 3.6 + 2.0 * k2);
	float x0 = at.x + (k2 - 0.5) * 0.8;
	float sx = (sign(rd.x) * room.x - x0) / (abs(rd.x) < 1e-3 ? 1e-3 : rd.x);
	float sy = ((rd.y > 0.0 ? room.y : -0.1) - at.y) / (abs(rd.y) < 1e-3 ? 1e-3 : rd.y);
	float t = min(min(max(sx, 0.0), max(sy, 0.0)), room.z);
	vec3 paper = mix(vec3(0.50, 0.40, 0.28), vec3(0.52, 0.50, 0.46), k1);
	vec3 rc = t >= room.z ? paper * 0.85 : (sy < sx ? (rd.y > 0.0 ? vec3(0.62) : vec3(0.22, 0.14, 0.09)) : paper);
	vec2 h = vec2(x0, at.y) + rd * t;
	// a picture or a mirror on the back wall, furniture before it
	float back = step(room.z, t);
	rc *= mix(1.0, 0.45, back * step(abs(h.x - (k3 - 0.5)), 0.55) * step(1.3, h.y) * step(h.y, 2.3));
	rc *= mix(1.0, 0.4, step(room.z * 0.6, t) * step(abs(h.x + (k2 - 0.5) * room.x), 0.7) * step(h.y, 0.9));
	r.alb = rc * 0.80 / (1.0 + 0.26 * t * t);
	// four rooms in ten have a lamp on
	float on = smoothstep(0.60, 0.66, k1);
	vec2 g = (vec2(x0, at.y) + rd * 2.2 - vec2(0.0, room.y - 0.75)) / vec2(0.42, 0.30);
	r.lamp = vec3(1.0, 0.72, 0.42) * on * (rc * 0.42 + 1.1 * exp(-dot(g, g) * 1.6));
	// curtains: the ones in the texture, drapes at the sides, or a net across
	float cloth = smoothstep(0.13, 0.22, max(tex.r, tex.g));
	float side = abs(c.x - 0.5) * 2.0 - (at.x > 0.0 ? 1.0 : -1.0) * rd.x * 0.1 / size.x;
	float drape = smoothstep(0.0, 0.03, side - 0.60 - 0.35 * k3) * step(0.45, k2);
	float fold = 0.5 + 0.5 * sin(c.x * size.x * 40.0 + sin(c.x * 23.0 + k1 * 9.0) * 1.5);
	fold = mix(fold, 0.5, smoothstep(0.02, 0.05, fwidth(uv.x) / lu));
	vec3 stuff = mix(vec3(0.74, 0.71, 0.64), k1 < 0.3 ? vec3(0.42, 0.15, 0.12) : vec3(0.66, 0.55, 0.38), step(0.55, k2));
	r.alb = mix(r.alb, stuff * (0.42 + 0.5 * fold), drape);
	r.alb = mix(r.alb, tex * 1.55, cloth);
	float net = step(0.80, k3) * 0.7;
	r.alb = mix(r.alb, vec3(0.60, 0.60, 0.57) * (0.80 + 0.2 * fold), net * (1.0 - max(cloth, drape)));
	r.lamp *= 1.0 - 0.75 * max(max(cloth, drape), net);
	r.alb *= vec3(0.88, 0.95, 0.94);
	// no pane hangs quite like the next one
	float leaf = floor(c.x * 2.0) + floor(c.y * 3.0) * 2.0;
	r.lean = (gu / lu * (rnd(seed + leaf * 0.31) - 0.5) + gv / lv * (rnd(seed + leaf * 0.77 + 3.0) - 0.5)) * 0.045;
	return r;
}

void mirror(vec3 r, vec3 p, float glass, inout vec3 alb, inout float metal, inout float spec) {
	float az = atan(r.x, r.z) * 7.0 + (p.x + p.z) * 0.05;
	float roofs = 0.06 + 0.34 * rnd(floor(az) * 0.137) * (0.6 + 0.4 * rnd(floor(az * 2.6) * 0.071));
	float sky = smoothstep(-0.015, 0.03, r.y - roofs);
	alb += vec3(0.075, 0.066, 0.054) * (1.0 - sky) * (0.6 + 0.8 * rnd(floor(az) + floor(r.y * 26.0) * 0.37)) * glass;
	spec *= mix(1.0, mix(0.35, 1.1, sky), glass);
	metal = 0.15 * sky * glass;
	alb = mix(alb, max(alb, vec3(0.75, 0.80, 0.85)), metal);
}
#endif

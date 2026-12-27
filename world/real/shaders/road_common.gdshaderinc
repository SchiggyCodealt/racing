// road_common.gdshaderinc (v8.0)
// ------------------------------------------------------------------
// The street asphalt that the road (road_asphalt), everything painted or patched on it (road_overlay)
// and the kerbs share, so paint sits in the very same grain and rubber lies on both.
//   grain   a photo of asphalt (Poly Haven asphalt_pit_lane), from above in world space; two shifted
//           copies are blended by soft noise, so its 2 m tile never shows
//   macro   tr_road_macro: R tone, stains and old tyre marks (30 m), G rubber streaks, B cracks, A soft noise
// Varyings: road_uv = (m left of the middle, m along the lap); line = (the racing line's m left of the
// middle, how hard the cars brake 0..1, accelerate 0..1, half the road's width m).

uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_tile = 2.0;
uniform vec3 tone : source_color = vec3(0.462, 0.450, 0.428); // of the dry, worn street

varying vec3 wpos;
varying vec2 road_uv;
varying vec4 line;

struct Grain {
	float lum;  // about 1
	vec2 n;     // world x, z
	vec4 soft;  // the macro map, wide
};

// Asphalt at world (x, z), off: shifts a patch away from what lies around it.
Grain grain(vec2 p, vec2 off, float size) {
	Grain g;
	g.soft = texture(macro_tex, (p + off) / 43.0);
	float k = texture(macro_tex, (p + off).yx / 23.0).a * 9.0;
	float i = floor(k);
	float f = fract(k);
	vec2 uv = (p + off) / (grain_tile * size);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 oa = sin(vec2(3.1, 7.7) * i);
	vec2 ob = sin(vec2(3.1, 7.7) * (i + 1.0));
	vec3 ca = textureGrad(grain_tex, uv + oa, dx, dy).rgb;
	vec3 cb = textureGrad(grain_tex, uv + ob, dx, dy).rgb;
	float la = dot(ca, vec3(0.33));
	float lb = dot(cb, vec3(0.33));
	float w = smoothstep(0.2, 0.8, f - 4.0 * (la - lb));
	g.lum = mix(la, lb, w) / 0.0455;
	vec2 na = textureGrad(grain_nrm, uv + oa, dx, dy).rg;
	vec2 nb = textureGrad(grain_nrm, uv + ob, dx, dy).rg;
	vec2 n = mix(na, nb, w) * 2.0 - 1.0;
	g.n = vec2(n.x, -n.y);
	return g;
}

// How much rubber lies here, 0..1: two dark tyre tracks and a haze around the racing line, streaky,
// thickest where the cars brake and where they put the power down.
float rubber(vec2 q, vec4 l) {
	float d = q.x - l.x;
	float body = exp(-d * d / 3.4);
	float t = (abs(d) - 0.8) / 0.42;
	float tyre = exp(-t * t);
	float s1 = texture(macro_tex, vec2(q.x / 6.0, q.y / 120.0)).g;
	float s2 = texture(macro_tex, vec2(q.x / 1.7 + 0.37, q.y / 47.0)).g;
	float a = 0.62 + 0.42 * l.y + 0.28 * l.z;
	float r = a * (body * 0.62 + tyre * 0.55) * mix(0.55, 1.35, s1 * 0.6 + s2 * 0.4);
	// single locked wheels and long black lines in the braking zones and out of the corners
	float b = clamp(l.y * 1.1 + l.z * 0.7, 0.0, 1.0);
	r += b * smoothstep(0.66, 0.86, s2) * exp(-d * d / 7.0) * 0.45;
	return clamp(r, 0.0, 1.0);
}

// The street itself, worn, driven on, dirty at its edges.
void asphalt(vec2 p, vec2 q, vec4 l, vec2 off, float size, float shade, float smoothness, out vec3 albedo, out float rough, out vec2 n) {
	Grain g = grain(p, off, size);
	float fine = texture(macro_tex, (p + off) / 9.7).a;
	vec4 old = texture(macro_tex, vec2(q.x / 15.0 + 0.21, q.y / 30.0)); // (old marks lie along the road)
	float lum = mix(g.lum, 1.0, smoothness);
	vec3 c = tone * shade * mix(0.35, 1.0, clamp(lum, 0.0, 2.4)) * 1.0;
	c *= 0.80 + 0.40 * g.soft.a;
	c *= 0.90 + 0.20 * fine;
	c *= 0.72 + 0.56 * old.r;
	c = mix(c, c * vec3(0.30), texture(macro_tex, p / 17.0 + 0.3).b * 0.4);
	float r = rubber(q, l);
	// off the line: dust and crumbs of rubber; the gutters along the walls: dirt
	float side = abs(q.x);
	float off_line = smoothstep(2.0, 4.2, abs(q.x - l.x));
	float edge = smoothstep(l.w - 1.1, l.w - 0.05, side + (fine - 0.5) * 0.9);
	c = mix(c, vec3(0.30, 0.275, 0.235), off_line * (0.10 + 0.16 * fine) * (1.0 - 0.4 * edge));
	c = mix(c, vec3(0.050, 0.045, 0.038), edge * 0.62);
	c = mix(c, vec3(0.020, 0.0195, 0.020), r * 0.86);
	albedo = c;
	rough = mix(0.93 - 0.05 * fine, 0.72, r) + edge * 0.04;
	n = g.n * (1.0 - smoothness * 0.7) * mix(1.0, 0.45, r);
}

// A normal (world) tilted by a map from above.
vec3 tilt(vec3 up, vec2 n, float k) {
	return normalize(vec3(up.x + n.x * k, up.y, up.z + n.y * k));
}

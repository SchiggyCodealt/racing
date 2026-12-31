// race.gdshaderinc (v8.3)
// ------------------------------------------------------------------
// The roads of the walled tracks (world/wild/road_race.gd): race-track asphalt, a motorway's, village cobbles, quarry dust; wet at
// night, lit by the road's own lamps. Shared by race_road (the surface and what runs on under the barriers), race_paint (patches,
// paint, decals) and race_kerb. After Monaco's road_common.gdshaderinc, the same grain, line and rubber.
// Varyings: road_uv = (m left of the middle, m along the road); line = (racing line, braking, power, half width);
//   lay = (share of cobbles, in a tunnel 0..1, the way to the left: world x and z)
// Lamps: lamps_tex holds one of them a column, lamp_every m apart along the road: row 0 = its place (world) and power, row 1 = its
// colour. The road's meshes lie on render layer 2, which the real lights of the lamps leave out: they are for the cars and the rest.

global uniform float real_wet;

uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cracks_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D setts_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lamps_tex : filter_nearest, repeat_disable;
uniform float lamp_every = 0.0;           // m, 0: none
uniform int lamp_count = 0;
uniform int lamp_ahead = 3;               // how many of them ahead are looked at (quality)
uniform float lamp_cone = 0.0;            // 0: shines all round below, 1: a road lamp's beam
uniform vec3 tone : source_color = vec3(0.33, 0.33, 0.325);
uniform vec3 stone : source_color = vec3(0.42, 0.39, 0.35);
uniform vec4 dust = vec4(0.30, 0.275, 0.235, 0.12);   // linear rgb, how much of it
uniform float rubbered = 1.0;             // how black the racing line is
uniform float groove = 5.0;                // how wide it is worn (m squared)
uniform float aged = 0.3;
uniform float joints = 0.0;               // m between joints across the road, 0: none
uniform float lanes = 0.0;                // m, the width of its lanes: joints along the road, wheel tracks in each; 0: none
uniform float wet = 0.0;                  // after rain, even when none falls
uniform vec3 tube = vec3(1.0, 0.93, 0.80); // the light of a tunnel's lamps on its road

varying vec3 wpos;
varying vec2 road_uv;
varying vec4 line;
varying vec4 lay;
varying float roofed;                      // 1: no rain falls here

struct Grain {
	float lum;
	vec2 n;
	vec4 soft;
};

Grain grain(vec2 p, vec2 off, float size) {
	Grain g;
	g.soft = texture(macro_tex, (p + off) / 43.0);
	float k = texture(macro_tex, (p + off).yx / 23.0).a * 9.0;
	float i = floor(k);
	float f = fract(k);
	vec2 uv = (p + off) / (2.0 * size);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 oa = sin(vec2(3.1, 7.7) * i);
	vec2 ob = sin(vec2(3.1, 7.7) * (i + 1.0));
	float la = dot(textureGrad(grain_tex, uv + oa, dx, dy).rgb, vec3(0.33));
	float lb = dot(textureGrad(grain_tex, uv + ob, dx, dy).rgb, vec3(0.33));
	float w = smoothstep(0.2, 0.8, f - 4.0 * (la - lb));
	g.lum = mix(la, lb, w) / 0.0455;
	vec2 n = mix(textureGrad(grain_nrm, uv + oa, dx, dy).rg, textureGrad(grain_nrm, uv + ob, dx, dy).rg, w) * 2.0 - 1.0;
	g.n = vec2(n.x, -n.y);
	return g;
}

// How much rubber lies here, 0..1: two dark tyre tracks and a haze round the racing line, thickest where the cars brake and pull away.
float rubber(vec2 q, vec4 l) {
	float d = q.x - l.x;
	float body = exp(-d * d / groove);
	float t = (abs(d) - 0.8) / 0.46;
	float tyre = exp(-t * t);
	float s1 = texture(macro_tex, vec2(q.x / 6.0, q.y / 120.0)).g;
	float s2 = texture(macro_tex, vec2(q.x / 1.7 + 0.37, q.y / 47.0)).g;
	float a = 0.70 + 0.42 * l.y + 0.26 * l.z;
	float r = a * (body * 0.66 + tyre * 0.52) * mix(0.55, 1.35, s1 * 0.6 + s2 * 0.4);
	float b = clamp(l.y * 1.1 + l.z * 0.7, 0.0, 1.0);
	r += b * smoothstep(0.62, 0.84, s2) * exp(-d * d / (groove * 1.8)) * 0.5;
	return clamp(r * rubbered, 0.0, 1.0);
}

// Village cobbles, laid across the road, worn round and dirty between.
void cobbles(vec2 q, float r, out vec3 c, out float rough, out vec2 n) {
	vec2 uv = q / 2.4;
	vec4 m = texture(setts_tex, uv);
	float soft = texture(macro_tex, q / 7.3).a;
	float wide = texture(macro_tex, q / 31.0 + 0.2).a;
	float tint = texture(macro_tex, floor(q * vec2(5.4, 7.5)) / 91.0).a;
	c = mix(stone, stone * vec3(0.86, 0.92, 1.05), tint) * m.a * 2.0 * (0.72 + 0.36 * soft + 0.2 * wide);
	c = mix(c * 0.5, c, smoothstep(0.05, 0.5, m.b));
	c = mix(c, vec3(0.022), r * 0.72);
	rough = mix(0.86, 0.62, smoothstep(0.4, 0.95, m.b)) - 0.08 * r;
	n = (m.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.1;
}

// The surface: worn, driven on, dirty at its edges.
void asphalt(vec2 p, vec2 q, vec4 l, vec2 off, float size, float shade, float smoothness, out vec3 albedo, out float rough, out vec2 n) {
	Grain g = grain(p, off, size);
	float fine = texture(macro_tex, (p + off) / 9.7).a;
	vec4 old = texture(macro_tex, vec2(q.x / 15.0 + 0.21, q.y / 30.0));
	float lum = mix(g.lum, 1.0, smoothness);
	vec3 c = tone * shade * mix(0.35, 1.0, clamp(lum, 0.0, 2.4));
	c *= 0.82 + 0.36 * g.soft.a;
	c *= 0.90 + 0.20 * fine;
	c *= mix(1.0, 0.72 + 0.56 * old.r, 0.45 + 0.55 * aged);
	float far = max(length(dFdx(q)), length(dFdy(q)));
	// cracks where it is old
	vec4 ck = texture(cracks_tex, q / vec2(12.0, 14.4) + 0.13);
	float bad = smoothstep(0.62 - 0.35 * aged, 0.85 - 0.25 * aged, texture(macro_tex, q / vec2(71.0, 193.0)).a + 0.1);
	c = mix(c, vec3(0.022), clamp(ck.r * bad + ck.g * bad * smoothstep(0.6, 0.9, fine) * 0.7, 0.0, 1.0) * 0.8 * (1.0 - smoothstep(0.02, 0.10, far)));
	float r = rubber(q, l);
	float edge = smoothstep(l.w - 1.1, l.w - 0.05, abs(q.x) + (fine - 0.5) * 0.9) * (1.0 - smoothstep(l.w + 0.0, l.w + 0.5, abs(q.x)) * 0.5);
	float off_line = smoothstep(2.0, 4.6, abs(q.x - l.x));
	float blow = texture(macro_tex, vec2(q.x / 9.0, q.y / 61.0) + 0.6).a;
	c = mix(c, dust.rgb, clamp((off_line * (0.35 + 1.1 * smoothstep(0.35, 0.75, blow)) + edge * 1.6) * dust.a, 0.0, 0.92));
	c = mix(c, vec3(0.050, 0.045, 0.038), edge * 0.5 * (1.0 - min(dust.a * 2.5, 1.0)));
	if (lanes > 0.0) {
		// a motorway: every lane's two wheel tracks and the oil between them; joints
		float x = (fract((q.x + l.w) / lanes) - 0.5) * lanes;
		float in_lane = 1.0 - smoothstep(0.35, 0.5, abs(q.x) / (l.w * 2.0));
		c *= 1.0 - 0.13 * exp(-pow((abs(x) - 0.8) / 0.35, 2.0)) * in_lane - 0.10 * exp(-pow(x / 0.4, 2.0)) * in_lane * old.a;
		float jl = abs(x) - lanes * 0.5;
		c = mix(c, vec3(0.02), (1.0 - smoothstep(0.010, 0.022, abs(jl + 0.10))) * 0.7 * (1.0 - smoothstep(0.03, 0.12, far)));
	}
	if (joints > 0.0) {
		float y = abs(fract(q.y / joints) - 0.5) * joints;
		float w = max(fwidth(q.y), 0.002);
		c = mix(c, vec3(0.020), clamp((0.055 - abs(joints * 0.5 - y)) / w + 0.5, 0.0, 1.0) * 0.72 / (1.0 + w * 9.0));
	}
	c = mix(c, vec3(0.020, 0.0195, 0.020), r * 0.80);
	albedo = c;
	rough = mix(0.92 - 0.05 * fine, 0.70, r) + edge * 0.04;
	n = g.n * (1.0 - smoothness * 0.7) * mix(1.0, 0.45, r);
}

vec3 tilt(vec3 up, vec2 n, float k) {
	return normalize(vec3(up.x + n.x * k, up.y, up.z + n.y * k));
}

// Rain that has fallen: darker, a film that shines, puddles in the hollows. up: 0 where none lies.
void soak(vec2 p, vec2 q, inout vec3 c, inout float rough, inout vec2 n, inout float spec) {
	float w = max(real_wet, wet) * (1.0 - roofed);
	if (w < 0.01) {
		return;
	}
	float soft = texture(macro_tex, p / 9.7 + 0.3).a;
	float wide = texture(macro_tex, p / 43.0).a;
	float fine = texture(macro_tex, p / 2.3 + 0.7).a;
	float drag = texture(macro_tex, vec2(q.x / 5.0, q.y / 70.0)).a;
	// (the wheels have dried two tracks a little; water stands along the edges and in long hollows)
	float d = abs(abs(q.x - line.x) - 0.8);
	float low = 0.30 + soft * 0.42 + (wide - 0.5) * 0.5 + (drag - 0.5) * 0.55 - 0.13 * exp(-pow((abs(q.x) - line.w + 0.7) / 0.6, 2.0)) + 0.05 * exp(-d * d * 5.0);
	float pool = smoothstep(0.42, 0.22, low + (fine - 0.5) * 0.05 + (0.8 - w) * 0.25);
	pool *= smoothstep(0.12, 0.5, w);   // (dew of a morning stands nowhere)
	c *= mix(1.0, 0.46, w);
	rough = mix(rough, 0.24 + 0.12 * fine + 0.10 * smoothstep(0.35, 0.65, low) + 0.05 * exp(-d * d * 5.0), w);
	n *= 1.0 - 0.55 * w;
	c = mix(c, c * 0.66, pool);
	rough = mix(rough, 0.07, pool);
	n *= 1.0 - 0.98 * pool;
	spec = mix(spec, 0.5, w);
}

// The light of the road's lamps on it: what it scatters and, stretched on a wet road, what it mirrors.
vec3 lamplight(vec3 at, vec3 nrm, vec3 eye, vec3 c, float rough) {
	vec3 sum = vec3(0.0);
	if (lay.y > 0.0) {
		// a tunnel: two bands of light along its ceiling
		vec3 h = normalize(eye + vec3(0.0, 1.0, 0.0));
		sum += tube * (c * 0.85 + 0.05 * pow(max(dot(nrm, h), 0.0), 24.0)) * lay.y * (0.88 + 0.12 * sin(road_uv.y * 6.28318 / 6.0));
	}
	if (lamp_every <= 0.0) {
		return sum;
	}
	int k = int(floor(road_uv.y / lamp_every));
	float a = max(rough * rough, 0.012);
	for (int j = -1; j <= lamp_ahead; j++) {
		int i = k + j;
		if (i < 0 || i >= lamp_count) {
			i = (i + lamp_count) % lamp_count;
		}
		vec4 m = texelFetch(lamps_tex, ivec2(i, 0), 0);
		if (m.w <= 0.0) {
			continue;
		}
		vec3 hue = texelFetch(lamps_tex, ivec2(i, 1), 0).rgb;
		vec3 l = m.xyz - at;
		float d2 = dot(l, l);
		l /= sqrt(d2);
		float nl = max(dot(nrm, l), 0.0);
		float beam = mix(1.0, smoothstep(0.06, 0.55, l.y) * (1.0 + 0.6 * (1.0 - l.y)), lamp_cone);
		float e = m.w * beam / (d2 + 6.0);
		vec3 h = normalize(l + eye);
		float nh = max(dot(nrm, h), 0.0);
		float f = nh * nh * (a * a - 1.0) + 1.0;
		float ggx = a * a / (3.14159 * f * f);
		float fr = 0.04 + 0.96 * pow(1.0 - max(dot(eye, h), 0.0), 5.0);
		float nv = max(dot(nrm, eye), 0.02);
		float vis = 0.25 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-3) * 2.0;
		// (the lamp itself is seen mirrored even outside its beam)
		float seen = m.w * mix(1.0, 0.25, lamp_cone) / (d2 + 6.0);
		sum += hue * (c * e * nl * 0.3183 + min(ggx * vis * fr, 60.0) * nl * max(e, seen));
	}
	return sum;
}

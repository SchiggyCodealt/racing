// race_ground.gdshader (v8.4): the run-off beside a real circuit's road (world/wild/road_runoff.gd): paved with old rubber and painted
// bands, gravel traps with raked furrows, the worn edge of the grass. Where only grass is left it draws nothing: the land's own shows.
// What lies where is worked out from numbers along the road, so every border is a clean line however coarse the mesh:
//   UV = (m outside the road's edge, m along); UV2 = (m to where the second kind begins, the barrier's or 99)
//   CUSTOM0 = (paved, stones) beside the kerb, (paved, stones) beyond;  CUSTOM1 = (where cars run off, where they cut, kerb's width, painted)
//   COLOR = (a paved yard, how far out it is drawn / 80, random of the stretch, side)
shader_type spatial;
render_mode skip_vertex_transform, cull_back;

#include "race.gdshaderinc"

uniform sampler2D stones_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paved : source_color = vec3(0.44, 0.44, 0.44);      // the run-off's asphalt, older and lighter than the road's
uniform vec3 pebble : source_color = vec3(0.66, 0.62, 0.55);     // the gravel
uniform vec3 earth : source_color = vec3(0.42, 0.36, 0.27);
uniform vec3 turf : source_color = vec3(0.30, 0.36, 0.16);
uniform vec3 band_a : source_color = vec3(0.10, 0.25, 0.55);
uniform vec3 band_b : source_color = vec3(0.80, 0.80, 0.78);
uniform vec3 back : source_color = vec3(0.10, 0.36, 0.20);       // painted behind the kerb
uniform float back_wide = 1.6;
uniform vec4 bands = vec4(2.0, 2.4, 0.9, 0.0);                   // a band's width, the gap, the second colour's width
uniform float pull = 0.0018;

varying vec4 kinds;
varying vec4 here;
varying vec4 more;
varying vec2 far_;
varying vec3 up_w;
varying vec2 along_w;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	far_ = UV2;
	kinds = CUSTOM0;
	here = CUSTOM1;
	more = COLOR;
	line = vec4(0.0, 0.0, 0.0, 200.0);
	lay = vec4(0.0);
	roofed = 0.0;
	up_w = NORMAL;
	along_w = TANGENT.xz;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * (1.0 - pull);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

// The tracks of cars that ran off here: x = tyre marks 0..1, y = how far to a side of one (for the furrow's lee), q = (m out, m along)
vec2 strays(vec2 q, float every, float share, float wide) {
	float sum = 0.0;
	float lean = 0.0;
	float k = floor(q.y / every);
	for (int j = 0; j < 4; j++) {
		float id = k - float(j);
		float r1 = hash(id + 0.3);
		float r2 = hash(id * 1.7 + 5.1);
		float r3 = hash(id * 2.3 + 9.7);
		float x = q.y - (id + r1) * every;
		if (x < 0.0 || r3 > share) {
			continue;
		}
		float slope = mix(0.09, 0.46, r2 * r2);
		float bend = (hash(id * 3.1) - 0.45) * 0.0035;
		float d = (q.x - 0.4 - x * slope - x * x * bend) / sqrt(1.0 + slope * slope);
		float len = mix(34.0, every * 3.0, hash(id * 4.7));
		float u = (abs(d) - 0.80) / wide;
		float on = exp(-u * u) * smoothstep(len, len * 0.55, x) * smoothstep(0.0, 5.0, x);
		on *= 0.45 + 0.55 * hash(id * 5.9);
		sum = max(sum, on);
		lean += on * u;
	}
	return vec2(sum, lean);
}

void fragment() {
	float e = road_uv.x;
	float s = road_uv.y;
	if (e < here.z - 0.04) {
		discard;
	}
	float dist = length(VERTEX);
	float near = 1.0 / (1.0 + dist * 0.016);
	vec2 p = wpos.xz;
	float fine = texture(macro_tex, p / 2.3).a;
	float soft = texture(macro_tex, p / 9.7).a;
	float wide = texture(macro_tex, p / 47.0).a;
	// the two kinds, one fading into the other over 3 m across: at a half lies the border
	float wob = (fine - 0.5) * 0.05;
	float first = clamp(0.5 + (far_.x - e) / 3.0, 0.0, 1.0);
	float hard = mix(kinds.z, kinds.x, first);
	float grit = mix(kinds.w, kinds.y, first);
	float grass = 1.0 - hard - grit;
	float strip = here.z > 0.25 ? here.z + back_wide : -1.0;    // the painted strip behind a kerb is paved
	if (e < strip) {
		hard = 1.0;
		grit = 0.0;
		grass = 0.0;
	}
	float best = max(hard, max(grit + wob * step(grass, 0.45 + grit), grass));
	float hot = here.x;
	float cut = here.y;
	vec3 a;
	float r = 0.9;
	float spec = 0.35;
	vec2 n = vec2(0.0);
	if (best == hard) {
		// ---- paved: laid in lanes along the road, older than the road
		Grain g = grain(p, vec2(9.0, 4.0), 1.1);
		float old = texture(macro_tex, vec2(e / 19.0, s / 83.0) + 0.4).a;
		vec3 tone_ = mix(paved, tone, more.r * 0.55);
		a = tone_ * mix(0.40, 1.0, clamp(g.lum, 0.0, 2.2)) * (0.78 + 0.20 * soft + 0.16 * wide + 0.12 * old);
		float w = max(fwidth(e), 0.002);
		float lane = abs(fract((e - here.z) / 4.2 + 0.5) - 0.5) * 4.2;
		a *= 1.0 - 0.42 * clamp((0.030 - lane) / w + 0.5, 0.0, 1.0) * min(1.0, 0.06 / w) * step(1.0, e - here.z);
		a *= 1.0 - 0.06 * step(0.5, fract((e - here.z) / 8.4)) ;
		vec4 ck = texture(cracks_tex, vec2(e, s) / vec2(12.0, 14.4) + 0.31);
		a = mix(a, vec3(0.03), ck.r * smoothstep(0.55, 0.75, wide) * 0.6 * (1.0 - smoothstep(0.02, 0.10, w)));
		n = g.n;
		r = 0.92;
		// painted bands along the road
		float cover = smoothstep(0.24, 0.42, fine * 0.55 + soft * 0.30 + 0.16 - (g.lum - 1.0) * 0.10);
		float x = e - here.z - back_wide - 0.6;
		float per = bands.x + bands.y;
		float u = mod(x, per);
		float in_a = clamp((min(u, bands.x - u)) / w + 0.5, 0.0, 1.0);
		float second = step(0.5, fract(floor(x / per) * 0.5));
		vec3 col = mix(band_a, band_b, second);
		float on = in_a * smoothstep(0.35, 0.65, here.w) * step(0.0, x) * step(e, min(far_.y - 1.0, 26.0));
		if (e < strip) {
			on = 1.0;
			col = back;
		}
		a = mix(a, col * (0.72 + 0.28 * soft) * (0.85 + 0.15 * g.lum), on * cover * 0.93);
		r = mix(r, 0.68, on * cover);
		// what the cars left: black lines out from the road, a haze of rubber beside it
		vec2 k = strays(vec2(e, s), 21.0, 0.34 + 0.5 * hot, 0.13);
		vec2 k2 = strays(vec2(e + 1.7, s * 1.03 + 700.0), 33.0, 0.2 + 0.6 * hot, 0.10);
		float streak = texture(macro_tex, vec2(e / 1.9, s / 53.0)).g;
		float mark = clamp(max(k.x, k2.x) * (0.35 + 0.8 * hot) * (0.55 + 0.7 * streak) + hot * exp(-e * 0.45) * 0.45 * streak, 0.0, 0.85);
		a = mix(a, vec3(0.022), mark * 0.85);
		r = mix(r, 0.72, mark);
		// stones thrown onto it from a trap beside it
		float by = grit > 0.02 ? grit * 2.0 : 0.0;
		vec3 st = texture(stones_tex, p / 1.5).rgb;
		float thrown = step(0.80 - 0.42 * by * by, fine * 0.35 + texture(macro_tex, p / 0.43).a * 0.65) * smoothstep(0.05, 0.5, by);
		a = mix(a, pebble * st / 0.40, thrown * 0.9);
		// the grass that grows over its rim
		float rim = smoothstep(0.30, 0.5, grass) ;
		a = mix(a, earth * 0.7, rim * 0.55 * smoothstep(0.35, 0.6, soft));
		a = mix(a, dust.rgb, dust.a * 0.6 * soft);
	} else if (grit >= grass) {
		// ---- a trap: rounded stones, raked along the road, torn up where cars went through
		vec2 uv = p / 1.35;
		float far = max(length(dFdx(p)), length(dFdy(p)));
		vec3 st = texture(stones_tex, uv).rgb / 0.42;
		vec4 m = texture(stones_map, uv);
		vec3 big = texture(stones_tex, p / 5.7 + 0.37).rgb / 0.42;
		vec3 q = pebble * mix(vec3(1.0), st, 0.85) * mix(vec3(1.0), big, 0.22);
		float g = dot(q, vec3(0.33));
		q = mix(vec3(g), q, 0.92);
		float d_edge = (0.5 - max(hard, grass)) * 3.0;   // m from its border
		vec2 k = strays(vec2(e, s), 27.0, 0.20 + 0.65 * hot, 0.26);
		vec2 k2 = strays(vec2(e + 0.9, s * 1.02 + 310.0), 41.0, 0.12 + 0.55 * hot, 0.24);
		float torn = clamp(max(k.x, k2.x) * 1.25, 0.0, 1.0);
		// the rake's furrows, half a metre apart, wandering a little
		float wander = (texture(macro_tex, vec2(e / 23.0, s / 61.0)).a - 0.5) * 2.2;
		float ph = (e + wander) * 6.28318 / 0.52;
		float rake = (1.0 - torn) * smoothstep(0.15, 0.7, d_edge) * (1.0 - smoothstep(0.10, 0.30, fwidth(e)));
		float fur = sin(ph);
		q *= 1.0 + 0.17 * fur * rake * (0.7 + 0.6 * soft);
		// broad swaths of the rake, still seen from afar
		q *= 1.0 + 0.055 * sin((e + wander * 0.4) * 6.28318 / 4.4) + 0.12 * (wide - 0.5) + 0.10 * (soft - 0.5);
		// the furrows that wheels ploughed: dark, damp stones below, a heap beside
		q = mix(q, q * 0.58, k.x * 0.85);
		q = mix(q, q * 0.62, k2.x * 0.75);
		q *= 1.0 + 0.16 * clamp(k.y + k2.y, -1.0, 1.0);
		q *= mix(0.66, 1.0, smoothstep(-0.05, 0.16, d_edge));
		// weeds and earth along the grass
		float weed = smoothstep(0.62, 0.8, fine * 0.5 + soft * 0.55) * smoothstep(1.2, 0.0, (0.5 - grass) * 3.0);
		q = mix(q, turf * 0.8, weed * 0.7);
		a = q;
		vec2 out_ = vec2(-along_w.y, along_w.x) * (more.a > 0.5 ? 1.0 : -1.0);
		n = (m.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.6 + out_ * (cos(ph) * 0.42 * rake + (k.y + k2.y) * 0.5);
		r = 0.95;
		spec = 0.25;
	} else {
		// ---- grass: only its worn places are drawn
		float beside = e - here.z;
		float bare = cut * smoothstep(1.5, 0.1, beside + (soft - 0.35) * 2.6) * 0.9;
		vec2 k = strays(vec2(e, s), 38.0, 0.05 + 0.45 * hot, 0.22);
		bare = max(bare, k.x * 0.8 * smoothstep(0.2, 0.6, hot + 0.2));
		bare = max(bare, 0.85 * smoothstep(0.13, 0.02, beside + (fine - 0.5) * 0.16));     // the cut edge of the turf
		float v = fine * 0.5 + texture(macro_tex, p / 0.71).a * 0.5;
		if (bare < 0.22 + v * 0.62) {
			discard;
		}
		vec3 st = texture(stones_tex, p / 1.9).rgb / 0.42;
		a = earth * mix(vec3(1.0), st, 0.55) * (0.72 + 0.4 * soft);
		a = mix(a, turf, 0.35 * smoothstep(0.45, 0.6, v));
		n = (texture(stones_map, p / 1.9).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.8;
		r = 0.96;
		spec = 0.2;
	}
	if (e > more.g * 80.0 - 1.4 * fine) {
		discard;
	}
	soak(p, vec2(e, s), a, r, n, spec);
	vec3 w = tilt(up_w, n, 0.8 * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = spec;
}

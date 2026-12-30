// car_real_glass.gdshader: the clear parts of a realistic car: the windscreen (kind 19) and the lamps' covers (20): clear
// looking straight through, a mirror of the sky at a slant. The light it mirrors is added whole (premultiplied alpha),
// what it covers is only its tint. `inside` (CarModel.view "cockpit"): seen by the driver, hardly there: the road must show.
// (v8.2) In the rain (the global real_air.y) there are drops on the windscreen, for the driver only: they come, sit and are blown off.
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

global uniform vec4 real_air;
global uniform vec4 real_wind;

uniform vec3 tint : source_color = vec3(0.30, 0.34, 0.37);
uniform float inside = 0.0; // 0 from outside, 1 from the driver's seat

varying float v_kind;
varying vec3 v_n;
varying vec3 v_p;

void vertex() {
	v_kind = UV2.x;
	v_n = NORMAL;
	v_p = VERTEX;
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// one drop in some of the cells of `size` m: (its slope x, y; how much of a drop there is)
vec3 drops(vec2 p, float size, float t, float share) {
	vec2 q = p / size;
	vec2 c = floor(q);
	vec3 h = hash3(vec3(c, 3.0));
	float run = t * (0.25 + 0.3 * h.x) + h.y * 9.0;
	vec3 k = hash3(vec3(c, floor(run) + 11.0));
	if (k.z > share) return vec3(0.0);
	float f = fract(run);
	float r = (0.10 + 0.17 * k.x) * smoothstep(1.0, 0.8, f);
	// (it creeps up the glass before the wind takes it)
	vec2 d = q - c - vec2(0.3 + 0.4 * k.y, 0.3 + 0.35 * k.x + 0.12 * f * f);
	float l = length(d) / max(r, 0.01);
	return vec3(d / max(r, 0.01), 1.0 - smoothstep(0.75, 1.0, l));
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float cover = v_kind > 19.5 ? mix(0.05, 0.35, f) : mix(0.13, 0.45, f) * mix(1.0, 0.45, inside);
	ALBEDO = tint * cover;
	ALPHA = cover;
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = mix(0.55, 0.2, inside);
	if (inside > 0.5 && real_air.y > 0.02 && v_kind < 19.5) {
		vec2 p = vec2(v_p.x, length(v_p.yz));
		vec3 a = drops(p, 0.021, real_wind.w, real_air.y * 0.75);
		vec3 b = drops(p + 0.37, 0.011, real_wind.w * 1.3, real_air.y * 0.6);
		vec3 k = a.z > b.z ? a : b;
		// a small lens: the sky below, the ground above, dark at its rim
		float low = 0.5 - 0.5 * k.y;
		float rim = smoothstep(0.4, 1.0, length(k.xy));
		ALBEDO = mix(ALBEDO, vec3(0.55) * low * low * (1.0 - 0.6 * rim) * 0.6, k.z);
		ALPHA = mix(ALPHA, 0.22 + 0.30 * rim, k.z);
	}
}

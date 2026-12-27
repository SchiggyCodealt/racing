// life_wake.gdshader (v8.0)
// ------------------------------------------------------------------
// The wake behind a boat under way (world/real/life_moving.gd): a strip laid along the course it has come (way: evenly spaced
// points), so it bends with it: white water at the stern, then two arms of foam that open and fade.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley;

uniform vec2 way[96];
uniform float long = 100.0;
uniform float at = 0.0;       // m along the course
uniform float wide = 1.0;     // half the boat's width
uniform float stern = 0.0;    // where its stern is, m from its origin
uniform float reach = 62.0;

varying vec2 v_p;             // m behind the stern, m across
varying float v_half;

vec2 on(float s) {
	float f = fract(s / long + 1.0) * 96.0;
	int i = int(f);
	return mix(way[i % 96], way[(i + 1) % 96], f - float(i));
}

void vertex() {
	float back = VERTEX.x * VERTEX.x * reach;
	float s = at + stern - back;
	vec2 p = on(s);
	vec2 d = normalize(on(s + 3.0) - on(s - 3.0));
	v_half = wide + 0.9 + back * 0.20;
	vec2 w = p + vec2(-d.y, d.x) * VERTEX.z * v_half;
	v_p = vec2(back, VERTEX.z * v_half);
	VERTEX = vec3(w.x, 0.05 + 0.10 * exp(-back * 0.3), w.y);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + 1.0), f.x), f.y);
}

void fragment() {
	// (the foam stays where it is in the water: the pattern runs back as the boat goes on)
	vec2 q = vec2(v_p.x - at, v_p.y);
	float n = noise(q * vec2(0.9, 1.6)) * 0.6 + noise(q * vec2(2.6, 3.9)) * 0.4;
	float side = abs(v_p.y);
	float arm = v_half - 0.55 - v_p.x * 0.012;
	float arms = exp(-pow((side - arm) / (0.35 + v_p.x * 0.012), 2.0)) * exp(-v_p.x * 0.035);
	float mid = exp(-pow(side / (wide * 0.75 + v_p.x * 0.02), 2.0)) * (0.35 * exp(-v_p.x * 0.028) + 0.9 * exp(-v_p.x * 0.22));
	float foam = arms * smoothstep(0.32, 0.72, n + 0.25 * arms) + mid * smoothstep(0.18, 0.62, n + 0.35 * mid);
	float end = smoothstep(reach, reach * 0.6, v_p.x) * smoothstep(-0.2, 0.6, v_p.x + 0.4);
	ALBEDO = vec3(0.80, 0.86, 0.88);
	ALPHA = clamp(foam, 0.0, 0.92) * end;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}

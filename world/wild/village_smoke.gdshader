// village_smoke.gdshader (v8.2): columns of smoke. An instance is a chimney: one ribbon that faces the camera, along a line that rises,
// is blown away and sways (UV.y 0 .. 1 along it, VERTEX.x -1 .. 1 across), with noise that drifts up it.
// INSTANCE_CUSTOM: x phase, y how high it rises (m), z its size, w 1: from a camp fire (thinner)
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
global uniform vec4 real_wind;
uniform float far = 420.0;
uniform vec3 tint = vec3(0.62, 0.64, 0.68);                // (v8.3) of dust it is the ground's colour
varying float v_a;
varying float v_id;

vec3 line_at(float t, vec4 id) {
	float up = id.y * (1.0 - pow(1.0 - t, 1.5));
	float blow = pow(t, 1.6) * id.y * 0.8;
	float s = TIME * 0.7 + id.x * 40.0;
	return vec3(real_wind.x * blow + sin(t * 6.5 - s) * 0.5 * t * id.z, up, real_wind.y * blow + cos(t * 5.1 - s * 0.83) * 0.5 * t * id.z);
}

void vertex() {
	vec4 id = INSTANCE_CUSTOM;
	float t = UV.y;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 p = o + line_at(t, id);
	vec3 along = line_at(min(t + 0.03, 1.0), id) - line_at(max(t - 0.03, 0.0), id);
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float d = length(eye);
	float r = (0.15 + 0.12 * id.w + 1.5 * pow(t, 1.2)) * id.z;
	float least = d * 0.0014;                               // about a pixel: thinner than that it only gets fainter
	float thin = min(r / least, 1.0);
	p += normalize(cross(along, eye)) * VERTEX.x * max(r, least);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
	VERTEX = p - o;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0) + eye / d * 0.6);
	v_a = smoothstep(0.0, 0.03, t) * pow(1.0 - t, 1.25) * (1.0 - smoothstep(far * 0.6, far, d)) * mix(0.62, 0.42, id.w) * thin;
	v_id = id.x * 19.0;
}

float hash(vec2 p) {
	p = fract(p * vec2(0.3183, 0.3679) + 0.1);
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y * (p.x + p.y));
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float t = UV.y;
	vec2 c = vec2(x * 1.3 + v_id, 9.0 * pow(t, 0.65) - TIME * 0.9);
	float n = noise(c) * 0.62 + noise(c * 2.7 + 5.0) * 0.38;
	float a = 1.0 - smoothstep(0.15, 1.0, abs(x) + (n - 0.45) * 1.2 * smoothstep(0.0, 0.35, t));
	a *= mix(1.0, smoothstep(0.18, 0.72, n), smoothstep(0.05, 0.6, t)) * (1.0 - smoothstep(0.85, 1.0, abs(x)));
	ALBEDO = tint;
	ALPHA = a * v_a;
	BACKLIGHT = vec3(0.3);
}

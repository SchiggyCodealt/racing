// landmarks_water.gdshader (v8.0): the still, clear water of pools and fountains, with the tiles seen through it.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://world/real/landmarks.gdshaderinc"

float wave(vec2 p) {
	return sin(p.x * 2.1 + TIME * 1.1) * 0.5 + sin(p.y * 2.7 - TIME * 1.3 + p.x * 0.8) * 0.35 + sin((p.x + p.y) * 4.9 + TIME * 2.1) * 0.15;
}

void vertex() {
	layer = slot(COLOR.a);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.08;
	float h = wave(p);
	vec2 d = vec2(wave(p + vec2(e, 0.0)) - h, wave(p + vec2(0.0, e)) - h) / e;
	vec3 tiles = texture(albedo_tex, vec3(p * 0.5 + d * 0.02, 19.0)).rgb;
	float net = pow(abs(sin(p.x * 1.9 + d.x * 1.6 + TIME * 0.4) * sin(p.y * 1.7 + d.y * 1.6 - TIME * 0.3)), 6.0);
	ALBEDO = tiles * COLOR.rgb * 2.0 * (0.75 + 0.7 * net);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-d.x * 0.045, 1.0, -d.y * 0.045)), 0.0)).xyz);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
}

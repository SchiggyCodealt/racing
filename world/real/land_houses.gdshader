shader_type spatial;
// land_houses.gdshader (v8.0): the towns on the far hills, one box a house. Instance data: R random, G B A size / 64 m.
#include "res://world/real/land_haze.gdshaderinc"

varying vec3 wp;
varying flat vec3 wall;
varying flat vec3 size;
varying flat float kind;

float hash(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float r = INSTANCE_CUSTOM.r;
	size = INSTANCE_CUSTOM.gba * 64.0;
	kind = UV2.x;
	vec3 c = mix(vec3(0.72, 0.66, 0.55), vec3(0.74, 0.56, 0.40), hash(r + 0.1));
	c = mix(c, vec3(0.78, 0.76, 0.71), step(0.45, hash(r + 0.3)));
	c = mix(c, vec3(0.66, 0.46, 0.34), step(0.88, hash(r + 0.5)));
	wall = c * (0.75 + 0.35 * hash(r + 0.7));
	if (kind > 1.5) {
		wall = mix(vec3(0.42, 0.21, 0.13), vec3(0.50, 0.47, 0.43), step(0.55 - size.y * 0.012, hash(r + 0.9)));
	}
}

void fragment() {
	vec3 a = wall;
	if (kind < 1.5) {
		vec2 q = vec2(UV.x * (kind > 0.5 ? size.z : size.x), UV.y * size.y) / vec2(3.4, 3.1);
		vec2 f = fract(q);
		float px = max(fwidth(q.x), fwidth(q.y));
		float w = step(0.30, f.x) * step(f.x, 0.70) * step(0.22, f.y) * step(f.y, 0.80);
		w = mix(w, 0.23, clamp(px * 1.6, 0.0, 1.0));
		a = mix(a, vec3(0.06, 0.07, 0.08), w * 0.85);
		a *= mix(1.0, 0.75, step(0.86, f.y) * (1.0 - clamp(px * 1.6, 0.0, 1.0)));
	}
	ALBEDO = a;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	FOG = haze(wp, CAMERA_POSITION_WORLD);
}

// road.gdshader (v8.2): the roads of the off-road tracks, see road.gdshaderinc.
shader_type spatial;
render_mode cull_back;

#include "road.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	PLACE
}

void fragment() {
	vec3 c;
	float r;
	vec2 n;
	float s;
	float a;
	road(VERTEX, c, r, n, s, a);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float near = 1.0 / (1.0 + length(VERTEX) * 0.012);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + vec3(n.x, 0.0, n.y) * near), 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = s;
}

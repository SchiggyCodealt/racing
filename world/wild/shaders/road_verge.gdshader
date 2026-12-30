// road_verge.gdshader (v8.2): the strip beside the road (ridges of loose stuff, snow banks, the flanks of the jumps), which thins
// out over the land; see road.gdshaderinc. Drawn a hair nearer to the camera than it is, so it never fights with the land.
shader_type spatial;
render_mode skip_vertex_transform, cull_back, blend_mix, depth_prepass_alpha;

#include "road.gdshaderinc"

uniform float pull = 0.0012;
varying vec3 up_w;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	PLACE
	up_w = NORMAL;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * (1.0 - pull);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c;
	float r;
	vec2 n;
	float s;
	float a;
	road(VERTEX, c, r, n, s, a);
	float near = 1.0 / (1.0 + length(VERTEX) * 0.012);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normalize(up_w) + vec3(n.x, 0.0, n.y) * near), 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = s;
	ALPHA = a * COLOR.a;
}

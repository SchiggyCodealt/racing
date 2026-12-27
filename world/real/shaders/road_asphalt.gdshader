// road_asphalt.gdshader (v8.0): the street a real track runs on, see road_common.gdshaderinc.
// Mesh: UV = (m left of the middle, m along the lap), CUSTOM0 = the racing line (line).
shader_type spatial;
render_mode cull_back;

#include "road_common.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
}

void fragment() {
	vec3 a;
	float r;
	vec2 n;
	asphalt(wpos.xz, road_uv, line, vec2(0.0), 1.0, 1.0, 0.0, a, r, n);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// (far away the grain averages out: less of it, or the road glitters)
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt(up, n, 0.75 * near), 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.42;
}

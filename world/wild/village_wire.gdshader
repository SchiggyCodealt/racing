// village_wire.gdshader (v8.2): wires, ropes of cable cars: ribbons turned to the eye, at least about a pixel wide.
// NORMAL = the way it runs, UV: x side, y half its thickness (m)
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
uniform vec4 tint : source_color = vec4(0.10, 0.10, 0.11, 1.0);
varying float thin;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = CAMERA_POSITION_WORLD - p;
	float d = length(to);
	vec3 side = normalize(cross(NORMAL, to));
	float pixel = d * 1.3 / VIEWPORT_SIZE.y / max(abs(PROJECTION_MATRIX[1][1]), 0.1);
	float r = max(UV.y, pixel * 0.5);
	thin = UV.y / r;
	VERTEX += side * UV.x * r;
	NORMAL = normalize(to);
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = clamp(0.25 + thin * 1.2, 0.0, 1.0);
	ROUGHNESS = 0.8;
}

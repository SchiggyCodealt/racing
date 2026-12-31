// road_lamp.gdshader (v8.3): the lamps of the walled tracks' kit: the vertex colour shines, more towards its middle; by day only glass.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform float glow = 6.0;

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = 1.0 - 0.45 * smoothstep(0.5, 1.0, max(d.x, d.y));
	ALBEDO = COLOR.rgb * 0.55;
	ROUGHNESS = 0.25;
	SPECULAR = 0.5;
	EMISSION = COLOR.rgb * glow * edge;
}

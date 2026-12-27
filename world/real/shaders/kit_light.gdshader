// kit_light.gdshader (v8.0): lamps and monitors of the trackside kit: the vertex colour shines; blue ones are screens
// with rows of figures on them. UV = 0..1 over the lamp or screen.
shader_type spatial;
render_mode cull_back;

uniform float glow = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (c.b > c.r * 1.5) {
		vec2 g = UV * vec2(14.0, 9.0);
		vec2 i = floor(g);
		float on = step(hash(vec2(i.y, 7.0)) * 14.0, i.x + 6.0) * step(0.5, hash(i + 3.0)) * step(0.45, fract(g.y));
		c = mix(c * 0.45, mix(vec3(0.6, 0.75, 0.9), vec3(0.9, 0.7, 0.15), step(0.85, hash(i))), on * 0.45);
	}
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.3;
	EMISSION = c * glow;
}

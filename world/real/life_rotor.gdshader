// life_rotor.gdshader (v8.0): the blur of a turning rotor: a faint disc, a little darker where the blades have just been.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float streak = pow(0.5 + 0.5 * sin(a * 3.0 + TIME * 41.0), 3.0);
	ALBEDO = vec3(0.06);
	ALPHA = (0.10 + 0.22 * streak) * smoothstep(1.0, 0.985, r) * smoothstep(0.03, 0.12, r);
	ROUGHNESS = 0.6;
}

shader_type spatial;
render_mode blend_mix, depth_draw_never;
// land_paint.gdshader (v8.0): worn road paint on the streets around the track.
uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wp;

void vertex() {
	wp = VERTEX;
	VERTEX.y += 0.012;
}

void fragment() {
	float n = texture(tex_a, vec3(wp.xz / 1.3, 2.0)).g;
	float m = texture(tex_a, vec3(wp.xz / 9.0, 2.0)).g;
	float wear = smoothstep(0.24, 0.36, n * 0.6 + m * 0.4 + 0.02);
	ALBEDO = vec3(0.70, 0.69, 0.66) * (0.7 + n * 0.8);
	ALPHA = mix(0.25, 0.86, wear);
	ROUGHNESS = 0.75;
}

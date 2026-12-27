// kit_net.gdshader (v8.0): the debris fence's wire mesh and cables (tr_fence, 2 m x 2.8 m), blended rather than cut out,
// so far away it thins to a grey haze as a real one does instead of flickering.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D net_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 t = texture(net_tex, UV);
	ALBEDO = t.rgb * vec3(0.62, 0.63, 0.65);
	ROUGHNESS = 0.55;
	METALLIC = 0.2;
	SPECULAR = 0.4;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.6, 0.0));
	ALPHA = clamp(t.a * 1.15, 0.0, 1.0);
}

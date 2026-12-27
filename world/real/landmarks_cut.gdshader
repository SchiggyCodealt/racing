// landmarks_cut.gdshader (v8.0): railings, balusters and awning fringes: cards with holes, seen from both sides.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D cut_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec4 a = texture(cut_tex, UV);
	// keep thin bars alive in the distance
	float lod = textureQueryLod(cut_tex, UV).x;
	ALPHA = a.a * (1.0 + max(lod, 0.0) * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = a.rgb * COLOR.rgb * 2.0;
	ROUGHNESS = 0.7;
	AO = UV2.x;
	NORMAL = FRONT_FACING ? NORMAL : NORMAL;
}

// landmarks_cut.gdshaderinc (v8.0): railings, balusters and awning fringes: cards with holes, seen from both sides.
uniform sampler2D cut_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

#ifdef AFLOAT
instance uniform vec4 paint : source_color = vec4(1.0);
instance uniform float sway = 1.0;
instance uniform vec4 accent : source_color = vec4(0.1, 0.15, 0.3, 1.0);

void vertex() {
	afloat(VERTEX, NORMAL, MODEL_MATRIX[3].xyz, sway);
}
#endif

void fragment() {
	vec4 a = texture(cut_tex, UV);
	// keep thin bars alive in the distance
	float lod = textureQueryLod(cut_tex, UV).x;
	ALPHA = a.a * (1.0 + max(lod, 0.0) * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = a.rgb * COLOR.rgb * 2.0;
	ROUGHNESS = 0.7;
	AO = UV2.x;
}

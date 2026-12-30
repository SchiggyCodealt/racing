// village_cut.gdshader (v8.2): railings, wire, tape, fronds: cards with holes, seen from both sides.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D cut_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float snow = 0.0;
global uniform float real_wet;

void fragment() {
	vec4 a = texture(cut_tex, UV);
	// keep thin bars alive in the distance (wire and netting rather vanish than turn into a wall)
	float lod = textureQueryLod(cut_tex, UV).x;
	float strip = floor(fract(UV.y) * 8.0);
	ALPHA = a.a * (1.0 + clamp(lod, 0.0, strip > 1.5 && strip < 3.5 ? 0.7 : 9.0) * 0.35);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = a.rgb * COLOR.rgb * 2.0 * (1.0 - 0.35 * real_wet);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.75;
	AO = UV2.x;
}

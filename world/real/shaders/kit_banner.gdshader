// kit_banner.gdshader (v8.0): printed cloth on barriers, fences and stands: tr_banners, 8 rows of 8 m.
// UV = 0..1 over one 2 m piece; INSTANCE_CUSTOM = (which quarter of the 8 m, 0..3; row 0..7; -, 0.01..1 how dirty).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D banner_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec4 inst;
varying vec3 wpos;

void vertex() {
	inst = INSTANCE_CUSTOM;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2((clamp(UV.x, 0.002, 0.998) + inst.x) / 4.0, (inst.y + clamp(UV.y, 0.01, 0.99)) / 8.0);
	vec3 c = texture(banner_tex, uv).rgb;
	float soft = texture(macro_tex, vec2(wpos.x + wpos.z, wpos.y * 2.0) / 6.0).a;
	float fold = texture(macro_tex, vec2((wpos.x + wpos.z) / 5.0, wpos.y / 26.0)).g;
	c *= 0.80 + 0.22 * soft + 0.12 * fold;
	vec4 along = texture(macro_tex, vec2(wpos.y / 1.1 + 0.31, (wpos.x + wpos.z) / 23.0));
	float s = smoothstep(0.86 - 0.12 * inst.a, 0.95, along.g + soft * 0.1);
	c = mix(c, vec3(0.03), s * 0.55);
	c = mix(c, vec3(0.06, 0.055, 0.045), (1.0 - smoothstep(0.0, 0.25, 1.0 - UV.y)) * 0.45 * (0.4 + soft));
	ALBEDO = c;
	ROUGHNESS = 0.62 + 0.15 * soft;
	SPECULAR = 0.35;
	vec3 n = NORMAL;
	n.x += (fold - 0.5) * 0.16;
	NORMAL = normalize(n);
}

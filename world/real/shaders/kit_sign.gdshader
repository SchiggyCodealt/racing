// kit_sign.gdshader (v8.0): road signs and boards, cells of tr_signs (8 x 8). UV in cells from the instance's own cell;
// INSTANCE_CUSTOM = (cell x, cell y, -, -). glow > 0: an LED board (dots, lit).
shader_type spatial;
render_mode cull_back;

uniform sampler2D sign_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 cell = vec2(0.0); // added to the instance's
uniform float glow = 0.0;
uniform float dots = 40.0; // LED dots a cell

varying vec2 at;

void vertex() {
	at = (UV + INSTANCE_CUSTOM.xy + cell) / 8.0;
}

void fragment() {
	vec4 t = texture(sign_tex, at);
	if (glow > 0.0) {
		vec2 g = at * 8.0 * dots;
		vec2 f = fract(g) - 0.5;
		float w = max(fwidth(g.x), fwidth(g.y));
		float dot_ = mix(smoothstep(0.46, 0.30, length(f)) * 1.7, 0.75, clamp(w * 1.6 - 0.4, 0.0, 1.0));
		ALBEDO = vec3(0.012);
		ROUGHNESS = 0.4;
		EMISSION = t.rgb * dot_ * glow;
	} else {
		ALBEDO = t.rgb * 0.9;
		ROUGHNESS = 0.45;
		ALPHA = t.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
	}
}

// car_real_glass.gdshader: the clear parts of a realistic car: the windscreen (kind 19) and the lamps' covers (20): clear
// looking straight through, a mirror of the sky at a slant. The light it mirrors is added whole (premultiplied alpha),
// what it covers is only its tint. `inside` (CarModel.view "cockpit"): seen by the driver, hardly there: the road must show.
shader_type spatial;
render_mode blend_premul_alpha, depth_draw_never, cull_back, specular_schlick_ggx, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.30, 0.34, 0.37);
uniform float inside = 0.0; // 0 from outside, 1 from the driver's seat

varying float v_kind;
varying vec3 v_n;

void vertex() {
	v_kind = UV2.x;
	v_n = NORMAL;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float cover = v_kind > 19.5 ? mix(0.05, 0.35, f) : mix(0.13, 0.45, f) * mix(1.0, 0.45, inside);
	ALBEDO = tint * cover;
	ALPHA = cover;
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = mix(0.55, 0.2, inside);
}

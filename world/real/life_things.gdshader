// life_things.gdshader (v8.0): small things with colours at their vertices (helicopter, skippers): COLOR.a = how glossy.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.7, 0.12, COLOR.a);
	SPECULAR = 0.5;
	CLEARCOAT = COLOR.a * 0.6;
	CLEARCOAT_ROUGHNESS = 0.08;
}

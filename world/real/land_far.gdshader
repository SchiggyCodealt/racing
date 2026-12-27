shader_type spatial;
render_mode cull_disabled;
// land_far.gdshader (v8.0): hills, mountains and the coast around a real place, seen from a kilometre or more away.
// UV = the true place in metres (the mesh is squeezed further out); vertex colour: R built-up, G how flat, B height / 1200 m.

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec3 n = normalize(wn);
	vec3 big = texture(tex_a, vec3(UV / 900.0, 4.0)).rgb;
	vec3 mid = texture(tex_a, vec3(UV.yx / 210.0 + 0.3, 4.0)).rgb;
	vec3 fine = texture(tex_a, vec3(UV / 67.0, 4.0)).rgb;
	float g = big.g * 0.4 + mid.g * 0.35 + fine.g * 0.25;
	float v = clamp((g - 0.20) * 4.2, 0.0, 1.0);
	float steep = smoothstep(0.90, 0.70, COLOR.g + (v - 0.5) * 0.16);
	// maquis and pines, thinner and drier higher up; pale limestone where it is steep
	vec3 green = mix(vec3(0.018, 0.034, 0.012), vec3(0.085, 0.100, 0.042), v);
	vec3 dry = mix(vec3(0.050, 0.060, 0.026), vec3(0.23, 0.205, 0.135), v);
	vec3 a = mix(green, dry, clamp(COLOR.b * 1.5 + (v - 0.5) * 0.7 - 0.12, 0.0, 1.0));
	vec3 rock = mix(vec3(0.14, 0.13, 0.115), vec3(0.52, 0.48, 0.42), clamp((mid.r - 0.12) * 3.4, 0.0, 1.0));
	a = mix(a, rock, steep);
	vec3 town = mix(vec3(0.16, 0.17, 0.11), vec3(0.42, 0.38, 0.32), v);
	a = mix(a, town, COLOR.r * 0.7 * (1.0 - steep));
	ALBEDO = a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	vec3 bump = (mid - 0.2) * vec3(1.0, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + vec3(bump.r - bump.b * 0.5, 0.0, fine.g - 0.2) * 1.4), 0.0)).xyz);
}

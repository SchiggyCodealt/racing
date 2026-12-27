shader_type spatial;
render_mode cull_disabled;
// land_far.gdshader (v8.0): hills, mountains and the coast around a real place, seen from a kilometre or more away.
// UV = the true place in metres (the mesh is squeezed further out); vertex colour: R built-up, G how flat, B height / 1200 m.

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://world/real/land_haze.gdshaderinc"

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
	float steep = smoothstep(0.90, 0.74, COLOR.g + (v - 0.5) * 0.16);
	// maquis and pines, thinner and drier higher up; pale limestone where it is steep
	vec3 green = mix(vec3(0.030, 0.050, 0.020), vec3(0.115, 0.120, 0.060), v);
	vec3 dry = mix(vec3(0.090, 0.095, 0.050), vec3(0.26, 0.24, 0.175), v);
	vec3 a = mix(green, dry, clamp(COLOR.b * 1.5 + (v - 0.5) * 0.7 - 0.12, 0.0, 1.0));
	vec3 rock = mix(vec3(0.20, 0.19, 0.17), vec3(0.50, 0.47, 0.42), clamp((mid.r - 0.12) * 3.4, 0.0, 1.0));
	a = mix(a, rock, steep);
	vec3 town = mix(vec3(0.16, 0.17, 0.11), vec3(0.42, 0.38, 0.32), v);
	a = mix(a, town, COLOR.r * 0.7 * (1.0 - steep));
	ALBEDO = a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	vec3 bump = (mid - 0.2) * vec3(1.0, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + vec3(bump.r - bump.b * 0.5, 0.0, fine.g - 0.2) * 1.4), 0.0)).xyz);
	FOG = haze(wp, CAMERA_POSITION_WORLD);
}

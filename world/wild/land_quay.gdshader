shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
// land_quay.gdshader (v8.3): a harbour's wall (land_sea.gd): courses of stone, a pale coping, dark and green where the tide wets it.
// UV: m along the wall, m over the sea. COLOR.r: 1 = the coping.
uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 stone : source_color = vec3(0.62, 0.57, 0.49);
varying float top;
varying vec3 wp;

void vertex() {
	top = COLOR.r;
	wp = VERTEX;
}

float line_(float x, float w) {
	float s = fwidth(x) + 0.004;
	return 1.0 - smoothstep(w, w + s, abs(fract(x + 0.5) - 0.5));
}

void fragment() {
	vec2 p = top > 0.5 ? wp.xz : UV;
	vec4 d = texture(tex_d, vec3(p / 2.4, 7.0));
	vec3 photo = texture(tex_a, vec3(p / 2.4, 7.0)).rgb / vec3(0.1863, 0.1397, 0.1020);
	float n = texture(noise_tex, wp.xz / 23.0 + UV.y * 0.05).b;
	vec3 a = stone * mix(vec3(1.0), photo, 0.45) * (0.75 + 0.5 * n);
	float course = floor(UV.y / 0.55);
	float joint = top > 0.5 ? line_(UV.x / 1.4, 0.008) : max(line_(UV.y / 0.55, 0.03), line_(UV.x / 1.15 + course * 0.5, 0.013));
	a *= 1.0 - 0.55 * joint * (1.0 - smoothstep(0.1, 0.5, fwidth(UV.x)));
	a *= mix(0.86 + 0.28 * fract(sin(course * 12.9 + floor(UV.x / 1.15 + course * 0.5) * 78.2) * 43758.5), 1.15, top);
	float wet = (1.0 - smoothstep(0.35, 1.0, UV.y + (n - 0.5) * 0.7)) * (1.0 - top);
	a = mix(a, vec3(0.035, 0.045, 0.025), wet * 0.8);
	ALBEDO = a;
	ROUGHNESS = mix(0.85, 0.45, wet);
	SPECULAR = 0.35;
	AO = 0.6 + 0.4 * d.b;
}

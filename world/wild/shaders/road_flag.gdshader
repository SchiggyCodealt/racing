// road_flag.gdshader (v8.2): the feather flags beside a rally's road: a print of tr_banners up the cloth, moving in the wind.
// UV = (0..1 up the cloth, 0..1 from the pole outwards); INSTANCE_CUSTOM.y = which print, 0..7.
shader_type spatial;
render_mode cull_disabled;

global uniform float real_wet;
global uniform vec4 real_wind;

uniform sampler2D banner_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;

varying float row;
varying float fold;

void vertex() {
	row = INSTANCE_CUSTOM.y;
	vec3 p = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = real_wind.w * 5.0 + p.x * 1.7 + p.z * 2.3;
	float free = UV.y * (0.35 + 0.65 * (1.0 - UV.x));
	float a = t + UV.x * 7.0 - UV.y * 3.0;
	float amp = 0.05 + 0.10 * clamp(real_wind.z, 0.0, 1.5);
	VERTEX.z += (sin(a) * 0.7 + sin(a * 1.9 + 1.0) * 0.3) * amp * free;
	fold = cos(a) * amp * 7.0 * free;
	NORMAL = normalize(vec3(cos(a) * amp * 3.0 * UV.y, -fold, 1.0));
}

void fragment() {
	vec3 c = texture(banner_tex, vec2(UV.x * 0.5, (row + clamp(UV.y, 0.03, 0.97)) / 8.0)).rgb;
	float soft = texture(macro_tex, vec2(UV.x * 0.7 + row * 0.3, UV.y * 0.2)).a;
	c *= 0.82 + 0.22 * soft + 0.05 * fold;
	ALBEDO = c * mix(1.0, 0.75, real_wet);
	ROUGHNESS = mix(0.8, 0.5, real_wet);
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.35;
}

// road_sign.gdshader (v8.2): signs, arrows, boards, printed cloth, tape and net: cells of wr_signs (8 x 8).
// UV in cells from the instance's own cell; INSTANCE_CUSTOM = (cell x, cell y, how much it moves in the wind, snow and battered
// as in road_kit.gdshaderinc). Signs shine back a little of what the head lamps throw at them.
shader_type spatial;
render_mode cull_disabled;

global uniform float real_wet;
global uniform vec4 real_wind;

uniform sampler2D sign_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 dust : source_color = vec3(0.4, 0.34, 0.27);
uniform float glow = 0.0;                 // lit boards at night (v8.3)

varying vec2 at;
varying vec3 wpos;
varying float worn;
varying float snow;

void vertex() {
	at = (UV + INSTANCE_CUSTOM.xy) / 8.0;
	snow = floor(INSTANCE_CUSTOM.a) / 8.0;
	worn = fract(INSTANCE_CUSTOM.a);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (INSTANCE_CUSTOM.b > 0.0) {
		float free = 4.0 * UV.x * 0.125 * (1.0 - UV.x * 0.125);
		float w = sin(real_wind.w * 5.3 + wpos.x * 1.9 + wpos.z * 1.3 + UV.x * 1.4) * 0.6 + sin(real_wind.w * 8.9 + wpos.x * 3.1 + UV.x * 2.3) * 0.4;
		VERTEX.z += w * INSTANCE_CUSTOM.b * free * (0.4 + real_wind.z);
		VERTEX.y += cos(real_wind.w * 7.1 + wpos.z * 2.0 + UV.x) * INSTANCE_CUSTOM.b * 0.3 * free;
	}
}

void fragment() {
	vec4 t = texture(sign_tex, at);
	float soft = texture(macro_tex, (wpos.xz + wpos.y) / 2.7).a;
	float fine = texture(macro_tex, (wpos.zx + wpos.y * 1.3) / 0.7).a;
	vec3 c = t.rgb * (0.80 + 0.16 * soft);
	c = mix(c, vec3(dot(c, vec3(0.33))), 0.10 + 0.12 * worn);
	c = mix(c, dust, smoothstep(0.62, 1.0, fine * 0.6 + soft * 0.5) * 0.45 * (0.4 + worn));
	c = mix(c, vec3(0.78, 0.82, 0.87), smoothstep(0.72, 0.86, fine * 0.5 + soft * 0.6) * snow * 0.7);
	ALBEDO = c;
	ROUGHNESS = mix(0.55, 0.22, real_wet);
	SPECULAR = 0.4;
	EMISSION = c * glow;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}

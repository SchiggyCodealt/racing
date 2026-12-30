// village_way.gdshader (v8.2): a worn way over grass, sand or snow: soil laid bare where feet and wheels go, frayed at its edges.
// UV: x across (-1 .. 1), y metres along. COLOR: r kind (0 a track with two ruts, 0.5 a lane, 1 a foot path), g fading at its ends,
// b half its width / 10 m
shader_type spatial;
render_mode blend_mix, depth_draw_never, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dust : source_color = vec4(0.4, 0.33, 0.25, 0.5);
uniform float snow = 0.0;
global uniform float real_wet;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// towards the eye: the ground is drawn coarser far away
	vec3 v = (VIEW_MATRIX * vec4(wpos, 1.0)).xyz;
	float d = length(v);
	POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - clamp(0.06 / max(d, 0.5) + 0.0035, 0.0, 0.05)), 1.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 g = texture(albedo_tex, vec3(wpos.xz * 0.043, 33.0)).rgb;
	vec3 g2 = texture(albedo_tex, vec3(wpos.xz * 0.37, 33.0)).rgb;
	vec3 soil = texture(albedo_tex, vec3(wpos.xz * 0.28, 27.0)).rgb;
	float w = COLOR.b * 10.0;
	float x = abs(UV.x) * w / (w * 0.74);              // 1 at the way's own edge
	float edge = 1.0 - smoothstep(0.62, 1.12, x + (g.r - 0.5) * 0.7 + (g2.r - 0.5) * 0.4);
	float a = edge * 0.82;
	if (COLOR.r < 0.25) {                                // two ruts, 1.5 m apart, grass between them
		float r = abs(abs(UV.x * w + (g.g - 0.5) * 0.5) - 0.78);
		a = max(1.0 - smoothstep(0.16, 0.48, r + (g2.r - 0.5) * 0.3), edge * (0.18 + 0.30 * g2.g)) * smoothstep(-0.1, 0.4, edge + 0.3);
	} else if (COLOR.r > 0.75) {
		a = edge * (0.55 + 0.35 * g2.r);
	}
	vec3 c = dust.rgb * (0.55 + 0.75 * soil.r) * (0.85 + 0.3 * g.g);
	c = mix(c, vec3(0.62, 0.66, 0.73) * (0.75 + 0.4 * soil.r), clamp(snow * 1.4, 0.0, 1.0));   // trodden snow
	ALBEDO = c * (1.0 - 0.4 * real_wet);
	ALPHA = clamp(a, 0.0, 1.0) * COLOR.g;
	ROUGHNESS = mix(0.95, 0.35 + 0.4 * g2.r, real_wet);
	SPECULAR = 0.3;
}

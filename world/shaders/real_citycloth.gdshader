// real_citycloth.gdshader (v8.0): awnings, parasols and dishes (MultiMeshes). COLOR the cloth, a = share of stripes;
//   INSTANCE_CUSTOM = length in metres, seed, second colour (0 white, 1 darker)
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
varying flat vec4 cu;

void vertex() {
	cu = INSTANCE_CUSTOM;
}

void fragment() {
	float x = UV.x * cu.x;
	float w = fwidth(x);
	float st = abs(fract(x / 0.36) - 0.5) * 0.36;
	float on = clamp((st - 0.09) / max(w, 1e-4) + 0.5, 0.0, 1.0) * step(0.5, COLOR.a);
	on = mix(on, 0.5 * step(0.5, COLOR.a), smoothstep(0.12, 0.3, w));
	vec3 c = mix(COLOR.rgb, mix(vec3(0.74, 0.71, 0.64), COLOR.rgb * 0.6, cu.z), on);
	vec4 n = texture(tex_noise, vec2(x, UV.y) * 0.21 + cu.y);
	c *= 0.86 + 0.26 * n.r;
	c = mix(c, c * 0.75, smoothstep(0.55, 0.8, n.g) * 0.5);
	if (UV.y > 1.5) c = vec3(0.6);
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	BACKLIGHT = c * 0.35;
	if (UV.y > 0.93 && UV.y < 1.05 && cu.w < 0.5) {     // scalloped edge
		float s = abs(fract(x / 0.24) - 0.5) * 2.0;
		if (UV.y > 0.94 + 0.06 * sqrt(1.0 - s * s * 0.99) && w < 0.08) discard;
	}
}

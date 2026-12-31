// race_works.gdshader (v8.3): what is built round, under and over the walled tracks' roads (world/wild/road_works.gd).
// UV = metres (along, down or across); COLOR.rgb tints it; UV2 = (what it is, how much light of a tunnel's lamps falls on it):
//   0 concrete, cast in panels   1 coursed stone   2 a tunnel's cladding   3 painted steel   4 planks   5 a row of lamps   6 turf
shader_type spatial;
render_mode cull_disabled;

global uniform float real_wet;

uniform sampler2D grain_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 stone : source_color = vec3(0.60, 0.55, 0.47);
uniform vec3 tube = vec3(1.0, 0.93, 0.80);
uniform float glow = 5.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 x = abs(NORMAL.y) > 0.9 ? vec3(1.0, 0.0, 0.0) : cross(vec3(0.0, 1.0, 0.0), NORMAL);
	TANGENT = normalize(x - NORMAL * dot(x, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	int what = int(UV2.x + 0.5);
	vec2 u = UV;
	float far = max(length(dFdx(u)), length(dFdy(u)));
	vec4 wide = texture(macro_tex, u / vec2(31.0, 23.0));
	float soft = texture(macro_tex, u / 9.7 + 0.3).a;
	float fine = texture(macro_tex, u / 1.9 + 0.6).a;
	float run = texture(macro_tex, vec2(u.y / 40.0, u.x / 5.0).yx).g;
	vec3 c = COLOR.rgb;
	float r = 0.9;
	float metal = 0.0;
	vec3 e = vec3(0.0);
	NORMAL_MAP = vec3(0.5, 0.5, 1.0);
	if (what == 0) {
		float g = dot(texture(grain_tex, u / 2.6).rgb, vec3(0.33)) / 0.0455;
		c *= (0.72 + 0.28 * wide.a + 0.22 * soft) * (0.88 + 0.12 * clamp(g, 0.0, 2.0));
		c *= 1.0 - 0.38 * smoothstep(0.55, 0.85, run) * (0.5 + 0.5 * soft);
		vec2 j = abs(fract(u / vec2(4.0, 2.4)) - 0.5) * vec2(4.0, 2.4);
		float w = far + 0.004;
		float gap = max(smoothstep(2.0 - 0.012 - w, 2.0, j.x), smoothstep(1.2 - 0.012 - w, 1.2, j.y)) * 0.55 / (1.0 + far * 16.0);
		c *= 1.0 - gap;
	} else if (what == 1) {
		vec4 m = texture(masonry_tex, u / 4.0);
		c *= stone * m.a * 2.0 * (0.70 + 0.35 * wide.a + 0.25 * soft);
		c *= 1.0 - 0.30 * smoothstep(0.55, 0.85, run);
		c = mix(c, c * vec3(0.55, 0.62, 0.42), smoothstep(0.55, 0.75, soft * 0.6 + wide.a * 0.4) * 0.5);
		NORMAL_MAP = vec3(m.rg, 1.0);
		NORMAL_MAP_DEPTH = 0.8;
	} else if (what == 2) {
		vec2 j = abs(fract(u / vec2(1.5, 1.05)) - 0.5) * vec2(1.5, 1.05);
		float w = far + 0.003;
		float gap = max(smoothstep(0.75 - 0.010 - w, 0.75, j.x), smoothstep(0.525 - 0.010 - w, 0.525, j.y)) / (1.0 + far * 20.0);
		float each = texture(macro_tex, (floor(u / vec2(1.5, 1.05)) + 0.5) / 37.0).a;
		c *= (0.90 + 0.16 * each) * (1.0 - 0.55 * gap);
		c *= 1.0 - 0.45 * smoothstep(0.2, 1.0, 0.55 * run + 0.45 * soft) * smoothstep(3.4, 0.4, u.y);
		r = 0.38 + 0.2 * soft;
	} else if (what == 3) {
		c *= 0.85 + 0.2 * soft;
		r = 0.45 + 0.2 * fine;
	} else if (what == 4) {
		float k = floor(u.y / 0.21);
		float each = fract(sin(k * 12.9898 + floor(u.x / 3.2 + fract(k * 0.37)) * 78.2) * 43758.5);
		float j = abs(fract(u.y / 0.21) - 0.5) * 2.0;
		c *= (0.72 + 0.5 * each) * (0.8 + 0.3 * texture(macro_tex, vec2(u.y / 0.9, u.x / 14.0)).g) * (1.0 - 0.7 * smoothstep(0.90, 0.97, j) / (1.0 + far * 30.0));
	} else if (what == 5) {
		float on = smoothstep(0.42, 0.40, abs(fract(u.x / 3.0) - 0.5));
		e = c * tube * glow * mix(0.03, 1.0, mix(on, 0.8, smoothstep(0.3, 1.5, far)));
		c = vec3(0.1);
		r = 0.4;
	} else {
		c *= (0.6 + 0.5 * wide.a + 0.4 * fine) * (0.8 + 0.4 * soft);
		r = 1.0;
	}
	float wet = real_wet * (1.0 - step(0.001, UV2.y));
	c *= 1.0 - 0.3 * wet;
	r = mix(r, 0.35, wet * 0.6);
	e += c * tube * UV2.y;
	ALBEDO = c;
	ROUGHNESS = r;
	METALLIC = metal;
	SPECULAR = 0.4;
	AO = 1.0 - 0.85 * step(0.001, UV2.y);
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = e;
}

// road_kit.gdshaderinc (v8.2)
// ------------------------------------------------------------------
// The off-road tracks' roadside kit: a trim sheet (tr_trackside: metal, paint, concrete; wr_trim: stone, bark, straw) tinted
// by the vertex colour (its alpha 0: also by the instance's), with what the place does to it: the road's dust or mud at the foot,
// rust on bare metal, snow lying on it, rain. INSTANCE_CUSTOM = (tint rgb, how much snow 0..8 in whole numbers + 0.01..0.99 how
// battered); 0 all over: a plain mesh. Included by road_kit.gdshader (closed shapes) and road_kit_thin.gdshader (seen from both sides).

global uniform float real_wet;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool plain = false;               // the sheet has no arm map: rough, no metal
uniform vec3 dust : source_color = vec3(0.4, 0.34, 0.27);
uniform float dirty = 1.0;
uniform float rust = 0.0;

varying vec4 inst;
varying vec3 wpos;
varying float foot;
varying float snow;

void vertex() {
	inst = INSTANCE_CUSTOM;
	snow = floor(inst.a) / 8.0;
	inst.a = fract(inst.a);
	foot = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (the sheet has no tangents to give: they run along the piece, u grows with x)
	vec3 x = abs(NORMAL.x) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(x - NORMAL * dot(x, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 arm = plain ? vec3(1.0, 0.92, 0.0) : texture(arm_tex, UV).rgb;
	vec3 tint = inst.a > 0.0 ? inst.rgb : vec3(1.0);
	c *= COLOR.rgb * mix(tint, vec3(1.0), COLOR.a);
	float rough = arm.g;
	float metal = arm.b;
	vec2 g = wpos.xz + wpos.y * vec2(0.7, 0.4);
	float soft = texture(macro_tex, g / 9.0).a;
	float fine = texture(macro_tex, g / 1.3 + 0.4).a;
	c *= 0.80 + 0.40 * soft;
	// rust: from the edges and in blotches, only on metal
	float rusty = smoothstep(0.78 - 0.6 * rust, 0.95 - 0.5 * rust, soft * 0.55 + fine * 0.45 + 0.12 * inst.a) * smoothstep(0.3, 0.6, metal) * step(0.01, rust);
	c = mix(c, mix(vec3(0.17, 0.065, 0.028), vec3(0.27, 0.13, 0.065), fine), rusty);
	rough = mix(rough, 0.95, rusty);
	metal *= 1.0 - rusty;
	// what the wheels throw up: thick at the foot, thin above
	float d = clamp((1.0 - smoothstep(-0.05, 0.30 + 0.45 * soft, foot)) * 0.75 + (1.0 - smoothstep(0.2, 1.3, foot)) * 0.38 * (0.3 + fine), 0.0, 0.9) * dirty * (0.55 + 0.6 * inst.a) * step(0.001, inst.a);
	c = mix(c, dust * (0.72 + 0.4 * fine), d * (1.0 - snow * 0.6));
	rough = mix(rough, 0.95, d);
	metal *= 1.0 - d;
	vec3 nm = texture(normal_tex, UV).rgb;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	if (snow > 0.05) {
		float s = smoothstep(0.62, 0.80, up + (fine - 0.5) * 0.45 + (snow - 0.5) * 0.35) * step(0.05, foot + 0.05);
		s = max(s, (1.0 - smoothstep(0.0, 0.16 + 0.30 * snow * fine, foot)) * 0.85);
		c = mix(c, vec3(0.78, 0.82, 0.87), s);
		rough = mix(rough, 0.85, s);
		metal *= 1.0 - s;
		nm = mix(nm, vec3(0.5, 0.5, 1.0), s * 0.7);
	}
	float wet = real_wet * (1.0 - snow);
	c *= mix(1.0, 0.62, wet * smoothstep(0.45, 0.9, rough) * (1.0 - metal));
	rough = mix(rough, 0.30, wet * 0.6 * (0.6 + 0.4 * max(up, 0.0)));
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.45;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 0.9;
}

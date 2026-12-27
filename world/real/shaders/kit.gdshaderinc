// kit.gdshaderinc (v8.0)
// ------------------------------------------------------------------
// The trackside kit's one material: the trim sheet tr_trackside, tinted by the vertex colour (its alpha 0: also by
// the instance's colour), with the dirt of the street: grime at the foot, black scrapes where cars leaned on it,
// uneven fading. INSTANCE_CUSTOM = (tint rgb, 0.01..1 how battered); 0 all over: a plain mesh, no tint.
// Included by kit.gdshader (closed shapes) and kit_thin.gdshader (sheet metal, seen from both sides).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float scrapes = 1.0;
uniform float grime = 1.0;

varying vec4 inst;
varying vec3 wpos;
varying float foot;

void vertex() {
	inst = INSTANCE_CUSTOM;
	foot = VERTEX.y;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (the sheet has no tangents to give: they run along the piece, u grows with x)
	vec3 x = abs(NORMAL.x) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	TANGENT = normalize(x - NORMAL * dot(x, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 arm = texture(arm_tex, UV).rgb;
	vec3 tint = inst.a > 0.0 ? inst.rgb : vec3(1.0);
	c *= COLOR.rgb * mix(tint, vec3(1.0), COLOR.a);
	float rough = arm.g;
	float metal = arm.b;
	float soft = texture(macro_tex, wpos.xz / 9.0 + wpos.y / 7.0).a;
	c *= 0.82 + 0.36 * soft;
	float battered = inst.a;
	vec4 along = texture(macro_tex, vec2(wpos.y / 1.1 + 0.31, (wpos.x + wpos.z) / 23.0));
	float band = smoothstep(0.10, 0.30, foot) * (1.0 - smoothstep(0.62, 0.95, foot));
	float s = smoothstep(0.80 - 0.18 * battered, 0.92, along.g + soft * 0.12) * band * scrapes;
	c = mix(c, vec3(0.022), s * 0.75);
	rough = mix(rough, 0.7, s);
	metal *= 1.0 - s;
	float g = (1.0 - smoothstep(0.0, 0.28 + 0.3 * soft, foot)) * step(-0.05, foot) * grime;
	c = mix(c, vec3(0.055, 0.048, 0.038), g * 0.62);
	rough = mix(rough, 0.95, g * 0.6);
	metal *= 1.0 - g * 0.8;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.45;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
}

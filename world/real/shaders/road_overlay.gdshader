// road_overlay.gdshader (v8.0): what lies on the street: patches of newer asphalt with their tar joints,
// paint, and decals (manhole covers, gratings, oil, cracks, skid marks from tr_road_decals).
// One mesh, drawn in the order of its triangles. UV and CUSTOM0 as in road_asphalt.
//   COLOR.a < 0.25   a patch: UV2 = 0..1 across and along, CUSTOM1 = (m across, m along, shade, smoothness)
//   COLOR.a ~ 0.5    paint: COLOR.rgb, CUSTOM1.x = how worn (0 fresh .. 1 gone)
//   COLOR.a > 0.75   a decal: UV2 in the atlas, CUSTOM1.x = how strong
shader_type spatial;
render_mode skip_vertex_transform, cull_back, depth_draw_never;

#include "road_common.gdshaderinc"

uniform sampler2D decal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D decal_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pull = 0.0008;

varying flat vec4 extra;
varying vec3 up_w;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
	extra = CUSTOM1;
	up_w = NORMAL;
	// a hair closer to the camera, so it never fights with the road below
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * (1.0 - pull);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a;
	float r;
	vec2 n;
	float alpha = 1.0;
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	if (COLOR.a < 0.25) {
		asphalt(wpos.xz, road_uv, line, extra.xy * 7.13 + 3.0, 0.8, extra.z, extra.w, a, r, n);
		// the joint, sealed with tar
		vec2 m = min(UV2, 1.0 - UV2) * extra.xy;
		float wob = texture(macro_tex, wpos.xz / 3.1).a * 0.05;
		float d = min(m.x, m.y);
		float tar = 1.0 - smoothstep(0.02 + wob, 0.035 + wob, d);
		a = mix(a, vec3(0.018), tar * 0.8);
		r = mix(r, 0.55, tar * 0.8);
		n *= 1.0 - tar * 0.8;
		alpha = smoothstep(0.0, 0.012, d + wob * 0.15);
	} else if (COLOR.a < 0.75) {
		asphalt(wpos.xz, road_uv, line, vec2(0.0), 1.0, 1.0, 0.0, a, r, n);
		Grain g = grain(wpos.xz, vec2(0.0), 1.0);
		float blot = texture(macro_tex, wpos.xz / 5.3).a * 0.62 + texture(macro_tex, wpos.xz / 1.1).a * 0.38;
		float rub = rubber(road_uv, line);
		float worn = extra.x + rub * 0.16;
		float cover = smoothstep(worn - 0.10, worn + 0.10, blot * 0.70 + 0.36 - (g.lum - 1.0) * 0.16);
		vec3 c = COLOR.rgb * (0.86 + 0.14 * blot);
		c = mix(c, vec3(0.03), rub * 0.62);
		a = mix(a, c, cover * 0.94);
		r = mix(r, 0.66, cover);
		n *= 1.0 - cover * 0.35;
	} else {
		vec4 t = texture(decal_tex, UV2);
		a = t.rgb;
		alpha = t.a * extra.x;
		n = (texture(decal_nrm, UV2).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.2;
		r = mix(0.74, 0.55, smoothstep(0.025, 0.05, t.r)); // (rubber and oil; iron)
		float dust = texture(macro_tex, wpos.xz / 2.3).a;
		a = mix(a, vec3(0.16, 0.15, 0.13), dust * 0.25 * smoothstep(0.025, 0.05, t.r)); // (oil and rubber stay black)
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt(up_w, n, 0.75 * near), 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.42;
	ALPHA = alpha;
}

// race_paint.gdshader (v8.3): what lies on a walled track's road: patches with their tar joints, paint, decals of tr_road_decals.
// One mesh, drawn in the order of its triangles, as Monaco's road_overlay.gdshader. UV and CUSTOM0 as in race_road.
//   COLOR.a < 0.25   a patch: UV2 = 0..1 across and along, CUSTOM1 = (m across, m along, shade, smoothness)
//   COLOR.a ~ 0.5    paint: COLOR.rgb, CUSTOM1 = (how worn: 0 fresh .. 1 gone; 0; 0; how much it shines back: glass beads)
//   COLOR.a > 0.75   a decal: UV2 in the atlas, CUSTOM1.x = how strong
shader_type spatial;
render_mode skip_vertex_transform, cull_back, depth_draw_never;

#include "race.gdshaderinc"

uniform sampler2D decal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D decal_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pull = 0.0008;
uniform vec4 tunnel = vec4(-1000.0);      // the tunnel's ends and the gallery's, m along the road

varying flat vec4 extra;
varying vec3 up_w;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
	extra = CUSTOM1;
	lay = vec4(0.0, step(tunnel.x, UV.y) * step(UV.y, tunnel.y), 0.0, 0.0);
	roofed = max(lay.y, step(tunnel.z, UV.y) * step(UV.y, tunnel.w));
	up_w = NORMAL;
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * (1.0 - pull);
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a;
	float r;
	vec2 n;
	float alpha = 1.0;
	float s = 0.42;
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	if (COLOR.a < 0.25) {
		asphalt(wpos.xz, road_uv, line, extra.xy * 7.13 + 3.0, 0.8, extra.z, extra.w, a, r, n);
		vec2 m = min(UV2, 1.0 - UV2) * extra.xy;
		float wob = texture(macro_tex, wpos.xz / 3.1).a * 0.05;
		float d = min(m.x, m.y);
		// the joint: 2 to 5 cm of tar, worn away in places; narrower than a pixel it only darkens (or it is a hair line far down the road)
		float px = max(length(vec2(dFdx(d), dFdy(d))), 0.004);
		float wide = 0.022 + wob * 0.7;
		float tar = clamp((wide - d) / px + 0.5, 0.0, 1.0) * min(1.0, wide / px);
		tar *= 0.25 + 0.75 * smoothstep(0.30, 0.62, texture(macro_tex, wpos.zx / 7.7).a);
		a = mix(a, vec3(0.022), tar * 0.7);
		r = mix(r, 0.78, tar);
		s = mix(s, 0.18, tar);
		n *= 1.0 - tar * 0.4;
		alpha = smoothstep(0.0, 0.012, d + wob * 0.15);
	} else if (COLOR.a < 0.75) {
		asphalt(wpos.xz, road_uv, line, vec2(0.0), 1.0, 1.0, 0.0, a, r, n);
		Grain g = grain(wpos.xz, vec2(0.0), 1.0);
		float blot = texture(macro_tex, wpos.xz / 5.3).a * 0.62 + texture(macro_tex, wpos.xz / 1.1).a * 0.38;
		float rub = rubber(road_uv, line);
		float worn = extra.x + rub * 0.16;
		float cover = smoothstep(worn - 0.10, worn + 0.10, blot * 0.70 + 0.36 - (g.lum - 1.0) * 0.16);
		vec3 c = COLOR.rgb * (0.86 + 0.14 * blot);
		c = mix(c, dust.rgb, dust.a * 0.5 * blot);
		c = mix(c, vec3(0.03), rub * 0.55);
		a = mix(a, c, cover * 0.94);
		r = mix(r, 0.66, cover);
		n *= 1.0 - cover * 0.35;
	} else {
		vec4 t = texture(decal_tex, UV2);
		a = t.rgb;
		alpha = t.a * extra.x;
		n = (texture(decal_nrm, UV2).rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 1.2;
		r = mix(0.74, 0.55, smoothstep(0.025, 0.05, t.r));
		float dirt = texture(macro_tex, wpos.xz / 2.3).a;
		a = mix(a, vec3(0.16, 0.15, 0.13), dirt * 0.25 * smoothstep(0.025, 0.05, t.r));
	}
	soak(wpos.xz, road_uv, a, r, n, s);
	vec3 w = tilt(up_w, n, 0.75 * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = s;
	ALPHA = alpha;
	EMISSION = lamplight(wpos, w, normalize(CAMERA_POSITION_WORLD - wpos), a, r);
}

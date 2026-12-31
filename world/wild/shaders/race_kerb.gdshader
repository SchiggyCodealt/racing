// race_kerb.gdshader (v8.3): the painted kerbs of the walled tracks, as Monaco's road_kerb.gdshader, in the place's two colours.
// UV and CUSTOM0 as in race_road; UV2 = (m across from the road's side, m along the kerb); COLOR.r = 0 at the tapered ends.
shader_type spatial;
render_mode cull_back;

#include "race.gdshaderinc"

uniform vec3 red : source_color = vec3(0.72, 0.075, 0.06);
uniform vec3 white : source_color = vec3(0.86, 0.85, 0.82);
uniform float stripe = 1.2;
uniform float beyond = 0.0;               // 1: it lies outside the white line (v8.4)

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
	lay = vec4(0.0);
	roofed = 0.0;
}

void fragment() {
	Grain g = grain(wpos.xz, vec2(5.0, 2.0), 0.7);
	float blot = texture(macro_tex, wpos.xz / 4.1).a * 0.6 + texture(macro_tex, wpos.xz / 0.9).a * 0.4;
	float along = UV2.y / stripe;
	float w = max(fwidth(along), 1e-4);
	float t = abs(fract(along * 0.5) - 0.5) * 2.0;
	float is_red = clamp((t - 0.5) / w + 0.5, 0.0, 1.0);
	vec3 paint = mix(white, red, is_red);
	vec3 bare = vec3(0.30, 0.29, 0.27) * (0.6 + 0.4 * g.lum) * (0.8 + 0.4 * blot);
	// ribs across it
	float rib = sin(UV2.y * 6.28318 / 0.30) * (1.0 - smoothstep(0.03, 0.12, fwidth(UV2.y))) * COLOR.r * smoothstep(0.12, 0.3, UV2.x);
	float worn = 0.24 + 0.30 * exp(-UV2.x * 7.0) + 0.10 * (1.0 - COLOR.r);
	float cover = smoothstep(worn - 0.09, worn + 0.09, blot * 0.70 + 0.34 - (g.lum - 1.0) * 0.12);
	vec3 a = mix(bare, paint * (0.80 + 0.20 * blot), cover) * (1.0 + 0.10 * rib);
	float r = mix(0.90, 0.60, cover);
	float rub = rubber(road_uv, line);
	float streak = texture(macro_tex, vec2(road_uv.x / 1.3, road_uv.y / 31.0)).g;
	rub = clamp(rub * 0.6 + exp(-UV2.x * 4.0) * smoothstep(0.45, 0.8, streak) * 0.6, 0.0, 0.8);
	a = mix(a, vec3(0.024), rub);
	r = mix(r, 0.6, rub);
	a = mix(a, dust.rgb, clamp(dust.a * 0.9 * blot, 0.0, 0.6));
	float edge = smoothstep(line.w - 0.35, line.w, abs(road_uv.x)) * (1.0 - beyond);
	a = mix(a, vec3(0.06, 0.052, 0.042), edge * 0.5);
	vec2 n = g.n;
	float s = 0.4;
	soak(wpos.xz, road_uv, a, r, n, s);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	vec3 nw = tilt(up, n, mix(0.6, 0.25, cover) * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = s;
	EMISSION = lamplight(wpos, nw, normalize(CAMERA_POSITION_WORLD - wpos), a, r);
}

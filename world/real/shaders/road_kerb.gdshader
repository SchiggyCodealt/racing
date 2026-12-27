// road_kerb.gdshader (v8.0): kerb stones painted red and white in turns, scuffed and black where the cars
// run over them. UV and CUSTOM0 as in road_asphalt; UV2 = (m across from the road's side, m along the kerb);
// COLOR.rg = where the stripes and the paint start and end (0 at the tapered ends: bare concrete).
shader_type spatial;
render_mode cull_back;

#include "road_common.gdshaderinc"

uniform vec3 red : source_color = vec3(0.72, 0.075, 0.06);
uniform vec3 white : source_color = vec3(0.86, 0.85, 0.82);
uniform float stripe = 1.2; // m

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
}

void fragment() {
	Grain g = grain(wpos.xz, vec2(5.0, 2.0), 0.7);
	float blot = texture(macro_tex, wpos.xz / 4.1).a * 0.6 + texture(macro_tex, wpos.xz / 0.9).a * 0.4;
	float along = UV2.y / stripe;
	float w = max(fwidth(along), 1e-4);
	float t = abs(fract(along * 0.5) - 0.5) * 2.0; // 0..1 triangle, 0.5 at the borders
	float is_red = clamp((t - 0.5) / w + 0.5, 0.0, 1.0);
	vec3 paint = mix(white, red, is_red);
	vec3 bare = vec3(0.30, 0.29, 0.27) * (0.6 + 0.4 * g.lum) * (0.8 + 0.4 * blot);
	// the joints between the stones
	float j = abs(fract(along) - 0.5) * 2.0;
	float gap = smoothstep(1.0 - 0.022 - w, 1.0 - 0.012, j) * (1.0 - smoothstep(0.2, 0.7, w));
	// the paint goes first at the edge the wheels meet
	float worn = 0.30 + 0.34 * exp(-UV2.x * 7.0) + 0.10 * (1.0 - COLOR.r);
	float cover = smoothstep(worn - 0.09, worn + 0.09, blot * 0.70 + 0.34 - (g.lum - 1.0) * 0.12);
	vec3 a = mix(bare, paint * (0.80 + 0.20 * blot), cover);
	float r = mix(0.90, 0.62, cover);
	float rub = rubber(road_uv, line);
	float streak = texture(macro_tex, vec2(road_uv.x / 1.3, road_uv.y / 31.0)).g;
	rub = clamp(rub * 0.75 + exp(-UV2.x * 5.0) * smoothstep(0.45, 0.8, streak) * 0.6, 0.0, 0.85);
	a = mix(a, vec3(0.024), rub);
	r = mix(r, 0.6, rub);
	a *= 1.0 - gap * 0.75;
	// dirt where it meets the wall
	float edge = smoothstep(line.w - 0.35, line.w, abs(road_uv.x));
	a = mix(a, vec3(0.06, 0.052, 0.042), edge * 0.6);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	NORMAL = normalize((VIEW_MATRIX * vec4(tilt(up, g.n, mix(0.6, 0.25, cover) * near), 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.4;
}

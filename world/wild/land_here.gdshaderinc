// land_here.gdshaderinc (v8.2): what the maps of the near grid know of a point: for the ground and the rock faces on it.
#include "res://world/wild/land.gdshaderinc"

uniform sampler2D heights : filter_nearest, repeat_disable; // m
uniform sampler2D dist : filter_linear, repeat_disable;     // m from the road's edge
uniform sampler2D beside : filter_linear, repeat_disable;   // R loose road, G cars run wide
uniform sampler2D shape : filter_linear, repeat_disable;    // R sky, G flow, B crest
uniform sampler2D line : filter_linear, repeat_disable;     // m: the snow line
uniform sampler2D cover : filter_linear, repeat_disable;    // R woods, G stones, B wet, A open
uniform sampler2D lots : filter_linear, repeat_disable;     // (v8.3) R m into a lot (128 + 8 a m), G paving
uniform float has_lots = 0.0;                               // (v8.4) 2: a real place's map (land_fields.bin): R as before, G kind (0 asphalt, 1 concrete, 2 bare earth, 8 + crop), B way of the rows, A tone
uniform vec4 grid = vec4(0.0, 0.0, 4.0, 0.0); // x0, z0, step
uniform vec2 grid_n = vec2(2.0);

float ground_y(vec2 p) { // as sim/land.gd: what the cars drive on
	vec2 t = clamp((p - grid.xy) / grid.z, vec2(0.0), grid_n - 1.001);
	ivec2 i = ivec2(t);
	vec2 f = t - vec2(i);
	return mix(mix(texelFetch(heights, i, 0).r, texelFetch(heights, i + ivec2(1, 0), 0).r, f.x),
		mix(texelFetch(heights, i + ivec2(0, 1), 0).r, texelFetch(heights, i + ivec2(1, 1), 0).r, f.x), f.y);
}

// the height smoothed over about one grid step (four soft fetches)
float soft_y(vec2 t) {
	vec2 i = floor(t);
	vec2 f = t - i;
	f = f * f * (3.0 - 2.0 * f);
	ivec2 a = ivec2(i);
	return mix(mix(texelFetch(heights, a, 0).r, texelFetch(heights, a + ivec2(1, 0), 0).r, f.x),
		mix(texelFetch(heights, a + ivec2(0, 1), 0).r, texelFetch(heights, a + ivec2(1, 1), 0).r, f.x), f.y);
}

// the slope from the grid itself, whatever the mesh is
vec3 even_slope(vec2 at) {
	vec2 t = clamp(at, vec2(1.3), grid_n - 2.4);
	float hx = soft_y(t - vec2(1.0, 0.0)) - soft_y(t + vec2(1.0, 0.0));
	float hz = soft_y(t - vec2(0.0, 1.0)) - soft_y(t + vec2(0.0, 1.0));
	return normalize(vec3(hx, 2.0 * grid.z, hz));
}

// all there is to know of a point of the ground with the slope n; d: m from the road's edge
Place here(vec3 wp, vec3 n, float d, float px) {
	vec2 p = wp.xz;
	vec2 at = (p - grid.xy) / grid.z;
	vec2 uv = (at + 0.5) / grid_n;
	Place q;
	q.p = wp;
	q.px = px;
	q.n = n;
	q.d = d;
	vec2 bs = texture(beside, uv).rg;
	q.loose = bs.r;
	q.wide = bs.g;
	vec3 sh = texture(shape, (at * 0.5 + 0.5) / vec2(textureSize(shape, 0))).rgb;
	q.sky = sh.r;
	q.flow = sh.g;
	q.crest = sh.b;
	q.line = snow.x < -1e4 ? snow.x : texture(line, (at / 8.0 + 0.5) / vec2(textureSize(line, 0))).r;
	q.cover = texture(cover, uv);
	q.lot = 0.0;
	q.pave = 0.0;
	q.field = 0.0;
	q.crop = 0;
	q.row = vec2(1.0, 0.0);
	q.tone = 0.5;
	if (has_lots > 1.5) {
		float soft = 0.12 + px * 0.6;
		float in_ = smoothstep(-soft, soft, (texture(lots, uv).r * 255.0 - 128.0) / 8.0 + (texture(noise_tex, p / 5.0).a - 0.5) * 0.35);
		vec4 l = texelFetch(lots, ivec2(clamp(at + 0.5, vec2(0.0), grid_n - 1.0)), 0);
		int kind = int(l.g * 255.0 + 0.5);
		if (kind < 8) {
			q.lot = in_;
			q.pave = float(kind == 1) + 0.5 * float(kind == 2);
		} else {
			q.field = in_;
			q.crop = kind - 8;
			float w = l.b * 3.1293; // (as fields.png)
			q.row = vec2(-sin(w), cos(w));
			q.tone = l.a;
		}
	} else if (has_lots > 0.0) {
		vec2 l = texture(lots, uv).rg;
		float soft = 0.12 + px * 0.6;
		q.lot = smoothstep(-soft, soft, (l.r * 255.0 - 128.0) / 8.0 + (texture(noise_tex, p / 5.0).a - 0.5) * 0.35);
		q.pave = l.g;
	}
	return q;
}

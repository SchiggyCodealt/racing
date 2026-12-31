shader_type spatial;
render_mode world_vertex_coords;
// land_far.gdshader (v8.2): the land beyond the grid to the horizon (land_far.gd), in the look of land.gdshaderinc.
// CUSTOM0: slope along x and z, sky, flow. CUSTOM1: crest, water.
#include "res://world/wild/land.gdshaderinc"
#include "res://world/wild/land_haze.gdshaderinc"

uniform sampler2D cover : filter_linear, repeat_disable;
uniform vec4 grid = vec4(0.0, 0.0, 4.0, 0.0); // x0, z0, step
uniform vec2 grid_n = vec2(2.0);
uniform float lights = 0.0; // (v8.3) a town's street lamps
uniform vec3 lake : source_color = vec3(0.05, 0.09, 0.10);

varying vec3 wp;
varying vec4 v0;
varying vec2 v1;

void vertex() {
	wp = VERTEX;
	v0 = CUSTOM0;
	v1 = CUSTOM1.xy;
	vec2 g = (CUSTOM0.xy - 0.5) * 4.0;
	NORMAL = normalize(vec3(-g.x, 1.0, -g.y));
	VERTEX = squeeze(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	vec2 pdx = dFdx(wp.xz);
	vec2 pdy = dFdy(wp.xz);
	float lx = length(pdx);
	float ly = length(pdy);
	Place q;
	q.p = wp;
	q.px = max(min(lx, ly), max(lx, ly) / 8.0);
	vec2 g = (v0.xy - 0.5) * 4.0;
	q.n = normalize(vec3(-g.x, 1.0, -g.y));
	q.sky = v0.z;
	q.flow = v0.w;
	q.crest = v1.x;
	q.d = 250.0;
	q.loose = 0.0;
	q.wide = 0.0;
	q.line = snow.x;
	q.lot = 0.0;
	q.pave = 0.0;
	q.field = 0.0;
	// the grid's own cover goes on beyond its edge as in a mirror, and turns into the rule for all the rest
	vec2 at = (wp.xz - grid.xy) / grid.z;
	vec2 mirror = grid_n - 1.0 - abs(grid_n - 1.0 - abs(at));
	vec2 off = max(max(-at, at - grid_n + 1.0), vec2(0.0)) * grid.z;
	float rim = smoothstep(60.0, 520.0, length(off) + (texture(noise_tex, wp.xz / 210.0).b - 0.5) * 160.0);
	q.cover = rim > 0.99 ? wild_cover(q) : mix(texture(cover, (clamp(mirror, vec2(0.0), grid_n - 1.0) + 0.5) / grid_n) * vec4(1.0, 1.0, 0.0, 1.0), wild_cover(q), rim);
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float far = length(to);
	to /= far;
	if (v1.y > 0.5) { // a lake: water, or ice with snow on it
		vec4 n = texture(noise_tex, wp.xz / 900.0);
		float white = smoothstep(0.35, 0.65, n.b * 0.6 + n.a * 0.4) * 0.75 * ice;
		ALBEDO = mix(mix(lake, vec3(0.16, 0.24, 0.28), ice), vec3(0.80, 0.84, 0.88), white);
		ROUGHNESS = mix(0.12, 0.6, white);
		SPECULAR = 0.5;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3((n.r - 0.5) * 0.05, 1.0, (n.g - 0.5) * 0.05)), 0.0)).xyz);
	} else {
		Look o = ground(q, pdx, pdy, CAMERA_POSITION_WORLD);
		ALBEDO = o.a;
		ROUGHNESS = o.rough;
		SPECULAR = o.spec * 0.6;
		if (lights > 0.5 && streets > 0.5) {
			int crop;
			float edge;
			vec2 row;
			float kind;
			field_at(wp.xz, crop, edge, row, kind);
			float near_ = smoothstep(16.0 + q.px, 2.0, edge) * step(0.5, kind) * (0.25 + 1.5 * smoothstep(0.5, 0.8, texture(noise_tex, wp.xz / 71.0).a));
			EMISSION = vec3(1.0, 0.58, 0.26) * near_ * lights * 0.16;
		}
		AO = o.ao;
		NORMAL = normalize((VIEW_MATRIX * vec4(o.n, 0.0)).xyz);
	}
	FOG = haze_at(to, far);
}

shader_type spatial;
render_mode world_vertex_coords, depth_draw_opaque;
// land_water.gdshader (v8.2): lakes, rivers and the oasis (land_water.gd): one sheet a little wider than the water, the ground
// itself cuts the shore line. It mirrors the sky (the engine's reflections) and the land round it: the mirrored ray walks
// over the height map, so dark woods and hills stand upside down in it. Frozen water takes the ground's look of ice.
// COLOR: R G direction it flows (0.5 = none), B how fast.
#include "res://world/wild/land_here.gdshaderinc"
#include "res://world/wild/land_lamps.gdshaderinc"

uniform vec3 water_deep : source_color = vec3(0.10, 0.16, 0.15);
uniform vec3 water_shallow : source_color = vec3(0.24, 0.27, 0.20);
uniform float water_clear = 1.2;     // m one sees down
uniform float milky = 0.0;           // (v8.3) 1: full of stone dust, a quarry's lake: its own colour before the mirror, and small waves
uniform float frozen = 0.0;
uniform float lights = 0.0;          // (v8.3) a town's lamps in it at night
uniform vec3 wood_look = vec3(0.02, 0.03, 0.012); // linear colours of what stands in the mirror
uniform vec3 land_look = vec3(0.12, 0.12, 0.06);
uniform vec3 rock_look = vec3(0.16, 0.15, 0.14);

varying vec3 wp;
varying vec3 run;

void vertex() {
	wp = VERTEX;
	run = vec3(COLOR.rg * 2.0 - 1.0, COLOR.b);
}

vec2 sheet(vec2 p, float tile, vec2 at) {
	vec2 n = texture(noise_tex, (p - at) / tile).rg * 2.0 - 1.0;
	return vec2(n.x, -n.y);
}

void fragment() {
	vec2 p = wp.xz;
	float deepness = wp.y - ground_y(p);
	vec2 pdx = dFdx(p);
	vec2 pdy = dFdy(p);
	float lx = length(pdx);
	float ly = length(pdy);
	float px = max(min(lx, ly), max(lx, ly) / 8.0);
	if (frozen > 0.5) {
		Place q = here(wp, vec3(0.0, 1.0, 0.0), texture(dist, ((p - grid.xy) / grid.z + 0.5) / grid_n).r, px);
		q.cover = vec4(0.0, 0.0, 1.0, 0.0);
		Look o = ground(q, pdx, pdy, CAMERA_POSITION_WORLD);
		ALBEDO = o.a;
		ROUGHNESS = o.rough;
		SPECULAR = o.spec;
		AO = o.ao;
		NORMAL = normalize((VIEW_MATRIX * vec4(o.n, 0.0)).xyz);
		ALPHA = smoothstep(-0.05, 0.05, deepness);
	} else {
		// waves: two sheets on still water with the wind; along the bed where it runs
		float t = real_wind.w;
		float speed = length(run.xy) * run.z * 3.0;
		vec2 wind = normalize(real_wind.xy + 1e-4) * real_wind.z;
		float gust = smoothstep(0.25, 0.8, texture(noise_tex, p / 330.0 - wind * t * 0.004).b);
		vec2 g = vec2(0.0);
		if (speed < 0.05) {
			g += sheet(p, 23.0, wind * t * 0.55) * 0.10 + sheet(p.yx, 7.0, wind.yx * t * 0.35) * 0.10;
			g *= (0.25 + 0.75 * gust) * (0.35 + real_wind.z);
			g *= 1.0 - 0.55 * milky;
		} else { // the pattern drifts along and is renewed in turns, so it never tears
			vec2 v = run.xy * run.z * 3.0;
			float a = fract(t * 0.25);
			float b = fract(t * 0.25 + 0.5);
			vec2 ga = sheet(p, 9.0, v * a * 4.0) + sheet(p, 2.7, v * a * 4.0) * 0.7;
			vec2 gb = sheet(p + 5.3, 9.0, v * b * 4.0) + sheet(p + 1.7, 2.7, v * b * 4.0) * 0.7;
			g = mix(ga, gb, abs(a * 2.0 - 1.0)) * (0.07 + 0.09 * min(speed, 1.5));
		}
		if (real_air.y > 0.0) { // rain on it
			g += (texture(noise_tex, p / 1.9 + fract(floor(t * 14.0) * vec2(0.37, 0.71))).rg * 2.0 - 1.0) * 0.12 * real_air.y * (1.0 - smoothstep(0.02, 0.2, px));
		}
		float lost = smoothstep(0.02, 1.5, px); // waves smaller than a pixel turn into roughness
		vec3 n = normalize(vec3(-g.x * (1.0 - 0.7 * lost), 1.0, -g.y * (1.0 - 0.7 * lost)));

		vec3 to = normalize(wp - CAMERA_POSITION_WORLD);
		float fres = 0.02 + 0.98 * pow(1.0 - clamp(-dot(to, n), 0.0, 1.0), 5.0);
		vec3 r = reflect(to, n);
		r.y = max(abs(r.y), 0.012);
		// the land in the mirror
		float hit = 0.0;
		vec3 what = land_look;
		float s = 5.0;
		int far = milky > 0.0 ? 22 : 12;   // (finer steps and softer edges: no blotches of rock and sky)
		for (int i = 0; i < far; i++) {
			vec3 q = wp + r * s;
			vec2 uv = ((q.xz - grid.xy) / grid.z + 0.5) / grid_n;
			if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
				break;
			}
			vec4 c = texture(cover, uv);
			float top = ground_y(q.xz) + c.r * 11.0 * (0.7 + 0.6 * texture(noise_tex, q.xz / 37.0).a);
			float h = clamp((top - q.y) / (1.0 + s * (0.03 + 0.09 * milky)) + 0.5, 0.0, 1.0);
			if (h > hit) {
				hit = h;
				what = mix(mix(land_look, rock_look, c.g), wood_look, smoothstep(0.2, 0.6, c.r));
			}
			if (hit >= 0.99) {
				break;
			}
			s *= milky > 0.0 ? 1.27 : 1.55;
		}
		hit *= 1.0 - 0.5 * lost;
		float into = 1.0 - exp(-max(deepness, 0.0) / water_clear);
		vec3 body = mix(water_shallow, water_deep, into);
		ALBEDO = mix(body, what, hit * fres * (0.9 - 0.45 * milky));
		SPECULAR = 0.5 * (1.0 - hit);
		ROUGHNESS = mix(0.04, 0.24, lost);
		ALPHA = clamp(smoothstep(0.0, 0.10, deepness) * max(into * 1.15, 0.35 + fres), 0.0, 1.0);
		if (lights > 0.0) {
			EMISSION = lamps_in_water(r, lost) * lights * fres * 0.9;
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	}
}

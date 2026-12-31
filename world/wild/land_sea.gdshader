shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
// land_sea.gdshader (v8.3): the open sea (land_sea.gd), one opaque sheet: where it is shallow it shows the sand itself, dimmed and tinted
// by the water, so it needs no sorting and the air's veil sees its depth.
//   waves     four sheets of one wave photo at 4 to 170 m (as Monaco's sea), a long swell; what the picture can no longer show of them
//             becomes roughness: the sun makes a glittering road and never one white blob
//   colour    by depth: sand through clear water, turquoise, then the deep; gusts and whitecaps outside
//   surf      on sand: lines of breakers that run in along the shore's own shape, foam left behind, the last thin wave's edge
//   rocks     white water that beats against steep shores and stacks
//   mirror    the sky (the engine's), dark land near the shore, a town's lamps at night
#include "res://world/wild/land_here.gdshaderinc"
#include "res://world/wild/land_haze.gdshaderinc"
#include "res://world/wild/land_lamps.gdshaderinc"

uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable; // R G normal, B height
uniform sampler2D shore : filter_linear, repeat_disable; // m from the shore, + in the sea
uniform sampler2D coast : filter_linear, repeat_disable; // R rock, G sqrt(depth / 40 m), B open to the waves
uniform vec4 shore_area = vec4(0.0, 0.0, 8.0, 0.0);      // x0, z0, cell, known
uniform vec2 shore_n = vec2(2.0);
uniform float level = 0.0;
uniform vec3 deep : source_color = vec3(0.04, 0.23, 0.37);
uniform vec3 shallow : source_color = vec3(0.18, 0.60, 0.63);
uniform vec3 bed = vec3(0.45, 0.38, 0.27);
uniform float clear = 5.0;
uniform float chop = 1.0;
uniform float surf = 1.0;
uniform float caps = 0.0;
uniform float lights = 0.0;
uniform vec3 wood_look = vec3(0.02, 0.03, 0.012);
uniform vec3 land_look = vec3(0.12, 0.12, 0.06);
uniform vec3 rock_look = vec3(0.16, 0.15, 0.14);

const float BEAT = 7.5; // s from one breaker to the next

varying vec3 wp;

void vertex() {
	vec2 p = CAMERA_POSITION_WORLD.xz + VERTEX.xz;
	float r = length(VERTEX.xz);
	float t = TIME;
	// the whole sheet breathes a hand high, so the edge of the water runs up the sand and back; outside a long swell
	float y = level + 0.09 * surf * sin(t * 6.2832 / BEAT);
	float swell = sin(dot(p, vec2(0.083, 0.052)) + t * 0.75) + 0.6 * sin(dot(p, vec2(-0.047, 0.095)) + t * 0.62);
	vec2 uv = ((p - shore_area.xy) / shore_area.z + 0.5) / shore_n;
	bool far = uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 || shore_area.w < 0.5;
	float into = far ? 500.0 : textureLod(shore, uv, 0.0).r;
	y += swell * 0.16 * chop * smoothstep(20.0, 160.0, into) * (1.0 - smoothstep(150.0, 330.0, r));
	wp = vec3(p.x, y, p.y);
	VERTEX = squeeze(wp, CAMERA_POSITION_WORLD);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

vec2 sheet(vec2 p, float tile, vec2 run, vec2 dx, vec2 dy) {
	vec2 n = textureGrad(waves, p / tile + run * TIME / tile, dx / tile, dy / tile).rg * 2.0 - 1.0;
	return vec2(n.x, -n.y);
}

float ridge(vec2 p) { // veins, as foam leaves them
	return 1.0 - abs(texture(noise_tex, p).a * 2.0 - 1.0);
}

void fragment() {
	vec2 p = wp.xz;
	vec2 pdx = dFdx(p);
	vec2 pdy = dFdy(p);
	float lx = length(pdx);
	float ly = length(pdy);
	float px = max(min(lx, ly), max(lx, ly) / 8.0);
	float px2 = max(lx, ly);
	vec3 to = wp - CAMERA_POSITION_WORLD;
	float far = length(to);
	to /= far;

	vec2 uv = ((p - shore_area.xy) / shore_area.z + 0.5) / shore_n;
	vec2 rim = min(uv, 1.0 - uv) * shore_n;
	float known = shore_area.w * smoothstep(0.0, 40.0, min(rim.x, rim.y));
	float into = 800.0;
	vec3 c3 = vec3(0.0, 1.0, 1.0);
	vec2 away = vec2(0.0); // out to sea
	if (known > 0.0) {
		into = mix(800.0, texture(shore, uv).r, known);
		c3 = mix(c3, texture(coast, uv).rgb, known);
		if (into < 90.0) {
			vec2 e = vec2(1.0) / shore_n;
			away = vec2(texture(shore, uv + vec2(e.x, 0.0)).r - texture(shore, uv - vec2(e.x, 0.0)).r, texture(shore, uv + vec2(0.0, e.y)).r - texture(shore, uv - vec2(0.0, e.y)).r);
			away /= max(length(away), 1.0);
		}
	}
	float rock = smoothstep(0.35, 0.65, c3.r);
	float open = c3.b;
	vec2 at = (p - grid.xy) / grid.z;
	bool here_ = at.x > 1.0 && at.y > 1.0 && at.x < grid_n.x - 2.0 && at.y < grid_n.y - 2.0;
	float depth = here_ ? wp.y - ground_y(p) : c3.g * c3.g * 40.0;
	if (here_ && depth < -0.02) {
		discard;
	}
	depth = max(depth, 0.0);

	// the waves
	vec2 r2 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float calm = smoothstep(0.05, 0.9, depth) * 0.75 + 0.25;
	vec2 g = sheet(p, 4.3, vec2(0.45, 0.30), pdx, pdy) * 0.10;
	g += sheet(r2, 13.0, vec2(-0.6, 0.8), rot * pdx, rot * pdy) * 0.11;
	g += sheet(p.yx, 41.0, vec2(1.3, 0.5), pdx.yx, pdy.yx) * mix(0.03, 0.13, open);
	g += sheet(r2.yx, 173.0, vec2(-1.8, 1.1), (rot * pdx).yx, (rot * pdy).yx) * mix(0.01, 0.10, open);
	g *= mix(0.40, 1.15, open) * chop * calm;
	float gust = texture(noise_tex, p / 760.0 + vec2(TIME * 0.0016, 0.0)).b * 0.65 + texture(noise_tex, p.yx / 2900.0).b * 0.35;
	g *= 0.45 + gust * 1.1;

	// breakers: they run in along the shore's own shape; the front is steep, foam stays behind it
	float white = 0.0;
	float t = TIME / BEAT;
	float soft = 1.0 - smoothstep(0.35, 2.2, px2 * 0.5);
	float l1 = ridge(p / 7.0 + vec2(TIME * 0.010, -TIME * 0.006));
	float l2 = ridge(p.yx / 2.3 + vec2(-TIME * 0.02, TIME * 0.013));
	float lace = mix(0.62, l1 * 0.6 + l2 * 0.4, soft);
	float beach = (1.0 - rock) * surf * open;
	if (into < 95.0 && beach > 0.02) {
		vec4 a = texture(noise_tex, p / 173.0);
		float u = (into + (a.b - 0.5) * 34.0 + (a.a - 0.5) * 9.0) / 21.0 + t;
		float f = fract(u);
		float id = floor(u);
		float set_ = texture(noise_tex, p / 260.0 + vec2(id * 0.37, id * 0.19)).b; // no line breaks all along the beach
		float zone = smoothstep(88.0, 46.0, into) * smoothstep(-3.0, 5.0, into);
		float much = smoothstep(0.30, 0.62, set_ + 0.16 * smoothstep(60.0, 12.0, into)) * zone;
		float foam = smoothstep(0.0, 0.035 + px2 * 0.02, f) * (exp(-f * 11.0) * 1.5 + exp(-f * 2.6) * 0.62);
		white = max(white, smoothstep(0.42, 0.78, foam * much * 1.15 + (lace - 0.62) * 0.9) * beach);
		// the wave's face, just before the foam, leans towards the shore
		float face = smoothstep(0.66, 0.97, f) * zone;
		g += away * face * 0.34 * beach * (0.4 + 0.6 * much);
	}
	// the last thin sheet of water and what it leaves
	float edge = 1.0 - smoothstep(0.02, 0.10 + 0.05 * lace, depth);
	white = max(white, edge * smoothstep(0.50, 0.72, lace + 0.22) * mix(0.35, 1.0, beach) * (1.0 - smoothstep(0.6, 3.0, px2) * 0.5));
	white = max(white, smoothstep(0.80, 0.95, lace + 0.24 * (1.0 - smoothstep(2.0, 22.0, into))) * beach * 0.7 * (1.0 - smoothstep(10.0, 30.0, into)));
	// rocks: it swells up, breaks and runs off
	if (into < 60.0 && rock * open > 0.02) {
		vec4 a = texture(noise_tex, p / 61.0);
		float beat = 0.5 + 0.5 * sin(TIME * 0.85 + a.b * 9.0);
		float reach_ = (2.5 + 7.0 * beat) * (0.5 + 0.6 * chop);
		float k = exp(-max(into, 0.0) / reach_) + 0.5 * exp(-max(into, 0.0) / 17.0) * smoothstep(0.35, 0.7, a.a);
		white = max(white, smoothstep(0.55, 0.95, k * 0.95 + (lace - 0.5) * 0.85) * rock * open * min(chop * 1.3, 1.0));
	}
	// white horses
	if (caps > 0.0) {
		vec2 w = vec2(dot(p, BLOW), dot(p, vec2(-BLOW.y, BLOW.x)));
		float v = texture(noise_tex, vec2(w.x / 37.0 - TIME * 0.05, w.y / 90.0)).a * 0.6 + texture(noise_tex, vec2(w.x / 11.0 - TIME * 0.07, w.y / 23.0)).a * 0.4;
		float h = smoothstep(0.735, 0.80, v + (gust - 0.5) * 0.20) * smoothstep(20.0, 90.0, into);
		white = max(white, mix(h * smoothstep(0.35, 0.65, lace + 0.1), 0.035, smoothstep(2.0, 12.0, px)) * caps * open);
	}

	// what the water shows: the sand under it, its own light, the deep
	vec3 k = vec3(2.4, 0.72, 0.62) / clear;
	vec3 through = exp(-depth * k);
	vec3 own = mix(shallow, deep, smoothstep(0.3 * clear, 3.4 * clear, depth + (1.0 - known) * 40.0));
	vec3 ground_ = bed;
	if (depth < clear * 1.5 && px < 0.6) {
		vec2 q = p + g * depth * 1.5;
		float cau = ridge(q / 3.7 + vec2(TIME * 0.021, TIME * 0.015)) * ridge(q.yx / 2.9 - vec2(TIME * 0.017, -TIME * 0.02));
		ground_ *= 0.80 + 0.35 * texture(noise_tex, p / 19.0).b + (smoothstep(0.55, 0.95, cau) * 0.45 - 0.08) * smoothstep(0.15, 0.8, depth) * (1.0 - smoothstep(0.15, 0.6, px));
	}
	ground_ = mix(ground_, rock_look * 0.7, rock);
	vec3 body = ground_ * through * mix(0.62, 1.0, smoothstep(0.25, 0.0, depth)) + own * (1.0 - through.g);
	body *= 0.84 + 0.32 * gust;

	float lost = clamp(px * 0.5, 0.0, 1.0); // waves smaller than a pixel
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));
	vec3 r = reflect(to, n);
	r.y = max(abs(r.y), 0.012);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(-dot(to, n), 0.0, 1.0), 5.0);
	// the land in the mirror
	float hit = 0.0;
	vec3 what = land_look;
	if (here_ && into < 500.0) {
		float s = 5.0;
		for (int i = 0; i < 9; i++) {
			vec3 q = wp + r * s;
			vec2 v = ((q.xz - grid.xy) / grid.z + 0.5) / grid_n;
			if (v.x < 0.0 || v.y < 0.0 || v.x > 1.0 || v.y > 1.0) {
				break;
			}
			vec4 c = texture(cover, v);
			float h = clamp((ground_y(q.xz) + c.r * 8.0 - q.y) / (1.0 + s * 0.05) + 0.5, 0.0, 1.0);
			if (h > hit) {
				hit = h;
				what = mix(mix(land_look, rock_look, c.g), wood_look, smoothstep(0.2, 0.6, c.r));
			}
			if (hit >= 0.99) {
				break;
			}
			s *= 1.7;
		}
		hit *= 0.85 - 0.5 * lost;
	}
	white = clamp(white, 0.0, 1.0);
	vec3 a = mix(body, what, hit * fres * 0.8);
	ALBEDO = mix(a, vec3(0.84, 0.88, 0.89), white * 0.92);
	ROUGHNESS = mix(mix(0.08, 0.36, sqrt(lost)), 0.85, white);
	SPECULAR = 0.28 * (1.0 - hit) * (1.0 - white * 0.7);
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(n, vec3(0.0, 1.0, 0.0), white * 0.4)), 0.0)).xyz);
	if (lights > 0.0) {
		EMISSION = lamps_in_water(r, lost) * lights * fres * (1.0 - hit) * 0.5 * (1.0 - smoothstep(250.0, 1400.0, into));
	}
	FOG = haze_at(to, far);
}

void light() {
	// a normal diffuse part and a sun that never burns out (as Monaco's sea)
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, hv), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float dd = nh * nh * (a * a - 1.0) + 1.0;
	float D = a * a / (PI * dd * dd);
	float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(VIEW, hv), 0.0, 1.0), 5.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
	SPECULAR_LIGHT += min(D * f * nl / (4.0 * mix(nl, 1.0, a) * nv + 0.05), 6.0) * ATTENUATION * LIGHT_COLOR / PI;
}

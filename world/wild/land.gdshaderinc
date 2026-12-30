// land.gdshaderinc (v8.2): the ground of invented land, for all its meshes: the near ground (land.gdshader), rock faces
// (land_rocks.gdshader) and the land to the horizon (land_far.gdshader), so that they meet without a seam.
//
// A biome (land_biomes.gd) is a list of roles: open ground, patches, floor of the woods, stones, cliff, verge, wet ground,
// cap (snow), canopy. ground() decides how much of each lies at a point (cover map, slope, height, noise, distance to the
// road), takes the three that count most and lets their photos grow through each other by height.
//   - the photo gives only the pattern (it is divided by its mean), the biome the colour, between a lush and a dry one
//   - no tiling: patches of a few metres take the photo from another place; further away a photo from the air takes over (or a
//     turned copy eight times the size), then the big noises
//   - what grows or lies on the ground stands up: for the middle distance the line of sight is followed down through lumps
//     of `tufts` m, so a field seen from a car has fronts and gaps, not a painted sheet

global uniform float real_wet;
global uniform vec4 real_wind;
global uniform vec4 real_air;

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_d : filter_linear_mipmap_anisotropic, repeat_enable; // R roughness, G A normal, B height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; // R G slope of lumps, B big clouds, A finer ones

uniform vec4 role_a[9]; // colour / mean of the photo, lush; w: tile m
uniform vec4 role_b[9]; // the same, dry; w: layer
uniform vec4 role_c[9]; // relief, roughness, from the air: tile m, layer
uniform vec4 role_m[9]; // mean of the photo / mean of the one from the air
uniform vec4 snow = vec4(-1e5, 1.0, 1.0, 0.0); // line m, band m, slope it slides off, amount
uniform float drift = 0.0;
uniform float ripples = 0.0;
uniform float ice = 0.0;
uniform float puddles = 0.0;
uniform float moor = 0.0;
uniform float patchy = 0.4;
uniform float tufts = 0.2;  // m
uniform float fine = 1.0;   // 0: without the costly parts (low quality)
uniform vec2 strata = vec2(4.0, 0.0);
uniform vec2 steep = vec2(0.65, 1.0);

uniform vec4 growth = vec4(0.4, 1e5, 60.0, 0.3); // where there is no cover map: share of woods, tree line m, its band m, rock

const int OPEN = 0;
const int PATCH = 1;
const int WOODS = 2;
const int STONES = 3;
const int CLIFF = 4;
const int VERGE = 5;
const int WET = 6;
const int CAP = 7;
const int CANOPY = 8;
const float MOOR = 13.0;
const vec3 MOOR_MEAN = vec3(0.1152, 0.0959, 0.0634);
const vec2 BLOW = vec2(0.825, 0.565); // where the wind of all these years blew to (terrain.py: WIND)

// what is known of a point
struct Place {
	vec3 p;     // where (world, m)
	vec3 n;     // the even slope of the land
	vec4 cover; // woods, stones, wet, open
	float d;    // m from the road's edge
	float loose;
	float wide;
	float sky;
	float flow;
	float crest;
	float px;   // m one pixel covers (sharp side)
	float line; // m: the snow line here
};

struct Look {
	vec3 a;
	vec3 n;
	float rough;
	float spec;
	float ao;
};

// what lies where no map says so (land_far.gdshader; far.py plants its woods by the same sums): woods in hollows up to the tree line
vec4 wild_cover(Place q) {
	vec4 a = texture(noise_tex, q.p.xz / 2600.0);
	vec4 b = texture(noise_tex, q.p.zx / 540.0);
	float slope = length(q.n.xz) / max(q.n.y, 0.04);
	float ragged = (a.b - 0.5) * 0.9 + (b.a - 0.5) * 0.7;
	float woods = smoothstep(-0.10, 0.14, ragged + growth.x - 0.5 + q.flow * 0.25 - 0.05);
	woods *= 1.0 - smoothstep(-0.8, 0.8, (q.p.y - growth.y) / growth.z + ragged * 1.6 + (0.4 - q.flow) * 0.8);
	woods *= 1.0 - smoothstep(0.85, 1.25, slope + (b.a - 0.5) * 0.4);
	float rock = smoothstep(0.35, 0.65, growth.w - 0.3 + (b.b - 0.5) * 0.8 + (q.crest - 0.5) * 0.9 + slope * 0.35);
	return vec4(woods, rock * (1.0 - woods), 0.0, (1.0 - woods) * (1.0 - rock));
}

float hash1(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// a photo without repeats: `pick` (a slow noise) chooses where it is taken from, borders between two places are blended
void photo(float layer, vec2 uv, vec2 dx, vec2 dy, float pick, out vec3 a, out vec4 d) {
	float k = pick * 9.0;
	float i = floor(k);
	float f = smoothstep(0.36, 0.64, k - i);
	a = vec3(0.0);
	d = vec4(0.0);
	if (f < 0.98) {
		vec3 u = vec3(uv + hash2(vec2(i, 3.0)), layer);
		a = textureGrad(tex_a, u, dx, dy).rgb;
		d = textureGrad(tex_d, u, dx, dy);
	}
	if (f > 0.02) {
		vec3 u = vec3(uv + hash2(vec2(i + 1.0, 3.0)), layer);
		a = mix(a, textureGrad(tex_a, u, dx, dy).rgb, f);
		d = mix(d, textureGrad(tex_d, u, dx, dy), f);
	}
}

void wide(float layer, vec2 q, vec2 dx, vec2 dy, float tile, out vec3 a, out vec4 d) {
	const mat2 TURN = mat2(vec2(0.848, 0.530), vec2(-0.530, 0.848));
	vec3 u = vec3(TURN * q / tile + 0.37, layer);
	a = textureGrad(tex_a, u, TURN * dx / tile, TURN * dy / tile).rgb;
	d = textureGrad(tex_d, u, TURN * dx / tile, TURN * dy / tile);
}

// one role seen on a plane: its colour, and roughness, height and slope (d.xy = slope along uv x and against uv y)
void lay(int r, vec2 q, vec2 dx, vec2 dy, float px, float pick, out vec3 a, out vec4 d) {
	float tile = role_a[r].w;
	float layer = role_b[r].w;
	if (ripples > 0.0 && r != WET) { // sand is smooth from further off
		float blur = 1.0 + ripples * (2.0 + 14.0 * smoothstep(0.006, 0.05, px));
		dx *= blur;
		dy *= blur;
	}
	// the photo itself, then the one from the air, then that at eight times its size, as the grain gets too fine to see
	float lv = clamp(log2(max(px, 1e-4) / (tile * 0.009)) / 3.0, 0.0, 1.999);
	float k = floor(lv);
	float f = smoothstep(0.25, 0.80, lv - k);
	a = vec3(0.0);
	d = vec4(0.0);
	if (k < 0.5 && f < 0.99) {
		photo(layer, q / tile, dx / tile, dy / tile, pick, a, d);
	} else if (f < 0.99) {
		wide(role_c[r].w, q, dx, dy, role_c[r].z, a, d);
		a *= role_m[r].rgb;
	}
	if (f > 0.01) {
		vec3 a2;
		vec4 d2;
		wide(role_c[r].w, q, dx, dy, role_c[r].z * (k < 0.5 ? 1.0 : 7.0), a2, d2);
		a = mix(a, a2 * role_m[r].rgb, f);
		d = mix(d, d2, f);
	}
	d = vec4(d.r, d.b, d.ag * 2.0 - 1.0);
}

float lump(vec2 p, float lod) {
	return textureLod(noise_tex, p / 11.0, lod).a;
}

// Clear ice: black water below, white cracks at two depths, clouds of bubbles; snow blown over it is the cap's.
vec3 clear_ice(vec2 p, vec2 dx, vec2 dy, vec3 to, float px, vec4 n1, vec4 n2, out vec4 d) {
	vec2 down = to.xz / max(-to.y, 0.12);
	const mat2 TURN = mat2(vec2(0.45, 0.893), vec2(-0.893, 0.45));
	vec3 u = vec3(p / 9.0, 12.0);
	float top = textureGrad(tex_a, u, dx / 9.0, dy / 9.0).r;
	d = textureGrad(tex_d, u, dx / 9.0, dy / 9.0);
	d = vec4(d.r, d.b, d.ag * 2.0 - 1.0);
	float low = textureGrad(tex_a, vec3(TURN * (p + down * 0.45) / 15.0 + 0.4, 12.0), dx / 15.0, dy / 15.0).r;
	float far = textureGrad(tex_a, vec3(TURN * p / 74.0 + 0.1, 12.0), dx / 74.0, dy / 74.0).r;
	top = smoothstep(0.03, 0.42, top) * (1.0 - smoothstep(0.03, 0.2, px) * 0.6);
	low = smoothstep(0.03, 0.55, low);
	far = smoothstep(0.03, 0.42, far) * smoothstep(0.02, 0.10, px);
	vec3 a = mix(vec3(0.006, 0.022, 0.032), vec3(0.020, 0.070, 0.085), clamp(n2.b * 0.9 + (n1.b - 0.5) * 0.7, 0.0, 1.0));
	a = mix(a, vec3(0.16, 0.27, 0.31), low * 0.45 + smoothstep(0.62, 0.95, n1.a) * 0.16);
	a = mix(a, vec3(0.50, 0.60, 0.64), max(top, far * 0.8) * 0.8);
	d.x = 0.05 + 0.10 * smoothstep(0.35, 0.8, n1.a) + 0.35 * top;
	d.zw *= 0.6;
	return a;
}

// bands of colour round the rock, level but for a slow swing
float bands(vec3 p, float n) {
	float b = (p.y + n * strata.x * 1.3) / strata.x;
	float i = floor(b);
	float f = smoothstep(0.80, 1.0, b - i);
	return mix(hash1(i), hash1(i + 1.0), f);
}

// one wind ripple (x: 0 .. 1): its slope, gentle up, steep down
float ripple(float x) {
	x = fract(x);
	return x < 0.62 ? mix(-0.03, -0.13, x / 0.62) : mix(-0.13, 0.20, smoothstep(0.62, 0.74, x)) * smoothstep(1.04, 0.86, x);
}

Look ground(Place q, vec2 pdx, vec2 pdy, vec3 cam) {
	vec2 p = q.p.xz;
	vec3 to = q.p - cam;
	float slope = length(q.n.xz) / max(q.n.y, 0.04);
	float near = 1.0 - smoothstep(0.03, 0.25, q.px);

	// down through what stands on the ground
	float high = 0.5;
	vec2 lean = vec2(0.0);
	float stand = tufts * clamp(q.d * 0.25 + 0.15, 0.0, 1.0) * (1.0 - smoothstep(0.3, 0.6, q.cover.b)) * (1.0 - smoothstep(0.5, 0.9, slope))
			* smoothstep(0.004, 0.012, q.px) * (1.0 - smoothstep(0.18, 0.55, q.px)) * fine;
	if (stand > 0.004) {
		float lod = max(log2(q.px * 46.0), 0.0);
		vec2 run = to.xz / max(-dot(to, q.n), 0.02); // m along for every m down
		stand *= min(1.0, 3.4 / (length(run) * stand + 1e-3));
		vec2 move = run * stand / 6.0;
		vec2 a = p - run * stand;
		float y = 1.0;
		float was = 1.0;
		for (int i = 0; i < 6; i++) {
			high = lump(a, lod);
			if (high >= y) {
				break;
			}
			was = y - high;
			a += move;
			y -= 1.0 / 6.0;
		}
		float over = high - y;
		p = a - move * clamp(over / max(over + was, 1e-3), 0.0, 1.0);
		high = lump(p, lod);
		float e = max(q.px * 1.5, 0.05);
		lean = vec2(lump(p + vec2(e, 0.0), lod), lump(p + vec2(0.0, e), lod)) - high;
		lean *= clamp(tufts * 1.6 / e, 0.0, 6.0) * smoothstep(0.004, 0.012, q.px) * (1.0 - smoothstep(0.18, 0.55, q.px));
		q.p.xz = p;
	}

	vec4 n1 = texture(noise_tex, p / 97.0);
	vec4 n2 = texture(noise_tex, p.yx / 611.0 + 0.3);
	vec4 n3 = texture(noise_tex, p / 17.0 + 0.7);
	float close = 1.0 - smoothstep(0.006, 0.04, q.px);
	float tuft = close > 0.0 ? (texture(noise_tex, p / 3.1).a - 0.5) * close : 0.0;
	float rag = (n1.a - 0.5) * 1.0 + (n3.a - 0.5) * 0.9 * near + tuft * 0.7 + (high - 0.5) * 0.3;
	float dry = clamp(0.5 + (n2.b - 0.5) * 1.2 + (n1.b - 0.5) * 0.8 + (q.crest - 0.5) * 0.9 - (q.flow - 0.2) * 0.9, 0.0, 1.0);

	// how much of what: every line lies over the ones before
	float w[9];
	for (int i = 0; i < 9; i++) {
		w[i] = 0.0;
	}
	w[OPEN] = 1.0;
	float t = smoothstep(0.24, 0.76, n1.b * 0.5 + n2.a * 0.5 + (patchy - 0.5) * 0.7 + rag * 0.55);
	w[PATCH] = t;
	w[OPEN] = 1.0 - t;
	float wood = smoothstep(0.25, 0.70, q.cover.r + rag * 0.5);
	w[WOODS] = wood;
	w[OPEN] *= 1.0 - wood;
	w[PATCH] *= 1.0 - wood;
	float rocky = smoothstep(steep.x * 0.55, steep.x, slope + rag * 0.3) * 0.6;
	t = smoothstep(0.30, 0.95, max(q.cover.g + rag * 0.9, rocky + rag * 0.5));
	w[STONES] = t;
	for (int i = 0; i < STONES; i++) {
		w[i] *= 1.0 - t;
	}
	float wet = smoothstep(0.35, 0.60, q.cover.b + rag * 0.25);
	float worn = 0.5 + 1.3 * q.loose + 3.4 * q.wide;
	float verge = 1.0 - smoothstep(worn * 0.5, worn * 1.5 + 0.7, q.d + rag * (1.0 + worn * 0.9));
	t = verge;
	w[VERGE] = t;
	for (int i = 0; i < VERGE; i++) {
		w[i] *= 1.0 - t;
	}
	w[WET] = wet;
	for (int i = 0; i < WET; i++) {
		w[i] *= 1.0 - wet;
	}
	float broken = (n1.a - 0.5) * 0.35 + (n2.a - 0.5) * 0.45; // no wall is one piece
	float wall = smoothstep(steep.x, steep.y, slope + rag * 0.35 + broken);
	t = wall;
	w[CLIFF] = w[CLIFF] * (1.0 - t) + t;
	for (int i = 0; i < 7; i++) {
		w[i] *= i == CLIFF ? 1.0 : 1.0 - t;
	}
	float white = 0.0; // snow
	if (snow.w > 0.0) { // from its line up, first in hollows and on the shady side, off the steep rock and where the wind blows
		float up = (q.p.y - q.line) / snow.y + rag * 1.3 + (0.5 - q.crest) * 1.6 + q.flow * 0.7 - q.n.z * 1.4;
		t = smoothstep(-0.9, 0.9, up) * snow.w;
		float gully = smoothstep(0.3, 2.0, q.px) * ((n2.a - 0.5) * 1.1 + (n2.r - 0.5) * 0.9);
		t *= 1.0 - smoothstep(snow.z * 0.7, snow.z * 1.25, slope + rag * 0.35 - gully - q.flow * 0.4);
		t *= 1.0 - drift * smoothstep(0.52, 0.72, n1.b * 0.5 + (q.crest - 0.5) * 1.2 + n3.b * 0.25 + (high - 0.5) * 0.35 + 0.12 * wet);
		if (ice > 0.0 && wet > 0.0) { // blown into long low drifts, most of it near the shore
			vec2 b = vec2(dot(p, BLOW), dot(p, vec2(-BLOW.y, BLOW.x)));
			float v = texture(noise_tex, b / vec2(210.0, 74.0)).b * 0.62 + texture(noise_tex, b / vec2(46.0, 15.0)).a * 0.38;
			t = mix(t, smoothstep(0.52, 0.60, v + (n3.a - 0.5) * 0.10 * near + (1.0 - smoothstep(0.7, 0.98, q.cover.b)) * 0.5), wet);
		} else {
			t *= 1.0 - max(wet, verge * (snow.x < -1e4 ? 0.0 : 0.6));
		}
		for (int i = 0; i < 8; i++) {
			w[i] *= 1.0 - t;
		}
		w[CAP] = t;
	}
	t = wood * (1.0 - wall) * (1.0 - wet) * smoothstep(0.35, 0.80, q.px); // far away one sees the crowns
	for (int i = 0; i < 8; i++) {
		w[i] *= 1.0 - t;
	}
	w[CANOPY] = t;

	// wind ripples, a hand from one to the next, near the camera; further apart long low ones; none where the sand slides
	vec3 wave = vec3(0.0, 0.0, 1.0);
	if (ripples > 0.0 && q.px < 0.12) {
		// (sums of sines: a noise texture's 8 bits would show as steps)
		vec2 b = vec2(dot(p, BLOW), dot(p, vec2(-BLOW.y, BLOW.x)));
		float along = b.x + 1.5 * sin(b.y * 0.21 + 1.7 * sin(b.x * 0.09)) + 0.42 * sin(b.y * 0.83 + b.x * 0.37 + 2.0 * sin(b.y * 0.17))
				+ 0.075 * sin(b.y * 2.7 + 1.6 * sin(b.x * 1.3)) + 0.03 * sin(b.y * 6.1 + b.x * 3.1);
		float firm = (1.0 - smoothstep(0.36, 0.50, slope)) * ripples * (1.0 - w[STONES]) * (1.0 - w[WET]) * (1.0 - w[CLIFF]);
		float small = (1.0 - smoothstep(0.008, 0.035, q.px)) * firm * (0.25 + 1.0 * smoothstep(0.25, 0.7, n1.b * 0.6 + n3.b * 0.4));
		// two sets a little turned against each other: where one goes over into the other, ripples fork and end
		float x = mix(ripple(along / 0.15), ripple((along + b.y * 0.07 + b.x * 0.05) / 0.16), smoothstep(0.42, 0.58, texture(noise_tex, p.yx / 3.7).a * 0.6 + n3.a * 0.4));
		x *= 0.55 + 0.9 * texture(noise_tex, p / 5.3 + 0.2).b;
		float y = fract(along / 2.9 + n3.a * 0.8);
		y = (y < 0.70 ? -0.09 : 0.24 * smoothstep(0.70, 0.78, y) * smoothstep(1.0, 0.86, y)) * (1.0 - smoothstep(0.03, 0.12, q.px)) * firm * smoothstep(0.45, 0.75, n1.b * 0.6 + n3.b * 0.4);
		wave = vec3(BLOW * (x * small + y * 0.5), 1.0 - 0.32 * x * small - 0.10 * y);
	}

	// the three that count
	int id[3];
	float wt[3];
	for (int k = 0; k < 3; k++) {
		int best = 0;
		float m = -1.0;
		for (int i = 0; i < 9; i++) {
			if (w[i] > m) {
				m = w[i];
				best = i;
			}
		}
		id[k] = best;
		wt[k] = m;
		w[best] = -2.0;
	}

	vec3 col[3];
	vec4 det[3];
	float top = 0.0;
	float s[3];
	float warm = n2.r - 0.5;
	for (int k = 0; k < 3; k++) {
		s[k] = 0.0;
		if (wt[k] < 0.02 && k > 0) {
			continue;
		}
		int r = id[k];
		vec3 a;
		vec4 d;
		float m = dry;
		if (r == CLIFF) {
			// seen from the side: two planes, the photo hangs upright
			vec2 side = pow(abs(q.n.xz) + 1e-3, vec2(5.0));
			side /= side.x + side.y;
			vec3 ax;
			vec4 dx4;
			float pick = n1.a * 0.7 + 0.3 * n2.a;
			a = vec3(0.0);
			d = vec4(0.0);
			if (side.x > 0.04) {
				lay(r, vec2(q.p.z, -q.p.y), vec2(pdx.y, 0.0) + vec2(0.0, -dFdx(q.p.y)), vec2(pdy.y, 0.0) + vec2(0.0, -dFdy(q.p.y)), q.px, pick, ax, dx4);
				a += ax * side.x;
				d += dx4 * side.x;
			}
			if (side.y > 0.04) {
				lay(r, vec2(q.p.x, -q.p.y), vec2(pdx.x, -dFdx(q.p.y)), vec2(pdy.x, -dFdy(q.p.y)), q.px, pick, ax, dx4);
				a += ax * side.y;
				d += dx4 * side.y;
			}
			if (strata.y > 0.0) {
				m = mix(dry, bands(q.p, n1.b + n2.b - 1.0), min(strata.y * 1.5, 1.0));
				a *= mix(1.0, 0.62 + 0.76 * bands(q.p * 3.1 + 40.0, n1.b + n2.b - 1.0), strata.y);
			}
		} else {
			if (r == WET && ice > 0.0) {
				col[k] = clear_ice(p, pdx, pdy, normalize(to), q.px, n1, n2, d);
				det[k] = vec4(d.x, d.y, d.zw * role_c[r].x);
				s[k] = wt[k];
				top = max(top, s[k]);
				continue;
			}
			lay(r, p, pdx, pdy, q.px, n1.a, a, d);
			if (r == CANOPY) {
				m = clamp(0.5 + (n1.a - 0.5) * 1.6 + (n3.a - 0.5) * 1.6 + (n2.b - 0.5) * 0.8, 0.0, 1.0);
			}
		}
		a *= mix(role_a[r].rgb, role_b[r].rgb, m);
		if (r == CANOPY && snow.x > -1e4) { // snow on the crowns
			a = mix(a, vec3(0.62, 0.66, 0.72), smoothstep(-0.2, 1.6, (q.p.y - q.line) / snow.y) * (0.10 + 0.42 * smoothstep(0.45, 0.95, d.y)));
		}
		float rel = role_c[r].x;
		if (r <= PATCH || r == CAP || r == VERGE) {
			a *= wave.z;
		}
		col[k] = a;
		det[k] = vec4(d.x * role_c[r].y, d.y, d.zw * rel);
		s[k] = wt[k] + (d.y - 0.5) * 2.2 * wt[k] * (1.0 - wt[k]) * mix(0.4, 1.0, near);
		top = max(top, s[k]);
	}
	float sum = 0.0;
	Look o;
	o.a = vec3(0.0);
	vec4 dd = vec4(0.0);
	float glass = 0.0; // ice
	float side = 0.0;
	float shine = 0.0; // leaves and grass have none: seen flat they would turn as pale as the sky
	for (int k = 0; k < 3; k++) {
		float b = max(s[k] - top + mix(0.75, 0.24, near), 0.0);
		b = wt[k] < 0.02 && k > 0 ? 0.0 : b;
		sum += b;
		o.a += col[k] * b;
		dd += det[k] * b;
		bool sn = role_b[id[k]].w == 11.0;
		white += sn ? b : 0.0;
		glass += id[k] == WET ? b * ice : 0.0;
		side += id[k] == CLIFF ? b : 0.0;
		float ly = role_b[id[k]].w;
		shine += b * (ly < 3.5 || (ly > 12.5 && ly < 16.5) ? 0.06 : ly > 4.5 && ly < 5.5 || ly > 8.5 && ly < 10.5 ? 0.18 : 0.35);
	}
	o.a /= sum;
	dd /= sum;
	white /= sum;
	glass /= sum;
	side /= sum;
	shine /= sum;
	float bare = 1.0 - max(white, glass);

	// further off: patches a photo of two metres can't show
	float mid = smoothstep(0.02, 0.10, q.px);
	if (moor > 0.0 && mid * bare > 0.02) {
		vec3 m = textureGrad(tex_a, vec3(p / 61.0, MOOR), pdx / 61.0, pdy / 61.0).rgb / MOOR_MEAN;
		o.a *= mix(vec3(1.0), clamp(m, 0.3, 2.2), moor * mid * bare * (1.0 - side));
	}
	o.a *= 1.0 + ((n1.b - 0.5) * 0.34 + (n3.b - 0.5) * 0.36 * near + (n2.a - 0.5) * 0.25) * bare * mix(1.0, 0.45, ripples);
	o.a *= mix(vec3(1.0), vec3(1.10, 0.99, 0.86), warm * bare * 0.8);

	// grass and heath from further off: blades shade each other, the light gets lost between them
	o.a *= mix(vec3(1.0), vec3(0.74, 0.77, 0.68), smoothstep(0.03, 0.22, q.px) * (1.0 - smoothstep(0.07, 0.26, shine)) * bare);

	// tyres: two lines beside the road where cars run wide, wandering
	if (q.d < 7.0) {
		float along = texture(noise_tex, p / 43.0).b - 0.5;
		float off = q.d - 0.9 - along * 5.0;
		float tr = exp(-pow(off / 0.16, 2.0)) + exp(-pow((off - 1.55) / 0.16, 2.0));
		tr *= smoothstep(0.05, 0.5, q.wide + q.loose * 0.15) * (1.0 - smoothstep(0.05, 0.2, q.px)) * smoothstep(0.1, 0.5, n3.b);
		o.a *= 1.0 - tr * mix(0.34, 0.16, max(white, ripples)) * (1.0 - glass);
		dd.x = mix(dd.x, 0.8, tr * 0.5);
	}

	// the shape: lumps of a few metres, then the photo's own
	float soft = 1.0 - smoothstep(0.4, 3.0, q.px);
	vec2 b = ((n1.rg * 2.0 - 1.0) * 0.42 * soft + (n3.rg * 2.0 - 1.0) * 0.36 * near) * (1.0 - glass) * mix(1.0, 0.16, ripples);
	b += (n2.rg * 2.0 - 1.0) * smoothstep(0.3, 2.0, q.px) * min(slope + 0.1, 1.0) * 1.1 * (1.0 - ripples); // far slopes: gullies and ribs
	b += dd.zw * (1.0 - smoothstep(0.1, 0.8, q.px)) * 0.85 * (1.0 - 0.7 * ripples * (1.0 - wet));
	vec3 up = vec3(b.x + wave.x, 0.0, -b.y + wave.y) - vec3(lean.x, 0.0, lean.y) * (1.0 - glass) * mix(1.0, 0.5, white);
	if (side > 0.01) { // on a rock face the slopes are along it
		vec3 along = normalize(vec3(-q.n.z, 0.0, q.n.x) + 1e-4);
		float turn = abs(q.n.x) > abs(q.n.z) ? sign(along.z) : sign(along.x);
		up = mix(up, along * b.x * turn + vec3(0.0, b.y, 0.0), side);
	}
	o.n = normalize(q.n + up);
	o.rough = clamp(dd.x, 0.05, 1.0);
	o.spec = shine;
	o.ao = q.sky * mix(1.0, 0.75 + 0.5 * dd.y, near);
	o.a *= mix(1.0, 0.62 + 0.76 * high, bare * smoothstep(0.0, 0.05, tufts));
	o.a *= mix(vec3(1.0), 0.90 + 0.14 * vec3(high, high, 0.6 + 0.4 * high), white);
	// grass and leaves let light through: less contrast than a wall
	o.a *= mix(0.68 + 0.64 * dd.y, 1.0, max(max(white, glass), ripples * 0.8 * (1.0 - wet)));

	// snow: single crystals flash in the sun
	if (white > 0.2 && q.px < 0.06) {
		vec2 c = floor(p * 110.0);
		vec2 h = hash2(c);
		float fl = step(0.985, h.x) * (1.0 - smoothstep(0.01, 0.06, q.px)) * white;
		o.n = normalize(o.n + (vec3(h.y, fract(h.y * 7.3), fract(h.y * 13.7)) - 0.5) * 0.55 * fl);
		o.rough = mix(o.rough, 0.16, fl);
	}
	if (glass > 0.0) {
		o.spec = mix(o.spec, 0.5, glass);
	}

	// wet: dark and smooth; water stands where it is level
	float rain = max(real_wet, wet * (1.0 - ice) * step(0.3, puddles)) * bare;
	if (rain > 0.01) {
		float soil = smoothstep(0.06, 0.30, shine);
		o.a *= mix(1.0, mix(0.76, 0.60, soil), rain * (1.0 - side * 0.4));
		o.rough = mix(o.rough, o.rough * mix(0.85, 0.48, soil * (1.0 - 0.5 * side)), rain * (1.0 - 0.6 * smoothstep(0.1, 1.0, q.px)));
	}
	float pool = max(puddles * 0.8, real_wet) * bare * (1.0 - side);
	if (pool > 0.05 && slope < 0.12) {
		float lev = n3.b * 0.42 + n1.a * 0.40 + (1.0 - dd.y) * 0.18 + 0.20 * q.flow + verge * 0.06 + wet * 0.12;
		float k = smoothstep(0.0, 0.05, lev - 0.82 + 0.17 * pool - smoothstep(0.03, 0.30, q.px) * 0.10) * (1.0 - smoothstep(0.05, 0.12, slope));
		if (k > 0.0) {
			vec2 wv = p * 1.7 + real_wind.xy * real_wind.w * 0.5;
			vec2 rp = (texture(noise_tex, wv / 3.0).rg * 2.0 - 1.0) * 0.03 * real_wind.z;
			o.a = mix(o.a, o.a * 0.45, k);
			o.rough = mix(o.rough, 0.04, k);
			o.spec = mix(o.spec, 0.5, k);
			o.n = normalize(mix(o.n, normalize(vec3(rp.x, 1.0, rp.y)), k));
		}
	}
	return o;
}

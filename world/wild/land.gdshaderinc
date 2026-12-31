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
// (v8.3) For the walled tracks' places, all off unless a biome sets it: a patchwork of fields (or a town's blocks) read from a tile
// (fields.png), lots of asphalt and paving round the buildings, mown stripes along the road, the sea's edge (sand, wet sand, black rock).

global uniform float real_wet;
global uniform vec4 real_wind;
global uniform vec4 real_air;

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_d : filter_linear_mipmap_anisotropic, repeat_enable; // R roughness, G A normal, B height
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable; // R G slope of lumps, B big clouds, A finer ones

uniform vec4 role_a[11]; // colour / mean of the photo, lush; w: tile m
uniform vec4 role_b[11]; // the same, dry; w: layer
uniform vec4 role_c[11]; // relief, roughness, from the air: tile m, layer
uniform vec4 role_m[11]; // mean of the photo / mean of the one from the air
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

uniform sampler2D fields_tex : filter_linear, repeat_enable; // tools/real/wild_land/fields.py
uniform vec4 fields = vec4(0.0); // size of the tile m (0 = none), how much, from so far off the road m, width of a hedge m
uniform vec4 crop_a[6];          // colour, lush; w: up to this share of the fields
uniform vec4 crop_b[6];          // dry; w: role whose photo it takes
uniform vec4 crop_c[6];          // rows: m apart, how strong, share of bare ground between; stripes: how strong
uniform vec3 crop_soil = vec3(0.1);
uniform vec3 role_i[11];         // 1 / mean of the photo
uniform float laid_out = 1.0;    // 0: on the map itself, where real rows, hedges, lanes and streets stand: only the fields' tints
uniform float streets = 0.0;     // 1: the lanes between the fields are streets with pavements
uniform float mown = 0.0;        // stripes of the mower along the road
uniform vec4 tide = vec4(0.0);   // the sea: level m, sand up to so high over it m, wet up to m, on
uniform float worn_edge = 1.0;   // the bare strip beside the road: 1 as wide as usual, 0 grass up to the road
uniform float drills = 0.0;      // a quarry's faces: the halves of the blast holes

uniform float valley = 0.0;      // (v8.4) 1: woods stand on the slopes, the valley's floor is fields
uniform vec2 fields_top = vec2(1e6, 9.0); // (v8.4) fields only up to this height (m) and slope (m per m)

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
const int LOT = 9;
const int PAVE = 10;
const int ROLES = 11;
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
	float lot;  // 0..1: a lot
	float pave; // ... of 0 asphalt, 0.5 tilled earth, 1 paving
	float field; // (v8.4) 0..1: a field of the real map (land_fields.bin) ...
	int crop;    // ... which of the biome's crops
	vec2 row;    // ... across its rows (or the mower's stripes)
	float tone;  // ... 0..1, one field from the next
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
	woods *= mix(1.0, smoothstep(0.05, 0.14, slope + (b.a - 0.5) * 0.12 + (a.a - 0.5) * 0.10), valley);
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

// the field at p: which crop, m to its edge, along its rows, kind of the edge
void field_at(vec2 p, out int crop, out float edge, out vec2 row, out float kind) {
	vec2 uv = p / fields.x;
	vec4 t = texelFetch(fields_tex, ivec2(fract(uv) * 1024.0), 0);
	edge = texture(fields_tex, uv).g * 0.0311 * fields.x;
	kind = t.a;
	float w = t.b * 3.1293; // (255 / 256 of half a turn)
	row = vec2(-sin(w), cos(w));
	crop = 0;
	for (int i = 0; i < 5; i++) {
		crop += t.r > crop_a[i].w ? 1 : 0;
	}
}

Look ground(Place q, vec2 pdx, vec2 pdy, vec3 cam) {
	vec2 p = q.p.xz;
	vec3 to = q.p - cam;
	float slope = length(q.n.xz) / max(q.n.y, 0.04);
	float near = 1.0 - smoothstep(0.03, 0.25, q.px);

	// down through what stands on the ground
	float high = 0.5;
	vec2 lean = vec2(0.0);
	float stand = tufts * (1.0 - q.lot) * clamp(q.d * 0.25 + 0.15, 0.0, 1.0) * (1.0 - smoothstep(0.3, 0.6, q.cover.b)) * (1.0 - smoothstep(0.5, 0.9, slope))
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
	float w[ROLES];
	for (int i = 0; i < ROLES; i++) {
		w[i] = 0.0;
	}
	w[OPEN] = 1.0;
	float t = smoothstep(0.24, 0.76, n1.b * 0.5 + n2.a * 0.5 + (patchy - 0.5) * 0.7 + rag * 0.55);
	w[PATCH] = t;
	w[OPEN] = 1.0 - t;
	int crop = 0;
	int crop_role = -1;
	vec3 crop_lush = vec3(1.0);
	vec3 crop_dry = vec3(1.0);
	float rows = 1.0;
	float in_field = 0.0;
	float stripe = 0.0;
	float hedge = 0.0;
	if (fields.x > 0.0) {
		float edge;
		vec2 row;
		float kind;
		field_at(p, crop, edge, row, kind);
		in_field = fields.y * smoothstep(fields.z, fields.z * 1.7, q.d + rag * fields.z * 0.5);
		in_field *= (1.0 - smoothstep(fields_top.x - 60.0, fields_top.x + 60.0, q.p.y)) * (1.0 - smoothstep(fields_top.y * 0.75, fields_top.y * 1.25, slope));
		crop_role = int(crop_b[crop].w + 0.5);
		crop_lush = crop_a[crop].rgb;
		crop_dry = crop_b[crop].rgb;
		if (q.px > 1.5) { // a pixel is long there: two more along it, so that far fields don't flicker
			vec2 big = dot(pdx, pdx) > dot(pdy, pdy) ? pdx : pdy;
			big *= min(1.0, 0.3 * fields.x / max(length(big), 0.01));
			for (int i = 0; i < 2; i++) {
				int c2;
				float e2;
				vec2 r2;
				float k2;
				field_at(p + big * (i == 0 ? 0.33 : -0.33), c2, e2, r2, k2);
				crop_lush += crop_a[c2].rgb;
				crop_dry += crop_b[c2].rgb;
				edge += e2;
				kind = max(kind, k2);
			}
			crop_lush /= 3.0;
			crop_dry /= 3.0;
			edge /= 3.0;
		}
		in_field *= laid_out < 0.5 && streets < 0.5 ? smoothstep(0.8, 7.0, edge) : 1.0; // no borders there: one tint into the next
		w[PATCH] *= 1.0 - in_field;
		w[OPEN] *= 1.0 - in_field;
		w[crop_role] += in_field;
		vec4 c = crop_c[crop];
		stripe = smoothstep(-0.12, 0.12, abs(fract(dot(p, row) / 11.0) - 0.5) - 0.25) - 0.5;
		if (c.x > 0.0 && laid_out > 0.5) {
			float x = dot(p, row) + (n3.a - 0.5) * 0.35 * c.x;
			float v = abs(fract(x / c.x) - 0.5) * 2.0;
			v = smoothstep(c.z - 0.22, c.z + 0.22, v + (n3.a - 0.5) * 0.5 * near + tuft * 0.6);
			v = mix(v, 1.0 - c.z, smoothstep(0.22, 0.55, q.px / c.x));
			rows = mix(1.0, v, c.y);
			// every so many rows a wider gap, a tractor's lane: seen when the rows no longer are
			v = abs(fract(x / (c.x * 9.0)) - 0.5) * 2.0;
			rows *= 1.0 - c.y * 0.55 * smoothstep(0.80, 0.92, v) * (1.0 - smoothstep(0.18, 0.5, q.px / (c.x * 9.0)));
			rows = mix(1.0, rows, smoothstep(2.0, 3.5, edge));
		}
		float soft = max(q.px * 0.6, 0.15);
		if (laid_out < 0.5) {
			rows = 1.0;
			float s = streets * in_field * (1.0 - smoothstep(2.3 - soft, 2.3 + soft, edge)); // a strip of paving round every plot
			for (int i = 0; i < ROLES; i++) {
				w[i] *= 1.0 - s;
			}
			w[PAVE] += s;
		} else if (streets > 0.5) {
			float s = (1.0 - smoothstep(5.2 - soft, 5.2 + soft, edge)) * step(0.5, kind) * in_field;
			float s2 = (1.0 - smoothstep(8.2 - soft, 8.2 + soft, edge)) * step(0.5, kind) * in_field;
			for (int i = 0; i < ROLES; i++) {
				w[i] *= 1.0 - s2;
			}
			w[LOT] += s;
			w[PAVE] += s2 - s;
			rows = mix(rows, 1.0, s2);
			crop_role = s2 > 0.5 ? -1 : crop_role;
		} else {
			float s = (1.0 - smoothstep(0.35, 0.6 + soft, abs(edge - 1.0) + (n3.a - 0.5) * 0.3)) * step(0.8, kind);
			s *= 1.0 - smoothstep(0.5, 1.6, q.px) * 0.55;
			s *= in_field;
			float grass = (1.0 - smoothstep(2.4, 3.4 + soft, edge + rag)) * in_field * (1.0 - s);
			for (int i = 0; i < ROLES; i++) {
				w[i] *= 1.0 - max(s, grass * 0.8);
			}
			w[VERGE] += s;
			w[PATCH] += grass * 0.8;
			hedge = (1.0 - smoothstep(fields.w - soft, fields.w + soft, edge + rag * 1.5 + (n1.b - 0.5) * 3.0)) * step(0.5, kind) * smoothstep(0.25, 0.6, q.px) * in_field;
		}
	}
	if (q.field > 0.0) { // a field of the real map: its own crop, rows and tone
		crop = q.crop;
		in_field = q.field;
		crop_role = int(crop_b[crop].w + 0.5);
		crop_lush = crop_a[crop].rgb * (0.86 + 0.28 * q.tone);
		crop_dry = crop_b[crop].rgb * (0.86 + 0.28 * q.tone);
		w[PATCH] *= 1.0 - in_field;
		w[OPEN] *= 1.0 - in_field;
		w[crop_role] += in_field;
		vec4 c = crop_c[crop];
		float x = dot(p, q.row);
		stripe = smoothstep(-0.10, 0.10, abs(fract((x + (n3.a - 0.5) * 0.5) / 13.0) - 0.5) - 0.25) - 0.5;
		if (c.x > 0.0) {
			x += (n3.a - 0.5) * 0.35 * c.x;
			float v = abs(fract(x / c.x) - 0.5) * 2.0;
			v = smoothstep(c.z - 0.22, c.z + 0.22, v + (n3.a - 0.5) * 0.5 * near + tuft * 0.6);
			v = mix(v, 1.0 - c.z, smoothstep(0.22, 0.55, q.px / c.x));
			rows = mix(1.0, v, c.y);
			v = abs(fract(x / (c.x * 9.0)) - 0.5) * 2.0;
			rows *= 1.0 - c.y * 0.55 * smoothstep(0.80, 0.92, v) * (1.0 - smoothstep(0.18, 0.5, q.px / (c.x * 9.0)));
		}
	}
	float wood = smoothstep(0.25, 0.70, q.cover.r + rag * 0.5);
	w[WOODS] = wood;
	w[OPEN] *= 1.0 - wood;
	w[PATCH] *= 1.0 - wood;
	w[VERGE] *= 1.0 - wood;
	w[LOT] *= 1.0 - wood;
	w[PAVE] *= 1.0 - wood;
	float rocky = smoothstep(steep.x * 0.55, steep.x, slope + rag * 0.3) * 0.6;
	t = smoothstep(0.30, 0.95, max(q.cover.g + rag * 0.9, rocky + rag * 0.5));
	w[STONES] = t;
	for (int i = 0; i < STONES; i++) {
		w[i] *= 1.0 - t;
	}
	w[VERGE] *= 1.0 - t;
	w[LOT] *= 1.0 - t;
	w[PAVE] *= 1.0 - t;
	float wet = smoothstep(0.35, 0.60, q.cover.b + rag * 0.25);
	float worn = (0.5 + 1.3 * q.loose + 3.4 * q.wide) * worn_edge;
	float verge = (1.0 - smoothstep(worn * 0.5, worn * 1.5 + 0.7, q.d + rag * (1.0 + worn * 0.9))) * min(1.0, worn_edge * 4.0);
	t = verge;
	w[VERGE] = w[VERGE] * (1.0 - t) + t;
	for (int i = 0; i < VERGE; i++) {
		w[i] *= 1.0 - t;
	}
	w[LOT] *= 1.0 - t;
	w[PAVE] *= 1.0 - t;
	if (q.lot > 0.0) { // asphalt, tilled earth (under crops) or paving
		for (int i = 0; i < ROLES; i++) {
			w[i] *= 1.0 - q.lot;
		}
		w[q.pave < 0.25 ? LOT : q.pave < 0.75 ? (streets > 0.5 ? OPEN : VERGE) : PAVE] += q.lot; // (in a city: a park's lawn)
	}
	w[WET] = wet;
	for (int i = 0; i < WET; i++) {
		w[i] *= 1.0 - wet;
	}
	w[LOT] *= 1.0 - wet;
	w[PAVE] *= 1.0 - wet;
	float broken = (n1.a - 0.5) * 0.35 + (n2.a - 0.5) * 0.45; // no wall is one piece
	float wall = smoothstep(steep.x, steep.y, slope + rag * 0.35 + broken);
	t = wall;
	w[CLIFF] = w[CLIFF] * (1.0 - t) + t;
	for (int i = 0; i < 7; i++) {
		w[i] *= i == CLIFF ? 1.0 : 1.0 - t;
	}
	w[LOT] *= 1.0 - t;
	w[PAVE] *= 1.0 - t;
	float above = q.p.y - tide.x; // m over the sea
	if (tide.w > 0.0) { // sand (or shingle) at its edge, drifted up; the rest of the land above it
		t = (1.0 - smoothstep(tide.y * 0.55, tide.y * 1.25, above + rag * tide.y * 0.7)) * (1.0 - smoothstep(0.32, 0.62, slope + rag * 0.25)) * (1.0 - q.lot) * tide.w;
		for (int i = 0; i < ROLES; i++) {
			w[i] *= 1.0 - t;
		}
		w[CAP] = t;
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
	t = max(t, hedge * (1.0 - wall) * (1.0 - wet));
	for (int i = 0; i < 8; i++) {
		w[i] *= 1.0 - t;
	}
	w[CANOPY] = t;
	w[LOT] *= 1.0 - t;
	w[PAVE] *= 1.0 - t;
	float level_ = clamp(w[LOT] + w[PAVE], 0.0, 1.0); // laid flat by people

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
		for (int i = 0; i < ROLES; i++) {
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
		if (r == crop_role) {
			vec3 c = mix(crop_soil, mix(crop_lush, crop_dry, m), rows) * role_i[r];
			a *= mix(mix(role_a[r].rgb, role_b[r].rgb, m), c, in_field);
			a *= 1.0 + crop_c[crop].w * in_field * stripe * (1.0 - smoothstep(1.2, 5.0, q.px));
		} else {
			a *= mix(role_a[r].rgb, role_b[r].rgb, m);
		}
		if (r == CANOPY && snow.x > -1e4) { // snow on the crowns
			a = mix(a, vec3(0.62, 0.66, 0.72), smoothstep(-0.2, 1.6, (q.p.y - q.line) / snow.y) * (0.10 + 0.42 * smoothstep(0.45, 0.95, d.y)));
		}
		if (mown > 0.0 && r == OPEN && q.d < 60.0) { // the mower went along the road, there and back
			float v = smoothstep(-0.05, 0.05, abs(fract(q.d / 5.6) - 0.5) - 0.25) - 0.5;
			a *= 1.0 + v * mown * (1.0 - in_field) * (1.0 - smoothstep(0.6, 1.6, q.px)) * (1.0 - smoothstep(35.0, 60.0, q.d + rag * 20.0));
		}
		if (r == CLIFF && drills > 0.0) { // blasted faces: half a bore hole every other metre, dust below
			float v = abs(fract((abs(q.n.x) > abs(q.n.z) ? q.p.z : q.p.x) / 1.7 + (n1.a - 0.5) * 0.12) - 0.5);
			a *= 1.0 - drills * (1.0 - smoothstep(0.03, 0.05 + q.px * 0.5, v)) * (1.0 - smoothstep(0.1, 0.4, q.px)) * smoothstep(0.45, 0.6, n2.a * 0.5 + n1.b * 0.5);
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
		shine += b * (ly < 3.5 || (ly > 12.5 && ly < 16.5) || ly == 20.0 ? 0.06 : ly > 4.5 && ly < 5.5 || ly > 8.5 && ly < 10.5 ? 0.18 : 0.35);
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
	b *= 1.0 - 0.92 * level_;
	b += (n2.rg * 2.0 - 1.0) * smoothstep(0.3, 2.0, q.px) * min(slope + 0.1, 1.0) * 1.1 * (1.0 - ripples); // far slopes: gullies and ribs
	b += dd.zw * (1.0 - smoothstep(0.1, 0.8, q.px)) * 0.85 * (1.0 - 0.7 * ripples * (1.0 - wet)) * (1.0 - 0.6 * level_);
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
	o.a *= mix(1.0, 0.62 + 0.76 * high, bare * smoothstep(0.0, 0.05, tufts) * (1.0 - level_));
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

	if (tide.w > 0.0 && above < 9.0) { // wet from the last wave, black where spray keeps the rock wet
		float wave_ = (n1.b - 0.5) * 0.6 + rag * 0.25;
		float damp = (1.0 - smoothstep(tide.z * 0.35, tide.z, above + wave_ * tide.z)) * (1.0 - side) * tide.w;
		float black = (1.0 - smoothstep(1.2, 5.5, above + (n1.a - 0.5) * 4.0)) * side * tide.w;
		o.a *= mix(1.0, 0.46, damp) * mix(vec3(1.0), vec3(0.34, 0.35, 0.33), black);
		o.rough = mix(mix(o.rough, 0.34, damp * smoothstep(tide.z * 0.8, 0.0, above)), 0.45, black * 0.7);
		o.spec = mix(o.spec, 0.4, max(damp, black * 0.8));
		o.n = normalize(mix(o.n, q.n, damp * 0.6));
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

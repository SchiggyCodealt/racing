// plants_grass.gdshader (v8.2)
// ------------------------------------------------------------------
// Grass, heath, reeds and flowers round the camera (world/wild/plants_grass.gd): tiles of cards that move along with the
// camera; every card finds its own place: the ground's height from the land's heights, what grows there (and how much)
// from a map made by tools/land/plants.py, and its colour from the ground's own look (land.gdshaderinc: open ground, patches and
// the floor of the woods, each between damp and dry), so that grass has no edge against what lies under it.
//   grows: R how thick, G share of the second kind, B share of the flowers, A m from the road's edge (a quarter metre a step, from -4)
//   INSTANCE_CUSTOM: random numbers of the group; UV2: the card's middle in the group (m); VERTEX: the card 1 m wide and high
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage, shadows_disabled;

global uniform vec4 real_wind;
global uniform float real_wet;

uniform sampler2DArray leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D grows : filter_linear, repeat_disable;
uniform sampler2D cover : filter_linear, repeat_disable;
uniform sampler2D shape : hint_default_white, filter_linear, repeat_disable; // the ground's: G flow, B crest
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;           // the ground's noise
uniform sampler2D push : hint_default_black, filter_linear, repeat_enable;
uniform vec4 grid = vec4(0.0, 0.0, 4.0, 100.0);  // x0, z0, step, points along x
uniform float grid_z = 100.0;
uniform float reach = 40.0;
uniform float thin = 18.0;    // m: from here on fewer and wider ones
uniform int kinds = 1;
uniform vec4 kind_uv[8];      // the picture's part: u0, v0 (top), u1, v1 (bottom)
uniform vec4 kind_size[8];    // m wide, m high, layer, how much it leans in the wind
uniform vec4 kind_a[8];       // its own colour, damp and dry, against its picture; a.w: how much it keeps of it (the rest is the ground's)
uniform vec4 kind_b[8];       // b.w: how many m wide its patches are
uniform vec3 kind_mean[8];    // 1 / the picture's mean colour
uniform vec3 open_a;          // the ground's colours, damp and dry
uniform vec3 open_b;
uniform vec3 patch_a;
uniform vec3 patch_b;
uniform vec3 woods_a;
uniform vec3 woods_b;
uniform float patchy = 0.4;
uniform vec3 snow_line = vec3(1e6, 20.0, 0.0);
uniform float edge = 1.2;     // m beside the road where it begins

varying flat float v_layer;
varying flat vec3 v_tone;
varying flat vec3 v_foot;     // the ground's colour: what the blades' feet have
varying float v_y;
varying flat float v_snow;
varying flat float v_rand;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec2 at = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xz;   // where this card stands
	vec2 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xz;
	float d = distance(at, cam);
	float r1 = hash(at * 7.3 + 3.0);
	float r2 = hash(at * 5.1 + 71.0);
	float r3 = hash(at * 9.7 + 131.0);
	vec2 g = clamp((at - grid.xy) / grid.z, vec2(0.0), vec2(grid.w, grid_z) - 1.001);
	vec2 guv = (g + 0.5) / vec2(grid.w, grid_z);
	vec4 m = textureLod(grows, guv, 0.0);
	float road = m.a * 63.75 - 4.0;
	// tufts in patches of every size: some metres, a metre, a hand
	float big = noise(at * 0.13);
	float mid = noise(at * 0.55 + 7.0);
	float small = noise(at * 1.9 + 19.0);
	float lush = big * 0.40 + mid * 0.38 + small * 0.22;
	float thick = m.r * smoothstep(edge, edge + 1.6, road + (r2 - 0.5) * 1.4);
	float here = thick * 1.25 - (1.0 - lush) * 1.1 * (1.15 - thick * 0.55) - r1 * 0.70;
	float far = smoothstep(thin, thin + 9.0, d);
	here -= step(0.42, r.w) * far * 3.0;
	float out_there = 1.0 - smoothstep(0.55, 1.0, (d + (r2 - 0.5) * 6.0) / reach);
	here -= (1.0 - out_there) * 1.2;
	float grow = smoothstep(0.0, 0.22, here);
	if (grow <= 0.01 || kinds == 0) {
		VERTEX = vec3(0.0);
		v_layer = 0.0;
	} else {
		int k = 0;
		float pick = r3;
		for (int i = 1; i < kinds; i++) {
			float share = i == 1 ? m.g : m.b;
			float n = noise(at / kind_b[i].w + float(i) * 37.0) * 0.75 + noise(at / kind_b[i].w * 3.7 + float(i) * 11.0) * 0.25;
			float p = i == 1 ? smoothstep(0.0, 0.55, share * 1.5 + n - 0.95 + (r2 - 0.5) * 0.25) : share * smoothstep(0.50, 0.70, n);
			if (pick < p) {
				k = i;
				break;
			}
			pick = (pick - p) / max(1.0 - p, 0.01);
		}
		vec4 u = kind_uv[k];
		vec4 z = kind_size[k];
		ivec2 i = ivec2(floor(g));
		vec2 f = g - floor(g);
		float h00 = texelFetch(heights, i, 0).r;
		float h10 = texelFetch(heights, i + ivec2(1, 0), 0).r;
		float h01 = texelFetch(heights, i + ivec2(0, 1), 0).r;
		float h11 = texelFetch(heights, i + ivec2(1, 1), 0).r;
		float y = mix(mix(h00, h10, f.x), mix(h01, h11, f.x), f.y);
		vec2 slope = vec2(mix(h10 - h00, h11 - h01, f.y), mix(h01 - h00, h11 - h10, f.x)) / grid.z;
		// high where it is lush, low between and beside the road; every one different
		float s = mix(0.65, 1.45, smoothstep(0.25, 0.75, lush)) * mix(0.70, 1.40, r2 * r2) * mix(0.60, 1.0, smoothstep(edge, 6.0, road));
		float wide = z.x * mix(0.55, 1.10, r1) * (1.0 + 0.55 * far);
		vec3 p = (mat3(MODEL_MATRIX) * (VERTEX - vec3(UV2.x, 0.0, UV2.y))) * vec3(wide, z.y * s * grow, wide);
		float top = VERTEX.y;
		float t = real_wind.w;
		float gust = 0.5 + 0.5 * sin(t * 1.3 - dot(at, real_wind.xy) * 0.22 + sin(at.x * 0.07) * 2.0);
		vec2 lean = real_wind.xy * real_wind.z * z.w * (0.10 + 0.28 * gust + 0.05 * sin(t * 5.0 + r1 * 40.0 + at.x));
		vec4 b = textureLod(push, at / 64.0, 0.0);
		vec2 bend = b.xy * 0.9 + b.zw * 1.1;
		float flat_ = min(length(bend), 1.0);
		p.xz += (lean + bend) * top * top * z.y * s;
		p.y *= 1.0 - 0.72 * flat_;
		p.y += dot(p.xz, slope) - 0.03;
		vec3 w = vec3(at.x + p.x, y + p.y, at.y + p.z);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
		NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * normalize(up + vec3(r1 - 0.5, 0.0, r3 - 0.5) * 0.5));
		vec2 uv = r1 > 0.5 ? vec2(1.0 - UV.x, UV.y) : UV;
		UV = mix(u.xy, u.zw, uv);
		v_layer = z.z;
		v_rand = r1 + r.x;
		// the ground's colour here, as land.gdshaderinc mixes it
		vec4 n1 = textureLod(noise_tex, at / 97.0, 0.0);
		vec4 n2 = textureLod(noise_tex, at.yx / 611.0 + 0.3, 0.0);
		vec4 n3 = textureLod(noise_tex, at / 17.0 + 0.7, 0.0);
		vec3 sh = textureLod(shape, (g * 0.5 + 0.5) / vec2(textureSize(shape, 0)), 0.0).rgb;
		float dry = clamp(0.5 + (n2.b - 0.5) * 1.2 + (n1.b - 0.5) * 0.8 + (sh.b - 0.5) * 0.9 - (sh.g - 0.2) * 0.9, 0.0, 1.0);
		float rag = (n1.a - 0.5) + (n3.a - 0.5) * 0.9;
		float pt = smoothstep(0.24, 0.76, n1.b * 0.5 + n2.a * 0.5 + (patchy - 0.5) * 0.7 + rag * 0.55);
		float wood = smoothstep(0.25, 0.70, textureLod(cover, guv, 0.0).r + rag * 0.5);
		vec3 soil = mix(mix(mix(open_a, open_b, dry), mix(patch_a, patch_b, dry), pt), mix(woods_a, woods_b, dry), wood);
		soil *= 1.0 + (n1.b - 0.5) * 0.34 + (n3.b - 0.5) * 0.36 + (n2.a - 0.5) * 0.25;
		// live blades are greener than their ground, dead ones paler; more of the dry ones where it is dry
		float straw = clamp(dry * 0.75 + (r3 - 0.5) * 0.9 + (0.5 - lush) * 0.5, 0.0, 1.0);
		vec3 own = mix(kind_a[k].rgb, kind_b[k].rgb, straw);
		vec3 col = mix(soil * 1.12, own, kind_a[k].w);
		col = mix(vec3(dot(col, vec3(0.30, 0.59, 0.11))), col, 0.86) * 0.86;
		v_tone = col * kind_mean[k] * mix(0.80, 1.20, r2);
		v_foot = soil;
		v_y = top;
		v_snow = snow_line.z * smoothstep(snow_line.x - snow_line.y * 0.5, snow_line.x + snow_line.y * 0.5, y);
	}
}

void fragment() {
	vec4 c = texture(leaf_albedo, vec3(UV, v_layer), -0.5);
	vec2 px = UV * 512.0;
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	// Close by the blades of the picture. Farther off they are thinner than a pixel and their average would be cut away: there every
	// column of the picture is a blade of its own, as high as so many blades of the average reach.
	float l = floor(lod);
	float f = lod - l;
	float a0 = hash(vec2(floor(px.x / exp2(l)), v_rand * 91.0));
	float a1 = hash(vec2(floor(px.x / exp2(l + 1.0)), v_rand * 91.0));
	float column = mix(0.05, 0.95, f < 0.5 ? a0 : a1);
	float k = smoothstep(0.4, 1.4, lod);
	float cut = mix(0.38, column, k);
	ALPHA = clamp((c.a * (1.0 + 0.85 * k) - cut) * mix(4.0, 8.0, k) + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.04; // (the engine adds the two: the edge lies at a half)
	ALPHA_ANTIALIASING_EDGE = 0.46;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 col = mix(v_foot * 0.62, c.rgb * v_tone * (0.82 + 0.42 * v_y), smoothstep(0.0, 0.45, v_y));
	float lies = v_snow * smoothstep(0.35, 0.9, v_y) * 0.35;
	ALBEDO = mix(col, vec3(0.80, 0.85, 0.92), lies);
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.55, v_y));
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = 0.78 - 0.2 * real_wet;
	SPECULAR = 0.12;
	BACKLIGHT = col * vec3(1.0, 1.0, 0.8) * 0.18 * v_y;
}

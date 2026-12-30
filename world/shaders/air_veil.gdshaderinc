// air_veil.gdshaderinc (v8.2)
// ------------------------------------------------------------------
// The air over the land, drawn over the finished picture in one full-screen pass (world/real/air.gd, on tracks with invented
// land): what the engine's even haze can't do.
//   haze     the engine's fog has one colour; here it gets the one of the sky behind it, in every direction (sky_haze.gdshaderinc)
//   mist     lies in hollows, over water and between trees, thins out upwards and drifts
//   banks    low cloud at a height (round the tops of a pass, between wet hills), in lumps with gaps, lit from above
//   drift    sand or dry snow blown over the ground in streaks, plumes of it off the crests
//   shade    the shadows of clouds, moving over the land: what lies in them loses the sun, what lies outside when the car is
//            in one gets it back (the sun lamp itself is dimmed by air.gd by the shadow over the camera)
//   rain     (VEIL_RAIN) drops bursting on the ground near the camera, rings on puddles; needs the picture's normals and roughness
// It reads the depth and walks along each ray in a few steps. No dithering: each step takes the mean of what lies along it (a blurred
// copy of the noise as wide as the step, the height's fall-off summed exactly), so few steps give no bands and no dots.
// Drawn before everything else that is see-through. Not at quality low.
global uniform vec4 real_wind;
#include "res://world/shaders/sky_haze.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
#ifdef VEIL_RAIN
uniform sampler2D surface_map : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform float rain = 0.0;            // 0..1
#endif
uniform sampler2D land_map : filter_linear, repeat_disable, hint_default_black; // the ground's height (m)
uniform sampler2D mist_map : filter_linear, repeat_disable, hint_default_black; // R how much mist lies there, G how much of a crest it is, 0..1
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;              // air_noise.png, 256 points wide
uniform vec4 land_box = vec4(0.0, 0.0, 1.0, 1.0); // x0, z0, 1 / width, 1 / depth of the map
uniform int steps = 10;
uniform vec4 fog = vec4(100.0, 9000.0, 1.0, 0.0); // the engine's: begin, end, curve, most
uniform vec3 fog_color = vec3(0.5);  // the colour it has put there
uniform float sky_energy = 0.5;      // times haze_toward() = the sky's light
uniform vec3 sun_light = vec3(1.0);  // the light the sun adds to the air at right angles to it
uniform float mist = 0.0;            // 1/m where it is thickest
uniform float mist_height = 5.0;     // m, over which it thins out
uniform float mist_all = 0.0;        // 0..1: how much of it lies everywhere, not only in hollows
uniform vec3 mist_tint = vec3(1.0);
uniform float bank = 0.0;            // 1/m in the low clouds
uniform vec4 bank_y = vec4(0.0, 100.0, 0.5, 1100.0); // their middle and half thickness (m), how much of the sky they take, how wide (m)
uniform float drift = 0.0;           // 0..1
uniform vec3 drift_color = vec3(0.8, 0.6, 0.35);
uniform float shade = 0.0;           // 0..1: how much of the land lies in cloud shadow
uniform float shade_keep = 0.4;      // the light left in it
uniform float here = 1.0;            // the light left where the camera is, 1 = full sun
uniform vec2 cloud_move = vec2(0.0); // m, how far the cloud shadows have come

const float MIST_REACH = 900.0;
const float BANK_REACH = 9000.0;

varying vec2 v_ndc;

void vertex() {
	v_ndc = VERTEX.xy * 2.0;
	POSITION = vec4(v_ndc, 1.0, 1.0);
}

// 0 in the sun .. 1 in a cloud's shadow, at a place on the ground (the same sum is in air.gd _shade_at)
float cloud_shadow(vec3 p) {
	vec2 q = (p.xz + sun_dir.xz / max(sun_dir.y, 0.2) * (400.0 - p.y) - cloud_move) / 1500.0;
	float n = textureLod(noise_map, q, 1.0).r * 0.75 + textureLod(noise_map, q * 3.1 + 0.37, 1.0).r * 0.25;
	return smoothstep(1.0 - shade - 0.10, 1.0 - shade + 0.10, n);
}

vec2 on_map(vec3 p) { return (p.xz - land_box.xy) * land_box.zw; }

// the mean of exp(-up / h) where up goes evenly from a to b (0 below the ground counts as on it)
float mean_exp(float a, float b, float h) {
	a = max(a, 0.0) / h;
	b = max(b, 0.0) / h;
	float d = b - a;
	return abs(d) < 0.02 ? exp(-0.5 * (a + b)) : (exp(-a) - exp(-b)) / d;
}

// noise of `wide` m a tile at q (m), blurred over `len` m
float lump(vec2 q, float wide, float len) {
	return textureLod(noise_map, q / wide, log2(max(len * 256.0 / wide, 1.0))).r;
}

#ifdef VEIL_RAIN
vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

// drops on the ground at p, one in each cell of `size` m now and then: (bright, dark) of the ring or the burst
vec2 drops(vec2 p, float size, float t, float pool, float px) {
	vec2 q = p / size;
	vec2 c = floor(q);
	vec2 h = hash2(c);
	float run = t * (2.4 + 1.6 * h.x) + h.y * 7.0;
	float f = fract(run);
	vec2 h2 = hash2(c + floor(run) * 7.31);
	if (h2.y > rain) return vec2(0.0);
	float d = length(q - c - 0.3 - 0.4 * h2) * size;
	// on a puddle a ring runs out; on wet ground the drop bursts into a little white crown
	float r = 0.01 + 0.11 * f;
	float w = max(0.007, px);
	float ring = exp(-(d - r) * (d - r) / (w * w)) * (1.0 - f) * (0.007 / w);
	float dip = exp(-(d - r + 1.6 * w) * (d - r + 1.6 * w) / (w * w)) * (1.0 - f) * (0.007 / w);
	float w2 = max(0.011 + 0.03 * f, px * 0.9);
	float burst = exp(-d * d / (w2 * w2)) * smoothstep(0.35, 0.0, f) * min(1.0, 0.013 / w2);
	return mix(vec2(burst, 0.0), vec2(ring + burst * 0.7, dip), pool);
}
#endif

void fragment() {
	float z = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 a = INV_PROJECTION_MATRIX * vec4(v_ndc, max(z, 1e-7), 1.0);
	vec3 v = a.xyz / a.w;
	float len = z <= 0.0 ? 1e5 : length(v);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(mat3(INV_VIEW_MATRIX) * v);
	vec2 wind = real_wind.xy * real_wind.z;
	float t = real_wind.w;

	float light = 1.0;       // factor on what is behind the air
	if (shade > 0.0 && z > 0.0 && len > 2.5) {
		float k = mix(1.0, shade_keep, cloud_shadow(cam + dir * len));
		light = mix(1.0, k / here, smoothstep(2.5, 30.0, len));
	}

	vec3 sky = haze_toward(dir) * sky_energy;
	float mu = dot(dir, sun_dir);
	vec3 gain = vec3(0.0);
	float left = 1.0;

	// the hazy distance: beyond 3600 m the land is drawn nearer than it is (world/wild/land_far.gd)
	float far = len <= 3600.0 ? len : 3600.0 - 2200.0 * log(max(1.0 - (len - 3600.0) / 2200.0, 0.002));
	if (z > 0.0) {
		float f = pow(smoothstep(fog.x, fog.y, far), fog.z) * fog.w;
		light = mix(light, 1.0, f);             // (no cloud darkens the air before it)
		gain = f * max(sky - fog_color, vec3(0.0)); // (fog_color is the darkest there is)
	}
	vec3 behind = gain; // (in front of it everything that follows)
	gain = vec3(0.0);

	if (mist + drift > 0.0) {
		float end = min(len, MIST_REACH);
		float n = float(steps);
		float s0 = 0.0;
		vec3 p0 = cam;
		vec4 m0 = textureLod(mist_map, on_map(cam), 0.0);
		float up0 = cam.y - textureLod(land_map, on_map(cam), 0.0).r;
		float blown = 0.0;
		float laid = 0.0;
		for (int i = 0; i < steps; i++) {
			float f = (float(i) + 1.0) / n;
			float s1 = end * f * f;
			float ds = s1 - s0;
			vec3 p1 = cam + dir * s1;
			vec2 uv = on_map(p1);
			float up1 = p1.y - textureLod(land_map, uv, 0.0).r;
			vec4 m1 = textureLod(mist_map, uv, 0.0);
			vec2 mid = 0.5 * (p0.xz + p1.xz);
			if (mist > 0.0) {
				float n1 = lump(mid - wind * t * 1.2, 260.0, ds);
				laid = mist * mix(0.5 * (m0.r + m1.r), 1.0, mist_all) * mean_exp(up0, up1, mist_height) * (0.30 + 1.4 * n1) * ds;
				float tr = exp(-laid);
				gain += left * (1.0 - tr) * sky * mist_tint;
				left *= tr;
			}
			if (drift > 0.0) {
				// off the crests: thin plumes, torn by the wind
				float crest = 0.5 * (m0.g + m1.g);
				float torn = lump(vec2(dot(mid, real_wind.xy), dot(mid, vec2(-real_wind.y, real_wind.x)) * 2.4) - vec2(t * (5.0 + 5.0 * real_wind.z), 0.0), 90.0, ds);
				float d = drift * 0.050 * crest * mean_exp(up0, up1, 1.1) * smoothstep(0.35, 0.8, torn) * ds;
				float tr = exp(-d);
				blown += left * (1.0 - tr);
				left *= tr;
			}
			s0 = s1; p0 = p1; m0 = m1; up0 = up1;
		}
		gain += blown * drift_color * (sky + sun_light * (0.45 + 0.8 * pow(max(mu, 0.0), 4.0)));
	}

	if (drift > 0.0 && z > 0.0 && len > 3.0) {
		// streaks running over the ground with the wind, seen on whatever stands lower than knee-high above it
		vec3 p = cam + dir * len;
		float up = p.y - textureLod(land_map, on_map(p), 0.0).r;
		vec2 along = real_wind.xy;
		vec2 q = vec2(dot(p.xz, along), dot(p.xz, vec2(-along.y, along.x)));
		q.y += 1.6 * sin(q.x * 0.045 + 1.3 * sin(q.y * 0.03)); // (they wind about)
		float run = t * (4.0 + 5.0 * real_wind.z);
		float st = textureLod(noise_map, vec2((q.x - run) / 46.0, q.y / 21.0), 1.2 * smoothstep(20.0, 160.0, len)).b;
		float gust = textureLod(noise_map, vec2((q.x - run * 0.8) / 310.0, q.y / 190.0), 0.0).r;
		float k = smoothstep(0.52, 0.95, st) * smoothstep(0.25, 0.8, gust);
		// at a flat angle one looks through more of it
		k *= mix(0.55, 1.0, exp(-abs(dir.y) * 6.0)) * (1.0 - smoothstep(0.25, 1.0, up)) * smoothstep(3.0, 9.0, len) * exp(-len / 420.0);
		k = clamp(k * drift * 0.8, 0.0, 0.85);
		gain += left * k * drift_color * (sky + sun_light * (0.40 + 0.5 * pow(max(mu, 0.0), 4.0)));
		left *= 1.0 - k;
	}

	if (bank > 0.0) {
		// the stretch of the ray inside the layer, in steps that grow with the distance
		float lo = bank_y.x - bank_y.y - cam.y;
		float hi = bank_y.x + bank_y.y - cam.y;
		float s0 = 14.0;
		float s1 = min(far, BANK_REACH);
		if (abs(dir.y) > 1e-4) {
			float u = lo / dir.y;
			float w = hi / dir.y;
			s0 = max(s0, min(u, w));
			s1 = min(s1, max(u, w));
		} else if (lo > 0.0 || hi < 0.0) {
			s1 = 0.0;
		}
		if (s1 > s0) {
			float grow = pow(s1 / s0, 1.0 / float(steps));
			float th = 1.0 - bank_y.z;
			float wide = bank_y.w;
			vec3 mass = vec3(0.0);
			float was = left;
			float s = s0;
			for (int i = 0; i < steps; i++) {
				float e = s * grow;
				float ds = e - s;
				vec3 p = cam + dir * (s + 0.5 * ds);
				float y = (p.y - bank_y.x) / bank_y.y;
				vec2 q = p.xz - wind * t * 2.6;
				float over = ds * length(dir.xz); // (how far it goes over the ground)
				float big = lump(q + y * 33.0, wide, over);
				float c = big * 0.72 + textureLod(noise_map, q * 3.7 / wide + y * 0.09, log2(max(over * 256.0 * 3.7 / wide, 1.0))).g * 0.28;
				float d = bank * smoothstep(th, th + 0.24, c - 0.30 * y * y) * smoothstep(1.0, 0.45, abs(y)) * smoothstep(12.0, 120.0, s);
				if (d > 1e-5) {
					float tr = exp(-d * ds);
					// lit from the sun's side and from above, grey below and where more cloud stands before the sun
					float before = lump(q + sun_dir.xz * wide * 0.09, wide, over) * 0.85 + 0.15 * big;
					float open = exp(-3.2 * max(before - th, 0.0) / 0.24 * (1.0 - 0.55 * (y * 0.5 + 0.5)));
					float part = left * (1.0 - tr);
					mass += part * (sky * (0.62 + 0.38 * smoothstep(-0.9, 0.7, y)) + sun_light * open * (0.24 + 0.34 * pow(max(mu, 0.0), 3.0)));
					left *= tr;
					if (left < 0.01) break;
				}
				s = e;
			}
			// far off it is a part of the haze too
			float f = pow(smoothstep(fog.x, fog.y, s0), fog.z) * fog.w;
			gain += mix(mass, sky * (was - left), f);
		}
	}

#ifdef VEIL_RAIN
	if (rain > 0.02 && len < 26.0 && len > 1.2) {
		vec4 nr = textureLod(surface_map, SCREEN_UV, 0.0);
		vec3 n = mat3(INV_VIEW_MATRIX) * normalize(nr.xyz * 2.0 - 1.0);
		float rough = nr.w;
		vec3 p = cam + dir * len;
		float up = p.y - textureLod(land_map, on_map(p), 0.0).r;
		if (n.y > 0.8 && up < 0.7) {
			float px = len * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) / max(sqrt(max(-dir.y, 0.05)), 0.3);
			float pool = 1.0 - smoothstep(0.05, 0.13, rough);
			vec2 k = drops(p.xz, 0.17, t, pool, px) + drops(p.xz + 31.7, 0.29, t * 0.9, pool, px);
			k *= smoothstep(26.0, 9.0, len) * smoothstep(1.2, 3.0, len);
			gain += left * k.x * sky * mix(0.32, 0.17, pool);
			light *= 1.0 - 0.22 * min(k.y, 1.0);
		}
	}
#endif
	ALBEDO = gain + behind * left;
	ALPHA = 1.0 - left * light;
	PREMUL_ALPHA_FACTOR = 1.0;
}

// sky_night.gdshader (v8.2)
// ------------------------------------------------------------------
// The night sky of northern-lights and, without them, of night-highway (themes.gd "arctic" and "city", real.night; world/real/air.gd): a photographed moonlit sky
// (sky_real.gdshaderinc) with the moon, stars as sharp points and the northern lights: curtains of light 100 to 250 km up,
// crossing the sky from east to west, that fold and drift slowly.
//
// The curtains are marched through: a sheet that hangs along a wandering line over the ground is seen from below, so its lower
// edge is sharp and its rays run up towards the zenith. Time comes from the global real_wind.w, not from TIME: a sky shader with
// TIME bakes the radiance again in every frame. The light of the aurora on the snow is a lamp of air.gd's that goes with it.
shader_type sky;

global uniform vec4 real_wind;
#include "res://world/shaders/sky_real.gdshaderinc"

uniform float moon = 9.0;          // brightness of the moon's face
uniform float glow = 0.5;          // the bright air round it
uniform float stars = 1.0;
uniform float cleared = 0.35;      // the light left in the picture round the moon (its own moon gave its neighbourhood away); 1: it has none
uniform float aurora = 1.0;
uniform vec3 aurora_low = vec3(0.10, 1.0, 0.42);
uniform vec3 aurora_high = vec3(0.42, 0.16, 0.85);
uniform vec2 north = vec2(0.0, -1.0);  // (x, z) towards the pole: the curtains stand there
uniform sampler2D noise_map : filter_linear, repeat_enable; // air_noise.png

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Stars: one in some of the cells of a grid the sky's sphere cuts through: a point about one pixel wide, whatever the picture's size;
// most are only just there, a few are bright. px: a pixel's angle.
vec3 star_field(vec3 d, float cells, float share, float px, float power) {
	vec3 p = d * cells;
	vec3 c = floor(p);
	vec3 h = hash3(c);
	if (h.x > share) return vec3(0.0);
	vec3 s = normalize(c + 0.3 + 0.4 * hash3(c + 17.0));
	float a = length(cross(d, s)); // (the angle)
	float mag = pow(hash3(c + 5.0).y, 12.0);
	float w = px * (0.50 + 0.35 * mag);
	vec3 col = mix(vec3(1.0, 0.84, 0.66), vec3(0.70, 0.84, 1.0), h.y);
	float tw = 0.85 + 0.15 * sin(real_wind.w * (2.0 + 4.0 * h.z) + h.y * 40.0);
	return col * (0.03 + 1.9 * mag) * power * tw * exp(-a * a / (w * w));
}

// The curtains hang along three wandering lines over the ground: how far p (100 km, over the ground) is north of each; w = its place along them.
vec4 to_curtains(vec2 p, float t, float fine) {
	float n = dot(p, north);
	float e = dot(p, vec2(-north.y, north.x));
	vec2 w = textureLod(noise_map, vec2(e * 0.021 + t * 0.0011, n * 0.012 + 0.3), 0.0).rg;
	float fold = 0.55 * sin(e * 0.60 + t * 0.021 + w.r * 4.0) + fine * (0.17 * sin(e * 1.9 - t * 0.05 + w.g * 5.0) + 0.035 * sin(e * 4.6 + t * 0.11 + w.r * 9.0));
	return vec4(n - 0.40 - fold * 0.75, n - 1.35 - fold * 1.05, n - 3.0 - fold * 1.5, e);
}

// the mean of exp(-(s x)^2) where x goes evenly from a to b
float mean_bell(float a, float b, float s) {
	float d = b - a;
	return abs(d) < 0.002 ? exp(-a * a * s * s) : 0.886 / s * (tanh(1.2 * s * b) - tanh(1.2 * s * a)) / d;
}

vec3 northern_lights(vec3 d, int steps) {
	if (d.y < 0.015) return vec3(0.0);
	float t = real_wind.w;
	float inv = 1.0 / (d.y + 0.05); // (the earth is round: at the horizon they are far, not endless)
	// far off, low in the sky, their folds are smaller than a step: they run together there
	float fine = smoothstep(0.05, 0.42, d.y);
	float thin = mix(4.0, 14.0, fine);
	vec3 sum = vec3(0.0);
	float f0 = 0.0;
	vec4 x0 = to_curtains(d.xz * inv, t, fine);
	for (int i = 0; i < steps; i++) {
		float f1 = 1.7 * pow((float(i) + 1.0) / float(steps), 1.5);
		vec4 x1 = to_curtains(d.xz * inv * (1.0 + f1), t, fine);
		for (int k = 0; k < 3; k++) {
			// a thin sheet with a glow round it, summed along the step; its light is that of the height where the ray goes through it
			float c = mean_bell(x0[k], x1[k], thin) + 0.09 * mean_bell(x0[k], x1[k], 2.6);
			if (c < 0.002) continue;
			float dx = x0[k] - x1[k];
			float at = mix(0.5, clamp(x0[k] / (abs(dx) < 1e-4 ? 1e-4 : dx), 0.0, 1.0), smoothstep(0.0, 1.5 / thin, abs(dx)));
			float f = mix(f0, f1, at);
			float e = mix(x0.w, x1.w, at);
			float fk = float(k);
			float life = smoothstep(0.28, 0.80, textureLod(noise_map, vec2(e * 0.031 + fk * 0.37 - t * 0.0016, 0.13 + fk * 0.31 + t * 0.0009), 0.0).r);
			// rays: fine streaks along the field, moving sideways; the brighter, the higher they reach
			float ray = textureLod(noise_map, vec2(e * 0.27 + t * 0.004 + fk * 0.4, 0.71 + fk * 0.13), 1.6 * (1.0 - fine)).g;
			float high = 1.3 + 2.6 * (1.0 - ray);
			float a = smoothstep(0.0, 0.06, f) * exp(-f * high);
			vec3 col = mix(aurora_low, aurora_high, smoothstep(0.18, 0.85, f));
			sum += col * a * c * (0.10 + life) * (0.35 + 1.1 * ray) * (f1 - f0);
		}
		f0 = f1;
		x0 = x1;
	}
	// (along the ray it is as much longer as it is flatter)
	return sum * smoothstep(0.015, 0.14, d.y) * sqrt(inv) * 4.0 * mix(0.55, 1.0, fine);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = max(d.y, 0.0);
	float sd = max(dot(d, sun_dir), 0.0);
	vec3 col = textureLod(sky_map, sky_uv(d), AT_CUBEMAP_PASS ? 4.0 : 1.0).rgb * tint;
	float hz = haze_amount * exp(-h / max(haze_height, 0.001));
	vec3 halo = sun_color * (pow(sd, 5.0) * 0.5 + pow(sd, 60.0) * 1.3 + pow(sd, 700.0) * 4.0 + pow(sd, 9000.0) * 14.0) * glow;
	col *= mix(1.0, cleared, smoothstep(0.80, 0.97, sd));
	if (AT_CUBEMAP_PASS) {
		col = mix(col, haze_col(d), clamp(hz, 0.0, 1.0)) + halo;
		col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), neutral) * energy;
		if (aurora > 0.0) col += northern_lights(d, 9) * aurora;
		col = mix(col, ground, smoothstep(0.01, -0.09, d.y));
	} else {
		float px = max(length(dFdx(d)), length(dFdy(d)));
		vec3 st = star_field(d, 46.0, 0.13, px, 1.0) + star_field(d.zxy, 130.0, 0.07, px, 0.3);
		col = (col + halo) * energy + st * stars * smoothstep(0.02, 0.3, h);
		if (aurora > 0.0) col += northern_lights(d, 32) * aurora;
		vec3 air = haze_col(d) * energy;
		col = mix(col, air, clamp(hz, 0.0, 1.0) * (1.0 - 0.5 * smoothstep(0.0, 0.12, h)));
		col = mix(col, air, smoothstep(0.0, -0.02, d.y));
		// the moon's face, a little larger than life, with its seas
		vec3 sx = normalize(cross(vec3(0.0, 1.0, 0.0), sun_dir));
		vec2 m = vec2(dot(d, sx), dot(d, cross(sun_dir, sx))) / 0.0078;
		float r = length(m);
		if (r < 1.3 && sd > 0.9) {
			float sea = textureLod(noise_map, m * 0.055 + vec2(0.42, 0.2), 0.0).r;
			float face = mix(0.62, 1.0, smoothstep(0.3, 0.6, sea)) * (1.0 - 0.18 * r * r);
			float disc = smoothstep(1.02, 0.96, r);
			col = mix(col, sun_color * moon * face, disc);
		}
	}
	COLOR = col;
}

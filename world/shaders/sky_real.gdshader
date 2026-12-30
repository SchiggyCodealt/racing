// sky_real.gdshader (v8.0)
// ------------------------------------------------------------------
// The sky of a realistic theme (themes.gd "real", world/real/air.gd): a photographed sky (the upper half of a
// Poly Haven HDRI, made by tools/real/sky/make_sky.py: sun at u = 0.5, taken out, light on level ground = 1)
// turned to the theme's sun, with the sun's own disc and glow, haze towards the horizon and, for the weather,
// a veil or a closed layer of cloud over it.
//
// The radiance cubemap pass (ambient light and reflections) has the same sky without the disc and, below the
// horizon, the sunlit ground: that bounced light is what keeps shaded walls from going blue.
//
// (v8.2) sun_disc also fades with the weather (a sun behind falling snow or blowing sand is a pale spot).
//
// The slow drift comes through the global real_air (x = radians turned), not a uniform of the material: a
// changed uniform would bake the radiance again in that frame.
shader_type sky;

#include "res://world/shaders/sky_real.gdshaderinc"

uniform float sun_disc = 60.0;     // brightness of the disc
uniform float sun_glow = 0.25;     // the bright air around it
uniform float overcast = 0.0;      // 0..1: a closed layer of cloud in front of the picture (weather)
uniform vec3 overcast_color = vec3(1.0);

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int k = 0; k < 5; k++) { v += a * noise(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = max(d.y, 0.0);
	float sd = max(dot(d, sun_dir), 0.0);
	vec3 col = textureLod(sky_map, sky_uv(d), AT_CUBEMAP_PASS ? 4.0 : 0.0).rgb * tint;
	if (overcast > 0.0) {
		// low cloud: lighter towards the sun and the horizon, soft lumps
		vec2 p = d.xz / (h + 0.22) * 1.6 + vec2(real_air.x * 9.0, 0.0);
		float n = AT_CUBEMAP_PASS ? 0.5 : fbm(p) * 0.65 + fbm(p * 3.1) * 0.35;
		vec3 oc = overcast_color * (0.78 + 0.44 * n) * (0.85 + 0.3 * pow(sd, 3.0)) * mix(1.12, 0.94, h);
		col = mix(col, oc, smoothstep(0.0, 1.0, overcast * 1.6 - 0.6 * n * (1.0 - overcast)));
	}
	float hz = haze_amount * exp(-h / max(haze_height, 0.001));
	vec3 warm = sun_color * (pow(sd, 8.0) * 0.5 + pow(sd, 120.0) * 1.5) * sun_glow;
	vec3 air = haze_col(d) * (1.0 + (haze_own > 0.5 ? 0.15 : 0.35) * pow(sd, 4.0));
	col = mix(col, air, clamp(hz, 0.0, 1.0)) + warm * (1.0 - overcast);
	if (AT_CUBEMAP_PASS) {
		col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), neutral);
		col = mix(col * energy, ground, smoothstep(0.01, -0.09, d.y));
	} else {
		col = mix(col, air, smoothstep(0.0, -0.02, d.y));
		col *= energy;
		// the disc: 0.53 degrees across, a little darker at the rim, and its close glare
		float a = acos(clamp(sd, 0.0, 1.0));
		float disc = smoothstep(0.0049, 0.0043, a);
		col += sun_color * (disc * sun_disc + sun_disc * 0.012 * exp(-a * 55.0)) * (1.0 - overcast);
	}
	COLOR = col;
}

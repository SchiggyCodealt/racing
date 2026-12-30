// sky_real.gdshaderinc (v8.2): what sky_real.gdshader and sky_night.gdshader share: the photographed sky's place in the picture.
#include "res://world/shaders/sky_haze.gdshaderinc"

uniform sampler2D sky_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float squeeze = 1.0;       // (v8.2) rows closer at the horizon than at the zenith (make_sky.py); 1 = even
uniform vec3 sun_color : source_color = vec3(1.0);
uniform float energy = 0.35;       // brightness of a white thing in the shade
uniform vec3 tint = vec3(1.0);
uniform vec3 haze_color = vec3(0.8, 0.85, 0.95);  // times energy
uniform float haze_own = 0.0;      // (v8.2) 1: the haze takes its colour from the sky itself (haze_toward()), not haze_color
uniform float haze_height = 0.06;  // how far up the haze reaches (sine of the angle)
uniform float haze_amount = 0.5;
uniform vec3 ground = vec3(0.3);   // the sunlit ground below, as light
uniform float neutral = 0.35;      // how much of its blue the sky's light loses (the eye and a camera set to daylight do)

// Where in the picture the sky in direction d is; the picture's sun is at u = 0.5; turning right in it is turning right in the world.
vec2 sky_uv(vec3 d) {
	float u = 0.5 + (atan(sun_dir.x, sun_dir.z) - atan(d.x, d.z) + real_air.x) / TAU;
	float e = 1.0 - acos(clamp(d.y, 0.0, 1.0)) / (0.5 * PI);
	float q = 1.0 - squeeze;
	float t = q < 0.001 ? e : (sqrt(squeeze * squeeze + 4.0 * q * e) - squeeze) / (2.0 * q);
	return vec2(u, clamp(1.0 - t, 0.002, 0.998));
}

vec3 haze_col(vec3 d) {
	return haze_own > 0.5 ? haze_toward(d) : haze_color;
}

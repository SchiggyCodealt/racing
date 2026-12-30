// sky_haze.gdshaderinc (v8.2): the colour of the air far away, in every direction: that of the sky low over the horizon there, blurred
// (data/haze.json, tools/real/sky/make_haze.py). The sky's own haze and the haze over the land (air_veil.gdshaderinc) both take it from here, so
// a far hill fades into the very sky behind it and is never paler than that.
global uniform vec4 real_air;

uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform sampler2D haze_map : filter_linear, repeat_enable, hint_default_black; // columns: round the horizon, sun in the middle; rows: 0..45 degrees up
uniform vec3 haze_tint = vec3(1.0);
uniform vec4 haze_over = vec4(0.95, 1.0, 1.06, 0.0); // the colour under a closed cloud (weather), and how closed it is

vec3 haze_toward(vec3 d) {
	float u = 0.5 + (atan(sun_dir.x, sun_dir.z) - atan(d.x, d.z) + real_air.x) / TAU;
	float v = asin(clamp(d.y, 0.0, 1.0)) / (0.25 * PI);
	return mix(textureLod(haze_map, vec2(u, clamp(v, 0.06, 0.94)), 0.0).rgb * haze_tint, haze_over.rgb, haze_over.a);
}

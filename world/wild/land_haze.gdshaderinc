// land_haze.gdshaderinc (v8.2): what everything beyond the grid shares: it is drawn nearer than it is (land_far.gd), its haze
// counts the true distance.
uniform vec3 haze_color = vec3(0.7, 0.8, 0.9);
uniform vec4 haze = vec4(900.0, 12000.0, 0.6, 0.0); // begin, end, curve, most (Environment.fog_*)
uniform float haze_sun = 0.0;
uniform vec3 sun_to = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_light = vec3(0.0);

vec3 squeeze(vec3 v, vec3 cam) {
	vec3 d = v - cam;
	float l = length(d);
	return l < 3600.0 ? v : cam + d * ((3600.0 + 2200.0 * (1.0 - exp((3600.0 - l) / 2200.0))) / l);
}

// the engine's depth fog at the true distance; to: from the camera, length 1
vec4 haze_at(vec3 to, float far) {
	float f = pow(smoothstep(haze.x, haze.y, far), haze.z) * haze.w;
	return vec4(haze_color + sun_light * pow(max(dot(to, sun_to), 0.0), 8.0) * haze_sun, f);
}

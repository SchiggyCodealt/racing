shader_type spatial;
render_mode unshaded, cull_disabled;
// land_view.gdshader (v8.0): what one sees through the tunnel's openings: the open sea and the sky, infinitely far away
// (by the direction one looks in), whatever really stands outside.
uniform vec3 haze_color : source_color = vec3(0.80, 0.88, 0.94);
uniform vec3 sky_color : source_color = vec3(0.30, 0.55, 0.88);
uniform vec3 sea_color : source_color = vec3(0.05, 0.24, 0.40);
uniform float energy = 1.1;
uniform float haze_near = 380.0;
uniform float haze_far = 3300.0;

varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec3 d = normalize(wp - CAMERA_POSITION_WORLD);
	float up = d.y;
	vec3 sky = mix(haze_color, sky_color, clamp(pow(max(up, 0.0), 0.6) * 1.3, 0.0, 1.0));
	float t = 6.0 / max(-up, 0.0012);
	vec3 sea = mix(sea_color, haze_color, clamp(t / haze_far, 0.0, 0.85));
	ALBEDO = mix(sea, sky, smoothstep(-0.002, 0.002, up)) * energy;
}

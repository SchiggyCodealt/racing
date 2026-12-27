// land_haze.gdshaderinc (v8.0): the air in front of the far hills. The world's own fog would swallow everything beyond
// fog.far; the coast and the mountains keep their outline instead: the same fog near by, thinning out at `haze_top`.
uniform vec3 haze_color : source_color = vec3(0.80, 0.88, 0.94);
uniform float haze_near = 380.0;
uniform float haze_far = 3300.0;
uniform float haze_top = 0.80;

vec4 haze(vec3 world, vec3 cam) {
	float d = distance(world, cam);
	float a = max(d - haze_near, 0.0) / (haze_far - haze_near);
	a = haze_top * (1.0 - exp(-a / haze_top * 1.15));
	a *= mix(1.0, 0.78, clamp(world.y / 420.0, 0.0, 1.0)); // the air is clearer up there
	vec3 c = mix(haze_color, haze_color * vec3(0.72, 0.84, 1.0), clamp(world.y / 500.0, 0.0, 1.0) * 0.55);
	return vec4(c, a);
}

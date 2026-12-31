// town_glow.gdshader (v8.3): small lights seen as a disc of light that always faces the camera: roof lights, lamps, garlands, camera flashes.
// One instance each: its place and size in the transform; COLOR the light (linear) x energy; INSTANCE_CUSTOM: kind (0 steady, 1 slow
// blinking, 2 a camera flash, 3 running lights), phase, least size on the screen, -
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

varying float on;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(at, 1.0);
	on = 1.0;
	if (c.x > 2.5) {
		on = 0.25 + 0.75 * step(0.5, fract(c.y - TIME * 0.7));
	} else if (c.x > 1.5) {
		float t = TIME * 1.1 + c.y * 97.0;
		float k = floor(t);
		float h = fract(sin(k * 12.9898 + c.y * 78.233) * 43758.5453);
		on = step(0.86, h) * (1.0 - smoothstep(0.02, 0.12, fract(t)));
	} else if (c.x > 0.5) {
		on = smoothstep(0.15, 0.4, 0.5 + 0.5 * sin(TIME * 2.2 + c.y * 6.283));
	}
	float far = -v.z;
	size = max(size, far * c.z);
	v.xy += VERTEX.xy * size;
	v.z += min(size * 0.6, 0.8);
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float a = exp(-r * r * 16.0) + 0.22 * exp(-r * 4.5) * (1.0 - smoothstep(0.7, 1.0, r));
	ALBEDO = COLOR.rgb * a * on;
	ALPHA = 1.0;
}

// village_flame.gdshader (v8.2): the flames of a camp fire: a few tongues that lick and break off.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
uniform float far = 260.0;
varying float v_k;
varying float v_f;

void vertex() {
	float k = UV2.x;
	vec3 p = MODEL_MATRIX[3].xyz + vec3(sin(k * 31.0) * 0.16, 0.0, cos(k * 47.0) * 0.16);
	vec3 v = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	float t = TIME * (5.0 + k * 3.0) + INSTANCE_CUSTOM.x * 50.0 + k * 20.0;
	float tall = 0.75 + 0.3 * sin(t) + 0.15 * sin(t * 2.3);
	vec2 q = vec2(VERTEX.x * 0.20, (VERTEX.y * 0.5 + 0.5) * tall);
	q.x += sin(t * 1.3 + VERTEX.y * 2.0) * 0.06 * (VERTEX.y + 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	v += vec3(1.0, 0.0, 0.0) * q.x + up * q.y;
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	v_k = k;
	v_f = 1.0 - smoothstep(far * 0.6, far, length(v));
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 - 1.0, UV.y);
	float w = sqrt(clamp(q.y * 6.0, 0.0, 1.0)) * (1.0 - q.y) * 1.25;
	float a = 1.0 - smoothstep(w * 0.2, max(w, 0.01), abs(q.x));
	vec3 c = mix(vec3(1.6, 0.95, 0.35), vec3(1.3, 0.28, 0.04), clamp(q.y * 1.3 + abs(q.x) * 0.5, 0.0, 1.0));
	ALBEDO = c * a * v_f * 0.8;
	ALPHA = 1.0;
}

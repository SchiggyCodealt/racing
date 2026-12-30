// skid_loose.gdshader (v8.2): the tracks tyres press into loose ground (car_effects.gd SkidMarks on tracks with land of their own), in place of
// skid.gdshader's flat marks: lit, with the tread's print, the trough's sides and the ridge pushed up beside it. The instance is packed as
// there; its colour holds the metres along the track at the piece's old and new end (r, g) and the half width (b).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform vec3 color : source_color = vec3(0.051);
uniform vec3 color_1 : source_color = vec3(0.29, 0.208, 0.141);
uniform vec3 color_2 : source_color = vec3(0.553, 0.612, 0.682);
varying float v_alpha;
varying vec3 v_color;
varying float v_loose;
varying vec2 v_at;     // across -1..1, metres along
varying vec3 v_side;
varying vec3 v_up;

void vertex() {
	int k = int(VERTEX.x + 0.5);
	vec3 p = k == 0 ? MODEL_MATRIX[0].xyz : k == 1 ? MODEL_MATRIX[1].xyz : k == 2 ? MODEL_MATRIX[2].xyz : MODEL_MATRIX[3].xyz;
	v_alpha = k < 2 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y;
	float w1 = clamp(INSTANCE_CUSTOM.z, 0.0, 1.0);
	float w2 = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);
	v_loose = clamp(w1 + w2, 0.0, 1.0);
	v_color = color * max(0.0, 1.0 - w1 - w2) + color_1 * w1 + color_2 * w2;
	v_at = vec2(k == 0 || k == 3 ? 1.0 : -1.0, k < 2 ? COLOR.r : COLOR.g);
	vec3 side = normalize(MODEL_MATRIX[0].xyz - MODEL_MATRIX[1].xyz + vec3(1e-4, 0.0, 0.0));
	vec3 go = MODEL_MATRIX[3].xyz - MODEL_MATRIX[0].xyz + vec3(0.0, 0.0, 1e-4);
	v_side = mat3(VIEW_MATRIX) * side;
	vec3 up = normalize(cross(side, go));
	v_up = mat3(VIEW_MATRIX) * (up.y < 0.0 ? -up : up);
	vec4 mv = VIEW_MATRIX * vec4(p, 1.0);
	mv.xyz += normalize(-mv.xyz) * 0.04;
	VERTEX = mv.xyz;
	NORMAL = v_up;
}

void fragment() {
	float x = v_at.x;
	float ax = abs(x);
	float far = smoothstep(18.0, 45.0, length(VERTEX));
	// the tread: slanted blocks in two rows, too fine to see further off
	float t = v_at.y * 9.0 + ax * 1.6;
	float block = smoothstep(0.15, 0.35, abs(fract(t) - 0.5) * 2.0 - 0.1) * smoothstep(0.05, 0.16, ax);
	block = mix(block, 0.7, far);
	float trough = 1.0 - smoothstep(0.55, 0.78, ax);
	float ridge = smoothstep(0.62, 0.8, ax) * (1.0 - smoothstep(0.86, 1.0, ax));
	// the slope of its cross section: down into the trough, up and over the ridge
	float tilt = sign(x) * (-0.55 * smoothstep(0.45, 0.62, ax) * (1.0 - smoothstep(0.68, 0.8, ax)) + 0.5 * smoothstep(0.8, 0.88, ax));
	NORMAL = normalize(v_up + v_side * tilt * v_loose);
	vec3 c = v_color * mix(1.0, mix(1.18, 0.86, block), v_loose);
	ALBEDO = mix(c, v_color * 1.35, ridge * v_loose);
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	float rough_edge = mix(1.0 - smoothstep(0.8, 1.0, ax), trough * mix(0.72, 1.0, block) + ridge * 0.35, v_loose);
	ALPHA = v_alpha * rough_edge;
}

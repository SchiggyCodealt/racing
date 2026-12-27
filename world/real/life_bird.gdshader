// life_bird.gdshader (v8.0)
// ------------------------------------------------------------------
// Gulls and pigeons (world/real/life_moving.gd). INSTANCE_CUSTOM: x 0 gull, 1 pigeon; y > 0 radius of the round a gull flies about
// its instance's origin, w its speed (< 0: the other way round); w = 0: it sits, looks about and pecks; pigeons fly up from the car.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec3 focus = vec3(0.0, -1000.0, 0.0);
uniform vec3 trail = vec3(0.0, -1000.0, 0.0);

varying flat float v_pigeon;

mat3 about_y(float a) {
	return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
}

void vertex() {
	vec4 id = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float t = TIME + id.z * 100.0;
	v_pigeon = id.x;
	if (id.w != 0.0) {
		// glides, and beats its wings now and then
		float beat = smoothstep(-0.1, 0.5, sin(t * 0.37 + id.z * 20.0));
		float w = abs(p.x);
		float flap = sin(t * 11.0) * beat;
		p.y += w * (0.12 + 0.62 * flap) + max(w - 0.3, 0.0) * (-0.35 - 0.5 * flap + 0.9 * cos(t * 11.0) * beat * 0.5);
		p.x *= 1.0 - 0.18 * abs(flap);
		float a = t * id.w / max(id.y, 4.0) + id.z * 40.0;
		float r = id.y * (0.85 + 0.15 * sin(t * 0.21));
		float s = sign(id.w);
		// (rolled into the round, the nose along it)
		float roll = 0.42 * s;
		p = vec3(p.x * cos(roll) - p.y * sin(roll), p.x * sin(roll) + p.y * cos(roll), p.z);
		mat3 m = about_y(-a + (s > 0.0 ? PI : 0.0));
		p = m * p + vec3(cos(a) * r, 2.5 * sin(t * 0.31) + 1.2 * sin(t * 0.83), sin(a) * r) ;
		n = m * n;
	} else {
		float look = sin(t * 0.7) * step(0.3, sin(t * 0.23));
		float head = smoothstep(-0.10, -0.2, p.z);
		p.x += head * look * 0.03;
		if (id.x > 0.5) {
			float peck = smoothstep(0.3, 0.9, sin(t * 2.3) * sin(t * 0.41 + 2.0));
			p.y -= head * peck * 0.16;
			float a = 0.7 * sin(t * 0.35) + 0.4 * sin(t * 0.9);
			p = about_y(a) * p + vec3(sin(t * 0.13 + id.z * 30.0), 0.0, cos(t * 0.11 + id.z * 50.0)) * 0.9;
			// up and away when a car comes, back a moment later
			float near = min(distance(at, focus), distance(at, trail));
			float up = 1.0 - smoothstep(9.0 + 12.0 * id.z, 26.0 + 14.0 * id.z, near);
			p += vec3(sin(id.z * 90.0) * 7.0, (4.0 + 6.0 * id.z), cos(id.z * 90.0) * 7.0) * up + vec3(0.0, sin(t * 16.0) * 0.06 * up, 0.0);
			p.x += abs(VERTEX.x) > 0.03 ? sign(VERTEX.x) * up * 0.12 * (1.0 + sin(t * 24.0)) : 0.0;
		}
	}
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (v_pigeon > 0.5) {
		c = c.r > c.b * 2.0 ? vec3(0.35, 0.10, 0.10) : mix(vec3(0.10, 0.115, 0.14), vec3(0.26, 0.28, 0.32), step(c.g, 0.7) * step(0.1, c.g));
	}
	ALBEDO = c;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.85;
	BACKLIGHT = c * 0.25;
}

// life_birds.gdshader (v8.2)
// ------------------------------------------------------------------
// Birds of the wild tracks (world/wild/life_moves.gd), with Monaco's gull as their body. INSTANCE_CUSTOM: x kind (KINDS there: 0 crow,
// 1 vulture, 2 eagle, 3 goose, 4 egret, 5 gull), y radius of its round (0: it sits and walks about, and flies up from a car), z its own number 0..1
// (geese: their place in the wedge), w speed in m/s (< 0: the other way round).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec4 cars[6];
uniform int near_cars = 0;
uniform vec3 far_away = vec3(0.0);

varying flat int v_kind;
varying float v_wing;

mat3 about_y(float a) {
	return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
}

void vertex() {
	vec4 id = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float t = TIME + id.z * 100.0;
	v_kind = int(id.x + 0.5);
	float x = abs(p.x);
	v_wing = x;
	if (id.y > 0.0) {
		// how fast it beats its wings, how much of the time, how far, how broad the wings are
		vec4 way = v_kind == 0 ? vec4(17.0, 0.75, 0.75, 1.25) : v_kind == 1 ? vec4(5.0, 0.10, 0.45, 1.75) : v_kind == 2 ? vec4(6.0, 0.15, 0.45, 1.6)
				: v_kind == 3 ? vec4(12.0, 1.0, 0.55, 0.9) : v_kind == 4 ? vec4(7.5, 0.95, 0.75, 1.35) : vec4(11.0, 0.45, 0.65, 1.0);
		bool wing = x > 0.045;
		if (wing) { p.z = (p.z - 0.02) * way.w + 0.02; }
		if (v_kind == 3 || v_kind == 4) {
			// the long neck, the legs
			p.z -= smoothstep(-0.12, -0.25, p.z) * (v_kind == 3 ? 0.30 : 0.12);
			p.z += v_kind == 4 ? smoothstep(0.15, 0.3, p.z) * 0.25 : 0.0;
		}
		float beat = way.y >= 1.0 ? 1.0 : smoothstep(1.0 - 2.0 * way.y, 1.4 - 2.0 * way.y, sin(t * 0.37 + id.z * 20.0));
		float flap = sin(t * way.x) * beat;
		float hold = v_kind == 1 ? 0.28 : 0.12;
		p.y += x * (hold + way.z * flap) + max(x - 0.3, 0.0) * (-0.35 - 0.5 * flap + 0.45 * cos(t * way.x) * beat);
		p.x *= 1.0 - 0.18 * abs(flap);
		float a = TIME * id.w / id.y;
		float r = id.y;
		vec3 up = vec3(0.0);
		if (v_kind == 3) {
			// the wedge
			float k = floor(id.z * 32.0 + 0.5);
			float arm = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
			float row = floor((k + 1.0) * 0.5);
			a -= sign(id.w) * row * 1.7 / id.y;
			r += arm * row * 1.35 + 0.2 * sin(t * 0.7);
			up.y = 0.25 * sin(t * 0.5) + row * 0.15;
		} else {
			a += id.z * 40.0;
			r *= 0.85 + 0.15 * sin(t * 0.21);
			up.y = (v_kind == 0 ? 1.6 : 2.6) * sin(t * 0.31) + 1.2 * sin(t * 0.83);
		}
		float s = sign(id.w);
		float roll = (v_kind == 3 ? 0.05 : 0.36) * s;
		p = vec3(p.x * cos(roll) - p.y * sin(roll), p.x * sin(roll) + p.y * cos(roll), p.z);
		mat3 m = about_y(-a + (s > 0.0 ? PI : 0.0));
		float big = length(MODEL_MATRIX[1].xyz);
		p = m * p + (vec3(cos(a) * r, 0.0, sin(a) * r) + up) / big;
		n = m * n;
	} else {
		float look = sin(t * 0.7) * step(0.3, sin(t * 0.23));
		float head = smoothstep(-0.10, -0.2, p.z);
		p.x += head * look * 0.03;
		float peck = smoothstep(0.3, 0.9, sin(t * 2.3) * sin(t * 0.41 + 2.0));
		p.y -= head * peck * 0.14;
		float a = 0.7 * sin(t * 0.35) + 0.4 * sin(t * 0.9);
		p = about_y(a) * p;
		// up and away when a car comes, back a while later
		float near = 1000.0;
		for (int i = 0; i < near_cars; i++) { near = min(near, distance(at, cars[i].xyz)); }
		float up = 1.0 - smoothstep(10.0 + 14.0 * id.z, 40.0 + 25.0 * id.z, near);
		float big = length(MODEL_MATRIX[1].xyz);
		p += vec3(sin(id.z * 90.0) * 9.0, 5.0 + 9.0 * id.z, cos(id.z * 90.0) * 9.0) * up / big + vec3(0.0, sin(t * 16.0) * 0.06 * up, 0.0);
		p.x += abs(VERTEX.x) > 0.03 ? sign(VERTEX.x) * up * 0.32 * (1.0 + 0.3 * sin(t * 18.0)) : 0.0;
	}
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	vec3 c = COLOR.rgb;
	bool beak = c.r > c.b * 2.0;
	if (v_kind == 0) { c = beak ? vec3(0.03) : vec3(0.018, 0.019, 0.024); }
	else if (v_kind == 1) { c = beak ? vec3(0.30, 0.16, 0.12) : mix(vec3(0.045, 0.032, 0.024), vec3(0.13, 0.10, 0.08), step(0.33, v_wing)); }
	else if (v_kind == 2) { c = beak ? vec3(0.45, 0.30, 0.05) : mix(vec3(0.11, 0.065, 0.032), vec3(0.055, 0.035, 0.02), step(0.40, v_wing)); }
	else if (v_kind == 3) { c = beak ? vec3(0.5, 0.2, 0.05) : mix(vec3(0.24, 0.21, 0.18), vec3(0.09, 0.08, 0.075), step(0.45, v_wing)); }
	else if (v_kind == 4) { c = beak ? vec3(0.6, 0.4, 0.05) : vec3(0.88, 0.88, 0.85); }
	ALBEDO = c;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.85;
	BACKLIGHT = c * 0.25;
}

// clods.gdshader (v8.2)
// ------------------------------------------------------------------
// Stones, clods of earth and mud and lumps of snow thrown up by the wheels (car_effects.gd Clods): small solid lumps, one MultiMesh
// instance each, that fly, fall, bounce once and lie there until they are gone. As in loose.gdshaderinc nothing is simulated:
//   transform  x: speed at the start;  y: (time of birth, life, size);  z: (axis of its spin, turns a second);  origin
//   colour     rgb, a = how wet it is;  custom.x: the ground's height there;  custom.y: how much of its speed the bounce keeps
shader_type spatial;
render_mode cull_back, skip_vertex_transform, diffuse_lambert, specular_schlick_ggx;

uniform float now = 0.0;
varying flat vec4 v_color;

const float G = 9.8;

mat3 turn(vec3 ax, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	return mat3(vec3(t * ax.x * ax.x + c, t * ax.x * ax.y + s * ax.z, t * ax.x * ax.z - s * ax.y),
		vec3(t * ax.x * ax.y - s * ax.z, t * ax.y * ax.y + c, t * ax.y * ax.z + s * ax.x),
		vec3(t * ax.x * ax.z + s * ax.y, t * ax.y * ax.z - s * ax.x, t * ax.z * ax.z + c));
}

void vertex() {
	vec3 go = MODEL_MATRIX[0].xyz;
	vec3 a = MODEL_MATRIX[1].xyz;
	vec3 z = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	float age = now - a.x;
	if (age < 0.0 || age >= a.y) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float h = max(at.y - INSTANCE_CUSTOM.x, 0.0);
		float down = (go.y + sqrt(go.y * go.y + 2.0 * G * h)) / G; // (when it comes down)
		float t1 = min(age, down);
		vec3 p = at + go * t1 - vec3(0.0, 0.5 * G * t1 * t1, 0.0);
		float spin = t1;
		if (age > down) {
			float keep = INSTANCE_CUSTOM.y;
			vec3 g2 = vec3(go.x * keep, (G * down - go.y) * keep * 0.7, go.z * keep);
			float t2 = min(age - down, 2.0 * g2.y / G);
			p += g2 * t2 - vec3(0.0, 0.5 * G * t2 * t2, 0.0);
			spin += t2;
		}
		float rate = length(z);
		mat3 r = turn(z / max(rate, 0.001), rate * spin);
		float size = a.z * smoothstep(1.0, 0.85, age / a.y);
		VERTEX = (VIEW_MATRIX * vec4(p + r * VERTEX * size, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0); // (written in one case, it has to be in the other)
		NORMAL = normalize(mat3(VIEW_MATRIX) * (r * NORMAL));
		v_color = COLOR;
	}
}

void fragment() {
	ALBEDO = v_color.rgb;
	ROUGHNESS = mix(0.95, 0.35, v_color.a);
	SPECULAR = 0.35;
}

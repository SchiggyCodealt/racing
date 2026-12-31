// town_traffic_glow.gdshader (v8.3): the halos of the traffic's lamps and the light they throw on the road. VERTEX: where on the car,
// UV: the corner (-1..1), UV2.x: 0 head lamp, 1 tail lamp, 2 the light on the road ahead, 3 the red behind.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "town_path.gdshaderinc"

varying float kind;
varying float power;

void vertex() {
	mat3 f;
	float there;
	kind = UV2.x;
	vec3 v = VERTEX;
	if (kind > 1.5) {
		vec2 half_ = kind < 2.5 ? vec2(2.6, 9.0) : vec2(1.8, 3.0);
		v += vec3(UV.x * half_.x, 0.0, UV.y * half_.y);
		VERTEX = along(INSTANCE_CUSTOM, v, f, there);
		power = there;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
	} else {
		vec3 w = along(INSTANCE_CUSTOM, v, f, there);
		vec4 e = VIEW_MATRIX * vec4(w, 1.0);
		vec3 to = normalize(CAMERA_POSITION_WORLD - w);
		float seen = dot(to, f[2]) * (kind < 0.5 ? 1.0 : -1.0);
		power = there * (kind < 0.5 ? smoothstep(-0.05, 0.6, seen) : smoothstep(-0.1, 0.35, seen));
		float size = (kind < 0.5 ? 0.75 + 1.3 * smoothstep(0.75, 1.0, seen) : 0.55);
		size = max(size, -e.z * (kind < 0.5 ? 0.0042 : 0.0030));
		e.xy += UV * size;
		e.z += 0.5;
		POSITION = PROJECTION_MATRIX * e;
	}
	if (there < 0.5) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float r = length(UV);
	float a = exp(-r * r * 15.0) + 0.16 * exp(-r * 4.0) * (1.0 - smoothstep(0.7, 1.0, r));
	vec3 c = vec3(1.0, 0.93, 0.8) * 2.6;
	if (kind > 2.5) {
		a = (1.0 - smoothstep(0.0, 1.0, r)) * 0.05;
		c = vec3(1.0, 0.05, 0.02);
	} else if (kind > 1.5) {
		a = (1.0 - smoothstep(0.1, 1.0, r)) * 0.10;
		c = vec3(1.0, 0.9, 0.72);
	} else if (kind > 0.5) {
		c = vec3(1.0, 0.05, 0.02) * 1.7;
	}
	ALBEDO = c * a * power;
}

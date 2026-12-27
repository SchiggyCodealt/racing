// rain.gdshader (v8.0)
// ------------------------------------------------------------------
// Rain streaks and snowflakes near the camera (world/real/air.gd): each quad has a place in a box round the
// camera (VERTEX = 0..1 in it) that falls and wraps round, so the box can move with the camera while the drops
// stay in the world. Streaks lie along the drop's way as seen from the camera; flakes face it and sway.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, unshaded;

global uniform vec4 real_wind;
global uniform vec4 real_air;

uniform float snow = 0.0;
uniform float amount = 0.7;
uniform float share = 1.0;
uniform vec3 box = vec3(26.0, 16.0, 26.0);

varying float v_a;

void vertex() {
	vec3 seed = VERTEX;
	float t = real_wind.w;
	vec3 vel = mix(vec3(real_wind.x * real_wind.z * 1.6, -9.0 - 2.0 * UV2.x, real_wind.y * real_wind.z * 1.6),
			vec3(real_wind.x * real_wind.z * 1.5, -1.1 - 0.6 * UV2.x, real_wind.y * real_wind.z * 1.5), snow);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = seed * box + vel * t;
	p.xz += snow * 0.35 * vec2(sin(t * 1.3 + UV2.x * 40.0), cos(t * 1.1 + UV2.y * 40.0));
	p = mod(p - cam, box) - 0.5 * box;   // round the camera
	vec3 w = cam + p;
	vec3 to_cam = normalize(-p + vec3(0.0, 0.0001, 0.0));
	if (snow > 0.5) {
		float s = 0.012 + 0.016 * UV2.y;
		w += (INV_VIEW_MATRIX[0].xyz * (UV.x - 0.5) + INV_VIEW_MATRIX[1].xyz * (UV.y - 0.5)) * 2.0 * s;
	} else {
		vec3 dir = normalize(vel);
		vec3 side = normalize(cross(dir, to_cam));
		w += dir * (UV.y - 0.5) * (0.35 + 0.35 * UV2.y) + side * (UV.x - 0.5) * 0.006;
	}
	float r = length(p) / (0.5 * min(box.x, box.y * 1.5));
	v_a = smoothstep(1.0, 0.6, r) * smoothstep(0.06, 0.2, r) * (UV2.x * 0.6 + 0.4) * step(UV2.y, amount * share * 1.2)
			* (1.0 - smoothstep(1.15, 1.5, real_air.w)); // (none in a tunnel)
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float m = snow > 0.5 ? smoothstep(1.0, 0.35, length(q)) : (1.0 - q.x * q.x) * smoothstep(1.0, 0.3, abs(q.y));
	ALBEDO = mix(vec3(0.62, 0.66, 0.7), vec3(0.85, 0.88, 0.92), snow);
	ALPHA = m * v_a * mix(0.22, 0.9, snow);
}

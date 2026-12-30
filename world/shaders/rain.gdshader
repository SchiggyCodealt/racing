// rain.gdshader (v8.0, leaves v8.2)
// ------------------------------------------------------------------
// Rain streaks, snowflakes and falling leaves near the camera (world/real/air.gd): each quad has a place in a box round the
// camera (VERTEX = 0..1 in it) that falls and wraps round, so the box can move with the camera while the drops
// stay in the world. (v8.2) A drop is seen as the way it goes past the camera while the shutter is open: thin, faint, leaning with the wind
// and with the car's own speed (cam_vel); flakes get longer the same way. No streak is drawn thinner than a pixel: it gets fainter instead.
// Leaves tumble. None in a tunnel, and none inside the car when the camera sits there.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled, fog_disabled, unshaded;

global uniform vec4 real_wind;
global uniform vec4 real_air;

uniform int kind = 0;           // 0 rain, 1 snow, 2 leaves
uniform float amount = 0.7;
uniform float share = 1.0;
uniform float inside = 0.0;     // 1: the camera is in the cockpit
uniform vec3 light = vec3(0.8); // on a white thing in the open
uniform vec3 box = vec3(26.0, 16.0, 26.0);
uniform vec3 cam_vel = vec3(0.0); // m/s, the camera's

varying float v_a;
varying vec3 v_tone;

const float SHUTTER = 0.018;    // s

void vertex() {
	vec3 seed = VERTEX;
	float t = real_wind.w;
	vec2 wind = real_wind.xy * real_wind.z;
	vec3 vel = vec3(wind.x * 2.4, -8.0 - 2.5 * UV2.x, wind.y * 2.4);
	if (kind == 1) vel = vec3(wind.x * 1.7, -1.1 - 0.6 * UV2.x, wind.y * 1.7);
	if (kind == 2) vel = vec3(wind.x * 1.5, -0.8 - 0.7 * UV2.x, wind.y * 1.5);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = seed * box + vel * t;
	if (kind == 1) p.xz += 0.35 * vec2(sin(t * 1.3 + UV2.x * 40.0), cos(t * 1.1 + UV2.y * 40.0));
	if (kind == 2) p.xz += (0.5 + 0.6 * UV2.y) * vec2(sin(t * 1.1 + UV2.x * 40.0), cos(t * 0.9 + UV2.y * 40.0));
	p = mod(p - cam, box) - 0.5 * box;   // round the camera
	float far = length(p);
	vec3 w = cam + p;
	vec3 to_cam = normalize(-p + vec3(0.0, 0.0001, 0.0));
	v_tone = vec3(1.0);
	float faint = 1.0;
	if (kind < 2) {
		float px = far * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y); // m a pixel is wide there
		vec3 past = vel - cam_vel;
		float speed = length(past);
		vec3 dir = past / max(speed, 0.01);
		vec3 side = normalize(cross(dir, to_cam) + vec3(1e-5, 0.0, 0.0));
		vec3 along = normalize(cross(to_cam, side));                       // (its way as seen: never shorter than the drop is wide)
		float size = kind == 0 ? 0.0022 + 0.0016 * UV2.y : 0.0075 + 0.013 * UV2.y * UV2.y;
		float wide = max(size, px * 0.75);
		float way = min(speed * SHUTTER, kind == 0 ? 0.85 : 0.45);
		w += side * (UV.x - 0.5) * 2.0 * wide + along * (UV.y - 0.5) * 2.0 * wide + dir * (UV.y - 0.5) * way;
		faint = size / wide;
		// spread over its way (less than it really would: the eye keeps the drop)
		faint *= kind == 0 ? 1.0 / (1.0 + way * 0.8) : pow(size * 2.0 / (size * 2.0 + way), 0.45);
	} else {
		// a leaf turns over as it comes down
		float a = t * (2.0 + 2.5 * UV2.x) + UV2.y * 50.0;
		float b = t * 1.3 + UV2.x * 50.0;
		vec3 ax = vec3(cos(b), 0.35 * sin(a * 0.7), sin(b));
		vec3 up = normalize(cross(ax, vec3(sin(a), cos(a), 0.3)));
		float s = 0.05 + 0.045 * UV2.x;
		w += (normalize(ax) * (UV.x - 0.5) * 0.8 + up * (UV.y - 0.5)) * s * 2.0;
		vec3 n = normalize(cross(ax, up));
		// beech, maple, birch: yellow, orange, russet
		v_tone = UV2.y < 0.4 ? vec3(0.62, 0.36, 0.045) : UV2.y < 0.75 ? vec3(0.48, 0.17, 0.03) : vec3(0.30, 0.10, 0.035);
		v_tone *= 0.7 + 0.8 * abs(n.y);
	}
	float r = far / (0.5 * min(box.x, box.y * 1.5));
	// nothing right before the lens, nor in the car with the driver
	float near = mix(smoothstep(0.9, 2.6, far), smoothstep(3.2, 4.6, far), inside);
	v_a = (1.0 - smoothstep(0.6, 1.0, r)) * near * faint * (kind == 2 ? 1.0 : UV2.x * 0.6 + 0.4) * step(kind == 2 ? fract(UV2.y * 7.0) : fract(UV2.y * 13.0), amount * share * 1.2)
			* (1.0 - smoothstep(1.15, 1.5, real_air.w)); // (none in a tunnel)
	POSITION = v_a <= 0.0 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = clamp(UV * 2.0 - 1.0, -1.0, 1.0); // (at the rim of a thin quad the samples lie outside it)
	if (kind == 2) {
		// a pointed oval with a stalk
		float y = q.y * 0.5 + 0.5;
		float wide = 0.75 * sin(pow(y, 0.8) * PI) + 0.05;
		float m = 1.0 - smoothstep(wide - 0.12, wide, abs(q.x));
		if (m * v_a < 0.3) discard;
		ALBEDO = v_tone * light * (0.85 + 0.3 * (1.0 - smoothstep(0.0, 0.1, abs(q.x))));
		ALPHA = v_a;
	} else {
		float m = (1.0 - q.x * q.x) * (1.0 - smoothstep(0.3, 1.0, abs(q.y)));
		// a drop shows the sky, upside down: a little lighter than what stands behind it, never dark
		ALBEDO = light * (kind == 1 ? vec3(0.92, 0.95, 1.0) : vec3(0.86, 0.92, 0.97));
		ALPHA = clamp(m * v_a * (kind == 1 ? 0.95 : 0.46), 0.0, 1.0);
	}
}

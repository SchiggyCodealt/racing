shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
// land_town.gdshader (v8.3): houses, blocks and towers far away (land_town.gd): painted walls, tiled roofs, windows that turn into their
// mean colour where they get too small to see, some of them lit. INSTANCE_CUSTOM: seed, tint, kind (0 house, 1 church, 2 block, 3 tower).
#include "res://world/wild/land_haze.gdshaderinc"

uniform vec3 paint[6];     // four walls, two roofs (linear)
uniform float lit = 0.0;   // share of the windows with light in them
uniform float glow = 1.0;  // how bright they are

varying vec3 at;     // m on the building
varying vec3 wn;
varying vec3 true_to;
varying flat vec4 who;
varying float part;
varying flat vec3 size;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

vec3 lamp_far(float h) {
	h = fract(h);
	return h < 0.5 ? vec3(1.0, 0.66, 0.33) : h < 0.8 ? vec3(1.0, 0.88, 0.66) : vec3(0.70, 0.86, 1.0);
}

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = CUSTOM0.xyz * size;
	part = CUSTOM0.w;
	who = INSTANCE_CUSTOM;
	wn = NORMAL;
	true_to = VERTEX - CAMERA_POSITION_WORLD;
	VERTEX = squeeze(VERTEX, CAMERA_POSITION_WORLD);
}

void fragment() {
	float far = length(true_to);
	vec3 to = true_to / far;
	bool tower = who.z > 2.5;
	vec3 wall = mix(paint[int(who.x * 3.99)], paint[int(who.y * 3.99)], 0.35) * (0.82 + 0.36 * fract(who.x * 7.3));
	vec3 a = wall;
	vec3 light_ = vec3(0.0);
	float rough = 0.9;
	if (part > 0.5) {
		a = paint[4 + int(who.y * 1.99)] * (0.8 + 0.4 * fract(who.y * 5.1));
	} else {
		float x = abs(dot(wn, normalize(vec3(MODEL_MATRIX[0].x, 0.0, MODEL_MATRIX[0].z)))) > 0.7 ? at.z : at.x;
		vec2 step_ = tower ? vec2(1.7, 3.5) : vec2(2.9, 3.1);
		vec2 u = vec2(x + 500.0 * step_.x, at.y - (tower ? 0.4 : 0.6)) / step_;
		vec2 c = floor(u);
		vec2 f = u - c;
		vec2 px = vec2(length(vec2(dFdx(u.x), dFdy(u.x))), length(vec2(dFdx(u.y), dFdy(u.y))));
		vec2 half_ = tower ? vec2(0.43, 0.36) : vec2(0.20, 0.24);
		vec2 s = max(px * 0.6, 0.02);
		vec2 w = smoothstep(half_ + s, half_ - s, abs(f - 0.5));
		float mean = 4.0 * half_.x * half_.y;
		float fine = 1.0 - smoothstep(0.45, 1.1, max(px.x, px.y));
		float win = mix(mean, w.x * w.y, fine) * step(0.0, at.y);
		a = mix(a, vec3(0.035, 0.045, 0.055), win * 0.85);
		rough = mix(rough, 0.25, win * 0.6);
		// the light in them: rooms, sometimes a whole floor
		float face = floor(dot(wn, vec3(3.1, 0.0, 5.7)) + 9.0);
		float on = step(1.0 - lit * (tower ? 0.9 : 1.0), hash(vec3(c, who.x * 91.0 + face)));
		on = max(on, tower ? step(0.90, hash(vec3(c.y, who.x * 57.0, 3.0))) * step(0.12, hash(vec3(c, 4.0 + who.x))) : 0.0);
		float h = hash(vec3(c * 1.7, who.y * 31.0));
		vec3 lamp = h < 0.55 ? vec3(1.0, 0.66, 0.33) : h < 0.85 ? vec3(1.0, 0.86, 0.62) : vec3(0.72, 0.86, 1.0);
		// further off: groups of windows as large as a pixel, few of them bright, so it goes on glittering
		float group = exp2(max(ceil(log2(max(px.x, px.y) * 1.6)), 0.0));
		float g = hash(vec3(floor(c / group), who.x * 13.0 + face));
		vec3 some = (g > 0.75 ? lamp_far(who.y * 3.7 + g * 9.0) : vec3(1.0, 0.70, 0.40)) * lit * mean * (0.035 + 5.0 * pow(g, 10.0));
		light_ = lit > 0.0 ? mix(some, lamp * on * w.x * w.y * (0.35 + 0.9 * fract(h * 17.0)), fine) : vec3(0.0);
		if (lit > 0.3) {
			// street light on the lowest floors; a lit crown and a red lamp on some towers
			light_ += wall * vec3(1.0, 0.62, 0.32) * 0.20 * exp(-max(at.y - 2.0, 0.0) / 6.0);
			a *= 0.4; // (what light there is comes from below, not from the sky)
			if (tower && size.y > 70.0) {
				float top = size.y - at.y;
				vec3 neon = who.y < 0.3 ? vec3(0.25, 0.55, 1.0) : who.y < 0.55 ? vec3(1.0, 0.85, 0.6) : who.y < 0.7 ? vec3(1.0, 0.2, 0.25) : vec3(0.0);
				light_ += neon * smoothstep(5.0, 3.5, top) * smoothstep(1.0, 1.8, top) * 0.8 * min(0.7 / max(px.y, 0.01), 1.0);
			}
		}
	}
	ALBEDO = a;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	EMISSION = light_ * glow;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec4 haze_ = haze_at(to, far);
	haze_.a *= mix(1.0, 0.75, clamp(dot(light_, vec3(1.0)), 0.0, 1.0)); // lamps shine through the haze
	FOG = haze_;
}

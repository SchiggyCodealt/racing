// life_people.gdshaderinc (v8.0)
// ------------------------------------------------------------------
// What all pictures of a person have in common (life_people, life_people_far, life_flag): who it is, how it moves.
//   INSTANCE_CUSTOM (whole numbers up to 2047): x = top's colour + 64 * the bottoms', y = hat's colour + 16 * hair + 256 * skin,
//     z = clip at rest + 32 * clip when a car comes by + 1024 * sunglasses, w = phase (0..31) + 32 * look
//   bones: a row for each look, clip and frame; 3 texels a bone (tools/real/life/bake.py), all clips are loops
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform int clips = 17;       // how many clips a look has
uniform float seconds[24];
uniform vec3 focus;           // where everybody looks: the car (life_crowd.gd)
uniform vec3 trail;           // the same a moment ago: the cheering lasts a little
uniform float rush = 0.0;     // 0..1: how fast it goes by
uniform float from = 0.0;     // m: this level of detail is shown between these two
uniform float to = 0.0;
uniform float fade = 2.0;

const int FRAMES = 16;
const int HAND = 12;
const int FILM_SIT = 6;
const int FILM_STAND = 14;
const int WALK = 17;          // (v8.2) goes to and fro, WAY m along its -z
const float WAY = 12.0;
// (v8.2) The cars near the camera (world/wild/life_cars.gd): people step out of their way. 0 where cars stay behind walls.
uniform int near_cars = 0;
uniform vec4 cars[6];         // x, y, z, speed (m/s)
uniform vec4 ways[6];         // which way it goes: x, z

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float own(vec3 at) {
	return fract(at.x * 0.7313 + at.z * 0.3971 + at.y * 0.171);
}

// How much this person is up: a car comes by, or just so, now and then a few of them.
float stirred(vec3 at, float who) {
	float d = min(distance(at, focus), distance(at, trail) * 1.15);
	float e = (1.0 - smoothstep(12.0, 70.0, d)) * rush;
	float t = 0.12 + 0.75 * who;
	float some = smoothstep(0.93, 0.97, sin(TIME * (0.11 + 0.07 * hash(who * 91.0)) + who * 60.0));
	return max(smoothstep(t, t + 0.18, e), some * step(0.4, hash(who * 17.0)));
}

mat4 matrix_of(int row, int bone) {
	return mat4(texelFetch(bones, ivec2(bone * 3, row), 0), texelFetch(bones, ivec2(bone * 3 + 1, row), 0),
			texelFetch(bones, ivec2(bone * 3 + 2, row), 0), vec4(0.0, 0.0, 0.0, 1.0));
}

// The matrix (rows as columns: multiply from the right, v * m) of one bone at this moment.
mat4 moved(int look, int clip, float phase, int bone) {
	float t = fract(TIME / seconds[clip] + phase) * float(FRAMES);
	int f = int(t);
	int row = (look * clips + clip) * FRAMES;
	float w = fract(t);
	mat4 a = matrix_of(row + f % FRAMES, bone);
	mat4 b = matrix_of(row + (f + 1) % FRAMES, bone);
	return a * (1.0 - w) + b * w;
}

mat4 posed(int look, int a, int b, float e, float phase, int bone) {
	if (e < 0.004) { return moved(look, a, phase, bone); }
	if (e > 0.996) { return moved(look, b, phase, bone); }
	return moved(look, a, phase, bone) * (1.0 - e) + moved(look, b, phase, bone) * e;
}

// Fades between the levels of detail with a pattern of pixels, both sides of a change together make a whole. -1..1: what the
// pattern leaves of it, 0: nothing.
float fade_of(vec3 at, vec3 cam) {
	float d = distance(at, cam);
	float f = to > 0.0 ? 1.0 - smoothstep(to - fade, to, d) : 1.0;
	if (from > 0.0) {
		float q = smoothstep(from - fade, from, d);
		if (q < 1.0) { f = -q; }
	}
	return f;
}

float pattern(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

bool dropped(float f, vec2 p) {
	return abs(f) < 0.999 && (f >= 0.0 ? pattern(p) > f : pattern(p) <= 1.0 + f);
}

// (v8.2) Where a person has gone from its place `at` (world, on the level): out of the way of a car that comes, back when it is
// past. busy: 0..1, how much it jumps just now.
vec3 aside(vec3 at, float who, out float busy) {
	busy = 0.0;
	vec3 o = at;
	for (int i = 0; i < near_cars; i++) {
		vec3 r = o - cars[i].xyz;
		if (abs(r.y) > 5.0) { continue; }
		vec2 f = ways[i].xy;
		float along = dot(r.xz, f);
		float across = r.x * f.y - r.z * f.x;
		float w = (1.0 - smoothstep(5.0, 10.0 + cars[i].w * 0.65, along)) * smoothstep(-15.0 - 8.0 * who, -4.0, along);
		float d = abs(across);
		if (w <= 0.0 || d > 8.0) { continue; }
		float side = d < 0.05 ? (who > 0.5 ? 1.0 : -1.0) : sign(across);
		float go = (8.0 - d) * 2.8 / 8.0;
		o.xz += vec2(f.y, -f.x) * side * go * w;
		busy = max(busy, 4.0 * w * (1.0 - w) * clamp(go, 0.0, 1.0));
	}
	return o - at;
}

// (v8.2) A walker's way along its own -z, and how far it has turned round.
vec2 walked(float phase) {
	float u = fract(TIME / (2.0 * WAY / 1.2 + 2.4) + phase);
	float t = 0.053;
	float z = u < 0.5 ? clamp(u / (0.5 - t), 0.0, 1.0) : 1.0 - clamp((u - 0.5) / (0.5 - t), 0.0, 1.0);
	float turn = smoothstep(0.5 - t, 0.5, u) + smoothstep(1.0 - t, 1.0, u);
	return vec2(z * WAY, turn * PI);
}

// (v8.2) Wild land is not level: there the instance's x and z axes lean with the ground (its y row), so that feet and steps aside stay
// on it. This takes the lean out again: m without it.
mat3 upright(mat3 m) {
	m[0].y = 0.0;
	m[2].y = 0.0;
	return m;
}

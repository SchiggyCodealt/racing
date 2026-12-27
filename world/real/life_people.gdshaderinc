// life_people.gdshaderinc (v8.0)
// ------------------------------------------------------------------
// What all pictures of a person have in common (life_people, life_people_far, life_flag): who it is, how it moves.
//   INSTANCE_CUSTOM (whole numbers up to 2047): x = top's colour + 64 * the bottoms', y = hat's colour + 16 * hair + 256 * skin,
//     z = clip at rest + 32 * clip when a car comes by + 1024 * sunglasses, w = phase (0..31) + 32 * look
//   bones: a row for each look, clip and frame; 3 texels a bone (tools/real/life/bake.py), all clips are loops
uniform sampler2D bones : filter_nearest, repeat_disable;
uniform float seconds[17];
uniform vec3 focus;           // where everybody looks: the car (life_crowd.gd)
uniform vec3 trail;           // the same a moment ago: the cheering lasts a little
uniform float rush = 0.0;     // 0..1: how fast it goes by
uniform float from = 0.0;     // m: this level of detail is shown between these two
uniform float to = 0.0;
uniform float fade = 2.0;

const int CLIPS = 17;
const int FRAMES = 16;
const int HAND = 12;
const int FILM_SIT = 6;
const int FILM_STAND = 14;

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
	int row = (look * CLIPS + clip) * FRAMES;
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

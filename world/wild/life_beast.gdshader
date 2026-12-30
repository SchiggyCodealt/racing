// life_beast.gdshader (v8.2)
// ------------------------------------------------------------------
// The animals of the wild tracks (world/wild/life_beasts.gd): a mesh with joints a kind (tools/real/wild_places/animals.py), moved here.
//   CUSTOM0 * 255: leg * 10 (1 fore left, 2 fore right, 3 hind left, 4 hind right), share of the neck's bend, of the tail's swing, part * 10
//   INSTANCE_CUSTOM: x how far through its stride (0..1), y how fast (0 stands, 1 walks, 2 runs; -1 lies down), z the head: 0 up, 1 grazes,
//   w = coat + 8 * (has its extras: bell, load, antlers) + 16 * its own number (0..31)
//   The instance's x and z axes lean with the ground (their y).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 fore;       // hip y, z; knee y, z
uniform vec4 hind;
uniform vec4 neck;       // foot of the neck y, z; poll y, z
uniform vec3 graze;      // how far it bends down (rad), the head's nod, what is missing to the ground (m)
uniform vec2 tail;       // root y, z
uniform float rest = 0.3;    // m the body goes down
uniform float amble = 0.3;   // rad a leg swings walking, running
uniform float gallop = 0.75;
uniform float tall = 1.0;
uniform vec3 coat[8];
uniform vec3 patches[8];     // the second colour of a coat
uniform float dapple = 0.0;  // how much of it
uniform vec3 mane = vec3(0.02);
uniform float wet = 0.0;

varying vec3 v_rest;
varying flat vec3 v_coat;
varying flat vec3 v_patch;
varying flat float v_own;
varying flat int v_part;
varying float v_dye;         // 1 where the coat's colour goes, 0 on hooves, horns, eyes

vec3 bent(vec3 p, vec2 o, float a) {
	float s = sin(a);
	float c = cos(a);
	vec2 q = p.yz - o;
	return vec3(p.x, q.x * c - q.y * s + o.x, q.x * s + q.y * c + o.y);
}

void vertex() {
	vec4 j = CUSTOM0 * 255.0;
	int leg = int(j.x / 10.0 + 0.5);
	float w = j.y / 255.0;
	float t = j.z / 255.0;
	v_part = int(j.w / 10.0 + 0.5);
	v_dye = v_part == 0 || v_part == 6 || v_part == 3 ? 1.0 : 0.0;
	int id = int(INSTANCE_CUSTOM.w + 0.5);
	int c = id & 7;
	bool extra = (id & 8) != 0;
	v_own = float(id >> 4) / 32.0;
	v_coat = coat[c];
	v_patch = patches[c];
	v_rest = VERTEX;
	float ph = INSTANCE_CUSTOM.x;
	float pace = INSTANCE_CUSTOM.y;
	float go = clamp(pace, 0.0, 1.0);
	float run = clamp(pace - 1.0, 0.0, 1.0);
	float lies = clamp(-pace, 0.0, 1.0);
	float time = TIME + v_own * 60.0;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (v_part == 4 && !extra) {
		VERTEX = vec3(0.0);
	} else {
		if (leg > 0) {
			vec4 g = leg < 3 ? fore : hind;
			float off = leg == 1 ? 0.0 : leg == 2 ? mix(0.5, 0.14, run) : leg == 3 ? mix(0.75, 0.52, run) : mix(0.25, 0.66, run);
			float f = TAU * (ph + off);
			float swing = mix(amble, gallop, run) * go;
			float upper = -swing * cos(f);
			float lower = max(0.0, -sin(f)) * mix(0.75, 1.5, run) * go * (leg < 3 ? 1.0 : 0.75);
			// lying down: folded under the body
			upper = mix(upper, leg < 3 ? -1.25 : -1.05, lies);
			lower = mix(lower, leg < 3 ? 2.55 : 2.2, lies);
			float k = smoothstep(0.03 * tall, -0.03 * tall, p.y - g.z);
			p = bent(p, g.zw, lower * k);
			n = bent(n, vec2(0.0), lower * k);
			p = bent(p, g.xy, upper);
			n = bent(n, vec2(0.0), upper);
		}
		// the head: grazes for a while, looks up; nods with every step
		float up = smoothstep(0.55, 0.75, sin(time * 0.23) * 0.5 + sin(time * 0.37 + 1.0) * 0.5 + 0.1);
		float down = INSTANCE_CUSTOM.z * (1.0 - up);
		if (w > 0.0) {
			float look = sin(time * 0.31) * sin(time * 0.17 + 2.0);
			float a = down * graze.x + go * (1.0 - run) * 0.05 * sin(TAU * 2.0 * ph) + run * (0.22 + 0.10 * sin(TAU * ph)) + 0.03 * sin(time * 0.9);
			float h = clamp((w - 0.8) / 0.2, 0.0, 1.0);
			float nod = down * (graze.y + 0.05 * sin(time * 7.0) * step(0.0, sin(time * 0.8))) - run * 0.15;
			p = bent(p, neck.zw, nod * h);
			n = bent(n, vec2(0.0), nod * h);
			p = bent(p, neck.xy, a * w);
			n = bent(n, vec2(0.0), a * w);
			p.y -= graze.z * down * w;
			float turn = (look * 0.7 * (1.0 - down) + 0.35 * sin(time * 0.21) * down) * w * (1.0 - run);
			float s = sin(turn);
			float co = cos(turn);
			p = vec3(p.x * co + (p.z - neck.y) * s, p.y, (p.z - neck.y) * co - p.x * s + neck.y);
			n = vec3(n.x * co + n.z * s, n.y, n.z * co - n.x * s);
		}
		if (t > 0.0) {
			float flick = sin(time * 2.6) * smoothstep(0.0, 0.6, sin(time * 0.43)) * 0.8 + 0.12 * sin(TAU * ph) * go;
			float d = tail.x - p.y;
			p.x += flick * t * max(d, 0.2) * 0.7;
			p.z -= run * t * max(d, 0.0) * 0.6;
			p.y += run * t * max(d, 0.0) * 0.4;
		}
		// the body goes up and down, rocks in the gallop, breathes
		float rock = run * 0.09 * sin(TAU * (ph + 0.1));
		p = bent(p, vec2(tall * 0.6, 0.0), rock);
		p.y += tall * (go * (1.0 - run) * 0.008 * sin(TAU * 2.0 * ph) + run * 0.05 * sin(TAU * ph + 1.0));
		p.x *= 1.0 + 0.012 * sin(time * 1.9) * step(w + t, 0.01) * float(leg == 0);
		p.y -= rest * lies * (leg > 0 ? 0.94 : 1.0);
		if (lies > 0.5) { p.y = max(p.y, 0.015 * tall); }
		// (feet on the slope, the body upright across it)
		p.y -= MODEL_MATRIX[0].y * p.x / MODEL_MATRIX[1].y * smoothstep(0.05, 0.45, p.y / tall);
		VERTEX = p;
		NORMAL = normalize(n);
	}
}

float blot(vec3 p) {
	return sin(p.x * 5.1 + 1.7 * sin(p.z * 3.3 + p.y * 2.0)) * sin(p.z * 4.3 + 1.9 * sin(p.y * 4.1 + p.x)) + 0.45 * sin(p.y * 7.3 + p.z * 5.0) * sin(p.x * 9.0 - p.z * 6.1);
}

void fragment() {
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float rough = 0.85;
	float spec = 0.25;
	float px = fwidth(v_rest.z) + fwidth(v_rest.y) + fwidth(v_rest.x);
	if (v_dye > 0.01) {
		vec3 q = v_rest / tall + vec3(v_own * 13.0, v_own * 7.0, v_own * 21.0);
		float b = blot(q * 1.25) + (v_own - 0.5) * 0.5;
		vec3 own = v_part == 6 ? mane : mix(v_coat, v_patch, dapple * smoothstep(0.02 - px * 2.0, 0.02 + px * 2.0 + 0.03, b));
		c *= mix(vec3(1.0), own, v_dye);
		// hair
		float h = sin(v_rest.z * 170.0 + 30.0 * sin(v_rest.y * 9.0)) * sin(v_rest.y * 140.0 + v_rest.x * 90.0);
		c *= 1.0 + 0.10 * h * (1.0 - smoothstep(0.004, 0.02, px)) + 0.08 * blot(v_rest * 6.0 / tall);
		if (v_part == 3) { c *= 0.9 + 0.12 * blot(v_rest * 24.0) * (1.0 - smoothstep(0.02, 0.08, px)); rough = 0.95; }
	}
	if (v_part == 2) {
		rough = 0.12;
		spec = 0.6;
	} else if (v_part == 1) {
		rough = 0.55;
	}
	c = mix(vec3(dot(c, vec3(0.30, 0.55, 0.15))), c, 0.70);
	ALBEDO = c * (1.0 - 0.25 * wet);
	ROUGHNESS = mix(rough, 0.45, wet);
	SPECULAR = spec;
}

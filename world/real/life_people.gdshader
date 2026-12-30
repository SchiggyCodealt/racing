// life_people.gdshader (v8.0)
// ------------------------------------------------------------------
// People near the camera (world/real/life_crowd.gd): meshes in the rest pose with two bones a vertex, moved here by the clips of
// the picture "bones". Colours and patterns come from the instance's numbers, so one mesh is many people.
//   CUSTOM0: bone, bone, share of the first, part (life looks.PARTS); COLOR.r: how open to the sky, g: 1 = a woman's face
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://world/real/life_people.gdshaderinc"

uniform sampler2D colours : source_color, filter_nearest, repeat_disable;
uniform sampler2D faces : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D folds : hint_normal, filter_linear_mipmap, repeat_enable;

const int SKIN = 0;
const int TOP = 1;
const int BOTTOM = 2;
const int HAIR = 3;
const int HAT = 4;
const int SHOES = 5;
const int FACE = 6;
const int PROP = 7;
const int STRAP = 8;
const int PHONE = 9;

varying flat float v_fade;
varying flat int v_part;
varying flat vec3 v_col;
varying flat vec3 v_col2;
varying flat vec3 v_kind;     // pattern of the top (v8.2: 2 jacket, 3 oilskin, 4 robe), which face, how much of it is in the shade of the neighbours
varying vec3 v_rest;
varying float v_open;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	bool sun = PROJECTION_MATRIX[3][3] > 0.5;  // (the sun's shadow map: the middle level casts for the near one)
	v_fade = fade_of(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (sun && v_fade <= 0.0) { v_fade = 1.0; }
	ivec4 id = ivec4(INSTANCE_CUSTOM + 0.5);
	ivec4 b = ivec4(CUSTOM0 * 255.0 + 0.5);
	v_part = b.w;
	v_rest = VERTEX;
	int c0 = id.z & 31;
	int c1 = (id.z >> 5) & 31;
	int look = id.w >> 5;
	float who = own(at);
	float phase = fract(float(id.w & 31) / 32.0 + who * 0.37);
	float busy = 0.0;
	vec3 gone = near_cars > 0 ? aside(at, who, busy) : vec3(0.0);
	if (busy > 0.05 && c0 >= 8) { c1 = 13; }
	float e = c0 == c1 ? 0.0 : max(stirred(at, who), smoothstep(0.05, 0.4, busy));
	bool films = c0 == FILM_SIT || c0 == FILM_STAND || (e > 0.5 && (c1 == FILM_SIT || c1 == FILM_STAND));
	if (v_fade == 0.0 || (v_part == PHONE && !films)) {
		VERTEX = vec3(0.0);
	} else {
		mat4 m = posed(look, c0, c1, e, phase, b.x);
		if (b.z < 250) {
			float w = float(b.z) / 255.0;
			m = m * w + posed(look, c0, c1, e, phase, b.y) * (1.0 - w);
		}
		vec3 p = (vec4(VERTEX, 1.0) * m).xyz;
		vec3 n = (vec4(NORMAL, 0.0) * m).xyz;
		// the head follows the car, some look elsewhere, all a little about
		if (b.x == 4 || b.x == 3 || b.y == 4) {
			float hw = (b.x == 4 ? float(b.z) : b.y == 4 ? 255.0 - float(b.z) : 0.0) / 255.0;
			hw = max(hw, b.x == 3 ? 0.35 : 0.0);
			vec3 to_car = transpose(upright(mat3(MODEL_MATRIX))) * (focus - at);
			float turn = atan(-to_car.x, -to_car.z);
			float keen = (1.0 - smoothstep(60.0, 160.0, length(to_car))) * (1.0 - smoothstep(1.9, 2.6, abs(turn))) * step(0.16, hash(who * 7.0));
			turn = clamp(turn, -1.15, 1.15) * keen + 0.3 * sin(TIME * (0.25 + 0.3 * who) + who * 50.0) * (1.0 - 0.7 * keen);
			turn *= hw * (films ? 0.15 : 1.0);
			mat4 g = posed(look, c0, c1, e, phase, 3);
			vec3 neck = (vec4(texelFetch(bones, ivec2(57, look * clips * FRAMES), 0).xyz, 1.0) * g).xyz;
			float s = sin(turn);
			float c = cos(turn);
			p -= neck;
			p = vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s) + neck;
			n = vec3(n.x * c + n.z * s, n.y, n.z * c - n.x * s);
		}
		if (c0 == WALK) {
			vec2 w = walked(float(id.w & 31) / 32.0);
			float s = sin(w.y);
			float c = cos(w.y);
			p = vec3(p.x * c + p.z * s, p.y, p.z * c - p.x * s - w.x);
			n = vec3(n.x * c + n.z * s, n.y, n.z * c - n.x * s);
		}
		// (feet on the slope, the body upright)
		vec3 lean = vec3(MODEL_MATRIX[0].y, MODEL_MATRIX[1].y, MODEL_MATRIX[2].y);
		p.y -= (lean.x * p.x + lean.z * (c0 == WALK ? 0.0 : p.z)) / lean.y * smoothstep(0.05, 0.5, p.y);
		if (near_cars > 0) {
			p += transpose(upright(mat3(MODEL_MATRIX))) * gone / (lean.y * lean.y);
			p.y += 0.22 * busy;
		}
		VERTEX = p;
		NORMAL = normalize(n);
		// a seat's row is deep in the shade of its neighbours' knees, the heads are free
		v_kind.z = c0 < 8 ? mix(0.42, 1.0, smoothstep(-0.35, 0.62, p.y)) : mix(0.75, 1.0, smoothstep(0.0, 0.5, p.y));
	}
	int top = id.x & 63;
	int bottom = id.x >> 6;
	int hat = id.y & 15;
	int hair = (id.y >> 4) & 15;
	int skin = id.y >> 8;
	float r = hash(float(top) * 3.1 + float(id.w));
	ivec2 k = ivec2(top, 0);
	if (v_part == BOTTOM) { k = ivec2(bottom, 1); }
	else if (v_part == HAT) { k = ivec2(hat, 2); }
	else if (v_part == HAIR) { k = ivec2(hair, 3); }
	else if (v_part == SKIN || v_part == FACE) { k = ivec2(skin, 4); }
	else if (v_part == SHOES) { k = ivec2(look < 20 ? int(r * 7.99) : 2 + int(r * 3.99), 5); }
	v_col = texelFetch(colours, k, 0).rgb;
	if (v_part == PROP || v_part == PHONE) { v_col = vec3(0.012); }
	if (v_part == STRAP) { v_col = look == 19 ? vec3(0.62, 0.50, 0.07) : look == 23 ? vec3(0.30, 0.22, 0.14) : vec3(0.72, 0.74, 0.70); }
	v_col2 = texelFetch(colours, ivec2(int(r * 47.9), 0), 0).rgb;
	// 0..0.55 plain, then bands, a print on the chest, checks
	v_kind.x = look < 16 ? r : look < 20 ? 0.0 : look < 30 || look > 40 ? 2.0 + r : look < 35 ? 4.0 + r : look < 39 ? 3.0 : 0.0;
	bool glasses = id.z >= 1024;
	bool fem = COLOR.g > 0.8;
	float q = hash(who * 31.0 + 5.0);
	v_kind.y = COLOR.g > 0.3 && !fem ? 0.0 : fem ? (glasses ? 6.0 : 5.0) : glasses ? (q < 0.35 ? 4.0 : q < 0.5 ? 7.0 : 3.0) : q < 0.3 ? 1.0 : q < 0.42 ? 2.0 : 0.0;
	v_open = COLOR.r;
}

void fragment() {
	if (dropped(v_fade, FRAGCOORD.xy)) { discard; }
	vec3 col = v_col;
	float rough = 0.86;
	float spec = 0.3;
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	if (v_part == TOP || v_part == BOTTOM || v_part == STRAP) {
		vec2 uv = v_rest.xy + vec2(v_rest.z, 0.0);
		vec3 f = texture(folds, uv * 1.7 + v_kind.x * 3.0).rgb * 2.0 - 1.0;
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vec3 t = normalize(cross(up, n) + vec3(0.001));
		n = normalize(n + (t * f.x + cross(n, t) * f.y) * 0.6);
		col *= 0.94 + 0.10 * f.y;
		if (v_part == TOP) {
			float px = fwidth(v_rest.y) * 1.2;
			float show = 1.0 - smoothstep(0.012, 0.035, px);
			float k = v_kind.x;
			if (k > 0.55 && k < 0.70) {
				float s = abs(fract(v_rest.y * 14.0) - 0.5);
				col = mix(col, v_col2, mix(0.35, smoothstep(0.24 - px * 7.0, 0.24 + px * 7.0, s) , show) * 0.9);
			} else if (k >= 0.70 && k < 0.84) {
				vec2 q = abs(v_rest.xy - vec2(0.0, 1.30));
				float m = smoothstep(0.085, 0.075, q.x) * smoothstep(0.055, 0.045, q.y) * step(v_rest.z, 0.0);
				float w = 0.55 + 0.45 * sign(sin(v_rest.y * 95.0) + 0.6 * sin(v_rest.x * 130.0 + k * 90.0));
				col = mix(col, v_col2, m * mix(0.6, w, show));
			} else if (k >= 4.0) {
				// a robe, some with fine stripes
				float s = abs(fract((v_rest.x + 0.35 * v_rest.z) * 22.0) - 0.5);
				col *= k > 4.6 ? 1.0 - 0.35 * show * smoothstep(0.32, 0.42, s) : 1.0;
			} else if (k >= 3.0) {
				rough = 0.26;
				spec = 0.55;
			} else if (k >= 2.0) {
				// a jacket: quilted, some with a yoke of another colour, a zip
				float s = abs(fract(v_rest.y * 12.5) - 0.5);
				float seam = smoothstep(0.40, 0.49, s) * (1.0 - smoothstep(0.01, 0.03, px));
				if (k > 2.55) { col = mix(col, v_col2, smoothstep(1.27 - px, 1.27 + px, v_rest.y - 0.25 * abs(v_rest.x))); }
				col *= 1.0 - 0.45 * seam;
				n = normalize(n + up * (fract(v_rest.y * 12.5) - 0.5) * 0.9 * (1.0 - smoothstep(0.02, 0.05, px)));
				col *= 1.0 - 0.6 * smoothstep(0.012, 0.006, abs(v_rest.x)) * step(v_rest.z, 0.0) * show;
				rough = 0.62;
				spec = 0.4;
			} else if (k >= 0.92) {
				vec2 s = abs(fract(vec2(v_rest.x + v_rest.z, v_rest.y) * 11.0) - 0.5);
				float m = step(0.33, s.x) * 0.5 + step(0.33, s.y) * 0.5;
				col = mix(col, v_col2, mix(0.33, m, show) * 0.7);
			}
		} else if (v_part == STRAP) {
			spec = 0.6;
			rough = 0.5;
		}
	} else if (v_part == FACE) {
		vec2 uv = (vec2(mod(v_kind.y, 4.0), floor(v_kind.y * 0.25 + 0.01)) + clamp(UV, 0.012, 0.988)) / vec2(4.0, 2.0);
		vec4 f = texture(faces, uv);
		col = mix(col, f.rgb * mix(0.55, 1.0, clamp(dot(col, vec3(1.2)), 0.0, 1.0)), f.a);
		rough = v_kind.y >= 3.0 && v_kind.y != 5.0 && f.a > 0.8 && f.b < 0.2 ? 0.12 : 0.55;
		spec = 0.4;
	} else if (v_part == SKIN) {
		rough = 0.55;
		spec = 0.4;
	} else if (v_part == HAIR) {
		rough = 0.5;
		col *= 0.85 + 0.3 * sin(v_rest.x * 260.0 + v_rest.y * 30.0) * (1.0 - smoothstep(0.004, 0.012, fwidth(v_rest.x)));
	} else if (v_part == PHONE || v_part == PROP) {
		rough = 0.3;
		spec = 0.5;
	}
	float open = v_open * v_kind.z;
	ALBEDO = col * mix(0.62, 1.0, open);
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = open;
	AO_LIGHT_AFFECT = 0.5;
}

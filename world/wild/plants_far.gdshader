// plants_far.gdshader (v8.2)
// ------------------------------------------------------------------
// Wild trees and bushes far from the camera, after world/shaders/plants_far.gdshader: one upright card each that turns
// to the camera, with pictures of the model from eight sides (four and their mirror images) made by tools/real/plants/wild_far.py. In the shadow
// pass the card turns to the sun. All species share one atlas and one draw call a chunk: INSTANCE_CUSTOM.a says which model,
// the arrays below what it is (the same instances as the near plants': r tint, g hue, b beat).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

uniform sampler2D far_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 cells = vec2(20.0, 15.0); // pictures across and down
uniform vec2 cell_px = vec2(96.0, 192.0);
uniform vec4 model[96];                // x, y: the picture's size (m), z: its number in the atlas
uniform vec4 tone_a[96];               // the leaves' tones at hue 0 and 1; tone_a.w: how much snow its leaves hold
uniform vec4 tone_m[96];
uniform vec4 tone_b[96];
uniform vec4 bark_a[96];               // the bark's tone at the foot and in the crown; w: from and to which share of the height it changes
uniform vec4 bark_b[96];
uniform vec4 vary[96];                 // x: how much the hue differs from branch to branch, y: from inside to outside
uniform float from = 130.0;
uniform float to = 0.0;                // 0: as far as one can see
uniform float shade_from = 70.0;       // where its shadow takes over from the light model's
uniform float fade = 8.0;
uniform float glow_through = 0.3;
uniform vec4 snow = vec4(1e6, 20.0, 0.0, 1.0);

varying flat float v_fade;
varying flat vec4 v_a;
varying flat vec3 v_m;
varying flat vec3 v_b;
varying flat vec4 v_bark_a;
varying flat vec4 v_bark_b;
varying flat vec2 v_vary;
varying flat float v_num;
varying flat vec3 v_tint;
varying flat vec4 v_view;    // atlas cells: this side's, the next side's; > 100: mirrored
varying flat float v_mix;
varying vec3 v_right;
varying vec3 v_face;
varying flat float v_round;   // m: how far the crown bulges towards the camera

vec2 cell_of(float m, float side) {
	float s = mod(side, 8.0);
	float n = m * 4.0 + mod(s, 4.0);
	return vec2(mod(n, cells.x) + (s >= 3.5 ? 100.0 : 0.0), floor(n / cells.x));
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;   // the sun's shadow map
	float first = ortho ? shade_from : from;
	v_fade = first > 0.0 ? -smoothstep(first - fade, first, d) : 1.0;
	if (to > 0.0 && d > to - fade) { v_fade = 1.0 - smoothstep(to - fade, to, d); }
	int which = int(INSTANCE_CUSTOM.a * 255.0 + 0.5);
	vec4 m = model[which];
	bool idle = false;
	if (ortho) { // (v8.3: with the sun low, all the woods on its side of the land lie in each of its four maps, one behind the other. Drawn is only
		// what can reach the piece of ground that this map is for, by its height and the sun's, + a little for ground that falls away; from
		// 100 m on only the tips of a sunset's longest shadows are lost, and that far from the car)
		vec3 sun = INV_VIEW_MATRIX[2].xyz;
		float slant = length(sun.xz) / max(sun.y, 0.01);
		float tall = m.y * length(MODEL_MATRIX[1].xyz);
		idle = d > 1.2 / PROJECTION_MATRIX[0][0] + min((max(at.y + tall - MAIN_CAM_INV_VIEW_MATRIX[3].y, tall) + 15.0) * slant, 100.0);
	}
	if ((first > 0.0 && d < first - fade) || (to > 0.0 && d > to) || m.x <= 0.0 || idle) {
		VERTEX = vec3(0.0);
	} else {
		vec3 face = ortho ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - at;
		face.y = 0.0;
		face = normalize(face + vec3(0.0001, 0.0, 0.0));
		vec3 right = vec3(face.z, 0.0, -face.x);
		float s = length(MODEL_MATRIX[1].xyz);
		vec3 w = at + right * VERTEX.x * m.x * s + vec3(0.0, VERTEX.y * m.y * s - 0.05, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		// (the model's own turn: its x axis)
		float turn = atan(-MODEL_MATRIX[0].z, MODEL_MATRIX[0].x);
		float side = (atan(face.x, face.z) - turn) / TAU * 8.0;
		side = side - floor(side / 8.0) * 8.0;
		float a = floor(side);
		v_view = vec4(cell_of(m.z, a), cell_of(m.z, a + 1.0));
		v_mix = smoothstep(0.35, 0.65, side - a);
		v_right = right;
		v_face = face;
		v_round = m.x * s * 0.42;
	}
	float white = snow.z * smoothstep(snow.x - snow.y * 0.5, snow.x + snow.y * 0.5, at.y + (INSTANCE_CUSTOM.b - 0.5) * snow.y * 0.7);
	v_tint = vec3(INSTANCE_CUSTOM.rg, white);
	v_a = tone_a[which];
	v_b = tone_b[which].rgb;
	v_m = tone_m[which].rgb;
	v_bark_a = bark_a[which];
	v_bark_b = bark_b[which];
	v_vary = vary[which].xy;
	v_num = INSTANCE_CUSTOM.b * 57.0;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// lumps as large as a bough, the same on every side of the tree's card
float lumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	if (IN_SHADOW_PASS) { // (most of a wood is drawn four times into the sun's shadow maps: one look at the picture is all it may cost)
		vec2 v = v_mix > 0.5 ? v_view.zw : v_view.xy;
		bool turned = v.x > 99.0;
		vec2 q = (vec2(turned ? v.x - 100.0 : v.x, v.y) + vec2(turned ? 1.0 - UV.x : UV.x, UV.y)) / cells;
		if (textureLod(far_albedo, q, 1.0).a < 0.4) {
			discard;
		}
	} else {
	float bough = lumps(UV * vec2(7.0, 12.0) + v_num);
	if (abs(v_fade) < 0.999) { // it comes and goes bough by bough, as the model does
		float p = clamp(bough * 1.5 - 0.25, 0.002, 0.998);
		if (v_fade >= 0.0 ? p > v_fade : p <= 1.0 + v_fade) {
			discard;
		}
	}
	vec2 v = lumps(UV * vec2(17.0, 29.0) + v_num * 3.0) * 1.3 - 0.15 < v_mix ? v_view.zw : v_view.xy;
	float mirror = v.x > 99.0 ? -1.0 : 1.0;
	v.x -= mirror < 0.0 ? 100.0 : 0.0;
	vec2 uv = (v + vec2(mirror < 0.0 ? 1.0 - UV.x : UV.x, UV.y)) / cells;
	// (the mipmaps from the smooth UV of the card, not from the jumps between two cells; no smaller ones than 16 px a
	// picture: below that nothing but a faint square is left of a crown, and trees would vanish from the far hills)
	vec2 px = UV * cell_px;
	float lod = 0.5 * log2(max(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px))), 0.0001));
	float held = exp2(min(0.0, 2.6 - lod));
	vec2 dx = dFdx(UV) / cells * held;
	vec2 dy = dFdy(UV) / cells * held;
	vec4 c = textureGrad(far_albedo, uv, dx, dy);
	vec4 n = textureGrad(far_normal, uv, dx, dy);
	// (seen through as the models are: plants.gdshader)
	float grain = hash(floor(px / exp2(floor(lod + 0.8))) + v_num);
	ALPHA = clamp((c.a * (1.0 + max(lod, 0.0) * 0.10) - mix(0.4, mix(0.08, 0.85, grain), 0.75 * n.a)) * 8.0 + 0.5, 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.04; // (the engine adds the two: the edge lies at a half)
	ALPHA_ANTIALIASING_EDGE = 0.46;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 col = c.rgb * mix(0.74, 1.22, v_tint.r);
	float hue = clamp(v_tint.g + (bough - 0.5) * v_vary.x + (n.b - 0.55) * v_vary.y, 0.0, 1.0);
	vec3 tone = hue < 0.5 ? mix(v_a.rgb, v_m, hue * 2.0) : mix(v_m, v_b, hue * 2.0 - 1.0);
	col *= mix(mix(v_bark_a.rgb, v_bark_b.rgb, smoothstep(v_bark_a.w, v_bark_b.w, 1.0 - UV.y)), tone, n.a);
	col *= 0.80;
	vec2 q = (n.xy * 2.0 - 1.0) * vec2(mirror, 1.0);
	float lies = v_tint.z * mix(1.0, v_a.w, n.a) * smoothstep(0.25, 0.6, q.y * 0.6 + n.b * 0.45 + 0.05);
	col = mix(col, vec3(0.80, 0.85, 0.92), lies);
	ALBEDO = col;
	vec3 w = v_right * q.x + vec3(0.0, 1.0, 0.0) * q.y + v_face * sqrt(max(0.05, 1.0 - dot(q, q)));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	// the shadow falls on the round crown, not on the flat card (which the sun's own card would cut in two)
	float bow = UV.x * 2.0 - 1.0;
	LIGHT_VERTEX = VERTEX + mat3(VIEW_MATRIX) * (v_face * (v_round * sqrt(max(0.0, 1.0 - bow * bow)) + 0.4));
	AO = n.b;
	AO_LIGHT_AFFECT = 0.85; // (stands for the shadows inside the crown, which a card can't have)
	ROUGHNESS = 0.8;
	SPECULAR = 0.12;
	BACKLIGHT = col * vec3(1.0, 1.0, 0.75) * 0.75 * glow_through * n.b * n.a;
	}
}

// plants_far.gdshader (v8.0)
// ------------------------------------------------------------------
// Trees and bushes far from the camera (world/real/plants.gd): one upright card each that turns to the camera, with
// pictures of the model from eight sides (four and their mirror images) baked by tools/real/plants/far.gd: colour and
// cut-out, and the crown's normals and shade, so that they are lit by the same sun as the near ones. All species share
// one atlas and so one draw call a chunk. In the shadow pass the card turns to the sun.
//   INSTANCE_CUSTOM: r tint, g towards yellow-brown, b the plant's own turn / 2 pi, a which model (row of the atlas)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

uniform sampler2D far_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 cells = vec2(16.0, 8.0);  // pictures across and down
uniform float from = 130.0;
uniform float to = 0.0;                // 0: as far as one can see
uniform float shade_from = 70.0;       // where its shadow takes over from the light model's
uniform float fade = 8.0;
uniform float glow_through = 0.3;

varying flat float v_fade;
varying flat vec2 v_tint;
varying flat vec4 v_view;    // atlas cells: this side's, the next side's; > 100: mirrored
varying flat float v_mix;
varying vec3 v_right;
varying vec3 v_face;
varying flat float v_round;   // m: how far the crown bulges towards the camera

vec2 cell_of(float model, float side) {
	float s = mod(side, 8.0);
	float n = model * 4.0 + mod(s, 4.0);
	return vec2(mod(n, cells.x) + (s >= 3.5 ? 100.0 : 0.0), floor(n / cells.x));
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	bool ortho = PROJECTION_MATRIX[3][3] > 0.5;   // the sun's shadow map
	float first = ortho ? shade_from : from;
	v_fade = first > 0.0 ? -smoothstep(first - fade, first, d) : 1.0;
	if (to > 0.0 && d > to - fade) { v_fade = 1.0 - smoothstep(to - fade, to, d); }
	if ((first > 0.0 && d < first - fade) || (to > 0.0 && d > to)) {
		VERTEX = vec3(0.0);
	} else {
		vec3 face = ortho ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - at;
		face.y = 0.0;
		face = normalize(face + vec3(0.0001, 0.0, 0.0));
		vec3 right = vec3(face.z, 0.0, -face.x);
		vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
		vec3 w = at + right * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
		float side = (atan(face.x, face.z) / TAU - INSTANCE_CUSTOM.b) * 8.0;
		side = side - floor(side / 8.0) * 8.0;
		float a = floor(side);
		float model = floor(INSTANCE_CUSTOM.a * 255.0 + 0.5);
		v_view = vec4(cell_of(model, a), cell_of(model, a + 1.0));
		v_mix = smoothstep(0.35, 0.65, side - a);
		v_right = right;
		v_face = face;
		v_round = size.x * 0.42;
	}
	v_tint = INSTANCE_CUSTOM.rg;
}

float pattern(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	float p = pattern(FRAGCOORD.xy);
	if (abs(v_fade) < 0.999 && (v_fade >= 0.0 ? p > v_fade : p <= 1.0 + v_fade)) {
		discard;
	}
	vec2 v = pattern(FRAGCOORD.xy + 17.0) < v_mix ? v_view.zw : v_view.xy;
	float mirror = v.x > 99.0 ? -1.0 : 1.0;
	v.x -= mirror < 0.0 ? 100.0 : 0.0;
	vec2 uv = (v + vec2(mirror < 0.0 ? 1.0 - UV.x : UV.x, UV.y)) / cells;
	// (the mipmaps from the smooth UV of the card, not from the jumps between two cells; no smaller ones than 16 px a
	// picture: below that nothing but a faint square is left of a crown, and trees would vanish from the far hills)
	vec2 px = UV * 128.0;
	float lod = 0.5 * log2(max(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px))), 0.0001));
	float held = exp2(min(0.0, 2.6 - lod));
	vec2 dx = dFdx(UV) / cells * held;
	vec2 dy = dFdy(UV) / cells * held;
	vec4 c = textureGrad(far_albedo, uv, dx, dy);
	vec3 n = textureGrad(far_normal, uv, dx, dy).rgb;
	ALPHA = c.a * (1.0 + max(lod, 0.0) * 0.12);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.5;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 col = c.rgb * mix(0.72, 1.22, v_tint.r);
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, lum * vec3(1.45, 1.05, 0.45), v_tint.g * 0.8);
	col *= 0.86;
	ALBEDO = col;
	vec2 q = (n.xy * 2.0 - 1.0) * vec2(mirror, 1.0);
	vec3 w = v_right * q.x + vec3(0.0, 1.0, 0.0) * q.y + v_face * sqrt(max(0.05, 1.0 - dot(q, q)));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	// the shadow falls on the round crown, not on the flat card (which the sun's own card would cut in two)
	float bow = UV.x * 2.0 - 1.0;
	LIGHT_VERTEX = VERTEX + mat3(VIEW_MATRIX) * (v_face * (v_round * sqrt(max(0.0, 1.0 - bow * bow)) + 0.4));
	AO = n.b;
	AO_LIGHT_AFFECT = 0.85; // (stands for the shadows inside the crown, which a card can't have)
	ROUGHNESS = 0.8;
	SPECULAR = 0.12;
	BACKLIGHT = col * vec3(1.05, 1.15, 0.6) * glow_through * n.b;
}

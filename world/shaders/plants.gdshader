// plants.gdshader (v8.0)
// ------------------------------------------------------------------
// Every plant near the camera (world/real/plants.gd): bark and leaves in one material, their pictures in one
// texture array (tools/real/plants/leaves.py), so a MultiMesh of trees is one draw call.
//   UV2.x the layer; COLOR: r shade inside the crown, g the branch's own beat, b how far it swings, a 1 leaf 0 bark
//   INSTANCE_CUSTOM: r tint (dark .. light), g towards yellow-brown, b beat, a height of the plant / 32 m
// Each plant picks its own model by its distance to the camera: `from` .. `to` (m) is where this mesh stands, and
// over the last `fade` metres it dissolves pixel by pixel while the next one comes in; outside that its triangles
// fold up to a point. (A MultiMesh can only switch all of its plants at once.)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

global uniform vec4 real_wind;
global uniform float real_wet;

uniform sampler2DArray leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray leaf_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float from = 0.0;
uniform float to = 60.0;
uniform float fade = 8.0;
uniform float sway = 1.0;        // how far this species gives way
uniform vec3 tone : source_color = vec3(1.0); // its leaves' colour against their picture
uniform float glow_through = 0.55; // light coming through leaves
uniform float cut = 0.42;
uniform float thicken = 0.08;    // how much fuller leaves get, a mipmap

varying flat float v_layer;
varying flat float v_fade;       // -1..1: what the pixel pattern leaves of it (see fragment)
varying float v_leaf;
varying flat vec2 v_tint;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	v_fade = to > 0.0 ? 1.0 - smoothstep(to - fade, to, d) : 1.0;
	if (from > 0.0) {
		float q = smoothstep(from - fade, from, d);
		if (q < 1.0) { v_fade = -q; }
	}
	if ((to > 0.0 && d > to) || (from > 0.0 && d < from - fade)) {
		VERTEX = vec3(0.0);
	} else {
		// the wind: the whole plant leans and rocks, its branches beat on their own, the leaves tremble
		float t = real_wind.w;
		float h = INSTANCE_CUSTOM.a * 32.0;
		float gust = 0.55 + 0.45 * sin(t * 0.43 + dot(at.xz, vec2(0.021, 0.017))) * sin(t * 0.27 + at.x * 0.013);
		float w = real_wind.z * gust * sway;
		float y = clamp(VERTEX.y / max(h, 0.3), 0.0, 1.0);
		vec3 push = vec3(real_wind.x, 0.0, real_wind.y);
		vec3 move = push * (y * y * h * 0.018 * w * (1.0 + 0.5 * sin(t * 1.1 + INSTANCE_CUSTOM.b * 6.28)));
		float beat = t * (1.9 + 1.3 * COLOR.g) + COLOR.g * 40.0 + INSTANCE_CUSTOM.b * 20.0;
		move += (push * sin(beat) + vec3(0.0, 0.7 * sin(beat * 1.31 + 1.0), 0.0)) * COLOR.b * w * 0.13 * min(1.0, 0.25 + h * 0.12);
		move += vec3(sin(t * 7.0 + VERTEX.y * 5.0 + COLOR.g * 90.0), cos(t * 6.1 + VERTEX.x * 5.0), sin(t * 6.7 + VERTEX.z * 5.0)) * COLOR.b * COLOR.a * w * 0.018;
		// (world directions into the plant's own; it is only turned about the vertical and scaled)
		VERTEX += transpose(mat3(MODEL_MATRIX)) * move / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	}
	v_layer = UV2.x;
	v_leaf = COLOR.a;
	v_tint = INSTANCE_CUSTOM.rg;
}

float pattern(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (v_fade < 0.999) {
		float p = pattern(FRAGCOORD.xy);
		if (v_fade >= 0.0 ? p > v_fade : p <= 1.0 + v_fade) {
			discard;
		}
	}
	vec4 c = texture(leaf_albedo, vec3(UV, v_layer), -0.7 * v_leaf);
	vec4 n = texture(leaf_normal, vec3(UV, v_layer));
	// leaves far off: a little more of them than the averaged edge, but the gaps between the needles stay open
	vec2 px = UV * 512.0;
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = mix(1.0, c.a * (1.0 + lod * thicken), step(0.5, v_leaf));
	ALPHA_SCISSOR_THRESHOLD = cut;
	ALPHA_ANTIALIASING_EDGE = cut + 0.1;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 col = c.rgb * mix(0.72, 1.22, v_tint.r);
	if (v_layer != 14.0) {
		col *= tone;
	} else if (UV.x < -0.9) { // the stone of the tubs, a little dirty towards the ground
		col = vec3(0.47, 0.43, 0.36) * mix(0.62, 1.0, smoothstep(-0.05, 0.5, UV.y)) * mix(0.9, 1.08, v_tint.r);
		n = vec4(0.5, 0.5, 1.0, 1.0);
	}
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, lum * vec3(1.45, 1.05, 0.45), v_tint.g * v_leaf);
	ALBEDO = col * (1.0 - 0.25 * real_wet * (1.0 - v_leaf));
	// the crown's own round normal on both sides of a leaf, roughened by the leaf's
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	NORMAL_MAP = n.xyz;
	NORMAL_MAP_DEPTH = mix(0.9, 0.55, v_leaf);
	AO = COLOR.r * mix(1.0, n.a, 0.8);
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(0.95, 0.68, v_leaf) - 0.25 * real_wet;
	SPECULAR = mix(0.25, 0.16, v_leaf);
	BACKLIGHT = col * vec3(1.05, 1.15, 0.6) * glow_through * v_leaf * COLOR.r;
}

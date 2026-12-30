// plants.gdshader (v8.2)
// ------------------------------------------------------------------
// The wild plants near the camera (world/wild/plants.gd), after world/shaders/plants.gdshader: bark and leaves in one
// material, their pictures in one texture array (tools/real/plants/wild_leaves.py).
//   UV2.x the layer; COLOR: r shade inside the crown, g the branch's own beat, b how far it swings, a 1 leaf 0 bark
//   INSTANCE_CUSTOM: r tint (dark .. light), g hue (tone_a .. tone_m .. tone_b: green .. turning .. turned, fresh .. dry), b beat, a which model
// `from` .. `to` (m from the camera) is where this mesh stands; over the last `fade` metres it goes branch by branch while the same
// branches of the next model come in (a branch has the same number, COLOR.g, in both): no pattern of dots to be seen.
// Snow lies on what looks up, above a line in the land. What a car brushes against bends away (push: plants_push.gd).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;

global uniform vec4 real_wind;
global uniform float real_wet;

uniform sampler2DArray leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray leaf_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D push : hint_default_black, filter_linear, repeat_enable;
uniform float from = 0.0;
uniform float to = 60.0;
uniform float fade = 8.0;
uniform float height = 10.0;     // of the model, m
uniform float sway = 1.0;        // how far this species gives way to the wind
uniform float soft = 0.0;        // and to a car (0 a trunk .. 1 a bush)
uniform vec3 tone_a = vec3(1.0); // its leaves' colour against their picture, at hue 0 and 1
uniform vec3 tone_m = vec3(1.0);
uniform vec3 tone_b = vec3(1.0);
uniform vec2 vary = vec2(0.3, 0.15); // how much the hue differs from branch to branch, and from the crown's inside to its outside
uniform vec3 bark_tone = vec3(1.0);
uniform vec3 bark_top = vec3(1.0);   // the upper trunk's (a pine's is orange) ...
uniform vec2 bark_at = vec2(2.0, 3.0); // ... from here to here, as a share of the height
uniform float glow_through = 0.5; // light coming through leaves
uniform float cut = 0.42;
uniform float thicken = 0.12;    // how much fuller leaves get, a mipmap
uniform vec4 snow = vec4(1e6, 20.0, 0.0, 1.0); // line (m), band (m), how much; w: share of it on leaves

varying flat float v_layer;
varying float v_leaf;
varying flat vec2 v_tint;
varying flat float v_num;        // the leaf card's own number
varying float v_old;             // the bark: 0 its foot's .. 1 its top's colour
varying float v_snow;
varying float v_foot;            // m over the ground

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	// which branches are here: number h goes at its own point of the zone
	float h_ = fract(COLOR.g * 5.0 + INSTANCE_CUSTOM.b);
	bool gone = to > 0.0 && d > to - fade * (1.0 - h_);
	gone = gone || (from > 0.0 && d <= from - fade * (1.0 - h_));
	v_layer = UV2.x;
	v_leaf = COLOR.a;
	v_snow = 0.0;
	v_foot = 1.0;
	v_old = 0.0;
	v_num = h_;
	if (gone) {
		VERTEX = vec3(0.0);
		v_tint = vec2(0.5);
	} else {
		// the wind: the whole plant leans and rocks, its branches beat on their own, the leaves tremble
		float t = real_wind.w;
		float s2 = dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
		float h = height * sqrt(s2);
		float gust = 0.55 + 0.45 * sin(t * 0.43 + dot(at.xz, vec2(0.021, 0.017))) * sin(t * 0.27 + at.x * 0.013);
		float w = real_wind.z * gust * sway;
		float y = clamp(VERTEX.y / height, 0.0, 1.0);
		vec3 wind = vec3(real_wind.x, 0.0, real_wind.y);
		vec3 move = wind * (y * y * h * 0.018 * w * (1.0 + 0.5 * sin(t * 1.1 + INSTANCE_CUSTOM.b * 6.28)));
		float beat = t * (1.9 + 1.3 * COLOR.g) + COLOR.g * 40.0 + INSTANCE_CUSTOM.b * 20.0;
		move += (wind * sin(beat) + vec3(0.0, 0.7 * sin(beat * 1.31 + 1.0), 0.0)) * COLOR.b * w * 0.13 * min(1.0, 0.25 + h * 0.12);
		move += vec3(sin(t * 7.0 + VERTEX.y * 5.0 + COLOR.g * 90.0), cos(t * 6.1 + VERTEX.x * 5.0), sin(t * 6.7 + VERTEX.z * 5.0)) * COLOR.b * COLOR.a * w * 0.018;
		// a car: pressed over and down, away from it
		if (soft > 0.0) {
			vec4 p = textureLod(push, at.xz / 64.0, 0.0) * soft;
			vec2 b = p.xy + p.zw * 0.5;
			float k = min(length(b), 1.0);
			move += vec3(b.x, -0.55 * k * k, b.y) * h * pow(y, 1.3) * 0.75;
			move += vec3(sin(t * 23.0 + COLOR.g * 60.0), sin(t * 27.0 + COLOR.g * 80.0), cos(t * 21.0 + COLOR.g * 50.0)) * COLOR.b * length(p.xy) * 0.09;
		}
		// (world directions into the plant's own; it is only turned about the vertical, scaled and perhaps sheared)
		VERTEX += transpose(mat3(MODEL_MATRIX)) * move / s2;
		v_foot = VERTEX.y * sqrt(s2);
		v_snow = snow.z * smoothstep(snow.x - snow.y * 0.5, snow.x + snow.y * 0.5, at.y + (INSTANCE_CUSTOM.b - 0.5) * snow.y * 0.7);
		v_tint = vec2(INSTANCE_CUSTOM.r, clamp(INSTANCE_CUSTOM.g + (fract(COLOR.g * 3.0) - 0.5) * vary.x + (COLOR.r - 0.7) * vary.y, 0.0, 1.0));
		v_old = smoothstep(bark_at.x, bark_at.y, y);
	}
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	if (IN_SHADOW_PASS) { // (drawn into the sun's shadow maps up to four times: one look at the picture is all it may cost)
		if (v_leaf >= 0.5 && texture(leaf_albedo, vec3(UV, v_layer)).a < cut * 0.8) {
			discard;
		}
	} else {
	vec4 c = texture(leaf_albedo, vec3(UV, v_layer), -0.6 * v_leaf);
	vec4 n = texture(leaf_normal, vec3(UV, v_layer));
	// Farther off, needles and leaves are thinner than a pixel, and their average is a grey that a fixed cut makes one flat patch of. There every
	// cell of the picture, about a pixel wide, is there or not by a number of its own, as often as the average says: the sky stays between the leaves.
	vec2 px = UV * 512.0;
	float lod = max(0.0, 0.5 * log2(max(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px))), 0.0001)));
	float l = floor(lod + 0.8);
	vec2 own = vec2(v_num, v_num * 1.7) * 61.0;
	float grain = hash(floor(px / exp2(l)) + own);
	float k = smoothstep(0.7, 2.0, lod);
	float at = mix(cut, mix(0.10, 0.90, grain), k);
	ALPHA = mix(1.0, clamp((c.a * (1.0 + min(lod, 4.0) * thicken) - at) * 8.0 + 0.5, 0.0, 1.0), step(0.5, v_leaf));
	ALPHA_SCISSOR_THRESHOLD = 0.04; // (the engine adds the two: the edge lies at a half)
	ALPHA_ANTIALIASING_EDGE = 0.46;
	ALPHA_TEXTURE_COORDINATE = vec2(0.0);
	vec3 col = c.rgb * mix(0.74, 1.22, v_tint.r) * mix(1.0, 0.86, v_leaf);
	vec3 tone = v_tint.g < 0.5 ? mix(tone_a, tone_m, v_tint.g * 2.0) : mix(tone_m, tone_b, v_tint.g * 2.0 - 1.0);
	col *= mix(mix(bark_tone, bark_top, v_old), tone, v_leaf);
	if (UV.x > 2.5) { // a bamboo's culm: green, paler rings at the nodes
		float ring = abs(fract(UV.y * 2.6) - 0.5);
		col = mix(vec3(0.17, 0.22, 0.055), vec3(0.32, 0.30, 0.12), smoothstep(0.44, 0.5, ring)) * mix(0.7, 1.2, v_tint.r);
		col *= 1.0 - 0.5 * smoothstep(0.03, 0.0, abs(ring - 0.44));
		n = vec4(0.5, 0.5, 1.0, 1.0);
	}
	// the crown's own round normal on both sides of a leaf, roughened by the leaf's
	vec3 face = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = face;
	NORMAL_MAP = n.xyz;
	NORMAL_MAP_DEPTH = mix(1.0, 0.6, v_leaf);
	float shade = mix(0.30, 1.0, COLOR.r) * mix(1.0, n.a, 0.8);
	float up = (INV_VIEW_MATRIX * vec4(face, 0.0)).y + (n.y - 0.5) * 0.9;
	float lies = v_snow * mix(1.0, snow.w, v_leaf) * smoothstep(0.30, 0.62, up * 0.55 + n.a * 0.30 + COLOR.r * 0.22);
	col = mix(col, vec3(0.80, 0.85, 0.92), lies);
	ALBEDO = col * (1.0 - 0.30 * real_wet * (1.0 - v_leaf) * (1.0 - lies));
	AO = shade * mix(0.55 + 0.45 * smoothstep(0.0, 0.35, v_foot), 1.0, v_leaf);
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(mix(0.95, 0.66, v_leaf) - 0.28 * real_wet, 0.7, lies);
	SPECULAR = mix(0.25, 0.18, v_leaf);
	BACKLIGHT = col * vec3(1.0, 1.0, 0.75) * 0.75 * glow_through * v_leaf * COLOR.r * (1.0 - 0.6 * lies);
	}
}

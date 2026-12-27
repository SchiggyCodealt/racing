shader_type spatial;
render_mode cull_disabled;
// land_wall.gdshader (v8.0): everything built or broken of stone: retaining walls, quays, copings, pontoons, cliffs.
// UV in metres. Vertex colour: R texture layer * 16, G tint (128 = none), B dirt, A size of the photo in dm.

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_n : filter_linear_mipmap_anisotropic, repeat_enable;

const float CONCRETE = 2.0;
const float SCRUB = 4.0;
const float ROCK = 5.0;

varying vec3 wp;
varying vec3 wn;
varying flat vec4 kind;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; // (the boulders are instances)
	wn = MODEL_NORMAL_MATRIX * NORMAL;
	kind = COLOR * 255.0;
}

void fragment() {
	float layer = floor(kind.r / 16.0 + 0.5);
	float tile = max(kind.a * 0.1, 0.5);
	bool rock = layer == ROCK;
	if (rock) {
		tile = 8.5;
	}
	vec2 uv = UV / tile;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float px = max(length(dx), length(dy)) * tile;
	vec3 a = textureGrad(tex_a, vec3(uv, layer), dx, dy).rgb;
	vec4 d = textureGrad(tex_n, vec3(uv, layer), dx, dy);
	float mac = clamp((textureLod(tex_a, vec3(UV / 31.0, CONCRETE), 2.0).g - 0.32) * 4.5 + 0.5, 0.0, 1.0);
	float streak = clamp((textureLod(tex_a, vec3(UV.x / 5.0, UV.y / 47.0, CONCRETE), 1.0).g - 0.32) * 4.5 + 0.5, 0.0, 1.0);
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
	float nk = 1.1;
	if (rock) {
		vec2 uv2 = vec2(uv.x * 0.29 - uv.y * 0.11, uv.x * 0.11 + uv.y * 0.29) + 0.37;
		vec3 b = textureGrad(tex_a, vec3(uv2, layer), dx * 0.31, dy * 0.31).rgb;
		a = mix(a, b, 0.5);
		a = mix(vec3(dot(a, vec3(0.3, 0.6, 0.1))), a, 0.7) * mix(vec3(0.95, 0.96, 0.98), vec3(1.55, 1.50, 1.42), mac);
		// maquis on the ledges
		float sprout = clamp((textureLod(tex_a, vec3(UV.x / 53.0 + 0.2, UV.y / 38.0, SCRUB), 3.5).g - 0.19) * 9.0, -0.6, 1.0);
		float g = smoothstep(0.30, 0.55, n.y + (mac - 0.5) * 0.35 + sprout * 0.42 + (b.g - 0.3) * 0.6);
		vec3 s = textureGrad(tex_a, vec3(wp.xz / 14.0, SCRUB), dx * 0.6, dy * 0.6).rgb;
		a = mix(a, s * vec3(0.42, 0.55, 0.30), g * 0.88);
		nk = 1.6;
	} else {
		a *= mix(vec3(0.86, 0.85, 0.84), vec3(1.07, 1.05, 1.01), mac);
		a *= mix(1.0, mix(0.58, 1.06, streak), kind.b / 255.0);
	}
	a *= kind.g / 128.0;
	// the tide line: wet and green at the water
	float wet = 1.0 - smoothstep(0.25, 0.85, wp.y + (mac - 0.5) * 0.5);
	a = mix(a, a * vec3(0.30, 0.36, 0.26), wet);
	ALBEDO = a;
	ROUGHNESS = mix(clamp(d.r, 0.55, 1.0), 0.35, wet);
	SPECULAR = 0.35;
	AO = mix(1.0, d.b, 0.7);
	AO_LIGHT_AFFECT = 0.25;
	// the photo's relief, along the wall's own directions
	vec3 q1 = dFdx(wp);
	vec3 q2 = dFdy(wp);
	vec3 t = q1 * dFdy(UV).y - q2 * dFdx(UV).y;
	float det = dFdx(UV).x * dFdy(UV).y - dFdx(UV).y * dFdy(UV).x;
	t *= det < 0.0 ? -1.0 : 1.0;
	t = normalize(t - n * dot(n, t) + vec3(1e-6));
	vec3 bt = cross(n, t);
	if (dot(bt, q2 * dFdx(UV).x - q1 * dFdy(UV).x) * (det < 0.0 ? -1.0 : 1.0) > 0.0) {
		bt = -bt;
	}
	vec2 b2 = (d.ag * 2.0 - 1.0) * nk * clamp(1.0 - px * 1.2, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + t * b2.x + bt * b2.y), 0.0)).xyz);
}

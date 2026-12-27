shader_type spatial;
// land_ground.gdshader (v8.0): streets, pavements, squares, lawns, quays and hillsides of a real place in one material.
// What lies where comes from land_mask.png (distances to the edges, so they stay sharp) and the vertex colour
// (R pavement for sure, G natural hillside, B beach, A quay); the photos from the texture arrays (textures.py).

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(-900.0, -1120.0, 1900.0, 2300.0); // x0, z0, width, depth of the mask in m

const float ASPHALT = 0.0;
const float PAVING = 1.0;
const float CONCRETE = 2.0;
const float GRASS = 3.0;
const float SCRUB = 4.0;
const float ROCK = 5.0;
const float RUBBLE = 6.0;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}

vec4 lay(float l, vec2 uv, vec2 dx, vec2 dy) {
	return textureGrad(tex_a, vec3(uv, l), dx, dy);
}

// The distances to the edges. Close by they are blended by hand: some drivers filter in 8 bits, which makes saw teeth.
vec4 edges(vec2 p, float px) {
	vec2 size = vec2(textureSize(mask, 0));
	vec2 uv = (p - area.xy) / area.zw;
	vec4 v;
	if (px > 1.2) {
		v = texture(mask, uv);
	} else {
		vec2 t = clamp(uv * size - 0.5, vec2(0.0), size - 1.001);
		ivec2 i = ivec2(t);
		vec2 f = t - vec2(i);
		v = mix(mix(texelFetch(mask, i, 0), texelFetch(mask, i + ivec2(1, 0), 0), f.x),
			mix(texelFetch(mask, i + ivec2(0, 1), 0), texelFetch(mask, i + ivec2(1, 1), 0), f.x), f.y);
	}
	return (v * 255.0 - 128.0) / 16.0;
}

void fragment() {
	vec2 p = wp.xz;
	vec2 pdx = dFdx(p);
	vec2 pdy = dFdy(p);
	float px = max(length(pdx), length(pdy));
	vec4 m = edges(p, px);
	float aa = clamp(px * 0.7, 0.03, 2.0);
	vec3 n = normalize(wn);
	float slope = 1.0 - n.y;
	// big, soft differences so that nothing looks tiled
	float mac = textureLod(tex_a, vec3(p / 83.0, CONCRETE), 3.0).g;
	float mac2 = textureLod(tex_a, vec3(p.yx / 23.0 + 0.37, CONCRETE), 2.0).g;
	mac = clamp((mac - 0.32) * 5.0 + 0.5, 0.0, 1.0);
	mac2 = clamp((mac2 - 0.32) * 4.0 + 0.5, 0.0, 1.0);

	// how much of what
	float wild = COLOR.g;
	float steep = smoothstep(0.16, 0.34, slope + (mac2 - 0.5) * 0.08);
	float w_as = smoothstep(-0.16 - aa, -0.16 + aa, m.r) * (1.0 - COLOR.r);
	float w_pv = max(max(smoothstep(-aa, aa, m.g), smoothstep(-2.3 - aa, -2.3 + aa, m.r) * (1.0 - smoothstep(-0.25 - aa, -0.25 + aa, m.r))), COLOR.r);
	float w_kerb = smoothstep(-0.42 - aa, -0.42 + aa, m.r) * (1.0 - w_as) * (1.0 - COLOR.r);
	float w_gr = smoothstep(-aa, aa, m.b) * (1.0 - w_as) * (1.0 - w_pv);
	wild = max(wild, smoothstep(0.045, 0.085, slope + (mac - 0.5) * 0.03) * (1.0 - steep) * smoothstep(0.6, 1.4, -m.a)); // planted banks between the terraces
	float w_wild = wild * (1.0 - w_as) * (1.0 - w_pv) * (1.0 - w_gr);
	float natural = max(w_wild, w_gr);
	steep *= 1.0 - w_as;
	w_pv *= 1.0 - w_as;

	// the two photos that count here: the main one and the one that breaks it up
	float l1 = CONCRETE;
	float t1 = 3.2;
	float rough_k = 1.0;
	vec3 tint = vec3(1.0);
	float nk = 0.8;
	if (steep > 0.5) {
		l1 = natural > 0.4 ? ROCK : RUBBLE;
		t1 = natural > 0.4 ? 9.0 : 2.6;
		nk = 1.2;
	} else if (w_as > 0.5) {
		l1 = ASPHALT;
		t1 = 4.0;
		tint = mix(vec3(0.80), vec3(1.16, 1.14, 1.10), mac);
	} else if (w_pv + w_kerb > 0.5) {
		l1 = PAVING;
		t1 = 2.4;
		tint = mix(vec3(0.74, 0.735, 0.73), vec3(0.94, 0.915, 0.875), mac);
	} else if (w_gr > 0.5) {
		l1 = GRASS;
		t1 = 2.6;
		tint = mix(vec3(0.44, 0.52, 0.42), vec3(0.80, 0.74, 0.56), mac * 0.6 + mac2 * 0.4);
	} else if (w_wild > 0.4) {
		l1 = SCRUB;
		t1 = 31.0;
		nk = 1.4;
		tint = mix(vec3(0.46, 0.56, 0.34), vec3(0.92, 0.90, 0.72), mac * 0.5 + mac2 * 0.5);
	} else {
		tint = mix(vec3(0.58, 0.575, 0.57), vec3(0.88, 0.86, 0.825), mac2 * 0.7 + mac * 0.3);
	}
	vec2 uv = p / t1;
	if (steep > 0.5) { // on slopes the photo hangs down the wall
		vec2 dn = normalize(n.xz + vec2(1e-4));
		uv = vec2(dot(p, vec2(-dn.y, dn.x)), -wp.y) / t1;
	}
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	if (max(length(dx), length(dy)) > 0.7) { // over an edge the gradients jump
		dx = pdx / t1;
		dy = pdy / t1;
	}
	vec3 a = lay(l1, uv, dx, dy).rgb;
	vec4 d = textureGrad(tex_n, vec3(uv, l1), dx, dy);
	if (l1 != PAVING) { // a second, turned and larger copy of the same photo hides the repeats
		vec2 uv2 = vec2(uv.x * 0.31 - uv.y * 0.17, uv.x * 0.17 + uv.y * 0.31) + 0.41;
		vec3 b = lay(l1, uv2, dx * 0.36, dy * 0.36).rgb;
		a = mix(a, b, l1 == SCRUB || l1 == ROCK ? 0.45 : smoothstep(0.35, 0.65, mac2) * 0.6);
	}
	if (l1 == GRASS) {
		a = mix(vec3(dot(a, vec3(0.3, 0.6, 0.1))), a, 0.62) * vec3(0.98, 1.0, 1.15);
	}
	if (l1 == SCRUB) { // close by, blades and leaves instead of the aerial photo's blur
		vec3 g = textureGrad(tex_a, vec3(p / 1.9, GRASS), pdx / 1.9, pdy / 1.9).rgb;
		a = mix(a, a * (g / vec3(0.12, 0.135, 0.05)) * 0.5 + g * vec3(0.55, 0.5, 0.6), 0.75 * (1.0 - smoothstep(0.02, 0.35, px)));
	}
	a *= tint;
	float ao = d.b;
	float rough = d.r;

	if (l1 == ASPHALT) { // worn lanes, patched trenches, dirt along the gutter
		float patchy = smoothstep(0.62, 0.66, mac2) * step(0.45, fract(mac * 3.7));
		a *= 1.0 - patchy * 0.24;
		a *= mix(0.72, 1.0, smoothstep(0.0, 0.7, m.r));
		rough = mix(rough, 0.82, 0.5);
	}
	if (w_kerb > 0.0 && l1 != ASPHALT) {
		a = mix(a, vec3(0.44, 0.42, 0.39) * (0.75 + 0.5 * mac2), w_kerb);
	}
	if (l1 == CONCRETE && COLOR.a > 0.0) { // the quays: big cast slabs with dark joints
		vec2 q = abs(fract(p * mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96)) / vec2(6.0, 5.0)) - 0.5) * vec2(6.0, 5.0);
		float j = 1.0 - smoothstep(0.02, 0.035 + px, min(3.0 - q.x, 2.5 - q.y));
		a *= mix(1.0, 0.62, j * COLOR.a * clamp(1.0 - px * 4.0, 0.0, 1.0));
		a *= mix(vec3(1.0), vec3(1.12, 1.10, 1.06), COLOR.a);
	}
	a = mix(a, vec3(0.55, 0.49, 0.38) * (0.8 + 0.4 * mac2), COLOR.b * (1.0 - w_as));
	// soft edges: where two photos meet inside a pixel, the other one counts with its mean colour
	if (l1 == ASPHALT) {
		a = mix(vec3(0.34, 0.31, 0.27), a, clamp(w_as * 1.02, 0.0, 1.0));
	} else {
		a = mix(a, vec3(0.125, 0.122, 0.118), w_as);
		a = l1 == GRASS ? mix(vec3(0.30, 0.27, 0.23), a, w_gr) : mix(a, vec3(0.075, 0.085, 0.032), w_gr);
	}
	// the foot of the houses: dirt and less light
	float wall = smoothstep(-3.2, -0.1, m.a);
	a *= 1.0 - 0.34 * wall * wall;
	ALBEDO = a;
	ROUGHNESS = clamp(rough, 0.55, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.35;
	AO = mix(1.0, ao, 0.6);
	AO_LIGHT_AFFECT = 0.2;
	float fade = nk * clamp(1.0 - px * 1.2, 0.0, 1.0);
	vec2 b2 = (d.ag * 2.0 - 1.0) * fade;
	vec3 wn2 = steep > 0.5 ? normalize(n + normalize(vec3(-n.z, 0.0, n.x) + 1e-4) * b2.x + vec3(0.0, 1.0, 0.0) * b2.y) : normalize(n + vec3(b2.x, 0.0, -b2.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn2, 0.0)).xyz);
}

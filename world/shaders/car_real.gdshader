// car_real.gdshader: every opaque part of a realistic car (assets/real/cars/<car>.res, made by tools/real/car/) in one
// material. The vertices are laid out as car.gdshader's (UV2.x = the kind, UV and UV2.y = the rest position, COLOR = the
// albedo in sRGB), so the upgrades' pieces (world/car_parts.gd) are drawn with it too; new here: COLOR.a = baked ambient
// occlusion (1 where there is none) and CUSTOM0.xy = a place on the cars' atlas (0, 0: none) or a pattern's coordinates.
// The kinds 0-10 are CarKit's; 11-22 are tools/real/car/lib.py's (cloth, satin, brushed, disc, reflector, display, ...).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 paint : source_color = vec3(0.84, 0.15, 0.24);
uniform vec3 accent : source_color = vec3(0.1, 0.1, 0.12);
uniform vec3 stripe : source_color = vec3(0.95, 0.95, 0.95);
uniform vec3 trim : source_color = vec3(0.95, 0.95, 0.95);
uniform float head_glow = 2.2;
uniform float tail_glow = 0.75;
uniform float brake_heat = 0.0; // 0..1: the discs glow
uniform int livery = 0;         // (sim/looks.gd LIVERIES, as in car.gdshader)
uniform vec4 body_box = vec4(-2.3, 2.5, 0.15, 1.1);
uniform float stripe_half = 0.13; // the car's own stripe over its middle (half its width; 0: none)
uniform float dirt = 0.2;       // brake dust and road dirt, 0..1
uniform vec3 dirt_color = vec3(0.115, 0.098, 0.082); // (linear; v8.2: the colour of the ground driven on)
uniform vec4 axles = vec4(1.45, 0.37, -1.42, 0.40); // (z, y) of the front and the rear wheels' centres
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// what is printed on the paint: a = centre and half size (side: z, y; top: x, z), b = the atlas' region (u0, u1, v0, v1),
// c = (0 the sides / 1 seen from the front / 2 from behind, from, to: |x| of the sides or y of the top, 0)
uniform int decal_count = 0;
uniform vec4 decal_a[14];
uniform vec4 decal_b[14];
uniform vec4 decal_c[14];
// the displays
uniform float show_speed = 0.0; // km/h
uniform float show_gear = 0.0;  // 0 neutral, -1 reverse
uniform float show_revs = 0.1;  // 0..1
uniform float show_boost = 0.0; // 0..1

varying float v_kind;
varying vec3 v_rest;
varying vec3 v_n;
varying vec2 v_atlas;

void vertex() {
	v_kind = UV2.x;
	v_rest = vec3(UV.x, UV2.y, UV.y);
	v_n = NORMAL;
	v_atlas = CUSTOM0.xy;
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float hash1(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// a sharp edge at 0, one pixel soft
float edge(float d) {
	return clamp(0.5 + d / max(fwidth(d), 1e-5), 0.0, 1.0);
}

vec3 body_paint(vec3 p) {
	vec3 c = paint;
	float u = clamp((p.z - body_box.x) / max(body_box.y - body_box.x, 0.1), 0.0, 1.0); // 0 tail .. 1 nose
	float v = clamp((p.y - body_box.z) / max(body_box.w - body_box.z, 0.1), 0.0, 1.0); // 0 bottom .. 1 top
	float ax = abs(p.x);
	if (livery == 1) { // twin stripes
		return mix(c, trim, edge(0.07 - abs(ax - 0.14)) * edge(v - 0.12));
	} else if (livery == 2) { // the lower body in the accent, a line between
		c = mix(c, accent, edge(0.42 - v));
		c = mix(c, trim, edge(0.008 - abs(v - 0.428)));
	} else if (livery == 3) { // a broad band rising towards the nose
		float d = abs((u - 0.5) - (v - 0.5) * 0.9);
		c = mix(mix(c, accent, edge(0.11 - d)), trim, edge(0.085 - d));
	} else if (livery == 4) { // a chequered band along the sides
		float sq = edge(sin(p.z / 0.14 * PI) * sin(p.y / 0.14 * PI));
		c = mix(c, mix(vec3(0.015), vec3(0.85), sq), edge(0.12 - abs(v - 0.32)));
	} else if (livery == 5) { // fading into the accent towards the tail
		c = mix(c, accent, smoothstep(0.62, 0.12, u));
	}
	if (stripe_half > 0.0 && ax < stripe_half * 1.4) {
		float h = stripe_half * mix(1.0, 0.27, smoothstep(0.79, 0.84, p.y)); // (narrower over what stands on the deck)
		c = mix(c, stripe, edge(h - ax));
		c = mix(c, accent, edge(0.004 - abs(ax - h - 0.013)));
	}
	return c;
}

// a digit's cover (n: 0-9, 10 N, 11 R) at q (-0.5..0.5)
float digit(float n, vec2 q) {
	vec2 a = abs(q);
	float w = textureLod(atlas, vec2((n + 0.5 + clamp(q.x, -0.47, 0.47)) * 100.0 / 2048.0, (936.0 + clamp(q.y, -0.5, 0.5) * 158.0) / 1024.0), 0.0).a;
	return w * step(a.x, 0.47) * step(a.y, 0.5);
}

float number3(float n, vec2 q) {
	// (q in digit widths about the middle of three digits)
	float s = 0.0;
	n = floor(n + 0.5);
	float count = n >= 100.0 ? 3.0 : n >= 10.0 ? 2.0 : 1.0;
	float x = q.x + count * 0.5;
	float i = floor(x);
	if (i >= 0.0 && i < count) {
		float d = mod(floor(n / pow(10.0, count - 1.0 - i) + 0.001), 10.0);
		s = digit(d, vec2(fract(x) - 0.5, q.y));
	}
	return s;
}

vec3 rev_colour(float t) {
	return t < 0.55 ? vec3(0.05, 0.9, 0.2) : t < 0.82 ? vec3(1.0, 0.55, 0.02) : vec3(1.0, 0.04, 0.03);
}

vec3 display(vec2 uv) {
	bool dash = uv.x >= 1.0;
	uv.x = fract(min(uv.x, 1.9995));
	vec4 r = dash ? vec4(1580.0, 1980.0, 850.0, 990.0) : vec4(1216.0, 1576.0, 850.0, 1022.0);
	vec2 px = vec2(uv.x * (r.y - r.x), uv.y * (r.w - r.z));
	vec3 c = textureLod(atlas, vec2((r.x + px.x) / 2048.0, (r.z + px.y) / 1024.0), 0.0).rgb;
	// the revs along the top
	float w = r.y - r.x - 16.0;
	float t = (px.x - 8.0) / w;
	if (px.y > 6.0 && px.y < 28.0 && t > 0.0 && t < 1.0) {
		float seg = step(fract(t * 30.0), 0.78);
		c = rev_colour(t) * seg * (t < show_revs ? 1.0 : 0.09);
	}
	vec3 ink = vec3(0.93, 0.96, 1.0);
	if (dash) {
		c = mix(c, ink, number3(show_speed, (px - vec2(204.0, 96.0)) / vec2(34.0, 58.0)));
	} else {
		c = mix(c, ink, number3(show_speed, (px - vec2(64.0, 78.0)) / vec2(26.0, 40.0)));
		float g = show_gear < -0.5 ? 11.0 : show_gear < 0.5 ? 10.0 : min(show_gear, 9.0);
		c = mix(c, vec3(1.0, 0.75, 0.08), digit(g, (px - vec2(180.0, 112.0)) / vec2(74.0, 104.0)));
		vec2 b = (px - vec2(248.0, 62.0)) / vec2(98.0, 30.0);
		if (b.x > 0.0 && b.x < 1.0 && b.y > 0.0 && b.y < 1.0) {
			c = mix(vec3(0.02, 0.05, 0.07), vec3(0.1, 0.65, 1.0), step(b.x, show_boost));
		}
	}
	return c;
}

// a round instrument (v_atlas.x from 3 on: 3 + which one): its face lies in the atlas' free region, 150 pixels apart; the
// needle shows the revs (0), the speed up to 260 km/h (1), the boost (2), and what stays about the same (3 oil, 4 water)
vec3 dial(vec2 uv) {
	float k = floor(uv.x) - 3.0;
	vec2 q = vec2(fract(uv.x), uv.y) - 0.5;
	vec3 c = textureLod(atlas, vec2(1024.0 + 79.0 + k * 150.0 + q.x * 148.0, 546.0 + q.y * 148.0) / vec2(2048.0, 1024.0), clamp(log2(length(fwidth(q)) * 105.0), 0.0, 4.0)).rgb;
	float t = k < 0.5 ? show_revs : k < 1.5 ? show_speed / 260.0 : k < 2.5 ? 0.12 + 0.8 * show_boost : k < 3.5 ? 0.62 : 0.48;
	float a = radians(-135.0 + 270.0 * clamp(t, 0.0, 1.02));
	vec2 d = vec2(sin(a), -cos(a));
	float along = dot(q, d);
	float off = abs(dot(q, vec2(d.y, -d.x)));
	float fw = max(length(fwidth(q)), 1e-5);
	float needle = clamp((0.016 - 0.018 * along - off) / fw + 0.5, 0.0, 1.0) * step(-0.08, along) * step(along, 0.40);
	c = mix(c, vec3(1.0, 0.22, 0.02), needle);
	return mix(c, vec3(0.012), clamp((0.055 - length(q)) / fw + 0.5, 0.0, 1.0));
}

void fragment() {
	int k = int(v_kind + 0.5);
	float ao = COLOR.a;
	vec3 p = v_rest;
	vec3 alb = to_linear(COLOR.rgb);
	float rough = 0.5;
	float metal = 0.0;
	float coat = 0.0;
	float coat_rough = 0.03;
	float spec = 0.5;
	vec3 emit = vec3(0.0);
	vec3 bump = vec3(0.0); // a slope in the car's frame, taken off the normal
	float fw = length(fwidth(p)); // metres a pixel
	vec3 rn = normalize(v_n);
	float dusty = 1.0;
	if (k <= 2) {
		// paint under clear lacquer: the colour, the flakes, what is printed on it
		// (the film curve makes bright colours paler: a red would turn pink, so the paint is mixed deeper; white stays white)
		alb *= pow(k == 0 ? body_paint(p) : k == 1 ? accent : stripe, vec3(1.45));
		metal = k == 2 ? 0.05 : 0.35;
		rough = 0.42;
		coat = 1.0;
		coat_rough = 0.015;
		if (k == 0) {
			for (int i = 0; i < decal_count; i++) {
				vec4 a = decal_a[i];
				vec4 c = decal_c[i];
				vec2 q;
				float lim;
				if (c.x < 0.5) {
					q = vec2((a.x - p.z) * sign(p.x), a.y - p.y);
					lim = abs(rn.x) > 0.45 ? abs(p.x) : -1.0;
				} else {
					q = c.x < 1.5 ? vec2(p.x - a.x, p.z - a.y) : vec2(a.x - p.x, a.y - p.z);
					lim = rn.y > 0.4 ? p.y : -1.0;
				}
				q /= a.zw;
				if (max(abs(q.x), abs(q.y)) < 1.0 && lim >= c.y && lim <= c.z) {
					vec4 b = decal_b[i];
					vec2 at = vec2(mix(b.x, b.y, q.x * 0.5 + 0.5), mix(b.z, b.w, q.y * 0.5 + 0.5));
					float lod = log2(max(fw / (a.z * 2.0) * (b.y - b.x) * 2048.0, 0.5));
					vec4 t = textureLod(atlas, at, lod * 0.75);
					alb = mix(alb, t.rgb, t.a);
					metal *= 1.0 - t.a;
				}
			}
		}
		float near = clamp(1.6 - fw / 0.0011, 0.0, 1.0);
		if (near > 0.0 && metal > 0.1) {
			vec3 cell = floor(p * 1500.0);
			float h = hash1(cell);
			float h2 = hash1(cell + 7.0);
			bump += (vec3(h, h2, fract(h * 7.3 + h2)) - 0.5) * 0.22 * near;
			alb *= 1.0 + (h * h * h - 0.25) * 0.9 * near;
		}
	} else if (k == 3 || k == 22) {
		// gloss (helmet, lacquered parts) and the visor's dark mirror
		rough = k == 22 ? 0.12 : 0.3;
		coat = 1.0;
		if (k == 22) {
			float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			alb = mix(vec3(0.05, 0.12, 0.28), vec3(0.45, 0.16, 0.10), smoothstep(0.15, 0.75, f)) * 0.8;
			metal = 0.85;
			coat_rough = 0.01;
			dusty = 0.2;
		}
	} else if (k == 4) {
		rough = 0.82;
		spec = 0.3;
	} else if (k == 5) {
		metal = 1.0;
		rough = 0.27;
	} else if (k == 6) {
		// carbon fibre: a 2 x 2 twill under lacquer
		vec3 an = abs(rn);
		vec2 q = an.y > an.x && an.y > an.z ? p.xz : an.x > an.z ? p.zy : p.xy;
		q /= 0.0055;
		float near = clamp(1.35 - fw / 0.0032, 0.0, 1.0);
		float warp = step(2.0, mod(floor(q.x) - floor(q.y), 4.0));
		float t = warp > 0.5 ? fract(q.x) : fract(q.y);
		vec3 ax1 = an.y > an.x && an.y > an.z ? vec3(1, 0, 0) : an.x > an.z ? vec3(0, 0, 1) : vec3(1, 0, 0);
		vec3 ax2 = an.y > an.x && an.y > an.z ? vec3(0, 0, 1) : vec3(0, 1, 0);
		bump += (warp > 0.5 ? ax1 * (t - 0.5) * 0.55 + ax2 * 0.16 : ax2 * (t - 0.5) * 0.55 - ax1 * 0.16) * near;
		alb = alb * mix(1.0, warp > 0.5 ? 1.75 : 0.7, near) * 1.1;
		metal = 0.35;
		rough = 0.36;
		coat = 0.9;
		coat_rough = 0.05;
	} else if (k == 7) {
		rough = 0.05;
		metal = 0.75;
	} else if (k == 8) {
		alb = vec3(0.9);
		rough = 0.2;
		emit = vec3(1.0, 0.93, 0.82) * head_glow;
	} else if (k == 9) {
		alb = vec3(0.06, 0.002, 0.002);
		rough = 0.25;
		coat = 1.0;
		emit = vec3(1.0, -0.11, -0.045) * tail_glow * 1.3; // (as car.gdshader: a little negative green keeps it red)
	} else if (k == 10) {
		// rubber: the tread scrubbed and grained, the sides smoother and a little greyer
		float r = p.z > 0.0 ? length(p.zy - axles.xy) / axles.y : length(p.zy - axles.zw) / axles.w;
		float tread = smoothstep(0.955, 0.99, r);
		float near = clamp(1.3 - fw / 0.003, 0.0, 1.0);
		float g = vnoise(p * 420.0) * 0.6 + vnoise(p * vec3(900.0, 140.0, 140.0)) * 0.4;
		alb = mix(vec3(0.021), vec3(0.030) * (0.75 + 0.5 * vnoise(p * vec3(26.0, 9.0, 9.0))), tread);
		alb *= 1.0 + (g - 0.5) * 0.7 * near * tread;
		rough = mix(0.62, 0.88, tread) + (g - 0.5) * 0.12 * near;
		spec = 0.35;
	} else if (k == 11) {
		// cloth: soft wrinkles across the rest shape, a fine weave
		vec3 w = p * 21.0 + vec3(sin(p.y * 37.0 + p.z * 11.0), sin(p.z * 31.0 + p.x * 17.0), sin(p.x * 29.0 + p.y * 13.0)) * 0.9;
		float e = 0.35;
		float n0 = abs(vnoise(w) - 0.5);
		vec3 g = vec3(abs(vnoise(w + vec3(e, 0, 0)) - 0.5), abs(vnoise(w + vec3(0, e, 0)) - 0.5), abs(vnoise(w + vec3(0, 0, e)) - 0.5)) - n0;
		bump += g * 0.95;
		alb *= 0.94 + 0.10 * smoothstep(0.0, 0.16, n0);
		float near = clamp(1.4 - fw / 0.0009, 0.0, 1.0);
		vec3 th = sin(p * 3600.0);
		alb *= 1.0 + (th.x * th.y + th.y * th.z) * 0.07 * near;
		rough = 0.93;
		spec = 0.25;
	} else if (k == 12) {
		rough = 0.55;
		spec = 0.45;
	} else if (k == 13) {
		metal = 1.0;
		rough = 0.30 + 0.08 * vnoise(p * vec3(60.0, 900.0, 900.0));
	} else if (k == 14) {
		// a brake disc: rings from the pads, heat
		float r = p.z > 0.0 ? length(p.zy - axles.xy) : length(p.zy - axles.zw);
		float near = clamp(1.4 - fw / 0.0016, 0.0, 1.0);
		float ring = vnoise(vec3(r * 1400.0, 0.5, 0.5));
		metal = 0.95;
		alb *= mix(1.0, 0.7 + 0.6 * ring, near);
		rough = 0.34 + 0.1 * ring * near;
		emit = vec3(1.0, 0.13, 0.015) * brake_heat * brake_heat * 2.2;
	} else if (k == 15) {
		metal = 1.0;
		rough = 0.07;
		emit = vec3(1.0, 0.93, 0.82) * max(head_glow - 1.6, 0.0) * 0.12;
	} else if (k == 16) {
		alb = vec3(0.004);
		rough = 0.12;
		if (v_atlas.x >= 2.9999) { // a round instrument, lit from behind
			vec3 c = dial(v_atlas);
			alb = c * 0.5;
			rough = 0.25;
			emit = c * 0.22;
		} else if (v_atlas.x >= 1.9999) { // a shift light
			float t = (v_atlas.x - 2.0);
			float on = step(t * 0.55 + 0.42, show_revs);
			vec3 c = t < 0.34 ? vec3(0.03, 1.0, 0.15) : t < 0.67 ? vec3(1.0, 0.05, 0.02) : vec3(0.12, 0.25, 1.0);
			alb = c * 0.10;
			emit = c * on * 3.0;
		} else {
			emit = display(v_atlas) * 0.9;
		}
	} else if (k == 18) {
		metal = 1.0;
		rough = 0.02;
		alb = vec3(0.86, 0.89, 0.92);
	} else if (k == 21) {
		// a grille: diamond holes, dark behind
		vec2 q = v_atlas;
		q = vec2(q.x + q.y, q.x - q.y);
		vec2 f = abs(fract(q) - 0.5);
		float wire = smoothstep(0.34, 0.40, max(f.x, f.y));
		float avg = clamp(length(fwidth(q)) * 1.2, 0.0, 1.0);
		wire = mix(wire, 0.4, avg);
		alb *= mix(0.06, 1.0, wire);
		metal = 0.7 * wire;
		rough = 0.5;
		ao *= mix(0.4, 1.0, wire);
	}
	if (k != 16 && k != 21 && k > 2 && dot(v_atlas, vec2(1.0)) > 0.0) {
		vec4 t = texture(atlas, v_atlas);
		alb = mix(alb, t.rgb, t.a * (k == 10 ? 0.75 : 1.0));
		metal *= 1.0 - t.a;
	}
	// dirt: up from the road, more behind the wheels; brake dust on the rims
	if (dirt > 0.0 && dusty > 0.0 && k != 8 && k != 9 && k != 16) {
		float n = vnoise(p * vec3(9.0, 9.0, 5.0)) * 0.6 + vnoise(p * vec3(31.0, 31.0, 13.0)) * 0.4;
		float low = smoothstep(0.62 + 0.55 * max(dirt - 0.45, 0.0), 0.12, p.y + (n - 0.5) * 0.35);
		float behind = smoothstep(0.5, 0.0, abs(p.z + 0.55 - (p.z > 0.0 ? axles.x : axles.z))) * 0.5;
		float d = clamp((low * (0.45 + behind)) * (0.35 + n), 0.0, 1.0) * dirt * dusty;
		// (v8.2) a really dirty car: splashed up its tail and dusty on top, thick below
		if (dirt > 0.45) {
			float more = (dirt - 0.45) / 0.55;
			float tail = smoothstep(-0.9, -2.3, p.z) * smoothstep(1.25, 0.3, p.y);
			d = clamp(d * (1.0 + 0.7 * more) + more * dusty * (0.55 * tail * smoothstep(0.25, 0.7, n) + 0.16 * n), 0.0, 0.95);
		}
		if (k == 13 || k == 5) {
			float r = p.z > 0.0 ? length(p.zy - axles.xy) : length(p.zy - axles.zw);
			d = max(d, dirt * 0.5 * n * step(r, 0.30) * step(0.55, abs(p.x)));
		}
		alb = mix(alb, dirt_color, d);
		rough = mix(rough, 0.9, d);
		metal *= 1.0 - d;
		coat *= 1.0 - d;
	}
	if (dot(bump, bump) > 0.0) {
		vec3 b = bump - rn * dot(bump, rn);
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(b, 0.0)).xyz);
	}
	ALBEDO = alb * mix(1.0, ao, metal * 0.8);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec * mix(0.3, 1.0, ao);
	CLEARCOAT = coat * smoothstep(0.1, 0.6, ao);
	CLEARCOAT_ROUGHNESS = coat_rough;
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = emit;
}

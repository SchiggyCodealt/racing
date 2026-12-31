// town_house.gdshader (v8.4): the ordinary houses, barns and sheds of the real circuits: one small mesh of coded corners (town_built.gd, house()),
// put in shape here, so that thousands of them cost a few draw calls and some kilobytes.
//   INSTANCE_CUSTOM   width (along the ridge), depth, height of the walls, height of the roof (m); depth < 0: a hipped roof
//   COLOR             the wall's colour (linear); a = wall + 8 x roof + 128 x seed (0 .. 15)
// wall: 0 brick, 1 plaster, 2 plaster with a storey of dark boards above, 3 rubble stone, 4 sheet (industry), 5 boards (barn), 6 plaster with shutters, 7 bands of glass
// roof: 0 red tiles, 1 slates, 2 grey sheet, 3 brown tiles, 4 dark tiles, 5 old mottled tiles, 6 flat felt, 7 pale sheet
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;

varying flat vec4 size;
varying flat vec4 what;      // wall, roof, seed, part
varying flat vec3 tint;
varying vec3 wpos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float inside(float x, float a, float b, float w) {
	return clamp(min(x - a, b - x) / max(w, 1e-4) + 0.5, 0.0, 1.0);
}

void vertex() {
	int part = int(UV2.x + 0.5);
	float k = COLOR.a;
	float wall = mod(k, 8.0);
	float roof = mod(floor(k / 8.0), 16.0);
	float seed = floor(k / 128.0);
	float hip = INSTANCE_CUSTOM.y < 0.0 ? 1.0 : 0.0;
	float w = INSTANCE_CUSTOM.x * 0.5;
	float d = abs(INSTANCE_CUSTOM.y) * 0.5;
	float H = INSTANCE_CUSTOM.z;
	float R = INSTANCE_CUSTOM.w;
	float flat_ = R < 0.25 ? 1.0 : 0.0;
	float e = flat_ > 0.5 ? 0.0 : (wall == 4.0 ? 0.25 : (wall == 2.0 || wall == 5.0 ? 0.95 : 0.5));
	float slope = R / d;
	float eave = H - e * slope + 0.14;
	vec3 c = VERTEX;
	vec3 p = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec2 uv = vec2(0.0);
	if (part == 0) {
		p = vec3(c.x * w, c.y > 0.5 ? H : -2.5, c.z * d);
		n = vec3(0.0, 0.0, c.z);
		t = vec3(c.z, 0.0, 0.0);
		uv = vec2(c.x * c.z * w + w, p.y);
	} else if (part == 1) {
		p = vec3(c.x * w, c.y < 0.5 ? -2.5 : (c.y < 1.5 ? H : H + R * (1.0 - hip)), c.z * d);
		n = vec3(c.x, 0.0, 0.0);
		t = vec3(0.0, 0.0, -c.x);
		uv = vec2(-c.z * c.x * d + d, p.y);
	} else if (part == 2) {
		float x = w + e - hip * c.y * min(d + e, w + e - 0.1);
		p = vec3(c.x * x, c.y > 0.5 ? H + R + 0.14 : eave, c.z * (d + e) * (1.0 - c.y));
		n = normalize(vec3(0.0, d, c.z * R));
		t = vec3(c.z, 0.0, 0.0);
		uv = vec2(c.x * c.z * x, c.y * length(vec2(d + e, R + e * slope)));
	} else if (part == 3) {
		float x = w + e - c.y * min(d + e, w + e - 0.1);
		p = hip > 0.5 ? vec3(c.x * x, c.y > 0.5 ? H + R + 0.14 : eave, c.z * (d + e)) : vec3(0.0, H * 0.5, 0.0);
		n = normalize(vec3(c.x * R, d, 0.0));
		t = vec3(0.0, 0.0, -c.x);
		uv = vec2(-c.z * c.x * (d + e), c.y * length(vec2(d + e, R + e * slope)));
	} else if (part == 4) {
		p = vec3(c.x * (w + e), eave - (1.0 - c.y) * 0.2, c.z * (d + e));
		n = vec3(0.0, 0.0, c.z);
		t = vec3(c.z, 0.0, 0.0);
		uv = vec2(p.x, c.y * 0.2);
	} else if (part == 5) {
		float ridge = mod(c.y, 2.0);
		float low = c.y > 1.5 ? 0.24 : 0.0;
		p = hip > 0.5 ? vec3(0.0, H * 0.5, 0.0) : vec3(c.x * (w + e), (ridge > 0.5 ? H + R + 0.14 : eave) - low, c.z * (d + e) * (1.0 - ridge));
		n = vec3(c.x, 0.0, 0.0);
		t = vec3(0.0, 0.0, -c.x);
		uv = vec2(p.z, low);
	} else if (part == 6) {
		p = vec3(c.x * (w + e), eave - 0.2, c.z * (c.y > 0.5 ? d + e : d - 0.05));
		n = vec3(0.0, -1.0, 0.0);
		uv = p.xz;
	} else {
		float there = (wall == 4.0 || wall == 5.0 || wall == 7.0 || flat_ > 0.5 || w < 3.0) ? 0.0 : 1.0;
		float sx = mod(seed, 2.0) < 0.5 ? 1.0 : -1.0;
		vec3 o = vec3(sx * (w - (hip > 0.5 ? d : 1.0)) * 0.72, 0.0, (mod(seed, 3.0) - 1.0) * d * 0.28);
		p = o + vec3(c.x * 0.34, c.y > 0.5 ? H + R + 1.0 : H, c.z * 0.5);
		p = mix(vec3(0.0, H * 0.5, 0.0), p, there);
		n = vec3(0.0, 1.0, 0.0);
		uv = vec2(c.x * 0.4 + c.z * 0.5, p.y);
	}
	VERTEX = p;
	NORMAL = n;
	TANGENT = t;
	BINORMAL = cross(n, t);
	UV = uv;
	size = vec4(w * 2.0, d * 2.0, H, R);
	what = vec4(wall, mod(roof, 8.0), seed, float(part));
	tint = COLOR.rgb;
	wpos = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
}

void layer(float l, float tile, vec2 p, inout vec3 alb, inout vec3 nm, inout float ro, float bump) {
	vec3 t = vec3(p.x / tile, -p.y / tile, l);
	alb *= texture(tex_alb, t).rgb / 0.6;
	vec4 d = texture(tex_det, t);
	nm = normalize(vec3((d.rg * 2.0 - 1.0) * bump, 1.0));
	ro = d.b;
	alb *= mix(1.0, d.a, 0.5);
}

void brick(vec2 p, vec2 w, inout vec3 alb, inout float ro) {
	float row = floor(p.y / 0.075);
	vec2 q = vec2(p.x / 0.225 + mod(row, 2.0) * 0.5, p.y / 0.075);
	vec2 id = floor(q);
	vec2 f = fract(q);
	float far = smoothstep(0.12, 0.6, max(w.y / 0.075, w.x / 0.225));
	float k = hash(id);
	float m = inside(f.x, 0.03, 0.97, w.x / 0.225) * inside(f.y, 0.08, 0.92, w.y / 0.075);
	vec3 b = alb * (0.72 + 0.5 * k);
	alb = mix(mix(vec3(0.42, 0.39, 0.34), b, m), alb * 1.0, far);
	ro = 0.85;
}

void boards(vec2 p, vec2 w, float wide, inout vec3 alb) {
	float b = floor(p.x / wide);
	float k = hash(vec2(b, 4.0));
	float far = smoothstep(0.15, 0.7, w.x / wide);
	float grain = texture(tex_noise, vec2(p.x * 1.3 + k, p.y * 0.06)).r;
	alb *= mix(0.68 + 0.4 * k + (grain - 0.5) * 0.5, 0.9, far);
	alb *= mix(mix(0.45, 1.0, inside(fract(p.x / wide), 0.04, 0.96, w.x / wide)), 0.92, far);
}

void fragment() {
	int part = int(what.w + 0.5);
	int wall = int(what.x + 0.5);
	int roof = int(what.y + 0.5);
	float seed = what.z + floor(tint.r * 97.0) + size.x;
	vec2 p = UV;
	vec2 w = max(fwidth(p), vec2(1e-4));
	vec3 alb = tint;
	vec3 nm = vec3(0.0, 0.0, 1.0);
	vec3 em = vec3(0.0);
	float ro = 0.8;
	float sp = 0.35;
	float me = 0.0;
	vec4 big = texture(tex_noise, wpos.xz * 0.031 + wpos.y * 0.043);
	vec4 run = texture(tex_noise, vec2((wpos.x + wpos.z) * 0.41, wpos.y * 0.035));
	vec3 wood = mix(vec3(0.10, 0.052, 0.026), vec3(0.17, 0.105, 0.06), hash(vec2(seed, 2.0)));
	if (part <= 1) {
		float wide = part == 0 ? size.x : size.y;
		float H = size.z;
		bool up = wall == 2 && p.y > min(2.9, H * 0.55) || (part == 1 && p.y > H && (wall == 2));
		bool shed = wall == 4 || wall == 5;
		if (wall == 0) {
			brick(p, w, alb, ro);
		} else if (wall == 3) {
			layer(3.0, 2.0, p, alb, nm, ro, 1.0);
		} else if (wall == 4) {
			float a = p.x / 0.3 * 6.2832;
			float far = smoothstep(0.1, 0.4, w.x / 0.3);
			nm = normalize(vec3(cos(a) * 0.4 * (1.0 - far), 0.0, 1.0));
			ro = 0.5;
			alb = mix(alb, vec3(0.32, 0.30, 0.28), step(p.y, 1.1) * step(mod(seed, 3.0), 1.5));
		} else if (wall == 5) {
			alb = wood * 1.15;
			boards(p, w, 0.22, alb);
		} else {
			layer(0.0, 2.5, p, alb, nm, ro, 0.6);
		}
		if (up) {
			alb = wood;
			nm = vec3(0.0, 0.0, 1.0);
			boards(p, w, 0.2, alb);
			ro = 0.8;
		}
		alb = mix(alb, alb * vec3(0.62, 0.58, 0.52), smoothstep(0.7, 0.0, p.y) * (wall == 4 ? 0.3 : 0.6) * (0.5 + run.r));
		// ---- windows and doors: a bay about every 2.7 m, storeys of about 2.8 m
		float n = max(1.0, floor(wide / (shed ? 5.0 : (wall == 7 ? 1.6 : 2.7))));
		float bay = wide / n;
		float st = max(1.0, floor(H / 2.6 + 0.35));
		float sh = shed ? H : H / st;
		vec2 id = floor(vec2(p.x / bay, p.y / sh));
		vec2 q = vec2((fract(p.x / bay) - 0.5) * bay, (p.y / sh - id.y) * sh);
		float k = hash(id + vec2(seed, float(part) * 7.0 + NORMAL.x));
		float face = hash(vec2(seed, float(part)));
		bool loft = part == 1 && p.y > H;
		if (loft) {      // one small window under the gable
			q = vec2(p.x - wide * 0.5, p.y - H + 0.55);
			k = size.w > 2.2 ? 0.5 : 2.0;
			id = vec2(0.0, 9.0);
		}
		vec2 hs = wall == 7 ? vec2(bay * 0.5 - 0.04, sh * 0.36) : vec2(min(0.52, bay * 0.25), min(0.66, sh * 0.25));
		float mid = wall == 7 ? sh * 0.52 : (loft ? 1.15 : min(1.6, sh * 0.56));
		bool door = false;
		if (shed) {
			door = k < (wall == 4 ? 0.34 : 0.4) && p.y > -0.5;
			hs = door ? vec2(min(1.9, bay * 0.4), min(1.9, H * 0.4)) : vec2(bay * 0.4, 0.35);
			mid = door ? hs.y : H * 0.74;
			if (loft || (!door && wall == 5) || (!door && k > 0.72)) k = 2.0;
		} else if (!loft && id.y < 0.5 && (face < 0.7 && part == 0) && id.x == floor(n * (0.25 + 0.5 * hash(vec2(seed, 5.0)))) && wall != 7) {
			door = true;
			hs = vec2(0.5, 1.05);
			mid = 1.07;
		} else if (wall != 7 && k > (part == 1 ? 0.72 : 0.9) && !loft) {
			k = 2.0;
		}
		float win = k < 1.5 && p.y > 0.0 ? inside(q.x, -hs.x, hs.x, w.x) * inside(q.y, mid - hs.y, mid + hs.y, w.y) : 0.0;
		float rim = k < 1.5 && p.y > 0.0 && wall != 7 ? inside(q.x, -hs.x - 0.09, hs.x + 0.09, w.x) * inside(q.y, mid - hs.y - 0.09, mid + hs.y + 0.09, w.y) : 0.0;
		float far = smoothstep(0.12, 0.5, max(w.x, w.y));
		if ((wall == 6 || wall == 2) && !door && k < 1.5) {      // shutters, folded back
			vec3 sc = mix(vec3(0.10, 0.17, 0.20), vec3(0.20, 0.06, 0.04), step(0.4, hash(vec2(seed, 9.0))));
			sc = mix(sc, vec3(0.42, 0.44, 0.42), step(0.7, hash(vec2(seed, 9.0))));
			sc = wall == 2 ? vec3(0.05, 0.12, 0.06) : sc;
			float s = inside(abs(q.x), hs.x + 0.08, hs.x + 0.56, w.x) * inside(q.y, mid - hs.y, mid + hs.y, w.y) * step(-0.0, p.y);
			alb = mix(alb, sc * (0.8 + 0.2 * step(0.5, fract(q.y / 0.09))), s * (loft ? 0.0 : 1.0));
		}
		vec3 frame = wall == 7 ? vec3(0.2) : (wall == 2 ? vec3(0.36, 0.25, 0.15) : vec3(0.62, 0.61, 0.58));
		alb = mix(alb, frame, rim);
		if (door) {
			vec3 dc = shed ? (wall == 4 ? mix(vec3(0.5, 0.51, 0.52), tint, 0.4) : wood * 0.55) : mix(vec3(0.05, 0.09, 0.07), vec3(0.22, 0.05, 0.03), hash(vec2(seed, 3.0)));
			alb = mix(alb, dc * (0.82 + 0.18 * step(0.12, fract(q.y / (shed ? 0.5 : 0.7)))), win);
			ro = mix(ro, 0.5, win);
		} else {
			float bar = max(inside(abs(q.x), -0.025, 0.025, w.x), inside(abs(q.y - mid - hs.y * 0.25), -0.02, 0.02, w.y)) * (1.0 - far) * (wall == 7 ? 0.0 : 1.0);
			vec3 V = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.1));
			vec2 h = q - V.xy / V.z * 0.6;
			float curtain = 0.5 * inside(abs(h.x), hs.x * 0.55, 2.0, 0.1) * step(0.35, hash(id + seed));
			vec3 glass = mix(vec3(0.022, 0.026, 0.03), vec3(0.34, 0.32, 0.29), curtain);
			alb = mix(alb, mix(glass, frame, bar), win);
			float lit = step(1.0 - 0.3 * night, hash(id + seed * 1.7));
			em = vec3(1.0, 0.62, 0.3) * win * (1.0 - bar) * lit * night * 1.6;
			ro = mix(ro, 0.08, win * (1.0 - bar));
			sp = mix(sp, 0.8, win);
			nm = mix(nm, vec3(0.0, 0.0, 1.0), win);
		}
		float d = clamp(0.3 * smoothstep(0.5, 0.85, run.r) + 0.3 * smoothstep(0.45, 0.8, big.g), 0.0, 0.5) * (1.0 - win);
		alb = mix(alb, alb * vec3(0.6, 0.56, 0.5), d);
	} else if (part == 7) {
		alb = wall == 1 || wall == 6 || wall == 2 ? vec3(0.45, 0.42, 0.38) : vec3(0.26, 0.12, 0.075);
		if (wall == 0 || wall == 3) brick(p, w, alb, ro);
		alb *= 0.75 + 0.4 * big.r;
		NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	} else if (part >= 4) {
		alb = wall == 2 || wall == 5 ? wood * 0.9 : (wall == 4 ? tint * 0.7 : vec3(0.5, 0.49, 0.46));
		if (part == 6) alb *= 0.6;
		ro = 0.7;
	} else {
		vec3 rc[8] = {vec3(0.27, 0.098, 0.052), vec3(0.085, 0.09, 0.10), vec3(0.30, 0.31, 0.32), vec3(0.16, 0.085, 0.055), vec3(0.075, 0.068, 0.064), vec3(0.235, 0.115, 0.066), vec3(0.17, 0.17, 0.165), vec3(0.52, 0.53, 0.53)};
		alb = rc[roof] * (0.82 + 0.36 * hash(vec2(seed, 11.0)));
		if (roof == 1) {
			layer(8.0, 1.8, p, alb, nm, ro, 1.0);
		} else if (roof == 2 || roof == 7) {
			float a = p.x / 0.33 * 6.2832;
			float far = smoothstep(0.1, 0.4, w.x / 0.33);
			nm = normalize(vec3(cos(a) * 0.4 * (1.0 - far), 0.0, 1.0));
			ro = 0.45;
			me = 0.1;
			alb *= 0.9 + 0.2 * step(0.93, hash(floor(vec2(p.x / 1.0, p.y / 3.0)) + seed));
		} else if (roof == 6) {
			layer(6.0, 3.0, p, alb, nm, ro, 0.6);
			ro = 0.9;
		} else {
			layer(5.0, 2.2, p, alb, nm, ro, 1.0);
			if (roof == 5) alb *= 0.7 + 0.75 * texture(tex_noise, p * 0.13 + seed).r;
			ro = 0.85;
		}
		float moss = smoothstep(0.5, 0.85, big.b * 0.5 + run.g * 0.6) * (roof == 2 || roof == 7 ? 0.25 : 0.5);
		alb = mix(alb, vec3(0.085, 0.088, 0.055), moss * 0.6);
	}
	ALBEDO = alb;
	if (part != 7) {
		NORMAL = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	}
	ROUGHNESS = ro;
	SPECULAR = sp;
	METALLIC = me;
	EMISSION = em;
}

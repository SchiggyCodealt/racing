// town_facade.gdshader (v8.3): the walls of ordinary houses in the towns: world/shaders/real_facade.gdshader (see there for how a wall is
// made and what its vertices carry) with evenings and nights: every window has its own light, shops and their signs shine, and windows
// too far away to be drawn one by one still add up to the same light. By day (evening 0) it looks as in Monaco.
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sign : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_shop : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D styles : filter_nearest, repeat_disable;
uniform float evening = 0.0;   // 0..1: how many rooms are lit
uniform float shine = 0.0;     // energy of shop fronts and signs
uniform float street = 0.0;    // light of the street lamps on the lower storeys

varying flat vec4 c0;
varying flat vec4 c1;
varying flat vec4 c2;
varying flat vec4 tint;
varying vec3 wpos;
// fragment -> light: the way to the edges of the hole this point lies in (left, right, down, up), its depth, the wall's axes
varying vec4 f_edge;
varying float f_deep;
varying vec3 f_t;
varying vec3 f_b;
varying vec3 f_n;

struct Surf {
	vec3 alb;
	vec3 n;      // in the wall's frame: right, up, out
	float ro;
	float ao;
	float sp;
	vec3 em;
};

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float inside(float x, float a, float b, float w) {
	return clamp(min(x - a, b - x) / w + 0.5, 0.0, 1.0);
}

float rect(vec2 q, vec4 r, vec2 w) {   // r = x0, x1, y0, y1
	return inside(q.x, r.x, r.y, w.x) * inside(q.y, r.z, r.w, w.y);
}

// How much of a pixel a repeated line of width l and period s covers at x (fades to its mean when far).
float line(float x, float s, float l, float w) {
	float d = abs(fract(x / s + 0.5) - 0.5) * s;
	return mix(clamp((l * 0.5 - d) / w + 0.5, 0.0, 1.0), l / s, smoothstep(0.25, 0.7, w / s));
}

Surf mixs(Surf a, Surf b, float t) {
	a.alb = mix(a.alb, b.alb, t);
	a.n = mix(a.n, b.n, t);
	a.ro = mix(a.ro, b.ro, t);
	a.ao = mix(a.ao, b.ao, t);
	a.sp = mix(a.sp, b.sp, t);
	a.em = mix(a.em, b.em, t);
	return a;
}

bool balcony(float p, float b, float nb, float f, float nf) {   // the same rule as city_walls.gd has_balcony()
	if (p < 0.5) return false;
	if (p < 1.5) return true;
	if (p < 2.5) return mod(b < nb * 0.5 ? b : nb - 1.0 - b, 2.0) < 0.5;
	float c = abs(b - (nb - 1.0) * 0.5);
	if (p < 3.5) return c <= max(0.5, nb / 6.0);
	if (p < 4.5) return true;
	if (p < 5.5) return f < 0.5 || f > nf - 1.5 || c <= max(0.5, nb / 6.0);
	return true;
}

// Louvred or slatted leaf: colour, slats as relief.
Surf leaf(vec3 col, vec2 q, float period, float w, float ao) {
	float s = fract(q.y / period);
	float far = smoothstep(0.2, 0.6, w / period);
	Surf r;
	r.alb = col * mix(0.62 + 0.45 * s, 0.85, far);
	r.n = normalize(vec3(0.0, mix((s - 0.5) * 1.1, 0.0, far), 1.0));
	r.ro = 0.6;
	r.ao = ao;
	r.sp = 0.4;
	r.em = vec3(0.0);
	return r;
}

// What is behind and in front of a pane. g: metres from the opening's bottom middle; size; k: seeds of this window;
// pz: sideways shift of the view ray for a metre of depth; room: bay width, storey height, depth.
Surf glazing(vec2 g, vec2 size, vec3 k, vec2 pz, vec2 w, vec4 s1, vec3 frame_col, vec4 s10, vec3 room, float lamp) {
	Surf r;
	// the room: a box behind the glass
	vec3 ro = vec3(g.x + (k.y - 0.5) * 0.8, g.y + 0.1, 0.0);
	vec3 rd = vec3(-pz, 1.0);
	float tx = (sign(rd.x) * room.x * 0.62 - ro.x) / (abs(rd.x) < 1e-3 ? 1e-3 : rd.x);
	float ty = ((rd.y > 0.0 ? room.y - 0.25 : 0.0) - ro.y) / (abs(rd.y) < 1e-3 ? 1e-3 : rd.y);
	float t = min(min(max(tx, 0.0), max(ty, 0.0)), room.z);
	vec3 h = ro + rd * t;
	vec3 wallc = mix(vec3(0.42, 0.36, 0.28), vec3(0.5, 0.5, 0.48), k.x);
	vec3 rc = t == room.z ? wallc * 0.8 : (ty < tx ? (rd.y > 0.0 ? vec3(0.55) : vec3(0.2, 0.13, 0.08)) : wallc);
	// something stands in it: a dark shape on the back wall, a lamp
	float thing = step(0.45, k.z) * step(abs(h.x - (k.y - 0.5) * room.x * 0.6), 0.55) * step(h.y, 1.1 + k.x) * step(room.z * 0.55, h.z);
	rc *= mix(1.0, 0.35, thing);
	float day = 0.55 / (1.0 + 0.55 * h.z * h.z);
	r.em = rc * lamp * (0.5 + 0.5 * k.x) * mix(vec3(1.0, 0.66, 0.36), mix(vec3(1.0, 0.86, 0.68), vec3(0.62, 0.8, 1.0), step(0.93, k.y)), step(0.55, k.x));
	r.alb = rc * day;
	// curtains, a hand behind the glass: drawn to the sides, or nets across
	vec2 cq = g - pz * 0.14;
	float draw = k.z * size.x * 0.5;
	float has = step(1.0 - s10.x, k.x);
	float net = step(0.72, k.y);
	float cov = has * max(clamp((abs(cq.x) - draw) / w.x + 0.5, 0.0, 1.0), net * 0.75);
	float fold = 0.5 + 0.5 * sin(cq.x * 46.0 + sin(cq.x * 17.0 + k.x * 9.0) * 2.0);
	vec3 cloth = mix(vec3(0.62, 0.59, 0.53), mix(vec3(0.5, 0.42, 0.32), vec3(0.6, 0.6, 0.6), k.y), step(0.6, fract(k.x * 7.0)));
	r.alb = mix(r.alb, cloth * mix(0.55 + 0.45 * fold, 0.78, smoothstep(0.02, 0.08, w.x)), cov);
	r.em = mix(r.em, cloth * lamp * 0.42 * vec3(1.0, 0.68, 0.38), cov);
	r.alb *= mix(vec3(1.0), vec3(0.62, 0.74, 0.76), s10.y);
	// every pane hangs a little differently, so each mirrors another piece of the sky
	float panes = max(1.0, s1.y);
	float pw = size.x / panes;
	float pi = floor((g.x + size.x * 0.5) / pw);
	vec2 tilt = vec2(hash(vec2(k.x * 91.0, pi)), hash(vec2(pi, k.y * 77.0))) - 0.5;
	vec4 wob = texture(tex_noise, g * 0.13 + k.xy);
	r.n = normalize(vec3(tilt * 0.03 + (wob.rg - 0.5) * 0.022, 1.0));
	r.ro = 0.045;
	r.sp = 0.9;
	r.ao = 1.0;
	// frame, uprights, glazing bars
	float fw = s1.w;
	float px = fract((g.x + size.x * 0.5) / pw) * pw;
	float bars = 1.0 - inside(px, fw * (pi < 0.5 ? 1.0 : 0.5), pw - fw * (pi > panes - 1.5 ? 1.0 : 0.5), w.x);
	bars = max(bars, 1.0 - inside(g.y, fw, size.y - fw, w.y));
	if (s1.z > 0.5) {
		float step_y = (size.y - 0.55 * step(1.5, s1.z)) / s1.z;
		bars = max(bars, 0.8 * line(g.y - (size.y > 2.0 ? 0.55 : 0.0), step_y, 0.03, w.y) * step(0.5, g.y));
		bars = max(bars, inside(g.y, 0.45, 0.52, w.y) * step(1.5, s1.z) * step(2.0, size.y));
	}
	Surf f;
	f.alb = frame_col;
	f.n = vec3(0.0, 0.0, 1.0);
	f.ro = 0.45;
	f.ao = 0.85;
	f.sp = 0.5;
	f.em = vec3(0.0);
	return mixs(r, f, bars);
}

// What is inside the 32 shops of tr_citysign (SIGNS in textures.py): the back wall (shelves, clothes, pictures, bar) and the
// display (0 dresses, 1 stands, 2 flowers, 3 tables, 4 none); and the eight that can stand on a terrace.
const int SHOP_WALL[32] = {0, 0, 3, 0, 3, 1, 2, 0, 3, 2, 2, 3, 3, 2, 2, 2, 0, 3, 0, 1, 3, 1, 3, 0, 2, 0, 0, 3, 0, 2, 1, 2};
const int SHOP_SHOW[32] = {1, 1, 3, 4, 3, 0, 2, 4, 3, 1, 4, 3, 3, 1, 4, 2, 1, 1, 4, 0, 1, 4, 3, 1, 2, 4, 1, 3, 1, 1, 0, 4};
const int CAFES[8] = {2, 4, 8, 11, 12, 17, 22, 27};

// A shop window: the lit room 4 m behind it, its display just behind the glass. x from the unit's middle, y from the floor.
Surf shopfront(vec2 g, float wide, float high, float tall, float unit, vec3 k, vec2 pz, vec2 w, vec3 frame_col, bool door, int id) {
	Surf r;
	const float deep = 4.0;
	vec2 b = g - pz * deep;
	float hw = max(unit * 0.5, 2.0);
	float pic = float(SHOP_WALL[id]);
	int show = SHOP_SHOW[id];
	vec3 rc;
	float z = deep;
	if (b.x > -hw && b.x < hw && b.y > 0.0 && b.y < tall) {
		vec2 t = vec2(fract(b.x / 3.0 + 0.5 + k.y), clamp(1.0 - b.y / tall, 0.01, 0.99));
		rc = textureGrad(tex_shop, (vec2(pic, 0.0) + t) / vec2(4.0, 2.0), vec2(w.x / 12.0, 0.0), vec2(0.0, w.y / (tall * 2.0))).rgb;
	} else {
		float tx = b.x < -hw ? (g.x + hw) / pz.x : (b.x > hw ? (g.x - hw) / pz.x : 1e3);
		float ty = b.y < 0.0 ? g.y / pz.y : (b.y > tall ? (g.y - tall) / pz.y : 1e3);
		z = clamp(min(tx, ty), 0.0, deep);
		vec2 h = g - pz * z;
		if (tx < ty) {
			vec2 t = vec2(fract(z / 3.0 + k.x), clamp(1.0 - h.y / tall, 0.01, 0.99));
			rc = textureGrad(tex_shop, (vec2(pic, 0.0) + t) / vec2(4.0, 2.0), vec2(w.x / 6.0, 0.0), vec2(0.0, w.y / 6.0)).rgb * 0.85;
		} else if (pz.y > 0.0) {
			rc = mix(vec3(0.24, 0.15, 0.09), vec3(0.4, 0.37, 0.33), step(0.5, k.z)) * (0.8 + 0.2 * step(0.5, fract(h.x * 0.8)));
		} else {
			vec2 l = abs(fract(vec2(h.x / 1.5, z / 1.3)) - 0.5);
			rc = vec3(0.55, 0.53, 0.5) + vec3(4.0, 3.4, 2.5) * step(max(l.x, l.y), 0.07);
		}
	}
	float day = 0.45 / (1.0 + 0.35 * z * z);
	r.alb = rc * (day + 0.06);
	r.em = rc * mix(vec3(1.0, 0.86, 0.66), vec3(0.85, 0.95, 1.0), step(0.7, k.z)) * (0.12 + 0.12 * k.y + shine * (0.5 + 0.9 * k.y) * step(0.12, k.x));
	if (!door && show < 4) {
		vec2 d = g - pz * 0.4;
		float dh = show == 3 ? 1.9 : 1.75;
		vec2 t = vec2(fract(d.x / 1.9 + k.x), 1.0 - (d.y - 0.32) / dh);
		if (t.y > 0.01 && t.y < 0.99) {
			vec4 dc = textureGrad(tex_shop, (vec2(float(show), 1.0) + t) / vec2(4.0, 2.0), vec2(w.x / 7.6, 0.0), vec2(0.0, w.y / (dh * 2.0)));
			r.alb = mix(r.alb, dc.rgb * 0.55, dc.a);
			r.em = mix(r.em, dc.rgb * (0.1 + 0.35 * shine), dc.a);
		}
	}
	vec4 wob = texture(tex_noise, g * 0.11 + k.xy);
	r.n = normalize(vec3((wob.rg - 0.5) * 0.02, 1.0));
	r.ro = 0.04;
	r.sp = 0.9;
	r.ao = 1.0;
	float x = g.x + wide * 0.5;
	float bars = inside(g.y, 2.2, 2.27, w.y) * step(2.7, high);
	if (door) bars = max(bars, inside(abs(x - wide * 0.5), 0.09, 0.12, w.x) * inside(g.y, 0.8, 1.5, w.y));
	Surf f;
	f.alb = frame_col;
	f.n = vec3(0.0, 0.0, 1.0);
	f.ro = 0.4;
	f.ao = 0.9;
	f.sp = 0.5;
	f.em = vec3(0.0);
	return mixs(r, f, bars);
}

void vertex() {
	c0 = CUSTOM0;
	c1 = CUSTOM1;
	c2 = CUSTOM2;
	tint = COLOR;
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	int row = int(c0.x + 0.5);
	vec4 s0 = texelFetch(styles, ivec2(0, row), 0);     // window: width, height, sill, reveal
	vec4 s1 = texelFetch(styles, ivec2(1, row), 0);     // mode, leaves, bars, frame width
	vec4 s2 = texelFetch(styles, ivec2(2, row), 0);     // frame colour, arch
	vec4 s3 = texelFetch(styles, ivec2(3, row), 0);     // surround: width, relief, trim share; ledge
	vec4 s4 = texelFetch(styles, ivec2(4, row), 0);     // shutters: kind, closed, half; guard rail
	vec4 s5 = texelFetch(styles, ivec2(5, row), 0);     // wall: layer, tile, bump, roughness
	vec4 s6 = texelFetch(styles, ivec2(6, row), 0);     // ground floor layer, rustication, band, quoins
	vec4 s7 = texelFetch(styles, ivec2(7, row), 0);     // trim colour, dirt
	vec4 s8 = texelFetch(styles, ivec2(8, row), 0);     // painted balconies: rail, depth, fins, slab
	vec4 s9 = texelFetch(styles, ivec2(9, row), 0);     // rail colour, crown band
	vec4 s10 = texelFetch(styles, ivec2(10, row), 0);   // curtains, glass tint, shine, blinds
	vec4 s11 = texelFetch(styles, ivec2(11, row), 0);   // shop opening: width share, fascia; ground floor tone
	vec3 T = normalize(TANGENT);
	vec3 B = normalize(BINORMAL);
	vec3 N = normalize(NORMAL);
	f_t = T;
	f_b = B;
	f_n = N;
	f_edge = vec4(1.0);
	f_deep = 0.0;
	vec2 p = UV;
	vec2 w = max(abs(dFdx(p)) + abs(dFdy(p)), vec2(5e-4));
	vec3 V = vec3(dot(VIEW, T), dot(VIEW, B), max(dot(VIEW, N), 0.04));
	vec2 pz = V.xy / V.z;
	float sh = c1.x;
	float line0 = c1.y;
	float top = c1.z;
	float real = floor(c1.w / 8.0);
	float gk = c1.w - real * 8.0;
	float seed = c0.y;
	float nb = c0.z;
	float bw = c0.w;
	float hg = UV2.x;
	float margin = UV2.y;
	float pat = floor(c2.a * 255.0 + 0.5);
	bool low = p.y < line0;
	float len = nb * bw;
	float end = min(p.x + margin, len + margin - p.x);
	vec2 sp = vec2(seed * 517.0, seed * 131.0);

	// ---- the wall itself
	float layer = low ? s6.x : s5.x;
	float tile = low && s6.x != s5.x ? 2.4 : s5.y;
	vec2 tuv = vec2(p.x, -p.y) / tile + sp;
	vec2 gx = dFdx(p) * vec2(1.0, -1.0) / tile;
	vec2 gy = dFdy(p) * vec2(1.0, -1.0) / tile;
	vec3 ta = textureGrad(tex_alb, vec3(tuv, layer), gx, gy).rgb / 0.6;
	vec4 td = textureGrad(tex_det, vec3(tuv, layer), gx, gy);
	vec3 trim = mix(s7.rgb, tint.rgb, 0.25);
	vec3 base = tint.rgb;
	vec4 m1 = texture(tex_noise, p * 0.021 + sp);
	vec4 m2 = texture(tex_noise, p * vec2(0.31, 0.027) + sp.yx);
	Surf wl;
	wl.n = vec3((td.rg * 2.0 - 1.0) * s5.z, 1.0);
	wl.ro = clamp(td.b * s5.w, 0.2, 1.0);
	wl.ao = td.a;
	wl.sp = 0.35;
	wl.em = vec3(0.0);
	float relief = 0.0;     // slope of drawn mouldings, up is +
	float reliefx = 0.0;
	float shade = 1.0;
	float is_trim = 0.0;
	if (low) {
		base *= s11.z;
		if (s6.y > 0.0) {   // rusticated blocks
			float y = line0 - p.y;
			float row_ = floor(y / s6.y);
			float fy = abs(fract(y / s6.y + 0.5) - 0.5) * s6.y;
			float xs = s6.y * 2.1;
			float fx = abs(fract(p.x / xs + 0.5 * mod(row_, 2.0) + 0.5) - 0.5) * xs;
			float far = smoothstep(0.02, 0.09, max(w.x, w.y));
			float g = 1.0 - smoothstep(0.012, 0.03 + w.y, min(fy, fx));
			shade *= mix(1.0 - 0.5 * g, 0.93, far);
			relief += mix((fract(y / s6.y + 0.5) - 0.5 > 0.0 ? -1.0 : 1.0) * (1.0 - smoothstep(0.02, 0.05, fy)) * 0.7, 0.0, far);
			base *= mix(1.0, 0.94 + 0.12 * hash(vec2(row_, floor(p.x / xs + 0.5 * mod(row_, 2.0)))), 1.0 - far * 0.5);
			is_trim = 0.35;
		}
	} else if (s1.x < 2.5) {
		if (s6.w > 0.0) {   // quoins
			float k = floor((p.y - line0) / 0.44);
			float qw = s6.w * (mod(k, 2.0) < 0.5 ? 1.0 : 0.68);
			float on = clamp((qw - end) / w.x + 0.5, 0.0, 1.0);
			float jy = abs(fract((p.y - line0) / 0.44 + 0.5) - 0.5) * 0.44;
			is_trim = max(is_trim, on);
			shade *= 1.0 - on * 0.4 * (1.0 - smoothstep(0.008, 0.02 + w.y, jy)) * (1.0 - smoothstep(0.05, 0.15, w.y));
			shade *= 1.0 - 0.22 * (1.0 - on) * (1.0 - smoothstep(0.0, 0.08, end - qw));
		}
	}
	if (s6.z > 0.0) {       // string courses: above the ground floor, under the top storey; the painted crown
		float y1 = p.y - line0;
		float y2 = p.y - (top - sh);
		float d1 = min(abs(y1), top - line0 > sh * 3.5 ? abs(y2 + 0.05) : 1e3);
		float yy = abs(y1) < abs(y2) ? y1 : y2 + 0.05;
		float on = clamp((s6.z * 0.5 - d1) / w.y + 0.5, 0.0, 1.0);
		is_trim = max(is_trim, on);
		relief += on * smoothstep(s6.z * 0.3, s6.z * 0.5, abs(yy)) * sign(yy) * 1.3;
		shade *= 1.0 - 0.35 * (1.0 - on) * (1.0 - smoothstep(0.0, 0.2, max(0.0, -yy - s6.z * 0.5))) * step(yy, 0.0);
	}
	if (s9.a > 0.0) {
		float on = clamp((p.y - top + s9.a) / w.y + 0.5, 0.0, 1.0);
		is_trim = max(is_trim, on);
		shade *= 1.0 - 0.3 * (1.0 - on) * (1.0 - smoothstep(0.0, 0.5, top - s9.a - p.y));
	}
	base = mix(base, trim, is_trim * 0.85);
	// weather: large blotches, streaks from above, splashed foot, sooty upper edge
	float dirt = s7.a * (0.45 + 0.75 * tint.a);
	float streak = smoothstep(0.52, 0.8, m2.r) * smoothstep(0.35, 0.75, m2.g + 0.25);
	float foot = exp(-max(hg, 0.0) * 1.6) * (0.55 + 0.8 * m1.b);
	float eaves = exp(-max(top - p.y, 0.0) * 0.55) * m2.b;
	base *= 1.0 + (m1.r - 0.5) * 0.28 * (0.4 + dirt);
	base = mix(base, base * vec3(0.55, 0.52, 0.47), clamp(dirt * (streak * 0.5 + foot * 0.75 + eaves * 0.5), 0.0, 0.85));
	base = mix(base, base * vec3(0.93, 0.95, 1.0), clamp(m1.g - 0.45, 0.0, 1.0) * dirt);
	wl.alb = base * ta * shade;
	wl.n = normalize(wl.n + vec3(reliefx, relief, 0.0));
	Surf o = wl;

	// ---- openings
	if (nb > 0.5 && s1.x < 2.5 && p.y < top && p.x > 0.0 && p.x < len) {
		float b = floor(p.x / bw);
		vec2 q = vec2(p.x - (b + 0.5) * bw, 0.0);
		float edge_ao = 1.0;
		vec3 shut = c2.rgb;
		float nf = floor((top - line0) / sh + 0.5);
		if (!low || gk > 5.5) {
			float f = floor((p.y - line0) / sh);
			float y0 = line0 + f * sh;
			if (low && gk > 5.5) { f = -1.0; y0 = line0 - sh; }
			q.y = p.y - y0;
			vec3 k = vec3(hash(vec2(b + sp.x, f + sp.y)), hash(vec2(f + sp.x * 1.7, b + 3.1)), hash(vec2(b * 1.3 + 7.7, f * 2.1 + sp.x)));
			bool hb = balcony(pat, b, nb, f, nf);
			float win_h = min(s0.y * (s6.w > 0.0 && f > nf - 1.5 && nf > 2.5 ? 0.82 : 1.0), sh - s0.z - 0.32);
			float win_w = min(s0.x, bw - 0.36);
			float lamp = step(1.0 - 0.55 * evening, fract(k.z * 7.31 + k.x)) * evening * (0.9 + 1.9 * k.y);
			bool painted = s8.y > 0.0 && real < 0.5 && hb && f > -0.5;
			if (painted) {
				// a balcony seen from afar: the wall is its front, the rooms lie s8.y behind
				float sl = s8.w * 0.5;
				vec4 H = vec4(-1e3, 1e3, sl, sh - sl);
				float fins = s8.z;
				float fb = p.x;
				if (fins > 0.5) {
					float fs = fins * bw;
					float fi = floor(p.x / fs);
					H.x = fi * fs + 0.1;
					H.y = min((fi + 1.0) * fs, len) - 0.1;
				} else {
					H.x = 0.05;
					H.y = len - 0.05;
				}
				vec2 a = vec2(p.x, q.y);
				float cov = rect(a, H, w);
				vec2 h = a - pz * s8.y;
				Surf r = wl;
				r.n = vec3(0.0, 0.0, 1.0);
				float deep = s8.y;
				if (h.y > H.w) {
					deep = (H.w - a.y) / -pz.y;
					r.n = vec3(0.0, -1.0, 0.0);
					r.ao = 0.55;
					r.alb = tint.rgb * 0.8;
				} else if (h.y < H.z) {
					deep = (a.y - H.z) / pz.y;
					r.n = vec3(0.0, 1.0, 0.0);
					r.ao = 0.6;
					r.alb = vec3(0.5, 0.42, 0.34);
				} else if (h.x < H.x || h.x > H.y) {
					deep = h.x < H.x ? (a.x - H.x) / pz.x : (H.y - a.x) / -pz.x;
					r.n = vec3(h.x < H.x ? 1.0 : -1.0, 0.0, 0.0);
					r.ao = 0.65;
					r.alb = tint.rgb * 0.85;
				} else {
					float b2 = floor(h.x / bw);
					vec2 g = vec2(h.x - (b2 + 0.5) * bw, h.y - sl);
					vec3 k2 = vec3(hash(vec2(b2 + sp.x, f + sp.y)), hash(vec2(f + sp.x * 1.7, b2 + 3.1)), hash(vec2(b2 * 1.3 + 7.7, f * 2.1 + sp.x)));
					vec4 R = vec4(-win_w * 0.5, win_w * 0.5, 0.0, win_h);
					r.alb = tint.rgb * 0.9;
					r.ao = 0.55 + 0.3 * smoothstep(H.w, H.w - 1.3, h.y);
					float drop = k2.z < s4.y ? 1.0 : (k2.z < s4.y + s4.z ? 0.15 + 0.6 * k2.x : 0.0);
					Surf gl = glazing(g, vec2(win_w, win_h), k2, pz, w, s1, s2.rgb, s10, vec3(bw, sh, 4.5), lamp);
					gl.ao = 0.8;
					gl.sp *= 0.7;
					if (s4.x > 0.5) gl = mixs(gl, leaf(shut, g, 0.06, w.y, 0.8), clamp((g.y - win_h * (1.0 - drop)) / w.y + 0.5, 0.0, 1.0));
					r = mixs(r, gl, rect(g, R, w));
				}
				f_deep = deep;
				vec2 at = a - pz * deep;
				f_edge = vec4(at.x - H.x, H.y - at.x, at.y - H.z, H.w - at.y);
				// the railing, in the wall's plane
				float ry = a.y - H.z;
				if (s8.x > 0.5) {
					float on = inside(ry, 0.0, 1.0, w.y);
					Surf rl = wl;
					rl.ao = 1.0;
					float c = on;
					if (s8.x < 1.5) {
						c = on * max(line(p.x, 0.11, 0.02, w.x), max(inside(ry, 0.95, 1.0, w.y), inside(ry, 0.06, 0.09, w.y)));
						rl.alb = vec3(0.04);
					} else if (s8.x < 2.5) {
						float rim = inside(ry, 0.96, 1.02, w.y);
						c = on * mix(0.32, 1.0, rim);
						rl.alb = mix(vec3(0.33, 0.42, 0.43), s9.rgb * 0.8, rim);
						rl.ro = 0.1;
						rl.sp = 0.8;
						rl.n = vec3(0.0, 0.0, 1.0);
					}
					f_deep *= 1.0 - c * step(1.5, s8.x);
					r = mixs(r, rl, c);
				}
				f_deep *= cov;
				o = mixs(wl, r, cov);
			} else if (s1.x > 1.5) {
				// curtain wall: glass from slab to slab
				vec4 H = vec4(-bw * 0.5, bw * 0.5, s8.w * 0.5, sh - s8.w * 0.5);
				float cov = inside(q.y, H.z, H.w, w.y);
				Surf gl = glazing(vec2(q.x, q.y - H.z) - pz * s0.w, vec2(bw, H.w - H.z), k, pz, w, s1, s2.rgb, s10, vec3(bw * 1.6, sh, 6.0), lamp);
				f_deep = s0.w * cov;
				f_edge = vec4(1.0, 1.0, q.y - H.z, H.w - q.y);
				o = mixs(wl, gl, cov);
			} else {
				float sill = hb ? min(s0.z, 0.05) : s0.z;
				if (hb && s0.z > 0.3) win_h = min(win_h + s0.z - 0.05, sh - 0.45);
				vec4 H = vec4(-win_w * 0.5, win_w * 0.5, sill, sill + win_h);
				// arched head
				float rise = s2.a * win_w;
				float head = H.w - rise * pow(abs(q.x) / (win_w * 0.5), 2.0) * step(0.01, rise);
				float cov = rect(q, vec4(H.xyz, min(H.w, head)), w);
				// surround, ledge, hood
				float dx = abs(q.x) - win_w * 0.5;
				float dy = max(H.z - q.y, q.y - head);
				float sd = max(dx, dy);
				if (s3.x > 0.0) {
					float on = clamp((s3.x - sd) / w.x + 0.5, 0.0, 1.0) * step(H.z - 0.02, q.y);
					o.alb = mix(o.alb, trim * ta * (1.0 - 0.1 * m2.a), on * s3.z);
					float bev = smoothstep(s3.x * 0.55, s3.x, sd) * on * s3.y;
					o.n = normalize(o.n + (dx > dy ? vec3(sign(q.x), 0.0, 0.0) : vec3(0.0, 1.0, 0.0)) * bev * 0.9);
					o.alb *= 1.0 - 0.25 * (1.0 - on) * (1.0 - smoothstep(0.0, 0.07, sd - s3.x)) * step(H.z, q.y);
				}
				if (s3.w > 0.5 && s0.z > 0.3 && !hb) {   // the sill, and the stain under it
					vec4 L = vec4(H.x - 0.12, H.y + 0.12, H.z - 0.09, H.z);
					float on = rect(q, L, w);
					o.alb = mix(o.alb, trim * 0.95, on);
					o.n = normalize(o.n + vec3(0.0, 0.8, 0.0) * on);
					float under = inside(q.x, L.x, L.y, 0.05) * step(q.y, L.z);
					o.alb *= 1.0 - under * (0.42 * exp((q.y - L.z) * 9.0) + 0.3 * dirt * m2.r * exp((q.y - L.z) * 1.8));
				}
				if (s3.w > 1.5 && f < nf - 1.5 && f < 2.5) {   // a hood on brackets over the lower windows
					vec4 L = vec4(H.x - 0.3, H.y + 0.3, H.w + 0.2, H.w + 0.38);
					if (s3.w > 2.5 && mod(b, 2.0) < 0.5) L.w += 0.3 * (1.0 - abs(q.x) / (win_w * 0.5 + 0.3));
					float on = rect(q, L, w);
					o.alb = mix(o.alb, trim, on);
					o.n = normalize(o.n + vec3(0.0, on * (q.y > L.w - 0.07 ? 1.2 : -0.7), 0.0));
					o.alb *= 1.0 - 0.4 * inside(q.x, L.x, L.y, 0.04) * step(q.y, L.z) * exp((q.y - L.z) * 11.0);
				}
				// open shutters lie on the wall
				float st = k.z < s4.y ? 0.0 : (k.z < s4.y + s4.z ? 1.0 : 2.0);     // closed, one leaf open, open
				float lw = min(win_w * 0.5, bw * 0.5 - win_w * 0.5 - 0.03);
				bool louvre = s4.x > 0.5 && s4.x < 1.5;
				if (louvre && st > 0.5 && dx > -w.x && dy < w.y && (st > 1.5 || q.x < 0.0)) {
					vec2 l = vec2(dx, q.y - H.z);
					float on = rect(l, vec4(0.015, lw, 0.0, win_h), w);
					float rim = 1.0 - rect(l, vec4(0.07, lw - 0.055, 0.08, win_h - 0.08), w) * (1.0 - inside(l.y, win_h * 0.45, win_h * 0.45 + 0.09, w.y));
					Surf lf = leaf(shut, l, 0.075, w.y, 1.0);
					lf.alb = mix(lf.alb, shut * 0.95, rim);
					lf.n = mix(lf.n, vec3(0.0, 0.0, 1.0), rim);
					lf.alb *= 0.85 + 0.3 * k.x;
					o = mixs(o, lf, on);
				}
				if (louvre) o.alb *= 1.0 - 0.3 * step(0.5, st) * inside(dx, lw, lw + 0.06, 0.03) * step(dy, 0.0) * (st > 1.5 || q.x < 0.0 ? 1.0 : 0.0);
				if (cov > 0.0) {
					vec2 h = q - pz * s0.w;
					Surf r = wl;
					float deep = s0.w;
					if (h.x < H.x || h.x > H.y || h.y < H.z || h.y > head) {
						vec2 e = vec2(h.x < H.x ? (q.x - H.x) / pz.x : (h.x > H.y ? (H.y - q.x) / -pz.x : 1e3), h.y < H.z ? (q.y - H.z) / pz.y : (h.y > head ? (head - q.y) / -pz.y : 1e3));
						deep = clamp(min(e.x, e.y), 0.0, s0.w);
						r.n = e.x < e.y ? vec3(h.x < H.x ? 1.0 : -1.0, 0.0, 0.15) : vec3(0.0, h.y < H.z ? 1.0 : -1.0, 0.15);
						r.alb = mix(tint.rgb, trim, s3.z * 0.7) * 0.95;
						r.ao = mix(0.9, 0.6, deep / s0.w);
						r.ro = 0.9;
					} else {
						vec2 g = h - vec2(0.0, H.z);
						float hh = head - H.z;
						r = glazing(g, vec2(win_w, win_h), k, pz, w, s1, s2.rgb, s10, vec3(bw, sh, 4.5), lamp);
						float in_ao = smoothstep(0.0, 0.16, min(min(h.x - H.x, H.y - h.x), min(h.y - H.z + 0.1, head - h.y)));
						r.ao = mix(0.55, 1.0, in_ao);
						r.alb *= mix(0.7, 1.0, in_ao);
						if (s4.x > 1.5) {   // roller shutter
							float drop = st < 0.5 ? 1.0 : (st < 1.5 ? 0.12 + 0.65 * k.x : 0.07);
							Surf lf = leaf(shut, g, 0.055, w.y, 0.85);
							float edge = win_h * (1.0 - drop);
							r = mixs(r, lf, clamp((g.y - edge) / w.y + 0.5, 0.0, 1.0));
							r.alb *= 1.0 - 0.35 * step(g.y, edge) * (1.0 - smoothstep(0.0, 0.18, edge - g.y));
						} else if (s10.w > 0.0 && k.y < s10.w) {   // a cloth blind outside
							float edge = win_h * (0.25 + 0.5 * k.x);
							Surf lf = leaf(mix(vec3(0.75, 0.66, 0.5), shut, 0.4), g, 0.4, w.y, 0.9);
							lf.n = vec3(0.0, 0.25, 1.0);
							r = mixs(r, lf, clamp((g.y - edge) / w.y + 0.5, 0.0, 1.0));
						}
					}
					if (louvre && st < 1.5) {   // closed leaves, just inside the wall's face
						vec2 g = q - pz * 0.05 - vec2(0.0, H.z);
						float half_ = st > 0.5 ? step(0.0, g.x) : 1.0;
						float ax = abs(g.x);
						float rim = 1.0 - rect(vec2(ax, g.y), vec4(0.06, win_w * 0.5 - 0.06, 0.08, win_h - 0.08), w) * (1.0 - inside(g.y, win_h * 0.45, win_h * 0.45 + 0.09, w.y));
						Surf lf = leaf(shut, g, 0.075, w.y, 0.95);
						lf.alb = mix(lf.alb, shut * 0.95, rim) * (0.85 + 0.3 * k.x) * (1.0 - 0.6 * inside(ax, -0.1, 0.008, w.x));
						lf.n = mix(lf.n, vec3(0.0, 0.0, 1.0), rim);
						r = mixs(r, lf, half_);
						deep = mix(deep, 0.05, half_);
					}
					if (s4.w > 0.5 && !hb && sill < 0.3) {   // a guard rail in the opening
						float ry = q.y - H.z;
						float c = inside(ry, 0.05, 1.0, w.y) * max(line(q.x, 0.115, 0.018, w.x), max(inside(ry, 0.95, 0.99, w.y), inside(ry, 0.08, 0.1, w.y)));
						r.alb = mix(r.alb, vec3(0.03, 0.033, 0.035), c);
						r.ro = mix(r.ro, 0.5, c);
						r.sp = mix(r.sp, 0.4, c);
					}
					f_deep = deep * cov;
					vec2 at = q - pz * deep;
					f_edge = vec4(at.x - H.x, H.y - at.x, at.y - H.z, head - at.y);
					o = mixs(o, r, cov);
				}
			}
			// a balcony above shades the wall under it, one here darkens its corner
			if (real > 0.5) {
				if (balcony(pat, b, nb, f + 1.0, nf) && f < nf - 0.5) o.ao *= mix(0.55, 1.0, smoothstep(0.0, 1.1, sh - q.y));
				if (hb) o.ao *= mix(0.7, 1.0, smoothstep(0.0, 0.35, q.y));
			}
		} else if (gk > 0.5) {
			// ---- the ground floor: measured from the pavement, its head from the storeys' line
			float full = hg + line0 - p.y;                 // how high it is here
			q.y = hg;
			float unit = gk < 1.5 ? floor(b / 2.0) : b;     // a shop has two bays
			vec3 k = vec3(hash(vec2(unit + sp.x, 5.0)), hash(vec2(b + sp.y, 9.0)), hash(vec2(b * 3.1, sp.x + 2.0)));
			vec4 H;
			float deep0 = 0.28;
			float fascia = s11.y;
			vec3 fc = k.x < 0.3 ? vec3(0.035, 0.038, 0.04) : (k.x < 0.5 ? vec3(0.03, 0.07, 0.05) : (k.x < 0.62 ? vec3(0.16, 0.03, 0.03) : (k.x < 0.8 ? vec3(0.6, 0.58, 0.54) : vec3(0.19, 0.1, 0.05))));
			bool shop = gk < 1.5 || gk > 4.5;
			bool door = false;
			int id = gk > 4.5 ? CAFES[int(k.x * 7.99)] : int(k.x * 31.99);
			float ww = bw * s11.x;
			if (shop) {
				door = mod(b, 2.0) > 0.5 || gk > 4.5 && k.y < 0.6;
				H = vec4(-ww * 0.5, ww * 0.5, door ? -1.0 : 0.38, full - fascia);
				deep0 = door ? 0.75 : 0.22;
			} else if (gk < 2.5) {
				door = abs(b - floor(nb * 0.5)) < 0.5;
				if (door) { H = vec4(-0.85, 0.85, -1.0, min(full - 0.6, 2.75)); deep0 = 0.38; }
				else { H = vec4(-min(s0.x, 1.5) * 0.5, min(s0.x, 1.5) * 0.5, 1.15, min(full - 0.65, 2.75)); deep0 = 0.24; }
			} else if (gk < 3.5) {
				H = vec4(-min(bw * 0.42, 1.5), min(bw * 0.42, 1.5), -1.0, min(full - 0.5, 2.7));
				deep0 = 0.3;
			} else {
				H = vec4(-bw * 0.5 + 0.28, bw * 0.5 - 0.28, -1.0, full - 0.55);
				deep0 = 3.0;
			}
			if (H.w > H.z + 0.5) {
				float cov = rect(q, H, w);
				if (gk < 2.5 && gk > 1.5) {
					float sd = max(abs(q.x) - H.y, q.y - H.w);
					float on = clamp((0.16 - sd) / w.x + 0.5, 0.0, 1.0) * (door ? 1.0 : step(H.z - 0.1, q.y));
					o.alb = mix(o.alb, trim * ta, on * 0.8);
				}
				if (shop) {   // the fascia with the shop's name
					float ux = p.x - (unit * 2.0 + 1.0) * bw;
					float uw = bw;
					if (gk > 4.5) { ux = q.x; uw = bw * 0.5; }
					if (gk < 1.5 && unit * 2.0 + 1.0 > nb - 0.5) { ux = q.x; uw = bw * 0.5; }
					float fy = (q.y - H.w) / max(fascia * 0.8, 0.3);
					float on = inside(ux, -uw + 0.14, uw - 0.14, w.x) * inside(fy, 0.06, 1.0, w.y / 0.5);
					float bh = max(fascia * 0.8, 0.3);
					vec2 st = vec2(ux / (bh * 8.0) + 0.5, 1.0 - fy);
					vec2 cell = vec2(float(id % 2), float(id / 2));
					vec2 sc = vec2(2.0, 16.0);
					vec3 sg = textureGrad(tex_sign, (cell + clamp(st, vec2(0.01, 0.06), vec2(0.99, 0.94))) / sc, vec2(w.x / (bh * 16.0), 0.0), vec2(0.0, w.y / (bh * 16.0))).rgb;
					if (gk > 4.5 && mod(b, 2.0) > 0.5) sg = textureGrad(tex_sign, (cell + vec2(0.02, 0.5)) / sc, vec2(0.0), vec2(0.0)).rgb;
					o.alb = mix(o.alb, sg * 0.8, on);
					o.em = mix(o.em, sg * sg * shine * (1.2 + 2.2 * k.z) * step(0.2, k.y), on);
					o.ro = mix(o.ro, 0.45, on);
					o.n = normalize(mix(o.n, vec3(0.0, fy > 0.9 ? 0.8 : 0.0, 1.0), on));
					o.alb *= 1.0 - 0.4 * (1.0 - on) * step(q.y, H.w + 0.05) * (1.0 - smoothstep(0.0, 0.15, H.w - q.y));
				}
				if (cov > 0.0) {
					vec2 h = q - pz * deep0;
					Surf r = wl;
					float deep = deep0;
					if (h.x < H.x || h.x > H.y || h.y < H.z || h.y > H.w || h.y < 0.0) {
						vec2 e = vec2(h.x < H.x ? (q.x - H.x) / pz.x : (h.x > H.y ? (H.y - q.x) / -pz.x : 1e3), h.y < max(H.z, 0.0) ? (q.y - max(H.z, 0.0)) / pz.y : (h.y > H.w ? (H.w - q.y) / -pz.y : 1e3));
						deep = clamp(min(e.x, e.y), 0.0, deep0);
						r.n = e.x < e.y ? vec3(h.x < H.x ? 1.0 : -1.0, 0.0, 0.1) : vec3(0.0, h.y > H.w ? -1.0 : 1.0, 0.1);
						r.alb = e.x < e.y ? base * 0.9 : (h.y > H.w ? base * 0.85 : vec3(0.32, 0.29, 0.26));
						r.ao = mix(0.85, 0.45, clamp(deep / 1.2, 0.0, 1.0));
					} else if (gk > 2.5 && gk < 3.5) {
						vec3 dc = k.x < 0.45 ? vec3(0.55, 0.55, 0.53) : (k.x < 0.7 ? vec3(0.12, 0.17, 0.2) : vec3(0.27, 0.16, 0.09));
						r = leaf(dc, h, 0.11, w.y, 0.75);
					} else if (gk > 3.5 && gk < 4.5) {
						// behind the arcade: more shop windows
						float b2 = floor((p.x - pz.x * deep0) / bw);
						vec2 g = vec2(p.x - pz.x * deep0 - (b2 + 0.5) * bw, h.y);
						vec4 fs = vec4(0.0, 2.0, 0.0, 0.07);
						Surf gl = glazing(g, vec2(bw * 0.86, 2.7), vec3(hash(vec2(b2, sp.x)), 0.4, 0.6), pz, w, fs, vec3(0.05), vec4(0.0, 0.2, 0.5, 0.0), vec3(bw * 2.0, 3.4, 6.0), 0.35);
						gl.sp *= 0.4;
						r.alb = base * 0.8;
						r = mixs(r, gl, rect(g, vec4(-bw * 0.43, bw * 0.43, 0.1, 2.75), w));
						r.ao = 0.42;
					} else if (shop) {
						float low_ = max(H.z, 0.0);
						float off = gk < 1.5 && unit * 2.0 + 1.0 < nb - 0.5 ? (mod(b, 2.0) - 0.5) * bw : 0.0;
						vec2 g = vec2(h.x, h.y - low_);
						r = shopfront(vec2(h.x + off, h.y), ww, H.w, max(full - 0.5, 2.6), off == 0.0 ? bw : bw * 2.0, k, pz, w, fc, door, id);
						Surf fr = r;
						float pn = max(1.0, floor(ww / 1.5));
						float px = fract((h.x + ww * 0.5) / (ww / pn)) * (ww / pn);
						float br = 1.0 - rect(vec2(px, g.y), vec4(0.035, ww / pn - 0.035, 0.05, H.w - low_ - 0.05), w);
						fr.alb = fc;
						fr.em = vec3(0.0);
						fr.ro = 0.4;
						fr.sp = 0.5;
						fr.n = vec3(0.0, 0.0, 1.0);
						r = mixs(r, fr, br);
						r.ao = 0.75;
					} else if (door) {
						vec2 g = vec2(abs(h.x), h.y);
						vec3 wood = k.x < 0.4 ? vec3(0.17, 0.075, 0.035) : (k.x < 0.7 ? vec3(0.03, 0.06, 0.05) : vec3(0.05, 0.05, 0.055));
						r.alb = wood * (0.8 + 0.4 * m2.g);
						r.ro = 0.45;
						r.sp = 0.5;
						r.n = vec3(0.0, 0.0, 1.0);
						float pn = rect(g, vec4(0.12, H.y - 0.12, 0.3, 0.95), w) + rect(g, vec4(0.12, H.y - 0.12, 1.1, H.w - 0.2), w);
						float gls = rect(g, vec4(0.15, H.y - 0.15, 1.14, H.w - 0.24), w);
						r.alb = mix(r.alb * (0.75 + 0.25 * pn), vec3(0.03, 0.035, 0.035), gls);
						r.ro = mix(r.ro, 0.05, gls);
						r.sp = mix(r.sp, 0.9, gls);
						r.alb *= 1.0 - 0.7 * inside(g.x, -0.1, 0.01, w.x);
						r.ao = 0.7;
					} else {
						r = glazing(h - vec2(0.0, H.z), vec2(H.y * 2.0, H.w - H.z), k, pz, w, s1, s2.rgb, s10, vec3(bw, 3.0, 4.0), 0.0);
						float bars = max(line(q.x, 0.13, 0.02, w.x), line(q.y, 0.7, 0.03, w.y));
						r.alb = mix(r.alb, vec3(0.03), bars);
						r.ro = mix(r.ro, 0.6, bars);
						r.sp = mix(r.sp, 0.3, bars);
						r.ao = 0.8;
					}
					f_deep = deep * cov;
					vec2 at = q - pz * deep;
					f_edge = vec4(at.x - H.x, H.y - at.x, at.y + 10.0, H.w - at.y);
					o = mixs(o, r, cov);
				}
			}
			if (real > 0.5 && balcony(pat, b, nb, 0.0, nf)) o.ao *= mix(0.55, 1.0, smoothstep(0.0, 1.3, line0 - p.y));
		}
	}

	if (nb > 0.5 && s1.x < 2.5 && p.y < top) {
		float far = smoothstep(0.22, 0.6, max(w.x / bw, w.y / sh)) * step(line0, p.y);
		if (far > 0.0) {
			float open = clamp(min(s0.x, bw) * min(s0.y, sh) / (bw * sh) * (s1.x > 1.5 ? 1.6 : 1.0), 0.0, 0.85);
			Surf m = wl;
			m.alb = mix(wl.alb, vec3(0.1, 0.11, 0.12) + c2.rgb * 0.12, open * 0.8);
			m.n = vec3(0.0, 0.0, 1.0);
			m.ro = mix(0.9, 0.35, open);
			m.ao = 0.9;
			vec2 lump = exp2(max(vec2(0.0), ceil(log2(w * 1.6 / vec2(bw, sh)))));
			vec2 id = floor(vec2(p.x / bw, (p.y - line0) / sh) / lump);
			float lh = hash(id + sp);
			m.em = mix(vec3(1.0, 0.68, 0.4), vec3(1.0, 0.86, 0.7), hash(id.yx + sp)) * open * evening * mix(step(0.62, lh) * 0.62, 0.22 * (0.5 + lh), smoothstep(1.0, 4.0, max(lump.x, lump.y)));
			o = mixs(o, m, far * 0.85);
			f_deep *= 1.0 - far;
		}
	}
	vec3 nn = normalize(o.n);
	NORMAL = normalize(T * nn.x + B * nn.y + N * nn.z);
	// what the glass mirrors: low down it is the houses across the street, not the sky
	if (o.sp > 0.55) {
		vec3 R = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float az = atan(R.x, R.z);
		float az2 = az * 7.0 + (wpos.x + wpos.z) * 0.05;
		float roofs = 0.08 + 0.42 * hash(vec2(floor(az2), 3.0)) * (0.6 + 0.4 * hash(vec2(floor(az2 * 2.6), 9.0)));
		roofs *= mix(1.0, 0.25, smoothstep(10.0, 40.0, hg));
		float sky = smoothstep(-0.015, 0.03, R.y - roofs);
		o.alb += vec3(0.06, 0.052, 0.042) * (1.0 - sky) * (0.6 + 0.8 * hash(vec2(floor(az2), floor(R.y * 26.0))));
		o.sp *= mix(0.3, 1.0, sky);
		METALLIC = 0.10 * s10.z * sky;
		o.alb = mix(o.alb, max(o.alb, vec3(0.75, 0.8, 0.85)), METALLIC);
	}
	ALBEDO = clamp(o.alb, vec3(0.0), vec3(0.86));
	ROUGHNESS = o.ro;
	SPECULAR = o.sp;
	AO = o.ao;
	AO_LIGHT_AFFECT = 0.12;
	EMISSION = o.em + ALBEDO * street * vec3(1.0, 0.72, 0.45) * exp(-max(hg, 0.0) / 9.0) * o.ao;
}

float ggx(float nh, float a2) {
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (3.14159265 * d * d);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (nl > 0.0) {
		float sh = 1.0;
		if (f_deep > 0.005) {
			vec3 L = vec3(dot(LIGHT, f_t), dot(LIGHT, f_b), dot(LIGHT, f_n));
			vec2 s = L.xy / max(L.z, 0.02) * f_deep;
			float e = min(min(f_edge.x + s.x, f_edge.y - s.x), min(f_edge.z + s.y, f_edge.w - s.y));
			float soft = 0.012 + f_deep * 0.035;
			sh = smoothstep(-soft, soft, e) * step(0.0, L.z);
		}
		vec3 c = LIGHT_COLOR * ATTENUATION * sh;
		DIFFUSE_LIGHT += c * nl / PI;
		vec3 H = normalize(LIGHT + VIEW);
		float nv = max(dot(NORMAL, VIEW), 1e-3);
		float a = max(ROUGHNESS * ROUGHNESS, 0.004);
		float a2 = a * a;
		float k = a * 0.5;
		float g = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
		vec3 f0 = mix(vec3(0.16 * 0.25), ALBEDO, METALLIC);
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - max(dot(LIGHT, H), 0.0), 5.0);
		SPECULAR_LIGHT += c * min(ggx(max(dot(NORMAL, H), 0.0), a2) * g, 60.0) * f * nl * SPECULAR_AMOUNT;
	}
}

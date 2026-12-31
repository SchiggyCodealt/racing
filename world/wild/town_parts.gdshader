// town_parts.gdshader (v8.3): everything built of parts in the towns (stands, pits, rides, bridges, cranes, the pier): one material,
// so a whole chunk is one draw call. What a face is made of stands in its vertices (town_kit.gd, M_*):
//   UV       metres on the face (signs: 0..1 inside their picture)
//   CUSTOM0  material, glow (energy of its light), and two numbers of the material's own
//   COLOR    its colour (linear), a = how old and dirty
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sign : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float under = 0.0;      // 1: what looks down is lit by the pale ground under it (the real circuits)
uniform float night = 0.0;      // 0 day .. 1 night: windows and signs are lit

varying flat vec4 c0;
varying vec3 wpos;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float inside(float x, float a, float b, float w) {
	return clamp(min(x - a, b - x) / w + 0.5, 0.0, 1.0);
}

void vertex() {
	c0 = CUSTOM0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 up = abs(NORMAL.y) > 0.9 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	TANGENT = normalize(cross(up, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void layer(int l, float tile, vec2 p, inout vec3 alb, inout vec3 nm, inout float ro, float bump) {
	vec3 t = vec3(p.x / tile, -p.y / tile, float(l));
	alb *= texture(tex_alb, t).rgb / 0.6;
	vec4 d = texture(tex_det, t);
	nm = normalize(vec3((d.rg * 2.0 - 1.0) * bump, 1.0));
	ro = d.b;
	alb *= mix(1.0, d.a, 0.5);
}

void fragment() {
	int m = int(c0.x + 0.5);
	vec2 p = UV;
	vec2 w = max(fwidth(p), vec2(1e-4));
	vec3 alb = COLOR.rgb;
	vec3 nm = vec3(0.0, 0.0, 1.0);
	vec3 em = vec3(0.0);
	float ro = 0.55;
	float sp = 0.45;
	float me = 0.0;
	vec4 big = texture(tex_noise, wpos.xz * 0.031 + wpos.y * 0.043);
	vec4 run = texture(tex_noise, vec2((wpos.x + wpos.z) * 0.37, wpos.y * 0.03));
	float old = COLOR.a;
	float grime = 1.0;
	switch (m) {
	case 0:  // painted steel
		ro = 0.42 + 0.2 * big.r;
		break;
	case 1:  // concrete, cast in lengths of 3 m
		layer(4, 3.0, p, alb, nm, ro, 0.8);
		{
			float j = abs(fract(p.x / 3.0) - 0.5) * 3.0;
			alb *= mix(1.0, 0.72, inside(j, 1.48, 1.6, w.x) * (1.0 - smoothstep(0.05, 0.3, w.x)));
		}
		grime = 1.6;
		break;
	case 2:  // boards, c0.z m wide
		{
			float bw = max(c0.z, 0.08);
			float b = floor(p.y / bw);
			float k = hash(vec2(b, floor(p.x / 3.2 + hash(vec2(b, 3.0)))));
			vec4 g = texture(tex_noise, vec2(p.x * 0.09 + k * 7.0, p.y * 1.7));
			float far = smoothstep(0.1, 0.5, w.y / bw);
			alb *= mix(0.72 + 0.4 * k + (g.r - 0.5) * 0.5, 0.92, far);
			alb *= mix(1.0 - 0.55 * (1.0 - inside(fract(p.y / bw) * bw, 0.006, bw - 0.006, max(w.y, 0.004))), 0.95, far);
			ro = 0.8;
			sp = 0.25;
		}
		break;
	case 3:  // glass in frames c0.z wide; c0.w: share of what lies behind it that is lit
		{
			float bw = max(c0.z, 0.4);
			float bay = floor(p.x / bw);
			float fl = floor(p.y / 3.4);
			float k = hash(vec2(bay, fl) + floor(wpos.xz * 0.02));
			float fr = 1.0 - inside(fract(p.x / bw) * bw, 0.04, bw - 0.04, w.x) * inside(fract(p.y / 3.4) * 3.4, 0.05, 3.32, w.y);
			vec3 V = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.08));
			vec2 h = p - V.xy / V.z * 2.2;
			float room = 0.45 + 0.55 * hash(floor(vec2(h.x / 1.3, h.y / 1.1)));
			float lit = step(1.0 - c0.w, k);
			vec3 lc = mix(vec3(1.0, 0.74, 0.45), vec3(0.85, 0.93, 1.0), step(0.6, hash(vec2(fl, 7.0))));
			float ceil_ = smoothstep(2.2, 3.1, fract(h.y / 3.4) * 3.4);
			em = lc * lit * room * (0.35 + 0.9 * ceil_) * mix(0.12, 1.0, night) * c0.y;
			alb = mix(vec3(0.035, 0.045, 0.05) + 0.05 * room * COLOR.rgb, COLOR.rgb * 0.8, fr);
			em *= 1.0 - fr;
			ro = mix(0.06, 0.4, fr);
			sp = 0.8;
			nm = normalize(vec3((texture(tex_noise, p * 0.09 + k).rg - 0.5) * 0.03, 1.0));
			grime = 0.0;
		}
		break;
	case 4:  // a lamp
		em = COLOR.rgb * c0.y * mix(c0.z, 1.0, night);
		ro = 0.3;
		grime = 0.0;
		break;
	case 5:  // striped cloth, c0.z m a stripe
		{
			float s = c0.z;
			float t = inside(mod(p.x, s * 2.0), 0.0, s, w.x);
			t = mix(t, 0.5, smoothstep(0.4, 1.0, w.x / s));
			alb = mix(vec3(0.82, 0.8, 0.76), alb, t);
			ro = 0.9;
			sp = 0.15;
			em = alb * c0.y * night;
		}
		break;
	case 6:  // a picture of the signs (tools/real/town/signs.py), lit from inside or by lamps
		{
			vec3 t = texture(tex_sign, p).rgb;
			alb = t;
			em = t * c0.y * mix(c0.z, 1.0, night);
			ro = 0.35;
			grime = 0.25;
		}
		break;
	case 7:  // rows of seats seen from the front: a tub every half metre
		{
			float x = fract(p.x / 0.5);
			float far = smoothstep(0.15, 0.5, w.x / 0.5);
			float tub = inside(x, 0.06, 0.94, w.x / 0.5) * inside(p.y, 0.05, 0.95, w.y);
			float k = hash(vec2(floor(p.x / 0.5), floor(wpos.y * 3.0)));
			alb = mix(vec3(0.16, 0.16, 0.155), alb * (0.85 + 0.25 * k) * (0.65 + 0.45 * smoothstep(0.0, 0.9, p.y)), mix(tub, 0.85, far));
			nm = normalize(vec3((x - 0.5) * 0.9 * (1.0 - far), 0.0, 1.0));
			ro = 0.45;
		}
		break;
	case 8:  // corrugated sheet
		{
			float a = p.x / 0.25 * 6.2832;
			float far = smoothstep(0.1, 0.4, w.x / 0.25);
			nm = normalize(vec3(cos(a) * 0.55 * (1.0 - far), 0.0, 1.0));
			alb *= mix(0.86 + 0.14 * sin(a), 0.92, far);
			ro = 0.5;
			me = 0.15;
			grime = 1.4;
		}
		break;
	case 9:  // roof tiles
		layer(5, 2.2, p, alb, nm, ro, 1.0);
		grime = 1.3;
		break;
	case 10: // plaster
		layer(0, 2.5, p, alb, nm, ro, 0.7);
		break;
	case 11: // stone
		layer(2, 2.6, p, alb, nm, ro, 0.9);
		grime = 1.2;
		break;
	case 12: // paving
		layer(7, 3.0, p, alb, nm, ro, 0.7);
		break;
	case 13: // plaster wall with windows: a bay every c0.z m, a storey every c0.w m
		{
			layer(0, 2.5, p, alb, nm, ro, 0.6);
			vec2 cell = vec2(c0.z, c0.w);
			vec2 id = floor(p / cell);
			vec2 q = (fract(p / cell) - vec2(0.5, 0.45)) * cell;
			vec2 hs = vec2(min(0.62, c0.z * 0.27), c0.w * 0.29);
			float win = inside(q.x, -hs.x, hs.x, w.x) * inside(q.y, -hs.y, hs.y, w.y);
			float rim = inside(q.x, -hs.x - 0.14, hs.x + 0.14, w.x) * inside(q.y, -hs.y - 0.14, hs.y + 0.14, w.y);
			float far = smoothstep(0.2, 0.7, max(w.x / cell.x, w.y / cell.y));
			float k = hash(id + floor(wpos.xz * 0.05));
			float share = 4.0 * hs.x * hs.y / (cell.x * cell.y);
			win = mix(win, share, far);
			alb = mix(alb, vec3(0.75, 0.72, 0.66), rim * (1.0 - far));
			float bar = max(inside(abs(q.x), -0.03, 0.03, w.x), inside(abs(q.y - hs.y * 0.2), -0.03, 0.03, w.y));
			alb = mix(alb, mix(vec3(0.03, 0.035, 0.04), vec3(0.6), bar * (1.0 - far)), win);
			em = vec3(1.0, 0.7, 0.38) * win * mix(step(1.0 - 0.45 * night, k), 0.4 * night, far) * c0.y;
			ro = mix(ro, 0.1, win);
			sp = mix(0.3, 0.8, win);
		}
		break;
	case 14: // asphalt or tar
		layer(6, 3.0, p, alb, nm, ro, 0.5);
		ro = 0.75 - 0.35 * night;
		sp = 0.5;
		break;
	case 15: // chrome, stainless steel, wire rope
		me = 0.7;
		ro = 0.3;
		grime = 0.4;
		break;
	case 16: // seats of a far deck with a printed crowd: for what nobody can go near
		{
			vec2 id = floor(vec2(p.x / 0.5, p.y));
			vec2 q = fract(vec2(p.x / 0.5, p.y));
			float k = hash(id + floor(wpos.xz * 0.013));
			vec3 dress = 0.12 + 0.6 * vec3(hash(id + 3.0), hash(id + 5.0), hash(id + 9.0));
			dress = mix(vec3(dot(dress, vec3(0.33))), dress, 0.6);
			float body = inside(q.x, 0.14, 0.86, w.x / 0.5) * step(q.y, 0.72);
			float head = 1.0 - smoothstep(0.13, 0.2, length((q - vec2(0.5, 0.82)) * vec2(1.0, 0.9)));
			vec3 o = mix(COLOR.rgb * 0.7, dress, body * step(k, c0.z));
			alb = mix(o, vec3(0.42, 0.27, 0.19), head * step(k, c0.z));
			ro = 0.85;
		}
		break;
	case 17: // a board of lit numbers, two digits in a cell of c0.z x c0.w m; they change now and then
		{
			vec2 cell = vec2(c0.z * 0.5, c0.w);
			vec2 id = floor(p / cell);
			vec2 q = fract(p / cell);
			float far = smoothstep(0.12, 0.4, w.y / cell.y);
			float k = hash(vec2(id.x, id.y) + floor(TIME * 0.11 + hash(id) * 3.0) * 0.37);
			int d = int(k * (mod(id.x, 2.0) < 0.5 ? 4.99 : 9.99));
			const int SEG[10] = {119, 36, 93, 109, 46, 107, 123, 37, 127, 111};   // seven segments: top, left up, right up, middle, left low, right low, bottom
			int b = SEG[d];
			vec2 e = vec2(abs(q.x - 0.5), q.y);
			float hx = inside(q.x, 0.24, 0.76, 0.04);
			float up = inside(q.y, 0.52, 0.84, 0.03);
			float lo = inside(q.y, 0.16, 0.48, 0.03);
			float s = 0.0;
			if ((b & 1) != 0) s = max(s, hx * inside(q.y, 0.79, 0.89, 0.03));
			if ((b & 8) != 0) s = max(s, hx * inside(q.y, 0.45, 0.55, 0.03));
			if ((b & 64) != 0) s = max(s, hx * inside(q.y, 0.11, 0.21, 0.03));
			if ((b & 2) != 0) s = max(s, up * inside(q.x, 0.17, 0.32, 0.04));
			if ((b & 4) != 0) s = max(s, up * inside(q.x, 0.68, 0.83, 0.04));
			if ((b & 16) != 0) s = max(s, lo * inside(q.x, 0.17, 0.32, 0.04));
			if ((b & 32) != 0) s = max(s, lo * inside(q.x, 0.68, 0.83, 0.04));
			s = mix(s, 0.28, far);
			alb = vec3(0.012);
			em = COLOR.rgb * s * c0.y * mix(0.55, 1.0, night);
			ro = 0.4;
			grime = 0.0;
		}
		break;
	case 18: // steel left to rust
		{
			float a = texture(tex_noise, p * 0.11).r;
			float b = texture(tex_noise, vec2(p.x * 0.9, p.y * 0.07) + 0.3).g;
			alb = mix(vec3(0.115, 0.036, 0.016), vec3(0.33, 0.125, 0.043), clamp(a * 0.9 + b * 0.55 - 0.2, 0.0, 1.0));
			alb = mix(alb, vec3(0.05, 0.022, 0.014), smoothstep(0.62, 0.9, b) * 0.6);
			ro = 0.86;
			sp = 0.25;
			grime = 0.3;
		}
		break;
	case 19: // sheet metal in panels c0.z wide, standing seams along p.y
		{
			float s = max(c0.z, 0.3);
			float far = smoothstep(0.1, 0.5, w.x / s);
			float e = abs(fract(p.x / s) - 0.5) * s;
			float seam = inside(e, s * 0.5 - 0.03, s, w.x) * (1.0 - far);
			alb *= mix(1.0, 0.68, seam) * (0.95 + 0.08 * hash(vec2(floor(p.x / s), floor(p.y / 7.0))));
			ro = 0.33 + 0.16 * big.r;
			me = 0.12;
			sp = 0.6;
			grime = 0.8;
		}
		break;
	case 20: // brick with windows: a bay every c0.z m, a storey every c0.w m
		{
			float row = floor(p.y / 0.075);
			vec2 q0 = vec2(p.x / 0.225 + mod(row, 2.0) * 0.5, p.y / 0.075);
			float far = smoothstep(0.12, 0.6, w.y / 0.075);
			float mo = inside(fract(q0.x), 0.03, 0.97, w.x / 0.225) * inside(fract(q0.y), 0.08, 0.92, w.y / 0.075);
			alb = mix(mix(vec3(0.42, 0.39, 0.34), alb * (0.72 + 0.5 * hash(floor(q0))), mo), alb, far);
			vec2 cell = vec2(max(c0.z, 1.0), max(c0.w, 1.0));
			vec2 q = (fract(p / cell) - vec2(0.5, 0.5)) * cell;
			vec2 hs = vec2(cell.x * 0.32, cell.y * 0.24) * step(0.5, c0.z);
			float win = inside(q.x, -hs.x, hs.x, w.x) * inside(q.y, -hs.y, hs.y, w.y);
			float rim = inside(q.x, -hs.x - 0.1, hs.x + 0.1, w.x) * inside(q.y, -hs.y - 0.1, hs.y + 0.1, w.y);
			alb = mix(alb, vec3(0.62), rim);
			alb = mix(alb, vec3(0.025, 0.03, 0.035), win);
			ro = mix(0.85, 0.08, win);
			sp = mix(0.3, 0.8, win);
		}
		break;
	case 21: // slats, c0.z apart, with the dark between them (screens, the backs of stands, pallets)
		{
			float s = max(c0.z, 0.1);
			float far = smoothstep(0.2, 0.8, w.y / s);
			float k = inside(fract(p.y / s), 0.12, 0.88, w.y / s);
			alb *= mix(mix(0.12, 1.0, k), 0.72, far);
			ro = 0.5;
		}
		break;
	default:
		break;
	}
	if (grime > 0.0 && old > 0.0) {
		float d = clamp(old * grime * (0.35 * smoothstep(0.45, 0.8, run.r) + 0.4 * smoothstep(0.4, 0.75, big.g)), 0.0, 0.8);
		alb = mix(alb, alb * vec3(0.52, 0.48, 0.42), d);
	}
	// (v8.4) what looks down is lit by the pale asphalt and concrete under it, not by the meadows in the sky's lower half
	float down = clamp(-(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 1.4 - 0.2, 0.0, 1.0) * under;
	AO = 1.0 - 0.72 * down;
	em += alb * vec3(0.96, 1.0, 1.04) * 0.24 * down * (1.0 - night);
	ALBEDO = alb;
	NORMAL = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	ROUGHNESS = ro;
	SPECULAR = sp;
	METALLIC = me;
	EMISSION = em;
}

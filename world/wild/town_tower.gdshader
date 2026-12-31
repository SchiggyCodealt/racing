// town_tower.gdshader (v8.3): office towers and blocks of flats at night: boxes; storeys, windows, rooms and their lights are drawn here.
//   UV       metres round the tower's walls, metres above its foot
//   CUSTOM0  style (0 curtain wall, 1 ribbons of windows, 2 windows in a stone grid, 3 flats with balconies, 9 plain), seed 0..1,
//            height of the whole tower, share of the rooms that are lit
//   COLOR    the wall (linear)
// Far away windows melt into lumps of twice, four times ... their size, so the towers glitter without flickering.
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;

varying flat vec4 c0;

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
	TANGENT = normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV;
	vec2 w = max(fwidth(p), vec2(1e-4));
	int style = int(c0.x + 0.5);
	float seed = c0.y;
	vec2 sp = vec2(seed * 517.0, seed * 131.0);
	vec4 n = texture(tex_noise, p * vec2(0.021, 0.013) + sp);
	vec3 alb = COLOR.rgb * (0.8 + 0.4 * n.r);
	vec3 em = vec3(0.0);
	float ro = 0.7;
	float sp2 = 0.4;
	if (style < 8) {
		vec2 cell = style == 0 ? vec2(1.5, 3.9) : (style == 1 ? vec2(3.0, 3.7) : (style == 2 ? vec2(2.9, 3.5) : vec2(3.7, 3.05)));
		vec4 win = style == 0 ? vec4(0.04, 1.46, 0.75, 3.84) : (style == 1 ? vec4(0.05, 2.95, 1.0, 3.1) : (style == 2 ? vec4(0.6, 2.3, 0.85, 2.75) : vec4(0.35, 3.35, 0.12, 2.5)));
		vec2 lump = exp2(max(vec2(0.0), ceil(log2(w * 1.1 / cell))));
		float big = max(lump.x, lump.y);
		vec2 id = floor(p / (cell * lump));
		vec2 q = mod(p, cell);
		float share = (win.y - win.x) * (win.w - win.z) / (cell.x * cell.y);
		float cov = mix(inside(q.x, win.x, win.y, w.x) * inside(q.y, win.z, win.w, w.y), share, smoothstep(0.3, 0.9, max(w.x / cell.x, w.y / cell.y)));
		// rooms: several bays share a lamp in an office; some storeys are all lit, some all dark
		float many = style == 0 ? 3.0 : 1.0;
		float room = floor(p.x / (cell.x * max(many, lump.x)));
		float fl = id.y;
		float whole = hash(vec2(fl, sp.x));
		float k = hash(vec2(room, fl) + sp);
		// (neighbours on a storey are alike: one firm, the same lamps)
		float k2 = mix(hash(vec2(fl, floor(room / 6.0)) + sp.yx), hash(vec2(fl, room) + sp.yx), style == 3 ? 1.0 : 0.4);
		float want = c0.w;
		if (style < 3) want = whole < 0.10 ? 0.95 : (whole < 0.30 ? 0.04 : want);
		float lit = step(1.0 - want, k);
		lit = mix(lit, want * (0.35 + 1.3 * k), smoothstep(1.5, 5.0, big));
		vec3 c;
		if (style == 3) {
			c = k2 < 0.68 ? vec3(1.0, 0.62, 0.32) : (k2 < 0.92 ? vec3(1.0, 0.82, 0.6) : vec3(0.45, 0.65, 1.0));
		} else {
			vec3 own = seed < 0.35 ? vec3(1.0, 0.8, 0.56) : (seed < 0.75 ? vec3(1.0, 0.91, 0.76) : vec3(0.78, 0.91, 1.0));
			c = mix(own, k2 < 0.5 ? vec3(1.0, 0.74, 0.46) : vec3(0.85, 0.95, 1.0), step(0.92, hash(vec2(k2, k))));
		}
		// most rooms are dim, a few bright; every window a little different
		float power = (0.10 + 0.95 * k2 * k2 * k2) * (style == 3 ? 0.8 : 0.9) * (0.72 + 0.28 * hash(vec2(id.x, fl) + sp * 1.7));
		// the room behind the glass: lamps under its ceiling, people's things below, a wall behind; blinds here and there
		vec3 V = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), max(dot(VIEW, NORMAL), 0.1));
		float near = 1.0 - smoothstep(0.06, 0.22, w.y / cell.y);
		if (near > 0.0) {
			vec2 h = p - V.xy / V.z * 3.0;
			float hy = h.y - floor(p.y / cell.y) * cell.y;
			float hx = h.x;
			float inner = hy > cell.y - 0.35 ? 1.25 + 1.4 * step(abs(fract(hx / 1.5) - 0.5), 0.22) : (hy < 0.2 ? 0.25 : 0.62);
			inner *= 1.0 - 0.65 * step(0.45, hash(floor(vec2(hx / 0.8, fl * 3.0)) + sp)) * step(hy, 1.0 + 0.6 * hash(floor(vec2(hx / 0.8, 9.0)))) * step(0.2, hy);
			float blind = step(0.72, hash(vec2(floor(p.x / (cell.x * (style == 0 ? 2.0 : 1.0))), fl) + 7.7));
			inner = mix(inner, 0.7, blind * step(win.w - (win.w - win.z) * k2, q.y));
			power *= mix(1.0, inner, near);
		}
		vec3 glass = vec3(0.012, 0.016, 0.022);
		alb = mix(alb, glass, cov);
		if (style == 3) {   // balconies: a slab and a railing before each storey
			float rail = inside(q.y, 0.0, 1.0, w.y) * step(0.5, fract(floor(p.x / (cell.x * 2.0)) * 0.5 + seed)) * (1.0 - smoothstep(0.2, 0.6, w.y / cell.y));
			alb = mix(alb, COLOR.rgb * 0.7, rail * 0.55);
			cov *= 1.0 - rail * 0.6;
		}
		em = c * lit * power * cov * energy;
		ro = mix(0.75, 0.07, cov * near);
		sp2 = mix(0.35, 0.75, cov);
		// the hall below, the plant floors above, a line of light at the edges of some
		float hall = 1.0 - smoothstep(5.2, 5.4, p.y);
		// (glass between pillars, some of it a dark shop or a lit foyer, a canopy's shadow line above)
		float bay = floor(p.x / 6.0);
		float bx = mod(p.x, 6.0);
		float pane = inside(bx, 0.55, 5.45, w.x) * inside(p.y, 0.45, 4.3, w.y);
		float bars = 1.0 - 0.75 * inside(abs(mod(bx, 1.225) - 0.55), -1.0, 0.05, w.x) * (1.0 - smoothstep(0.1, 0.4, w.x));
		float open = hash(vec2(bay, sp.x + 3.0));
		float room2 = open < 0.3 ? 0.03 : 0.12 + 0.5 * open * open;
		vec3 inner2 = mix(vec3(1.0, 0.78, 0.52), vec3(0.95, 0.97, 1.0), step(0.75, hash(vec2(bay, sp.y))));
		inner2 *= (0.45 + 0.75 * smoothstep(1.0, 4.2, p.y)) * (0.6 + 0.5 * hash(floor(vec2(p.x * 1.4, p.y * 0.9)) + sp));
		em = mix(em, inner2 * room2 * pane * bars * energy, hall * step(0.0, p.y));
		alb = mix(alb, mix(COLOR.rgb * 0.9 + 0.02, glass, pane), hall);
		float plant = inside(p.y, c0.z * 0.52, c0.z * 0.52 + 4.0, 0.2) * step(70.0, c0.z);
		em *= 1.0 - plant;
		alb = mix(alb, COLOR.rgb * 0.35, plant);
	}
	// the glow of the streets on the lower storeys
	em += COLOR.rgb * vec3(1.0, 0.7, 0.42) * 0.16 * energy * exp(-max(p.y, 0.0) / 16.0);
	ALBEDO = alb;
	EMISSION = em;
	ROUGHNESS = ro;
	SPECULAR = sp2;
}

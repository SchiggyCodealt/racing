// real_cityroof.gdshader (v8.0): roofs, cornices, copings and soffits of the ordinary buildings, and (as a
// MultiMesh) everything box-shaped on them: slabs, parapets, handrails, lift houses, machines, solar panels, pools.
//   mesh:      UV in metres, COLOR (linear), CUSTOM0.x = texture layer (data/sites/city_kinds.json layers), .y = seed
//   MultiMesh: a unit cube scaled by its transform; COLOR; INSTANCE_CUSTOM = layer, seed, kind (city_kit.gd BOX), size of a tile
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform bool boxes = false;

varying flat vec4 cu;
varying vec3 loc;
varying flat vec3 size;
varying vec3 wpos;
varying flat vec3 face;

void vertex() {
	cu = boxes ? INSTANCE_CUSTOM : vec4(CUSTOM0.xy, 0.0, 0.0);
	size = vec3(1.0);
	loc = VERTEX;
	face = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (boxes) {
		size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec3 m = VERTEX * size;
		UV = abs(NORMAL.y) > 0.5 ? m.xz : (abs(NORMAL.x) > 0.5 ? m.zy : m.xy);
	}
	vec3 up = abs(NORMAL.y) > 0.99 ? vec3(0.0, 0.0, -1.0) : vec3(0.0, 1.0, 0.0);
	TANGENT = normalize(cross(up, NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	float layer = floor(cu.x + 0.5);
	float kind = floor(cu.z + 0.5);
	float tile = layer > 4.5 && layer < 5.5 ? 3.0 : (layer > 5.5 && layer < 6.5 ? 3.0 : (layer > 7.5 ? 3.2 : 2.5));
	vec2 uv = vec2(UV.x, -UV.y) / tile + (layer > 4.5 && layer < 5.5 ? vec2(cu.y * 7.0, 0.0) : vec2(cu.y * 37.0));
	vec3 n = vec3(0.0, 0.0, 1.0);
	vec3 alb = COLOR.rgb;
	float ro = 0.8;
	float sp = 0.4;
	float ao = 1.0;
	vec4 m = texture(tex_noise, wpos.xz * 0.035 + wpos.y * 0.02 + cu.y);
	vec4 m3 = texture(tex_noise, wpos.xz * 0.19 + cu.y);
	if (layer < 8.5) {
		vec3 a = texture(tex_alb, vec3(uv, layer)).rgb / 0.6;
		vec4 d = texture(tex_det, vec3(uv, layer));
		alb *= a;
		n = vec3((d.rg * 2.0 - 1.0) * 0.9, 1.0);
		ro = d.b;
		ao = d.a;
	} else {                                       // zinc: standing seams
		float s = abs(fract(UV.x / 0.55) - 0.5) * 0.55;
		float w = fwidth(UV.x);
		alb *= 1.0 - 0.3 * (1.0 - smoothstep(0.01, 0.03 + w, s)) * (1.0 - smoothstep(0.1, 0.3, w));
		ro = 0.42;
		sp = 0.7;
	}
	float flat_ = step(0.95, face.y) * (boxes ? 0.0 : 1.0);
	// weather: pale and dark patches, on flat roofs where water stood
	alb *= mix(0.92, 0.82, flat_) + mix(0.16, 0.36, flat_) * m.r;
	alb = mix(alb, alb * vec3(0.62, 0.6, 0.57), smoothstep(0.55, 0.75, m.g) * (0.14 + 0.5 * flat_));
	alb *= mix(1.0, 0.9 + 0.2 * m3.g, 0.7);
	if (boxes && kind > 0.5) {
		vec3 q = loc * size;
		if (kind < 1.5) {                            // a machine: grille on the sides, a fan on top
			if (abs(face.y) < 0.5) {
				float s = fract(q.y / 0.07);
				alb *= mix(0.45 + 0.55 * s, 0.75, smoothstep(0.02, 0.06, fwidth(q.y))) * step(0.06, loc.y) + 0.4 * step(loc.y, 0.06);
			} else {
				float r = length(q.xz - size.xz * 0.5) / (min(size.x, size.z) * 0.5);
				alb *= r < 0.8 ? 0.3 + 0.2 * step(0.5, fract(r * 5.0)) : 1.0;
			}
			ro = 0.5;
		} else if (kind < 2.5) {                     // solar panel
			vec2 g = vec2(fract(q.x / (size.x / 6.0)), fract(q.z / (size.z / 3.0)));
			float l = step(0.05, min(g.x, g.y)) * step(max(g.x, g.y), 0.95);
			alb = face.y > 0.5 ? mix(vec3(0.3, 0.32, 0.35), vec3(0.012, 0.02, 0.05), l) : vec3(0.35);
			ro = face.y > 0.5 ? 0.12 : 0.5;
			sp = 0.8;
			n = vec3(0.0, 0.0, 1.0);
		} else if (kind < 3.5) {                     // pool: tiles, water a hand below the rim
			vec2 e = min(q.xz, size.xz - q.xz);
			float rim = step(0.35, min(e.x, e.y));
			if (face.y > 0.5 && rim > 0.5) {
				vec4 r1 = texture(tex_noise, wpos.xz * 0.16 + TIME * 0.013);
				vec4 r2 = texture(tex_noise, wpos.xz * 0.23 - TIME * 0.017);
				float ca = pow(1.0 - abs(r1.g + r2.b - 1.0) * 2.2, 8.0);
				alb = vec3(0.05, 0.36, 0.45) + vec3(0.12, 0.2, 0.2) * clamp(ca, 0.0, 1.0);
				n = normalize(vec3((r1.rg + r2.gb - 1.0) * 0.12, 1.0));
				ro = 0.05;
				sp = 0.6;
			} else {
				alb = vec3(0.72, 0.68, 0.6);
			}
		} else if (kind < 4.5) {                     // painted metal, plain
			ro = 0.4;
			sp = 0.5;
			n = vec3(0.0, 0.0, 1.0);
			alb = COLOR.rgb * (0.9 + 0.2 * m3.g);
		} else if (kind > 5.5 && kind < 6.5) {       // a dormer's front: window and frame
			vec2 g = q.xy;
			vec2 e = min(g, size.xy - g);
			float glass = step(0.17, min(e.x, e.y)) * step(0.05, abs(g.x - size.x * 0.5)) * step(0.5, face.z);
			alb = mix(alb, vec3(0.05, 0.06, 0.07), glass);
			ro = mix(ro, 0.06, glass);
			sp = mix(sp, 0.9, glass);
		} else if (kind > 6.5) {                     // boards
			float s = fract(q.x / 0.14);
			float w = smoothstep(0.03, 0.09, fwidth(q.x));
			float id = fract(sin(floor(q.x / 0.14) * 12.9898 + cu.y * 70.0) * 43758.5);
			alb = COLOR.rgb * mix((0.8 + 0.35 * id) * (s < 0.06 ? 0.35 : 1.0), 0.93, w) * (0.85 + 0.3 * m3.r);
			ro = 0.8;
			n = vec3(0.0, 0.0, 1.0);
		} else {                                     // cloth or wood
			ro = 0.95;
			sp = 0.2;
			n = vec3(0.0, 0.0, 1.0);
			alb = COLOR.rgb;
		}
	}
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * n.z);
	ALBEDO = clamp(alb, vec3(0.0), vec3(0.86));
	ROUGHNESS = ro;
	SPECULAR = sp;
	AO = ao;
}

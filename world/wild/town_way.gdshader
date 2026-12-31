// town_way.gdshader (v8.3): the town's own roads and tracks: the other carriageway, flyovers, streets, the railway's bed.
//   UV       metres from the middle, metres along;  CUSTOM0 half its width, lanes on the whole width, kind (0 one way, 1 both ways,
//            2 railway, 3 street, 4 pavement with kerbs, 5 without), metres from lamp to lamp (0: none)
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tex_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray tex_det : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_noise : filter_linear_mipmap, repeat_enable;
uniform float night = 0.0;

varying flat vec4 c0;

float inside(float x, float a, float b, float w) {
	return clamp(min(x - a, b - x) / w + 0.5, 0.0, 1.0);
}

void vertex() {
	c0 = CUSTOM0;
	TANGENT = normalize(cross(vec3(0.0, 0.0, 1.0), NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);
}

void fragment() {
	vec2 p = UV;
	vec2 w = max(fwidth(p), vec2(1e-4));
	float h = c0.x;
	int kind = int(c0.z + 0.5);
	vec4 n = texture(tex_noise, p * vec2(0.11, 0.017));
	vec3 grain = texture(tex_alb, vec3(p / 3.0, 6.0)).rgb / 0.6;
	vec3 alb = vec3(0.052, 0.054, 0.058) * grain * (0.75 + 0.5 * n.r);
	float ro = 0.82;
	vec3 em = vec3(0.0);
	float wet = night * smoothstep(0.35, 0.65, n.g + 0.15);
	ro = mix(ro, 0.22, wet);
	if (kind == 2) {   // ballast and rails
		alb = vec3(0.13, 0.115, 0.10) * grain;
		ro = 0.95;
		for (float t = -1.0; t < 1.5; t += 2.0) {
			float x = p.x - t * h * 0.46;
			float sl = inside(abs(x), -1.0, 1.25, w.x) * inside(abs(fract(p.y / 0.65) - 0.5) * 0.65, -1.0, 0.13, w.y);
			alb = mix(alb, vec3(0.24, 0.23, 0.21), sl * (1.0 - smoothstep(0.2, 0.6, w.y)));
			float r = inside(abs(abs(x) - 0.72), -1.0, 0.04, max(w.x, 0.02));
			alb = mix(alb, vec3(0.45, 0.43, 0.4), r);
			ro = mix(ro, 0.35, r);
		}
	} else if (kind > 3) {   // slabs and a kerb
		vec2 q = abs(fract(p / vec2(0.8, 0.8)) - 0.5) * 0.8;
		float joint = max(inside(q.x, 0.385, 1.0, w.x), inside(q.y, 0.385, 1.0, w.y)) * (1.0 - smoothstep(0.1, 0.5, max(w.x, w.y)));
		alb = vec3(0.20, 0.195, 0.185) * grain * (0.7 + 0.6 * n.r) * (1.0 - 0.45 * joint);
		alb = mix(alb, vec3(0.34), kind == 4 ? inside(abs(p.x), h - 0.22, h + 1.0, w.x) : 0.0);
		em += alb * vec3(1.0, 0.78, 0.52) * 0.35 * night;
	} else {
		float lanes = c0.y;
		float lw = (2.0 * h - 1.4) / lanes;
		float x = p.x + h - 0.7;
		float k = floor(x / lw + 0.5);
		float d = abs(x - k * lw);
		float mark = 0.0;
		if (k > 0.5 && k < lanes - 0.5) {
			bool mid = kind != 0 && abs(k - lanes * 0.5) < 0.1;
			mark = inside(d, -1.0, 0.08, w.x) * (mid ? 1.0 : mix(step(fract(p.y / 12.0), 0.4), 0.4, smoothstep(2.0, 8.0, w.y)));
		} else if (kind != 3) {
			mark = inside(d, -1.0, 0.1, w.x);
		}
		alb = mix(alb, vec3(0.72), mark * (0.7 + 0.3 * n.b));
	}
	if (c0.w > 0.0 && night > 0.0) {
		float s = (fract(p.y / c0.w + 0.5) - 0.5) * c0.w;
		float pool = 1.0 / (1.0 + (s * s + p.x * p.x * 0.7) / 60.0);
		em += alb * vec3(1.0, 0.84, 0.62) * pool * pool * 2.6 * night;
	}
	ALBEDO = alb;
	ROUGHNESS = ro;
	SPECULAR = 0.5;
	EMISSION = em;
}

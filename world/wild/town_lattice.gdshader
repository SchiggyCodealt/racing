// town_lattice.gdshader (v8.3): lattice girders (cranes, coasters, roof trusses, masts) drawn on flat faces: two chords and a zigzag.
//   UV: x metres along, y 0..1 across; CUSTOM0: -, glow, length of a field (m), width of the face (m); COLOR: paint
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

varying flat vec4 c0;

void vertex() {
	c0 = CUSTOM0;
}

void fragment() {
	float wide = c0.w;
	vec2 p = vec2(UV.x, UV.y * wide);
	vec2 w = max(fwidth(p), vec2(1e-4));
	float t = max(wide * 0.035, 0.03);
	float px = max(w.x, w.y);
	float r = max(t, px * 0.7);
	float a = 1.0 - smoothstep(r * 0.8, r * 1.2, min(p.y, wide - p.y));
	float f = c0.z;
	float x = abs(fract(p.x / f) - 0.5) * 2.0;             // 0..1..0 along a field
	float d = abs(x * wide - p.y) / sqrt(1.0 + pow(2.0 * wide / f, 2.0));
	a = max(a, 1.0 - smoothstep(r * 0.6, r, d));
	float up = abs(fract(p.x / f + 0.5) - 0.5) * f;
	a = max(a, 1.0 - smoothstep(r * 0.5, r * 0.9, up));
	a *= mix(1.0, 0.75, smoothstep(t, t * 5.0, px));
	float far = smoothstep(0.35, 0.9, px / wide);
	a = mix(a, 0.35, far);
	ALPHA = a;
	ALBEDO = COLOR.rgb * (FRONT_FACING ? 1.0 : 0.7);
	EMISSION = COLOR.rgb * c0.y;
	ROUGHNESS = 0.5;
	SPECULAR = 0.4;
}

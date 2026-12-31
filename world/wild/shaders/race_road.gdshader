// race_road.gdshader (v8.3): the surface of a walled track's road, see race.gdshaderinc.
// Mesh: UV = (m left of the middle, m along), CUSTOM0 = line, CUSTOM1 = lay.
shader_type spatial;
render_mode cull_back;

#include "race.gdshaderinc"

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	line = CUSTOM0;
	lay = CUSTOM1;
	roofed = 1.0 - COLOR.r;
}

void fragment() {
	vec3 a;
	float r;
	vec2 n;
	float s = 0.42;
	asphalt(wpos.xz, road_uv, line, vec2(0.0), 1.0, 1.0, 0.0, a, r, n);
	if (lay.x > 0.01) {
		vec3 c;
		float cr;
		vec2 cn;
		cobbles(road_uv, rubber(road_uv, line) * 0.7, c, cr, cn);
		float k = step(0.5, lay.x + (texture(macro_tex, road_uv / 3.0).a - 0.5) * 0.10 * step(lay.x, 0.99));
		a = mix(a, c, k);
		r = mix(r, cr, k);
		n = mix(n, lay.zw * cn.x + vec2(-lay.w, lay.z) * cn.y, k);
	}
	soak(wpos.xz, road_uv, a, r, n, s);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float near = 1.0 / (1.0 + length(VERTEX) * 0.02);
	vec3 w = tilt(up, n, 0.75 * near);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = s;
	AO = 1.0 - 0.85 * lay.y;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = lamplight(wpos, w, normalize(CAMERA_POSITION_WORLD - wpos), a, r);
}

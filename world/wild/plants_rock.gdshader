// plants_rock.gdshader (v8.2)
// ------------------------------------------------------------------
// Loose rocks (world/wild/plants.gd; the shapes: tools/real/plants/wild_rocks.py): scanned shapes, thinned, with the photo of
// one of four kinds of rock projected from three sides, moss or dust on top, snow above its line, earth at the foot.
//   COLOR: r shade (cracks, undersides), g edges worn bare (light); INSTANCE_CUSTOM as in plants.gdshader
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float real_wet;

uniform sampler2DArray rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rock_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = 0.0;
uniform float tile = 2.2;            // m a picture
uniform vec3 tone_a = vec3(1.0);
uniform vec3 tone_b = vec3(1.0);
uniform vec3 cover = vec3(0.07, 0.09, 0.03); // moss, lichen, sand on top
uniform float covered = 0.3;
uniform vec3 earth = vec3(0.2, 0.15, 0.1);   // what it stands in
uniform float strata = 0.0;          // bands in the rock
uniform float from = 0.0;
uniform float to = 60.0;
uniform float fade = 8.0;
uniform vec4 snow = vec4(1e6, 20.0, 0.0, 1.0);

varying flat float v_fade;
varying vec3 v_p;
varying vec3 v_n;
varying flat vec3 v_tint;
varying float v_foot;
varying flat float v_snow;
varying flat vec3 v_x;
varying flat vec3 v_y;
varying flat vec3 v_z;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	v_fade = to > 0.0 ? 1.0 - smoothstep(to - fade, to, d) : 1.0;
	if (from > 0.0) {
		float q = smoothstep(from - fade, from, d);
		if (q < 1.0) { v_fade = -q; }
	}
	float s = length(MODEL_MATRIX[1].xyz);
	v_p = VERTEX * s + vec3(INSTANCE_CUSTOM.b * 37.0, 0.0, INSTANCE_CUSTOM.r * 19.0);
	v_n = NORMAL;
	v_x = MODEL_MATRIX[0].xyz / s;
	v_y = MODEL_MATRIX[1].xyz / s;
	v_z = MODEL_MATRIX[2].xyz / s;
	v_foot = VERTEX.y * s;
	v_tint = INSTANCE_CUSTOM.rgb;
	v_snow = snow.z * smoothstep(snow.x - snow.y * 0.5, snow.x + snow.y * 0.5, at.y);
	if ((to > 0.0 && d > to) || (from > 0.0 && d < from - fade)) { VERTEX = vec3(0.0); }
}

float pattern(vec2 p) {
	return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715))));
}

void fragment() {
	if (v_fade < 0.999) {
		float p = pattern(FRAGCOORD.xy);
		if (v_fade >= 0.0 ? p > v_fade : p <= 1.0 + v_fade) { discard; }
	}
	vec3 n0 = normalize(v_n);
	vec3 w = pow(abs(n0), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 q = v_p / tile;
	vec4 a = texture(rock_albedo, vec3(q.zy, layer)) * w.x + texture(rock_albedo, vec3(q.xz, layer)) * w.y + texture(rock_albedo, vec3(q.xy, layer)) * w.z;
	vec4 nx = texture(rock_normal, vec3(q.zy, layer));
	vec4 ny = texture(rock_normal, vec3(q.xz, layer));
	vec4 nz = texture(rock_normal, vec3(q.xy, layer));
	float ao = nx.a * w.x + ny.a * w.y + nz.a * w.z;
	vec3 bump = vec3(0.0, 1.0 - 2.0 * nx.y, nx.x * 2.0 - 1.0) * w.x + vec3(ny.x * 2.0 - 1.0, 0.0, 1.0 - 2.0 * ny.y) * w.y + vec3(nz.x * 2.0 - 1.0, 1.0 - 2.0 * nz.y, 0.0) * w.z;
	bump.y = -bump.y;
	vec3 n = normalize(n0 + bump * 0.9);
	vec3 col = a.rgb * mix(tone_a, tone_b, v_tint.g) * mix(0.80, 1.18, v_tint.r);
	if (strata > 0.0) {
		float b = sin(v_foot * 5.1 + sin(v_p.x * 1.3) * 0.5) * 0.5 + sin(v_foot * 13.7 + 1.0) * 0.3;
		col *= 1.0 + strata * b * (1.0 - w.y);
	}
	col *= mix(0.78, 1.16, COLOR.g);
	// moss or sand where it can lie, earth at the foot, snow
	float top = smoothstep(0.45, 0.85, n.y + (ao - 0.6) * 0.5 + (v_tint.b - 0.5) * 0.3);
	col = mix(col, cover * (0.7 + 0.6 * a.g / max(a.r + a.g, 0.05)), top * covered);
	float foot = 1.0 - smoothstep(0.02, 0.30, v_foot + (ao - 0.6) * 0.35);
	col = mix(col, earth * (0.7 + 0.5 * ao), foot * 0.75);
	float lies = v_snow * smoothstep(0.42, 0.66, n.y + (ao - 0.7) * 0.35);
	col = mix(col, vec3(0.80, 0.85, 0.92), lies);
	ALBEDO = col * (1.0 - 0.38 * real_wet * (1.0 - lies));
	n = mix(n, n0, lies * 0.7);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_x * n.x + v_y * n.y + v_z * n.z, 0.0)).xyz);
	AO = COLOR.r * ao * (0.45 + 0.55 * smoothstep(-0.05, 0.45, v_foot));
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.92 - 0.45 * real_wet, 0.65, lies);
	SPECULAR = 0.35;
}

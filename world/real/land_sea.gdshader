shader_type spatial;
render_mode cull_disabled;
// land_sea.gdshader (v8.0): the Mediterranean. Four sheets of the same wave photo (land/water.png: R G normal, B height)
// drift over each other; calm in the harbour, choppy outside. land_shore.png: R metres into the sea + 128, G how open.
// What the picture can no longer show of the waves (far away) becomes roughness, so the sun makes a glittering
// road on the water and never one white blob.

uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore : filter_linear, repeat_disable;
uniform vec4 shore_area = vec4(-1100.0, -1300.0, 2304.0, 2704.0);
uniform vec3 deep : source_color = vec3(0.020, 0.175, 0.300);
uniform vec3 shallow : source_color = vec3(0.075, 0.420, 0.430);
uniform vec3 harbour : source_color = vec3(0.045, 0.235, 0.290);
uniform float chop = 1.0;
#include "res://world/real/land_haze.gdshaderinc"

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 sheet(vec2 p, float tile, vec2 drift) {
	vec2 n = texture(waves, p / tile + drift * TIME / tile).rg * 2.0 - 1.0;
	return vec2(n.x, -n.y);
}

void fragment() {
	vec2 p = wp.xz;
	vec2 s = texture(shore, (p - shore_area.xy) / shore_area.zw).rg;
	vec2 out_ = step(shore_area.xy, p) * step(p, shore_area.xy + shore_area.zw);
	float inside = out_.x * out_.y;
	float into = mix(127.0, s.r * 255.0 - 128.0, inside);
	float open = mix(1.0, s.g, inside);
	float d = distance(wp, CAMERA_POSITION_WORLD);
	float px = length(fwidth(p));

	vec2 r = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p;
	vec2 g = sheet(p, 4.3, vec2(0.45, 0.30)) * 0.10;
	g += sheet(r, 13.0, vec2(-0.6, 0.8)) * 0.11;
	g += sheet(p.yx, 41.0, vec2(1.3, 0.5)) * mix(0.03, 0.13, open);
	g += sheet(r.yx, 173.0, vec2(-1.8, 1.1)) * mix(0.01, 0.10, open);
	g *= mix(0.55, 1.15, open) * chop;
	// gusts: darker and lighter patches of ripples
	float gust = texture(waves, p / 420.0 + vec2(TIME * 0.004, 0.0)).b;
	g *= 0.55 + gust * 0.9;
	vec3 n = normalize(vec3(-g.x, 1.0, -g.y));

	vec3 c = mix(harbour, deep, open);
	float near_shore = exp(-max(into, 0.0) / mix(5.0, 22.0, open));
	c = mix(c, shallow, near_shore * mix(0.45, 0.75, open));
	c *= 0.85 + 0.3 * gust;
	c *= mix(1.0, 0.55, exp(-max(into, 0.0) / 1.6) * (1.0 - open)); // the quay's foot
	// surf on the rocks outside
	float fw = texture(waves, p / 9.0 + vec2(TIME * 0.02, -TIME * 0.015)).b;
	float beat = 0.5 + 0.5 * sin(TIME * 0.7 + fw * 9.0 + p.x * 0.05);
	float foam = smoothstep(0.52, 0.80, fw + exp(-max(into, 0.0) / (1.6 + 1.6 * beat)) * 0.55 - 0.16) * open * step(into, 14.0);
	ALBEDO = mix(c, vec3(0.86, 0.90, 0.90), foam * 0.85) * mix(1.0, 0.75, inside * 0.0);
	float lost = clamp(px * 0.5, 0.0, 1.0); // waves smaller than a pixel
	ROUGHNESS = mix(mix(0.07, 0.30, sqrt(lost)), 0.8, foam);
	// (in the harbour the low part of what the water mirrors is the town, not the bright sky)
	vec3 v = normalize(CAMERA_POSITION_WORLD - wp);
	float up = reflect(-v, n).y;
	SPECULAR = 0.28 * mix(mix(0.45, 1.0, smoothstep(0.05, 0.34, up)), 1.0, open);
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec4 h = haze(wp, CAMERA_POSITION_WORLD);
	FOG = vec4(h.rgb, clamp(h.a / haze_top * 1.02, 0.0, 1.0));
}

void light() {
	// a normal diffuse part and a sun that never burns out
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 hv = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, hv), 0.0, 1.0);
	float a = max(ROUGHNESS * ROUGHNESS, 0.004);
	float dd = nh * nh * (a * a - 1.0) + 1.0;
	float D = a * a / (PI * dd * dd);
	float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(VIEW, hv), 0.0, 1.0), 5.0);
	float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
	SPECULAR_LIGHT += min(D * f * nl / (4.0 * mix(nl, 1.0, a) * nv + 0.05), 6.0) * ATTENUATION * LIGHT_COLOR / PI;
}

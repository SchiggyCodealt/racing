// life_people_far.gdshader (v8.0)
// ------------------------------------------------------------------
// People further off (world/real/life_crowd.gd): a card each that turns to the camera, with pictures from eight sides of every look,
// sitting, standing, and with the arms up (tools/real/life/bake.py): far_parts = what is top, bottom, hat (r, g, b) and there at all
// (a); far_shape = light and dark, the surface's direction (g, b), hair (a). The colours are the ones the person has near by.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled, alpha_to_coverage;

#include "res://world/real/life_people.gdshaderinc"

uniform sampler2D colours : source_color, filter_nearest, repeat_disable;
uniform sampler2D far_parts : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D far_shape : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 poses[4];        // width, height, foot of the pictures
uniform vec2 cells = vec2(32.0, 20.0);
uniform float looks = 20.0;
uniform int first = 0;        // (v8.2) the first of the four poses the pictures have (2: nobody sits)

varying flat float v_fade;
varying flat vec2 v_cell;
varying flat vec3 v_top;
varying flat vec3 v_bottom;
varying flat vec3 v_hat;
varying flat vec3 v_hair;
varying flat vec3 v_skin;
varying flat float v_low;
varying vec3 v_right;
varying vec3 v_face;
varying float v_y;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	v_fade = fade_of(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (from <= 0.0) { v_fade = 1.0; }
	ivec4 id = ivec4(INSTANCE_CUSTOM + 0.5);
	if (v_fade == 0.0) {
		VERTEX = vec3(0.0);
	} else {
		int c0 = id.z & 31;
		int c1 = (id.z >> 5) & 31;
		int look = id.w >> 5;
		float who = own(at);
		float e = c0 == c1 ? 0.0 : stirred(at, who);
		float busy = 0.0;
		vec3 gone = near_cars > 0 ? aside(at, who, busy) : vec3(0.0);
		bool up = (e > 0.5 && (c1 == 4 || c1 == 5 || c1 == 13)) || busy > 0.3;
		bool sits = c0 < 8 && first > 0;
		int pose = (c0 < 8 && !sits ? 0 : 2) + (up ? 1 : 0) - first;
		vec3 face = PROJECTION_MATRIX[3][3] > 0.5 ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - at;
		face.y = 0.0;
		face = normalize(face + vec3(0.0001, 0.0, 0.0));
		vec3 right = vec3(face.z, 0.0, -face.x);
		float s = length(MODEL_MATRIX[1].xyz);
		vec4 q = poses[pose];
		float hop = up ? 0.03 * abs(sin(TIME * 7.0 + who * 40.0)) : 0.0;
		float sway = 0.012 * sin(TIME * (0.7 + who) + who * 90.0) * UV.y;
		vec3 w = right * (VERTEX.x * q.x + sway) * s + vec3(0.0, (VERTEX.y * q.y + q.z + hop) * s, 0.0);
		mat3 m = upright(mat3(MODEL_MATRIX));
		vec3 l = transpose(m) * face;
		if (sits) { w.y = w.y * 0.76 - 0.45 * s; }
		if (c0 == WALK) {
			vec2 q2 = walked(float(id.w & 31) / 32.0);
			w.y += -MODEL_MATRIX[2].y / s * q2.x * s;
			w -= m[2] * q2.x;
			if (q2.y > 1.57 && q2.y < 4.71) { l = -l; }
		} else if (near_cars > 0) {
			// (it goes with the ground)
			vec3 q3 = transpose(m) * gone / (s * s);
			w += gone + vec3(0.0, MODEL_MATRIX[0].y * q3.x + MODEL_MATRIX[2].y * q3.z + 0.22 * busy, 0.0);
		}
		VERTEX = transpose(m) * w / (s * s);
		// (what the axes' lean would add)
		VERTEX.y -= (MODEL_MATRIX[0].y * VERTEX.x + MODEL_MATRIX[2].y * VERTEX.z) / s;
		// the side: 0 from the front (-z), a quarter turn on from its left (-x)
		float side = floor(atan(-l.x, -l.z) / TAU * 8.0 + 8.5);
		float n = (float(pose) * looks + float(look)) * 8.0 + mod(side, 8.0);
		v_cell = vec2(mod(n, cells.x), floor(n / cells.x));
		v_right = right;
		v_face = face;
		v_low = c0 < 8 ? 1.0 : 0.0;
	}
	v_y = UV.y;
	v_top = texelFetch(colours, ivec2(id.x & 63, 0), 0).rgb;
	v_bottom = texelFetch(colours, ivec2(id.x >> 6, 1), 0).rgb;
	v_hat = texelFetch(colours, ivec2(id.y & 15, 2), 0).rgb;
	v_hair = texelFetch(colours, ivec2((id.y >> 4) & 15, 3), 0).rgb;
	v_skin = texelFetch(colours, ivec2(id.y >> 8, 4), 0).rgb;
}

void fragment() {
	if (dropped(v_fade, FRAGCOORD.xy)) { discard; }
	vec2 uv = (v_cell + UV) / cells;
	vec2 dx = dFdx(UV) / cells;
	vec2 dy = dFdy(UV) / cells;
	vec4 p = textureGrad(far_parts, uv, dx, dy);
	vec4 q = textureGrad(far_shape, uv, dx, dy);
	vec2 px = UV * vec2(64.0, 96.0);
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = p.a * (1.0 + lod * 0.3);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.55;
	ALPHA_TEXTURE_COORDINATE = px;
	float bare = max(0.0, 1.0 - p.r - p.g - p.b - q.a);
	vec3 col = v_top * p.r + v_bottom * p.g + v_hat * p.b + v_hair * q.a + v_skin * bare;
	col /= max(p.r + p.g + p.b + q.a + bare, 0.01);
	float open = q.r * mix(1.0, mix(0.42, 1.0, smoothstep(0.95, 0.35, v_y)), v_low);
	ALBEDO = col * mix(0.62, 1.0, open);
	vec2 d = q.gb * 2.0 - 1.0;
	vec3 w = v_right * d.x + vec3(0.0, 1.0, 0.0) * d.y + v_face * sqrt(max(0.05, 1.0 - dot(d, d)));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ROUGHNESS = 0.9;
	AO = open;
	AO_LIGHT_AFFECT = 0.5;
}

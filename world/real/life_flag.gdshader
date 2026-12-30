// life_flag.gdshader (v8.0)
// ------------------------------------------------------------------
// Flags (world/real/life_crowd.gd): in people's hands (they follow the hand of the person's clip, the cloth trails behind the
// swing), or on poles, in the wind. One mesh: a pole of three sides and a cloth, UV = across and down it.
//   INSTANCE_CUSTOM: x design (a cell of `designs`, 4 x 4), y width in cm; z, w: the person's numbers (life_people.gdshaderinc),
//   or z = 2000 and w = the pole's height in cm
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://world/real/life_people.gdshaderinc"

global uniform vec4 real_wind;
uniform sampler2D designs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying flat float v_cell;
varying float v_shade;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	ivec4 id = ivec4(INSTANCE_CUSTOM + 0.5);
	float wide = float(id.y) * 0.01;
	vec3 foot = vec3(0.0);
	vec3 axis = vec3(0.0, 1.0, 0.0);
	vec3 trail_dir;
	float tall;
	float who = own(at);
	mat3 back = transpose(upright(mat3(MODEL_MATRIX))) / dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	vec3 wind = back * vec3(real_wind.x, 0.0, real_wind.y);
	float beat;
	float slack;
	if (id.z >= 2000) {
		tall = float(id.w) * 0.01;
		trail_dir = wind;
		beat = 1.0;
		slack = 0.10;
	} else {
		int look = id.w >> 5;
		int clip = id.z & 31;
		float phase = fract(float(id.w & 31) / 32.0 + who * 0.37);
		tall = wide * 1.35;
		int row0 = look * clips * FRAMES;
		vec4 grip = vec4(texelFetch(bones, ivec2(58, row0), 0).xyz, 1.0);
		vec4 dir = vec4(texelFetch(bones, ivec2(59, row0), 0).xyz, 0.0);
		mat4 m = moved(look, clip, phase, HAND);
		mat4 o = moved(look, clip, phase - 0.07, HAND);
		axis = normalize((dir * m).xyz);
		foot = (grip * m).xyz - axis * tall * 0.18;
		vec3 top = foot + axis * tall;
		vec3 was = (grip * o).xyz + normalize((dir * o).xyz) * tall * 0.82;
		trail_dir = (was - top) * 5.0 + wind * 0.45 + vec3(0.0, -0.12, 0.0);
		if (near_cars > 0) {
			float busy;
			foot += back * aside(at, who, busy);
			foot.y += 0.22 * busy;
		}
		beat = 1.7;
		slack = 0.16;
	}
	vec3 along = normalize(trail_dir - axis * dot(trail_dir, axis) + vec3(0.001));
	vec3 side = normalize(cross(axis, along));
	if (UV.y < 0.0) {
		float r = id.z >= 2000 ? 0.022 : 0.009;
		VERTEX = foot + axis * VERTEX.y * tall + (along * VERTEX.x + side * VERTEX.z) * r;
		NORMAL = normalize(along * 0.6 + side);
		v_cell = -1.0;
		v_shade = 1.0;
	} else {
		float high = wide * 0.66;
		float t = real_wind.w * beat * (3.6 + who) + who * 60.0;
		float x = UV.x;
		float w = sin(t * 1.9 - x * 7.0 + UV.y * 0.9) * 0.6 + sin(t * 1.27 - x * 11.0 - UV.y * 1.7) * 0.4;
		float dw = -cos(t * 1.9 - x * 7.0 + UV.y * 0.9) * 4.2 - cos(t * 1.27 - x * 11.0 - UV.y * 1.7) * 4.4;
		float amp = 0.10 * sqrt(x);
		VERTEX = foot + axis * (tall * 0.985 - UV.y * high - x * x * slack * wide) + along * x * wide * 0.96 + side * w * amp * wide;
		NORMAL = normalize(side - along * dw * amp);
		v_cell = float(id.x);
		v_shade = 0.9 + 0.1 * w;
	}
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = n;
	if (v_cell < 0.0) {
		ALBEDO = vec3(0.55);
		ROUGHNESS = 0.5;
	} else {
		vec2 uv = (vec2(mod(v_cell, 4.0), floor(v_cell / 4.0)) + clamp(UV, 0.01, 0.99)) / 4.0;
		vec3 c = texture(designs, uv).rgb * v_shade;
		ALBEDO = c;
		BACKLIGHT = c * 0.45;
		ROUGHNESS = 0.8;
		SPECULAR = 0.25;
	}
}

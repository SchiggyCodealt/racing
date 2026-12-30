shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert;
// land_woods.gdshader (v8.2): the woods beyond the grid as pieces of 10 to 30 trees seen from the side (textures.py: woods.png),
// upright cards that turn to the camera. They stand where far.py put them, on the crowns land_far.gdshader paints.
// The instance's matrix holds: column 0 width m, height m, which piece; column 1 slope along x and z, tint; column 3 the place.
#include "res://world/wild/land_haze.gdshaderinc"

uniform sampler2D woods : filter_linear_mipmap_anisotropic, repeat_disable; // R light and dark, G B which way, A
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 lush = vec3(0.03, 0.05, 0.02);
uniform vec3 dry = vec3(0.06, 0.07, 0.03);
uniform vec4 snow = vec4(-1e5, 1.0, 1.0, 0.0); // line m, band m, -, amount
global uniform float real_wet;

varying vec3 colour;
varying float white;
varying vec3 right;
varying vec3 back;
varying vec3 true_to;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 size = MODEL_MATRIX[0].xyz;
	vec3 more = MODEL_MATRIX[1].xyz;
	back = normalize(vec3(CAMERA_POSITION_WORLD.x - at.x, 0.0, CAMERA_POSITION_WORLD.z - at.z));
	right = vec3(back.z, 0.0, -back.x);
	float u = UV.x - 0.5;
	vec3 p = at + right * u * size.x;
	p.y += (1.0 - UV.y) * size.y + dot(more.xy, right.xz) * u * size.x - 1.5;
	true_to = p - CAMERA_POSITION_WORLD;
	VERTEX = squeeze(p, CAMERA_POSITION_WORLD);
	NORMAL = back;
	float n = abs(size.z);
	float turn = fract(more.z * 7.31) < 0.5 ? UV.x : 1.0 - UV.x;
	UV = (vec2(mod(n, 4.0), floor(n / 4.0)) + vec2(turn, UV.y) * vec2(1.0, 0.99)) / 4.0;
	vec4 a = textureLod(noise_tex, at.xz / 97.0, 0.0);
	vec4 b = textureLod(noise_tex, at.zx / 611.0 + 0.3, 0.0);
	colour = mix(lush, dry, clamp(0.5 + (a.a - 0.5) * 1.2 + (b.b - 0.5) * 0.9 + (more.z - 0.5) * 0.7, 0.0, 1.0));
	white = snow.w * (snow.x < -1e4 ? 0.0 : smoothstep(-0.2, 1.6, (at.y - snow.x) / snow.y));
}

void fragment() {
	vec4 t = texture(woods, UV);
	float far = length(true_to);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 n = normalize(right * (t.g * 2.0 - 1.0) * 0.9 + back * 0.65 + vec3(0.0, t.b * 1.1, 0.0));
	vec3 a = colour * (0.35 + 1.35 * t.r) * mix(1.0, 0.7, real_wet);
	a = mix(a, vec3(0.62, 0.66, 0.72), white * smoothstep(0.62, 1.0, t.b * 0.7 + t.r * 0.5) * 0.6);
	ALBEDO = a;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = 0.45 + 0.75 * t.r;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	FOG = haze_at(true_to / far, far);
}

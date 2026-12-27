shader_type spatial;
render_mode unshaded, cull_disabled;
// land_tunnel.gdshader (v8.0): the tunnel's lining. Its light is baked (tools/real/land/tunnel.py): COLOR.r the lamps,
// COLOR.g the daylight from the mouths and the openings (both / 2), COLOR.b what it is. So it costs nothing, looks the
// same at every quality, and the sun or the sky can't leak in. UV = metres along the lap, metres up the wall.

uniform sampler2DArray tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.955, 0.87);
uniform vec3 day_color : source_color = vec3(0.86, 0.94, 1.0);
uniform float lamp_energy = 1.25;
uniform float day_energy = 1.15;

const float PAVING = 1.0;
const float CONCRETE = 2.0;
const float LINING = 8.0;

varying vec3 wp;

void vertex() {
	wp = VERTEX;
}

void fragment() {
	float kind = COLOR.b * 255.0;
	vec3 conc = texture(tex_a, vec3(UV / 4.2, LINING)).rgb;
	vec3 stain = texture(tex_a, vec3(UV.x / 17.0, UV.y / 9.0, CONCRETE)).rgb;
	float s = clamp((stain.g - 0.30) * 4.0 + 0.5, 0.0, 1.0);
	vec3 a = conc;
	if (kind < 30.0) { // the wall: a dark foot, washable cream panels, bare concrete above
		float px = max(fwidth(UV.x), fwidth(UV.y));
		float foot = 1.0 - smoothstep(1.02, 1.06 + px, UV.y);
		float panel = smoothstep(1.06, 1.10 + px, UV.y) * (1.0 - smoothstep(3.28, 3.32 + px, UV.y));
		float rail = 1.0 - smoothstep(0.03, 0.045 + px, abs(UV.y - 3.36));
		vec2 q = abs(fract(vec2(UV.x / 2.75, (UV.y - 1.08) / 1.10)) - 0.5) * vec2(2.75, 1.10);
		float joint = 1.0 - smoothstep(0.008, 0.02 + px, min(1.375 - q.x, 0.55 - q.y));
		vec3 cream = vec3(0.70, 0.67, 0.60) * mix(0.72, 1.05, s);
		cream *= 1.0 - joint * 0.55 * clamp(1.0 - px * 12.0, 0.15, 1.0);
		cream *= mix(0.62, 1.0, smoothstep(1.0, 1.9, UV.y + s * 0.3)); // road dirt
		a = conc * mix(0.42, 0.60, s);
		a = mix(a, cream, panel);
		a = mix(a, conc * vec3(0.20, 0.20, 0.21) * mix(0.8, 1.3, s), foot);
		a = mix(a, vec3(0.10, 0.23, 0.36), rail);
	} else if (kind < 90.0) {
		a = texture(tex_a, vec3(UV / 2.2, CONCRETE)).rgb * mix(0.45, 0.65, s);
	} else if (kind < 150.0) { // the ceiling, sooty
		a = conc * mix(0.22, 0.42, s);
	} else if (kind < 210.0) {
		a = conc * mix(0.75, 0.95, s);
	} else {
		a = vec3(0.30, 0.31, 0.32) * mix(0.7, 1.0, s);
	}
	ALBEDO = a * (COLOR.r * 2.0 * lamp_energy * lamp_color + COLOR.g * 2.0 * day_energy * day_color);
}

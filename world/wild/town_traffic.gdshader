// town_traffic.gdshader (v8.3): cars, lorries, buses and trains on the town's ways (town_path.gdshaderinc). COLOR of the vertex: what it is:
// alpha 0 paint (takes the instance's colour), 0.25 glass, 0.5 rubber and dark parts, 0.75 a lit window, 1 a lamp in the colour of UV2 + b.
shader_type spatial;
render_mode cull_back;
#include "town_path.gdshaderinc"

uniform float night = 1.0;
uniform bool parked = false;   // cars at the kerb: they stand where their transform puts them, lamps out

varying vec3 paint;
varying vec4 what;
varying vec3 lamp;

void vertex() {
	mat3 f;
	float there;
	vec3 w = VERTEX;
	if (parked) {
		f = mat3(1.0);
		there = 1.0;
	} else {
		w = along(INSTANCE_CUSTOM, VERTEX, f, there);
	}
	what = vec4(COLOR.a, UV, there);
	paint = COLOR.rgb;
	lamp = vec3(UV2, 0.0);
	VERTEX = there > 0.5 ? w : vec3(0.0, -900.0, 0.0);
	NORMAL = f * NORMAL;
}

void fragment() {
	float k = what.x;
	ALBEDO = paint;
	ROUGHNESS = 0.32;
	SPECULAR = 0.6;
	if (k < 0.12) {
		ROUGHNESS = 0.3;
	} else if (k < 0.38) {
		ALBEDO = vec3(0.02, 0.024, 0.028);
		ROUGHNESS = 0.08;
	} else if (k < 0.55) {
		ALBEDO = vec3(0.03);
		ROUGHNESS = 0.9;
	} else if (k < 0.8) {   // a train's or bus's lit windows
		float x = fract(what.y / 1.7);
		float on = step(0.06, x) * step(x, 0.94);
		ALBEDO = mix(vec3(0.3), vec3(0.02), on);
		EMISSION = vec3(1.0, 0.92, 0.78) * on * (0.55 + 0.45 * step(0.35, fract(what.y * 0.61 + floor(what.y / 1.7) * 0.37))) * 1.5 * night;
	} else if (k < 0.97 && !parked) {
		EMISSION = lamp.x > 0.5 ? vec3(1.0, 0.06, 0.03) * 3.0 * night : vec3(1.0, 0.95, 0.85) * 6.0 * night;
	}
}

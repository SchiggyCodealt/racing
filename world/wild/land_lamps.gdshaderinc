// land_lamps.gdshaderinc (v8.3): the lights of a town at night mirrored in water: long wavy streaks (land_water, land_sea).

float lamp_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 lamp_colour(float h) {
	return h < 0.45 ? vec3(1.0, 0.62, 0.27) : h < 0.80 ? vec3(1.0, 0.86, 0.64) : h < 0.89 ? vec3(0.62, 0.80, 1.0) : h < 0.95 ? vec3(1.0, 0.16, 0.10) : vec3(0.20, 0.95, 0.80);
}

// r: the mirrored ray (from the waves' own slope); rough: how much of the waves the picture no longer shows
vec3 lamps_in_water(vec3 r, float rough) {
	float az = atan(r.x, r.z) / 6.2831853;
	float el = r.y / max(length(r.xz), 0.02);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float n = i == 0 ? 137.0 : i == 1 ? 311.0 : 523.0;
		float x = az * n + float(i) * 0.37;
		vec2 c = vec2(floor(x), float(i));
		float h = lamp_hash(c);
		if (h < 0.42) {
			continue;
		}
		float high = 0.015 + (i == 0 ? 0.16 : 0.07) * pow(lamp_hash(c + 7.0), 2.0);
		float side = (fract(x) - 0.25 - 0.5 * lamp_hash(c + 3.0)) * (i == 0 ? 3.4 : 2.6);
		float tall = 0.022 + 0.05 * rough;
		float e = exp(-side * side * 9.0) * (exp(-pow((el - high) / tall, 2.0)) + 0.35 * exp(-max(el - high, 0.0) / 0.07) * step(high, el));
		sum += lamp_colour(lamp_hash(c + 11.0)) * e * (0.35 + 0.9 * lamp_hash(c + 5.0));
	}
	return sum;
}

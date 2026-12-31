// town_path.gdshaderinc (v8.3): things that run along the town's ways, moved on the graphics card. The ways lie in a picture, a row each,
// points `step_m` apart (x, y, z). INSTANCE_CUSTOM: row, where it starts (m), speed (m/s, < 0 against the way), metres to the side.
uniform sampler2D path : filter_nearest, repeat_disable;
uniform vec4 ways[8];        // points, closed, -, -
uniform float step_m = 4.0;
uniform bool bend = false;   // long things (trains) bend with the way

vec3 way_at(int row, float s) {
	float n = ways[row].x;
	float f = s / step_m;
	if (ways[row].y > 0.5) {
		f = mod(f, n);
		int a = int(f);
		return mix(texelFetch(path, ivec2(a, row), 0).xyz, texelFetch(path, ivec2(int(mod(float(a) + 1.0, n)), row), 0).xyz, fract(f));
	}
	f = clamp(f, 0.0, n - 1.001);
	int b = int(f);
	return mix(texelFetch(path, ivec2(b, row), 0).xyz, texelFetch(path, ivec2(b + 1, row), 0).xyz, fract(f));
}

// v: the thing's own point, z ahead. Gives its place in the world, and its frame (x right, y up, z ahead).
vec3 along(vec4 c, vec3 v, out mat3 frame, out float there) {
	int row = int(c.x + 0.5);
	float long_ = ways[row].x * step_m;
	float way = c.z < 0.0 ? -1.0 : 1.0;
	float s = mod(c.y + c.z * TIME, long_);
	float at = bend ? s + v.z * way : s;
	vec3 a = way_at(row, at - 2.5);
	vec3 b = way_at(row, at + 2.5);
	vec3 z = normalize(b - a) * way;
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	vec3 y = cross(z, x);
	frame = mat3(x, y, z);
	there = ways[row].y > 0.5 ? 1.0 : step(75.0, min(s, long_ - s));
	return (a + b) * 0.5 + x * (c.w * 1.0 + v.x) + y * v.y + (bend ? vec3(0.0) : z * v.z);
}

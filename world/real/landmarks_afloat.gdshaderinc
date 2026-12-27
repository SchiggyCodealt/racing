// landmarks_afloat.gdshaderinc (v8.0): how a moored boat moves: a slow heave and a small roll, each boat in its own time.
void afloat(inout vec3 v, inout vec3 n, vec3 at, float sway) {
	float t = TIME + at.x * 1.7 + at.z * 2.3;
	float roll = sway * (0.011 * sin(t * 0.83) + 0.005 * sin(t * 1.9));
	float c = cos(roll);
	float s = sin(roll);
	v.yz = vec2(v.y * c - v.z * s, v.y * s + v.z * c);
	n.yz = vec2(n.y * c - n.z * s, n.y * s + n.z * c);
	v.y += sway * (0.035 * sin(t * 0.61) + 0.02 * sin(t * 1.13)) + v.x * sway * 0.0011 * sin(t * 0.7);
}

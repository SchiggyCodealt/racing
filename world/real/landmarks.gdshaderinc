// landmarks.gdshaderinc (v8.0): the look of everything built with tools/real/landmarks/kit.py.
// Colour: rgb = tint / 2, a = layer of the texture array / 255. UV in tiles. UV2: x = how much sky the corner sees,
// y = 1 where a yacht takes its instance's paint, 0.5 where its accent colour (cushions, awnings).
uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nr_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_depth = 1.0;
const float GRIME = 21.0;
varying flat float layer;
varying vec3 wpos;

#ifdef AFLOAT
instance uniform vec4 paint : source_color = vec4(1.0);
instance uniform float sway = 1.0;
instance uniform vec4 accent : source_color = vec4(0.1, 0.15, 0.3, 1.0);
#endif

float slot(float a) {
	return floor(a * 255.0 + 0.5);
}

// Tangents from the screen's derivatives: the meshes don't have to carry them.
vec3 bump(vec3 n, vec3 v, vec2 uv, vec2 xy) {
	vec3 px = dFdx(v);
	vec3 py = dFdy(v);
	vec2 tx = dFdx(uv);
	vec2 ty = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * tx.x + b * ty.x;
	vec3 s = a * tx.y + b * ty.y;
	float m = max(dot(t, t), dot(s, s));
	if (m < 1e-14) {
		return n;
	}
	m = inversesqrt(m);
	float z = sqrt(max(1.0 - dot(xy, xy), 0.05));
	return normalize(t * m * xy.x - s * m * xy.y + n * z);
}

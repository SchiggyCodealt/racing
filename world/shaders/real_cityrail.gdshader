// real_cityrail.gdshader (v8.0): balcony railings of wrought iron, tubes or stone balusters (a MultiMesh of unit quads).
//   INSTANCE_CUSTOM = length and height in metres, pattern (six in assets/real/tex/tr_cityrail), seed; COLOR the paint
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 cu;

void vertex() {
	cu = INSTANCE_CUSTOM;
}

void fragment() {
	float x = UV.x * cu.x / 2.0;
	vec2 cell = vec2(mod(cu.z, 2.0), floor(cu.z / 2.0));
	vec2 q = vec2(fract(x + cu.w), clamp(1.0 - UV.y, 0.004, 0.996));
	vec2 gx = vec2(dFdx(x), -dFdx(UV.y)) / vec2(2.0, 3.0);
	vec2 gy = vec2(dFdy(x), -dFdy(UV.y)) / vec2(2.0, 3.0);
	q.x = clamp(q.x, 0.002, 0.998);
	vec4 t = textureGrad(tex, (cell + q) / vec2(2.0, 3.0), gx, gy);
	float px = max(length(gx * vec2(1024.0, 768.0)), length(gy * vec2(1024.0, 768.0)));
	float mip = max(0.0, log2(max(px, 1e-4)));
	float a = t.a * (1.0 + mip * 0.22);
	ALBEDO = COLOR.rgb * mix(1.0, t.r * 1.15, 0.8);
	ROUGHNESS = cu.z > 3.5 && cu.z < 4.5 ? 0.9 : 0.45;
	SPECULAR = 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = q * vec2(1024.0, 512.0);
}

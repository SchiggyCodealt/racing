// real_cityleaf.gdshader (v8.0): the plants on balconies and roofs (a MultiMesh of crossed cards).
//   INSTANCE_CUSTOM = which clump of tr_cityleaf (0..3), seed; COLOR tints it
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 cu;
varying float up;

void vertex() {
	cu = INSTANCE_CUSTOM;
	up = VERTEX.y;
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.x += sin(TIME * 1.1 + o.x + o.z + VERTEX.y * 2.0) * 0.015 * VERTEX.y;
	NORMAL = normalize(vec3(VERTEX.x, 0.55 + VERTEX.y * 0.4, VERTEX.z));    // lit like a round bush
}

void fragment() {
	vec2 cell = vec2(mod(cu.x, 2.0), floor(cu.x / 2.0));
	vec4 t = texture(tex, (cell + clamp(UV, 0.01, 0.99)) * 0.5);
	ALBEDO = t.rgb * COLOR.rgb * (0.65 + 0.45 * up);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.12, 0.16, 0.05);
	vec2 d = fwidth(UV) * 256.0;
	ALPHA = t.a * (1.0 + max(0.0, log2(max(d.x, d.y) + 1e-4)) * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * 256.0;
}

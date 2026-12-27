// real_cityglass.gdshader (v8.0): glass balustrades (a MultiMesh of unit quads). INSTANCE_CUSTOM = length, height, pane width, seed.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

varying flat vec4 cu;

void vertex() {
	cu = INSTANCE_CUSTOM;
}

void fragment() {
	float x = UV.x * cu.x;
	float w = fwidth(x);
	float n = max(1.0, floor(cu.x / cu.z + 0.5));
	float pw = cu.x / n;
	float d = abs(fract(x / pw + 0.5) - 0.5) * pw;
	float gap = clamp((0.012 - d) / max(w, 1e-4) + 0.5, 0.0, 1.0) * (1.0 - smoothstep(0.02, 0.1, w));
	float i = floor(x / pw);
	float h = fract(sin(i * 12.9 + cu.w * 78.2) * 4375.5);
	ALBEDO = mix(COLOR.rgb, vec3(0.9), gap * 0.6);
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + VIEW * 0.0 + (h - 0.5) * 0.03 * TANGENT);
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 4.0);
	ALPHA = clamp(COLOR.a + fres * 0.5 + gap * 0.25, 0.0, 0.92);
}

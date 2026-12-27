// Pictures of the plants' models for far.gd: mode 0 the colour, 1 the normal seen from the camera (x, y) and the shade.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2DArray leaf_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray leaf_normal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int mode = 0;
uniform vec3 tone : source_color = vec3(1.0);
varying flat float v_layer;
varying float v_leaf;
void vertex() { v_layer = UV2.x; v_leaf = COLOR.a; }
vec3 lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void fragment() {
	vec4 c = texture(leaf_albedo, vec3(UV, v_layer));
	vec4 n = texture(leaf_normal, vec3(UV, v_layer));
	vec2 px = UV * 512.0;
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	if (v_leaf > 0.5 && c.a * (1.0 + lod * 0.16) < 0.42) { discard; }
	if (mode == 0) {
		ALBEDO = c.rgb * mix(vec3(1.0), tone, v_leaf);
	} else {
		vec3 m = n.xyz * 2.0 - 1.0;
		// (the crown's normal on both sides of a leaf: undo Godot's flip on back faces)
		vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
		nn = normalize(nn + (TANGENT * m.x + BINORMAL * m.y) * 0.35);
		ALBEDO = lin(vec3(nn.xy * 0.5 + 0.5, COLOR.r * mix(1.0, n.a, 0.8)));
	}
}

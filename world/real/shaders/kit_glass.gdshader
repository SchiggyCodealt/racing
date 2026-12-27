// kit_glass.gdshader (v8.0): the windows of the pit building: dark, mirroring the sky; a hint of rooms behind.
shader_type spatial;
render_mode cull_back;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float room = fract(sin(floor((wpos.x + wpos.z) / 1.7) * 91.7 + floor(wpos.y / 3.3) * 37.1) * 4375.5);
	ALBEDO = mix(vec3(0.10, 0.125, 0.135), vec3(0.17, 0.165, 0.15), room * 0.8 * smoothstep(0.0, 0.6, UV.y));
	ROUGHNESS = 0.05;
	METALLIC = 0.45;
	SPECULAR = 0.85;
}

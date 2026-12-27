// life_bunting.gdshader (v8.0): strings of pennants that sag and flutter (world/real/life_moving.gd). The instance's x axis is the
// whole span; UV.x = the pennant's number (-1: the line), UV.y = down it; INSTANCE_CUSTOM.x = the span's length (m).
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

global uniform vec4 real_wind;

varying vec3 v_col;

void vertex() {
	float x = VERTEX.x;
	float t = real_wind.w;
	float who = MODEL_MATRIX[3].x * 0.7 + UV.x * 1.7;
	float sag = 4.0 * x * (1.0 - x) * INSTANCE_CUSTOM.x * 0.045;
	float down = max(UV.y, 0.0);
	float blow = dot(normalize(vec2(real_wind.x, real_wind.y) + 0.001), normalize(MODEL_MATRIX[2].xz));
	VERTEX.y = VERTEX.y * (1.0 - 0.25 * down) - sag + 0.02 * sin(t * 1.7 + x * 5.0 + who * 0.1);
	VERTEX.z += sag * 0.25 * blow * (0.8 + 0.3 * sin(t * 1.1)) + down * (0.17 * blow + 0.13 * sin(t * 9.0 + who * 3.0));
	NORMAL = normalize(vec3(0.0, 0.25, 1.0));
	int k = int(mod(UV.x + 0.5, 4.0));
	v_col = UV.x < 0.0 ? vec3(0.6) : k == 0 ? vec3(0.62, 0.02, 0.035) : k == 1 ? vec3(0.82, 0.82, 0.79) : k == 2 ? vec3(0.02, 0.13, 0.42) : vec3(0.85, 0.55, 0.03);
}

void fragment() {
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ALBEDO = v_col;
	BACKLIGHT = v_col * 0.5;
	ROUGHNESS = 0.85;
}

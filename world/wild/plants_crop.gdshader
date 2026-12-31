// plants_crop.gdshader (v8.3)
// ------------------------------------------------------------------
// Fields far from the camera (world/wild/plants.gd): vines, lavender and hedges as plain ridges, corn and sunflowers as slabs, in the colours of
// tools/land/plants.py FAR. No picture, no holes: a few triangles each, so that a hillside of vines still shows its rows a kilometre away.
//   INSTANCE_CUSTOM: r tint, g hue, b beat, a which model (as plants.gdshader)
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D forms : filter_nearest, repeat_disable;   // a line for each model: 24 corners (alpha 0 at the foot .. 1 on top), then their normals
uniform sampler2D looks : filter_nearest, repeat_disable;   // a line for each model: top, side, dots (flowers or ears standing out of the top); linear; alpha: m, how uneven its top is
uniform float from = 130.0;
uniform float fade = 9.0;

varying float v_up;
varying vec3 v_at;
varying flat float v_tint;
varying flat vec3 v_top;
varying flat vec3 v_side;
varying flat vec3 v_dots;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float lumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float d = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	int line = int(INSTANCE_CUSTOM.a * 255.0 + 0.5);
	int corner = int(UV.x + 0.5);
	vec4 form = texelFetch(forms, ivec2(corner, line), 0);
	vec4 look = texelFetch(looks, ivec2(0, line), 0);
	NORMAL = texelFetch(forms, ivec2(corner + 24, line), 0).xyz;
	VERTEX = form.xyz;
	v_top = look.rgb;
	v_side = texelFetch(looks, ivec2(1, line), 0).rgb;
	v_dots = texelFetch(looks, ivec2(2, line), 0).rgb;
	v_up = form.a;
	v_tint = INSTANCE_CUSTOM.r;
	if (d < from - fade * 0.5) {
		VERTEX = vec3(0.0);
	} else {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y += (hash(floor(w.xz * 4.0 + 0.5)) - 0.5) * 2.0 * look.a * form.a;
	}
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// lumps as wide as a plant, as long as they are wider than a pixel; beyond that only the field's slow changes
	float px = max(length(dFdx(v_at)), length(dFdy(v_at)));
	float n1 = mix(lumps(v_at.xz * 2.3 + v_at.y * 3.1), 0.5, smoothstep(0.15, 0.6, px));
	float n2 = mix(lumps(v_at.xz * 0.55 + 7.0), 0.5, smoothstep(0.8, 3.0, px));
	float n3 = lumps(v_at.xz * 0.06);
	float up = smoothstep(0.15, 0.95, v_up + (n1 - 0.5) * 0.5);
	vec3 col = mix(v_side, v_top, up);
	col = mix(col, v_dots, smoothstep(0.55, 0.75, n1) * up * step(0.001, v_dots.r + v_dots.g));
	col *= mix(0.80, 1.18, v_tint) * mix(0.72, 1.28, n1) * mix(0.86, 1.14, n2) * mix(0.88, 1.12, n3);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	AO = mix(0.45, 1.0, up);
	AO_LIGHT_AFFECT = 0.5;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	BACKLIGHT = col * vec3(0.5, 0.5, 0.3) * up;
}

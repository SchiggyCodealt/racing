shader_type spatial;
render_mode world_vertex_coords;
// land.gdshader (v8.2): the ground round the road, drawn as a few square patches whose corners take their heights from a
// texture (land.gd, land_view.gd). A patch's grid turns into the next coarser one before that takes over (dist to `eye`),
// so nothing pops and no cracks open. The look is land.gdshaderinc's.
#include "res://world/wild/land_here.gdshaderinc"

uniform vec3 eye;
uniform float reach = 200.0; // the finest grid (2 m) up to here, every next one twice as far
uniform float cells = 1.0;   // 2: only every second corner (low quality)
// (v8.4) how far the land sinks below a real circuit's paved run-off and gravel (road_circuit.gd draws those): never at their rims
uniform sampler2D run_off : filter_linear, repeat_disable, hint_default_black;

varying vec3 wp;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); // m a cell of the mesh
	vec2 o = MODEL_MATRIX[3].xz;
	vec2 lo = grid.xy;
	vec2 hi = grid.xy + (grid_n - 1.0) * grid.z;
	vec2 v = round((VERTEX.xz - o) / s);
	vec2 q = clamp(o + v * s, lo, hi);
	float far = distance(eye, vec3(q.x, ground_y(q), q.y));
	float k = clamp((far / (reach * s * 0.5) - 0.76) / 0.21, 0.0, 1.0);
	v -= fract(v / cells * 0.5) * 2.0 * cells * k;
	q = clamp(o + v * s, lo, hi);
	VERTEX = vec3(q.x, ground_y(q) - textureLod(run_off, ((q - grid.xy) / grid.z + 0.5) / grid_n, 0.0).r * 0.6, q.y);
	NORMAL = normalize(vec3(ground_y(q - vec2(4.0, 0.0)) - ground_y(q + vec2(4.0, 0.0)), 8.0, ground_y(q - vec2(0.0, 4.0)) - ground_y(q + vec2(0.0, 4.0))));
	wp = VERTEX;
}

void fragment() {
	vec2 p = wp.xz;
	float d = texture(dist, ((p - grid.xy) / grid.z + 0.5) / grid_n).r;
	if (d < -0.35) { // the road lies here
		discard;
	}
	vec2 pdx = dFdx(p);
	vec2 pdy = dFdy(p);
	float lx = length(pdx);
	float ly = length(pdy);
	Place q = here(wp, even_slope((p - grid.xy) / grid.z), d, max(min(lx, ly), max(lx, ly) / 8.0));
	Look o = ground(q, pdx, pdy, CAMERA_POSITION_WORLD);
	ALBEDO = o.a;
	ROUGHNESS = o.rough;
	SPECULAR = o.spec;
	AO = o.ao;
	NORMAL = normalize((VIEW_MATRIX * vec4(o.n, 0.0)).xyz);
}

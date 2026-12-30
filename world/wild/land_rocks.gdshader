shader_type spatial;
render_mode world_vertex_coords;
// land_rocks.gdshader (v8.2): the rock faces set into the steep parts of the ground (land_rocks.scn, made by
// tools/land/rocks.py), in the ground's own look: bare rock where it is steep, soil, grass or snow on the ledges.
#include "res://world/wild/land_here.gdshaderinc"

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec2 pdx = dFdx(wp.xz);
	vec2 pdy = dFdy(wp.xz);
	float lx = length(dFdx(wp));
	float ly = length(dFdy(wp));
	vec3 n = normalize(wn);
	n = normalize(vec3(n.x, max(n.y, 0.02), n.z));
	vec3 g = even_slope((wp.xz - grid.xy) / grid.z);
	float out_ = (wp.y - ground_y(wp.xz)) * g.y; // m it stands out of the ground: where it goes in, it looks as the ground does
	n = normalize(mix(g, n, smoothstep(0.0, 1.1, out_ + (texture(noise_tex, wp.xz / 17.0).a - 0.5) * 0.7)));
	Place q = here(wp, n, 250.0, max(min(lx, ly), max(lx, ly) / 8.0));
	q.sky *= mix(0.80, 1.0, smoothstep(0.2, 1.6, out_)) * mix(1.0, 0.6, clamp(-wn.y, 0.0, 1.0));
	Look o = ground(q, pdx, pdy, CAMERA_POSITION_WORLD);
	ALBEDO = o.a;
	ROUGHNESS = o.rough;
	SPECULAR = o.spec;
	AO = o.ao;
	NORMAL = normalize((VIEW_MATRIX * vec4(o.n, 0.0)).xyz);
}

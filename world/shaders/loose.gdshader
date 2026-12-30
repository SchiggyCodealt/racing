// loose.gdshader (v8.2): dust behind the wheels, soft where it meets things (loose.gdshaderinc).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, specular_disabled;

#define LOOSE_SOFT
#include "res://world/shaders/loose.gdshaderinc"

// loose_low.gdshader (v8.2): dust behind the wheels at quality low, without reading the depth (loose.gdshaderinc).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, specular_disabled;

#include "res://world/shaders/loose.gdshaderinc"

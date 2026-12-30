// air_veil_rain.gdshader (v8.2): the same with drops bursting on the ground, rings on puddles (air_veil.gdshaderinc).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled, skip_vertex_transform;

#define VEIL_RAIN
#include "res://world/shaders/air_veil.gdshaderinc"

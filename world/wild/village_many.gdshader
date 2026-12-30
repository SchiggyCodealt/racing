// village_many.gdshader (v8.2): things that stand there many times, as a MultiMesh: INSTANCE_CUSTOM.rgb = the paint of each.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define MANY
#include "res://world/wild/village_build.gdshaderinc"

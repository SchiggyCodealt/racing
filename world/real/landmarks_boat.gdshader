// landmarks_boat.gdshader (v8.0): the same for the boats: they rock, and their hulls take the instance's paint.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define AFLOAT
#include "res://world/real/landmarks_afloat.gdshaderinc"
#include "res://world/real/landmarks.gdshaderinc"
#include "res://world/real/landmarks_look.gdshaderinc"

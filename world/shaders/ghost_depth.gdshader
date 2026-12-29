// ghost_depth.gdshader: a ghost car's first pass (world/car_model.gd): its depth and nothing to see, so that the
// second pass colours only its front-most surface.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}

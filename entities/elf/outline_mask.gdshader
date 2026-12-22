// Marks where an outlined thing is on screen (even behind something), so its
// outline is only drawn round it. Draws nothing itself. See outline.gdshader.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}

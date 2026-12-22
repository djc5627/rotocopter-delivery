// The outline round what an elf's buttons are for (ElfOutline): an OutlineMesh
// pushed out by a width in pixels, drawn over everything except where
// outline_mask.gdshader has marked the thing itself.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, compare_not_equal, 1;

uniform vec4 color : source_color = vec4(1.0);
// In pixels of a 1080-high screen.
uniform float width = 6.0;

void vertex() {
	vec4 at = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 to = PROJECTION_MATRIX * vec4(MODELVIEW_NORMAL_MATRIX * NORMAL, 0.0);
	vec2 out_px = to.xy * VIEWPORT_SIZE;
	float len = length(out_px);
	if (len > 0.0001) {
		at.xy += out_px / len * width * (VIEWPORT_SIZE.y / 1080.0) * 2.0 / VIEWPORT_SIZE * at.w;
	}
	POSITION = at;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}

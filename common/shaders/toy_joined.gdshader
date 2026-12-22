shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
#include "res://common/shaders/toy.gdshaderinc"
// toy.gdshader for several parts joined into one mesh (ToyJoin). Each vertex
// carries what a part's own material would: its colour (sRGB) in COLOR, how far
// up its part it is in UV.x (0 to 1), and the part's shade in UV.y.

void fragment() {
	vec3 color = clamp(toy_gradient(to_linear(COLOR.rgb), UV.x, UV.y), 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 0.8;
}

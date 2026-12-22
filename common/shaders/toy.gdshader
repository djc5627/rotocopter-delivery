shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// The handmade toy look, for anything solid: one colour that runs from darker
// and slightly cooler at the bottom of the mesh to lighter and slightly warmer
// at the top, with soft light and no shine. Make one with ToyMaterial.make().

/** The colour halfway up, more or less. */
uniform vec4 base_color : source_color = vec4(1.0);
/** Height in the mesh's own space (m) where the gradient starts. */
uniform float gradient_bottom = 0.0;
/** Height in the mesh's own space (m) where the gradient ends. */
uniform float gradient_top = 1.0;
/** How much darker the bottom is: 0 is not at all, 1 is black. */
uniform float shade : hint_range(0.0, 1.0) = 0.34;
/** How much brighter or darker an object can be for where it stands, as a
 * share either way. 0 for a colour that means something. */
uniform float variation : hint_range(0.0, 0.08) = 0.0;

const vec3 COOL = vec3(0.88, 0.95, 1.12);
const float LIFT = 1.12;
const vec3 WARM = vec3(0.03, 0.025, 0.0);

varying float height;
varying flat float brightness;

void vertex() {
	height = (VERTEX.y - gradient_bottom) / max(gradient_top - gradient_bottom, 0.001);
	// Worked out here, not in fragment(): only here does MODEL_MATRIX include a
	// MultiMesh instance's own transform in both renderers.
	vec2 at = MODEL_MATRIX[3].xz;
	// Slow waves rather than a hash, which would differ between graphics cards
	// and flicker on anything that moves. The two add up to -1 to 1.
	float wave = 0.5 * sin(dot(at, vec2(2.3, 1.1))) + 0.5 * sin(dot(at, vec2(-1.3, 1.9)) + 1.0);
	brightness = 1.0 + wave * variation;
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 to_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

void fragment() {
	// Compatibility (the web) hands colours over, and wants ALBEDO, in sRGB. The
	// maths is done in linear there too, or its gradient comes out stronger.
	vec3 base = OUTPUT_IS_SRGB ? to_linear(base_color.rgb) : base_color.rgb;
	vec3 low = base * (1.0 - shade) * COOL;
	vec3 high = base * LIFT + WARM;
	vec3 color = mix(low, high, smoothstep(0.0, 1.0, height));
	color = clamp(color * brightness, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 0.8;
}

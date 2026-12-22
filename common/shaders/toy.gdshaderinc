// What the toy shaders share: the handmade look's gradient, and the colour
// conversions it needs to come out the same in both renderers.

const vec3 TOY_COOL = vec3(0.88, 0.95, 1.12);
const float TOY_LIFT = 1.12;
const vec3 TOY_WARM = vec3(0.03, 0.025, 0.0);

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 to_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

/* A linear colour at a height from 0 (the bottom) to 1 (the top): darker by the
 * share shade and slightly cooler low down, lighter and warmer high up. */
vec3 toy_gradient(vec3 base, float height, float shade) {
	vec3 low = base * (1.0 - shade) * TOY_COOL;
	vec3 high = base * TOY_LIFT + TOY_WARM;
	return mix(low, high, smoothstep(0.0, 1.0, height));
}

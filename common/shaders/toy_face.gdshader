shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
#include "res://common/shaders/toy.gdshaderinc"
// A toy head with its eyes (and a customer's grin) drawn on, coloured and lit
// like toy.gdshader. For a ball centred on its origin whose front is -Z. The
// face is tipped up, so it shows from the board's camera.

/** The colour of the skin, halfway up, more or less. */
uniform vec4 base_color : source_color = vec4(1.0);
/** The ball's radius in the mesh's own space (m), before any scaling. */
uniform float radius = 0.36;
/** How far the face is tipped up from straight ahead, in degrees. */
uniform float tilt : hint_range(0.0, 90.0) = 42.0;
/** Whose face it is. Elf: tired, wary blue eyes, and no mouth (its beard covers
 * it). Customer: wide staring eyes and a toothy grin on a pale mask. */
uniform int kind : hint_enum("Elf", "Customer") = 0;
/** Where the pupils point, as they're seen on the face: x to the side, y up,
 * each -1 to 1. */
uniform vec2 look = vec2(0.0);
/** Customer: the colour of the head round the mask. */
uniform vec4 crown : source_color = vec4(0.4, 0.5, 0.7, 1.0);
/** Customer: how wide the grin is, as a share of the usual. */
uniform float wide : hint_range(0.5, 1.3) = 1.0;

// How much darker the bottom is.
const float SHADE = 0.28;
// Drawn on in these (linear).
const vec3 INK = vec3(0.012, 0.009, 0.02);
const vec3 WHITE = vec3(0.92, 0.92, 0.86);
const vec3 IRIS_EDGE = vec3(0.16, 0.42, 0.8);
const vec3 IRIS = vec3(0.45, 0.75, 0.95);

// Where on the ball it is, as a share of the radius.
varying vec3 at;

void vertex() {
	at = VERTEX / radius;
}

// Roughly how far p is outside an ellipse (negative inside).
float ellipse(vec2 p, vec2 center, vec2 radii) {
	return (length((p - center) / radii) - 1.0) * min(radii.x, radii.y);
}

// 1 inside a shape and 0 outside it, for a distance d from its edge, with the
// edge smoothed over about a pixel.
float fill(float d) {
	float soft = clamp(fwidth(d), 0.004, 0.03);
	return 1.0 - smoothstep(-soft, soft, d);
}

// p is on the face, from its middle: x to the side, y up.
vec3 draw_elf(vec3 color, vec3 skin, vec2 p) {
	float side = p.x < 0.0 ? -1.0 : 1.0;
	vec2 half_face = vec2(abs(p.x), p.y);
	vec2 eye_at = vec2(0.35, 0.12);
	float eye = ellipse(half_face, eye_at, vec2(0.25, 0.27));
	// Bags under the eyes.
	float bag = ellipse(half_face, eye_at - vec2(0.0, 0.07), vec2(0.235, 0.26));
	color = mix(color, skin * vec3(0.68, 0.5, 0.56), 0.75 * (1.0 - smoothstep(0.0, 0.12, bag)));
	color = mix(color, INK, fill(eye - 0.03));
	color = mix(color, WHITE, fill(eye));
	float iris = length(p - vec2(eye_at.x * side, eye_at.y - 0.02) - look * 0.08);
	color = mix(color, IRIS_EDGE, fill(iris - 0.145));
	color = mix(color, IRIS, fill(iris - 0.11));
	color = mix(color, INK, fill(iris - 0.05));
	// Heavy lids, sloping down at the outside.
	float lid = eye_at.y + 0.135 - (half_face.x - eye_at.x) * 0.22;
	color = mix(color, INK, fill(max(eye - 0.03, lid - 0.035 - half_face.y)));
	return mix(color, skin * vec3(0.85, 0.7, 0.7), fill(max(eye, lid - half_face.y)));
}

vec3 draw_customer(vec3 color, vec3 skin, vec2 p) {
	float side = p.x < 0.0 ? -1.0 : 1.0;
	vec2 eye_at = vec2(0.34, 0.2);
	// One eye a touch bigger than the other.
	float eye = ellipse(vec2(abs(p.x), p.y), eye_at, vec2(0.27, 0.3) * (side > 0.0 ? 1.0 : 0.86));
	// A tired shadow round the eye.
	color = mix(color, skin * vec3(0.52, 0.5, 0.68), 0.8 * (1.0 - smoothstep(0.02, 0.13, eye)));
	color = mix(color, INK, fill(eye - 0.025));
	color = mix(color, WHITE, fill(eye));
	float pupil = length(p - vec2(eye_at.x * side, eye_at.y) - look * 0.13);
	color = mix(color, INK, fill(pupil - 0.07));
	// A grin that goes too far round.
	float half_width = 0.74 * wide;
	float from_line = abs(p.y + 0.44 - p.x * p.x * 0.62);
	float open = 0.105 * sqrt(max(1.0 - pow(abs(p.x) / half_width, 2.0), 0.0));
	float mouth = max(from_line - open, abs(p.x) - half_width);
	color = mix(color, INK, fill(mouth - 0.03));
	float from_gap = abs(fract(p.x * 7.0) - 0.5) / 7.0;
	float tooth = step(0.011, from_gap) * step(0.012, from_line);
	return mix(color, mix(INK, WHITE * vec3(1.0, 0.97, 0.82), tooth), fill(mouth));
}

void fragment() {
	// In linear on both renderers: see toy.gdshader.
	vec3 skin = OUTPUT_IS_SRGB ? to_linear(base_color.rgb) : base_color.rgb;
	float height = smoothstep(-1.0, 1.0, at.y);
	vec3 color = toy_gradient(skin, at.y * 0.5 + 0.5, SHADE);

	float tip = radians(tilt);
	vec3 forward = vec3(0.0, sin(tip), -cos(tip));
	vec2 p = vec2(at.x, dot(at, vec3(0.0, cos(tip), sin(tip))));
	if (kind == 1) {
		// The face is a pale mask with a wavy edge; the rest of the head is darker.
		vec3 hood = OUTPUT_IS_SRGB ? to_linear(crown.rgb) : crown.rgb;
		float edge = dot(normalize(at), forward) + 0.045 * sin(atan(p.y, p.x) * 7.0);
		color = mix(hood * mix(0.75, 1.15, height), color, smoothstep(0.2, 0.26, edge));
	}
	// Only on the front: p is the same on the back of the ball.
	if (dot(at, forward) > 0.12) {
		color = kind == 1 ? draw_customer(color, skin, p) : draw_elf(color, skin, p);
	}
	color = clamp(color, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 0.8;
}

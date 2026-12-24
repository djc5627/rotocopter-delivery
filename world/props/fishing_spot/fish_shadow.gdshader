shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The big fish's shadow (BigFish), on a flat sheet over the water: a fat fish seen
// from above with a soft edge, its nose towards -Z. It's bent along the circle it swims
// and wags its tail.

uniform vec4 color : source_color = vec4(0.04, 0.12, 0.27, 1.0);
/** 0 is gone, 1 as strong as it gets. */
uniform float strength = 0.8;
/** Nose to tail, in m. */
uniform float fish_length = 1.4;
/** How far the edge fades over, in m. */
uniform float softness = 0.09;
/** One over the radius of the circle it's bent along (its middle towards +X): 0 is straight. */
uniform float curve = 0.0;
/** Where the tail is in its wag, in radians, and how far it swings, as a share of the length. */
uniform float wag = 0.0;
uniform float wag_size = 0.09;

varying vec2 at;

// Roughly how far p is from an oval's edge, negative inside.
float oval(vec2 p, vec2 middle, vec2 size, float turn) {
	p -= middle;
	p = vec2(cos(turn) * p.x + sin(turn) * p.y, cos(turn) * p.y - sin(turn) * p.x);
	float k = length(p / size);
	return k * (k - 1.0) / max(length(p / (size * size)), 0.0001);
}

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	vec2 p = at;
	p.x -= curve * p.y * p.y * 0.5;
	p /= fish_length;
	// The nose hardly moves, the tail the most.
	float back = clamp(p.y + 0.5, 0.0, 1.1);
	p.x -= sin(wag - back * 2.2) * wag_size * back * back;
	p.x = abs(p.x);
	float d = oval(p, vec2(0.0, -0.13), vec2(0.2, 0.37), 0.0);
	d = min(d, oval(p, vec2(0.0, 0.2), vec2(0.06, 0.2), 0.0));
	// The tail's two halves, then the side fins.
	d = min(d, oval(p, vec2(0.085, 0.385), vec2(0.06, 0.14), -0.75));
	d = min(d, oval(p, vec2(0.2, -0.08), vec2(0.055, 0.13), -0.8));
	float soft = softness / fish_length;
	ALBEDO = color.rgb;
	ALPHA = strength * (1.0 - smoothstep(-soft * 0.6, soft * 0.4, d));
}

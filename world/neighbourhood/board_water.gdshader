shader_type spatial;
render_mode specular_disabled;
// The board's creek and pond as one surface, seen from above: foam along the
// banks, a light shallow edge and a deeper middle, curved strokes that drift the
// way each piece of creek pushes, and slow broken rings on the pond. BoardWater
// fills in where everything is.

// The most pieces: BoardGround's MAX_CREEKS.
const int MAX_CREEKS = 16;
// The shape of the water, the same as in board_ground.gdshader (with its noise
// and wobble), or it wouldn't follow the banks drawn there.
const float CREEK_CORNER = 0.1;
const float WATER_JOIN = 0.3;
// How far the water laps over the bank (m), so no ground shows between them.
const float OVERLAP = 0.03;
// How far apart the strokes in a lane, and the pond's rings, are (m).
const float STROKE_SPACING = 1.05;
const float RING_SPACING = 0.74;

/** Rectangles: the middle (x, z), then half the size (x, z), in world space. */
uniform vec4 creeks[MAX_CREEKS];
/** Each creek's direction downstream (x, z) and its speed (m/s). */
uniform vec3 flows[MAX_CREEKS];
uniform int creek_count = 0;
/** The pond's middle (x, z) and radius, if pond_count is 1. */
uniform vec3 pond;
uniform int pond_count = 0;

uniform vec4 shallow_color : source_color = vec4(0.42, 0.78, 0.82, 1.0);
uniform vec4 water_color : source_color = vec4(0.24, 0.58, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.17, 0.45, 0.7, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.97, 0.98, 1.0);
uniform float water_wobble = 0.07;
uniform float foam_width = 0.055;
uniform float stroke_strength = 0.75;
uniform float ring_strength = 0.45;

varying vec2 ground_at;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 to_srgb(vec3 c) {
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

// Compatibility (the web) hands colours over in sRGB: see toy.gdshader.
vec3 linear_color(vec4 c) {
	return OUTPUT_IS_SRGB ? to_linear(c.rgb) : c.rgb;
}

// 0 to 1. Whole-number maths, which comes out the same on every graphics card,
// unlike the usual fract(sin()).
float hash(ivec2 cell) {
	uvec2 q = uvec2(cell) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 16u) / 65535.0;
}

// Soft blobs about 1 across, 0 to 1.
float noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(i), hash(i + ivec2(1, 0)), f.x),
			mix(hash(i + ivec2(0, 1)), hash(i + ivec2(1, 1)), f.x), f.y);
}

// How far p is from a rectangle's edge, negative inside.
float box(vec2 p, vec4 rect, float corner) {
	float r = min(corner, min(rect.z, rect.w));
	vec2 q = abs(p - rect.xy) - rect.zw + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// The smaller of the two, rounding the corner where they meet.
float join(float a, float b, float soft) {
	float t = clamp(0.5 + 0.5 * (b - a) / soft, 0.0, 1.0);
	return mix(b, a, t) - soft * t * (1.0 - t);
}

// Two lanes of short curved strokes that bow downstream, 0 to 1. along and
// across are where the point is in the creek (m), along moving with the water.
float strokes(float along, float across, float half_width) {
	float hit = 0.0;
	float bow = (along + across * across * 0.75) / STROKE_SPACING;
	for (int lane = 0; lane < 2; lane++) {
		float at = bow + float(lane) * 0.5;
		int row = int(floor(at)) + 200;
		float off = (fract(at) - 0.5) * STROKE_SPACING;
		float middle = (hash(ivec2(row, lane * 7 + 3)) - 0.5) * half_width * 0.9;
		float reach = half_width * mix(0.32, 0.62, hash(ivec2(row, lane * 7 + 5)));
		float x = abs(across - middle) / reach;
		// Tapers to its ends.
		float thick = 0.05 * sqrt(max(1.0 - x * x, 0.0));
		hit = max(hit, (1.0 - smoothstep(thick - 0.012, thick + 0.012, abs(off))) * step(x, 1.0));
	}
	return hit;
}

void vertex() {
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = ground_at;
	float in_pond = pond_count > 0 ? length(p - pond.xy) - pond.z : 100.0;
	float water = in_pond;
	// The piece this point is furthest inside, and how far inside one that flows
	// another way it is.
	float best = 0.0;
	float turning = 0.0;
	int piece = 0;
	for (int i = 0; i < creek_count; i++) {
		float d = box(p, creeks[i], CREEK_CORNER);
		water = join(water, d, WATER_JOIN);
		float inside = smoothstep(0.0, 0.8, -d);
		if (inside > 0.0) {
			bool turned = dot(flows[i].xy, flows[piece].xy) < 0.9;
			if (inside > best) {
				turning = turned ? best : turning;
				best = inside;
				piece = i;
			} else if (turned) {
				turning = max(turning, inside);
			}
		}
	}
	// Most of the surface is dry land: leave before the noise.
	if (water > OVERLAP + water_wobble) {
		discard;
	}
	float fine = noise(p * 3.7 + 9.0) * 2.0 - 1.0;
	water += (0.7 * (noise(p * 1.3) * 2.0 - 1.0) + 0.3 * fine) * water_wobble;
	if (water > OVERLAP) {
		discard;
	}
	float depth = -water;

	float drift = noise(p * 0.9 + vec2(TIME * 0.12, -TIME * 0.09));
	vec3 foam = linear_color(foam_color);
	vec3 color = mix(linear_color(shallow_color), linear_color(water_color),
			smoothstep(0.08, 0.42, depth + (drift - 0.5) * 0.15));
	color = mix(color, linear_color(deep_color), smoothstep(0.7, 1.5, depth + (drift - 0.5) * 0.9));

	// One piece's strokes at a time, fading out where the creek turns and where
	// it runs into the pond.
	if (best > 0.0) {
		vec2 dir = flows[piece].xy;
		vec2 side = vec2(-dir.y, dir.x);
		float marks = strokes(dot(p, dir) - TIME * flows[piece].z, dot(p - creeks[piece].xy, side),
				dot(abs(side), creeks[piece].zw));
		marks *= smoothstep(0.02, 0.3, best - turning) * smoothstep(-0.33, 0.0, in_pond);
		color = mix(color, foam, marks * stroke_strength);
	}

	if (in_pond < -0.25) {
		vec2 out_from = p - pond.xy;
		float r = length(out_from);
		float off = abs(fract(r / RING_SPACING - TIME * 0.06 + drift * 0.35) - 0.5) * RING_SPACING;
		float gaps = smoothstep(0.56, 0.66, noise(vec2(
				atan(out_from.y, out_from.x) * 2.2 + floor(r / RING_SPACING) * 5.3, r * 0.8 + TIME * 0.05)));
		float rings = (1.0 - smoothstep(0.016, 0.034, off)) * gaps * smoothstep(0.25, 0.5, -in_pond);
		color = mix(color, foam, rings * ring_strength);
	}

	// Foam along the bank, which breathes.
	float line = foam_width + 0.035 * noise(p * 4.0 + TIME * 0.35);
	color = mix(foam, color, smoothstep(line - 0.015, line + 0.015, depth));

	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 1.0;
}

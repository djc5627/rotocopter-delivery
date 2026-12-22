shader_type spatial;
render_mode specular_disabled;
// The whole ground in one surface: grass, the forest floor round it, coloured
// zones, paths, the banks of the water, and soft dark patches under homes and
// trees. Everything is in world x and z. BoardGround fills in the uniforms.
//
// A rectangle is a vec4: its middle, then half its size.

const int MAX_PATHS = 16;
const int MAX_ZONES = 8;
const int MAX_CREEKS = 16;
const int MAX_DARK_PATCHES = 32;

/** How round the corners are (m). */
const float BOARD_CORNER = 1.6;
const float ZONE_CORNER = 1.3;
const float PATH_CORNER = 0.45;
const float CREEK_CORNER = 0.1;
/** How softly overlapping paths, and pieces of water, run together (m). */
const float PATH_JOIN = 0.35;
const float WATER_JOIN = 0.3;

uniform vec2 board_center;
uniform vec2 board_half;
/** Round everything below. Outside it there's only grass and forest floor. */
uniform vec4 drawn_area;

uniform vec4 paths[MAX_PATHS];
uniform int path_count = 0;
uniform vec4 zones[MAX_ZONES];
uniform vec4 zone_colors[MAX_ZONES] : source_color;
uniform int zone_count = 0;
uniform vec4 creeks[MAX_CREEKS];
uniform int creek_count = 0;
/** The pond's middle and radius, if pond_count is 1. */
uniform vec3 pond;
uniform int pond_count = 0;
uniform vec4 dark_patches[MAX_DARK_PATCHES];
uniform int dark_patch_count = 0;

uniform vec4 grass_color : source_color = vec4(1.0);
uniform vec4 outskirts_color : source_color = vec4(1.0);
uniform vec4 path_color : source_color = vec4(1.0);
uniform vec4 bank_color : source_color = vec4(1.0);

/** The furthest each kind of edge moves, in m. */
uniform float zone_wobble = 0.25;
uniform float path_wobble = 0.14;
uniform float water_wobble = 0.07;
uniform float bank_width = 0.27;
uniform float dark_strength = 0.45;
uniform float dark_reach = 1.0;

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

void vertex() {
	ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = ground_at;
	float fine = noise(p * 3.7 + 9.0) * 2.0 - 1.0;
	// -1 to 1.
	float wobble = 0.7 * (noise(p * 1.3) * 2.0 - 1.0) + 0.3 * fine;
	// Big patches of lighter and darker colour. Turned and bent, or their edges
	// line up with the board's.
	float broad = noise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.45 + wobble * 0.2 + 3.0);

	float off_board = box(p, vec4(board_center, board_half), BOARD_CORNER) + wobble * zone_wobble;
	float on_board = 1.0 - smoothstep(-0.25, 0.35, off_board);
	vec3 color = mix(
			linear_color(outskirts_color) * mix(0.92, 1.06, broad),
			linear_color(grass_color) * mix(0.93, 1.07, smoothstep(0.35, 0.65, broad + fine * 0.06)),
			on_board);

	vec2 past = abs(p - drawn_area.xy) - drawn_area.zw;
	if (max(past.x, past.y) < 0.0) {
		for (int i = 0; i < zone_count; i++) {
			float d = box(p, zones[i], ZONE_CORNER) + wobble * zone_wobble;
			if (d < 0.16) {
				vec3 zone = linear_color(zone_colors[i]) * mix(0.93, 1.07, smoothstep(0.35, 0.65, broad));
				color = mix(zone, color, smoothstep(-0.16, 0.16, d));
			}
		}

		float path = 100.0;
		for (int i = 0; i < path_count; i++) {
			path = join(path, box(p, paths[i], PATH_CORNER), PATH_JOIN);
		}
		path += wobble * path_wobble;
		if (path < 0.16) {
			// A darker rim outside the edge, and a slightly darker edge inside it.
			color *= mix(0.8, 1.0, smoothstep(0.06, 0.16, path));
			vec3 sand = linear_color(path_color) * mix(0.95, 1.05, broad) * mix(0.9, 1.0, smoothstep(0.0, 0.3, -path));
			color = mix(sand, color, smoothstep(-0.03, 0.03, path));
		}

		float water = 100.0;
		if (pond_count > 0) {
			water = length(p - pond.xy) - pond.z;
		}
		for (int i = 0; i < creek_count; i++) {
			water = join(water, box(p, creeks[i], CREEK_CORNER), WATER_JOIN);
		}
		water += wobble * water_wobble;
		float past_bank = water - bank_width;
		if (past_bank < 0.15) {
			color *= mix(0.82, 1.0, smoothstep(0.05, 0.15, past_bank));
			vec3 bank = linear_color(bank_color) * mix(0.75, 1.05, smoothstep(0.0, bank_width, water));
			color = mix(bank, color, smoothstep(-0.03, 0.03, past_bank));
		}

		// Overlapping ones don't add up: the darkest counts.
		float light = 1.0;
		for (int i = 0; i < dark_patch_count; i++) {
			float half_width = min(dark_patches[i].z, dark_patches[i].w);
			float d = box(p, dark_patches[i], half_width);
			// Slim things, under 0.6 m from middle to side, shade less ground.
			light = min(light, smoothstep(-0.05, dark_reach * min(half_width / 0.6, 1.0), d));
		}
		// Shade is cooler as well as darker.
		color *= mix(vec3(0.75, 0.85, 1.0) * (1.0 - dark_strength), vec3(1.0), light);
	}

	color = clamp(color, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 1.0;
}

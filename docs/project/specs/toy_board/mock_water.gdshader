shader_type spatial;
render_mode specular_disabled;
const int MAX_CREEKS = 16;
const float CREEK_CORNER = 0.1;
const float WATER_JOIN = 0.3;
uniform vec4 creeks[MAX_CREEKS];
// Each piece's downstream direction (x, z) and speed.
uniform vec3 flows[MAX_CREEKS];
uniform int creek_count = 0;
uniform vec3 pond;
uniform vec4 shallow_color : source_color = vec4(0.42, 0.78, 0.82, 1.0);
uniform vec4 water_color : source_color = vec4(0.24, 0.58, 0.78, 1.0);
uniform vec4 deep_color : source_color = vec4(0.17, 0.45, 0.7, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.97, 0.98, 1.0);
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

void vertex() { ground_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
// Rounded ripples that bow downstream, each a separate short stroke.
float ripples(float along, float across, float half_width, float seed) {
	float hit = 0.0;
	for (int lane = 0; lane < 2; lane++) {
		float spacing = 1.05;
		float shift = float(lane) * 0.5 + seed;
		float bow = along + across * across * 0.75;
		float row = floor(bow / spacing + shift);
		float f = (fract(bow / spacing + shift) - 0.5) * spacing;
		float r1 = hash(ivec2(int(row) + 200, lane * 7 + 3));
		float r2 = hash(ivec2(int(row) + 200, lane * 7 + 5));
		float mid = (r1 - 0.5) * half_width * 0.9;
		float reach = half_width * mix(0.32, 0.62, r2);
		float x = abs(across - mid) / reach;
		// Tapers to its ends.
		float thick = 0.05 * sqrt(max(1.0 - x * x, 0.0));
		hit = max(hit, (1.0 - smoothstep(thick - 0.012, thick + 0.012, abs(f))) * step(x, 1.0));
	}
	return hit;
}
void fragment() {
	vec2 p = ground_at;
	float fine = noise(p * 3.7 + 9.0) * 2.0 - 1.0;
	float wobble = 0.7 * (noise(p * 1.3) * 2.0 - 1.0) + 0.3 * fine;
	float in_pond = length(p - pond.xy) - pond.z;
	float water = in_pond;
	float best = 0.0;
	float turning = 0.0;
	vec2 best_dir = vec2(0.0, 1.0);
	float best_speed = 0.0;
	float best_across = 0.0;
	float best_half = 1.0;
	for (int i = 0; i < creek_count; i++) {
		float d = box(p, creeks[i], CREEK_CORNER);
		water = join(water, d, WATER_JOIN);
		float w = smoothstep(0.0, 0.5, -d);
		if (w > 0.0) {
			vec2 dir = flows[i].xy;
			vec2 q = p - creeks[i].xy;
			float half_width = min(creeks[i].z, creeks[i].w);
			w = smoothstep(0.0, 0.8, -d);
			bool turned = dot(dir, best_dir) < 0.9;
			if (w > best) {
				turning = turned ? best : turning;
				best = w; best_dir = dir; best_speed = flows[i].z;
				best_across = dot(q, vec2(-dir.y, dir.x)); best_half = half_width;
			} else if (turned) {
				turning = max(turning, w);
			}
		}
	}
	// One piece at a time, faded out where the creek turns.
	float marks = 0.0;
	if (best > 0.0) {
		marks = ripples(dot(p, best_dir) - TIME * best_speed, best_across, best_half, 0.0) * smoothstep(0.02, 0.3, best - turning);
	}
	marks *= smoothstep(0.02, 0.35, in_pond + 0.35);
	water += wobble * 0.07;
	if (water > 0.03) discard;
	float d = -water;
	vec3 shallow = linear_color(shallow_color);
	vec3 mid = linear_color(water_color);
	vec3 deep = linear_color(deep_color);
	vec3 foam = linear_color(foam_color);
	float drift = noise(p * 0.9 + vec2(TIME * 0.12, -TIME * 0.09));
	vec3 color = mix(shallow, mid, smoothstep(0.08, 0.42, d + (drift - 0.5) * 0.15));
	color = mix(color, deep, smoothstep(0.7, 1.5, d + (drift - 0.5) * 0.9));
	// Slow broken rings on the pond.
	float r = length(p - pond.xy);
	float a = atan(p.y - pond.y, p.x - pond.x);
	float ringf = abs(fract(r * 1.35 - TIME * 0.06 + drift * 0.35) - 0.5) / 1.35;
	float gate = smoothstep(0.56, 0.66, noise(vec2(a * 2.2 + floor(r * 1.35) * 5.3, r * 0.8 + TIME * 0.05)));
	float rings = (1.0 - smoothstep(0.016, 0.034, ringf)) * gate * smoothstep(0.25, 0.5, -in_pond);
	color = mix(color, foam, clamp(marks * 0.75 + rings * 0.45, 0.0, 1.0));
	// Foam that breathes along the bank.
	float line = 0.055 + 0.035 * noise(p * 4.0 + TIME * 0.35);
	color = mix(foam, color, smoothstep(line - 0.015, line + 0.015, d));
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(color) : color;
	ROUGHNESS = 1.0;
}

shader_type spatial;
render_mode specular_disabled;
uniform vec4 paths[16];
uniform int path_count = 0;
uniform vec4 zones[8];
uniform vec4 zone_colors[8] : source_color;
uniform int zone_count = 0;
uniform vec4 creeks[16];
uniform int creek_count = 0;
uniform vec3 pond;
uniform vec4 blobs[64];
uniform int blob_count = 0;
uniform vec2 board_c;
uniform vec2 board_h;
uniform vec4 grass : source_color = vec4(0.47, 0.71, 0.36, 1.0);
uniform vec4 grass_out : source_color = vec4(0.36, 0.57, 0.33, 1.0);
uniform vec4 path_col : source_color = vec4(0.87, 0.74, 0.53, 1.0);
uniform vec4 bank_col : source_color = vec4(0.72, 0.62, 0.42, 1.0);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float box(vec2 p, vec4 r, float rad) {
	vec2 q = abs(p - r.xy) - r.zw + rad;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
}
float smin(float a, float b, float k) { float t = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, t) - k * t * (1.0 - t); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float n1 = noise(p * 1.3) - 0.5, n2 = noise(p * 3.7 + 9.0) - 0.5;
	float wob = n1 * 0.32 + n2 * 0.14;
	float big = noise(p * 0.45 + 3.0);
	vec3 g = grass.rgb * mix(0.93, 1.07, smoothstep(0.35, 0.65, big + n2 * 0.12));
	float edge = box(p, vec4(board_c, board_h), 1.6) + wob * 1.6;
	vec3 c = mix(g, grass_out.rgb * mix(0.92, 1.06, big), smoothstep(-0.25, 0.35, edge));
	for (int i = 0; i < zone_count; i++) {
		float d = box(p, zones[i], 1.3) + wob * 1.9;
		vec3 z = zone_colors[i].rgb * mix(0.92, 1.08, smoothstep(0.4, 0.6, noise(p * 0.9 + 20.0)));
		c = mix(c, z, 1.0 - smoothstep(-0.16, 0.16, d));
	}
	float dp = 100.0;
	for (int i = 0; i < path_count; i++) dp = smin(dp, box(p, paths[i], 0.45), 0.35);
	dp += wob * 0.6;
	c = mix(c, c * 0.80, 1.0 - smoothstep(0.06, 0.16, dp));
	vec3 pc = path_col.rgb * mix(0.95, 1.05, noise(p * 2.1));
	pc = mix(pc * 0.9, pc, smoothstep(0.0, 0.3, -dp));
	c = mix(c, pc, 1.0 - smoothstep(-0.03, 0.03, dp));
	float dw = length(p - pond.xy) - pond.z;
	for (int i = 0; i < creek_count; i++) dw = smin(dw, box(p, creeks[i], 0.1), 0.3);
	dw += wob * 0.3;
	c = mix(c, c * 0.82, 1.0 - smoothstep(0.32, 0.42, dw));
	c = mix(c, bank_col.rgb * mix(0.75, 1.05, smoothstep(0.0, 0.25, dw)), 1.0 - smoothstep(0.24, 0.3, dw));
	float ao = 1.0;
	for (int i = 0; i < blob_count; i++) {
		float d = box(p, vec4(blobs[i].xy, blobs[i].zw * 0.6), min(blobs[i].z, blobs[i].w) * 0.6);
		ao = min(ao, mix(0.55, 1.0, smoothstep(-0.05, min(blobs[i].z, blobs[i].w) * 0.95, d)));
	}
	ALBEDO = c * mix(vec3(0.75, 0.85, 1.0), vec3(1.0), ao) * ao;
	ROUGHNESS = 1.0;
}

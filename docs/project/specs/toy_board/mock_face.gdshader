shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float radius = 0.36;
uniform float tilt = 42.0;
// 0: elf, tired and polite. 1: customer, wide-eyed.
uniform float kind = 0.0;
// Where the pupils point.
uniform vec2 look = vec2(0.0);
uniform vec4 crown : source_color = vec4(0.4, 0.5, 0.7, 1.0);
uniform float wide = 1.0;
varying vec3 at;
vec3 to_linear(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045))); }
vec3 to_srgb(vec3 c) { return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308))); }
void vertex() { at = VERTEX / radius; }
float ell(vec2 p, vec2 c, vec2 r) { vec2 q = (p - c) / r; return (length(q) - 1.0) * min(r.x, r.y); }
float ink(float d) { float w = clamp(fwidth(d), 0.004, 0.03); return 1.0 - smoothstep(-w, w, d); }
void fragment() {
	vec3 base = OUTPUT_IS_SRGB ? to_linear(base_color.rgb) : base_color.rgb;
	float g = smoothstep(-1.0, 1.0, at.y);
	vec3 col = mix(base * 0.72 * vec3(0.88, 0.95, 1.12), base * 1.12 + vec3(0.03, 0.025, 0.0), g);
	float t = radians(tilt);
	vec3 f = vec3(0.0, sin(t), -cos(t));
	vec3 u = vec3(0.0, cos(t), sin(t));
	vec2 p = vec2(at.x, dot(at, u));
	if (kind > 0.5) {
		// The face is a pale mask; the rest of the head is darker.
		vec3 cr = OUTPUT_IS_SRGB ? to_linear(crown.rgb) : crown.rgb;
		float edge = dot(normalize(at), f) + 0.045 * sin(atan(p.y, p.x) * 7.0);
		col = mix(cr * mix(0.75, 1.15, g), col, smoothstep(0.2, 0.26, edge));
	}
	if (dot(at, f) > 0.12) {
		vec3 dark = vec3(0.012, 0.009, 0.02);
		vec3 white = vec3(0.92, 0.92, 0.86);
		float side = p.x < 0.0 ? -1.0 : 1.0;
		vec2 s = vec2(abs(p.x), p.y);
		if (kind > 0.5) {
			// One eye a touch bigger than the other.
			float big = side > 0.0 ? 1.0 : 0.86;
			vec2 c = vec2(0.34, 0.2);
			float e = ell(s, c, vec2(0.27, 0.3) * big);
			// Tired shadow round the eye.
			col = mix(col, base * vec3(0.52, 0.5, 0.68), 0.8 * (1.0 - smoothstep(0.02, 0.13, e)));
			col = mix(col, dark, ink(e - 0.025));
			col = mix(col, white, ink(e));
			vec2 pupil = vec2(c.x * side, c.y) + look * 0.13;
			col = mix(col, dark, ink(length(p - pupil) - 0.07));
			// A grin that goes too far round.
			float bend = p.x * p.x * 0.62;
			float open = 0.105 * sqrt(max(1.0 - pow(abs(p.x) / (0.74 * wide), 2.0), 0.0));
			float m = max(abs(p.y + 0.44 - bend) - open, abs(p.x) - 0.74 * wide);
			col = mix(col, dark, ink(m - 0.03));
			float tooth = abs(fract(p.x * 7.0) - 0.5) / 7.0;
			float teeth = step(0.011, tooth) * step(0.012, abs(p.y + 0.44 - bend));
			col = mix(col, mix(dark, white * vec3(1.0, 0.97, 0.82), teeth), ink(m));
		} else {
			vec2 c = vec2(0.35, 0.12);
			float e = ell(s, c, vec2(0.25, 0.27));
			// Bags under the eyes.
			col = mix(col, base * vec3(0.68, 0.5, 0.56), 0.75 * (1.0 - smoothstep(0.0, 0.12, ell(s, c - vec2(0.0, 0.07), vec2(0.235, 0.26)))));
			col = mix(col, dark, ink(e - 0.03));
			col = mix(col, white, ink(e));
			vec2 mid = vec2(c.x * side, c.y - 0.02) + look * 0.08;
			col = mix(col, vec3(0.16, 0.42, 0.8), ink(length(p - mid) - 0.145));
			col = mix(col, vec3(0.45, 0.75, 0.95), ink(length(p - mid) - 0.11));
			col = mix(col, dark, ink(length(p - mid) - 0.05));
			// Heavy lids, sloping down at the outside.
			float lid = c.y + 0.135 - (s.x - c.x) * 0.22;
			float over = max(e, lid - s.y);
			col = mix(col, dark, ink(max(e - 0.03, lid - 0.035 - s.y)));
			col = mix(col, base * vec3(0.85, 0.7, 0.7), ink(over));
		}
	}
	col = clamp(col, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? to_srgb(col) : col;
	ROUGHNESS = 0.8;
}

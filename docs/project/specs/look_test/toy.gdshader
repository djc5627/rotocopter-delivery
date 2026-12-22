shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
uniform vec4 base : source_color = vec4(1.0);
uniform float y0 = 0.0;
uniform float y1 = 1.0;
uniform float shade = 0.34;
varying float h;
varying float tint;
void vertex() {
	h = clamp((VERTEX.y - y0) / max(y1 - y0, 0.001), 0.0, 1.0);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tint = fract(sin(dot(o.xz, vec2(12.98, 78.23))) * 43758.5) - 0.5;
}
void fragment() {
	vec3 c = base.rgb;
	vec3 low = c * (1.0 - shade) * vec3(0.88, 0.95, 1.12);
	vec3 high = min(c * 1.12 + vec3(0.03, 0.025, 0.0), vec3(1.0));
	c = mix(low, high, smoothstep(0.0, 1.0, h));
	c *= 1.0 + tint * 0.16;
	ALBEDO = c;
	ROUGHNESS = 0.8;
}

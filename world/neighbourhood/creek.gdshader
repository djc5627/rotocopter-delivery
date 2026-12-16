// Creek water: chevron stripes that scroll downstream (the piece's local -Z)
// at flow_speed, pointing the way the water flows. Works in the mesh's local
// space, so a rotated piece's stripes follow it.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 water_color : source_color = vec4(0.25, 0.55, 0.75, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.62, 0.84, 0.95, 1.0);
// Metres per second the stripes move downstream.
uniform float flow_speed = 1.5;
// Metres between stripes, along the flow.
uniform float spacing = 0.9;
// Share of each spacing that's stripe.
uniform float stripe_width = 0.22;
// How far back the chevron's arms sweep per metre across.
uniform float sweep = 0.5;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Constant phase along z - sweep * |x|: the tip (x = 0) is furthest
	// downstream, so the chevrons point along -Z. Adding time moves the
	// pattern towards -Z.
	float phase = (local_pos.z - sweep * abs(local_pos.x) + TIME * flow_speed) / spacing;
	float f = fract(phase);
	float stripe = smoothstep(0.0, 0.04, f) * (1.0 - smoothstep(stripe_width, stripe_width + 0.04, f));
	ALBEDO = mix(water_color.rgb, stripe_color.rgb, stripe * 0.8);
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
}

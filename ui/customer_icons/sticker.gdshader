shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Cuts a transparent picture out as a sticker: the picture on a flat edge that
// goes edge_width past its outline all round. ItemPicture draws each sticker
// with this once, into a texture.

/** The colour of the sticker's edge. */
uniform vec4 edge_color : source_color = vec4(0.99, 0.96, 0.88, 1.0);
/** How far the edge goes past the picture, as a share of the sticker's width. */
uniform float edge_width : hint_range(0.0, 0.25) = 0.06;

// Looks round each pixel in rings: enough directions for a round outline, and
// enough rings that nothing thin slips between them.
const int RINGS = 5;
const int DIRECTIONS = 48;

void fragment() {
	vec4 picture = texture(TEXTURE, UV);
	float cut = picture.a;
	for (int ring = 1; ring <= RINGS; ring++) {
		float reach = edge_width * float(ring) / float(RINGS);
		for (int i = 0; i < DIRECTIONS; i++) {
			float angle = TAU * float(i) / float(DIRECTIONS);
			cut = max(cut, textureLod(TEXTURE, UV + reach * vec2(cos(angle), sin(angle)), 0.0).a);
		}
	}
	// The renderer's soft outline comes darkened by its own alpha. Undone here, or
	// there's a dark line between the picture and the edge.
	vec3 paint = clamp(picture.rgb / max(picture.a, 0.001), 0.0, 1.0);
	// The edge's colour stays where nothing shows, so no dark rim comes in when the
	// sticker is drawn small.
	COLOR = vec4(mix(edge_color.rgb, paint, picture.a), cut);
}

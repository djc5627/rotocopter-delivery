// The wanted icon's outline over a waiting customer (Character): an inverted
// hull, used as a mesh's material_overlay. Only the back faces of a slightly
// grown copy of the mesh are drawn, in a flat colour, so a border shows round
// the mesh's silhouette.
//
// It grows the mesh out from the mesh's own origin (along normalize(VERTEX))
// rather than along NORMAL: the icon's meshes are boxes and cylinders centred
// on their origin, whose split face normals would tear the hull apart at the
// edges, while every copy of a corner vertex moves the same way here. A vertex
// at the origin falls back to its NORMAL.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;

// Border colour.
uniform vec4 outline_color : source_color = vec4(1.0, 0.85, 0.2, 1.0);
// How far the hull grows, in m in the mesh's own space (before scale).
uniform float width = 0.04;

void vertex() {
	vec3 out_dir = length(VERTEX) > 0.0001 ? normalize(VERTEX) : NORMAL;
	VERTEX += out_dir * width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}

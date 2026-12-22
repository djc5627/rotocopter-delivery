class_name ToyJoin
extends RefCounted
## Joins the ToyParts of a finished model into one mesh that looks the same and
## draws in one go. Models that are the same share the mesh.
##
## For a scene of parts, put ToyModel on its root instead: it stays in parts in
## the editor, and is joined when the game runs.

const SHADER := preload("res://common/shaders/toy_joined.gdshader")
## What the mesh join() adds is called.
const JOINED := &"Joined"

## The meshes made so far, by what's in them.
static var _made: Dictionary[Array, ArrayMesh] = {}
static var _material: ShaderMaterial


## Draws every ToyPart under [param root] as one mesh, added as a child of it, and
## returns that (null if there are no parts). The parts stay as empty nodes, so
## don't show, move or colour one afterwards.
##
## Left as they are: [param keep] and everything under them (for what moves, hides
## or changes colour on its own), hidden nodes, top_level ones, internal children
## (the elves' outline skips those too), and parts that vary with where they
## stand.
static func join(root: Node3D, keep: Array[Node] = []) -> MeshInstance3D:
	var parts: Array[ToyPart] = []
	var places: Array[Transform3D] = []
	_collect(root, Transform3D.IDENTITY, keep, parts, places)
	if parts.is_empty():
		return null
	var joined := MeshInstance3D.new()
	joined.name = JOINED
	joined.mesh = _joined_mesh(parts, places)
	joined.material_override = material()
	joined.cast_shadow = parts[0].cast_shadow
	for part in parts:
		part.leave_to_joined()
	root.add_child(joined)
	return joined


static func _collect(node: Node, place: Transform3D, keep: Array[Node], parts: Array[ToyPart],
		places: Array[Transform3D]) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null or not spatial.visible or spatial.top_level or keep.has(child):
			continue
		var child_place := place * spatial.transform
		var part := child as ToyPart
		if part and not part.vary:
			part.ensure_built()
			if part.mesh:
				parts.append(part)
				places.append(child_place)
		_collect(child, child_place, keep, parts, places)


static func _joined_mesh(parts: Array[ToyPart], places: Array[Transform3D]) -> ArrayMesh:
	var key := []
	for i in parts.size():
		# A part's mesh is shared and kept for good, so it stands for its shape.
		key.append_array([parts[i].mesh.get_instance_id(), places[i], parts[i].color, parts[i].shade])
	if not _made.has(key):
		_made[key] = _make(parts, places)
	return _made[key]


static func _make(parts: Array[ToyPart], places: Array[Transform3D]) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var heights := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in parts.size():
		var part := parts[i]
		var arrays := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var first := vertices.size()
		var bounds := part.mesh.get_aabb()
		var tall := maxf(bounds.size.y, 0.001)
		vertices.append_array(places[i] * points)
		# Keeps normals square to a stretched surface.
		var turn := places[i].basis.inverse().transposed()
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((turn * normal).normalized())
		for point in points:
			heights.append(Vector2((point.y - bounds.position.y) / tall, part.shade))
			colors.append(part.color)
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			triangles.append(first + index)
	var joined := []
	joined.resize(Mesh.ARRAY_MAX)
	joined[Mesh.ARRAY_VERTEX] = vertices
	joined[Mesh.ARRAY_NORMAL] = normals
	joined[Mesh.ARRAY_COLOR] = colors
	joined[Mesh.ARRAY_TEX_UV] = heights
	joined[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, joined)
	return mesh


## What a joined mesh is drawn with.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material

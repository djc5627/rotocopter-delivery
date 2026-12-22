class_name OutlineMesh
extends RefCounted
## Makes the mesh an outline is drawn from: a copy of a mesh with only its
## shape, where every corner has one normal (the average of its faces'), so
## pushing it outwards along them doesn't tear open at hard edges.

## Where a mesh keeps its copy, so it's made once and goes when the mesh does.
const CACHE := &"outline_mesh"
## Corners this close together (m) count as one.
const WELD := 0.0005


## The outline mesh of [param mesh], made the first time it's asked for. Null if
## it has no triangles.
static func of(mesh: Mesh) -> ArrayMesh:
	if mesh == null:
		return null
	if not mesh.has_meta(CACHE):
		mesh.set_meta(CACHE, _make(mesh))
	return mesh.get_meta(CACHE) as ArrayMesh


static func _make(mesh: Mesh) -> ArrayMesh:
	var corners := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	# Welded position -> its index in corners.
	var index_of := {}
	for surface in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		if indices.is_empty():
			indices = PackedInt32Array(range(vertices.size()))
		var welded := PackedInt32Array()
		for vertex in vertices:
			var key := Vector3i((vertex / WELD).round())
			if not index_of.has(key):
				index_of[key] = corners.size()
				corners.append(vertex)
				normals.append(Vector3.ZERO)
			welded.append(index_of[key])
		for i in range(0, indices.size() - 2, 3):
			var a := welded[indices[i]]
			var b := welded[indices[i + 1]]
			var c := welded[indices[i + 2]]
			# Godot's front faces wind clockwise.
			var face := (corners[c] - corners[a]).cross(corners[b] - corners[a])
			if face.length_squared() < 1e-16:
				continue
			face = face.normalized()
			triangles.append_array([a, b, c])
			# By its angle at each corner, so a face split in two counts once.
			normals[a] += face * (corners[b] - corners[a]).angle_to(corners[c] - corners[a])
			normals[b] += face * (corners[c] - corners[b]).angle_to(corners[a] - corners[b])
			normals[c] += face * (corners[a] - corners[c]).angle_to(corners[b] - corners[c])
	if triangles.is_empty():
		return null
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-12 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = triangles
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made

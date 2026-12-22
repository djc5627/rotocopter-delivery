extends GameTest
## Checks ToyMesh's shapes (closed, facing outwards, the size asked for) and
## ToyMaterial's parameters.

## Vertices this close together (m) count as one.
const WELD := 0.0002


func run() -> void:
	_check_controls()
	_check_lathe()
	_check_rounded_box()
	_check_ball()
	_check_ring()
	_check_bent_tube()
	_check_shared()
	_check_pine()
	_check_trunk()
	_check_material()


## The helpers below agree with Godot's own meshes, and notice a bad one.
func _check_controls() -> void:
	var box := BoxMesh.new()
	_check_solid("control BoxMesh", box)
	var arrays := box.get_mesh_arrays()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	indices.reverse()
	arrays[Mesh.ARRAY_INDEX] = indices
	var flipped := _survey(_from_arrays(arrays))
	check("control: a flipped box reads as inside out", flipped.volume < 0.0 and flipped.wrong_normals > 0,
			"volume %.3f, %d wrong normals" % [flipped.volume, flipped.wrong_normals])
	arrays[Mesh.ARRAY_INDEX] = indices.slice(3)
	var holed := _survey(_from_arrays(arrays))
	check("control: a box missing a triangle reads as open", holed.open_edges == 3, "%d open edges" % holed.open_edges)


func _check_lathe() -> void:
	# Open at both ends, so lathe() has to cap it.
	var cylinder := ToyMesh.lathe(PackedVector2Array([Vector2(1, 0), Vector2(1, 1), Vector2(1, 2)]), 24)
	_check_solid("lathe cylinder", cylinder)
	var outward := _side_faces_outward(cylinder)
	check("lathe's sides face away from the axis", outward.x == 24 * 4 and outward.y == 0,
			"%d out, %d in" % [outward.x, outward.y])
	var built_in := CylinderMesh.new()
	built_in.radial_segments = 24
	built_in.rings = 1
	var control := _side_faces_outward(built_in)
	check("control: so do CylinderMesh's", control.x > 0 and control.y == 0, "%d out, %d in" % [control.x, control.y])
	check("lathe is the size of its profile", _is_size(cylinder.get_aabb(), Vector3(2, 2, 2)), "%s" % cylinder.get_aabb())

	# Ends on the axis, with a repeated point and lumps.
	var lumpy := ToyMesh.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.5, 0), Vector2(0.5, 0),
			Vector2(0.4, 0.6), Vector2(0, 0.8)]), 20, 0.1, 5)
	_check_solid("lumpy lathe", lumpy)
	var widest := _widest(lumpy)
	check("lumps stick out, by no more than asked", widest > 0.5 * 1.05 and widest <= 0.5 * 1.1 + 0.001, "%.3f m" % widest)


func _check_rounded_box() -> void:
	# A bevel well under half the shortest side, exactly half, and too big.
	for radius: float in [0.1, 0.25, 0.9]:
		var size := Vector3(1.6, 0.5, 1.0)
		var box := ToyMesh.rounded_box(size, radius)
		var label := "rounded_box with a %.2f m bevel" % radius
		_check_solid(label, box)
		check(label + " keeps its size", _is_size(box.get_aabb(), size), "%s" % box.get_aabb())
		var half := size * 0.5
		var sharpest := INF
		for vertex in _vertices(box):
			sharpest = minf(sharpest, vertex.abs().distance_to(half))
		# A rounded corner is (sqrt(3) - 1) x the bevel from the sharp one.
		var expected := minf(radius, 0.25) * (sqrt(3.0) - 1.0)
		check(label + " has no sharp corner", absf(sharpest - expected) < 0.01,
				"nearest %.3f m, expected %.3f" % [sharpest, expected])


func _check_ball() -> void:
	var ball := ToyMesh.ball(0.3)
	_check_solid("ball", ball)
	var box := ball.get_aabb()
	check("ball is the size asked for, round the origin", _is_size(box, Vector3.ONE * 0.6) and box.get_center().length() < 0.001, "%s" % box)
	var furthest := 0.0
	var nearest := INF
	for vertex in _vertices(ball):
		furthest = maxf(furthest, vertex.length())
		nearest = minf(nearest, vertex.length())
	check("ball is round", nearest > 0.299 and furthest < 0.301, "%.4f to %.4f m from its middle" % [nearest, furthest])


func _check_ring() -> void:
	var ring := ToyMesh.ring(0.4, 0.05)
	_check_solid("ring", ring)
	var box := ring.get_aabb()
	check("ring is as wide and thick as asked, round the origin",
			box.size.distance_to(Vector3(0.9, 0.1, 0.9)) < 0.001 and box.get_center().length() < 0.001, "%s" % box)
	var hole := INF
	for vertex in _vertices(ring):
		hole = minf(hole, flat(vertex).length())
	check("ring has a hole", absf(hole - 0.35) < 0.001, "%.3f m" % hole)
	_check_solid("ring too thick for its hole", ToyMesh.ring(0.1, 0.3))


## The same arguments share a mesh, and any other argument gives another.
func _check_bent_tube() -> void:
	var radii := PackedFloat32Array([0.1, 0.08, 0.05])
	for path: PackedVector3Array in [
			PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.3, 0.1), Vector3(0.0, 0.4, 0.4)]),
			PackedVector3Array([Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.7, 0.0), Vector3(0.0, 0.4, 0.0)])]:
		var tube := ToyMesh.bent_tube(path, radii)
		_check_solid("bent tube to %s" % path[2], tube)
		var nearest := INF
		var furthest := 0.0
		for vertex in _vertices(tube):
			nearest = minf(nearest, vertex.distance_to(path[0]))
			furthest = maxf(furthest, vertex.distance_to(path[0]))
		check("it's as thick as asked at its start", absf(nearest - 0.1) < 0.001, "%.3f m" % nearest)
		var length := path[0].distance_to(path[2])
		check("and reaches its far end", furthest > length and furthest < length + 0.051,
				"%.3f of %.3f m" % [furthest, length])


func _check_shared() -> void:
	var profile := PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.2, 0.7)])
	var lathe := ToyMesh.lathe(profile, 16, 0.05, 4)
	check("the same lathe is the same mesh",
			ToyMesh.lathe(PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.2, 0.7)]), 16, 0.05, 4) == lathe)
	check("another segment count is another lathe", ToyMesh.lathe(profile, 17, 0.05, 4) != lathe)
	check("another lump is another lathe", ToyMesh.lathe(profile, 16, 0.06, 4) != lathe)
	check("another lobe count is another lathe", ToyMesh.lathe(profile, 16, 0.05, 5) != lathe)
	profile[1] = Vector2(0.2, 0.9)
	var taller := ToyMesh.lathe(profile, 16, 0.05, 4)
	check("a profile changed in place is another lathe", taller != lathe and absf(taller.get_aabb().end.y - 0.9) < 0.001,
			"%.2f m tall" % taller.get_aabb().end.y)
	check("and the first profile still gives the first",
			ToyMesh.lathe(PackedVector2Array([Vector2(0.3, 0.0), Vector2(0.2, 0.7)]), 16, 0.05, 4) == lathe)

	var size := Vector3(0.4, 0.3, 0.2)
	var box := ToyMesh.rounded_box(size, 0.03, 4)
	check("the same box is the same mesh", ToyMesh.rounded_box(size, 0.03, 4) == box)
	check("another size is another box", ToyMesh.rounded_box(size * 1.1, 0.03, 4) != box)
	check("another radius is another box", ToyMesh.rounded_box(size, 0.04, 4) != box)
	check("another detail is another box", ToyMesh.rounded_box(size, 0.03, 8) != box)

	check("the same ball is the same mesh", ToyMesh.ball(0.2) == ToyMesh.ball(0.2))
	check("another ball is another mesh", ToyMesh.ball(0.2) != ToyMesh.ball(0.21))
	check("the same ring is the same mesh", ToyMesh.ring(0.2, 0.03) == ToyMesh.ring(0.2, 0.03))
	check("another tube is another ring", ToyMesh.ring(0.2, 0.03) != ToyMesh.ring(0.2, 0.04))


func _check_pine() -> void:
	var height := 2.15
	var radius := 0.98
	var pine := ToyMesh.pine(height, radius)
	_check_solid("pine", pine)
	var box := pine.get_aabb()
	check("pine stands on y = 0", absf(box.position.y) < 0.001, "%.4f" % box.position.y)
	check("pine is as tall as asked", absf(box.end.y - height) < 0.001, "%.4f" % box.end.y)
	var widest := _widest(pine)
	check("pine is as wide as asked", widest > radius and widest <= radius * (1.0 + ToyMesh.PINE_LUMP) + 0.001, "%.3f m" % widest)
	var count := _vertices(pine).size()
	check("pine has under 600 vertices", count > 0 and count < 600, "%d" % count)
	for tiers: int in [1, 5]:
		_check_solid("pine with %d tiers" % tiers, ToyMesh.pine(height, radius, tiers))

	check("the same pine is the same mesh", ToyMesh.pine(height, radius) == pine)
	check("another height is another mesh", ToyMesh.pine(height + 0.5, radius) != pine)
	check("another radius is another mesh", ToyMesh.pine(height, radius + 0.5) != pine)
	check("another tier count is another mesh", ToyMesh.pine(height, radius, 4) != pine)
	check("a trunk that size is another mesh", ToyMesh.trunk(height, radius) != pine)


func _check_trunk() -> void:
	var trunk := ToyMesh.trunk(0.8, 0.36)
	_check_solid("trunk", trunk)
	var box := trunk.get_aabb()
	check("trunk stands on y = 0, as tall as asked", absf(box.position.y) < 0.001 and absf(box.end.y - 0.8) < 0.001, "%s" % box)
	check("trunk is as wide as asked", absf(_widest(trunk) - 0.36) < 0.001, "%.3f m" % _widest(trunk))
	check("the same trunk is the same mesh", ToyMesh.trunk(0.8, 0.36) == trunk)
	check("another trunk is another mesh", ToyMesh.trunk(0.9, 0.36) != trunk)


func _check_material() -> void:
	var color := Color(0.8, 0.2, 0.1)
	var plain := ToyMaterial.make(color, -0.5, 1.5, 0.2, false)
	var expected := {
		&"base_color": color, &"gradient_bottom": -0.5, &"gradient_top": 1.5, &"shade": 0.2, &"variation": 0.0,
	}
	# Empty if the shader doesn't parse, which the runner alone wouldn't notice.
	var uniforms: Array[String] = []
	for uniform: Dictionary in ToyMaterial.SHADER.get_shader_uniform_list():
		uniforms.append(uniform.name)
	for parameter: StringName in expected:
		var value: Variant = plain.get_shader_parameter(parameter)
		check("material sets %s" % parameter, value == expected[parameter], "%s" % value)
		check("the shader has %s" % parameter, uniforms.has(String(parameter)), "%s" % [uniforms])
	var varied: float = ToyMaterial.make(color, 0.0, 1.0).get_shader_parameter(&"variation")
	check("brightness varies by default, at most 8%", varied > 0.0 and varied <= 0.08, "%.3f" % varied)


## Checks that [param mesh] is closed and faces outwards everywhere.
func _check_solid(label: String, mesh: Mesh) -> void:
	var found := _survey(mesh)
	check(label + " is closed", found.triangles > 0 and found.open_edges == 0,
			"%d triangles, %d open edges" % [found.triangles, found.open_edges])
	check(label + " has no empty triangles", found.empty == 0, "%d" % found.empty)
	check(label + " faces outwards", found.volume > 0.0, "volume %.3f" % found.volume)
	check(label + "'s normals point outwards", found.wrong_normals == 0, "%d wrong" % found.wrong_normals)


## Measures [param mesh], matching vertices by position:
## [code]triangles[/code], [code]empty[/code] (ones with no area),
## [code]open_edges[/code] (ones without exactly one triangle on each side,
## wound the same way), [code]volume[/code] (negative when it's inside out) and
## [code]wrong_normals[/code] (corners whose normal points behind their face).
func _survey(mesh: Mesh) -> Dictionary:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var found := {"triangles": indices.size() / 3, "empty": 0, "open_edges": 0, "volume": 0.0, "wrong_normals": 0}
	# [from, to] -> how many triangles run along it that way.
	var edges := {}
	for i in range(0, indices.size(), 3):
		var corners: Array[Vector3] = [vertices[indices[i]], vertices[indices[i + 1]], vertices[indices[i + 2]]]
		# Clockwise from outside, so this way round points out.
		var face := (corners[2] - corners[0]).cross(corners[1] - corners[0])
		if face.length() < 1e-8:
			found.empty += 1
		found.volume += corners[0].dot(face) / 6.0
		for corner in 3:
			if normals[indices[i + corner]].dot(face) <= 0.0:
				found.wrong_normals += 1
			var edge := [_welded(corners[corner]), _welded(corners[(corner + 1) % 3])]
			edges[edge] = edges.get(edge, 0) + 1
	for edge: Array in edges:
		if edges[edge] != 1 or edges.get([edge[1], edge[0]], 0) != 1:
			found.open_edges += 1
	return found


## How many of [param mesh]'s upright triangles face away from the Y axis (x)
## and towards it (y).
func _side_faces_outward(mesh: Mesh) -> Vector2i:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count := Vector2i.ZERO
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var face := (c - a).cross(b - a).normalized()
		if absf(face.y) > 0.5:
			continue
		if face.dot(flat(a + b + c)) > 0.0:
			count.x += 1
		else:
			count.y += 1
	return count


func _from_arrays(arrays: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _vertices(mesh: Mesh) -> PackedVector3Array:
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## How far [param mesh]'s furthest vertex is from the Y axis.
func _widest(mesh: Mesh) -> float:
	var widest := 0.0
	for vertex in _vertices(mesh):
		widest = maxf(widest, flat(vertex).length())
	return widest


func _is_size(box: AABB, size: Vector3) -> bool:
	return box.size.distance_to(size) < 0.01


func _welded(at: Vector3) -> Vector3i:
	return Vector3i((at / WELD).round())

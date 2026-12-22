@tool
class_name ToyMesh
extends RefCounted
## Builds the chunky, rounded meshes of the handmade toy look. All of them are
## closed and smooth, with one surface and no UVs.
##
## The same arguments give the same mesh, shared by everything that asks and kept
## for good. So colour it with a material override, never change it, and don't ask
## for a new size every frame.

## How far pine()'s lumps stick out or in, as a share of its radius.
const PINE_LUMP := 0.045
## Sizes below this (m) count as nothing.
const TINY := 0.0001

## How many sides ring()'s tube has. A multiple of 4, so it's as thick as asked.
const TUBE_SIDES := 12
## How many steps each round end of bent_tube() has.
const END_STEPS := 3

## The meshes made so far, by their arguments.
static var _made: Dictionary[Array, ArrayMesh] = {}


## Spins [param profile], a line of (radius, height) points, about the Y axis,
## with [param segments] sides. List the points from the bottom to the top of
## the shape, along its outside, or it comes out inside out. An end that isn't
## on the axis (radius 0) is closed with a flat cap. [param lump] pushes the
## sides out and in by that share of the radius, [param lobes] times round.
static func lathe(profile: PackedVector2Array, segments := 20, lump := 0.0, lobes := 5) -> ArrayMesh:
	var sides := maxi(segments, 3)
	var key := [&"lathe", profile, sides, lump, lobes]
	if not _made.has(key):
		var mesh := _make_lathe(profile, sides, lump, lobes)
		if mesh.get_surface_count() == 0:
			return mesh
		# Its own copy: the caller may change the array afterwards.
		key[1] = profile.duplicate()
		_made[key] = mesh
	return _made[key]


## A box of [param size], centred on the origin, with every edge and corner
## rounded to [param radius] (m, at most half its shortest side).
## [param detail] is how many steps each edge is rounded in: it's rounded up to
## an even number.
static func rounded_box(size: Vector3, radius: float, detail := 8) -> ArrayMesh:
	var steps := maxi(ceili(detail * 0.5), 1)
	var key := [&"rounded_box", size, radius, steps]
	if not _made.has(key):
		_made[key] = _make_rounded_box(size, radius, steps)
	return _made[key]


## A ball of [param radius], centred on the origin, with [param segments] sides.
static func ball(radius: float, segments := 24) -> ArrayMesh:
	var profile := PackedVector2Array([Vector2(0.0, -radius)])
	for step in range(1, 12):
		var angle := PI * (step / 12.0 - 0.5)
		profile.append(Vector2(cos(angle), sin(angle)) * radius)
	profile.append(Vector2(0.0, radius))
	return lathe(profile, segments)


## A ring lying flat, centred on the origin: a tube of radius [param thickness]
## bent round at [param radius] (m, to the middle of the tube) in
## [param segments] steps. The tube is at most as thick as closes the hole.
static func ring(radius: float, thickness: float, segments := 32) -> ArrayMesh:
	var sides := maxi(segments, 3)
	var key := [&"ring", radius, thickness, sides]
	if not _made.has(key):
		var tube := minf(thickness, radius * 0.99)
		var torus := TorusMesh.new()
		torus.inner_radius = radius - tube
		torus.outer_radius = radius + tube
		torus.rings = sides
		torus.ring_segments = TUBE_SIDES
		var arrays := torus.get_mesh_arrays()
		_made[key] = _mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX])
	return _made[key]


## A pine's crown standing on y = 0: [param tiers] rounded, slightly lumpy
## skirts with a soft tip at [param height]. The lowest is the widest, at
## [param radius] (give or take PINE_LUMP).
static func pine(height: float, radius: float, tiers := 3) -> ArrayMesh:
	var count := maxi(tiers, 1)
	var key := [&"pine", height, radius, count]
	if not _made.has(key):
		_made[key] = _make_pine(height, radius, count)
	return _made[key]


## A tree trunk standing on y = 0, [param height] tall and flared at the foot.
## [param radius] is at the ground, its widest: the top is half that.
static func trunk(height: float, radius: float) -> ArrayMesh:
	var key := [&"trunk", height, radius]
	if not _made.has(key):
		_made[key] = lathe(PackedVector2Array([
			Vector2(radius, 0.0),
			Vector2(radius * 0.67, height * 0.15),
			Vector2(radius * 0.53, height * 0.5),
			Vector2(radius * 0.5, height),
		]), 12)
	return _made[key]


## A tube with round ends, bending smoothly through [param points] and
## [param radii] thick at each (m, one for each point). Neighbouring points must
## be apart. The ends reach their radius past the first and last points.
static func bent_tube(points: PackedVector3Array, radii: PackedFloat32Array, segments := 12) -> ArrayMesh:
	if points.size() < 2 or points.size() != radii.size():
		push_error("ToyMesh.bent_tube needs at least two points, and a radius for each.")
		return ArrayMesh.new()
	var sides := maxi(segments, 3)
	var key := [&"bent_tube", points, radii, sides]
	if not _made.has(key):
		# Its own copies: the caller may change the arrays afterwards.
		key[1] = points.duplicate()
		key[2] = radii.duplicate()
		_made[key] = _make_bent_tube(points, radii, sides)
	return _made[key]


static func _make_bent_tube(points: PackedVector3Array, radii: PackedFloat32Array, sides: int) -> ArrayMesh:
	var last := points.size() - 1
	var middles := PackedVector3Array()
	var widths := PackedFloat32Array()
	var frames: Array[Basis] = []
	# Turned only as far as the tube bends from point to point, so it never twists.
	var frame := Basis.IDENTITY
	for i in points.size():
		var along := (points[mini(i + 1, last)] - points[maxi(i - 1, 0)]).normalized()
		frame = (Basis(_shortest_turn(frame.y, along)) * frame).orthonormalized()
		if i == 0:
			for step in range(1, END_STEPS + 1):
				var angle := PI * 0.5 * step / (END_STEPS + 1)
				middles.append(points[0] - along * cos(angle) * radii[0])
				widths.append(sin(angle) * radii[0])
				frames.append(frame)
		middles.append(points[i])
		widths.append(radii[i])
		frames.append(frame)
		if i == last:
			for step in range(END_STEPS, 0, -1):
				var angle := PI * 0.5 * step / (END_STEPS + 1)
				middles.append(points[i] + along * cos(angle) * radii[i])
				widths.append(sin(angle) * radii[i])
				frames.append(frame)

	var vertices := PackedVector3Array([points[0] - frames[0].y * radii[0]])
	var triangles := PackedInt32Array()
	for i in middles.size():
		var ring := vertices.size()
		for side in sides:
			var angle := TAU * side / sides
			vertices.append(middles[i] + frames[i] * Vector3(cos(angle), 0.0, sin(angle)) * widths[i])
			var next := (side + 1) % sides
			if i == 0:
				triangles.append_array([0, ring + next, ring + side])
			else:
				triangles.append_array([ring - sides + side, ring - sides + next, ring + side,
						ring - sides + next, ring + next, ring + side])
	var tip := vertices.size()
	vertices.append(points[last] + frame.y * radii[last])
	for side in sides:
		triangles.append_array([tip - sides + side, tip - sides + (side + 1) % sides, tip])
	return _mesh(vertices, _smooth_normals(vertices, triangles), triangles)


## The smallest turn from [param from] to [param to], both of length 1.
static func _shortest_turn(from: Vector3, to: Vector3) -> Quaternion:
	if from.dot(to) < -0.9999:
		# Straight back, any axis across it will do.
		return Quaternion(from.cross(Vector3.RIGHT if absf(from.x) < 0.9 else Vector3.UP).normalized(), PI)
	return Quaternion(from, to)


static func _make_lathe(profile: PackedVector2Array, sides: int, lump: float, lobes: int) -> ArrayMesh:
	var points := PackedVector2Array()
	for point in profile:
		if points.is_empty() or point.distance_to(points[-1]) > TINY:
			points.append(point)
	if points.size() < 2:
		push_error("ToyMesh.lathe needs at least two different points.")
		return ArrayMesh.new()

	var vertices := PackedVector3Array()
	var triangles := PackedInt32Array()
	if points[0].x > TINY:
		_add_cap(vertices, triangles, points[0], sides, lump, lobes, false)
	var below := -1
	var below_is_pole := false
	var first_pole := -1
	var last_pole := -1
	for i in points.size():
		var ring := vertices.size()
		var is_pole := points[i].x <= TINY
		if is_pole:
			# One vertex on the axis, so there are no empty triangles round it.
			vertices.append(Vector3(0.0, points[i].y, 0.0))
			if i == 0:
				first_pole = ring
			elif i == points.size() - 1:
				last_pole = ring
		else:
			_add_ring(vertices, points[i], sides, lump, lobes)
		if i > 0:
			for side in sides:
				var next := (side + 1) % sides
				if not below_is_pole:
					triangles.append_array([below + side, below + next, ring if is_pole else ring + side])
				if not is_pole:
					triangles.append_array([below if below_is_pole else below + next, ring + next, ring + side])
		below = ring
		below_is_pole = is_pole
	if points[-1].x > TINY:
		_add_cap(vertices, triangles, points[-1], sides, lump, lobes, true)

	var normals := _smooth_normals(vertices, triangles)
	if first_pole >= 0:
		normals[first_pole] = Vector3.DOWN
	if last_pole >= 0:
		normals[last_pole] = Vector3.UP
	return _mesh(vertices, normals, triangles)


static func _make_rounded_box(size: Vector3, radius: float, steps: int) -> ArrayMesh:
	var half := size * 0.5
	var shortest := minf(half.x, minf(half.y, half.z))
	var bevel := clampf(radius, shortest * 0.01, shortest)
	var inner := half - Vector3.ONE * bevel
	# Every face is a grid on the box, with half of each rounded edge along its
	# sides and one flat step between. rows holds each axis's grid lines.
	var rows: Array[PackedFloat32Array] = []
	for axis in 3:
		if inner[axis] < TINY:
			inner[axis] = 0.0
		var row := PackedFloat32Array()
		for step in range(steps, -1, -1):
			row.append(-inner[axis] - bevel * tan(PI * 0.25 * step / steps))
		# With no flat part, the two middle lines are the same one.
		for step in range(0 if inner[axis] > 0.0 else 1, steps + 1):
			row.append(inner[axis] + bevel * tan(PI * 0.25 * step / steps))
		rows.append(row)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	# Grid point -> its vertex, so the faces share the ones along their edges.
	var index_of: Dictionary[Vector3i, int] = {}
	for axis in 3:
		var across := (axis + 1) % 3
		var along := (axis + 2) % 3
		for end: int in [0, rows[axis].size() - 1]:
			var grid := PackedInt32Array()
			for i in rows[across].size():
				for j in rows[along].size():
					var key := Vector3i.ZERO
					key[axis] = end
					key[across] = i
					key[along] = j
					if not index_of.has(key):
						var on_box := Vector3(rows[0][key.x], rows[1][key.y], rows[2][key.z])
						var core := on_box.clamp(-inner, inner)
						var normal := (on_box - core).normalized()
						index_of[key] = vertices.size()
						vertices.append(core + normal * bevel)
						normals.append(normal)
					grid.append(index_of[key])
			var width := rows[along].size()
			for i in rows[across].size() - 1:
				for j in width - 1:
					var a := grid[i * width + j]
					var b := grid[(i + 1) * width + j]
					var c := grid[(i + 1) * width + j + 1]
					var d := grid[i * width + j + 1]
					if end == 0:
						triangles.append_array([a, b, c, a, c, d])
					else:
						triangles.append_array([a, c, b, a, d, c])
	return _mesh(vertices, normals, triangles)


static func _make_pine(height: float, radius: float, tiers: int) -> ArrayMesh:
	# How far apart the skirts' rims are.
	var step := height * 0.92 / tiers
	# The underside is slightly hollow.
	var profile := PackedVector2Array([Vector2(0.0, step * 0.15)])
	for tier in tiers:
		var rim := step * tier
		var wide := radius * (1.0 - 0.72 * tier / tiers)
		profile.append(Vector2(wide * 0.92, rim))
		profile.append(Vector2(wide, rim + step * 0.15))
		profile.append(Vector2(wide * 0.9, rim + step * 0.33))
		if tier < tiers - 1:
			# In under the next skirt.
			var next_wide := radius * (1.0 - 0.72 * (tier + 1) / tiers)
			profile.append(Vector2(next_wide * 0.74, rim + step))
		else:
			profile.append(Vector2(wide * 0.42, lerpf(rim, height, 0.68)))
			profile.append(Vector2(wide * 0.16, lerpf(rim, height, 0.935)))
			profile.append(Vector2(0.0, height))
	return lathe(profile, 20, PINE_LUMP, 7)


## Adds one ring of lathe() vertices at [param point] (radius, height).
static func _add_ring(vertices: PackedVector3Array, point: Vector2, sides: int, lump: float, lobes: int) -> void:
	for side in sides:
		var angle := TAU * side / sides
		var radius := point.x * (1.0 + lump * sin(angle * lobes))
		vertices.append(Vector3(cos(angle) * radius, point.y, sin(angle) * radius))


## Closes the end of a lathe() at [param point] with a flat disc. It has its own
## ring of vertices, so its edge stays crisp.
static func _add_cap(vertices: PackedVector3Array, triangles: PackedInt32Array, point: Vector2,
		sides: int, lump: float, lobes: int, faces_up: bool) -> void:
	var middle := vertices.size()
	vertices.append(Vector3(0.0, point.y, 0.0))
	_add_ring(vertices, point, sides, lump, lobes)
	for side in sides:
		var here := middle + 1 + side
		var next := middle + 1 + (side + 1) % sides
		triangles.append_array([middle, here, next] if faces_up else [middle, next, here])


## Each vertex's normal: the average of its faces', by their angle there, so a
## face split in two counts once.
static func _smooth_normals(vertices: PackedVector3Array, triangles: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0, triangles.size(), 3):
		for corner in 3:
			var at := triangles[i + corner]
			var to_next := vertices[triangles[i + (corner + 1) % 3]] - vertices[at]
			var to_last := vertices[triangles[i + (corner + 2) % 3]] - vertices[at]
			# Godot's front faces wind clockwise.
			normals[at] += to_last.cross(to_next).normalized() * to_next.angle_to(to_last)
	for i in normals.size():
		normals[i] = normals[i].normalized()
	return normals


static func _mesh(vertices: PackedVector3Array, normals: PackedVector3Array, triangles: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

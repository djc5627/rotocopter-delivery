extends GameTest
## The board edge (BoardEdge) rings its rectangle with pine trees in rows
## just outside it (the front ones front_gap further out), the same each time for the same seed, and four invisible
## walls along the rectangle's edge stop things leaving.

const EDGE_SCENE := "res://world/neighbourhood/board_edge.tscn"
const RAY_HEIGHT := 1.0


func run() -> void:
	var edge := _add_edge(Vector3.ZERO)
	await wait_frames(3)

	# Every tree lies outside the rectangle by at least a quarter spacing,
	# and within the rows' reach of it.
	var trees := edge.tree_positions()
	var min_out := edge.tree_spacing * 0.25
	var max_out := edge.tree_rows * edge.tree_spacing + 1.0
	var closest := INF
	var furthest := 0.0
	for p: Vector3 in trees:
		var d := _distance_outside(p, edge.size, edge.front_gap)
		closest = minf(closest, d)
		furthest = maxf(furthest, d)
	check("has trees", trees.size() > 20, "%d trees" % trees.size())
	# Positions come from the placed transforms (a headless run's dummy
	# renderer zeroes MultiMesh instance transforms), so check every tree is
	# drawn too.
	var drawn := [edge.trunks.multimesh.instance_count, edge.canopies.multimesh.instance_count]
	check("every tree is drawn (trunk and canopy)", drawn[0] == trees.size() and drawn[1] == trees.size(),
			"%d trunks, %d canopies, %d trees" % [drawn[0], drawn[1], trees.size()])
	check("every tree is outside the rectangle by tree_spacing / 4", closest >= min_out,
			"closest %.2f m out (needs %.2f)" % [closest, min_out])
	check("every tree is within the rows' reach", furthest <= max_out,
			"furthest %.2f m out (limit %.2f)" % [furthest, max_out])
	var front := INF
	for p: Vector3 in trees:
		if p.z > edge.size.y * 0.5 and absf(p.x) <= edge.size.x * 0.5:
			front = minf(front, p.z - edge.size.y * 0.5)
	check("the front trees start front_gap further out", edge.front_gap > 0.0 and front >= edge.front_gap + min_out,
			"%.2f m out, gap %.2f" % [front, edge.front_gap])
	check("trees on all four sides", _sides_with_trees(trees, edge.size) == 4,
			"%d sides" % _sides_with_trees(trees, edge.size))

	# Same seed, same trees; a different seed, different trees. An edge using
	# the global generator would draw different numbers the second time.
	var same := _add_edge(Vector3(100, 0, 0))
	var other := _add_edge(Vector3(-100, 0, 0))
	other.tree_seed = edge.tree_seed + 1
	await wait_frames(3)
	check("same seed places trees in the same positions", _same_positions(trees, same.tree_positions()),
			"%d vs %d trees" % [trees.size(), same.tree_positions().size()])
	check("a different seed places them differently", not _same_positions(trees, other.tree_positions()),
			"seed %d vs %d" % [edge.tree_seed, other.tree_seed])
	same.queue_free()
	other.queue_free()
	await wait_frames(2)

	# A ray from the centre outward hits a wall within size / 2 + 0.5 m, on
	# all four sides.
	await physics_frame
	await physics_frame
	_check_walls(edge, "")

	# Changing size moves the walls to the new edge.
	edge.size = Vector2(30, 12)
	await wait_frames(1)
	await physics_frame
	await physics_frame
	_check_walls(edge, " after resizing")
	var right_face := _inner_face(edge.walls[1], Vector3.LEFT)
	check("the right wall's inner face moves to the new edge", absf(right_face - edge.size.x * 0.5) < 0.01,
			"face at x %.2f (half width %.2f)" % [right_face, edge.size.x * 0.5])


func _add_edge(pos: Vector3) -> BoardEdge:
	var edge: BoardEdge = (load(EDGE_SCENE) as PackedScene).instantiate()
	edge.position = pos
	root.add_child(edge)
	return edge


## Casts a ray from the edge's centre outward each way and checks it hits
## one of the edge's walls within size / 2 + 0.5 m.
func _check_walls(edge: BoardEdge, suffix: String) -> void:
	var space := edge.get_world_3d().direct_space_state
	var centre := edge.global_position + Vector3.UP * RAY_HEIGHT
	var half := edge.size * 0.5
	var dirs := {"-X": [Vector3.LEFT, half.x], "+X": [Vector3.RIGHT, half.x],
			"-Z": [Vector3.FORWARD, half.y], "+Z": [Vector3.BACK, half.y]}
	for label: String in dirs:
		var dir: Vector3 = dirs[label][0]
		var reach: float = dirs[label][1] + 0.5
		var query := PhysicsRayQueryParameters3D.create(centre, centre + dir * reach)
		var hit := space.intersect_ray(query)
		var hit_wall: bool = not hit.is_empty() and edge.walls.has(hit.collider)
		check("ray toward %s hits a wall within size / 2 + 0.5 m%s" % [label, suffix], hit_wall,
				"hit %s at %s (reach %.2f)" % [hit.get("collider"), hit.get("position"), reach])


## Local coordinate of [param wall]'s face pointing along [param inward].
func _inner_face(wall: StaticBody3D, inward: Vector3) -> float:
	var box := (wall.get_child(0) as CollisionShape3D).shape as BoxShape3D
	var face := wall.position + inward * (box.size * inward.abs()).length() * 0.5
	return face.dot(inward.abs())


## How far [param p] (local, flat) lies outside the size rectangle, grown
## by [param front_gap] at the front.
func _distance_outside(p: Vector3, size: Vector2, front_gap: float) -> float:
	var dx := maxf(absf(p.x) - size.x * 0.5, 0.0)
	var dz := maxf(maxf(-p.z - size.y * 0.5, p.z - size.y * 0.5 - front_gap), 0.0)
	return Vector2(dx, dz).length()


func _sides_with_trees(trees: Array[Vector3], size: Vector2) -> int:
	var sides := {}
	for p: Vector3 in trees:
		if p.x < -size.x * 0.5:
			sides["-X"] = true
		if p.x > size.x * 0.5:
			sides["+X"] = true
		if p.z < -size.y * 0.5:
			sides["-Z"] = true
		if p.z > size.y * 0.5:
			sides["+Z"] = true
	return sides.size()


func _same_positions(a: Array[Vector3], b: Array[Vector3]) -> bool:
	if a.size() != b.size():
		return false
	for i: int in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true

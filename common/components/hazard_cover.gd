class_name HazardCover
extends Node3D
## Something solid that beetles (Pest) go round and can't lunge through, such as a spore rock:
## a circle on the ground, radius wide, round this node. An elf with it between them is safe
## from the lunge.

## How far (flat, in m) from this node it's solid.
@export_range(0.0, 5.0, 0.05) var radius := 0.6


func _ready() -> void:
	add_to_group(&"hazard_cover")


## The cover that stops something [param margin] (m) wide at [param from] from stepping to
## [param to] (world), or null. Never one it's already in, if that step takes it further out.
static func in_the_way(tree: SceneTree, from: Vector3, to: Vector3, margin := 0.0) -> HazardCover:
	for node in tree.get_nodes_in_group(&"hazard_cover"):
		var cover := node as HazardCover
		if cover == null:
			continue
		var after := cover._distance(to)
		if after < cover.radius + margin and after < cover._distance(from):
			return cover
	return null


## True if the straight line between [param a] and [param b] (world, flat) goes through any.
static func between(tree: SceneTree, a: Vector3, b: Vector3) -> bool:
	for node in tree.get_nodes_in_group(&"hazard_cover"):
		var cover := node as HazardCover
		if cover == null:
			continue
		var at := Geometry2D.get_closest_point_to_segment(_on_ground(cover.global_position), _on_ground(a), _on_ground(b))
		if at.distance_to(_on_ground(cover.global_position)) < cover.radius:
			return true
	return false


func _distance(point: Vector3) -> float:
	return _on_ground(global_position).distance_to(_on_ground(point))


static func _on_ground(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

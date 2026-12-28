class_name BoardCorner
extends Node3D
## The root of a corner scene: what stands behind the creek of a layout that has a corner
## (BoardLayout.has_corner), one for each place a run can have and one for none. It has its
## own ground patch and whatever is gathered there. LayoutLoader puts it under the layout
## and gives the PestSpawner its routes and what it exports.
##
## PestRoutes holds one Node3D per pest route (Route1, Route2, ...), each with the
## Marker3Ds of its loop in order. GuardRoute is a Node3D holding the Marker3Ds of the
## guard's beat in order (2 or more; it starts the day on the first), beside what it
## guards. The markers' rotations do nothing. A corner without them has no pests or guard.
##
## Positions are in board space: the corner sits at the layout's origin.

## Pests out at once, one per day (Monday first), as PestSpawner.max_by_day.
@export var pest_counts := PackedInt32Array()
## The small enemy that walks PestRoutes.
@export var pest_scene: PackedScene
## The one that walks GuardRoute.
@export var guard_scene: PackedScene


## The pest routes, as PestSpawner.routes: each child of PestRoutes in order,
## as the positions of its Marker3Ds in order (board space: the corner sits at
## the layout's origin). Empty with no PestRoutes.
func pest_routes() -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	var holder := get_node_or_null("PestRoutes")
	if holder == null:
		return result
	for route in holder.get_children():
		var points := _route_points(route as Node3D)
		if not points.is_empty():
			result.append(points)
	return result


## The guard's beat, as PestSpawner.guard_route: the positions of GuardRoute's
## Marker3Ds in order (board space). Empty with no GuardRoute, or with fewer
## than 2 markers in it.
func guard_route() -> PackedVector3Array:
	var holder := get_node_or_null("GuardRoute") as Node3D
	return _route_points(holder) if holder else PackedVector3Array()


## The positions (board space) of the Marker3Ds in [param route], in order.
## Empty with fewer than 2: that's no route.
func _route_points(route: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var markers := _markers(route)
	if markers.size() < 2:
		return points
	for marker in markers:
		points.append(transform * route.transform * marker.position)
	return points


## The Marker3Ds that are children of [param route], in order.
func _markers(route: Node3D) -> Array[Marker3D]:
	var markers: Array[Marker3D] = []
	for child in route.get_children():
		if child is Marker3D:
			markers.append(child as Marker3D)
	return markers

class_name BoardLayout
extends Node3D
## The root of a layout scene: one arrangement of the board's post office,
## homes and kit pieces. A LayoutLoader instances it into the
## board and applies what it exports here: the run's plan, what customers
## order, the thief spawner's steal area and ways in, and the elves' spawn
## points, and what its pests drop (pest_drop).
##
## Children are the layout's own things: Paths, PostOffice (an instance of
## entities/post_office/post_office.tscn, group "post_office": an open
## stand with item bins, a packing table and the
## package counter at its open front), Homes (5 cottage-sized Homes),
## Obstacles (kit pieces), two Marker3Ds, ElfSpawn1 and
## ElfSpawn2, where players 1 and 2 start, and PestRoutes: one Node3D per pest
## route (Route1, Route2, ...), each holding the Marker3Ds of its loop in
## order, along the streets and clear of the yards and the post office.
##
## A layout with a guard also has GuardRoute: a Node3D holding the Marker3Ds of
## the guard's beat in order (2 or more; it starts the day on the first), beside
## what it guards. Turn the first marker so its forward (-Z, the opposite way to
## the blue arrow in the editor) points away from that: the guard faces that way
## while it pauses at every point, which is when elves can sneak in behind it.
## The other markers' rotations do nothing.
##
## Positions are in board space: the layout and the ThiefSpawner both sit at
## the origin.

## Short name, used in save keys ("best_days_<id>", "best_money_<id>").
@export var id := "open"
## The name shown in the corner stamp.
@export var display_name := "Open"
## This layout's week.
@export var plan: RunPlan
## What its customers order (CustomerSpawner.items). Empty: any package.
@export var items: Array[DeliveryItem] = []
## Where thieves may steal from (x by z), as ThiefSpawner.steal_area.
@export var steal_area := Rect2(-9, -5, 18, 11.2)
## Where each thief's way in starts, in the trees, as ThiefSpawner.edges.
@export var thief_edges := PackedVector3Array([
	Vector3(-12, 0, 0), Vector3(12, 0, 0), Vector3(-5.5, 0, 9), Vector3(5.5, 0, 9),
])
## Where each way in reaches the open board, as ThiefSpawner.gates.
@export var thief_gates := PackedVector3Array([
	Vector3(-9, 0, 0), Vector3(9, 0, 0), Vector3(-5.5, 0, 6.2), Vector3(5.5, 0, 6.2),
])
## Where pests come out of the trees and go back to, as PestSpawner.edges: at
## the sides and front, away from the post office.
@export var pest_edges := PackedVector3Array()
## What its pests drop when an elf knocks one over (then it flees), as
## PestSpawner.drop_item. Null: they drop nothing.
@export var pest_drop: DeliveryItem


## The pest routes, as PestSpawner.routes: each child of PestRoutes in order,
## as the positions of its Marker3Ds in order (board space: the layout sits at
## the origin). Empty with no PestRoutes.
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


## The way the guard faces while it pauses, as PestSpawner.guard_facing: the
## forward (-Z) of GuardRoute's first Marker3D, flat and one long (board space).
## Zero with no guard_route(), or if that marker points straight up or down.
func guard_facing() -> Vector3:
	if guard_route().is_empty():
		return Vector3.ZERO
	var holder := get_node("GuardRoute") as Node3D
	var forward := -(transform * holder.transform * _markers(holder)[0].transform).basis.z
	forward.y = 0.0
	return forward.normalized() if forward.length_squared() > 0.0001 else Vector3.ZERO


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


## The spawn markers in player order (ElfSpawn1, ElfSpawn2, ...; stops at the
## first missing number).
func elf_spawns() -> Array[Marker3D]:
	var spawns: Array[Marker3D] = []
	var i := 1
	while true:
		var marker := get_node_or_null("ElfSpawn%d" % i) as Marker3D
		if marker == null:
			break
		spawns.append(marker)
		i += 1
	return spawns

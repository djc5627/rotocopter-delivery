class_name BoardLayout
extends Node3D
## The root of a layout scene: one arrangement of the board's post office,
## homes and kit pieces. A LayoutLoader instances it into the
## board and applies what it exports here: the run's plan, what customers
## order, the thief spawner's steal area and ways in, and the elves' spawn
## points.
##
## Children are the layout's own things: Paths, PostOffice (an instance of
## entities/post_office/post_office.tscn, group "post_office": an open
## stand with item bins, a packing table and the
## package counter at its open front), Homes (5 cottage-sized Homes),
## Obstacles (kit pieces), and two Marker3Ds, ElfSpawn1 and
## ElfSpawn2, where players 1 and 2 start. With has_corner, LayoutLoader adds the week's
## place behind the creek (BoardCorner), which has the pests and the guard.
##
## Positions are in board space: the layout and the ThiefSpawner both sit at
## the origin.

## Short name, used in save keys ("best_copter_<id>", "best_copter_money_<id>").
@export var id := "open"
## The name shown in the corner stamp.
@export var display_name := "Open"
## This layout's week.
@export var plan: RunPlan
## What its customers order (CustomerSpawner.items). Empty: any package. With a Run going,
## the day's open items take their place (DayDemand.open_items()).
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
## Whether the week's place goes behind its creek (WeekCard.corner, or the overgrown one
## with no place).
@export var has_corner := false


## What stands behind the creek: its BoardCorner child, or null. LayoutLoader puts the
## run's there with has_corner.
func corner() -> BoardCorner:
	for child in get_children():
		if child is BoardCorner:
			return child
	return null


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

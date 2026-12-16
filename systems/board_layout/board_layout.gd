class_name BoardLayout
extends Node3D
## The root of a layout scene: one arrangement of the board's post office,
## shelf, homes, bystanders and kit pieces. A LayoutLoader instances it into
## the board and applies what it exports here: the run's plan, the thief
## spawner's steal area and ways in, and the elves' spawn points.
##
## Children are the layout's own things: Paths, PostOffice (a GreyboxHome in
## group "post_office"), PackageShelf, Homes (5 GreyboxHomes), Bystanders,
## Obstacles (kit pieces), and two Marker3Ds, ElfSpawn1 and ElfSpawn2, where
## players 1 and 2 start.
##
## Positions are in board space: the layout and the ThiefSpawner both sit at
## the origin.

## Short name, used in save keys ("best_run_<id>"; "open" keeps "best_run").
@export var id := "open"
## The name shown in the corner stamp.
@export var display_name := "Open"
## This layout's week.
@export var plan: RunPlan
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

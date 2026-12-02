@tool
class_name Home
extends Node3D
## A placeholder home: house, porch, lawn and mailbox on a rectangular lot.
##
## Put it under a Chunk's "Homes" node and the chunk places it beside the
## road at road_distance, on the chosen side, and clears trees off the lot.
##
## Local space: the lot's front edge (nearest the road) is at z = 0 and the
## lot runs back along -Z, away from the road. +X runs along the road.

## Emitted when a placement setting changes, so the chunk can re-place it.
signal placement_changed

enum Side { LEFT = -1, RIGHT = 1 }

## Metres along the chunk's path.
@export_range(0.0, 1000.0, 0.5) var road_distance := 10.0:
	set(value):
		road_distance = value
		placement_changed.emit()
@export var side := Side.RIGHT:
	set(value):
		side = value
		placement_changed.emit()
## Gap between the road edge and the front of the lot.
@export_range(0.0, 20.0, 0.25) var setback := 1.0:
	set(value):
		setback = value
		placement_changed.emit()
## Customers want a delivery; others don't. The mailbox flag is up while a
## customer is still waiting for a package.
@export var is_customer := true:
	set(value):
		is_customer = value
		_update_flag()

## Lot size: x is width along the road, y is depth away from the road.
const LOT_SIZE := Vector2(8.0, 11.0)

## True once this home has received its package.
var delivered := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"homes")
	_update_flag()


## Whether this home still wants a package.
func wants_package() -> bool:
	return is_customer and not delivered


## Marks the delivery done and lowers the mailbox flag.
func receive_package() -> void:
	delivered = true
	_update_flag()


## True if a world-space point lies on this lot, grown by [param margin] metres.
func lot_contains(global_point: Vector3, margin: float = 0.0) -> bool:
	var p := to_local(global_point)
	return absf(p.x) <= LOT_SIZE.x * 0.5 + margin and p.z <= margin and p.z >= -LOT_SIZE.y - margin


func _update_flag() -> void:
	var flag := get_node_or_null("Mailbox/Flag") as Node3D
	if flag:
		flag.visible = wants_package()

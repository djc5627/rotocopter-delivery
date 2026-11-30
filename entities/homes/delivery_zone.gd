@tool
class_name DeliveryZone
extends Area3D
## A volume on a home's lot that grades a package landing.
##
## Mailbox zones sit on the "targets" layer: packages and the landing marker
## stop on them in flight. Porch and lawn zones sit on the "delivery" layer and
## are looked up at the point where a package lands. Zones don't monitor
## anything themselves.

enum Kind { MAILBOX, PORCH, LAWN }

## Physics layer 3, named "delivery" in Project Settings.
const DELIVERY_LAYER := 1 << 2
## Physics layer 4, named "targets" in Project Settings.
const TARGET_LAYER := 1 << 3

## What part of the lot this zone covers.
@export var kind := Kind.LAWN:
	set(value):
		kind = value
		_apply_layer()


func _ready() -> void:
	collision_mask = 0
	monitoring = false
	monitorable = true
	_apply_layer()


## The Home this zone belongs to, if any.
func get_home() -> Home:
	var node := get_parent()
	while node and not node is Home:
		node = node.get_parent()
	return node as Home


func _apply_layer() -> void:
	collision_layer = TARGET_LAYER if kind == Kind.MAILBOX else DELIVERY_LAYER

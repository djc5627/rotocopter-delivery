@tool
class_name DeliveryZone
extends Area3D
## A volume on a home's lot that grades a package landing.
##
## Zones sit on the "delivery" physics layer and don't monitor anything
## themselves; packages and the landing marker query them.

enum Kind { MAILBOX, PORCH, LAWN }

## Physics layer 3, named "delivery" in Project Settings.
const DELIVERY_LAYER := 1 << 2

## What part of the lot this zone covers.
@export var kind := Kind.LAWN


func _ready() -> void:
	collision_layer = DELIVERY_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true


## The Home this zone belongs to, if any.
func get_home() -> Home:
	var node := get_parent()
	while node and not node is Home:
		node = node.get_parent()
	return node as Home

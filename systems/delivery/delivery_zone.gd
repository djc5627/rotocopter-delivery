@tool
class_name DeliveryZone
extends Area3D
## The volume round a home's mailbox: a package that lands in it is posted
## (Deliveries). It sits on the "targets" layer, so packages that look for it stop
## on it in flight. It doesn't monitor anything itself.

## Physics layer 4, named "targets" in Project Settings.
const TARGET_LAYER := 1 << 3


func _ready() -> void:
	collision_layer = TARGET_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true


## The Home this zone belongs to, or null.
func get_lot() -> Node3D:
	var node := get_parent()
	while node and not _is_home(node):
		node = node.get_parent()
	return node as Node3D


# By the script's class name, not `is Home`: naming the type here makes
# a dependency cycle (Home builds DeliveryZones) that fails to compile.
static func _is_home(node: Node) -> bool:
	var script := node.get_script() as Script
	return script != null and script.get_global_name() == &"Home"

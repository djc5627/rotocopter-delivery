class_name SafeZone
extends Node3D
## A flat rectangle on the ground that pests never step into (the post office
## room). Its rect is in this node's local x and z; height is ignored.
## SafeZones.contains checks every zone in group "safe_zones" plus the yards.

## The rect's size, local x by local z (m).
@export var size := Vector2(9.0, 5.4)
## The rect's middle, local x and z (m).
@export var center := Vector2(0.0, 0.1)


func _ready() -> void:
	add_to_group("safe_zones")


## True when [param point] (world space) lies inside the rect, grown on every
## side by [param margin] (m).
func contains(point: Vector3, margin := 0.0) -> bool:
	var local := to_local(point)
	return absf(local.x - center.x) <= size.x * 0.5 + margin \
			and absf(local.z - center.y) <= size.y * 0.5 + margin

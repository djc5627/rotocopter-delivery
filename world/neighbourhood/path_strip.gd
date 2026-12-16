@tool
class_name PathStrip
extends MeshInstance3D
## A strip of path for board layouts: decoration only, no collision.
##
## Local space: the strip runs along Z and is width wide along X, centred on
## the origin, which is on the ground; the surface sits LIFT above it so it
## doesn't flicker against the ground. The mesh is generated from the exports
## when the scene loads (in the editor too) and rebuilt when one changes; it
## isn't saved into the scene.

@export_range(0.1, 50.0, 0.05) var length := 4.0:
	set(value):
		length = value
		_rebuild()
@export_range(0.1, 20.0, 0.05) var width := 1.4:
	set(value):
		width = value
		_rebuild()
@export var color := Color(0.86, 0.8, 0.66):
	set(value):
		color = value
		_rebuild()

## Height of the surface above the origin, in m.
const LIFT := 0.01


func _ready() -> void:
	_rebuild()


## The generated mesh isn't stored: it's rebuilt from the exports on load.
func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _rebuild() -> void:
	# Exports are set before _ready when the scene loads; _ready builds then.
	if not is_node_ready():
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length)
	plane.center_offset = Vector3(0, LIFT, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	plane.material = material
	mesh = plane

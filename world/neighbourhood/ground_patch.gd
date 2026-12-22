@tool
class_name GroundPatch
extends MeshInstance3D
## A flat coloured rectangle of ground for board layouts, to tell zones apart:
## decoration only, no collision.
##
## Local space: size.x wide along X and size.y deep along Z, centred on the
## origin, which is on the ground; the surface sits LIFT above it. The mesh is
## generated from the exports when the scene loads (in the editor too) and
## rebuilt when one changes; it isn't saved into the scene.

## Width (X) and depth (Z), in m.
@export var size := Vector2(8, 6):
	set(value):
		size = value
		_rebuild()
@export var color := Color(0.3, 0.45, 0.25):
	set(value):
		color = value
		_rebuild()

## Height of the surface above the origin, in m. The same as a PathStrip's: a
## strip laid across a patch has to be raised a little, or the two flicker.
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
	plane.size = size
	plane.center_offset = Vector3(0, LIFT, 0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	plane.material = material
	mesh = plane

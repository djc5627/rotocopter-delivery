@tool
class_name LayoutWall
extends StaticBody3D
## A straight wall for board layouts: a hedge (hedge.tscn) or a fence run
## (fence_run.tscn), the same script with different sizes and colours. The
## script's defaults are the hedge's; fence_run.tscn sets a yard fence's
## height, thickness and colour (GreyboxHome's fence_height, FENCE_THICKNESS
## and FENCE_COLOR).
##
## Local space: the wall runs along X, centred on the origin, which is on the
## ground; its thickness is along Z. The mesh and box shape are generated
## from the exports when the scene loads (in the editor too) and rebuilt when
## one changes. Generated nodes are internal and ownerless, so they're never
## saved into the scene.
##
## On the fences layer (8) only, like a yard fence: elves and characters can't
## walk through it, the board thief hops it, and thrown packages (whose
## landing mask leaves out layer 8) fly over it.

@export_range(0.1, 50.0, 0.05) var length := 3.0:
	set(value):
		length = value
		_queue_rebuild()
@export_range(0.05, 5.0, 0.05) var height := 0.9:
	set(value):
		height = value
		_queue_rebuild()
@export_range(0.02, 5.0, 0.01) var thickness := 0.6:
	set(value):
		thickness = value
		_queue_rebuild()
@export var color := Color(0.27, 0.5, 0.3):
	set(value):
		color = value
		_queue_rebuild()

const FENCE_LAYER := 1 << 7  # physics layer 8, named "fences"

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _rebuild_queued := false


func _ready() -> void:
	collision_layer = FENCE_LAYER
	collision_mask = 0
	_rebuild()


## The wall's collision shape (a box), for tests and tools.
func get_shape() -> CollisionShape3D:
	return _shape


func _queue_rebuild() -> void:
	# Exports are set before _ready when the scene loads; _ready builds then.
	if _rebuild_queued or not is_node_ready():
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	for node: Node in [_mesh, _shape]:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()

	var size := Vector3(length, height, thickness)
	var centre := Vector3(0, height * 0.5, 0)

	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	_mesh = MeshInstance3D.new()
	_mesh.name = "Mesh"
	_mesh.mesh = box_mesh
	_mesh.material_override = material
	_mesh.position = centre
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)

	var box := BoxShape3D.new()
	box.size = size
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	_shape.shape = box
	_shape.position = centre
	add_child(_shape, false, Node.INTERNAL_MODE_FRONT)

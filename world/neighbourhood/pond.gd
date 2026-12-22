@tool
class_name Pond
extends StaticBody3D
## A round patch of still water for board layouts, in the creek's colour. The
## fishing spot stands on its bank and a creek can run into it.
##
## Local space: a disc of the given radius centred on the origin, which is on
## the ground; the water surface sits LIFT above it. The mesh and the bank's
## shape are generated from the radius when the scene loads (in the editor
## too) and rebuilt when it changes; generated nodes are internal and
## ownerless, so they're never saved into the scene.
##
## The bank is solid for elves: a cylinder on the fences layer (8) only, like
## a hedge, so they walk round it while packages fly over it and land on the
## water. Beetles and the board thief collide with nothing, so layouts keep
## their routes away from it.
##
## A loose package that comes down in it (its centre within TOUCH_HEIGHT of
## the ground where contains() is true) is drained like one at a creek's end
## (Creek.drain_package): a package goes back to the counter, an open
## box to the ground in front of it, and an unpacked item vanishes. Flying, bouncing and carried ones aren't touched.
## In group "ponds" (not in the editor).

## Radius of the water and its bank, in m.
@export_range(0.2, 20.0, 0.05) var radius := 2.4:
	set(value):
		radius = value
		_queue_rebuild()

## Height of the water surface above the origin, in m (above a creek's, which
## can run into it, and below a bridge's deck).
const LIFT := 0.03
## Height of the bank's collision shape, in m (a hedge's).
const BANK_HEIGHT := 0.9
## A loose package whose centre is no higher than this over the ground, in m,
## has touched down (a big box standing on end rests at just under it).
const TOUCH_HEIGHT := 0.5
const FENCE_LAYER := 1 << 7  # physics layer 8, named "fences"

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _rebuild_queued := false


func _ready() -> void:
	collision_layer = FENCE_LAYER
	collision_mask = 0
	_rebuild()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group(&"ponds")
	# Before the movers, like the creeks.
	process_physics_priority = -1


## True if [param point] (world) is over the water or within [param margin] m
## of it (flat; height ignored).
func contains(point: Vector3, margin := 0.0) -> bool:
	var offset := point - global_position
	return Vector2(offset.x, offset.z).length() <= radius + margin


## Drains every loose package that has come down in the water. A drained one
## has left group "packages" or moved to the counter by the time a creek or
## another pond looks, so it's only returned once.
func _physics_process(_delta: float) -> void:
	var in_arms: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			in_arms.append(elf.carried_package())
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if Creek.is_adrift(package, in_arms) and _has_touched_down(package):
			Creek.drain_package(package)


func _has_touched_down(package: Package) -> bool:
	return contains(package.global_position) \
			and package.global_position.y - global_position.y <= TOUCH_HEIGHT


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

	# A disc: a cylinder from the ground up to the water surface.
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = LIFT
	disc.rings = 0
	var material := StandardMaterial3D.new()
	material.albedo_color = Creek.WATER_COLOR
	# The creek shader's, so the two waters match.
	material.roughness = 0.25
	material.metallic_specular = 0.6
	_mesh = MeshInstance3D.new()
	_mesh.name = "Water"
	_mesh.mesh = disc
	_mesh.material_override = material
	_mesh.position = Vector3(0, LIFT * 0.5, 0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)

	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = BANK_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	_shape.shape = cylinder
	_shape.position = Vector3(0, BANK_HEIGHT * 0.5, 0)
	add_child(_shape, false, Node.INTERNAL_MODE_FRONT)

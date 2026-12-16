@tool
class_name LayoutGate
extends Node3D
## A gate for board layouts: two posts with a gap of width between them, and
## a door across the gap that swings open while an elf is near.
##
## Local space: the gap runs along X, centred on the origin, which is on the
## ground; you walk through it along Z. Lined up with a LayoutWall (which also
## runs along X), a gate between two hedges makes a walk-through gap.
##
## The posts are boxes on the fences layer (8), like the walls. The door has
## no collision: it swings 90° about the left post (towards -Z) over
## swing_time while an elf (group "players") is within open_range (flat) of
## the gate's middle, and back closed otherwise. In the editor it stays
## closed. Generated nodes are internal and ownerless, so they're never saved
## into the scene.

## The clear gap between the posts, in m.
@export_range(0.3, 10.0, 0.05) var width := 1.2:
	set(value):
		width = value
		_queue_rebuild()
## The door opens while an elf is this close (flat) to the gate's middle, in m.
@export_range(0.0, 10.0, 0.05) var open_range := 1.2
## Seconds the door takes to swing fully open or closed.
@export_range(0.01, 5.0, 0.01) var swing_time := 0.25

const FENCE_LAYER := 1 << 7  # physics layer 8, named "fences"
const POST_SIZE := 0.14
const POST_HEIGHT := 1.0
const DOOR_HEIGHT := 0.75
const DOOR_THICKNESS := 0.05
const DOOR_LIFT := 0.08  # gap under the door
const POST_COLOR := Color(0.85, 0.82, 0.74)  # GreyboxHome.FENCE_COLOR
const DOOR_COLOR := Color(0.5, 0.36, 0.28)

var _generated: Node3D
var _hinge: Node3D
var _posts: StaticBody3D
## 0 closed to 1 fully open.
var _open := 0.0
var _rebuild_queued := false


func _ready() -> void:
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())


## How far open the door is: 0 closed to 1 fully open (90°).
func open_amount() -> float:
	return _open


## The posts' body (fences layer), for tests and tools.
func get_posts() -> StaticBody3D:
	return _posts


## The node the door turns on (at the left post), for tests and tools.
func get_hinge() -> Node3D:
	return _hinge


func _physics_process(delta: float) -> void:
	var target := 1.0 if _elf_near() else 0.0
	_open = move_toward(_open, target, delta / maxf(swing_time, 0.001))
	_apply_swing()


## True while an elf is within open_range (flat) of the gate's middle.
func _elf_near() -> bool:
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Node3D
		if elf == null:
			continue
		var offset := elf.global_position - global_position
		if Vector2(offset.x, offset.z).length() <= open_range:
			return true
	return false


func _apply_swing() -> void:
	if _hinge:
		_hinge.rotation.y = -PI * 0.5 * _open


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
	if _generated:
		remove_child(_generated)
		_generated.queue_free()
		_generated = null

	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)

	_posts = StaticBody3D.new()
	_posts.name = "Posts"
	_posts.collision_layer = FENCE_LAYER
	_posts.collision_mask = 0
	_generated.add_child(_posts)
	var size := Vector3(POST_SIZE, POST_HEIGHT, POST_SIZE)
	for sign_x: float in [-1.0, 1.0]:
		var pos := Vector3(sign_x * (width * 0.5 + POST_SIZE * 0.5), POST_HEIGHT * 0.5, 0)
		var part_name := "Post" + ("Left" if sign_x < 0 else "Right")
		_posts.add_child(_box_mesh(part_name, size, POST_COLOR, pos))
		var box := BoxShape3D.new()
		box.size = size
		var cs := CollisionShape3D.new()
		cs.name = part_name
		cs.shape = box
		cs.position = pos
		_posts.add_child(cs)

	# The door hangs from the left post's inner face and spans the gap.
	_hinge = Node3D.new()
	_hinge.name = "Hinge"
	_hinge.position = Vector3(-width * 0.5, 0, 0)
	_generated.add_child(_hinge)
	_hinge.add_child(_box_mesh("Door", Vector3(width, DOOR_HEIGHT, DOOR_THICKNESS), DOOR_COLOR,
			Vector3(width * 0.5, DOOR_LIFT + DOOR_HEIGHT * 0.5, 0)))
	_apply_swing()


func _box_mesh(node_name: String, size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	return mi

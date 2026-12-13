@tool
class_name GreyboxHome
extends Node3D
## A placeholder home built from simple shapes: a box of walls, a prism roof,
## a door with a window either side, a doorstep and a mailbox post.
##
## Local space: the front wall faces +Z and the origin is on the ground in the
## middle of the front wall. Everything is generated from the exports when the
## scene loads (in the editor too) and rebuilt when one changes. Generated
## nodes are internal and ownerless, so they're never saved into the scene.
## The Doorstep marker is a real child, moved to the doorstep's middle on each
## rebuild, for a customer to stand on.
##
## Not in the "homes" group: that belongs to the test ride's delivery code.

@export_group("Size")
@export_range(0.5, 20.0, 0.05) var width := 3.0:
	set(value):
		width = value
		_queue_rebuild()
@export_range(0.5, 20.0, 0.05) var depth := 2.5:
	set(value):
		depth = value
		_queue_rebuild()
@export_range(0.5, 10.0, 0.05) var wall_height := 1.9:
	set(value):
		wall_height = value
		_queue_rebuild()
@export_range(0.1, 10.0, 0.05) var roof_height := 1.1:
	set(value):
		roof_height = value
		_queue_rebuild()

@export_group("Front")
@export_range(0.2, 5.0, 0.05) var door_height := 1.4:
	set(value):
		door_height = value
		_queue_rebuild()
@export_range(0.2, 5.0, 0.05) var door_width := 0.7:
	set(value):
		door_width = value
		_queue_rebuild()
@export_range(0.1, 5.0, 0.05) var doorstep_depth := 0.8:
	set(value):
		doorstep_depth = value
		_queue_rebuild()
## Where the mailbox post stands, from the home's origin (front wall's middle).
@export var mailbox_offset := Vector3(-1.6, 0, 1.8):
	set(value):
		mailbox_offset = value
		_queue_rebuild()

@export_group("Colours")
@export var wall_color := Color(0.93, 0.87, 0.76):
	set(value):
		wall_color = value
		_queue_rebuild()
@export var roof_color := Color(0.72, 0.3, 0.26):
	set(value):
		roof_color = value
		_queue_rebuild()
@export var door_color := Color(0.45, 0.3, 0.22):
	set(value):
		door_color = value
		_queue_rebuild()

const WORLD_LAYER := 1  # physics layer 1, named "world" in Project Settings
const WINDOW_COLOR := Color(0.62, 0.8, 0.9)
const MAILBOX_COLOR := Color(0.75, 0.25, 0.22)
const POST_COLOR := Color(0.5, 0.36, 0.28)
const FACE_DEPTH := 0.05  # door and windows stand this far out of the front wall
const ROOF_OVERHANG := 0.15  # visual only; the roof's collision matches the walls
const STEP_HEIGHT := 0.08
const POST_SIZE := 0.12
const POST_HEIGHT := 1.0
const MAILBOX_SIZE := Vector3(0.3, 0.25, 0.45)

var _generated: Node3D
var _body: StaticBody3D
var _wall_shape: CollisionShape3D
var _mailbox: Node3D
var _rebuild_queued := false


func _ready() -> void:
	_rebuild()


## The walls' collision shape (a box), for tests and tools.
func get_wall_shape() -> CollisionShape3D:
	return _wall_shape


## The mailbox post's root node, at mailbox_offset.
func get_mailbox() -> Node3D:
	return _mailbox


## The marker in the middle of the doorstep, facing out (its -Z along +Z).
func get_doorstep() -> Marker3D:
	return get_node_or_null("Doorstep") as Marker3D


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
		_generated.queue_free()
		_generated = null

	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)

	_body = StaticBody3D.new()
	_body.name = "Body"
	_body.collision_layer = WORLD_LAYER
	_body.collision_mask = 0
	_generated.add_child(_body)

	_add_walls()
	_add_roof()
	_add_front()
	_add_doorstep()
	_add_mailbox()


func _add_walls() -> void:
	var size := Vector3(width, wall_height, depth)
	var centre := Vector3(0, wall_height * 0.5, -depth * 0.5)
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_mesh("Walls", mesh, wall_color, centre)
	var box := BoxShape3D.new()
	box.size = size
	_wall_shape = _add_shape("Walls", box, centre)


func _add_roof() -> void:
	# A PrismMesh's ridge runs along its Z; turned a quarter about Y so the
	# ridge runs along X and the roof slopes to the front and back.
	var mesh := PrismMesh.new()
	mesh.size = Vector3(depth + ROOF_OVERHANG * 2.0, roof_height, width + ROOF_OVERHANG * 2.0)
	var roof := _add_mesh("Roof", mesh, roof_color, Vector3(0, wall_height + roof_height * 0.5, -depth * 0.5))
	roof.rotation.y = PI * 0.5

	var shape := ConvexPolygonShape3D.new()
	var half_w := width * 0.5
	shape.points = PackedVector3Array([
		Vector3(-half_w, wall_height, 0), Vector3(half_w, wall_height, 0),
		Vector3(-half_w, wall_height, -depth), Vector3(half_w, wall_height, -depth),
		Vector3(-half_w, wall_height + roof_height, -depth * 0.5),
		Vector3(half_w, wall_height + roof_height, -depth * 0.5),
	])
	_add_shape("Roof", shape, Vector3.ZERO)


func _add_front() -> void:
	var door_h := minf(door_height, wall_height)
	var door := BoxMesh.new()
	door.size = Vector3(door_width, door_h, FACE_DEPTH * 2.0)
	_add_mesh("Door", door, door_color, Vector3(0, door_h * 0.5, 0))

	# One window centred in the wall either side of the door.
	var half_w := width * 0.5
	var side := maxf(half_w - door_width * 0.5, 0.0)
	var window_size := minf(side * 0.6, minf(wall_height * 0.35, 0.7))
	if window_size <= 0.05:
		return
	var y := minf(door_h * 0.6, wall_height - window_size * 0.5 - 0.1)
	for sign_x: float in [-1.0, 1.0]:
		var window := BoxMesh.new()
		window.size = Vector3(window_size, window_size, FACE_DEPTH * 2.0)
		var x := sign_x * (door_width * 0.5 + side * 0.5)
		_add_mesh("Window" + ("Left" if sign_x < 0 else "Right"), window, WINDOW_COLOR, Vector3(x, y, 0))


func _add_doorstep() -> void:
	# Flat and walkable: a mesh with no collision.
	var step := BoxMesh.new()
	step.size = Vector3(door_width + 0.4, STEP_HEIGHT, doorstep_depth)
	_add_mesh("Step", step, wall_color.darkened(0.25), Vector3(0, STEP_HEIGHT * 0.5, doorstep_depth * 0.5))

	var marker := get_doorstep()
	if marker == null:
		marker = Marker3D.new()
		marker.name = "Doorstep"
		add_child(marker)
	# Facing out: Godot's forward is -Z, so turn it half round to look along +Z.
	marker.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, doorstep_depth * 0.5))


func _add_mailbox() -> void:
	_mailbox = Node3D.new()
	_mailbox.name = "Mailbox"
	_mailbox.position = mailbox_offset
	_generated.add_child(_mailbox)

	var post := BoxMesh.new()
	post.size = Vector3(POST_SIZE, POST_HEIGHT, POST_SIZE)
	var post_mesh := MeshInstance3D.new()
	post_mesh.name = "Post"
	post_mesh.mesh = post
	post_mesh.material_override = _flat_material(POST_COLOR)
	post_mesh.position = Vector3(0, POST_HEIGHT * 0.5, 0)
	_mailbox.add_child(post_mesh)

	var box := BoxMesh.new()
	box.size = MAILBOX_SIZE
	var box_mesh := MeshInstance3D.new()
	box_mesh.name = "Box"
	box_mesh.mesh = box
	box_mesh.material_override = _flat_material(MAILBOX_COLOR)
	box_mesh.position = Vector3(0, POST_HEIGHT + MAILBOX_SIZE.y * 0.5, 0)
	_mailbox.add_child(box_mesh)

	var shape := BoxShape3D.new()
	shape.size = Vector3(POST_SIZE, POST_HEIGHT + MAILBOX_SIZE.y, POST_SIZE)
	_add_shape("Mailbox", shape, mailbox_offset + Vector3(0, shape.size.y * 0.5, 0))


func _add_mesh(node_name: String, mesh: Mesh, color: Color, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _flat_material(color)
	mi.position = pos
	_generated.add_child(mi)
	return mi


func _add_shape(node_name: String, shape: Shape3D, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = node_name
	cs.shape = shape
	cs.position = pos
	_body.add_child(cs)
	return cs


func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat

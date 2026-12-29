@tool
class_name Home
extends Node3D
## A placeholder home built from simple shapes: a box of walls, a prism roof,
## a door with a window either side, a doorstep and (optionally) a mailbox post.
## Its style can swap those looks for a mushroom house (MushroomHouse): the
## collision, zones and spots stay the same.
##
## Local space: the front wall faces +Z and the origin is on the ground in the
## middle of the front wall. Everything is generated from the exports when the
## scene loads (in the editor too) and rebuilt when one changes. Generated
## nodes are internal and ownerless, so they're never saved into the scene.
## The Doorstep marker is a real child, moved to the doorstep's middle on each
## rebuild, for a customer to stand on.

## BLOCK: plain boxes and a gabled roof. MUSHROOM: a round toy house with a
## spotted cap.
enum Style { BLOCK, MUSHROOM }

## What the house looks like. It changes nothing about how it plays.
@export var style := Style.BLOCK:
	set(value):
		style = value
		_queue_rebuild()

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
## Without a yard. With one, the mailbox stands on the fence line beside the
## gate, on the same side as this offset's x.
@export var mailbox_offset := Vector3(-1.6, 0, 1.8):
	set(value):
		mailbox_offset = value
		_queue_rebuild()
## Off: no mailbox post (no mesh, collision or mailbox zone).
@export var has_mailbox := true:
	set(value):
		has_mailbox = value
		_queue_rebuild()
## How far in front of the doorstep's front edge a waiting customer stands
## (m). At 0 they stand on the doorstep's middle. See customer_spot().
@export_range(0.0, 5.0, 0.05) var customer_distance := 0.0
## How far apart (m) those waiting here together stand, side by side. See customer_spot().
@export_range(0.0, 5.0, 0.05) var customer_spacing := 1.1

@export_group("Door")
## How far the front door swings out (degrees), and the seconds it takes to
## open, stays open and takes to shut (open_door()). Mushroom homes only.
@export_range(0.0, 170.0, 1.0) var door_swing := 100.0
@export_range(0.01, 5.0, 0.01) var door_open_time := 0.15
@export_range(0.0, 10.0, 0.05) var door_hold_time := 0.8
@export_range(0.01, 5.0, 0.01) var door_shut_time := 0.25
## Seconds the door takes to slam behind someone going in (let_in()).
@export_range(0.01, 5.0, 0.01) var door_slam_time := 0.08
## How much the slam squashes the house (share of its height), and the seconds it takes to
## go down and come back up. Only the look of it: the collision doesn't change.
@export_range(0.0, 0.6, 0.01) var slam_squash := 0.12
@export_range(0.01, 5.0, 0.01) var slam_squash_time := 0.25

@export_group("Yard")
## A low fence round the front of the lot, with a gate in front of the door.
## It blocks elves and characters (layer 8, "fences") but not packages.
@export var has_yard := true:
	set(value):
		has_yard = value
		_update_yard_group()
		_queue_rebuild()
## How far the fence's front run stands out from the front wall.
@export_range(0.5, 10.0, 0.05) var yard_depth := 2.2:
	set(value):
		yard_depth = value
		_queue_rebuild()
@export_range(0.1, 2.0, 0.05) var fence_height := 0.45:
	set(value):
		fence_height = value
		_queue_rebuild()
## The gap in the fence's front run, centred on the door.
@export_range(0.3, 5.0, 0.05) var gate_width := 1.0:
	set(value):
		gate_width = value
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
const FENCE_LAYER := 1 << 7  # physics layer 8, named "fences"
const FENCE_COLOR := Color(0.85, 0.82, 0.74)
const FENCE_THICKNESS := 0.08
const MAILBOX_GATE_GAP := 0.45  # mailbox post's distance beside the gate's edge
const MAILBOX_ZONE_SIZE := Vector3(0.7, 1.0, 0.8)  # round the box; kept off the gate path
const BROKEN_WINDOW_COLOR := Color(0.1, 0.11, 0.14)
const CRACK_COLOR := Color(1, 1, 1)
## of_customer's fallback: a customer within this (flat, in m) of a home's
## customer spot counts as waiting there.
const CUSTOMER_SPOT_REACH := 1.5

## The customers here, in the order they stand: those waiting, and those going back in until
## they're freed (so check is_instance_valid()). Set by the customer spawner.
var customers: Array[Character] = []
## The first of customers who still wants a package, or with none the first there. Null if
## nobody is. Setting it replaces them all (null: nobody).
var customer: Character:
	get:
		var first: Character = null
		for entry: Variant in customers:
			if not is_instance_valid(entry):
				continue
			if (entry as Character).wants_package():
				return entry
			if first == null:
				first = entry
		return first
	set(value):
		var only: Array[Character] = []
		if is_instance_valid(value):
			only.append(value)
		customers = only

var _generated: Node3D
var _body: StaticBody3D
var _wall_shape: CollisionShape3D
var _mailbox: Node3D
var _fence: StaticBody3D
var _mailbox_zone: DeliveryZone
var _windows: Array[MeshInstance3D] = []
## Each window's middle on the flat front wall, in local space.
var _window_spots: Array[Vector3] = []
var _broken: Array[bool] = [false, false]
var _rebuild_queued := false
## The front door, if it can open (a mushroom home's), else null.
var _door: MeshInstance3D
## How far open the door is: 0 shut to 1 fully open.
var _door_open := 0.0
var _door_opening := false
var _door_hold_left := 0.0
## Seconds until the door is slammed shut behind someone going in (let_in()), or 0.
var _let_in_left := 0.0
## Seconds since the slam started squashing the house: below 0 when it isn't.
var _squash_elapsed := -1.0
## Where each part the squash moves stands without it, only while it's squashed.
var _rests: Dictionary[MeshInstance3D, Transform3D] = {}


## The Home [param character] waits at: the one that has it among its customers,
## or else the nearest home whose customer spot (customer_spot()) is
## within CUSTOMER_SPOT_REACH (flat). Null if neither.
static func of_customer(character: Character) -> Home:
	if character == null or not character.is_inside_tree():
		return null
	var homes := character.get_tree().root.find_children("*", "Home", true, false)
	for node in homes:
		var home := node as Home
		if home and home.customers.has(character):
			return home
	var best: Home = null
	var best_distance := CUSTOMER_SPOT_REACH
	for node in homes:
		var home := node as Home
		if home == null or not home.is_inside_tree():
			continue
		var offset := home.customer_spot().origin - character.global_position
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = home
			best_distance = distance
	return best


func _ready() -> void:
	# Only while the door is moving or open (open_door()), or the house is squashed (let_in()).
	set_physics_process(false)
	_update_yard_group()
	_rebuild()


func _physics_process(delta: float) -> void:
	if _squash_elapsed >= 0.0:
		_squash_elapsed += delta
		if _squash_elapsed >= slam_squash_time:
			_squash_elapsed = -1.0
		_apply_squash()
	if _let_in_left > 0.0:
		_let_in_left -= delta
		# On the last frame that isn't too late: shut by then, not just after.
		if _let_in_left < delta + 0.001:
			_slam()
		elif _let_in_left < door_slam_time:
			_door_open = minf(_door_open, _let_in_left / door_slam_time)
		elif _door:
			_door_open = move_toward(_door_open, 1.0, delta / door_open_time)
	elif _door_opening:
		_door_open = move_toward(_door_open, 1.0, delta / door_open_time)
		_door_opening = _door_open < 1.0
	elif _door_hold_left > 0.0:
		_door_hold_left -= delta
	else:
		_door_open = move_toward(_door_open, 0.0, delta / door_shut_time)
		if _door_open <= 0.0 and _squash_elapsed < 0.0:
			set_physics_process(false)
	_apply_door()


## Swings the front door out, holds it open and shuts it again. While it's
## still open it starts over from where it is. Nothing on a block home, or in
## the editor.
func open_door() -> void:
	if _door == null or Engine.is_editor_hint():
		return
	_let_in_left = 0.0
	_door_opening = true
	_door_hold_left = door_hold_time
	set_physics_process(true)


## Opens the front door for someone going in, holds it, and slams it so that it's shut
## [param seconds] from now. The slam squashes the house a little. If the door is still open
## it carries on from where it is, and open_door() takes over from this. A block home's door
## stays as it is, but the house squashes. Nothing in the editor.
func let_in(seconds: float) -> void:
	if Engine.is_editor_hint():
		return
	_door_opening = false
	_door_hold_left = 0.0
	_let_in_left = maxf(seconds, 0.001)
	set_physics_process(true)


func _slam() -> void:
	_let_in_left = 0.0
	_door_open = 0.0
	_squash_elapsed = 0.0


## How tall the house stands now, as a share of its height: 1 except just after a slam.
func squash_amount() -> float:
	if _squash_elapsed < 0.0:
		return 1.0
	return 1.0 - slam_squash * sin(clampf(_squash_elapsed / slam_squash_time, 0.0, 1.0) * PI)


## The squash, down onto the ground under the middle of the house, in the home's space.
func _squash_transform() -> Transform3D:
	var tall := squash_amount()
	var wide := 1.0 / sqrt(tall)
	var squash := Basis.from_scale(Vector3(wide, tall, wide))
	var middle := Vector3(0, 0, -depth * 0.5)
	return Transform3D(squash, middle - squash * middle)


## Squashes the parts of the house itself: not the collision, mailbox, fence or doorstep.
## The door is _apply_door()'s.
func _apply_squash() -> void:
	if _generated == null:
		return
	if _rests.is_empty():
		for child in _generated.get_children():
			var part := child as MeshInstance3D
			if part and part != _door and part.name != &"Step":
				_rests[part] = part.transform
	var squash := _squash_transform()
	for part in _rests:
		part.transform = squash * _rests[part] if _squash_elapsed >= 0.0 else _rests[part]
	if _squash_elapsed < 0.0:
		_rests.clear()


## How far open the front door is: 0 shut to 1 fully open.
func door_open_amount() -> float:
	return _door_open


## The foot of the front door, in world space: where someone coming out starts.
func door_position() -> Vector3:
	return to_global(Vector3(0, 0, MushroomHouse.door_front(self) if style == Style.MUSHROOM else 0.0))


func _apply_door() -> void:
	if _door:
		var swung := MushroomHouse.door_transform(self, _door_open * door_swing)
		_door.transform = _squash_transform() * swung if _squash_elapsed >= 0.0 else swung


## True when [param point] (world space) is over this home's yard: local x
## within ±width/2 and local z from 0 (the front wall) to yard_depth (the
## front fence), each grown by [param margin] (m). Height is ignored. Always
## false without a yard. Pests read it through SafeZones.
func yard_contains(point: Vector3, margin := 0.0) -> bool:
	if not has_yard:
		return false
	var local := to_local(point)
	return absf(local.x) <= width * 0.5 + margin \
			and local.z >= -margin and local.z <= yard_depth + margin


## In group "yards" while it has a yard, at runtime only (never in the editor,
## per the @tool rule).
func _update_yard_group() -> void:
	if not is_inside_tree() or Engine.is_editor_hint():
		return
	if has_yard:
		add_to_group("yards")
	elif is_in_group("yards"):
		remove_from_group("yards")


## The colour packages addressed to this home take: its roof colour.
func address_color() -> Color:
	return roof_color


## The fence's body (layer 8), or null without a yard.
func get_fence() -> StaticBody3D:
	return _fence


func get_mailbox_zone() -> DeliveryZone:
	return _mailbox_zone


## The front window meshes, left then right (empty if the wall is too small).
func get_windows() -> Array[MeshInstance3D]:
	return _windows


## Each front window's middle on the flat front wall, in world space, left then
## right. The same for every style: a mushroom's panes stand further back.
func get_window_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for spot in _window_spots:
		points.append(to_global(spot))
	return points


## Shows window [param index] (0 left, 1 right) as broken until repaired.
func break_window(index: int) -> void:
	if index < 0 or index >= _broken.size():
		return
	_broken[index] = true
	_apply_window_look(index)


func is_window_broken(index: int) -> bool:
	return index >= 0 and index < _broken.size() and _broken[index]


## Mends every broken window.
func repair_windows() -> void:
	for i in _broken.size():
		_broken[i] = false
		_apply_window_look(i)


## The walls' collision shape (a box), for tests and tools.
func get_wall_shape() -> CollisionShape3D:
	return _wall_shape


## The mailbox post's root node, at mailbox_offset. Null without a mailbox.
func get_mailbox() -> Node3D:
	return _mailbox


## The marker in the middle of the doorstep, facing out (its -Z along +Z).
func get_doorstep() -> Marker3D:
	return get_node_or_null("Doorstep") as Marker3D


## Takes [param character] off customers, and anyone who has been freed. The others keep
## their order.
func remove_customer(character: Character) -> void:
	var left: Array[Character] = []
	for entry: Variant in customers:
		if is_instance_valid(entry) and entry != character:
			left.append(entry)
	customers = left


## Where a waiting customer stands, in world space, on the ground and facing
## out (its -Z along the home's +Z): customer_distance in front of the
## doorstep's front edge, or at 0 the doorstep's middle (the Doorstep marker).
## That's the middle of a row of [param count], customer_spacing apart; this is the place
## of number [param index], from 0 at the home's -X end.
func customer_spot(index := 0, count := 1) -> Transform3D:
	var z := doorstep_depth * 0.5
	if customer_distance > 0.0:
		z = doorstep_depth + customer_distance
	var x := (index - (count - 1) * 0.5) * customer_spacing
	return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0, z))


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
		# Out of the tree now, so the old zones and fence never overlap the new.
		remove_child(_generated)
		_generated.queue_free()
		_generated = null
	_door = null
	_rests.clear()
	_fence = null
	_mailbox = null
	_mailbox_zone = null
	_windows.clear()
	_window_spots.clear()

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
	if style == Style.MUSHROOM:
		_door = MushroomHouse.build(self, _generated)
	_apply_door()
	if has_mailbox:
		_add_mailbox()
	if has_yard:
		_add_fence()
	_add_zones()


func _add_walls() -> void:
	var size := Vector3(width, wall_height, depth)
	var centre := Vector3(0, wall_height * 0.5, -depth * 0.5)
	if style == Style.BLOCK:
		var mesh := BoxMesh.new()
		mesh.size = size
		_add_mesh("Walls", mesh, wall_color, centre)
	var box := BoxShape3D.new()
	box.size = size
	_wall_shape = _add_shape("Walls", box, centre)


func _add_roof() -> void:
	if style == Style.BLOCK:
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
	if style == Style.BLOCK:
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
		var spot := Vector3(x, y, 0)
		var pane := _add_mesh("Window" + ("Left" if sign_x < 0 else "Right"), window, WINDOW_COLOR, spot)
		if style == Style.MUSHROOM:
			pane.transform = MushroomHouse.window_transform(self, spot)
		_windows.append(pane)
		_window_spots.append(spot)
	for i in _windows.size():
		_apply_window_look(i)


## Whole: pale blue. Broken: dark, with white cracks standing out in front.
func _apply_window_look(index: int) -> void:
	if index >= _windows.size():
		return
	var window := _windows[index]
	var cracks := window.get_node_or_null("Cracks")
	if not _broken[index]:
		window.material_override = _flat_material(WINDOW_COLOR)
		if cracks:
			window.remove_child(cracks)
			cracks.queue_free()
		return
	window.material_override = _flat_material(BROKEN_WINDOW_COLOR)
	if cracks:
		return
	cracks = Node3D.new()
	cracks.name = "Cracks"
	window.add_child(cracks)
	var size := (window.mesh as BoxMesh).size.x
	var crack_material := _flat_material(CRACK_COLOR)
	crack_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# A star of thin jagged lines from a point off the middle.
	var origin := Vector3(size * 0.1, -size * 0.05, FACE_DEPTH + 0.005)
	for angle: float in [0.3, 1.4, 2.3, 3.5, 4.4, 5.5]:
		var length := size * (0.3 + 0.1 * sin(angle * 3.0))
		var dir := Vector3(cos(angle), sin(angle), 0)
		var line := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(length, size * 0.04, 0.01)
		line.mesh = mesh
		line.material_override = crack_material
		line.position = origin + dir * length * 0.5
		line.rotation.z = angle
		cracks.add_child(line)


func _add_doorstep() -> void:
	# Flat and walkable: a mesh with no collision.
	if style == Style.BLOCK:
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
	_mailbox.position = _mailbox_position()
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
	_add_shape("Mailbox", shape, _mailbox.position + Vector3(0, shape.size.y * 0.5, 0))


## Where the mailbox post stands: mailbox_offset, or with a yard, on the fence
## line beside the gate. On a narrow home (a cottage) whose front run is
## shorter than that, it stands in the run's middle instead.
func _mailbox_position() -> Vector3:
	if not has_yard:
		return mailbox_offset
	var side := -1.0 if mailbox_offset.x <= 0.0 else 1.0
	var half_w := width * 0.5
	var half_gate := minf(gate_width * 0.5, half_w)
	var x := half_gate + MAILBOX_GATE_GAP
	if x + POST_SIZE * 0.5 > half_w:
		x = (half_gate + half_w) * 0.5
	return Vector3(side * x, 0, yard_depth)


## A low fence on layer 8: a front run at yard_depth with the gate gap in the
## middle, and a side run back to each front corner of the house.
func _add_fence() -> void:
	_fence = StaticBody3D.new()
	_fence.name = "Fence"
	_fence.collision_layer = FENCE_LAYER
	_fence.collision_mask = 0
	_generated.add_child(_fence)

	var half_w := width * 0.5
	var half_gate := minf(gate_width * 0.5, half_w)
	var y := fence_height * 0.5
	# Front runs, from each corner to the gate's edge.
	var run := half_w - half_gate
	if run > 0.01:
		for sign_x: float in [-1.0, 1.0]:
			var x := sign_x * (half_gate + run * 0.5)
			_add_fence_part("Front" + ("Left" if sign_x < 0 else "Right"),
					Vector3(run, fence_height, FENCE_THICKNESS), Vector3(x, y, yard_depth))
	# Side runs, from the front wall to the front run.
	for sign_x: float in [-1.0, 1.0]:
		_add_fence_part("Side" + ("Left" if sign_x < 0 else "Right"),
				Vector3(FENCE_THICKNESS, fence_height, yard_depth),
				Vector3(sign_x * half_w, y, yard_depth * 0.5))


func _add_fence_part(part_name: String, size: Vector3, pos: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = _flat_material(FENCE_COLOR)
	mi.position = pos
	_fence.add_child(mi)
	var box := BoxShape3D.new()
	box.size = size
	var cs := CollisionShape3D.new()
	cs.name = part_name
	cs.shape = box
	cs.position = pos
	_fence.add_child(cs)


## The delivery zone round the mailbox, if there is one (targets layer).
func _add_zones() -> void:
	if _mailbox == null:
		return
	var mailbox_pos := _mailbox.position
	var zone_pos := mailbox_pos + Vector3(0, POST_HEIGHT + MAILBOX_SIZE.y * 0.5, 0)
	if has_yard:
		# Pushed outward if need be, so it never reaches into the gate gap.
		var inner := minf(gate_width * 0.5, width * 0.5) + MAILBOX_ZONE_SIZE.x * 0.5
		zone_pos.x = signf(mailbox_pos.x) * maxf(absf(mailbox_pos.x), inner)
	_mailbox_zone = DeliveryZone.new()
	_mailbox_zone.name = "MailboxZone"
	_mailbox_zone.position = zone_pos
	var box := BoxShape3D.new()
	box.size = MAILBOX_ZONE_SIZE
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = box
	_mailbox_zone.add_child(cs)
	_generated.add_child(_mailbox_zone)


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

@tool
class_name Creek
extends Area3D
## A straight piece of creek for board layouts: a strip of water that flows
## along its local -Z. Pieces are placed and rotated, and chained (overlapping
## a little) for bends. The last piece of a creek that runs off the board sets
## drain.
##
## Local space: the strip runs along Z (length) and is width wide along X,
## centred on the origin, which is on the ground. The water surface sits LIFT
## above it. The mesh is generated from the exports when the scene loads (in
## the editor too) and rebuilt when one changes; generated nodes are internal
## and ownerless, so they're never saved into the scene. A stripe pattern
## (creek.gdshader) scrolls downstream at push_speed.
##
## No collision: it's walkable, and Area3D only as the scene's root (no
## monitoring, no layers). Who's in the water is worked out geometrically
## (contains()), since the board thief and carried packages touch nothing.
##
## Each physics frame (before the movers: process_physics_priority -1), the
## first creek to run handles every creek in group "creeks" at once, so a body
## in overlapping pieces takes the strongest push of one piece, never the sum:
## - Elves (group "players") get Elf.add_push(), unless on a bridge (group
##   "bridges", Bridge.covers()).
## - The board thief (group "board_thieves") gets BoardThief.add_push(), unless
##   on a bridge.
## - Loose packages (group "packages": loose_time() >= 0, not frozen, not in an
##   elf's arms, not on a counter or shelf) drift: their flat velocity is set
##   to the push. Bridges don't stop that; packages float under them.
## - A loose package within DRAIN_RANGE of a drain piece's downstream end is
##   drained: an unpacked item (an item with no box yet) just vanishes (the
##   bins never run out); anything else goes back on the counter
##   (PackageCounter.return_package on the first in group "package_counters":
##   a free slot, or loose in front when it's full). With no counter (older
##   boards), it goes back to the shelf (PackageShelf.return_order on the
##   first in group "package_shelves": it vanishes and its order returns if
##   its customer still waits), or just vanishes with neither.
## In the editor: no groups and no pushing.

## Length of the piece along the flow, in m.
@export_range(0.2, 50.0, 0.05) var length := 4.0:
	set(value):
		length = value
		_queue_rebuild()
## Width of the water, in m.
@export_range(0.2, 20.0, 0.05) var width := 1.6:
	set(value):
		width = value
		_queue_rebuild()
## How fast the water carries elves, the thief and loose packages, in m/s.
@export_range(0.0, 10.0, 0.05) var push_speed := 1.5:
	set(value):
		push_speed = value
		_update_material()
## The creek's last piece: loose boxes reaching its downstream end go back to
## the counter (unpacked items vanish).
@export var drain := false

## Height of the water surface above the origin, in m (above a path strip's).
const LIFT := 0.02
## A loose package this close (m) to a drain piece's downstream end is drained.
const DRAIN_RANGE := 0.3
## Bodies count as in the water between these heights (local y, m).
const MIN_HEIGHT := -0.5
const MAX_HEIGHT := 1.5
const WATER_COLOR := Color(0.25, 0.55, 0.75)
const STRIPE_COLOR := Color(0.62, 0.84, 0.95)
const SHADER := preload("res://world/neighbourhood/creek.gdshader")

## The physics frame the creeks were last handled on (one pass per frame).
static var _handled_frame := -1

var _mesh: MeshInstance3D
var _shape: CollisionShape3D
var _material: ShaderMaterial
var _rebuild_queued := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
	_rebuild()
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	add_to_group(&"creeks")
	process_physics_priority = -1


## The push (world, flat) the water gives anything in it: push_speed along the
## piece's -Z.
func push() -> Vector3:
	var flow := -global_basis.z
	flow.y = 0.0
	if flow.length_squared() < 0.0001:
		return Vector3.ZERO
	return flow.normalized() * push_speed


## True if [param point] (world) is in the water: inside the strip, flat, and
## not far above or below it.
func contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= width * 0.5 and absf(local.z) <= length * 0.5 \
			and local.y >= MIN_HEIGHT and local.y <= MAX_HEIGHT


## True if [param point] (world) is in the water within DRAIN_RANGE of the
## downstream end (whether or not this piece drains).
func at_end(point: Vector3) -> bool:
	return contains(point) and to_local(point).z <= -length * 0.5 + DRAIN_RANGE


func _physics_process(_delta: float) -> void:
	var frame := Engine.get_physics_frames()
	if _handled_frame == frame:
		return
	_handled_frame = frame
	_handle_all(get_tree())


## Pushes everything in every creek (group "creeks") once, each body by the
## strongest piece it's in, and drains loose packages at drain ends.
static func _handle_all(tree: SceneTree) -> void:
	var creeks: Array[Creek] = []
	for node in tree.get_nodes_in_group(&"creeks"):
		var creek := node as Creek
		if creek and creek.is_inside_tree() and not creek.is_queued_for_deletion():
			creeks.append(creek)
	if creeks.is_empty():
		return
	var bridges: Array[Bridge] = []
	for node in tree.get_nodes_in_group(&"bridges"):
		var bridge := node as Bridge
		if bridge and bridge.is_inside_tree():
			bridges.append(bridge)

	var in_arms: Array[Package] = []
	for node in tree.get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf == null:
			continue
		if elf.is_carrying():
			in_arms.append(elf.carried_package())
		var elf_push := _strongest(creeks, elf.global_position)
		if elf_push != Vector3.ZERO and not _on_bridge(bridges, elf.global_position):
			elf.add_push(elf_push)

	for node in tree.get_nodes_in_group(&"board_thieves"):
		var thief := node as BoardThief
		if thief == null:
			continue
		var thief_push := _strongest(creeks, thief.global_position)
		if thief_push != Vector3.ZERO and not _on_bridge(bridges, thief.global_position):
			thief.add_push(thief_push)

	for node in tree.get_nodes_in_group(&"pests"):
		var pest := node as Pest
		if pest == null:
			continue
		var pest_push := _strongest(creeks, pest.global_position)
		if pest_push != Vector3.ZERO and not _on_bridge(bridges, pest.global_position):
			pest.add_push(pest_push)

	var counter: PackageCounter = null
	for node in tree.get_nodes_in_group(&"package_counters"):
		var found := node as PackageCounter
		if found and not found.is_queued_for_deletion():
			counter = found
			break
	var shelved: Array[Package] = []
	var shelf: PackageShelf = null
	for node in tree.get_nodes_in_group(&"package_shelves"):
		var found := node as PackageShelf
		if found == null or found.is_queued_for_deletion():
			continue
		if shelf == null:
			shelf = found
		shelved.append_array(found.packages())
	for node in tree.get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.is_queued_for_deletion() or package.loose_time() < 0.0 \
				or package.freeze or in_arms.has(package) or shelved.has(package):
			continue
		if _drains(creeks, package.global_position):
			if package.item != null and not package.packed:
				package.vanish()
			elif is_instance_valid(counter):
				counter.return_package(package)
			elif is_instance_valid(shelf):
				shelf.return_order(package)
			else:
				package.vanish()
			continue
		var package_push := _strongest(creeks, package.global_position)
		if package_push == Vector3.ZERO:
			continue
		package.linear_velocity = Vector3(package_push.x, package.linear_velocity.y, package_push.z)
		package.sleeping = false


## The strongest push of the pieces containing [param point], or zero.
static func _strongest(creeks: Array[Creek], point: Vector3) -> Vector3:
	var best := Vector3.ZERO
	for creek in creeks:
		if creek.contains(point):
			var p := creek.push()
			if p.length_squared() > best.length_squared():
				best = p
	return best


static func _drains(creeks: Array[Creek], point: Vector3) -> bool:
	for creek in creeks:
		if creek.drain and creek.at_end(point):
			return true
	return false


static func _on_bridge(bridges: Array[Bridge], point: Vector3) -> bool:
	for bridge in bridges:
		if bridge.covers(point):
			return true
	return false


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

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_update_material()
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, length)
	plane.center_offset = Vector3(0, LIFT, 0)
	_mesh = MeshInstance3D.new()
	_mesh.name = "Water"
	_mesh.mesh = plane
	_mesh.material_override = _material
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_mesh, false, Node.INTERNAL_MODE_FRONT)

	# A shape only so the Area3D isn't flagged as shapeless; it's on no layer.
	var box := BoxShape3D.new()
	box.size = Vector3(width, MAX_HEIGHT, length)
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	_shape.shape = box
	_shape.position = Vector3(0, MAX_HEIGHT * 0.5, 0)
	add_child(_shape, false, Node.INTERNAL_MODE_FRONT)


func _update_material() -> void:
	if _material == null:
		return
	_material.set_shader_parameter(&"water_color", WATER_COLOR)
	_material.set_shader_parameter(&"stripe_color", STRIPE_COLOR)
	_material.set_shader_parameter(&"flow_speed", push_speed)

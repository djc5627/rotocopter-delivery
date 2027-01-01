class_name Thief
extends Hazard
## The raider: the thief on the greybox board, the one troublemaker that gets
## into the post office. It pops out of the trees at the board's edge, walks in and steals a package, then runs off the way it came
## with the real package held over its head, so its house colour
## shows whose it is.
##
## start() sends it in: edge to gate, then to the nearest package it can take
## (see stealable(): a packed box on a PackageCounter inside the steal area;
## never an unpacked item, nor anything in a bin or on a packing table). It
## leaves loose packages to the pests.
## Within grab_range of where it stands to take it, it rummages for grab_time
## and has it. If its target is taken or vanishes first, it picks again at
## once. With nothing left (and nothing in its hands) it lurks by the nearest
## PackageCounter (group "package_counters"): it walks to a lurk point just
## past the end of the counter's slots, on the end nearer it
## (lurk_side_offset past the last slot, shelf_stand_off in front, so never in
## front of a slot) and waits there facing it. The moment
## something is stealable it goes for it; after lurk_time there with nothing,
## or at once with no counter, it leaves empty-handed.
## Back at the edge it's freed, along with the package it took. An addressed
## package's customer gives up at once (counted as missed); a box with no
## address (Package.address null, as every counter box) loses no customer: its
## cost is packing it again.
##
## knock_down() (an empty-handed elf's whack, see Elf.knock; or a thrown
## package, which passes by_throw true) tips it over,
## once, lurking or not: the package it was carrying drops loose, it lies there
## for down_time, then runs off empty-handed and can't be hit or steal again.
## knocked_down says which it was (Deliveries scores a throw as
## "thief_bonk", an elf's knock-over as "thief"). show_gold_sack() is for a day when
## knocking it over is a side job (SideJobs).
##
## Frozen (Hazard.freeze_left) it stops in the middle of whatever it was doing. It can still be
## knocked over and drops its package, but lies there until the freeze is over, and then for the
## rest of down_time.
##
## It moves in straight lines by setting global_position (no collisions, flat,
## at the edge's height), steering sideways round Characters and hopping over
## yard fences. Elves walk through it; packages hit its BonkZone. It wades
## across a Creek, which pushes it along (add_push) as it goes, with no
## pathfinding: it keeps heading for where it was going.
##
## A package it carries is frozen, touches nothing, is out of group "packages"
## and has its physics processing off, so it doesn't age away; its lifetime
## and address are left alone.

## Emitted when it reaches the edge with a package (already being freed).
## (knocked_down, after its package has dropped, and gone, with or without a
## package, are Hazard's.)
signal escaped(position: Vector3)

## Speed it walks in at, in m/s.
@export_range(0.0, 20.0, 0.1) var walk_speed := 2.2
## Speed it runs off at, in m/s.
@export_range(0.0, 20.0, 0.1) var flee_speed := 2.8

@export_group("Stealing")
## How close (flat, in m) it must be to where it stands to take a package.
@export_range(0.05, 5.0, 0.05) var grab_range := 0.5
## Seconds it rummages before it has the package.
@export_range(0.0, 10.0, 0.1) var grab_time := 1.0
## How far out from a counter slot it stands, along the counter's +Z, in m.
@export_range(0.0, 3.0, 0.05) var shelf_stand_off := 0.7

@export_group("Lurking")
## Seconds it waits at the counter with nothing to steal before it leaves.
@export_range(0.0, 120.0, 0.5) var lurk_time := 15.0
## How far past the counter's last slot (along the counter) it lurks, in m.
@export_range(0.0, 5.0, 0.05) var lurk_side_offset := 0.8

@export_group("Getting round things")
## Height of the hop over a fence, in m.
@export_range(0.0, 3.0, 0.05) var hop_height := 0.6
## Seconds the hop takes.
@export_range(0.05, 3.0, 0.05) var hop_time := 0.5

@export_group("Look")
## How far the Visual starts sunk into the ground as it pops out, in m.
@export_range(0.0, 3.0, 0.05) var hide_depth := 1.45
## How fast it rises as it pops out, in m/s.
@export_range(0.1, 20.0, 0.1) var pop_speed := 4.0
## How far it rocks side to side while rummaging, in degrees.
@export_range(0.0, 45.0, 0.5) var rummage_degrees := 8.0
## Rocks per second while rummaging.
@export_range(0.0, 20.0, 0.1) var rummage_rate := 4.0
## How far it's lifted while it lies knocked over, in m, so it isn't half in the
## ground.
@export_range(0.0, 1.0, 0.01) var down_lift := 0.42
@export_group("")

enum State {
	WAITING,   ## Not started yet: hidden.
	ENTERING,  ## Walking from the edge to the gate.
	SEEKING,   ## Walking to the package it's after.
	TAKING,    ## Rummaging for it.
	LURKING,   ## Nothing to steal: waiting by the counter for something.
	FLEEING,   ## Running to the gate, then the edge.
	DOWN,      ## Knocked over, lying there.
	GONE,      ## At the edge, about to be freed.
}

var _state := State.WAITING
var _edge := Vector3.ZERO
var _gate := Vector3.ZERO
var _steal_area := Rect2()
## The points still to run to while fleeing, next one first.
var _way_out: Array[Vector3] = []
## The package it's after (may have been freed: check with _can_take).
var _target: Package
## The package over its head (may have been freed: use carried_package()).
var _carried: Package
## Seconds of rummaging so far.
var _rummaged := 0.0
## True from the moment it's knocked over: it can't be hit again.
var _knocked := false
## While down: the axis (in its own space) it tips over about, and seconds
## since the hit.
var _fall_axis := Vector3.RIGHT
var _down_elapsed := 0.0
## While lurking: where it waits (world), the counter it waits by,
## whether it has got there yet, and seconds waited there.
var _lurk_point := Vector3.ZERO
var _lurk_counter: PackageCounter
var _lurk_arrived := false
var _lurked := 0.0

## What's laid over it while it's frozen, made the first time.
var _ice: StandardMaterial3D

@onready var _visual: Node3D = $Visual
@onready var _held: Node3D = $Visual/HeldPackage
@onready var _bonk_zone: Area3D = $BonkZone


## The board thief a collider belongs to (its body or its BonkZone), or null
## for anything else (a pest too).
static func from_collider(collider: Object) -> Thief:
	return Hazard.from_collider(collider) as Thief


## Every package a thief may take inside [param area] (world x by z): the
## sealed packages on a PackageCounter (group "package_counters"). Not a
## pile of items, nor anything lying loose, in an elf's arms
## or in the air. Items in a bin or on a packing table are never seen.
static func stealable(tree: SceneTree, area: Rect2) -> Array[Package]:
	var result: Array[Package] = []
	for node in tree.get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter == null or counter.is_queued_for_deletion():
			continue
		for package in counter.packages():
			if package and package.is_sealed() and _is_inside(package, area):
				result.append(package)
	return result


static func _is_inside(package: Package, area: Rect2) -> bool:
	return not package.is_queued_for_deletion() \
			and area.has_point(Vector2(package.global_position.x, package.global_position.z))


func _ready() -> void:
	add_to_group(&"thieves")
	visible = _state != State.WAITING
	_show_held(false)


## Sends it in from [param edge] (world, in the trees) through [param gate]
## (world, inside) to steal from [param steal_area] (world, x by z). Call once,
## after adding it to the tree.
func start(edge: Vector3, gate: Vector3, steal_area: Rect2) -> void:
	_edge = edge
	_gate = gate
	_steal_area = steal_area
	_state = State.ENTERING
	visible = true
	global_position = edge
	var inward := _flat(gate - edge)
	if not inward.is_zero_approx():
		global_rotation = Vector3(0.0, atan2(-inward.x, -inward.z), 0.0)
	_sunk = hide_depth
	_update_visual(0.0)


## True while it can be knocked over: from start() until it's hit or gone.
func is_active() -> bool:
	return _is_out() and not _knocked


## True from start() until it's gone, knocked over or not.
func _is_out() -> bool:
	return _state != State.WAITING and _state != State.GONE


## The state it's in.
func state() -> State:
	return _state


## The stolen package over its head, or null (also once that package has been
## freed or is vanishing).
func carried_package() -> Package:
	if not is_instance_valid(_carried) or _carried.is_queued_for_deletion() or _carried.is_spent():
		return null
	return _carried


## Turns the sack on its back to gold, or back to burlap with [param on] false.
func show_gold_sack(on := true) -> void:
	($Visual/Body as RaiderModel).gold_sack = on


## Knocks it over, tipping towards [param direction] (world; flattened). What
## it was carrying drops loose, and after down_time it runs off the way it
## came. [param by_throw] is true when a thrown package hit it (passed on by
## knocked_down). False, and nothing happens, if it isn't active (see
## is_active()).
func knock_down(direction: Vector3, by_throw := false) -> bool:
	if not is_active():
		return false
	Sfx.play(&"whack")
	_knocked = true
	# Deferred: this may be called while the physics server is busy.
	_bonk_zone.set_deferred(&"collision_layer", 0)
	drop_carried()
	_target = null
	match _state:
		State.ENTERING:
			# It hasn't got to the gate yet: straight back, not in first.
			_way_out = [_edge]
		State.SEEKING, State.TAKING, State.LURKING:
			_way_out = [_gate, _edge]
		# Already fleeing: it carries on with what's left of its way out.
	_state = State.DOWN
	_down_elapsed = 0.0
	var away := _flat(global_basis.inverse() * _flat(direction))
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	_fall_axis = Vector3.UP.cross(away)
	knocked_down.emit(global_position, by_throw)
	return true


## Lets go of the package over its head: it drops loose into the world from
## where it is, still addressed, back in group "packages" and ageing from now.
## Returns it, or null if it wasn't carrying one.
func drop_carried() -> Package:
	var package := carried_package()
	_carried = null
	_show_held(false)
	if package == null:
		return null
	package.reparent(get_parent())
	var mesh := package.get_node_or_null(^"Mesh") as Node3D
	if mesh:
		mesh.transform = Transform3D.IDENTITY
	package.add_to_group(&"packages")
	package.set_physics_process(true)
	package.release()
	# Straight down, without the running speed it had over the thief's head.
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	return package


func _physics_process(delta: float) -> void:
	if is_frozen():
		if _state == State.DOWN:
			# It falls, and that's all.
			_down_elapsed = minf(_down_elapsed + delta, maxf(_down_elapsed, fall_time))
		if _is_out():
			_update_visual(delta if _state == State.DOWN else 0.0)
		_push = Vector3.ZERO
		return
	match _state:
		State.ENTERING:
			if _move_to(_gate, walk_speed, delta):
				_seek()
		State.SEEKING:
			_update_seeking(delta)
		State.TAKING:
			_update_taking(delta)
		State.LURKING:
			_update_lurking(delta)
		State.FLEEING:
			_update_fleeing(delta)
		State.DOWN:
			_down_elapsed += delta
			if _down_elapsed >= down_time:
				_state = State.FLEEING
	if _is_out():
		_apply_push(delta)
		_update_visual(delta)
	_push = Vector3.ZERO


## Ice blue all over, or not any more. Not what it's carrying.
func _freeze_changed() -> void:
	if _ice == null:
		_ice = StandardMaterial3D.new()
		_ice.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ice.albedo_color = Color(ice_color, ice_strength)
	for model in find_children("*", "RaiderModel", true, false):
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			mesh.material_overlay = _ice if is_frozen() else null


## Goes after the nearest package it can take, or lurks by the counter if
## there's none (leaves if there's no counter either).
func _seek() -> void:
	_target = null
	_rummaged = 0.0
	var best := INF
	for package in stealable(get_tree(), _steal_area):
		var distance := _flat(package.global_position - global_position).length()
		if distance < best:
			best = distance
			_target = package
	if _target == null:
		if _state != State.LURKING:
			_start_lurking()
		return
	_state = State.SEEKING


func _update_seeking(delta: float) -> void:
	if not _can_take(_target):
		_seek()
		if _state != State.SEEKING:
			return
	var stand := _stand_point(_target)
	if _flat(stand - global_position).length() > grab_range:
		_move_to(stand, walk_speed, delta)
		return
	_rummaged = 0.0
	_state = State.TAKING


func _update_taking(delta: float) -> void:
	if not _can_take(_target):
		_seek()
		return
	_face(_target.global_position - global_position, delta)
	_rummaged += delta
	if _rummaged >= grab_time:
		_take(_target)


## Heads for the lurk point by the nearest counter, or leaves if
## there's none.
func _start_lurking() -> void:
	_lurk_counter = _nearest_counter()
	if _lurk_counter == null:
		_flee()
		return
	_state = State.LURKING
	_lurk_point = _lurk_point_by(_lurk_counter)
	_lurk_arrived = false
	_lurked = 0.0


func _update_lurking(delta: float) -> void:
	_seek()
	if _state != State.LURKING:
		return
	if not _lurk_arrived:
		if not _move_to(_lurk_point, walk_speed, delta):
			return
		_lurk_arrived = true
		return
	if is_instance_valid(_lurk_counter):
		_face(-_flat(_lurk_counter.global_basis.z), delta)
	_lurked += delta
	if _lurked >= lurk_time:
		_flee()


## The PackageCounter (group "package_counters") nearest it, flat, or null.
func _nearest_counter() -> PackageCounter:
	var best: PackageCounter = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter == null or counter.is_queued_for_deletion():
			continue
		var distance := _flat(counter.global_position - global_position).length()
		if distance < best_distance:
			best = counter
			best_distance = distance
	return best


## Where it lurks by [param spot] (a PackageCounter; world): lurk_side_offset
## past its last slot along its length, on the end nearer the thief, and
## shelf_stand_off out in front.
func _lurk_point_by(spot: PackageCounter) -> Vector3:
	var slot_count := spot.slot_count
	var slot_spacing := spot.slot_spacing
	var side := 1.0 if spot.to_local(global_position).x >= 0.0 else -1.0
	var x := side * ((slot_count - 1) * 0.5 * slot_spacing + lurk_side_offset)
	var point := spot.to_global(Vector3(x, 0.0, 0.0))
	return point + _flat(spot.global_basis.z).normalized() * shelf_stand_off


## True while [param package] (untyped: it may have been freed) can still be
## stolen.
func _can_take(package: Variant) -> bool:
	return is_instance_valid(package) \
			and stealable(get_tree(), _steal_area).has(package)


## Where it stands to take [param package]: shelf_stand_off in front of its
## counter slot, or right at it if it's on no counter.
func _stand_point(package: Package) -> Vector3:
	var counter := _counter_of(package)
	if counter:
		return package.global_position + _flat(counter.global_basis.z).normalized() * shelf_stand_off
	return package.global_position


## The counter [param package] is on, or null.
func _counter_of(package: Package) -> PackageCounter:
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter and counter.packages().has(package):
			return counter
	return null


## Puts [param package] over its head and runs off with it.
func _take(package: Package) -> void:
	var counter := _counter_of(package)
	if counter:
		counter.take(package)
	_target = null
	_carried = package
	package.remove_from_group(&"packages")
	package.freeze = true
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	package.collision_layer = 0
	package.collision_mask = 0
	# Paused, so it doesn't age away over the thief's head.
	package.set_physics_process(false)
	package.reparent(_held, false)
	# Its bottom rests where an item's would.
	package.transform = Transform3D(Basis.IDENTITY,
			Vector3.UP * (package.body_size().y - Package.ITEM_SIZE.y) * 0.5)
	# It may have started shrinking away at the end of its lifetime.
	var mesh := package.get_node_or_null(^"Mesh") as Node3D
	if mesh:
		mesh.scale = Vector3.ONE
	Sfx.play(&"thief_grab")
	_flee()


## Runs off the way it came: to the gate, then the edge.
func _flee() -> void:
	_state = State.FLEEING
	_way_out = [_gate, _edge]


func _update_fleeing(delta: float) -> void:
	if _move_to(_way_out[0], flee_speed, delta):
		_way_out.pop_front()
		if _way_out.is_empty():
			_leave()


## At the edge: gone for good, with the package it's carrying. An addressed
## package's customer (CustomerSpawner.lose_customer, on every spawner in group
## "customer_spawners") gives up at once; a box with no address loses no one.
func _leave() -> void:
	_state = State.GONE
	visible = false
	var package := carried_package()
	_carried = null
	if package:
		# Untyped: the home may have been freed.
		var address: Variant = package.address
		package.queue_free()
		if is_instance_valid(address):
			for node in get_tree().get_nodes_in_group(&"customer_spawners"):
				var spawner := node as CustomerSpawner
				if spawner:
					spawner.lose_customer(address as Home)
		escaped.emit(global_position)
	gone.emit()
	queue_free()


## Its hop over a fence takes hop_time (see Hazard._hop_if_fenced).
func _hop_duration() -> float:
	return hop_time


## Rises out of the ground, hops, rocks while rummaging, tips over while down,
## and shows the hands up only while there's a package in them.
func _update_visual(delta: float) -> void:
	_visual.position.y = _rise_and_hop(delta, pop_speed, hop_height)
	_visual.position.x = _thaw_offset() if _state != State.DOWN else 0.0
	if _state == State.DOWN:
		var tipped := _tipped(_down_elapsed)
		_visual.basis = Basis(_fall_axis, PI * 0.5 * tipped)
		_visual.position.y += down_lift * tipped
	else:
		_visual.rotation = Vector3(0.0, 0.0, deg_to_rad(rummage_degrees) * sin(TAU * rummage_rate * _rummaged) \
				if _state == State.TAKING else 0.0)
	_show_held(carried_package() != null)


## Shows its hands up holding a package, or down at its sides.
func _show_held(on: bool) -> void:
	_held.visible = on
	_visual.get_node(^"HandLeft").visible = not on
	_visual.get_node(^"HandRight").visible = not on

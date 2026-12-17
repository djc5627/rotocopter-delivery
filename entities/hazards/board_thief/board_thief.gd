class_name BoardThief
extends CharacterBody3D
## The raider: the thief on the greybox board, the one troublemaker that gets
## into the post office. It pops out of the trees at the board's edge
## ("Hehe!"), walks in and steals a package, then runs off the way it came
## with the real package held over its head ("Mine!"), so its house colour
## shows whose it is. Looks like the cart game's Thief but shares none of its
## logic.
##
## start() sends it in: edge to gate, then to the nearest package it can take
## (see stealable(): a packed box on a PackageCounter, one on a PackageShelf or
## in a parked Handcart inside the steal area; never an unpacked item, nor
## anything in a bin or on a packing table). It leaves loose packages to the
## pests, unless takes_loose is on (old layouts and tests): then one lying
## loose for loose_delay counts too.
## Within grab_range of where it stands to take it, it rummages for grab_time
## and has it. If its target is taken or vanishes first, or its cart is
## grabbed, it picks again at once. With nothing left (and nothing in its
## hands) it lurks by the nearest PackageCounter (group "package_counters"),
## or, with no counter, the nearest PackageShelf (group "package_shelves"): it
## walks to a lurk point just past the end of the counter's (or shelf's)
## slots, on the end nearer it (lurk_side_offset past the last slot,
## shelf_stand_off in front, so never in front of a slot), shouts "Hmm…" there
## and waits facing it. The moment something is stealable it goes for it;
## after lurk_time there with nothing, or at once with neither, it leaves
## empty-handed ("Drat!").
## Back at the edge it's freed, along with the package it took. An addressed
## package's customer gives up at once (counted as missed); a box with no
## address (Package.address null, as every counter box) loses no customer: its
## cost is packing it again. If an addressed package's customer gives up
## first, PackageShelf takes the package out of its hands.
##
## knock_down() (an elf walking into it while facing it, carrying or not, see
## Elf.knock; or a thrown package, which passes by_throw true) tips it over,
## once, lurking or not: the package it was carrying drops loose, it lies there
## for down_time, then runs off empty-handed and can't be hit or steal again.
## knocked_down says which it was (BoardDeliveries scores a throw as
## "thief_bonk", an elf's knock-over as "thief").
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
##
## board_thief.tscn inherits thief.tscn, and Godot carries the old script's
## values over to exports of the same name: one whose default differs from
## Thief's must be set in board_thief.tscn, or Thief's default wins.

## Emitted when it's knocked over (at its feet), after its package has dropped.
## [param by_throw] is true if a thrown package did it, false for an elf.
signal knocked_down(position: Vector3, by_throw: bool)
## Emitted when it reaches the edge with a package (already being freed).
signal escaped(position: Vector3)
## Emitted just before it's freed, with or without a package.
signal gone

## Speed it walks in at, in m/s.
@export_range(0.0, 20.0, 0.1) var walk_speed := 2.2
## Speed it runs off at, in m/s.
@export_range(0.0, 20.0, 0.1) var flee_speed := 2.8
## How quickly it turns to face where it's going (higher is snappier).
@export_range(0.1, 40.0, 0.1) var turn_rate := 12.0

@export_group("Stealing")
## Also steal packages lying loose (for loose_delay). Off for the raider, which
## only raids the counter; on for old tests.
@export var takes_loose := false
## Seconds a package must have lain loose on the ground before it's stolen.
@export_range(0.0, 30.0, 0.1) var loose_delay := 1.0
## How close (flat, in m) it must be to where it stands to take a package.
@export_range(0.05, 5.0, 0.05) var grab_range := 0.5
## Seconds it rummages before it has the package.
@export_range(0.0, 10.0, 0.1) var grab_time := 1.0
## How far out from a counter or shelf slot it stands, along its +Z, in m.
@export_range(0.0, 3.0, 0.05) var shelf_stand_off := 0.7

@export_group("Lurking")
## Seconds it waits at the counter with nothing to steal before it leaves.
@export_range(0.0, 120.0, 0.5) var lurk_time := 15.0
## How far past the counter's last slot (along the counter) it lurks, in m.
@export_range(0.0, 5.0, 0.05) var lurk_side_offset := 0.8

@export_group("Knocked over")
## Seconds it's down for, from the hit until it's up and running off.
@export_range(0.0, 10.0, 0.05) var down_time := 4.0
## Seconds it takes to tip over, and to get back up at the end of down_time.
@export_range(0.01, 2.0, 0.01) var fall_time := 0.2

@export_group("Getting round things")
## Distance (flat, in m) within which it steers round a Character ahead.
@export_range(0.0, 5.0, 0.05) var avoid_range := 1.0
## How hard it steers sideways, as a share of its forward speed.
@export_range(0.0, 10.0, 0.1) var avoid_strength := 2.0
## How far ahead it looks for a fence to hop, in m.
@export_range(0.0, 3.0, 0.05) var hop_look_ahead := 0.6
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
## Size of the shout text.
@export_range(8, 512) var shout_font_size := 110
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

const SHOUT_COLOR := Color(0.85, 0.6, 1.0)
## Physics layer 8, named "fences".
const FENCES_LAYER := 1 << 7
## Height the fence ray is cast at, in m: below a yard fence's top.
const FENCE_RAY_HEIGHT := 0.25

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
## How far the Visual is still sunk into the ground, in m.
var _sunk := 0.0
## Seconds left of the current hop over a fence (0 when not hopping).
var _hop_left := 0.0
## True from the moment it's knocked over: it can't be hit again.
var _knocked := false
## While down: the axis (in its own space) it tips over about, and seconds
## since the hit.
var _fall_axis := Vector3.RIGHT
var _down_elapsed := 0.0
## While lurking: where it waits (world), the counter or shelf it waits by,
## whether it has got there yet, and seconds waited there.
var _lurk_point := Vector3.ZERO
var _lurk_shelf: Node3D
var _lurk_arrived := false
var _lurked := 0.0
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO

@onready var _visual: Node3D = $Visual
@onready var _held: Node3D = $Visual/HeldPackage
@onready var _bonk_zone: Area3D = $BonkZone


## The board thief a collider belongs to (its body or its BonkZone), or null
## for anything else.
static func from_collider(collider: Object) -> BoardThief:
	if collider is BoardThief:
		return collider
	if collider is Area3D:
		return (collider as Area3D).get_parent() as BoardThief
	return null


## Every package a thief may take inside [param area] (world x by z): those on
## a counter or a shelf, those in a parked handcart (group "handcarts"; not one
## being pushed), and, only when [param min_loose] isn't negative, those that
## have lain loose for at least [param min_loose] seconds. Not an unpacked item (is_unpacked()), nor one in an elf's arms, in
## the air, or that a customer has claimed or been given
## (Package.loose_time() is negative for those). Items in a bin or on a packing
## table are out of group "packages", so never seen.
static func stealable(tree: SceneTree, area: Rect2, min_loose: float) -> Array[Package]:
	var result: Array[Package] = []
	for node in tree.get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter == null or counter.is_queued_for_deletion():
			continue
		for package in counter.packages():
			if package and not is_unpacked(package) and _is_inside(package, area):
				result.append(package)
	for node in tree.get_nodes_in_group(&"package_shelves"):
		var shelf := node as PackageShelf
		if shelf == null:
			continue
		for package in shelf.packages():
			if package and _is_inside(package, area):
				result.append(package)
	for node in tree.get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart == null or cart.is_queued_for_deletion() or not cart.is_parked():
			continue
		for package in cart.packages():
			if package and _is_inside(package, area):
				result.append(package)
	if min_loose < 0.0:
		return result
	# A package in an elf's arms keeps the loose_time it had when picked up.
	var in_arms: Array[Package] = []
	for node in tree.get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			in_arms.append(elf.carried_package())
	for node in tree.get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.loose_time() < min_loose or in_arms.has(package) \
				or is_unpacked(package):
			continue
		if _is_inside(package, area):
			result.append(package)
	return result


## The min_loose it passes to stealable(): loose_delay, or -1 (no loose
## packages) unless takes_loose.
func _loose_min() -> float:
	return loose_delay if takes_loose else -1.0


## True for an unpacked item (an item, no box yet): the thief never takes one.
static func is_unpacked(package: Package) -> bool:
	return package.item != null and not package.packed


static func _is_inside(package: Package, area: Rect2) -> bool:
	return not package.is_queued_for_deletion() \
			and area.has_point(Vector2(package.global_position.x, package.global_position.z))


func _ready() -> void:
	add_to_group(&"board_thieves")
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
	_shout("Hehe!")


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


## Knocks it over, tipping towards [param direction] (world; flattened). What
## it was carrying drops loose, and after down_time it runs off the way it
## came. [param by_throw] is true when a thrown package hit it (passed on by
## knocked_down). False, and nothing happens, if it isn't active (see
## is_active()).
func knock_down(direction: Vector3, by_throw := false) -> bool:
	if not is_active():
		return false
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
		global_position += _push * delta
		_update_visual(delta)
	_push = Vector3.ZERO


## Pushes it by [param push] (world, flat, m/s) on top of its own moving, for
## this physics frame only (a Creek calls it each frame it's wading). Of
## several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


## Goes after the nearest package it can take, or lurks by the counter (or
## shelf) if there's none (leaves if there's neither).
func _seek() -> void:
	_target = null
	_rummaged = 0.0
	var best := INF
	for package in stealable(get_tree(), _steal_area, _loose_min()):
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


## Heads for the lurk point by the nearest counter (or, with no counter, the
## nearest shelf), or leaves ("Drat!") if there's neither.
func _start_lurking() -> void:
	_lurk_shelf = _nearest_lurk_spot()
	if _lurk_shelf == null:
		_shout("Drat!")
		_flee()
		return
	_state = State.LURKING
	_lurk_point = _lurk_point_by(_lurk_shelf)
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
		_shout("Hmm…")
		return
	if is_instance_valid(_lurk_shelf):
		_face(-_flat(_lurk_shelf.global_basis.z), delta)
	_lurked += delta
	if _lurked >= lurk_time:
		_shout("Drat!")
		_flee()


## The counter (group "package_counters") nearest it, flat; with no counter,
## the nearest shelf (group "package_shelves"); or null.
func _nearest_lurk_spot() -> Node3D:
	var counter := _nearest_in_group(&"package_counters")
	return counter if counter else _nearest_in_group(&"package_shelves")


## The PackageCounter or PackageShelf in [param group] nearest it, flat, or null.
func _nearest_in_group(group: StringName) -> Node3D:
	var best: Node3D = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(group):
		var spot := node as Node3D
		if not (spot is PackageCounter or spot is PackageShelf) or spot.is_queued_for_deletion():
			continue
		var distance := _flat(spot.global_position - global_position).length()
		if distance < best_distance:
			best = spot
			best_distance = distance
	return best


## Where it lurks by [param spot] (a PackageCounter or PackageShelf; world):
## lurk_side_offset past its last slot along its length, on the end nearer the
## thief, and shelf_stand_off out in front.
func _lurk_point_by(spot: Node3D) -> Vector3:
	var slot_count: int = spot.slot_count
	var slot_spacing: float = spot.slot_spacing
	var side := 1.0 if spot.to_local(global_position).x >= 0.0 else -1.0
	var x := side * ((slot_count - 1) * 0.5 * slot_spacing + lurk_side_offset)
	var point := spot.to_global(Vector3(x, 0.0, 0.0))
	return point + _flat(spot.global_basis.z).normalized() * shelf_stand_off


## True while [param package] (untyped: it may have been freed) can still be
## stolen.
func _can_take(package: Variant) -> bool:
	return is_instance_valid(package) \
			and stealable(get_tree(), _steal_area, _loose_min()).has(package)


## Where it stands to take [param package]: in front of its counter or shelf
## slot, shelf_stand_off out from its cart slot on that slot's side (outward
## from the bed centre through the slot), or right at it on the ground.
func _stand_point(package: Package) -> Vector3:
	var counter := _counter_of(package)
	if counter:
		return package.global_position + _flat(counter.global_basis.z).normalized() * shelf_stand_off
	var shelf := _shelf_of(package)
	if shelf:
		return package.global_position + _flat(shelf.global_basis.z).normalized() * shelf_stand_off
	var cart := _cart_of(package)
	if cart:
		var outward := _flat(package.global_position - cart.bed_center())
		if outward.length_squared() < 0.0001:
			outward = _flat(cart.global_basis.z)
		return package.global_position + outward.normalized() * shelf_stand_off
	return package.global_position


## The counter [param package] is on, or null.
func _counter_of(package: Package) -> PackageCounter:
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var counter := node as PackageCounter
		if counter and counter.packages().has(package):
			return counter
	return null


## The shelf [param package] is on, or null.
func _shelf_of(package: Package) -> PackageShelf:
	for node in get_tree().get_nodes_in_group(&"package_shelves"):
		var shelf := node as PackageShelf
		if shelf and shelf.packages().has(package):
			return shelf
	return null


## The handcart (group "handcarts") [param package] is in, or null.
func _cart_of(package: Package) -> Handcart:
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart and cart.packages().has(package):
			return cart
	return null


## Puts [param package] over its head and runs off with it.
func _take(package: Package) -> void:
	var counter := _counter_of(package)
	var shelf := _shelf_of(package)
	if counter:
		counter.take(package)
	elif shelf:
		shelf.take(package)
	else:
		var cart := _cart_of(package)
		if cart:
			cart.take(package)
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
	package.transform = Transform3D.IDENTITY
	# It may have started shrinking away at the end of its lifetime.
	var mesh := package.get_node_or_null(^"Mesh") as Node3D
	if mesh:
		mesh.scale = Vector3.ONE
	_shout("Mine!")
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
					spawner.lose_customer(address as GreyboxHome)
		escaped.emit(global_position)
	gone.emit()
	queue_free()


## Steps towards [param goal] (flat) at [param speed], steering round
## Characters and hopping fences. True once it's there.
func _move_to(goal: Vector3, speed: float, delta: float) -> bool:
	var offset := _flat(goal - global_position)
	var step := speed * delta
	if offset.length() <= step:
		global_position += offset
		return true
	var direction := offset.normalized()
	direction = (direction + _steer(direction) * avoid_strength).normalized()
	_hop_if_fenced(direction)
	global_position += direction * step
	_face(direction, delta)
	return false


## Which way to sidestep (a flat unit vector, or zero) for the Characters
## within avoid_range ahead. It's always square to [param direction], so
## steering never stops it getting closer to where it's going.
func _steer(direction: Vector3) -> Vector3:
	var right := direction.cross(Vector3.UP)
	var push := 0.0
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		# No collision layer: served and floating off, or down.
		if character == null or character.collision_layer == 0:
			continue
		var offset := _flat(character.global_position - global_position)
		if offset.length() >= avoid_range or offset.dot(direction) <= 0.0:
			continue
		push += -1.0 if offset.dot(right) > 0.0 else 1.0
	return right * signf(push)


## Starts a hop if a yard fence is just ahead.
func _hop_if_fenced(direction: Vector3) -> void:
	if _hop_left > 0.0:
		return
	var from := global_position + Vector3.UP * FENCE_RAY_HEIGHT
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * hop_look_ahead, FENCES_LAYER)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_hop_left = hop_time


## Rises out of the ground, hops, rocks while rummaging, tips over while down,
## and shows the hands up only while there's a package in them.
func _update_visual(delta: float) -> void:
	_sunk = move_toward(_sunk, 0.0, pop_speed * delta)
	_hop_left = maxf(_hop_left - delta, 0.0)
	_visual.position.y = hop_height * sin(PI * _hop_left / hop_time) - _sunk
	if _state == State.DOWN:
		_visual.basis = Basis(_fall_axis, PI * 0.5 * _tipped())
	else:
		_visual.rotation = Vector3(0.0, 0.0, deg_to_rad(rummage_degrees) * sin(TAU * rummage_rate * _rummaged) \
				if _state == State.TAKING else 0.0)
	_show_held(carried_package() != null)


## How far over it is while down, 0 (upright) to 1 (flat): tips over in
## fall_time, and is back up as down_time ends.
func _tipped() -> float:
	var t := clampf(minf(_down_elapsed, down_time - _down_elapsed) / maxf(fall_time, 0.001), 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


## Shows its hands up holding a package, or down at its sides.
func _show_held(on: bool) -> void:
	_held.visible = on
	_visual.get_node(^"HandLeft").visible = not on
	_visual.get_node(^"HandRight").visible = not on


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if _flat(direction).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	global_rotation.y = lerp_angle(global_rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


## Pops [param text] up above it, like Thief's shouts. The label goes on the
## thief's parent so it outlives the thief.
func _shout(text: String) -> void:
	var holder := get_parent()
	if holder == null:
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = shout_font_size
	label.outline_size = 28
	label.modulate = SHOUT_COLOR
	label.outline_modulate = Color(0.15, 0.12, 0.18)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	label.top_level = true
	holder.add_child(label)
	label.global_position = global_position + Vector3.UP * 2.4
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * 0.6, 1.0) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.4).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

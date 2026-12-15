class_name CustomerSpawner
extends Node
## Keeps waiting_count customers waiting on the greybox board.
##
## The homes are the GreyboxHomes in its scene (under its owner, or its parent
## when it has none), except any in
## group "post_office". On start it puts a customer (character_scene, a
## customer standing still) on the doorstep of waiting_count random free
## homes, facing out, and fills the home's customer slot. A free home has no
## customer waiting, and no earlier customer still floating off from it.
##
## When a customer is served (has_package) or gone (freed, or gave up), its
## home's slot is cleared, the home's windows are repaired, and after
## respawn_delay a new customer comes out at a random free home. With no free
## home it waits until one is. Homes are picked with the spawner's own
## RandomNumberGenerator, seeded from spawn_seed (0 = random).
##
## Each spawned customer has patience_time seconds of patience, counting down
## while they still want a package, shown by a ProgressRing over their head
## (the share left: green, then yellow below patience_yellow, red below
## patience_red). It pauses, with the ring hidden, while an elf's hand-over
## hold on them is in progress (Elf.hand_over_target()), and while
## patience_enabled is off (the camera's patience toggle, for every spawner in
## group "customer_spawners"): then it resumes where it stopped. At zero they give up
## (Character.give_up()), missed goes up and customer_gave_up is emitted; after
## give_up_linger they shrink away over give_up_shrink_time and are freed.
## lose_customer() makes a waiting customer give up the same way at once (a
## board thief got away with their package), patience on or off.

## Emitted when a customer comes out on a doorstep.
signal customer_spawned(customer: Character, home: GreyboxHome)
## Emitted when a customer's patience runs out and they give up.
signal customer_gave_up(customer: Character, home: GreyboxHome)

## The character made for each customer.
@export var character_scene: PackedScene = preload("res://entities/characters/character.tscn")
## How many customers wait at once (fewer if there aren't enough homes).
@export_range(0, 50) var waiting_count := 3
## Seconds after a customer is served or gone before a new one comes out.
@export_range(0.0, 60.0, 0.1) var respawn_delay := 4.0
## Seed for picking homes; 0 picks a random one.
@export var spawn_seed := 0
## Whether spawned customers catch packages thrown at them (Character.catches_throws).
## Off: a throw at them drops at their feet and counts as lawn; only a
## hand-over is caught. Spawned customers always keep their cap on the balloon.
@export var catches_throws := false

@export_group("Patience")
## Off: patience doesn't count down and the rings are hidden (playtest toggle).
@export var patience_enabled := true
## Seconds a customer waits for their package before giving up.
@export_range(0.1, 300.0, 0.1) var patience_time := 40.0
## Share of patience left below which the ring turns yellow.
@export_range(0.0, 1.0, 0.01) var patience_yellow := 0.5
## Share of patience left below which the ring turns red.
@export_range(0.0, 1.0, 0.01) var patience_red := 0.25
@export var patience_green_color := Color(0.3, 0.9, 0.35)
@export var patience_yellow_color := Color(1.0, 0.85, 0.2)
@export var patience_red_color := Color(1.0, 0.25, 0.2)
## Seconds a customer who gave up stays, complaining, before going inside.
@export_range(0.0, 10.0, 0.1) var give_up_linger := 1.5
## Seconds a customer who gave up takes to shrink away.
@export_range(0.05, 5.0, 0.05) var give_up_shrink_time := 0.4
@export_group("")

## How many customers gave up waiting.
var missed := 0

var _rng := RandomNumberGenerator.new()
var _homes: Array[GreyboxHome] = []
## Home → the customer waiting there.
var _waiting := {}
## Home → its last customer, still floating off (until freed).
var _leaving := {}
## Seconds left on each pending respawn.
var _pending: Array[float] = []
var _started := false
## Home → seconds of patience left for its waiting customer.
var _patience := {}
## Home → the patience ring over its waiting customer.
var _rings := {}
## Customers who gave up, each [customer, seconds since].
var _giving_up: Array[Array] = []


func _ready() -> void:
	add_to_group(&"customer_spawners")
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()
	# The homes build their doorsteps in their own _ready.
	_start.call_deferred()


## The homes customers come out at (post office excluded).
func get_homes() -> Array[GreyboxHome]:
	return _homes


## The customers waiting now.
func waiting_customers() -> Array[Character]:
	var customers: Array[Character] = []
	for home: GreyboxHome in _waiting:
		var customer: Variant = _waiting[home]
		if is_instance_valid(customer):
			customers.append(customer as Character)
	return customers


## Seconds of patience left for [param customer] (0 if not waiting).
func patience_left(customer: Character) -> float:
	var home := _home_of(customer)
	return _patience.get(home, 0.0) if home else 0.0


## The patience ring over [param customer], or null if not waiting.
func patience_ring(customer: Character) -> ProgressRing:
	var home := _home_of(customer)
	return _rings.get(home) if home else null


## How many respawns are counting down.
func pending_count() -> int:
	return _pending.size()


func _start() -> void:
	_find_homes()
	_started = true
	for i in waiting_count:
		if _spawn() == null:
			break


func _find_homes() -> void:
	_homes.clear()
	var scope := owner if owner else get_parent()
	if scope == null:
		return
	for node in scope.find_children("*", "GreyboxHome", true, false):
		var home := node as GreyboxHome
		if home and not _is_post_office(home):
			_homes.append(home)


static func _is_post_office(node: Node) -> bool:
	while node:
		if node.is_in_group(&"post_office"):
			return true
		node = node.get_parent()
	return false


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_update_patience(delta)
	_check_customers()
	_update_giving_up(delta)
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i] -= delta
		if _pending[i] <= 0.0 and _spawn() != null:
			_pending.remove_at(i)
	for home: GreyboxHome in _leaving.keys():
		if not is_instance_valid(_leaving[home]):
			_leaving.erase(home)


## Clears the slot of each customer served or gone, and queues a respawn.
func _check_customers() -> void:
	for home: GreyboxHome in _waiting.keys():
		var entry: Variant = _waiting[home]
		var gone := not is_instance_valid(entry)
		var customer: Character = null if gone else entry as Character
		if not gone and not customer.has_package and not customer.gave_up:
			continue
		_waiting.erase(home)
		_patience.erase(home)
		if _rings.has(home):
			(_rings[home] as Node).queue_free()
			_rings.erase(home)
		if is_instance_valid(home):
			if gone or home.customer == customer or not is_instance_valid(home.customer):
				home.customer = null
			if not gone and customer.has_package:
				home.repair_windows()
		if not gone:
			_leaving[home] = customer
		_pending.append(respawn_delay)


## Puts a new customer on a random free home's doorstep. Returns it, or null
## if no home is free.
func _spawn() -> Character:
	var free := _free_homes()
	if free.is_empty() or character_scene == null:
		return null
	var home := free[_rng.randi_range(0, free.size() - 1)]
	var customer := character_scene.instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.catches_throws = catches_throws
	customer.balloon_keeps_hat = true
	customer.show_wanted_icon = false
	var parent := get_parent()
	parent.add_child(customer)
	var doorstep := home.get_doorstep()
	customer.set_beat(doorstep.global_transform if doorstep else home.global_transform, Vector3.ZERO)
	home.customer = customer
	_waiting[home] = customer
	var ring := ProgressRing.new()
	ring.name = "PatienceRing"
	add_child(ring)
	_rings[home] = ring
	_patience[home] = patience_time
	_show_patience(home, customer)
	customer_spawned.emit(customer, home)
	return customer


func _free_homes() -> Array[GreyboxHome]:
	var free: Array[GreyboxHome] = []
	for home in _homes:
		if not is_instance_valid(home) or _waiting.has(home) or _leaving.has(home):
			continue
		if is_instance_valid(home.customer) and home.customer.wants_package():
			continue
		free.append(home)
	return free


## Counts down each waiting customer's patience (paused during a hand-over
## hold on them) and makes them give up at zero.
func _update_patience(delta: float) -> void:
	for home: GreyboxHome in _waiting.keys():
		var entry: Variant = _waiting[home]
		if not is_instance_valid(entry) or not (entry as Character).wants_package():
			continue
		var customer := entry as Character
		var ring: ProgressRing = _rings.get(home)
		if not patience_enabled or _is_being_handed(customer):
			if ring:
				ring.set_progress(0.0)
			continue
		_patience[home] = maxf(_patience.get(home, 0.0) - delta, 0.0)
		if _patience[home] > 0.0:
			_show_patience(home, customer)
			continue
		_give_up(home, customer)


## Makes the customer waiting at [param home] give up at once, as if their
## patience ran out (a thief got away with their package), whether or not
## patience_enabled is on. False, and nothing happens, if no one there is
## still waiting for a package.
func lose_customer(home: GreyboxHome) -> bool:
	if home == null or not _waiting.has(home):
		return false
	var entry: Variant = _waiting[home]
	if not is_instance_valid(entry) or not (entry as Character).wants_package():
		return false
	_give_up(home, entry as Character)
	return true


## [param customer] at [param home] gives up: missed goes up, customer_gave_up
## is emitted, and they linger, then shrink away (_update_giving_up).
func _give_up(home: GreyboxHome, customer: Character) -> void:
	customer.give_up()
	missed += 1
	_giving_up.append([customer, 0.0])
	customer_gave_up.emit(customer, home)


## Shows the share of patience left over [param customer], coloured by it.
func _show_patience(home: GreyboxHome, customer: Character) -> void:
	var ring: ProgressRing = _rings.get(home)
	if ring == null:
		return
	var share: float = _patience.get(home, 0.0) / patience_time if patience_time > 0.0 else 0.0
	if share >= patience_yellow:
		ring.set_color(patience_green_color)
	elif share >= patience_red:
		ring.set_color(patience_yellow_color)
	else:
		ring.set_color(patience_red_color)
	ring.set_progress(share, customer)


## Lets each customer who gave up linger, then shrinks them away and frees them.
func _update_giving_up(delta: float) -> void:
	for i in range(_giving_up.size() - 1, -1, -1):
		var entry: Array = _giving_up[i]
		if not is_instance_valid(entry[0]):
			_giving_up.remove_at(i)
			continue
		var character := entry[0] as Character
		var elapsed: float = entry[1] + delta
		entry[1] = elapsed
		if elapsed < give_up_linger:
			continue
		if character.is_physics_processing():
			# Going inside: no more animation (it would reset the visual) or collisions.
			character.set_physics_process(false)
			character.collision_layer = 0
			character.collision_mask = 0
		var t := clampf((elapsed - give_up_linger) / give_up_shrink_time, 0.0, 1.0)
		var visual := character.get_node_or_null("Visual") as Node3D
		if visual:
			visual.scale = Vector3.ONE * maxf(1.0 - t, 0.01)
		if t >= 1.0:
			_giving_up.remove_at(i)
			character.queue_free()


## True while an elf's hand-over hold on [param customer] is in progress.
func _is_being_handed(customer: Character) -> bool:
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.hand_over_target() == customer:
			return true
	return false


func _home_of(customer: Character) -> GreyboxHome:
	for home: GreyboxHome in _waiting:
		if _waiting[home] == customer:
			return home
	return null

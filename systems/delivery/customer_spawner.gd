class_name CustomerSpawner
extends Node
## Keeps customers waiting on the greybox board: waiting_count forever, or a
## day of phases.
##
## The homes are the GreyboxHomes in its scene (under its owner, or its parent
## when it has none), except any in
## group "post_office". On start (at once with auto_start, else when start()
## is called) it puts a customer (character_scene, a customer standing still)
## on the doorstep of as many random free homes as the target, facing out, and
## fills the home's customer slot. A free home has no customer waiting, and no
## earlier customer still floating off from it.
##
## The target is waiting_count with no phases (endless). With phases
## (phase_customers / phase_waiting, paired by index) the day has
## day_customers() customers in all, and the target is the waiting count of
## the phase the next customer (number spawned_count) belongs to. Either way
## it's capped by the number of homes.
##
## When a customer is served (has_package) or gone (freed, or gave up), its
## home's slot is cleared and the home's windows are repaired. Each physics
## frame it tops up: while waiting + pending respawns is below the target (and,
## with phases, spawned + pending is below the day's total) it queues a respawn
## of respawn_delay, so customers come out respawn_delay after a slot frees,
## and extra ones a phase allows come out respawn_delay apart. A respawn with
## no free home waits until one is. Homes are picked with the spawner's own
## RandomNumberGenerator, seeded from spawn_seed (0 = random).
##
## With phases, all_done is emitted once when every customer of the day has
## come out and none is still waiting (served or gave up). stop() ends it
## early: no more customers come out, pending respawns are dropped, and the
## customers still waiting stay on their doorsteps with their patience stopped
## and rings hidden (they can still be served, and lose_customer() no longer
## makes them give up); all_done then never fires.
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
## Emitted once, with phases, when the whole day's customers have come out and
## none is still waiting. Never without phases, or after stop().
signal all_done

## The character made for each customer.
@export var character_scene: PackedScene = preload("res://entities/characters/character.tscn")
## Off: no customer comes out until start() is called.
@export var auto_start := true
## How many customers wait at once with no phases (fewer if there aren't
## enough homes).
@export_range(0, 50) var waiting_count := 3
## Customers in each phase of the day, paired with phase_waiting by index.
## Empty: endless, keeping waiting_count waiting forever.
@export var phase_customers := PackedInt32Array()
## How many customers wait at once during each phase (index as phase_customers).
@export var phase_waiting := PackedInt32Array()
## Seconds after a customer is served or gone before a new one comes out.
@export_range(0.0, 60.0, 0.1) var respawn_delay := 4.0
## Seed for picking homes; 0 picks a random one.
@export var spawn_seed := 0
## What customers order: each one who comes out wants one of these, picked
## with equal odds by the spawner's RNG (after their home), and shows it over
## their head (Character.wanted_item). Empty: they take any package.
@export var items: Array[DeliveryItem] = []
## How many customers' orders are picked ahead of them coming out, shown on
## the OrderBoard as "next" tickets (upcoming_orders()), so an elf can pack
## ahead. Each order is picked when it joins this queue, not when its customer
## comes out; customers take them in order.
@export_range(0, 10) var order_preview := 1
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
## Radius of the patience ring, in m: wide enough to circle the foot of the
## ordered item standing on it (Character.wanted_item_drop).
@export_range(0.1, 2.0, 0.05) var patience_ring_radius := 0.6
## Seconds a customer who gave up stays, complaining, before going inside.
@export_range(0.0, 10.0, 0.1) var give_up_linger := 1.5
## Seconds a customer who gave up takes to shrink away.
@export_range(0.05, 5.0, 0.05) var give_up_shrink_time := 0.4
@export_group("")

## How many customers gave up waiting.
var missed := 0
## How many customers have come out.
var spawned_count := 0

var _rng := RandomNumberGenerator.new()
var _homes: Array[GreyboxHome] = []
## GreyboxHome → the customer waiting there.
var _waiting := {}
## GreyboxHome → its last customer, still floating off (until freed).
var _leaving := {}
## Seconds left on each pending respawn.
var _pending: Array[float] = []
var _started := false
var _homes_found := false
var _stopped := false
var _all_done_sent := false
## GreyboxHome → seconds of patience left for its waiting customer.
var _patience := {}
## GreyboxHome → the patience ring over its waiting customer.
var _rings := {}
## Customers who gave up, each [customer, seconds since].
var _giving_up: Array[Array] = []
## Orders picked ahead for the next customers to come out, first next.
var _upcoming: Array[DeliveryItem] = []


func _ready() -> void:
	add_to_group(&"customer_spawners")
	set_seed(spawn_seed)
	# The homes build their doorsteps in their own _ready.
	_start.call_deferred()


## Sets spawn_seed and seeds the home-picking RNG from it now (0 = random),
## for a seed set after _ready.
func set_seed(new_seed: int) -> void:
	spawn_seed = new_seed
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()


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


## The orders of the next customers to come out, first next: up to
## order_preview, fewer when the day has fewer customers left to come out, and
## none with no items or after stop().
func upcoming_orders() -> Array[DeliveryItem]:
	var shown: Array[DeliveryItem] = []
	if _stopped or items.is_empty():
		return shown
	var count := order_preview
	if not phase_customers.is_empty():
		count = mini(count, day_customers() - spawned_count)
	_fill_upcoming()
	for i in mini(count, _upcoming.size()):
		shown.append(_upcoming[i])
	return shown


## How many respawns are counting down.
func pending_count() -> int:
	return _pending.size()


## Starts spawning: the target's customers come out at once. Does nothing if
## already started.
func start() -> void:
	if _started:
		return
	if not _homes_found:
		_find_homes()
	_started = true
	for i in _missing():
		if _spawn() == null:
			break


## Stops the day: no more customers come out, pending respawns are dropped,
## and the waiting customers' patience stops with their rings hidden. They
## stay on their doorsteps and can still be served. all_done never fires after.
func stop() -> void:
	_stopped = true
	_pending.clear()
	for home: GreyboxHome in _rings:
		var ring: ProgressRing = _rings[home]
		if is_instance_valid(ring):
			ring.set_progress(0.0)


## Whether stop() has been called.
func is_stopped() -> bool:
	return _stopped


## The day's customers in all (the sum of phase_customers); 0 means endless.
func day_customers() -> int:
	var total := 0
	for count in phase_customers:
		total += count
	return total


func _start() -> void:
	if not _homes_found:
		_find_homes()
	if auto_start:
		start()


## The waiting count wanted now: waiting_count with no phases, else the
## waiting count of the next customer's phase. Capped by the homes.
func _target() -> int:
	var target := waiting_count
	if not phase_customers.is_empty():
		target = 0
		var end := 0
		for i in phase_customers.size():
			end += phase_customers[i]
			if spawned_count < end:
				target = phase_waiting[i] if i < phase_waiting.size() else 0
				break
	return mini(target, _homes.size())


## How many more customers to queue now (waiting + pending below the target,
## and with phases, spawned + pending below the day's total).
func _missing() -> int:
	var missing := _target() - _waiting.size() - _pending.size()
	if not phase_customers.is_empty():
		missing = mini(missing, day_customers() - spawned_count - _pending.size())
	return maxi(missing, 0)


func _find_homes() -> void:
	_homes_found = true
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
	if not _stopped:
		for i in _missing():
			_pending.append(respawn_delay)
		for i in range(_pending.size() - 1, -1, -1):
			_pending[i] -= delta
			if _pending[i] <= 0.0 and _spawn() != null:
				_pending.remove_at(i)
		_check_all_done()
	for home: GreyboxHome in _leaving.keys():
		if not is_instance_valid(_leaving[home]):
			_leaving.erase(home)


## With phases, emits all_done once the day's customers have all come out and
## none is waiting.
func _check_all_done() -> void:
	if _all_done_sent or phase_customers.is_empty():
		return
	if spawned_count >= day_customers() and _waiting.is_empty() and _pending.is_empty():
		_all_done_sent = true
		all_done.emit()


## Clears the slot of each customer served or gone (the top-up then queues a
## respawn).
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
	if not items.is_empty():
		_fill_upcoming()
		customer.wanted_item = _upcoming.pop_front()
		_fill_upcoming()
	var parent := get_parent()
	parent.add_child(customer)
	var doorstep := home.get_doorstep()
	customer.set_beat(doorstep.global_transform if doorstep else home.global_transform, Vector3.ZERO)
	home.customer = customer
	_waiting[home] = customer
	spawned_count += 1
	var ring := ProgressRing.new()
	ring.name = "PatienceRing"
	ring.radius = patience_ring_radius
	add_child(ring)
	_rings[home] = ring
	_patience[home] = patience_time
	_show_patience(home, customer)
	customer_spawned.emit(customer, home)
	return customer


## Picks orders (with the spawner's RNG) until order_preview are queued, and
## at least one for the next customer.
func _fill_upcoming() -> void:
	if items.is_empty():
		return
	while _upcoming.size() < maxi(order_preview, 1):
		_upcoming.append(items[_rng.randi_range(0, items.size() - 1)])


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
		if _stopped or not patience_enabled or _is_being_handed(customer):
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
## still waiting for a package, or after stop().
func lose_customer(home: GreyboxHome) -> bool:
	if _stopped or home == null or not _waiting.has(home):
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

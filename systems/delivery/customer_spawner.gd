class_name CustomerSpawner
extends Node
## Keeps customers waiting on the greybox board: waiting_count forever, or a
## day of waves.
##
## The homes are the Homes in its scene (under its owner, or its parent
## when it has none), except any in
## group "post_office". On start (at once with auto_start, else when start()
## is called) customers come out (character_scene, a customer standing still)
## at the customer spot (Home.customer_spot: the doorstep, or a step out in
## front of it) of random free homes, facing out, filling each home's
## customer slot. They're there at once, but look like they hop out of the door
## as it opens (Character.come_out(), Home.open_door()). Each wears its home's
## roof colour on its cap
## (Home.address_color(), the colour of its ticket on the OrderTickets). A free
## home has no customer waiting, and no earlier customer still floating off
## from it. Homes are picked with the spawner's
## own RandomNumberGenerator, seeded from spawn_seed (0 = random).
##
## With no waves (wave_times empty) it's endless: it keeps waiting_count
## waiting (capped by the homes). Each physics frame, while waiting + pending
## respawns is below that, it queues a respawn of respawn_delay, so a new
## customer comes out respawn_delay after a slot frees. A respawn with no
## free home waits until one is.
##
## With waves (wave_times / wave_sizes, paired by index, times in ascending
## seconds after start()) the day has day_customers() customers in all. When
## a wave is due, as many of its customers come out at once as there are
## free homes; the rest are held over (held_over()) and join the next wave.
## Customers held over from the last wave come out as homes free, with no
## delay. respawn_delay isn't used. Customers wait until served: they never
## give up on their own.
##
## Customers nag while they wait (CustomerNag), each starting a little after those
## already waiting. The Day sets frantic for its last minute, so they all nag as
## often as they can; stop() ends the nagging.
##
## When a customer is served (has_package) or gone (freed, or gave up), its
## home's slot is cleared and the home's windows are repaired.
##
## With waves, all_done is emitted once when every wave has come out, none is
## held over and no customer is still waiting. stop() ends it early: no more
## customers come out, pending respawns are dropped, and the customers still
## waiting stay on their doorsteps (they can still be served, and
## lose_customer() no longer makes them give up); all_done then never fires.
##
## lose_customer() makes a waiting customer give up at once (a thief got away
## with an addressed package): missed goes up and customer_gave_up is
## emitted; after give_up_linger they shrink away over give_up_shrink_time
## and are freed.

## Emitted when a customer comes out on a doorstep.
signal customer_spawned(customer: Character, home: Home)
## Emitted when a customer gives up (lose_customer()).
signal customer_gave_up(customer: Character, home: Home)
## Emitted once, with waves, when every wave has come out and no customer is
## held over or still waiting. Never without waves, or after stop().
signal all_done

## The character made for each customer.
@export var character_scene: PackedScene = preload("res://entities/characters/character.tscn")
## Off: no customer comes out until start() is called.
@export var auto_start := true
## How many customers wait at once with no waves (fewer if there aren't
## enough homes).
@export_range(0, 50) var waiting_count := 3
## When each wave comes out, in seconds after start(), ascending. Paired with
## wave_sizes by index. Empty: endless, keeping waiting_count waiting forever.
@export var wave_times := PackedFloat32Array()
## How many customers come out in each wave (index as wave_times).
@export var wave_sizes := PackedInt32Array()
## With no waves: seconds after a customer is served or gone before a new one
## comes out.
@export_range(0.0, 60.0, 0.1) var respawn_delay := 4.0
## Seed for picking homes; 0 picks a random one.
@export var spawn_seed := 0
## What customers order: each one who comes out wants one of these, picked
## with equal odds by the spawner's RNG (after their home), and shows it over
## their head (Character.wanted_item); the OrderTickets lists it too. Empty:
## they take any package (and show no icon).
@export var items: Array[DeliveryItem] = []
## With no waves: how many customers' orders are picked ahead of them coming
## out, shown on the OrderTickets as "next" tickets (upcoming_orders()), so an
## elf can pack ahead. With waves the whole next wave is shown instead (plus
## anyone held over). Each order is picked when it joins this queue, not when
## its customer comes out; customers take them in order.
@export_range(0, 10) var order_preview := 1
## Whether spawned customers catch packages thrown at them (Character.catches_throws).
## Off: a throw at them drops at their feet and counts as lawn; only a
## hand-over is caught. Spawned customers always keep their cap on the balloon.
@export var catches_throws := false

@export_group("Giving up")
## Seconds a customer who gave up stays, complaining, before going inside.
@export_range(0.0, 10.0, 0.1) var give_up_linger := 1.5
## Seconds a customer who gave up takes to shrink away.
@export_range(0.05, 5.0, 0.05) var give_up_shrink_time := 0.4
@export_group("")

## Everyone waiting nags as if they had waited the longest, and so does anyone who
## comes out from now on.
var frantic := false:
	set(value):
		if value == frantic:
			return
		frantic = value
		_update_frantic()
## How many customers gave up waiting.
var missed := 0
## How many customers have come out.
var spawned_count := 0

## What customers look like, in the order they come out.
const LOOKS: Array[Character.Look] = [Character.Look.SPROUTS, Character.Look.HAIR, Character.Look.BOWLER]

var _rng := RandomNumberGenerator.new()
var _homes: Array[Home] = []
## Home → the customer waiting there.
var _waiting := {}
## Home → its last customer, still floating off (until freed).
var _leaving := {}
## Seconds left on each pending respawn (no waves only).
var _pending: Array[float] = []
var _started := false
var _homes_found := false
var _stopped := false
var _all_done_sent := false
## Customers who gave up, each [customer, seconds since].
var _giving_up: Array[Array] = []
## Orders picked ahead for the next customers to come out, first next.
var _upcoming: Array[DeliveryItem] = []
## Seconds since start() (stops counting after stop()).
var _elapsed := 0.0
## How many waves have come due.
var _waves_out := 0
## Customers whose wave has come but who haven't come out yet.
var _held := 0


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
func get_homes() -> Array[Home]:
	return _homes


## The customers waiting now.
func waiting_customers() -> Array[Character]:
	var customers: Array[Character] = []
	for home: Home in _waiting:
		var customer: Variant = _waiting[home]
		if is_instance_valid(customer):
			customers.append(customer as Character)
	return customers


## The orders of the next customers to come out, first next: with waves, the
## held-over customers' and the whole next wave's; with none, order_preview.
## None with no items or after stop().
func upcoming_orders() -> Array[DeliveryItem]:
	var shown: Array[DeliveryItem] = []
	if _stopped or items.is_empty():
		return shown
	var count := _preview_count()
	if _has_waves():
		count = mini(count, day_customers() - spawned_count)
	_fill_upcoming()
	for i in mini(count, _upcoming.size()):
		shown.append(_upcoming[i])
	return shown


## How many respawns are counting down (no waves only).
func pending_count() -> int:
	return _pending.size()


## Customers whose wave has come but who couldn't come out yet for want of a
## free home. They come out with the next wave, or as homes free after the
## last one.
func held_over() -> int:
	return _held


## The day's customers not yet served: those still to come out plus those
## waiting for a package (a customer who gave up is gone, so no longer
## counted). 0 once the day is done; with no waves, just those waiting.
func customers_left() -> int:
	var left := maxi(day_customers() - spawned_count, 0)
	for customer in waiting_customers():
		if customer.wants_package():
			left += 1
	return left


## Starts spawning: with waves, any wave due at 0 s comes out at once; with
## none, waiting_count come out at once. Does nothing if already started.
func start() -> void:
	if _started:
		return
	if not _homes_found:
		_find_homes()
	_started = true
	if _has_waves():
		_update_waves()
		return
	for i in _missing():
		if _spawn() == null:
			break


## Stops the day: no more customers come out and pending respawns are
## dropped. The waiting customers stay on their doorsteps and can still be
## served, but nag no more. all_done never fires after.
func stop() -> void:
	_stopped = true
	_pending.clear()
	for nag in _nags():
		nag.stop()


## Whether stop() has been called.
func is_stopped() -> bool:
	return _stopped


## The day's customers in all (the sum of the waves' sizes); 0 means endless.
func day_customers() -> int:
	var total := 0
	for i in wave_times.size():
		total += _wave_size(i)
	return total


func _start() -> void:
	if not _homes_found:
		_find_homes()
	if auto_start:
		start()


func _has_waves() -> bool:
	return not wave_times.is_empty()


## The size of wave [param index] (0 past the end of wave_sizes).
func _wave_size(index: int) -> int:
	return maxi(wave_sizes[index], 0) if index < wave_sizes.size() else 0


## With no waves: how many more customers to queue now (waiting + pending
## below waiting_count, capped by the homes).
func _missing() -> int:
	var target := mini(waiting_count, _homes.size())
	return maxi(target - _waiting.size() - _pending.size(), 0)


func _find_homes() -> void:
	_homes_found = true
	_homes.clear()
	var scope := owner if owner else get_parent()
	if scope == null:
		return
	for node in scope.find_children("*", "Home", true, false):
		var home := node as Home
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
	_check_customers()
	_update_giving_up(delta)
	if not _stopped:
		if _has_waves():
			_elapsed += delta
			_update_waves()
		else:
			for i in _missing():
				_pending.append(respawn_delay)
			for i in range(_pending.size() - 1, -1, -1):
				_pending[i] -= delta
				if _pending[i] <= 0.0 and _spawn() != null:
					_pending.remove_at(i)
		_check_all_done()
	for home: Home in _leaving.keys():
		if not is_instance_valid(_leaving[home]):
			_leaving.erase(home)


## Adds each wave now due to the held-over customers, and puts out as many of
## them as there are free homes: at a wave's time, or any time after the last
## wave.
func _update_waves() -> void:
	var due := false
	while _waves_out < wave_times.size() and _elapsed >= wave_times[_waves_out]:
		_held += _wave_size(_waves_out)
		_waves_out += 1
		due = true
	if not due and _waves_out < wave_times.size():
		return
	while _held > 0 and _spawn() != null:
		_held -= 1


## With waves, emits all_done once every wave has come out and no customer is
## held over or waiting.
func _check_all_done() -> void:
	if _all_done_sent or not _has_waves():
		return
	if _waves_out >= wave_times.size() and _held == 0 and _waiting.is_empty():
		_all_done_sent = true
		all_done.emit()


## Clears the slot of each customer served or gone.
func _check_customers() -> void:
	for home: Home in _waiting.keys():
		var entry: Variant = _waiting[home]
		var gone := not is_instance_valid(entry)
		var customer: Character = null if gone else entry as Character
		if not gone and not customer.has_package and not customer.gave_up:
			continue
		_waiting.erase(home)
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
	customer.customer_cap_color = home.address_color()
	# In turn, not at random: neighbours look different.
	customer.look = LOOKS[spawned_count % LOOKS.size()]
	if not items.is_empty():
		_fill_upcoming()
		customer.wanted_item = _upcoming.pop_front()
		_fill_upcoming()
	var already_waiting := _nags().size()
	var parent := get_parent()
	parent.add_child(customer)
	if customer.nag:
		customer.nag.start(already_waiting)
		customer.nag.frantic = frantic
	customer.set_beat(home.customer_spot(), Vector3.ZERO)
	customer.come_out(home.door_position())
	home.open_door()
	home.customer = customer
	_waiting[home] = customer
	spawned_count += 1
	customer_spawned.emit(customer, home)
	# Its gap makes it one for a whole wave.
	Sfx.play(&"new_customers")
	return customer


## The nags of the customers still waiting for a package.
func _nags() -> Array[CustomerNag]:
	var nags: Array[CustomerNag] = []
	for customer in waiting_customers():
		if customer.wants_package() and customer.nag:
			nags.append(customer.nag)
	return nags


## Passes frantic on to everyone waiting. Their next nags are spread out again, in
## the order they were due: from here on they all have the same interval, so any two
## that jumped together would go on doing it.
func _update_frantic() -> void:
	var nags := _nags()
	if not frantic:
		for nag in nags:
			nag.frantic = false
		return
	nags.sort_custom(func(a: CustomerNag, b: CustomerNag) -> bool: return a.time_left() < b.time_left())
	for i in nags.size():
		nags[i].go_frantic(minf(nags[i].stagger, nags[i].interval_min / nags.size()) * (i + 1))


## Picks orders (with the spawner's RNG) until order_preview are queued, and
## at least one for the next customer.
func _fill_upcoming() -> void:
	if items.is_empty():
		return
	while _upcoming.size() < maxi(_preview_count(), 1):
		_upcoming.append(items[_rng.randi_range(0, items.size() - 1)])


## How many orders upcoming_orders() shows: with waves, the customers held over
## plus the next wave still to come (0 past the last); else order_preview.
func _preview_count() -> int:
	if _has_waves():
		return _held + _wave_size(_waves_out)
	return order_preview


func _free_homes() -> Array[Home]:
	var free: Array[Home] = []
	for home in _homes:
		if not is_instance_valid(home) or _waiting.has(home) or _leaving.has(home):
			continue
		if is_instance_valid(home.customer) and home.customer.wants_package():
			continue
		free.append(home)
	return free


## Makes the customer waiting at [param home] give up at once (a thief got
## away with their addressed package). False, and nothing happens, if no one
## there is still waiting for a package, or after stop().
func lose_customer(home: Home) -> bool:
	if _stopped or home == null or not _waiting.has(home):
		return false
	var entry: Variant = _waiting[home]
	if not is_instance_valid(entry) or not (entry as Character).wants_package():
		return false
	_give_up(home, entry as Character)
	return true


## [param customer] at [param home] gives up: missed goes up, customer_gave_up
## is emitted, and they linger, then shrink away (_update_giving_up).
func _give_up(home: Home, customer: Character) -> void:
	customer.give_up()
	missed += 1
	_giving_up.append([customer, 0.0])
	customer_gave_up.emit(customer, home)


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

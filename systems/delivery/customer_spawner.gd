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
## customers. Those who come out of a home together are a Household:
## put_out_household() puts out several, side by side; a wave comes out in
## households of up to household_max, a respawn alone. They're there at once, but
## look like they hop out of the door as it opens (Character.come_out(), Home.open_door()). Each wears its
## home's roof colour on its cap (Home.address_color()). A free
## home has nobody waiting, and none of its earlier customers still floating off
## from it or going back in. Homes are picked with the spawner's
## own RandomNumberGenerator, seeded from spawn_seed (0 = random).
##
## With no waves (wave_times empty) it's endless: it keeps waiting_count
## waiting (capped by the homes). Each physics frame, while waiting + pending
## respawns is below that, it queues a respawn of respawn_delay, so a new
## customer comes out respawn_delay after a slot frees. A respawn with no
## free home waits until one is.
##
## With waves (wave_times / wave_sizes, paired by index, times in ascending
## seconds after start()) the day has day_customers() customers in all. Each wave is
## split into households: one or two of them, of at most household_max people each, or
## if two can't hold the wave, as few as can. Every such way to share it out is equally
## likely, and the bigger households come first. The splits have a generator of their
## own, seeded from spawn_seed, and are the same however early a wave comes. When a wave
## is due, as many of its households come out at once as there are free homes. The rest
## are held over (held_over()): each waits whole, and comes out as soon as a home frees,
## ahead of any later wave. respawn_delay isn't used.
##
## Orders come from the queue in turn, whoever they come out with, and are rolled by a
## generator of their own: the day's orders and their order don't depend on
## household_max, or on when homes free. upcoming_orders() has those to come next, and
## upcoming_households() the same ones by household.
##
## call_wave() brings the next wave out early, once the first is out and nobody is
## waiting or held over (can_call_wave()). The other waves and the part customer keep
## their own times. Called households without a free home come out as homes free. They
## come quietly: whoever called them makes the sound.
##
## A household shares one timer (Household). It starts when the last of them has landed
## outside and lasts patience seconds, longer if any of them ordered a recipe
## (recipe_patience, once) or a copter part (part_patience). Serving one while others still
## wait gives them served_time_back, never past full. When it runs out everyone not yet
## served goes home together: each counts in missed and has customer_gave_up emitted, and
## they stomp back in (Character.go_home()) through a door that slams once (Home.let_in()).
## Their home is free for the next customers once they're all in and freed. A package for
## any of them that's in the air, or in the arms of an elf close by, holds them all for up
## to door_hold_max more. One who isn't on their feet (Character.can_go_home()) follows
## once they are, unless they're served first; no package holds them then, nor does
## stop(). With patience 0 they wait until they're served, however long that takes.
## Character.patience_share says how much they have left.
##
## With waves, recipe_counts says how many of each wave's customers want a recipe
## (from the RecipeBook) instead of one of items. Which wave an order is in comes
## from its number in the day. Every order is still rolled from items first, and
## recipes then replace some of them, picked by a generator of their own, so the
## homes, households and other orders are the ones the seed gives without recipes.
##
## set_orders() gives the day its orders instead: a bag of single items, dealt in turn to
## those who don't want a recipe, and the one recipe everyone else wants. Everything is
## still rolled as without it, so the homes, looks and recipes' places don't change.
##
## With waves, one more customer can offer a copter part (roll_part(), set_part()):
## the part customer, always alone at their home. They come out at a time of their own,
## or if every home is taken at the first that frees, ahead of anyone held over. They want a recipe, wait like
## everyone else, and count in day_customers() and customers_left(). customer_served
## tells PartOffers when they're served. Their rolls have generators of their own, and
## the other customers' homes are rolled as if they weren't there, so everyone else is
## the one the seed gives without them. Only a customer whose home is taken because of
## them goes to another.
##
## Customers nag while they wait (CustomerNag), one for each household, each starting a
## little after those already waiting at other homes. The Day sets frantic for its last
## minute, so they all nag as often as they can; stop() ends the nagging.
##
## When a customer is served (has_package) or gone (freed, or gave up), they're taken off
## their home's customers, and the others there keep their places. A served one's
## windows are repaired, and customer_served is emitted.
##
## With waves, all_done is emitted once when every wave and the part customer have
## come out, none is held over and no customer is still waiting. stop() ends it early: no more
## customers come out, pending respawns are dropped, and the customers still
## waiting stay on their doorsteps (their time stands still, they can still be served,
## and lose_customer() no longer makes them give up); all_done then never fires.
##
## lose_customer() makes a waiting customer give up at once (a thief got away
## with an addressed package): missed goes up and customer_gave_up is
## emitted; after give_up_linger they shrink away over give_up_shrink_time
## and are freed.

## Emitted when a customer comes out on a doorstep.
signal customer_spawned(customer: Character, home: Home)
## Emitted when a customer gives up: their patience ran out, or lose_customer().
signal customer_gave_up(customer: Character, home: Home)
## Emitted once for each customer who gets their package, however it reached them.
## Never after stop().
signal customer_served(customer: Character, home: Home)
## Emitted once, with waves, when every wave has come out and no customer is
## held over or still waiting. Never without waves, or after stop().
signal all_done

## How today's part customer is doing: none today, still to come out, waiting outside,
## served, or gone without being served (also when the day stops first).
enum PartState { NONE, COMING, WAITING, WON, GONE }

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
## How many of each wave's customers want a recipe (index as wave_times; a missing
## one is 0, and never more than the wave has).
@export var recipe_counts := PackedInt32Array()
## With waves: the most people who come out of one home together. At 1 everyone has a home
## of their own. Run copies DayPlan.household_max here.
@export_range(1, 3) var household_max := 1
## With no waves: seconds after a customer is served or gone before a new one
## comes out.
@export_range(0.0, 60.0, 0.1) var respawn_delay := 4.0
## Seed for picking homes and orders; 0 picks a random one.
@export var spawn_seed := 0
## What customers order, unless set_orders() says: each one who comes out wants one
## of these, picked with equal odds from spawn_seed, and shows
## it over their head (Character.wanted_item). Empty:
## they take any package (and show no icon).
@export var items: Array[DeliveryItem] = []
## With no waves: how many customers' orders are picked ahead of them coming
## out, shown on the OrderTickets (upcoming_orders()), so an
## elf can pack ahead. With waves the whole next wave is shown instead (plus
## anyone held over). Each order is picked when it joins this queue, not when
## its customer comes out; customers take them in order.
@export_range(0, 10) var order_preview := 1
## Whether spawned customers catch packages for them that are thrown at them
## (Character.catches_throws), and reach for fragile ones (Package.catch_reach). Run turns it
## on in a fragile week.
## Off: a throw at them drops at their feet and counts as lawn; only a
## hand-over is caught. Spawned customers always keep their cap on the balloon.
@export var catches_throws := false

@export_group("Patience")
## Seconds a household waits, from when the last of them lands outside, before they go
## home. 0: until they're served, whatever they want. Run copies DayPlan.patience here.
@export_range(0.0, 600.0, 1.0) var patience := 0.0
## Seconds more for a household in which anyone wants a recipe, once. Not for a recipe
## that's one of items, as firewood is: it's ordered like a single item.
@export_range(0.0, 600.0, 1.0) var recipe_patience := 20.0
## Seconds more for the part customer, instead of recipe_patience.
@export_range(0.0, 600.0, 1.0) var part_patience := 40.0
## Seconds a household gets back when one of them is served and others still wait. Never
## past full.
@export_range(0.0, 600.0, 1.0) var served_time_back := 15.0
## How long after their time is up a package on its way can keep them, in seconds in all.
@export_range(0.0, 60.0, 0.1) var door_hold_max := 5.0
## How close (flat, in m) an elf with a package for them in its arms must be for it to
## count as on its way.
@export_range(0.0, 20.0, 0.1) var door_hold_range := 3.0

@export_group("Giving up")
## Seconds a customer who gave up (lose_customer()) stays, complaining, before
## shrinking away.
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
## How many of the day's customers have gone without their package: those whose patience
## ran out, and those lose_customer() took.
var missed := 0
## How many customers have come out, not counting the part customer.
var spawned_count := 0

## A wave is shared among this many homes at most, unless they can't hold it.
const WAVE_HOMES := 2
## What customers look like, in the order they come out.
const LOOKS: Array[Character.Look] = [Character.Look.SPROUTS, Character.Look.HAIR, Character.Look.BOWLER]

var _rng := RandomNumberGenerator.new()
## Picks which orders are recipes, so _rng's rolls don't move.
var _recipe_rng := RandomNumberGenerator.new()
## Picks single items, so the orders don't move with how many homes are picked.
var _order_rng := RandomNumberGenerator.new()
## Picks how each wave splits into households.
var _household_rng := RandomNumberGenerator.new()
var _homes: Array[Home] = []
## Home → the Household waiting there, until the last of them is served or gone. Not typed,
## like _leaving: a home can be freed meanwhile.
var _households := {}
## Home → an Array of its earlier customers still floating off or going back in (until freed).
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
## How many orders have been picked today: the next one's number, from 0.
var _orders_picked := 0
## An order's number in the day → the recipe it's for, for the waves rolled so far
## (_recipe_for()): how many waves that is, and how many orders they have.
var _recipe_orders: Dictionary[int, DeliveryItem] = {}
var _recipe_waves := 0
var _recipe_wave_orders := 0
## The day's single items in the order they're dealt, how many have been, and the recipe
## its recipe orders are for (set_orders()). Empty and null: rolled.
var _bag: Array[DeliveryItem] = []
var _bag_dealt := 0
var _day_recipe: DeliveryItem
## Seconds since start() (stops counting after stop()).
var _elapsed := 0.0
## How many waves have come due or been called.
var _waves_out := 0
## Customers whose wave has come but who haven't come out yet, and the sizes of their
## households, the next to come out first.
var _held := 0
var _held_sizes := PackedInt32Array()
## How many of those households, the first ones, come out quietly, as their wave was
## called (call_wave()).
var _called := 0
## The sizes of each wave's households, for the waves split so far (_wave_split()).
var _splits: Array[PackedInt32Array] = []
## Today's part, its customer's order and when they come out, in seconds after start()
## (see set_part()).
var _part: CopterPart
var _part_order: DeliveryItem
var _part_time := 0.0
var _part_state := PartState.NONE
## Whether the part customer has come out.
var _part_out := false
## The home the part customer came out at, until someone else comes out there.
var _part_home: Home
## Picks the part customer's home and look, and the home of anyone whose own is taken
## because of them.
var _part_rng := RandomNumberGenerator.new()
## Home → the home its customer would have come out at without a part customer, for
## those who had to go to another.
var _meant_homes: Dictionary[Home, Home] = {}


func _ready() -> void:
	add_to_group(&"customer_spawners")
	set_seed(spawn_seed)
	# The homes build their doorsteps in their own _ready.
	_start.call_deferred()


## Sets spawn_seed and seeds the RNGs from it now (0 = random), for a seed set
## after _ready.
func set_seed(new_seed: int) -> void:
	spawn_seed = new_seed
	if spawn_seed != 0:
		_rng.seed = spawn_seed
		_recipe_rng.seed = hash([spawn_seed, "recipes"])
		_part_rng.seed = hash([spawn_seed, "part customer"])
		_order_rng.seed = hash([spawn_seed, "orders"])
		_household_rng.seed = hash([spawn_seed, "households"])
	else:
		_rng.randomize()
		_recipe_rng.randomize()
		_part_rng.randomize()
		_order_rng.randomize()
		_household_rng.randomize()
	_splits.clear()
	_recipe_orders.clear()
	_recipe_waves = 0
	_recipe_wave_orders = 0


## Gives the day its orders: customers who don't want a recipe get the items in
## [param bag] in turn (rolled from items once it's empty), and every recipe order is for
## [param recipe] (null: rolled). Call it before start(), and before or after set_seed().
func set_orders(bag: Array[DeliveryItem], recipe: DeliveryItem) -> void:
	_bag = bag.duplicate()
	_bag_dealt = 0
	_day_recipe = recipe


## Gives the day a customer who offers [param part], wants [param order] and comes out
## [param time] seconds after start(). Null: no part customer. Call it before start().
## Only with waves.
func set_part(part: CopterPart, order: DeliveryItem, time: float) -> void:
	_part = part
	_part_order = order
	_part_time = time
	_part_state = PartState.COMING if part else PartState.NONE


## set_part() with the day's recipe (set_orders(); without one, a random one) and a time
## between [param from] and [param to], picked by spawn_seed (so call set_seed() and
## set_orders() first).
func roll_part(part: CopterPart, from: float, to: float) -> void:
	# Not _part_rng: _ready may still seed that one again.
	var rng := RandomNumberGenerator.new()
	if spawn_seed != 0:
		rng.seed = hash([spawn_seed, "part order"])
	else:
		rng.randomize()
	var recipes := RecipeBook.book().recipes
	var order: DeliveryItem = null
	if not recipes.is_empty():
		# Rolled even when the day has its own, so the time doesn't move.
		order = recipes[rng.randi_range(0, recipes.size() - 1)]
	if _day_recipe:
		order = _day_recipe
	set_part(part, order, rng.randf_range(from, to))


## The part today's part customer offers, whatever has become of them. Null if there's
## none today.
func part_offer() -> CopterPart:
	return _part if _has_part() else null


## What the part customer wants, from set_part() until they're served or gone. Null
## after that, and if there's none today.
func part_order() -> DeliveryItem:
	if part_state() == PartState.COMING or part_customer() != null:
		return _part_order
	return null


## The part customer while they're outside waiting for their package, else null.
func part_customer() -> Character:
	if _part_state != PartState.WAITING:
		return null
	return _first_waiting(_part_home)


## How today's part customer is doing.
func part_state() -> PartState:
	return _part_state if _has_part() else PartState.NONE


## The homes customers come out at (post office excluded).
func get_homes() -> Array[Home]:
	return _homes


## The customers waiting now.
func waiting_customers() -> Array[Character]:
	var customers: Array[Character] = []
	for household: Household in _households.values():
		for customer: Variant in household.customers:
			if is_instance_valid(customer):
				customers.append(customer as Character)
	return customers


## The orders of the next customers to come out, first next: with waves, the
## held-over customers' and the whole next wave's; with none, order_preview.
## None with no items or after stop(). The part customer's isn't one (part_order()).
func upcoming_orders() -> Array[DeliveryItem]:
	var shown: Array[DeliveryItem] = []
	if _stopped or items.is_empty():
		return shown
	var count := _preview_count()
	if _has_waves():
		count = mini(count, _wave_customers() - spawned_count)
	_fill_upcoming()
	for i in mini(count, _upcoming.size()):
		shown.append(_upcoming[i])
	return shown


## upcoming_orders() by household, each an Array[DeliveryItem]: with waves, those held
## over, the next to come out first, then the next wave's as they'll come out. With none,
## everyone is alone.
func upcoming_households() -> Array[Array]:
	var orders := upcoming_orders()
	var sizes := PackedInt32Array()
	if _has_waves():
		sizes.append_array(_held_sizes)
		sizes.append_array(_wave_split(_waves_out))
	else:
		sizes.resize(orders.size())
		sizes.fill(1)
	var households: Array[Array] = []
	var first := 0
	for size in sizes:
		if first >= orders.size():
			break
		households.append(orders.slice(first, first + size))
		first += size
	return households


## How many respawns are counting down (no waves only).
func pending_count() -> int:
	return _pending.size()


## Customers (not households) whose wave has come but who couldn't come out yet for want
## of a free home. Each household comes out as soon as one frees.
func held_over() -> int:
	return _held


## The day's customers not yet served: those still to come out plus those
## waiting for a package (a customer who gave up is gone, so no longer
## counted). 0 once the day is done; with no waves, just those waiting.
func customers_left() -> int:
	var left := maxi(_wave_customers() - spawned_count, 0)
	if _has_part() and not _part_out:
		left += 1
	for customer in waiting_customers():
		if customer.wants_package():
			left += 1
	return left


## How much of its patience [param customer]'s household has left, from 1 (just landed, or still
## coming out) to 0 (their time is up, though a package on its way may hold them). 1 for
## one who waits forever, and for someone who isn't waiting here.
func patience_share(customer: Character) -> float:
	for household: Household in _households.values():
		if household.customers.has(customer):
			return household.share()
	return 1.0


## Starts spawning: with waves, any wave due at 0 s comes out at once; with
## none, waiting_count come out at once. Does nothing if already started.
func start() -> void:
	if _started:
		return
	if not _homes_found:
		_find_homes()
	_started = true
	if _has_waves():
		_update_part()
		_update_waves()
		return
	for i in _missing():
		if _spawn() == null:
			break


## Whether the first wave is over: the second one is out, by itself or called, or the first
## is and nobody from it is waiting for a package or held over. False before the first is out,
## and with no waves. The part customer isn't one of them.
func first_wave_over() -> bool:
	if _waves_out != 1:
		return _waves_out > 1
	return _held == 0 and not waiting_customers().any(func(customer: Character) -> bool:
		return customer.wants_package() and customer.offer == null)


## Whether call_wave() would bring the next wave out now: the first wave is out, one is
## still to come, and nobody is held over. Then either there's a free home for each of its
## households, whoever is still waiting at the others (the part customer's counts as taken),
## or nobody is waiting for a package at all. Never with no waves, or after stop().
func can_call_wave() -> bool:
	if not _started or _stopped or _waves_out == 0 or _waves_out >= wave_times.size() or _held > 0:
		return false
	if _wave_split(_waves_out).size() <= _free_homes().size():
		return true
	return not waiting_customers().any(func(customer: Character) -> bool: return customer.wants_package())


## Brings the whole next wave out now instead of at its own time. Households with no free
## home come out as homes free. Returns how many customers the wave has, or 0 if it can't
## be called (can_call_wave()).
func call_wave() -> int:
	if not can_call_wave():
		return 0
	var size := _wave_size(_waves_out)
	# First, so that no one called takes the home they need.
	_update_part()
	_hold_next_wave()
	_called = _held_sizes.size()
	_put_out_held()
	return size


## Stops the day: no more customers come out and pending respawns are
## dropped. The waiting customers stay on their doorsteps and can still be
## served, but nag no more. Only a household that has begun to go home goes on.
## all_done never fires after.
func stop() -> void:
	if not _stopped:
		# One who got their package this very frame is still served in time.
		_check_customers()
	_stopped = true
	if _part_state == PartState.COMING or _part_state == PartState.WAITING:
		_part_state = PartState.GONE
	_pending.clear()
	for nag in _nags():
		nag.stop()


## Whether stop() has been called.
func is_stopped() -> bool:
	return _stopped


## The day's customers in all: the sum of the waves' sizes, and the part customer if
## there's one today, even before they come out. 0 means endless.
func day_customers() -> int:
	return _wave_customers() + (1 if _has_part() else 0)


## The sum of the waves' sizes.
func _wave_customers() -> int:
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


## Whether today has a part customer, still to come or not.
func _has_part() -> bool:
	return _part != null and _has_waves()


## The size of wave [param index] (0 past the end of wave_sizes).
func _wave_size(index: int) -> int:
	return maxi(wave_sizes[index], 0) if index < wave_sizes.size() else 0


## With no waves: how many more customers to queue now (waiting + pending
## below waiting_count, capped by the homes).
func _missing() -> int:
	var waiting := 0
	for household: Household in _households.values():
		waiting += household.customers.size()
	var target := mini(waiting_count, _homes.size())
	return maxi(target - waiting - _pending.size(), 0)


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
	# Before their time moves on too: serving one can keep the others.
	_check_customers()
	_update_patience(delta)
	_check_customers()
	_update_giving_up(delta)
	if not _stopped:
		if _has_waves():
			_elapsed += delta
			# First, so that no one held over takes the home they need.
			_update_part()
			_update_waves()
		else:
			for i in _missing():
				_pending.append(respawn_delay)
			for i in range(_pending.size() - 1, -1, -1):
				_pending[i] -= delta
				if _pending[i] <= 0.0 and _spawn() != null:
					_pending.remove_at(i)
		_check_all_done()
	# Not typed: a home can be freed while its customer is leaving.
	for home: Variant in _leaving.keys():
		var there: Array = _leaving[home]
		var left := there.filter(func(customer: Variant) -> bool: return is_instance_valid(customer))
		if left.size() == there.size():
			continue
		if left.is_empty():
			_leaving.erase(home)
		else:
			_leaving[home] = left
		# Whoever went back in was its customer until now.
		if is_instance_valid(home):
			(home as Home).remove_customer(null)


## Seconds a household that wants [param orders] and offers [param offer] waits in all. INF
## with no patience set: forever.
func _patience_for(orders: Array[DeliveryItem], offer: CopterPart) -> float:
	if patience <= 0.0:
		return INF
	if offer:
		return patience + part_patience
	return patience + (recipe_patience if orders.any(_is_recipe) else 0.0)


## Whether [param wanted] is a recipe, not a single item (firewood is made like a recipe,
## but it's one of items).
func _is_recipe(wanted: DeliveryItem) -> bool:
	return wanted != null and not wanted.ingredients.is_empty() \
			and not items.any(func(item: DeliveryItem) -> bool: return DeliveryRules.same_item(item, wanted))


## Moves on the time of each household, and sends home those who have run out.
func _update_patience(delta: float) -> void:
	for home: Variant in _households.keys():
		var household: Household = _households.get(home)
		if household == null or not is_instance_valid(home):
			continue
		# A household leaving can end the day, and then no other goes.
		if _stopped and not household.is_leaving:
			continue
		var waiting := household.waiting()
		if waiting.is_empty():
			continue
		if patience <= 0.0:
			# Turned off since they came out.
			household.patience = INF
		if household.is_landed():
			household.waited += delta
		for customer in waiting:
			customer.has_patience = household.patience < INF
			customer.patience_share = household.share()
		if not household.is_over():
			continue
		var going := waiting.filter(func(customer: Character) -> bool: return customer.can_go_home())
		if going.is_empty():
			continue
		if not household.is_leaving and household.seconds_over() < door_hold_max \
				and waiting.any(func(customer: Character) -> bool: return _is_package_coming(home, customer)):
			continue
		_send_home(household, going)


## Whether a package that [param customer] at [param home] would take is in the air, or
## in the arms of an elf within door_hold_range of them.
func _is_package_coming(home: Home, customer: Character) -> bool:
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.is_queued_for_deletion() \
				or not DeliveryRules.goes_to(package, home, customer):
			continue
		if package.is_flying():
			return true
		var elf := _carrier_of(package) if package.in_arms else null
		if elf == null:
			continue
		var away := elf.global_position - customer.global_position
		if Vector2(away.x, away.z).length() <= door_hold_range:
			return true
	return false


## The elf with [param package] in its arms, or null. Not typed Elf: Elf refers to
## Package, which refers to this class.
func _carrier_of(package: Package) -> Node3D:
	var node := package.get_parent()
	while node:
		if node.is_in_group(&"players"):
			return node as Node3D
		node = node.get_parent()
	return null


## Puts the part customer out once they're due and a home is free.
func _update_part() -> void:
	if _part_state != PartState.COMING or _elapsed < _part_time:
		return
	var free := _free_homes()
	if free.is_empty() or character_scene == null:
		return
	_part_home = free[_part_rng.randi_range(0, free.size() - 1)]
	_part_state = PartState.WAITING
	_part_out = true
	var look := LOOKS[_part_rng.randi_range(0, LOOKS.size() - 1)]
	var household := _put_out(_part_home, [look], [_part_order], _part)
	customer_spawned.emit(household.customers[0], _part_home)


## Adds each wave now due to the households held over, and puts out as many of those as
## there are free homes.
func _update_waves() -> void:
	while _waves_out < wave_times.size() and _elapsed >= wave_times[_waves_out]:
		_hold_next_wave()
	_put_out_held()


## The next wave has come: its households join those held over, after the others.
func _hold_next_wave() -> void:
	_held += _wave_size(_waves_out)
	_held_sizes.append_array(_wave_split(_waves_out))
	_waves_out += 1


## Puts out as many of the households held over as there are free homes, in turn.
func _put_out_held() -> void:
	while not _held_sizes.is_empty():
		var home := _pick_home()
		if home == null:
			return
		var orders := _take_orders(_held_sizes[0])
		var quiet := _called > 0
		# Before anyone hears that they're out.
		_held -= orders.size()
		_held_sizes.remove_at(0)
		_called = maxi(_called - 1, 0)
		put_out_household(home, orders, quiet)


## The sizes of the households wave [param index] comes out in, biggest first. Empty past
## the last wave. Rolls each wave's the first time it's asked for, in turn.
func _wave_split(index: int) -> PackedInt32Array:
	if index >= wave_times.size():
		return PackedInt32Array()
	while _splits.size() <= index:
		_splits.append(_roll_split(_wave_size(_splits.size())))
	return _splits[index]


## One of the ways to share [param count] people among WAVE_HOMES homes or fewer, or if
## they can't hold them, among as few as can.
func _roll_split(count: int) -> PackedInt32Array:
	var most := maxi(household_max, 1)
	var fewest := ceili(float(count) / most)
	var ways: Array[PackedInt32Array] = []
	for homes in range(fewest, maxi(fewest, mini(WAVE_HOMES, count)) + 1):
		ways.append_array(_ways_to_share(count, most, homes))
	return ways[_household_rng.randi_range(0, ways.size() - 1)]


## Every way to share [param count] people among exactly [param homes] homes, with at least
## one and at most [param most] in each, biggest first.
static func _ways_to_share(count: int, most: int, homes: int) -> Array[PackedInt32Array]:
	var ways: Array[PackedInt32Array] = []
	if homes <= 0:
		if count == 0:
			ways.append(PackedInt32Array())
		return ways
	for first in range(mini(count, most), 0, -1):
		for rest in _ways_to_share(count - first, first, homes - 1):
			var way := PackedInt32Array([first])
			way.append_array(rest)
			ways.append(way)
	return ways


## With waves, emits all_done once every wave and the part customer have come out
## and no customer is held over or waiting.
func _check_all_done() -> void:
	if _all_done_sent or not _has_waves() or _part_state == PartState.COMING:
		return
	if _waves_out >= wave_times.size() and _held == 0 and _households.is_empty():
		_all_done_sent = true
		all_done.emit()


## Takes each customer served or gone off their household and home, and says who was served.
func _check_customers() -> void:
	for home: Variant in _households.keys():
		# A signal below can stop the day, which comes here again.
		var household: Household = _households.get(home)
		if household == null:
			continue
		var i := 0
		while i < household.customers.size():
			var entry: Variant = household.customers[i]
			if is_instance_valid(entry) and (entry as Character).wants_package():
				i += 1
				continue
			household.customers.remove_at(i)
			if household.customers.is_empty():
				_households.erase(home)
			if is_instance_valid(entry) and (entry as Character).has_package \
					and not household.is_leaving and not household.waiting().is_empty():
				household.give_time(served_time_back)
			_see_off(home, entry)


## [param entry], a customer at [param home], is served or gone (not typed: either may be
## freed).
func _see_off(home: Variant, entry: Variant) -> void:
	var customer: Character = entry if is_instance_valid(entry) else null
	if is_instance_valid(home):
		# One going back in is its customer until they're freed.
		if customer == null or not customer.is_going_home():
			(home as Home).remove_customer(customer)
		if customer and customer.has_package:
			(home as Home).repair_windows()
	if customer == null:
		_lose_part(home)
		return
	if not _leaving.has(home):
		_leaving[home] = []
	(_leaving[home] as Array).append(customer)
	if customer.has_package and not _stopped:
		if home == _part_home:
			_part_state = PartState.WON
		customer_served.emit(customer, home)


## The customer who was waiting at [param home] (not typed: it may be freed) is gone: if it
## was the part customer, the part is lost.
func _lose_part(home: Variant) -> void:
	if home == _part_home and _part_state == PartState.WAITING:
		_part_state = PartState.GONE


## Puts a new customer, alone, on a random free home's doorstep. Returns it, or null if no
## home is free.
func _spawn() -> Character:
	var home := _pick_home()
	if home == null:
		return null
	return put_out_household(home, _take_orders(1)).customers[0]


## A random free home for the next household, or null if none is free.
func _pick_home() -> Home:
	var free := _free_homes()
	if free.is_empty() or character_scene == null:
		return null
	var meant := _seed_homes()
	var home := meant[_rng.randi_range(0, meant.size() - 1)]
	if free.has(home):
		_meant_homes.erase(home)
	else:
		var other := free[_part_rng.randi_range(0, free.size() - 1)]
		_meant_homes[other] = home
		home = other
	return home


## Takes the next [param count] orders off the queue. Nulls with no items: any package will do.
func _take_orders(count: int) -> Array[DeliveryItem]:
	var orders: Array[DeliveryItem] = []
	for i in count:
		_fill_upcoming()
		orders.append(null if items.is_empty() else _upcoming.pop_front())
	_fill_upcoming()
	return orders


## Puts a customer out for each of [param orders] (null: they take any package) at
## [param home], which must be free: side by side, in that order, as one Household. They
## count in spawned_count. No sound if [param quiet].
func put_out_household(home: Home, orders: Array[DeliveryItem], quiet := false) -> Household:
	if home == _part_home:
		_part_home = null
	# In turn, not at random: neighbours look different.
	var looks: Array[Character.Look] = []
	for i in orders.size():
		looks.append(LOOKS[(spawned_count + i) % LOOKS.size()])
	var household := _put_out(home, looks, orders, null, quiet)
	spawned_count += orders.size()
	# Only now that they're all out. A copy, as a listener can change who's there.
	for customer: Character in household.customers.duplicate():
		customer_spawned.emit(customer, home)
	return household


## Puts a new household out at [param home]: a customer for each of [param orders], who
## looks like the one of [param looks] with the same index and offers [param offer] (null:
## no part). No sound if [param quiet].
func _put_out(home: Home, looks: Array[Character.Look], orders: Array[DeliveryItem],
		offer: CopterPart = null, quiet := false) -> Household:
	var household := Household.new()
	household.home = home
	household.patience = _patience_for(orders, offer)
	var already_waiting := _home_nags().size()
	for i in orders.size():
		var customer := character_scene.instantiate() as Character
		customer.is_customer = true
		customer.routine = Character.Routine.STAND
		customer.catches_throws = catches_throws
		customer.balloon_keeps_hat = true
		customer.show_wanted_icon = false
		customer.customer_cap_color = home.address_color()
		customer.look = looks[i]
		customer.wanted_item = orders[i]
		customer.offer = offer
		customer.household = household
		customer.has_patience = household.patience < INF
		get_parent().add_child(customer)
		if customer.nag:
			customer.nag.start(already_waiting)
			customer.nag.frantic = frantic
		customer.set_beat(home.customer_spot(i, orders.size()), Vector3.ZERO)
		customer.come_out(home.door_position())
		household.customers.append(customer)
	home.open_door()
	# A copy: someone going back in leaves the household before the home.
	home.customers = household.customers.duplicate()
	_households[home] = household
	# Its gap makes it one for a whole wave.
	if not quiet:
		Sfx.play(&"new_customers")
	return household


## The nags of the customers still waiting for a package.
func _nags() -> Array[CustomerNag]:
	var nags: Array[CustomerNag] = []
	for customer in waiting_customers():
		if customer.wants_package() and customer.nag:
			nags.append(customer.nag)
	return nags


## One nag for each household still waiting: that of the one who nags for them.
func _home_nags() -> Array[CustomerNag]:
	return _nags().filter(func(nag: CustomerNag) -> bool: return not nag.is_quiet())


## Passes frantic on to everyone waiting. Their next nags are spread out again, in
## the order they were due: from here on they all have the same interval, so any two
## that jumped together would go on doing it.
func _update_frantic() -> void:
	for nag in _nags():
		nag.frantic = frantic
	if not frantic:
		return
	var nags := _home_nags()
	nags.sort_custom(func(a: CustomerNag, b: CustomerNag) -> bool: return a.time_left() < b.time_left())
	for i in nags.size():
		nags[i].go_frantic(minf(nags[i].stagger, nags[i].interval_min / nags.size()) * (i + 1))


## Picks orders (rolled, or from the bag) until order_preview are
## queued, and at least one for the next customer.
func _fill_upcoming() -> void:
	if items.is_empty():
		return
	while _upcoming.size() < maxi(_preview_count(), 1):
		# Rolled even when the bag or a recipe replaces it, so the later rolls don't move.
		var order := items[_order_rng.randi_range(0, items.size() - 1)]
		# Not used: the homes picked stay the ones the seed gave when it rolled the orders too.
		_rng.randi_range(0, items.size() - 1)
		var recipe := _recipe_for(_orders_picked)
		if recipe:
			order = recipe
		elif _bag_dealt < _bag.size():
			order = _bag[_bag_dealt]
			_bag_dealt += 1
		_upcoming.append(order)
		_orders_picked += 1


## The recipe that order [param number] of the day (from 0) is for, or null for a
## single item. Rolls each wave's recipes the first time one of its orders is
## picked.
func _recipe_for(number: int) -> DeliveryItem:
	while _recipe_waves < wave_times.size() and number >= _recipe_wave_orders:
		_roll_recipes(_recipe_waves, _recipe_wave_orders)
		_recipe_wave_orders += _wave_size(_recipe_waves)
		_recipe_waves += 1
	return _recipe_orders.get(number)


## Picks which orders of wave [param wave], whose first is number [param first],
## are recipes, and which ones.
func _roll_recipes(wave: int, first: int) -> void:
	var recipes := RecipeBook.book().recipes
	if wave >= recipe_counts.size() or recipes.is_empty():
		return
	var numbers := range(first, first + _wave_size(wave))
	for i in clampi(recipe_counts[wave], 0, numbers.size()):
		var number: int = numbers.pop_at(_recipe_rng.randi_range(0, numbers.size() - 1))
		# Rolled even when the day has its own, so the later places don't move.
		var recipe := recipes[_recipe_rng.randi_range(0, recipes.size() - 1)]
		_recipe_orders[number] = _day_recipe if _day_recipe else recipe


## How many orders upcoming_orders() shows: with waves, the customers held over
## plus the next wave still to come (0 past the last); else order_preview.
func _preview_count() -> int:
	if _has_waves():
		return _held + _wave_size(_waves_out)
	return order_preview


func _free_homes() -> Array[Home]:
	var free: Array[Home] = []
	for home in _homes:
		if not is_instance_valid(home) or _households.has(home) or _leaving.has(home):
			continue
		if is_instance_valid(home.customer) and home.customer.wants_package():
			continue
		free.append(home)
	return free


## The homes that would be free now had there been no part customer: _free_homes()
## when there isn't one. Never fewer than there are really free.
func _seed_homes() -> Array[Home]:
	var taken := {}
	# Not typed: a home can be freed while its customer is leaving.
	for home: Variant in _households.keys() + _leaving.keys():
		if is_instance_valid(home) and home != _part_home:
			taken[_meant_homes.get(home, home)] = true
	var free: Array[Home] = []
	for home in _homes:
		if not is_instance_valid(home) or taken.has(home):
			continue
		# Someone who isn't this spawner's.
		if not _households.has(home) and is_instance_valid(home.customer) and home.customer.wants_package():
			continue
		free.append(home)
	return free


## Makes one customer waiting at [param home], the first, give up at once (a thief got
## away with their addressed package). False, and nothing happens, if no one
## there is still waiting for a package, or after stop().
func lose_customer(home: Home) -> bool:
	var customer := _first_waiting(home) if home and not _stopped else null
	if customer == null:
		return false
	_give_up(home, customer)
	return true


## The first of [param home]'s household still waiting for a package, or null.
## Not typed: it may be freed.
func _first_waiting(home: Variant) -> Character:
	var household: Household = _households.get(home)
	if household == null or household.waiting().is_empty():
		return null
	return household.waiting()[0]


## [param customer] at [param home] gives up: they complain and linger, then shrink
## away (_update_giving_up).
func _give_up(home: Home, customer: Character) -> void:
	customer.give_up()
	_giving_up.append([customer, 0.0])
	_count_missed(home, [customer])


## The patience of [param household] has run out: [param going], those of them on their
## feet, stomp back in at the door, which slams once for the household. The home is free
## once they're all freed.
func _send_home(household: Household, going: Array[Character]) -> void:
	var home := household.home
	var way_in := home.door_position()
	var others_on_their_way := home.customers.any(func(customer: Variant) -> bool:
			return is_instance_valid(customer) and (customer as Character).is_going_home())
	var seconds := 0.0
	for customer in going:
		customer.go_home(way_in)
		seconds = maxf(seconds, customer.go_home_time)
	if household.is_leaving and not others_on_their_way:
		# It has slammed behind the others already.
		home.open_door()
	else:
		home.let_in(seconds)
	household.is_leaving = true
	_count_missed(home, going)


## [param customers], who waited at [param home], have gone without their packages: missed
## goes up, a part they offered is lost, and customer_gave_up is emitted for each.
func _count_missed(home: Home, customers: Array[Character]) -> void:
	_lose_part(home)
	# All of them first: a listener may end the day on the first.
	missed += customers.size()
	for customer in customers:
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
			# Shrinking away: no more animation (it would reset the visual) or collisions.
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

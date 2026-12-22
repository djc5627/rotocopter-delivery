class_name PestSpawner
extends Node3D
## Sends pests (Pest) onto the board and keeps up to the day's number out.
##
## start_day() (Day calls it as the day starts) puts the day's pests out at
## once: max_for_day() of them, each already standing on a point of its route
## and patrolling (Pest.start with on_route), not coming in from an edge. The
## nth pest on a route stands on its point n (wrapped), so two on one beat
## start at opposite ends. After that, one more comes every spawn_interval
## seconds while fewer than max_for_day() are out, popping out at an edge.
## Pests leaving (Pest.State.LEAVING) don't count, so one that flees after
## dropping its item (Pest.drop_item) is replaced spawn_interval after it
## starts to flee.
##
## Without start_day() (a setup with no Day) it waits for the day's first
## customer (customer_spawner's customer_spawned) instead: the first pest
## comes first_delay seconds after that, from an edge, then one more every
## spawn_interval as above. No guard comes that way: only start_day() sends one.
##
## With a guard_route, start_day() also puts out one guard (guard_scene, a Pest
## too) after the day's pests, already standing on the route's first point. It
## turns to guard_facing while it pauses at each point. It isn't counted in
## max_for_day(), has no route_of(), and is never replaced: beaten, it's gone
## until the first start_day() after a clear().
##
## Each pest it sends, the guard too, gets its drop_item (null: they drop nothing).
##
## Each new pest takes the route (routes) with the fewest pests on it, ties
## picked by the spawner's own RandomNumberGenerator (seeded from spawn_seed,
## 0 = random; never the global randf()). Pest.start() puts it at the edge
## (edges) nearest that route's first point. routes, edges, guard_route and
## guard_facing are in WORLD space (not local to the spawner), as Pest takes
## them; LayoutLoader sets them. With no routes, none come but the guard.
##
## Pests are added as children of the spawner.
##
## With enabled off the countdown stays where it is (a customer heard while off
## still starts it). clear() sends every pest off (Pest.leave()) and waits for
## the next start_day() or first customer again.

## Emitted when a pest (or the guard) comes out, after Pest.start().
signal pest_came(pest: Pest)

## Off: no pests come (the countdown pauses).
@export var enabled := true
## The pest sent each time.
@export var pest_scene: PackedScene = preload("res://entities/hazards/pest/pest.tscn")
## The guard start_day() sends to guard_route.
@export var guard_scene: PackedScene = preload("res://entities/hazards/pest/guard.tscn")
## Most pests out at once, one per day (Monday first); past the end, the last.
## The guard isn't counted.
@export var max_by_day := PackedInt32Array([1, 1, 2, 2, 3])
## Seconds after the day's first customer before the first pest comes, when
## start_day() wasn't called (it puts the day's pests out at once).
@export_range(0.0, 600.0, 0.1) var first_delay := 5.0
## Seconds between pests after the first, until the day's maximum is out.
@export_range(0.0, 600.0, 0.1) var spawn_interval := 15.0
## Seed for picking routes; 0 picks a random one.
@export var spawn_seed := 0
## What each pest it sends drops when knocked over (Pest.drop_item); null
## for none. LayoutLoader sets it from the layout's pest_drop.
@export var drop_item: DeliveryItem
## Its customers: without start_day(), the first one out starts the countdown.
@export var customer_spawner: CustomerSpawner:
	set(value):
		_disconnect_customers()
		customer_spawner = value
		if is_inside_tree():
			_connect_customers()

## Pest routes (world space): each a loop of points.
var routes: Array[PackedVector3Array] = []
## Where pests come out of the trees and go back to (world space).
var edges := PackedVector3Array()
## The guard's beat (world space), a loop of points. Empty: no guard comes.
var guard_route := PackedVector3Array()
## The way (world, flat) the guard faces while it pauses at a point of its beat
## (Pest.pause_facing): away from what it guards, so an elf can sneak up to it.
## Zero: the way it walked in.
var guard_facing := Vector3.ZERO

var _rng := RandomNumberGenerator.new()
## The day index (set_day).
var _day := 0
## Whether the day has started for it (start_day(), or the day's first
## customer came out) since _ready or clear().
var _heard := false
## Seconds left before the next pest is due (counts only once _heard).
var _wait := 0.0
## Pest -> the index of its route in routes.
var _route_of := {}
## The last guard sent (may have been freed: see guard()).
var _guard: Pest
## Whether the day's guard has been sent since _ready or clear().
var _guard_sent := false


func _ready() -> void:
	set_seed(spawn_seed)
	_wait = first_delay
	_connect_customers()


## Sets the day (0 = Monday), which picks max_for_day().
func set_day(index: int) -> void:
	_day = index


## Sets spawn_seed and seeds the route-picking RNG from it now (0 = random).
func set_seed(new_seed: int) -> void:
	spawn_seed = new_seed
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()


## Most pests out at once today: max_by_day for the day, the last value past
## its end, 0 if it's empty.
func max_for_day() -> int:
	if max_by_day.is_empty():
		return 0
	return max_by_day[clampi(_day, 0, max_by_day.size() - 1)]


## Every pest of this spawner still about, leaving ones and the guard too.
func pests() -> Array[Pest]:
	var result: Array[Pest] = []
	for child in get_children():
		var pest := child as Pest
		if pest and not pest.is_queued_for_deletion():
			result.append(pest)
	return result


## The last guard sent, for as long as it's about: knocked over and leaving too
## (see Pest.state()). Null once it's freed, or if none has come.
func guard() -> Pest:
	if not is_instance_valid(_guard) or _guard.is_queued_for_deletion():
		return null
	return _guard


## The index in routes of [param pest]'s route, or -1 (the guard's too).
func route_of(pest: Pest) -> int:
	return _route_of.get(pest, -1)


## Seconds left before the next pest is due (counting only after the first
## customer).
func time_until_due() -> float:
	return _wait


## Whether the day has started for it since _ready or clear(): start_day(),
## or the day's first customer came out.
func heard_customer() -> bool:
	return _heard


## Starts the day: puts out pests until max_for_day() are out (not counting
## leaving ones), each already on its route and patrolling (see the class
## doc), then sends replacements one at a time every spawn_interval. Fills up
## even if a customer already started the countdown. Then it puts out the day's
## guard, unless that has been sent already since the last clear().
func start_day() -> void:
	_heard = true
	var out := _out_per_route()
	var total := 0
	for count in out:
		total += count
	while total < max_for_day():
		if not _send(out, true):
			break
		out = _out_per_route()
		total += 1
	_send_guard()
	_wait = spawn_interval


## Sends every pest off to its nearest edge, and waits for the next day's
## start_day() or first customer again.
func clear() -> void:
	for pest in pests():
		pest.leave()
	_heard = false
	_guard_sent = false
	_wait = first_delay


func _physics_process(delta: float) -> void:
	if not enabled or not _heard:
		return
	var out := _out_per_route()
	var total := 0
	for count in out:
		total += count
	if total >= max_for_day():
		return
	_wait = maxf(_wait - delta, 0.0)
	if _wait > 0.0:
		return
	if _send(out):
		_wait = spawn_interval


func _connect_customers() -> void:
	if customer_spawner and not customer_spawner.customer_spawned.is_connected(_on_customer_spawned):
		customer_spawner.customer_spawned.connect(_on_customer_spawned)


func _disconnect_customers() -> void:
	if customer_spawner and customer_spawner.customer_spawned.is_connected(_on_customer_spawned):
		customer_spawner.customer_spawned.disconnect(_on_customer_spawned)


func _on_customer_spawned(_customer: Character, _home: Home) -> void:
	if _heard:
		return
	_heard = true
	_wait = first_delay


## Pests out (not leaving) on each route, by route index.
func _out_per_route() -> Array[int]:
	var out: Array[int] = []
	out.resize(routes.size())
	out.fill(0)
	for pest: Variant in _route_of.keys():
		if not is_instance_valid(pest) or (pest as Pest).is_queued_for_deletion():
			_route_of.erase(pest)
			continue
		if (pest as Pest).state() == Pest.State.LEAVING:
			continue
		var index: int = _route_of[pest]
		if index >= 0 and index < out.size():
			out[index] += 1
	return out


## Sends a pest onto the route with the fewest pests ([param out] per route),
## ties picked at random. With [param on_route] it's put straight onto the
## route's point [code]out[route][/code] (the nth pest there on point n)
## instead of coming in from an edge. False if none could be sent.
func _send(out: Array[int], on_route := false) -> bool:
	if routes.is_empty():
		return false
	var fewest := out.min() as int
	var tied: Array[int] = []
	for i in out.size():
		if out[i] == fewest and not routes[i].is_empty():
			tied.append(i)
	if tied.is_empty():
		return false
	var route := tied[_rng.randi_range(0, tied.size() - 1)]
	var pest := _add_pest(pest_scene)
	if pest == null:
		return false
	_route_of[pest] = route
	pest.start(routes[route], edges, on_route, out[route])
	pest_came.emit(pest)
	return true


## Puts the day's guard on the first point of guard_route, once a day. It never
## uses _rng or _route_of, so the other pests come just as they would without it.
func _send_guard() -> void:
	if _guard_sent or guard_route.is_empty():
		return
	var pest := _add_pest(guard_scene)
	if pest == null:
		return
	_guard_sent = true
	_guard = pest
	pest.pause_facing = guard_facing
	pest.start(guard_route, edges, true)
	pest_came.emit(pest)


## A new pest from [param scene] with the drop_item, added as a child but not
## started. Null if [param scene] is null or isn't a Pest.
func _add_pest(scene: PackedScene) -> Pest:
	if scene == null:
		return null
	var node := scene.instantiate()
	var pest := node as Pest
	if pest == null:
		node.free()
		return null
	pest.drop_item = drop_item
	add_child(pest)
	return pest

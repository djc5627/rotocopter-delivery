class_name Day
extends Node
## Runs one day on the greybox board: a countdown, then a clock of
## day_length seconds while the day's customers come out in waves. The day
## ends when the clock runs out, or early when an elf rings the bell (DayBell), which
## only works once every wave is out and every customer has been served or has given up.
## Either way it's passed if at least minimum() customers were served, and lost if not.
## It also ends, at once and lost, when more customers have gone without their package than
## can_lose(), as the minimum can't be reached any more (too_many_missed()).
##
## While counting down (COUNTDOWN) the elves can walk but no customer or
## thief comes: in _ready it turns the thief spawner off (its first_delay then
## counts from the day's start, since its countdown pauses while off), and the
## customer spawner must have auto_start off (the level sets it). After
## countdown_time it starts the spawner, turns the thief spawner on, puts the
## day's pests out (PestSpawner.start_day()) and the day runs (RUNNING,
## day_started). At day_started every bin in group
## "item_bins" that regrows is full again (ItemBin.reset_stock()), and every
## tree in group "choppable_trees" is full again (ChoppableTree.reset()).
##
## While RUNNING the clock counts down from day_length (read live, so Run
## may set it after this node's _ready, and winning the horn makes the day longer
## there and then: RunBoosts). The day ends when it reaches 0, or
## early on a bell's rung. Every frame it tells the bells in group "day_bells" how many
## customers are left (_update_bells()). Those gone without their package are counted by
## the spawner (CustomerSpawner.missed). Deliveries' results count as
## served ("handed_over", "doorstep", "mailbox", "lawn") or thieves stopped
## ("thief", walked into, or "thief_bonk", a throw). It ticks after everything else
## in a frame, so a package handed over in the clock's very last one still counts.
##
## For the clock's last frantic_time seconds the waiting customers are frantic
## (CustomerSpawner.frantic). A day made longer calms them again until then.
##
## It hears the copter's horn as it hears the bells (_update_horns(), _on_honked()). The
## version "Freeze the town" freezes everything but the elves and what they do for freeze_time
## (freeze()): this clock, the customers' patience and waves (CustomerSpawner.frozen), every
## hazard in groups "pests" and "thieves" (Hazard.freeze_left) and their spawners. Serving, and
## ringing the bell for either of its jobs, still work. All of it is let go when the time is up
## and, before anything else, when the day ends.
## "Everything's ready" has every place things are gathered full at once (READY_PLACES,
## make_ready()), and freezes nothing.
##
## In group "days", which is how RunBoosts finds it.
##
## end_day() (once): OVER, the spawner stops (no more customers; those
## waiting stay where they are), whether the day is passed is decided for good, the
## thief spawner turns off, the pests walk off, day_ended is emitted, and results_delay
## later results_due. Nothing counts after the end.

## The countdown is over and the customers start coming.
signal day_started
## The day is over: the clock ran out, the bell was rung, or too many customers were
## missed. [param passed]:
## enough customers were served (passed()).
signal day_ended(passed: bool)
## results_delay after the end: time for the results screen.
signal results_due

enum State { COUNTDOWN, RUNNING, OVER }

## Served results from Deliveries.
const SERVED_RESULTS: Array[String] = ["handed_over", "doorstep", "mailbox", "lawn"]
## The groups a honk of "Everything's ready" calls make_ready() on. Each place sees for itself
## whether there's anything to do.
const READY_PLACES: Array[StringName] = [
	&"choppable_trees", &"fishing_spots", &"item_bins", &"firefly_glades",
]
## The number the countdown is counted from out loud, a tick a second. Any time before
## that is silent.
const COUNT_FROM := 3

## The board's customers; its auto_start must be off.
@export var spawner: CustomerSpawner
## The board's thieves: off until the day starts, and again after it ends.
@export var thief_spawner: ThiefSpawner
## The day's pests are put out on their routes as the day starts
## (PestSpawner.start_day()), and are sent off as it ends.
@export var pest_spawner: PestSpawner
## The board's delivery results (served, thieves stopped).
@export var deliveries: Deliveries
## Seconds of countdown before the day starts, the last ones counted "3, 2, 1"
## (COUNT_FROM). Read live: Run copies DayPlan.countdown_time here.
@export_range(0.0, 30.0, 0.1) var countdown_time := 3.0
## Seconds "Go!" shows once the day starts (read by the banner).
@export_range(0.0, 10.0, 0.05) var go_time := 0.8
## Seconds the day lasts, from "Go!" to the clock running out (Run copies
## DayPlan.day_length here).
@export_range(1.0, 1800.0, 1.0) var day_length := 300.0
## How many customers must be served to pass the day (Run
## copies DayPlan.min_served here). 0: any number passes. See minimum().
@export_range(0, 50) var min_served := 0
## How many of the day's last seconds the waiting customers nag as often as they
## can (CustomerSpawner.frantic).
@export_range(0.0, 600.0, 1.0) var frantic_time := 60.0
## Seconds after the day ends before the results screen is due.
@export_range(0.0, 30.0, 0.1) var results_delay := 2.0
## Seconds everything stands still after a honk of "Freeze the town".
@export_range(0.0, 120.0, 0.5) var freeze_time := 10.0

var state := State.COUNTDOWN
## Customers served during the day.
var served := 0
## Thieves knocked over during the day.
var thieves_stopped := 0

## Seconds of the countdown gone.
var _counted := 0.0
## The number the countdown last showed (0 before the first).
var _count_shown := 0
## Seconds since "Go!" (stops when the day ends).
var _elapsed := 0.0
## Seconds left before results_due (negative: not counting).
var _results_wait := -1.0
## Seconds left of a freeze (0: none).
var _freeze_left := 0.0
## Whether the day was passed, once it's over.
var _passed := false


func _ready() -> void:
	# After the elves and packages, so what they do in the last frame counts.
	process_physics_priority = 100
	add_to_group(&"days")
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
	if deliveries:
		deliveries.delivered.connect(_on_delivered)
	if spawner:
		spawner.customer_gave_up.connect(_on_customer_gave_up)
	day_started.connect(_on_day_started)


func _physics_process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			_counted += delta
			var left := countdown_left()
			if left <= 0.0:
				_start_day()
			elif ceili(left) != _count_shown and ceili(left) <= COUNT_FROM:
				_count_shown = ceili(left)
				Sfx.play(&"count_tick")
		State.RUNNING when is_frozen():
			_set_freeze(_freeze_left - delta)
		State.RUNNING:
			_elapsed += delta
			if _elapsed >= day_length:
				_elapsed = day_length
				end_day()
			else:
				_update_frantic()
		State.OVER:
			if _results_wait >= 0.0:
				_results_wait -= delta
				if _results_wait <= 0.0:
					_results_wait = -1.0
					results_due.emit()
	_update_bells()
	_update_horns()


## Seconds of countdown left (0 once the day has started).
func countdown_left() -> float:
	return maxf(countdown_time - _counted, 0.0) if state == State.COUNTDOWN else 0.0


## Seconds left on the day's clock: day_length during the countdown, then
## counting down to 0; it stops where it was when the day ends.
func time_left() -> float:
	if state == State.COUNTDOWN:
		return day_length
	return maxf(day_length - _elapsed, 0.0)


## Skips the countdown and starts the day now (for tests). Does nothing once
## the day has started.
func start_now() -> void:
	if state == State.COUNTDOWN:
		_start_day()


## Ends the day: the spawner stops, thieves stop coming, day_ended is emitted
## and results_due follows after results_delay. Only once. With [param force_pass] it's
## passed whatever was served (the debug skip).
func end_day(force_pass := false) -> void:
	if state == State.OVER:
		return
	state = State.OVER
	# Before the pests are sent off.
	_set_freeze(0.0)
	if spawner:
		spawner.stop()
	_passed = force_pass or served >= minimum()
	Sfx.play(&"day_won" if _passed else &"day_lost")
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
		pest_spawner.clear()
	_update_bells()
	_update_horns()
	_results_wait = results_delay
	day_ended.emit(_passed)
	if results_delay <= 0.0:
		_results_wait = -1.0
		results_due.emit()


## Has the clock, the customers' patience and waves, the pests and the raider stand still for
## [param seconds] (see the class doc). Only while the day runs. During a freeze the longer one
## counts.
func freeze(seconds: float) -> void:
	if state == State.RUNNING and seconds > _freeze_left:
		_set_freeze(seconds)


## Whether everything but the elves stands still now.
func is_frozen() -> bool:
	return _freeze_left > 0.0


## Seconds left of that.
func freeze_left() -> float:
	return _freeze_left


## How many customers must be served to pass: min_served, but never more than the day
## has, so every day can be passed.
func minimum() -> int:
	return clampi(min_served, 0, day_customers())


## Whether enough customers have been served to pass the day: so far while it runs,
## and how it ended once it's over.
func passed() -> bool:
	return _passed if state == State.OVER else served >= minimum()


## How many of the day's customers can go without their package with the minimum still
## in reach, counted from the whole day. Everyone, with no minimum.
func can_lose() -> int:
	return day_customers() - minimum()


## can_lose() less those missed so far: 0 when nobody else may leave, and below 0 once
## too many have.
func can_still_lose() -> int:
	return can_lose() - (spawner.missed if spawner else 0)


## Whether so many customers have been missed that the minimum can't be reached. Never
## with no minimum.
func too_many_missed() -> bool:
	return minimum() > 0 and can_still_lose() < 0


## The day's customers in all (0 with no spawner or no waves).
func day_customers() -> int:
	return spawner.day_customers() if spawner else 0


## The day's customers not yet served (CustomerSpawner.customers_left()).
func customers_left() -> int:
	return spawner.customers_left() if spawner else 0


## The share of the day's clock gone: 0 during the countdown, the time
## elapsed over day_length while running, and 1 once the day has ended,
## however early.
func day_progress() -> float:
	match state:
		State.COUNTDOWN:
			return 0.0
		State.OVER:
			return 1.0
	return clampf(_elapsed / maxf(day_length, 0.001), 0.0, 1.0)


func _start_day() -> void:
	_elapsed = 0.0
	state = State.RUNNING
	Sfx.play(&"go")
	_update_frantic()
	if spawner:
		spawner.start()
	if thief_spawner:
		thief_spawner.enabled = true
	if pest_spawner:
		pest_spawner.enabled = true
		pest_spawner.start_day()
	day_started.emit()


func _update_frantic() -> void:
	if spawner:
		spawner.frantic = time_left() <= frantic_time


## Every day starts fresh: each bin in group "item_bins" that regrows full
## again (ItemBin.reset_stock()), and each tree in group "choppable_trees" full
## again (ChoppableTree.reset()).
func _on_day_started() -> void:
	get_tree().call_group(&"item_bins", &"reset_stock")
	get_tree().call_group(&"choppable_trees", &"reset")


## Tells every bell how many customers are left and whether the next can be called, and listens for it being rung. Looked
## up each time, since the post office comes with the layout. Out of use once the day is
## over, and on a day without waves, which has no last customer.
func _update_bells() -> void:
	for node in get_tree().get_nodes_in_group(&"day_bells"):
		var bell := node as DayBell
		if bell == null:
			continue
		if not bell.rung.is_connected(_on_bell_rung):
			bell.rung.connect(_on_bell_rung.bind(bell))
		bell.left = customers_left() if state != State.OVER and day_customers() > 0 else -1
		bell.can_call = state == State.RUNNING and spawner != null and spawner.can_call_wave()


## Everything has [param left] seconds to stand still, or is let go at 0. Every frame of a
## freeze, so whatever comes out meanwhile stands still too.
func _set_freeze(left: float) -> void:
	_freeze_left = left if left > 0.0001 else 0.0
	if spawner:
		spawner.frozen = is_frozen()
	if thief_spawner:
		thief_spawner.frozen = is_frozen()
	if pest_spawner:
		pest_spawner.frozen = is_frozen()
	for group: StringName in [&"pests", &"thieves"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Hazard:
				(node as Hazard).freeze_left = _freeze_left


## Tells every horn whether the day is running, and listens for it being honked. Looked up each
## time, as the bells are.
func _update_horns() -> void:
	for node in get_tree().get_nodes_in_group(CopterHorn.GROUP):
		var horn := node as CopterHorn
		if horn == null:
			continue
		if not horn.honked.is_connected(_on_honked):
			horn.honked.connect(_on_honked)
		horn.day_on = state == State.RUNNING


## The horn was honked, as [param version]. What each one does to the day goes here.
func _on_honked(version: StringName) -> void:
	if state != State.RUNNING:
		return
	match version:
		&"freeze":
			freeze(freeze_time)
		&"ready":
			for group in READY_PLACES:
				get_tree().call_group(group, &"make_ready")


## [param bell] has been rung: it ends the day with nobody left, or else calls the next wave,
## which pays a little for each customer (Deliveries.pay_call).
func _on_bell_rung(bell: DayBell) -> void:
	if state != State.RUNNING:
		return
	if customers_left() <= 0:
		end_day()
		return
	var called := spawner.call_wave() if spawner else 0
	if called > 0 and deliveries:
		deliveries.pay_call(called, bell.global_position)
	_update_bells()


## missed has gone up already.
func _on_customer_gave_up(_customer: Character, _home: Home) -> void:
	if state == State.RUNNING and too_many_missed():
		end_day()


func _on_delivered(result: String, _home: Home, _position: Vector3) -> void:
	if state != State.RUNNING:
		return
	if result in SERVED_RESULTS:
		served += 1
	elif result == "thief" or result == "thief_bonk":
		thieves_stopped += 1

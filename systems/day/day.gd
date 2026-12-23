class_name Day
extends Node
## Runs one day on the greybox board: a countdown, then a clock of
## day_length seconds while the day's customers come out in waves. The day
## ends early by the bell (every wave out and every customer served), or when
## the clock runs out: out of time if anyone is still waiting or still to come.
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
## may set it after this node's _ready). The spawner's all_done (the bell)
## ends the day as a pass. When the clock reaches 0 the day ends; it is out
## of time (out_of_time) if the spawner still has customers left (waiting,
## held over or still to come), else a pass. Customers giving up
## (spawner.customer_gave_up) don't count. Deliveries' results count as
## served ("handed_over", "doorstep", "mailbox", "lawn") or thieves stopped
## ("thief", walked into, or "thief_bonk", a throw).
##
## For the clock's last frantic_time seconds the waiting customers are frantic
## (CustomerSpawner.frantic).
##
## end_day() (once): OVER, the spawner stops (no more customers; those
## waiting stay where they are), the thief spawner turns off, the pests walk
## off, day_ended is emitted, and results_delay later results_due. Nothing
## counts after the end.

## The countdown is over and the customers start coming.
signal day_started
## The day is over: the clock ran out with customers unserved
## ([param out_of_time]), or the bell.
signal day_ended(out_of_time: bool)
## results_delay after the end: time for the results screen.
signal results_due

enum State { COUNTDOWN, RUNNING, OVER }

## Served results from Deliveries.
const SERVED_RESULTS: Array[String] = ["handed_over", "doorstep", "mailbox", "lawn"]

## The board's customers; its auto_start must be off.
@export var spawner: CustomerSpawner
## The board's thieves: off until the day starts, and again after it ends.
@export var thief_spawner: ThiefSpawner
## The day's pests are put out on their routes as the day starts
## (PestSpawner.start_day()), and are sent off at the bell.
@export var pest_spawner: PestSpawner
## The board's delivery results (served, thieves stopped).
@export var deliveries: Deliveries
## Seconds of countdown ("3, 2, 1") before the day starts.
@export_range(0.0, 30.0, 0.1) var countdown_time := 3.0
## Seconds "Go!" shows once the day starts (read by the banner).
@export_range(0.0, 10.0, 0.05) var go_time := 0.8
## Seconds the day lasts, from "Go!" to the clock running out (Run copies
## DayPlan.day_length here).
@export_range(1.0, 1800.0, 1.0) var day_length := 300.0
## How many of the day's last seconds the waiting customers nag as often as they
## can (CustomerSpawner.frantic).
@export_range(0.0, 600.0, 1.0) var frantic_time := 60.0
## Seconds after the day ends before the results screen is due.
@export_range(0.0, 30.0, 0.1) var results_delay := 2.0

var state := State.COUNTDOWN
## Customers served during the day.
var served := 0
## Thieves knocked over during the day.
var thieves_stopped := 0
## Whether the day ended by the clock running out with customers unserved
## (valid once OVER).
var out_of_time := false

var _countdown := 0.0
## The number the countdown last showed (0 before the first).
var _count_shown := 0
## Seconds since "Go!" (stops when the day ends).
var _elapsed := 0.0
## Seconds left before results_due (negative: not counting).
var _results_wait := -1.0


func _ready() -> void:
	_countdown = countdown_time
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
	if spawner:
		spawner.all_done.connect(_on_all_done)
	if deliveries:
		deliveries.delivered.connect(_on_delivered)
	day_started.connect(_on_day_started)


func _physics_process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			_countdown = maxf(_countdown - delta, 0.0)
			if _countdown <= 0.0:
				_start_day()
			elif ceili(_countdown) != _count_shown:
				_count_shown = ceili(_countdown)
				Sfx.play(&"count_tick")
		State.RUNNING:
			_elapsed += delta
			if _elapsed >= day_length:
				_elapsed = day_length
				end_day(spawner != null and spawner.customers_left() > 0)
			else:
				_update_frantic()
		State.OVER:
			if _results_wait >= 0.0:
				_results_wait -= delta
				if _results_wait <= 0.0:
					_results_wait = -1.0
					results_due.emit()


## Seconds of countdown left (0 once the day has started).
func countdown_left() -> float:
	return _countdown if state == State.COUNTDOWN else 0.0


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


## Ends the day ([param out_of_time_now]: the clock ran out with customers
## unserved, else a pass): the spawner stops, thieves stop coming, day_ended
## is emitted and results_due follows after results_delay. Only once.
func end_day(out_of_time_now: bool) -> void:
	if state == State.OVER:
		return
	state = State.OVER
	_countdown = 0.0
	out_of_time = out_of_time_now
	Sfx.play(&"day_lost" if out_of_time_now else &"day_won")
	if spawner:
		spawner.stop()
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
		pest_spawner.clear()
	_results_wait = results_delay
	day_ended.emit(out_of_time_now)
	if results_delay <= 0.0:
		_results_wait = -1.0
		results_due.emit()


## The day's customers in all (0 with no spawner or no waves).
func day_customers() -> int:
	return spawner.day_customers() if spawner else 0


## The day's customers not yet served (CustomerSpawner.customers_left()).
func customers_left() -> int:
	return spawner.customers_left() if spawner else 0


## The share of the day's clock gone: 0 during the countdown, the time
## elapsed over day_length while running, and 1 once the day has ended
## (out of time or an early bell).
func day_progress() -> float:
	match state:
		State.COUNTDOWN:
			return 0.0
		State.OVER:
			return 1.0
	return clampf(_elapsed / maxf(day_length, 0.001), 0.0, 1.0)


func _start_day() -> void:
	_countdown = 0.0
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


func _on_all_done() -> void:
	if state == State.RUNNING:
		end_day(false)


func _on_delivered(result: String, _home: Home, _position: Vector3) -> void:
	if state != State.RUNNING:
		return
	if result in SERVED_RESULTS:
		served += 1
	elif result == "thief" or result == "thief_bonk":
		thieves_stopped += 1

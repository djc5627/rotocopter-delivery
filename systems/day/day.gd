class_name Day
extends Node
## Runs one day on the greybox board: a countdown, then the day's customers,
## ended by the bell (every customer served or gone) or by max_strikes
## strikes.
##
## While counting down (COUNTDOWN) the elves can walk but no customer or
## thief comes: in _ready it turns the thief spawner off (its first_delay then
## counts from the day's start, since its countdown pauses while off), and the
## customer spawner must have auto_start off (the level sets it). After
## countdown_time it starts the spawner, turns the thief spawner on and the
## day runs (RUNNING, day_started). At day_started every bin in group
## "item_bins" goes back to its start stock (ItemBin.reset_stock()), and every
## elf in group "players" has its bag (its "Bag" child, an ElfBag) emptied.
##
## While RUNNING, each customer who gives up (spawner.customer_gave_up: their
## patience ran out, or a thief got away with their package) is a strike
## (strike_added); the max_strikes-th ends the day (out of strikes). The
## spawner's all_done (the bell) ends it too. Deliveries' results count
## as served ("handed_over", "doorstep", "mailbox", "lawn") or thieves
## stopped ("thief", walked into, or "thief_bonk", a throw).
##
## end_day() (once): OVER, the spawner stops (no more customers, patience
## stops), the thief spawner turns off, day_ended is emitted, and
## results_delay later results_due. Nothing counts after the end.

## The countdown is over and the customers start coming.
signal day_started
## A customer gave up: [param strikes] is the day's strikes now.
signal strike_added(strikes: int)
## The day is over: by the third strike ([param out_of_strikes]) or the bell.
signal day_ended(out_of_strikes: bool)
## results_delay after the end: time for the results screen.
signal results_due

enum State { COUNTDOWN, RUNNING, OVER }

## Served results from Deliveries.
const SERVED_RESULTS: Array[String] = ["handed_over", "doorstep", "mailbox", "lawn"]

## The board's customers; its auto_start must be off.
@export var spawner: CustomerSpawner
## The board's thieves: off until the day starts, and again after it ends.
@export var thief_spawner: ThiefSpawner
## Pests come out once the day starts (after its first customer), and are
## sent off at the bell.
@export var pest_spawner: PestSpawner
## The board's delivery results (served, thieves stopped).
@export var deliveries: Deliveries
## Seconds of countdown ("3, 2, 1") before the day starts.
@export_range(0.0, 30.0, 0.1) var countdown_time := 3.0
## Seconds "Go!" shows once the day starts (read by the banner).
@export_range(0.0, 10.0, 0.05) var go_time := 0.8
## Customers lost that end the day.
@export_range(1, 20) var max_strikes := 3
## Seconds after the day ends before the results screen is due.
@export_range(0.0, 30.0, 0.1) var results_delay := 2.0

var state := State.COUNTDOWN
## Customers who gave up during the day.
var strikes := 0
## Customers served during the day.
var served := 0
## Thieves knocked over during the day.
var thieves_stopped := 0
## Whether the day ended by running out of strikes (valid once OVER).
var out_of_strikes := false

var _countdown := 0.0
## Seconds left before results_due (negative: not counting).
var _results_wait := -1.0


func _ready() -> void:
	_countdown = countdown_time
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
	if spawner:
		spawner.customer_gave_up.connect(_on_customer_gave_up)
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
		State.OVER:
			if _results_wait >= 0.0:
				_results_wait -= delta
				if _results_wait <= 0.0:
					_results_wait = -1.0
					results_due.emit()


## Seconds of countdown left (0 once the day has started).
func countdown_left() -> float:
	return _countdown if state == State.COUNTDOWN else 0.0


## Skips the countdown and starts the day now (for tests). Does nothing once
## the day has started.
func start_now() -> void:
	if state == State.COUNTDOWN:
		_start_day()


## Ends the day ([param out_of_strikes_now]: by the third strike, else the
## bell): the spawner stops, thieves stop coming, day_ended is emitted and
## results_due follows after results_delay. Only once.
func end_day(out_of_strikes_now: bool) -> void:
	if state == State.OVER:
		return
	state = State.OVER
	_countdown = 0.0
	out_of_strikes = out_of_strikes_now
	if spawner:
		spawner.stop()
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
		pest_spawner.clear()
	_results_wait = results_delay
	day_ended.emit(out_of_strikes_now)
	if results_delay <= 0.0:
		_results_wait = -1.0
		results_due.emit()


## The day's customers in all (0 with no spawner or no phases).
func day_customers() -> int:
	return spawner.day_customers() if spawner else 0


## Customers still to serve or lose before the bell (not below 0).
func customers_to_go() -> int:
	return maxi(day_customers() - served - strikes, 0)


## The share of the day's customers served or lost: 0 before the day starts,
## 1 at the bell.
func day_progress() -> float:
	var total := day_customers()
	if state == State.COUNTDOWN or total <= 0:
		return 0.0
	return clampf(1.0 - float(customers_to_go()) / total, 0.0, 1.0)


func _start_day() -> void:
	_countdown = 0.0
	state = State.RUNNING
	if spawner:
		spawner.start()
	if thief_spawner:
		thief_spawner.enabled = true
	if pest_spawner:
		pest_spawner.enabled = true
	day_started.emit()


## Every day starts fresh: each bin in group "item_bins" back to its start
## stock (ItemBin.reset_stock()), and each player's bag emptied.
func _on_day_started() -> void:
	get_tree().call_group(&"item_bins", &"reset_stock")
	for node in get_tree().get_nodes_in_group(&"players"):
		var bag := node.get_node_or_null(^"Bag") as ElfBag
		if bag:
			bag.clear()


func _on_customer_gave_up(_customer: Character, _home: Home) -> void:
	if state != State.RUNNING:
		return
	strikes += 1
	strike_added.emit(strikes)
	if strikes >= max_strikes:
		end_day(true)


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

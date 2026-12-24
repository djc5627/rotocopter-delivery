class_name Day
extends Node
## Runs one day on the greybox board: a countdown, then a clock of
## day_length seconds while the day's customers come out in waves. The day
## ends when the clock runs out, or early when an elf rings the bell (DayBell), which
## only works once every wave is out and every customer has been served or has given up.
## It never ends by itself before that. Either way it's passed if at least minimum()
## customers were served, and lost if not.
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
## customers are left (_update_bells()). Customers giving up
## (spawner.customer_gave_up) don't count. Deliveries' results count as
## served ("handed_over", "doorstep", "mailbox", "lawn") or thieves stopped
## ("thief", walked into, or "thief_bonk", a throw). It ticks after everything else
## in a frame, so a package handed over in the clock's very last one still counts.
##
## Serving more than the minimum earns up to MAX_STARS stars (star_count(),
## stars_at()).
##
## For the clock's last frantic_time seconds the waiting customers are frantic
## (CustomerSpawner.frantic). A day made longer calms them again until then.
##
## In group "days", which is how RunBoosts finds it.
##
## end_day() (once): OVER, the spawner stops (no more customers; those
## waiting stay where they are), whether the day is passed is decided for good, the
## thief spawner turns off, the pests walk off, day_ended is emitted, and results_delay
## later results_due. Nothing counts after the end.

## The countdown is over and the customers start coming.
signal day_started
## The day is over: the clock ran out, or the bell was rung. [param passed]:
## enough customers were served (passed()).
signal day_ended(passed: bool)
## results_delay after the end: time for the results screen.
signal results_due

enum State { COUNTDOWN, RUNNING, OVER }

## Served results from Deliveries.
const SERVED_RESULTS: Array[String] = ["handed_over", "doorstep", "mailbox", "lawn"]
## The number the countdown is counted from out loud, a tick a second. Any time before
## that is silent.
const COUNT_FROM := 3
## The most stars a day can earn.
const MAX_STARS := 3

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
## DayPlan.day_length here, and RunBoosts adds the horn's seconds).
@export_range(1.0, 1800.0, 1.0) var day_length := 300.0
## How many customers must be served to pass the day, the part customer included (Run
## copies DayPlan.min_served here). 0: any number passes, and there are no stars. See
## minimum().
@export_range(0, 50) var min_served := 0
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

## Seconds of the countdown gone.
var _counted := 0.0
## The number the countdown last showed (0 before the first).
var _count_shown := 0
## Seconds since "Go!" (stops when the day ends).
var _elapsed := 0.0
## Seconds left before results_due (negative: not counting).
var _results_wait := -1.0
## Whether the day was passed, once it's over.
var _passed := false
## Whether it was passed whatever was served (end_day()).
var _forced := false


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
## passed whatever was served, with at least one star (the debug skip).
func end_day(force_pass := false) -> void:
	if state == State.OVER:
		return
	state = State.OVER
	if spawner:
		spawner.stop()
	_forced = force_pass
	_passed = force_pass or served >= minimum()
	Sfx.play(&"day_won" if _passed else &"day_lost")
	if thief_spawner:
		thief_spawner.enabled = false
	if pest_spawner:
		pest_spawner.enabled = false
		pest_spawner.clear()
	_update_bells()
	_results_wait = results_delay
	day_ended.emit(_passed)
	if results_delay <= 0.0:
		_results_wait = -1.0
		results_due.emit()


## How many customers must be served to pass: min_served, but never more than the day
## has, so every day can be passed.
func minimum() -> int:
	return clampi(min_served, 0, day_customers())


## Whether enough customers have been served to pass the day: so far while it runs,
## and how it ended once it's over.
func passed() -> bool:
	return _passed if state == State.OVER else served >= minimum()


## How many must be served for [param stars] stars (1 to MAX_STARS): the minimum for one,
## half of the rest for two (rounded up), and all but one customer for three, but never
## fewer than for two. 0 with no minimum: there are no stars.
func stars_at(stars: int) -> int:
	var least := minimum()
	if least <= 0 or stars <= 0:
		return 0
	if stars == 1:
		return least
	var total := day_customers()
	var two := least + ceili((total - least) / 2.0)
	return two if stars == 2 else maxi(total - 1, two)


## The stars earned so far, 0 to MAX_STARS. None on a lost day or with no minimum. At
## least one if end_day() was told to pass it.
func star_count() -> int:
	if state == State.OVER and not _passed:
		return 0
	var stars := 0
	while stars < MAX_STARS and minimum() > 0 and served >= stars_at(stars + 1):
		stars += 1
	return maxi(stars, 1) if _forced else stars


## How many must be served for the next star: the minimum while below it. 0 when there's
## none left to earn (all three, or no minimum).
func next_star_at() -> int:
	for stars in range(1, MAX_STARS + 1):
		if served < stars_at(stars):
			return stars_at(stars)
	return 0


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


## Tells every bell how many customers are left, and listens for it being rung. Looked
## up each time, since the post office comes with the layout. Out of use once the day is
## over, and on a day without waves, which has no last customer.
func _update_bells() -> void:
	for node in get_tree().get_nodes_in_group(&"day_bells"):
		var bell := node as DayBell
		if bell == null:
			continue
		if not bell.rung.is_connected(_on_bell_rung):
			bell.rung.connect(_on_bell_rung)
		bell.left = customers_left() if state != State.OVER and day_customers() > 0 else -1


func _on_bell_rung() -> void:
	if state == State.RUNNING and customers_left() <= 0:
		end_day()


func _on_delivered(result: String, _home: Home, _position: Vector3) -> void:
	if state != State.RUNNING:
		return
	if result in SERVED_RESULTS:
		served += 1
	elif result == "thief" or result == "thief_bonk":
		thieves_stopped += 1

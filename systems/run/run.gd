class_name Run
extends Node
## Plays today's day of the run (RunState) on the board.
##
## In _ready it starts a new run if none is going (or today is past the
## plan's end), then applies today's DayPlan before Day starts the day:
## the Day's countdown_time, day_length and min_served, the CustomerSpawner's wave_times, wave_sizes,
## recipe_counts, household_max, patience and seed (RunState.day_seed()), what they order (items and set_orders(), from
## DayDemand), which bins are shut (ItemBin.shut_for_day()), the customer who offers
## today's copter part (RunState.todays_offer(), roll_part()), the ThiefSpawner's
## first_delay and interval (set_delays) and seed (today's seed + 1), and Deliveries' score,
## which starts at the run total before today so everything reading
## deliveries.score shows the run total. The spawners may already be ready,
## so their RNGs are re-seeded too.
##
## The run's cards change today's from the morning after they're picked. With the fragile
## card every package sealed today is fragile (Package.seal_fragile) and customers reach for
## a throw (CustomerSpawner.catches_throws). Friday's trouble, picked on Thursday evening, is
## more pests (PestSpawner.extra), more customers in one wave with the same minimum, or a
## shorter day whose waves come sooner by the same share (_todays_plan()).
##
## The board's SideJobs are told today's jobs (RunState.todays_jobs()).
##
## When Day ends, the day is recorded in RunState (finish_day). A passed day's stars, one for
## each side job won, are kept there too, and each adds star_bonus to the run's money (not to
## deliveries.score, which is what the deliveries made). If that day's part customer wasn't
## served, the part is the run's all the same, as scrap (scrap_earned()), but for the last
## day. It helps from the next morning. Passing the plan's last day ends
## the run (is_week_done(), run_ended); after any other it goes on, with the evening's
## screens (Evening advances RunState).
##
## While the day runs it notes who plays (RunState.note_played()): each elf whose player has
## walked it, or pressed Grab or Use. As the week is won, before run_ended, it works out how
## far the copter flies (FlightPlan) and saves the miles (MilesFlown), unless it's a debug
## run (RunState.is_debug_run()).
##
## A lost day, whichever it is, ends the run (is_lost(), run_lost): no stars, no
## bonus, no scrap part, and RunState.running is off, so the next board starts a new run.
##
## start_over() (the pause menu's "Start over") drops the run at any time for a new
## one. It's in the group "runs", so the menu finds it.

## The week is won: its last day was passed.
signal run_ended
## The run is over: too few customers were served today (Day.passed()).
signal run_lost
## start_over() dropped the run for a new one, just before the reload.
signal started_over

## The run's days, in order.
@export var plan: RunPlan
## The board's day: today's length; its end is recorded.
@export var day: Day
## The board's customers: today's waves, patience, part customer and seed.
@export var spawner: CustomerSpawner
## The board's thieves: today's delays and seed.
@export var thief_spawner: ThiefSpawner
## Gets the day (how many pests) and a seed for its routes.
@export var pest_spawner: PestSpawner
## The board's score: starts at the run total before today.
@export var deliveries: Deliveries
## Money ($) each side job won pays as the day ends, if it's passed.
@export_range(0, 200) var star_bonus := 20

@export_group("Friday's trouble")
## "More enemies": how many more small enemies are out at once (PestSpawner.extra).
@export_range(0, 20) var more_enemies := 2
## "Rush hour": how many more customers come, and in which wave (from 1), early enough to
## serve them. The last wave on a day with fewer.
@export_range(0, 20) var rush_customers := 3
@export_range(1, 20) var rush_wave := 4
## "Short day": how many seconds shorter the day is.
@export_range(0.0, 600.0, 1.0) var short_day_seconds := 60.0
@export_group("")

## Seed for a run this node starts (0 = random). For tests.
@export var new_run_seed := 0
## Off in tests: start_over() doesn't reload the board.
@export var reload_on_start_over := true

## The run total before today (deliveries.score when the day started).
var _start_score := 0
var _week_done := false
var _lost := false
var _recorded := false
## Worked out once, as the day starts.
var _favourite: DeliveryItem
## Today's part, asked for once, as the day starts.
var _part: CopterPart
## Whether today earned it as scrap.
var _earned_scrap := false


func _enter_tree() -> void:
	# Before any _ready, so the pause menu's sees it.
	add_to_group(&"runs")


func _ready() -> void:
	if not RunState.running or RunState.day_plan(plan) == null:
		RunState.start_new_run(new_run_seed)
	_apply_day()
	if day:
		day.day_ended.connect(_on_day_ended)


func _physics_process(_delta: float) -> void:
	# Once recorded, this board's day is no part of the run (start_over()).
	if day == null or day.state != Day.State.RUNNING or _recorded:
		return
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		# By its buttons, not how it moves: a beetle moves one nobody plays. Only new presses,
		# as Enter held since the last results screen is player 2's Grab.
		if elf and (elf.move_input() != Vector2.ZERO or elf.grab_pressed() or elf.use_pressed()):
			RunState.note_played(elf.player_index)


## Today's name ("Monday"; "" with no plan).
func day_name() -> String:
	return RunState.day_name(plan)


## Today's number in the run (1-based).
func day_number() -> int:
	return RunState.day_index + 1


## Days in the run (0 with no plan).
func day_count() -> int:
	return plan.days.size() if plan else 0


## Whether today is the run's last day.
func is_last_day() -> bool:
	return plan != null and RunState.is_last_day(plan)


## The run total before today (where the score started).
func day_start_score() -> int:
	return _start_score


## Money made today.
func day_score() -> int:
	return (deliveries.score if deliveries else 0) - _start_score


## Whether today is over and in RunState, its money too.
func is_recorded() -> bool:
	return _recorded


## Whether the week is won: its last day has been passed.
func is_week_done() -> bool:
	return _week_done


## Whether today was lost, and the run with it.
func is_lost() -> bool:
	return _lost


## The part today earned as scrap, once the day is over, or null for none.
func scrap_earned() -> CopterPart:
	return _part if _earned_scrap else null


## Drops this run, whatever its state, for a new one on its first day, and reloads the
## board (reload_on_start_over). Nothing is kept: no boxes and no best.
func start_over() -> void:
	# This board's day is no part of the new run, should it still end.
	_recorded = true
	RunState.start_new_run(new_run_seed)
	started_over.emit()
	if reload_on_start_over:
		get_tree().reload_current_scene()


## For playtests (the pause menu's debug row): [param amount] dollars more for the run, at any
## time. It's no part of what today made, and a run that's had some saves no best.
func add_debug_money(amount: int) -> void:
	RunState.debug_money = true
	RunState.run_total += amount
	# Once the day is recorded, today's numbers stay as they were.
	if _recorded:
		return
	_start_score += amount
	if deliveries:
		deliveries.score += amount
		deliveries.score_changed.emit(deliveries.score)


## The last day's name ("Friday"; "" with no plan).
func last_day_name() -> String:
	return plan.days[-1].day_name if plan and not plan.days.is_empty() else ""


## Tomorrow's name ("" on the last day).
func next_day_name() -> String:
	var next := RunState.day_index + 1
	if plan == null or next < 0 or next >= plan.days.size():
		return ""
	var next_plan: DayPlan = plan.days[next]
	return next_plan.day_name if next_plan else ""


## The item most customers want today, or null with no spawner or items.
func todays_favourite() -> DeliveryItem:
	return _favourite if _takes_orders() else null


## The item most customers want tomorrow, or null on the last day. Ask once this evening's
## card is picked: it can change it.
func tomorrows_favourite() -> DeliveryItem:
	if not _takes_orders() or is_last_day():
		return null
	return DayDemand.favourite(RunState.day_index + 1)


## Whether the board's customers order anything: with no items they take any package.
func _takes_orders() -> bool:
	return spawner != null and not spawner.items.is_empty()


## Today's plan with the run's trouble in it: a copy if there's any, as the week's own is
## shared by every run. Null with no plan.
func _todays_plan() -> DayPlan:
	var today := RunState.day_plan(plan)
	if today == null:
		return null
	if RunState.has_card_on(&"rush_hour", RunState.day_index) and not today.wave_sizes.is_empty():
		var sizes := today.wave_sizes.duplicate()
		sizes[mini(rush_wave, sizes.size()) - 1] += rush_customers
		today = today.duplicate() as DayPlan
		today.wave_sizes = sizes
	if RunState.has_card_on(&"short_day", RunState.day_index):
		today = today.duplicate() as DayPlan
		var length := maxf(today.day_length - short_day_seconds, 1.0)
		var share := length / today.day_length
		var times := today.wave_times.duplicate()
		for i in times.size():
			times[i] *= share
		today.wave_times = times
		today.part_from *= share
		today.part_to *= share
		today.day_length = length
	return today


func _apply_day() -> void:
	var today := _todays_plan()
	var today_seed := RunState.day_seed()
	_favourite = DayDemand.favourite(RunState.day_index)
	# On the last day the answer changes when the part is won.
	_part = RunState.todays_offer(plan)
	# Both ways: seal_fragile outlives the board.
	Package.seal_fragile = RunState.has_card_on(CardDeck.FRAGILE, RunState.day_index)
	if spawner and Package.seal_fragile:
		spawner.catches_throws = true
	# The bins' own _ready comes before this one starts a run.
	get_tree().call_group(&"item_bins", &"shut_for_day")
	if day and today:
		day.countdown_time = today.countdown_time
		day.day_length = today.day_length
		day.min_served = today.min_served
	if spawner and today:
		spawner.wave_times = today.wave_times.duplicate()
		spawner.wave_sizes = today.wave_sizes.duplicate()
		spawner.recipe_counts = today.recipe_counts.duplicate()
		spawner.household_max = today.household_max
		spawner.patience = today.patience
		# The spawner seeds its RNG in its own _ready, which may have run.
		spawner.set_seed(today_seed)
		_set_orders(today)
		spawner.roll_part(_part, today.part_from, today.part_to)
	if thief_spawner and today:
		thief_spawner.set_delays(today.thief_first_delay, today.thief_interval)
		var thief_seed := today_seed + 1
		thief_spawner.set_seed(thief_seed if thief_seed != 0 else 1)
	if pest_spawner:
		pest_spawner.set_day(RunState.day_index)
		pest_spawner.extra = more_enemies if RunState.has_card_on(&"more_enemies", RunState.day_index) else 0
		var pest_seed := today_seed + 2
		pest_spawner.set_seed(pest_seed if pest_seed != 0 else 1)
	var side_jobs := SideJobs.find(get_tree())
	if side_jobs:
		side_jobs.set_jobs(RunState.todays_jobs())
	_start_score = RunState.run_total
	if deliveries:
		deliveries.score = _start_score
		# Hud may have read the score already.
		deliveries.score_changed.emit(_start_score)


## Gives the spawner the orders of [param today], leaning to the day's favourite. One with no
## items is left as it is: its customers take any package.
func _set_orders(today: DayPlan) -> void:
	if not _takes_orders():
		return
	var open := DayDemand.open_items(RunState.day_index)
	spawner.items = open
	var others := open.filter(func(item: DeliveryItem) -> bool: return not DeliveryRules.same_item(item, _favourite))
	var singles := today.single_counts()
	var total := 0
	for count in singles:
		total += count
	var first_wave := singles[0] if not singles.is_empty() else 0
	spawner.set_orders(DayDemand.bag(_favourite, others, total, first_wave, RunState.day_seed()),
			DayDemand.recipe(RunState.day_index))


## Works out the won week's flight, and saves its miles.
func _fly() -> void:
	RunState.flight_from = MilesFlown.total()
	RunState.flight_miles = FlightPlan.new(RunState.parts).miles
	if not RunState.is_debug_run():
		MilesFlown.add(RunState.flight_miles)


func _on_day_ended(passed: bool) -> void:
	if _recorded:
		return
	_recorded = true
	var side_jobs := SideJobs.find(get_tree())
	var stars := side_jobs.won().size() if passed and side_jobs else 0
	RunState.finish_day(RunState.make_record(day_name(), day_score(), day.served,
			day.day_customers(), day.thieves_stopped, stars, stars * star_bonus))
	if deliveries:
		deliveries.closed = true
	if not passed:
		_lost = true
		RunState.running = false
		run_lost.emit()
		return
	RunState.stars.append(stars)
	if is_last_day():
		_week_done = true
		_fly()
		run_ended.emit()
	else:
		_earned_scrap = RunState.earn_scrap(_part)

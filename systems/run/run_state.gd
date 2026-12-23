class_name RunState
extends RefCounted
## The run in progress, kept in static vars so it survives the scene reload
## between days without an autoload (like PlayerJoin's controller memory).
## Static only: never instanced.
##
## A run is the days of a RunPlan in order. Each finished day adds a record
## (see make_record()) and its money to run_total, so run_total is the run's
## money before today while a day is being played.

## Whether a run is going (false before the first start and after reset()).
static var running := false
## Today's index in the RunPlan's days (0-based).
static var day_index := 0
## The run's money before today.
static var run_total := 0
## The run's seed (never 0 while a run is going). Each day's seed comes from
## it (day_seed()), so a run replays the same.
static var run_seed := 0
## One record per finished day, in order (Dictionaries from make_record()).
static var records: Array[Dictionary] = []
## The open boxes on the board when the last day was left, for the next one to put
## back empty, on the same slot if it stood on one (BoxKeeper, which says what an
## entry holds).
static var boxes: Array[Dictionary] = []


## Starts a new run on day 0 with $0, no records and no boxes. [param new_seed]
## 0 picks a random seed (never 0).
static func start_new_run(new_seed := 0) -> void:
	running = true
	day_index = 0
	run_total = 0
	records.clear()
	boxes.clear()
	run_seed = new_seed
	while run_seed == 0:
		run_seed = randi()


## A finished day's record, as finish_day() takes it ([param score]: the
## day's money).
static func make_record(day_name: String, score: int, served: int, customers: int,
		thieves_stopped: int) -> Dictionary:
	return {
		"name": day_name,
		"score": score,
		"served": served,
		"customers": customers,
		"thieves_stopped": thieves_stopped,
	}


## Adds today's [param record] (from make_record()) and its money to the run.
static func finish_day(record: Dictionary) -> void:
	records.append(record)
	run_total += int(record.get("score", 0))


## Moves on to the next day.
static func advance() -> void:
	day_index += 1


## Whether today is the last day of [param plan].
static func is_last_day(plan: RunPlan) -> bool:
	return day_index >= plan.days.size() - 1


## Today's DayPlan in [param plan], or null if day_index is past its end.
static func day_plan(plan: RunPlan) -> DayPlan:
	if plan == null or day_index < 0 or day_index >= plan.days.size():
		return null
	return plan.days[day_index]


## Today's name in [param plan] ("" if there's no such day).
static func day_name(plan: RunPlan) -> String:
	var today := day_plan(plan)
	return today.day_name if today != null else ""


## A seed for today from the run seed and the day index (never 0).
static func day_seed() -> int:
	var result := hash([run_seed, day_index])
	return result if result != 0 else 1


## Forgets the run (tests).
static func reset() -> void:
	running = false
	day_index = 0
	run_total = 0
	run_seed = 0
	records.clear()
	boxes.clear()

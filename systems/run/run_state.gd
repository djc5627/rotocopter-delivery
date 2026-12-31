class_name RunState
extends RefCounted
## The run in progress, kept in static vars so it survives the scene reload
## between days without an autoload (like PlayerJoin's controller memory).
## Static only: never instanced.
##
## A run is the days of a RunPlan in order. Each finished day adds a record
## (see make_record()) and its money to run_total, so run_total is the run's
## money before today while a day is being played. A lost day ends the run (Run sets
## running to false), so the next board starts a new one.

## How good a copter part is (see parts). Each is also the points it's worth.
const PART_NONE := 0
const PART_SCRAP := 1
const PART_FINE := 2

## Whether a run is going (false before the first start, after a lost day and after
## reset()).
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
## The stars each passed day earned, in order: one for each side job won (SideJobs).
static var stars: Array[int] = []
## The copter parts the run has: a CopterPart's id to PART_SCRAP (earn_scrap(), for passing
## a day) or PART_FINE (win_part(), for serving the part customer). One
## that isn't in it is PART_NONE (part_level()).
static var parts: Dictionary[StringName, int] = {}
## Which version of each good part the run won: a CopterPart's id to a PartVersion's
## (win_part()). One won without a version isn't in it.
static var versions: Dictionary[StringName, StringName] = {}
## Every CopterPart's id, in the order this run's days offer them (todays_offer()).
static var part_order: Array[StringName] = []
## The week's cards the run has picked (WeekCard ids): one for each evening so far, in
## order (CardDeck).
static var cards: Array[StringName] = []
## The ids of the upgrades the run has bought (Shop), in order.
static var upgrades: Array[StringName] = []
## The ids of the upgrades last evening's shop offered and the run didn't buy, which the next
## one leaves out (Shop.offers()).
static var passed_over: Array[StringName] = []
## Whether the run has had debug money (Run.add_debug_money()), so it can't be a best.
static var debug_money := false
## Whether the debug skip ended one of the run's days, or the page's address started it past
## Monday (RunDebugSkip).
static var debug_skipped := false
## The player_index of each elf somebody has played this week, in order (note_played()).
## Read it with who_played().
static var crew: Array[int] = []
## For the flight of a won week: the miles saved before it, and how many it flew. Run sets
## both as the week is won.
static var flight_from := 0
static var flight_miles := 0
## For tests: the place place() gives, from Monday on, whatever the cards say. GameTest
## sets it. Not part of the run, so a new run and reset() leave it as it is.
static var forced_place: StringName = &""
## For tests: the jobs todays_jobs() gives every day, unless it's empty. Not part
## of the run either.
static var forced_jobs: Array[StringName] = []


## Starts a new run on day 0 with $0, no records, stars, copter parts or cards, and
## shuffles the order the parts are offered in. [param new_seed] 0 picks a random
## seed (never 0).
static func start_new_run(new_seed := 0) -> void:
	running = true
	day_index = 0
	run_total = 0
	records.clear()
	stars.clear()
	parts.clear()
	versions.clear()
	cards.clear()
	upgrades.clear()
	passed_over.clear()
	debug_money = false
	debug_skipped = false
	crew.clear()
	flight_from = 0
	flight_miles = 0
	run_seed = new_seed
	while run_seed == 0:
		run_seed = randi()
	_shuffle_parts()


## A finished day's record, as finish_day() takes it ([param score]: the
## day's delivery money; [param star_bonus]: the money its [param day_stars] paid on top).
static func make_record(day_name: String, score: int, served: int, customers: int,
		thieves_stopped: int, day_stars := 0, star_bonus := 0) -> Dictionary:
	return {
		"name": day_name,
		"score": score,
		"served": served,
		"customers": customers,
		"thieves_stopped": thieves_stopped,
		"stars": day_stars,
		"star_bonus": star_bonus,
	}


## Adds today's [param record] (from make_record()) and its money, star bonus included,
## to the run.
static func finish_day(record: Dictionary) -> void:
	records.append(record)
	run_total += int(record.get("score", 0)) + int(record.get("star_bonus", 0))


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


## The part today's part customer offers in [param plan], or null for none. The last
## day offers the first in part_order that isn't fine yet: one that's still scrap, as
## passing a day earns at least that. Any other day offers its own in that order, whether
## or not the earlier ones were won.
##
## [b]Ask once, at the start of the day, and keep the answer:[/b] once the last
## day's part is won, this gives the next one that isn't fine.
static func todays_offer(plan: RunPlan) -> CopterPart:
	if day_plan(plan) == null:
		return null
	if is_last_day(plan):
		for id in part_order:
			if part_level(id) != PART_FINE:
				return CopterBook.book().part(id)
		return null
	if day_index >= part_order.size():
		return null
	return CopterBook.book().part(part_order[day_index])


## The part today's two crates offer, or null for none: the day's own in part_order, with
## the parts that have no versions left out. Once that has run out, the first in it that
## isn't fine yet. It takes over from todays_offer() when the crates do.
##
## [b]Ask once, at the start of the day, and keep the answer:[/b] once a later day's part
## is won, this gives the next one that isn't fine.
static func crate_offer() -> CopterPart:
	var order: Array[CopterPart] = []
	for id in part_order:
		var part := CopterBook.book().part(id)
		if part and not part.versions.is_empty():
			order.append(part)
	if day_index < order.size():
		return order[day_index]
	for part in order:
		if part_level(part.id) != PART_FINE:
			return part
	return null


## Gives the run the part [param id] as a fine one, in place of a scrap one, in its
## [param version] (a PartVersion's id, or "" for none).
static func win_part(id: StringName, version: StringName = &"") -> void:
	parts[id] = PART_FINE
	if version == &"":
		versions.erase(id)
	else:
		versions[id] = version


## Whether the run has won the version [param version_id] of its part.
static func has_version(version_id: StringName) -> bool:
	return versions.values().has(version_id)


## Gives the run [param part] (or null) as scrap, for passing the day that offered it
## (not the last one). Returns whether it did: not if the run has it already, won from its
## customer.
static func earn_scrap(part: CopterPart) -> bool:
	if part == null or part_level(part.id) != PART_NONE:
		return false
	parts[part.id] = PART_SCRAP
	return true


## How good the run's part [param id] is: PART_NONE, PART_SCRAP or PART_FINE.
static func part_level(id: StringName) -> int:
	return parts.get(id, PART_NONE)


## What the copter is worth so far: 2 points for a fine part, 1 for a scrap one.
static func copter_points() -> int:
	var points := 0
	for id in parts:
		points += parts[id]
	return points


## Notes that somebody plays the elf with [param player_index].
static func note_played(player_index: int) -> void:
	if player_index in crew:
		return
	crew.append(player_index)
	crew.sort()


## Who's on board the week's copter: the player_index of each elf somebody played, in order,
## or player 1 if nobody did.
static func who_played() -> Array[int]:
	if crew.is_empty():
		return [1]
	return crew.duplicate()


## Whether the run had debug help (debug_money, debug_skipped), so its miles aren't saved.
static func is_debug_run() -> bool:
	return debug_money or debug_skipped


## The stars won in the week so far.
static func star_count() -> int:
	var total := 0
	for count in stars:
		total += count
	return total


## Whether the run has picked the card [param id]. A card counts from the next morning
## but is here from the moment it's picked, so the evening's screens know tomorrow.
static func has_card(id: StringName) -> bool:
	return id in cards


## Whether the card [param id] counts on day [param index] (from 0), as place_on() has it:
## only from the evenings before it, and never with no run going.
##
## [b]Ask once, at the start of the day, and keep the answer:[/b] a lost day ends the run.
static func has_card_on(id: StringName, index: int) -> bool:
	return running and id in cards.slice(0, maxi(index, 0))


## The place behind the creek (one of CardDeck.PLACES), or "" while none is picked. Like
## has_card(), it knows a place as soon as it's picked.
static func place() -> StringName:
	return place_on(cards.size())


## The place on day [param index] (from 0), or "" for none: only the cards of the evenings
## before it count, so today's stays the same when one is picked this evening. With no run
## going there's none: a lost run's cards are still here.
static func place_on(index: int) -> StringName:
	if forced_place != &"":
		return forced_place
	if not running:
		return &""
	for id in cards.slice(0, maxi(index, 0)):
		if id in CardDeck.PLACES:
			return id
	return &""


## Whether the week has [param item] (or a recipe) today: everything but what the places
## that aren't today's bring, and the three-part orders until the run has the card. Always
## true with no run going.
##
## [b]Ask once, at the start of the day, and keep the answer:[/b] a lost day ends the run.
static func is_open(item: DeliveryItem) -> bool:
	if not running:
		return true
	if DayDemand.is_three_part(item):
		return DeliveryRules.same_item(item, DayDemand.three_part(day_index))
	var today := place_on(day_index)
	for id in CardDeck.PLACES:
		if id == today:
			continue
		var other := CardDeck.card(id)
		if DeliveryRules.same_item(item, other.item) or DeliveryRules.same_item(item, other.recipe):
			return false
	return true


## Today's side jobs (SideJob's ids): one on the first day, then the guard and one more.
## That one is the next in job_order().
## None with no run going.
##
## [b]Ask once, at the start of the day, and keep the answer:[/b] a lost day ends the run.
static func todays_jobs() -> Array[StringName]:
	if not forced_jobs.is_empty():
		return forced_jobs.duplicate()
	var jobs: Array[StringName] = []
	if not running:
		return jobs
	if day_index > 0:
		jobs.append(SideJob.GUARD)
	var order := job_order()
	jobs.append(order[day_index % order.size()])
	return jobs


## How many side jobs, and so stars, the whole of [param plan] has.
static func week_jobs(plan: RunPlan) -> int:
	return maxi(1 + 2 * (plan.days.size() - 1), 0) if plan else 0


## The side jobs that take turns (SideJob.TAKE_TURNS), shuffled by the run's seed. It has
## a generator of its own, so no other roll changes.
static func job_order() -> Array[StringName]:
	var order: Array[StringName] = SideJob.TAKE_TURNS.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "jobs"])
	for i in range(order.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var id := order[i]
		order[i] = order[other]
		order[other] = id
	return order


## Puts every part in part_order, shuffled by the run's seed. It has a generator of
## its own (Array.shuffle() uses the global one), so no other roll changes.
static func _shuffle_parts() -> void:
	part_order.clear()
	for part in CopterBook.book().parts:
		part_order.append(part.id)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, "parts"])
	for i in range(part_order.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var id := part_order[i]
		part_order[i] = part_order[other]
		part_order[other] = id


## Forgets the run (tests).
static func reset() -> void:
	running = false
	day_index = 0
	run_total = 0
	run_seed = 0
	records.clear()
	stars.clear()
	parts.clear()
	versions.clear()
	part_order.clear()
	cards.clear()
	upgrades.clear()
	passed_over.clear()
	debug_money = false
	debug_skipped = false
	crew.clear()
	flight_from = 0
	flight_miles = 0

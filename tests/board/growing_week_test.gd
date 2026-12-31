extends GameTest
## A whole week on the real board, in each place, skipped through with F2 as a playtester
## would (RunDebugSkip, with debug_place): each morning has the corner, the enemies, the
## orders, the side jobs, the cards and the parts the spec says, and nothing about
## the copter is given for passing a day.

const SEED := 2024
const OVERGROWN := &""
const FRIDAY := 4
## How many small enemies each place has, Monday to Friday, without a trouble.
const ENEMIES := {
	&"beetle_rocks": [0, 2, 2, 2, 2],
	&"firefly_glade": [0, 0, 0, 0, 0],
}
## Each place's item, its recipe and its three-part order.
const ORDERS := {
	&"beetle_rocks": [&"spore_jar", &"mushroom_log", &"mushroom_pond"],
	&"firefly_glade": [&"lamp", &"glowing_tank", &"moonlit_pond"],
}

var level: Node
var plan: RunPlan
var run_node: Run
var day: Day
var pests: PestSpawner
var spawner: CustomerSpawner
## Yesterday's favourite and turn-taking job, which today's never are.
var last_favourite: StringName
var last_job: StringName


func run() -> void:
	for place in CardDeck.PLACES:
		RunState.reset()
		RunState.forced_place = &""
		CardDeck.debug_place = place
		RunState.start_new_run(SEED)
		last_favourite = &""
		last_job = &""
		for index in FRIDAY + 1:
			await _load_board()
			_check_morning(place, index)
			await _check_day(place, index)
			await _skip()
			level.free()
		_check_week(place)
	CardDeck.debug_place = &""
	RunState.reset()


func _load_board() -> void:
	level = load_level()
	await wait_frames(3)
	run_node = level.get_node(^"Run") as Run
	plan = run_node.plan
	day = run_node.day
	pests = run_node.pest_spawner
	spawner = run_node.spawner
	(_find("Evening") as Evening).reload_on_next_day = false


func _check_morning(place: StringName, index: int) -> void:
	var label := "%s, %s" % [place, run_node.day_name()]
	check("%s: it's that day" % label, RunState.day_index == index and day.state == Day.State.COUNTDOWN)
	check("%s: a card for each evening so far" % label, RunState.cards.size() == index
			and (index == 0 or RunState.cards[0] == place), str(RunState.cards))
	var corner := (_find("LayoutLoader") as LayoutLoader).current().corner()
	var here := place if index > 0 else OVERGROWN
	check("%s: the corner is %s" % [label, here if here != OVERGROWN else &"overgrown"],
			corner.scene_file_path.get_file().contains(String(here) if here != OVERGROWN else "overgrown"),
			corner.scene_file_path)

	# The orders.
	var names: Array = ORDERS[place]
	var three := CardDeck.NEW_ORDERS[0] in RunState.cards
	var favourite := run_node.todays_favourite().id
	check("%s: the favourite" % label, favourite != last_favourite
			and (favourite == [&"fishbowl", names[0], &"", &"", names[0]][index] if index not in [2, 3]
			else favourite in DayDemand.ALWAYS_OPEN), "%s after %s" % [favourite, last_favourite])
	last_favourite = favourite
	var recipe := DayDemand.recipe(index).id
	var wanted: StringName = [&"fish_stump", names[1], &"fish_stump", &"fish_stump", names[1]][index]
	if three and (index == FRIDAY or index > 1 and RunState.cards[index - 1] == CardDeck.NEW_ORDERS[0]):
		wanted = names[2]
	check("%s: the recipe" % label, recipe == wanted,
			"%s, wanted %s" % [recipe, wanted])
	var open := DayDemand.ALWAYS_OPEN.duplicate()
	open.append(recipe)
	if index > 0:
		open.append(names[0])
	if DayDemand.SURPRISE_CARD in RunState.cards:
		open.append(DayDemand.SURPRISE)
	var ordered := {}
	for item in spawner.upcoming_orders():
		ordered[item.id] = true
	check("%s: only what's open is ordered" % label, not ordered.is_empty()
			and ordered.keys().all(func(id: StringName) -> bool: return id in open), str(ordered.keys()))
	check("%s: boxes are fragile with the card, not without" % label,
			Package.seal_fragile == (CardDeck.FRAGILE in RunState.cards))

	# The side jobs.
	var jobs := SideJobs.find(self).jobs()
	var turn: StringName = jobs[-1]
	check("%s: its side jobs" % label, jobs.size() == (1 if index == 0 else 2) and turn in SideJob.TAKE_TURNS
			and (index == 0 or jobs[0] == SideJob.GUARD) and turn != last_job, "%s after %s" % [jobs, last_job])
	last_job = turn
	check("%s: the big fish and the old tree are only there on their day" % label,
			(_big_fish_here() == (turn == SideJob.BIG_FISH)) and (_old_trees() == (1 if turn == SideJob.OLD_TREE else 0)),
			"%s: fish %s, trees %d" % [turn, _big_fish_here(), _old_trees()])

	# The parts: scrap still, and today's crates are for one with versions.
	check("%s: four scrap parts, on the copter" % label, RunState.copter_points() == 4
			and RunState.parts.keys().all((get_first_node_in_group(Copter.GROUP) as Copter).has_part), str(RunState.parts))
	var crates := _find("PartCrates") as PartCrates
	check("%s: the crates offer a part" % label, crates.offer() == RunState.todays_offer()
			and crates.offer().versions.size() == 2 and crates.boxes == (2 if index == 0 else 3), "%d boxes" % crates.boxes)
	check("%s: none there in the morning" % label, get_nodes_in_group(PartCrate.GROUP).is_empty())


## The enemies are only sent as the day starts.
func _check_day(place: StringName, index: int) -> void:
	var label := "%s, %s" % [place, run_node.day_name()]
	day.start_now()
	await wait_frames(3)
	var wanted: int = ENEMIES[place][index]
	if index == FRIDAY and &"more_enemies" in RunState.cards:
		wanted += run_node.more_enemies
	var small := pests.pests().filter(func(pest: Pest) -> bool: return pest != pests.guard())
	check("%s: %d small enemies" % [label, wanted], small.size() == wanted, "%d" % small.size())
	check("%s: %s" % [label, "a guard" if index > 0 else "no guard"], (pests.guard() != null) == (index > 0))


## On to the next day's morning. Monday's evening is gone through on its own screens with the
## skip; the others only pick their first card, to be quick.
func _skip() -> void:
	var skip := _find("RunDebugSkip") as RunDebugSkip
	var index := RunState.day_index
	skip.skip()
	await wait_frames(2)
	if index == FRIDAY:
		return
	if index > 0:
		CardDeck.auto_pick()
		RunState.advance()
		return
	var evening := _find("Evening") as Evening
	var results := _find("DayResults") as DayResults
	var seen := {}
	var on := await until(func() -> bool:
			for screen: Array in [["results", results], ["cards", evening.card_pick()], ["shop", evening.shop()]]:
				if screen[1].is_showing():
					seen[screen[0]] = true
			skip.skip()
			return RunState.day_index > index, 20.0)
	check("skipping on from Monday goes through its evening to Tuesday", on and seen.size() == 3
			and RunState.day_index == 1, "saw %s, day %d" % [seen.keys(), RunState.day_index])


func _check_week(place: StringName) -> void:
	check("%s: the week is won with every day recorded" % place, RunState.records.size() == plan.days.size()
			and RunState.stars.size() == plan.days.size(), "%d days" % RunState.records.size())
	check("%s: with a copter of scrap" % place, RunState.copter_points() == 4, str(RunState.parts))
	check("%s: two orders' cards and a trouble" % place, RunState.cards.size() == CardDeck.EVENINGS
			and RunState.cards[3] in CardDeck.TROUBLES, str(RunState.cards))


func _old_trees() -> int:
	return get_nodes_in_group(&"old_trees").size()


func _big_fish_here() -> bool:
	return level.find_children("*", "BigFish", true, false).any(func(fish: Node3D) -> bool: return fish.visible)


func _find(type: String) -> Node:
	return level.find_children("*", type, true, false)[0]

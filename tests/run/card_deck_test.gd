extends GameTest
## The week's cards (CardDeck, data/cards/): what each evening offers over many seeds,
## that the seed and the picks decide it and no other roll moves, that a pick stays and
## its cash is paid once, and that a new run forgets them all. Then through a Run and a
## RunDebugSkip: no card is picked as a played day ends (the Evening asks), the first one
## is on a skipped day, and ?day=5 and ?place= pick every evening's on the way.

const WEEK := "res://data/run/greybox_week.tres"
const SEEDS := 50
const SEED := 4321
const MONDAY := 0
const TUESDAY := 1
const WEDNESDAY := 2
const THURSDAY := 3
const FRIDAY := 4
const THREE: Array[StringName] = [&"fragile", &"three_part", &"surprise"]
const TROUBLES: Array[StringName] = [&"more_enemies", &"rush_hour", &"short_day"]

var week: RunPlan
var world: Node3D
var day: Day
var board_run: Run
var skip: RunDebugSkip


func run() -> void:
	RunState.reset()
	week = load(WEEK) as RunPlan
	_test_forced_place()
	# From here on the cards say which place it is.
	RunState.forced_place = &""
	_test_cards()
	_test_offers()
	_test_repeats()
	_test_pick()
	_test_cash()
	_test_forgetting()
	_test_place()
	_test_query()
	await _test_days()
	await _test_loss()
	await _test_debug_export()
	await _clear_world()
	RunState.reset()


func _test_forced_place() -> void:
	RunState.start_new_run(SEED)
	check("tests have beetle rocks on Monday, with no card", RunState.place() == &"beetle_rocks"
			and RunState.cards.is_empty(), "%s, %s" % [RunState.place(), RunState.cards])
	RunState.reset()
	check("reset leaves the tests' place", RunState.place() == &"beetle_rocks", RunState.place())


func _test_cards() -> void:
	var kinds: Dictionary[StringName, WeekCard.Kind] = {
		&"beetle_rocks": WeekCard.Kind.PLACE, &"firefly_glade": WeekCard.Kind.PLACE,
		&"fragile": WeekCard.Kind.FRAGILE,
		&"three_part": WeekCard.Kind.ORDER, &"surprise": WeekCard.Kind.ORDER,
		&"more_enemies": WeekCard.Kind.TROUBLE, &"rush_hour": WeekCard.Kind.TROUBLE,
		&"short_day": WeekCard.Kind.TROUBLE,
	}
	for id in kinds:
		var card := CardDeck.card(id)
		check("%s loads" % id, card != null)
		if card == null:
			continue
		check("%s has its id, kind, words and picture" % id, card.id == id and card.kind == kinds[id]
				and card.title != "" and card.text != "" and card.picture != null,
				"%s, kind %d, \"%s\", \"%s\"" % [card.id, card.kind, card.title, card.text])
		check("%s: only a trouble pays" % id, (card.cash > 0) == (card.kind == WeekCard.Kind.TROUBLE),
				"$%d" % card.cash)
		var is_place := card.kind == WeekCard.Kind.PLACE
		check("%s: only a place has an item, and a recipe with it" % id, (card.item != null) == is_place
				and (card.recipe != null) == is_place
				and (not is_place or card.recipe.ingredients.has(card.item)))
	check("no card for an unknown id", CardDeck.card(&"nothing") == null and CardDeck.card(&"") == null)


## Every evening's two cards, over SEEDS seeds and with either of Tuesday's picked.
func _test_offers() -> void:
	var wrong: Array[String] = []
	var tuesdays := {}
	var thursdays := {}
	for run_seed in range(1, SEEDS + 1):
		for choice in 2:
			RunState.start_new_run(run_seed)
			var monday := _ids(MONDAY)
			if monday != ([&"beetle_rocks", &"firefly_glade"] as Array[StringName]):
				wrong.append("seed %d Monday %s" % [run_seed, monday])
			_pick_and_go(choice)
			var tuesday := _ids(TUESDAY)
			if not _two_different(tuesday, THREE) or not tuesday.has(&"fragile"):
				wrong.append("seed %d Tuesday %s" % [run_seed, tuesday])
			tuesdays[tuesday] = true
			_pick_and_go(choice)
			var wednesday := _ids(WEDNESDAY)
			if not _two_different(wednesday, THREE) or wednesday.has(tuesday[choice]):
				wrong.append("seed %d Wednesday %s after %s" % [run_seed, wednesday, tuesday[choice]])
			_pick_and_go(choice)
			if _ids(WEDNESDAY) != wednesday:
				wrong.append("seed %d Wednesday changed once picked" % run_seed)
			var thursday := _ids(THURSDAY)
			if not _two_different(thursday, TROUBLES):
				wrong.append("seed %d Thursday %s" % [run_seed, thursday])
			for id in thursday:
				thursdays[id] = true
			_pick_and_go(choice)
			if not _ids(FRIDAY).is_empty() or RunState.cards.size() != 4:
				wrong.append("seed %d Friday %s, picked %s" % [run_seed, _ids(FRIDAY), RunState.cards])
	check("every evening offers its two cards, over %d seeds" % SEEDS, wrong.is_empty(),
			", ".join(wrong.slice(0, 5)))
	check("both new orders come on a Tuesday, each side of fragile", tuesdays.size() == 4, str(tuesdays.keys()))
	check("all three troubles come", thursdays.size() == TROUBLES.size(), str(thursdays.keys()))


func _test_repeats() -> void:
	var weeks := {}
	var same := true
	for run_seed in range(1, SEEDS + 1):
		var first := _whole_week(run_seed)
		same = same and first == _whole_week(run_seed)
		weeks[first] = true
	check("the same seed and picks give the same cards", same)
	check("seeds differ", weeks.size() > 5, "%d different weeks" % weeks.size())
	RunState.start_new_run(SEED)
	seed(TEST_SEED)
	var untouched := randi()
	seed(TEST_SEED)
	for evening in CardDeck.EVENINGS:
		CardDeck.offers(evening)
		CardDeck.auto_pick()
		RunState.advance()
	check("the game's other rolls don't move", randi() == untouched)


func _test_pick() -> void:
	RunState.start_new_run(SEED)
	CardDeck.pick(&"short_day")
	check("a card that isn't offered can't be picked", RunState.cards.is_empty() and RunState.run_total == 0,
			str(RunState.cards))
	CardDeck.pick(&"firefly_glade")
	check("the second card can be picked", RunState.cards == ([&"firefly_glade"] as Array[StringName])
			and RunState.has_card(&"firefly_glade") and not RunState.has_card(&"beetle_rocks"), str(RunState.cards))
	CardDeck.auto_pick()
	CardDeck.pick(&"beetle_rocks")
	check("a pick already made is kept", RunState.cards == ([&"firefly_glade"] as Array[StringName]),
			str(RunState.cards))
	RunState.advance()
	CardDeck.auto_pick()
	check("the next evening takes its first card", RunState.cards.size() == 2
			and RunState.cards[1] == _ids(TUESDAY)[0], str(RunState.cards))


func _test_cash() -> void:
	for choice in 2:
		RunState.start_new_run(SEED)
		for evening in THURSDAY:
			_pick_and_go(0)
		check("nothing is paid before Thursday", RunState.run_total == 0, "$%d" % RunState.run_total)
		var offered := CardDeck.offers(THURSDAY)
		CardDeck.pick(offered[choice].id)
		var cash := offered[choice].cash
		check("%s pays its cash" % offered[choice].id, cash > 0 and RunState.run_total == cash,
				"$%d of $%d" % [RunState.run_total, cash])
		CardDeck.pick(offered[choice].id)
		CardDeck.pick(offered[1 - choice].id)
		CardDeck.auto_pick()
		RunState.advance()
		CardDeck.auto_pick()
		check("%s pays it once" % offered[choice].id, RunState.run_total == cash and RunState.cards.size() == 4,
				"$%d, %s" % [RunState.run_total, RunState.cards])


func _test_forgetting() -> void:
	RunState.start_new_run(SEED)
	CardDeck.auto_pick()
	check("a card to forget", RunState.cards.size() == 1)
	RunState.start_new_run(SEED)
	check("a new run forgets the cards", RunState.cards.is_empty() and RunState.place() == &"",
			str(RunState.cards))
	CardDeck.auto_pick()
	RunState.reset()
	check("reset forgets the cards", RunState.cards.is_empty() and RunState.place() == &"",
			str(RunState.cards))


func _test_place() -> void:
	for choice in 2:
		RunState.start_new_run(SEED)
		check("no place before Monday's pick", RunState.place() == &"", RunState.place())
		_pick_and_go(choice)
		_pick_and_go(choice)
		check("the place is the one picked", RunState.place() == CardDeck.PLACES[choice], RunState.place())


## ?day= and ?place=, as the page's address has them.
func _test_query() -> void:
	var debug := RunDebugSkip.new()
	debug.run = Run.new()
	debug.run.plan = week
	debug.run.new_run_seed = SEED
	debug.apply_day_query("?day=5")
	var cards := RunState.cards.duplicate()
	check("?day=5 is on Friday with four cards", RunState.day_index == FRIDAY and cards.size() == 4
			and cards[0] == &"beetle_rocks", "day %d, %s" % [RunState.day_index, cards])
	check("?day=5 has the trouble's cash, once", RunState.run_total > 0
			and RunState.run_total == CardDeck.card(cards[-1]).cash, "$%d" % RunState.run_total)
	debug.apply_day_query("?day=5&place=firefly_glade")
	check("?place= is among ?day=5's four", RunState.cards.size() == 4
			and RunState.place() == &"firefly_glade", str(RunState.cards))
	check("the other place is still offered", _ids(MONDAY)
			== ([&"firefly_glade", &"beetle_rocks"] as Array[StringName]), str(_ids(MONDAY)))
	CardDeck.debug_place = &""
	check("?place= alone starts no run", not debug.apply_day_query("?place=firefly_glade"))
	RunState.start_new_run(SEED)
	CardDeck.auto_pick()
	check("and is Monday's pick", RunState.place() == &"firefly_glade", RunState.place())
	debug.apply_day_query("?place=nowhere&day=2")
	check("an unknown place is beetle rocks", RunState.place() == &"beetle_rocks", RunState.place())
	CardDeck.debug_place = &""
	debug.run.free()
	debug.free()


## Monday to Friday on a Run, every other day skipped: a card each evening but the last.
func _test_days() -> void:
	RunState.start_new_run(SEED)
	for index in week.days.size():
		await _build_world()
		var skipped := index % 2 == 1
		var before := RunState.run_total
		check("day %d: no pick before it ends" % index, RunState.cards.size() == index, str(RunState.cards))
		if skipped:
			skip.skip()
		else:
			day.end_day(true)
			check("day %d: played, the pick is left to the evening" % index, RunState.cards.size() == index)
			CardDeck.auto_pick()
		var cash := 0
		if index < FRIDAY:
			check("day %d: the first card is picked (%s)" % [index, "skipped" if skipped else "played"],
					RunState.cards.size() == index + 1 and RunState.cards[index] == _ids(index)[0],
					str(RunState.cards))
			cash = CardDeck.card(RunState.cards[index]).cash
		check("day %d: paid the card's cash only" % index, RunState.run_total == before + cash
				and (cash > 0) == (index == THURSDAY), "$%d, was $%d" % [RunState.run_total, before])
		if not skipped and index < FRIDAY:
			RunState.advance()
	check("no card after Friday", RunState.cards.size() == 4 and board_run.is_week_done(), str(RunState.cards))


func _test_loss() -> void:
	RunState.start_new_run(SEED)
	_pick_and_go(1)
	await _build_world()
	day.end_day(false)
	check("a lost day picks nothing", board_run.is_lost() and RunState.cards.size() == 1, str(RunState.cards))
	await _build_world()
	check("the board after a loss has no cards", RunState.running and RunState.day_index == 0
			and RunState.cards.is_empty(), str(RunState.cards))


## RunDebugSkip.debug_place, set in the inspector.
func _test_debug_export() -> void:
	RunState.reset()
	await _build_world(&"firefly_glade")
	day.end_day(true)
	CardDeck.auto_pick()
	check("debug_place is Monday's pick", RunState.place() == &"firefly_glade", str(RunState.cards))
	await _build_world()
	check("a board without one leaves it be", CardDeck.debug_place == &"firefly_glade", CardDeck.debug_place)
	CardDeck.debug_place = &""


## The ids [param evening] offers.
func _ids(evening: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for card in CardDeck.offers(evening):
		ids.append(card.id)
	return ids


## Picks today's card number [param choice] and goes on to the next day.
func _pick_and_go(choice: int) -> void:
	CardDeck.pick(_ids(RunState.day_index)[choice])
	RunState.advance()


## Everything the week of [param run_seed] offers, taking the first card each evening.
func _whole_week(run_seed: int) -> String:
	RunState.start_new_run(run_seed)
	var offered := ""
	for evening in CardDeck.EVENINGS:
		offered += str(_ids(evening))
		_pick_and_go(0)
	return offered


func _two_different(ids: Array[StringName], from: Array[StringName]) -> bool:
	return ids.size() == 2 and ids[0] != ids[1] and from.has(ids[0]) and from.has(ids[1])


func _clear_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)


## A Day, a Run of the real week and a RunDebugSkip, with nobody on the board yet.
func _build_world(debug_place: StringName = &"") -> void:
	await _clear_world()
	world = Node3D.new()
	root.add_child(world)
	# So a day has customers, and can be lost. None come: it never starts.
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	world.add_child(spawner)
	var deliveries := Deliveries.new()
	world.add_child(deliveries)
	day = Day.new()
	day.spawner = spawner
	day.deliveries = deliveries
	world.add_child(day)
	board_run = Run.new()
	board_run.plan = week
	board_run.day = day
	board_run.spawner = spawner
	board_run.deliveries = deliveries
	board_run.new_run_seed = SEED
	skip = RunDebugSkip.new()
	skip.run = board_run
	skip.reload_on_skip = false
	skip.debug_place = debug_place
	world.add_child(skip)
	world.add_child(board_run)
	await wait_frames(2)

extends GameTest
## What the evening's shop sells (Shop, data/upgrades/): the patient net and the
## busy saw on Monday, and two a day to Thursday
## that the run doesn't own and that do something in its place, one or none when that's all
## that's left, the same again for the same seed, none passed over the evening before unless there's
## nothing else, and paid for once with the run's money. The price is the
## evening's, the same for both, and climbs through the week.

const SEEDS := 50
const FRIDAY := 4
## Monday to Thursday.
const PRICES := [80, 150, 220, 280]


func run() -> void:
	RunState.reset()
	RunState.forced_place = &""
	check("no run going: nothing on offer", Shop.offers().is_empty())
	_test_upgrades()
	_test_offers()
	_test_running_out()
	_test_passed_over()
	_test_buying()
	_test_prices()
	_test_forgetting()
	RunState.reset()


func _test_upgrades() -> void:
	for id in Shop.UPGRADES:
		var each := Shop.upgrade(id)
		check("%s has a title, a text and a picture" % id, each != null and each.id == id
				and each.title != "" and each.text != "" and each.picture != null)
	var placed := Shop.UPGRADES.filter(func(id: StringName) -> bool: return Shop.upgrade(id).place != &"")
	check("one upgrade for each place", placed.map(func(id: StringName) -> StringName:
			return Shop.upgrade(id).place) == CardDeck.PLACES, str(placed))


func _test_offers() -> void:
	var wrong: Array[String] = []
	var second: Dictionary[String, bool] = {}
	var saw_later := 0
	var saw_tuesday := 0
	for run_seed in range(1, SEEDS + 1):
		for place in CardDeck.PLACES:
			RunState.start_new_run(run_seed)
			CardDeck.pick(place)
			for day in FRIDAY:
				RunState.run_total = 1000
				var offers := Shop.offers()
				var again := Shop.offers()
				var ids := offers.map(func(each: Upgrade) -> StringName: return each.id)
				if offers.size() != 2 or ids[0] == ids[1] or again != offers:
					wrong.append("seed %d day %d: %s" % [run_seed, day, ids])
				for each in offers:
					if Shop.owns(each.id) or each.place not in [&"", place]:
						wrong.append("seed %d day %d in %s: %s" % [run_seed, day, place, each.id])
				if day == 0 and ids != [&"patient_net", &"busy_saw"]:
					wrong.append("seed %d on Monday: %s" % [run_seed, ids])
				elif day == 1:
					second[str(ids)] = true
				# The net was bought on Monday.
				if day > 0 and &"busy_saw" in ids:
					saw_later += 1
					saw_tuesday += int(day == 1)
				for id: StringName in ids:
					if id in RunState.passed_over:
						wrong.append("seed %d day %d: %s two evenings running" % [run_seed, day, id])
				Shop.buy(offers[0])
				Shop.close(offers)
				if RunState.passed_over != ([ids[1]] as Array[StringName]):
					wrong.append("seed %d day %d: passed over %s" % [run_seed, day, RunState.passed_over])
				CardDeck.auto_pick()
				RunState.day_index += 1
			if not Shop.offers().is_empty():
				wrong.append("seed %d: a shop on Friday" % run_seed)
	check("the net and the saw on Monday, two every evening, never owned or for the other place, none on Friday",
			wrong.is_empty(), str(wrong.slice(0, 5)))
	check("seeds differ on Tuesday", second.size() > 5, "%d second offers" % second.size())
	check("the one not bought on Monday turns up later on some", saw_later > 0 and saw_later < SEEDS * CardDeck.PLACES.size(),
			"%d times" % saw_later)
	check("but never on Tuesday", saw_tuesday == 0, "%d times" % saw_tuesday)


func _test_running_out() -> void:
	RunState.start_new_run(3)
	CardDeck.pick(&"beetle_rocks")
	RunState.day_index = 1
	RunState.upgrades.assign([&"patient_net", &"busy_saw", &"extra_heart", &"sharp_axe", &"good_bait", &"tape_gun", &"scarecrow"])
	var last := Shop.offers()
	check("one left: only it", last.size() == 1 and last[0].id == &"rich_soil", str(last.size()))
	RunState.upgrades.append(&"rich_soil")
	check("none left: nothing", Shop.offers().is_empty())
	RunState.day_index = 0
	check("nor on Monday", Shop.offers().is_empty())


## With only one other left, one passed over comes back to make two.
func _test_passed_over() -> void:
	RunState.start_new_run(3)
	CardDeck.pick(&"beetle_rocks")
	RunState.day_index = 2
	RunState.upgrades.assign([&"patient_net", &"busy_saw", &"extra_heart", &"sharp_axe", &"good_bait"])
	RunState.passed_over.assign([&"tape_gun", &"rich_soil"])
	var ids := Shop.offers().map(func(each: Upgrade) -> StringName: return each.id)
	check("the one not passed over first, then one that was", ids.size() == 2 and ids[0] == &"scarecrow"
			and ids[1] in RunState.passed_over, str(ids))
	RunState.start_new_run(3)
	check("a new run has passed over nothing", RunState.passed_over.is_empty())


func _test_buying() -> void:
	RunState.start_new_run(3)
	CardDeck.pick(&"beetle_rocks")
	var offers := Shop.offers()
	RunState.run_total = Shop.price() - 1
	check("a dollar short: not sold", not Shop.can_afford() and not Shop.buy(offers[0])
			and RunState.upgrades.is_empty() and RunState.run_total == Shop.price() - 1)
	RunState.run_total = Shop.price() * 2
	check("sold, and paid for", Shop.buy(offers[0]) and Shop.owns(offers[0].id)
			and RunState.run_total == Shop.price(), "$%d" % RunState.run_total)
	check("not sold twice", not Shop.buy(offers[0]) and RunState.run_total == Shop.price())
	check("the other one as well, down to nothing", Shop.buy(offers[1]) and RunState.run_total == 0)


## The spec's, each evening, for either card.
func _test_prices() -> void:
	for evening in PRICES.size():
		for i in 2:
			RunState.start_new_run(3)
			CardDeck.pick(&"beetle_rocks")
			RunState.day_index = evening
			RunState.run_total = 1000
			check("evening %d: card %d costs $%d" % [evening + 1, i + 1, PRICES[evening]], Shop.price() == PRICES[evening]
					and Shop.buy(Shop.offers()[i]) and RunState.run_total == 1000 - PRICES[evening], "$%d" % RunState.run_total)


func _test_forgetting() -> void:
	RunState.start_new_run(3)
	check("a new run owns nothing", RunState.upgrades.is_empty())
	RunState.upgrades.append(&"sharp_axe")
	RunState.reset()
	check("neither does no run", RunState.upgrades.is_empty())

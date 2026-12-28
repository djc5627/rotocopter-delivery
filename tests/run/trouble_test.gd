extends GameTest
## Friday's trouble on the real board, in both places. The card picked on Thursday evening
## leaves Thursday as it is, and changes only its own row on Friday. More enemies: two more
## beetles, or two small moths in the glade, out from the start and counted by no other day.
## Rush hour: three more customers in the fourth wave with the same minimum. They all come out
## as homes free, and the count, the record and the results have them. Short day: 60 s less
## on the clock, with the waves and the gold customer sooner by the same share, and the horn's
## seconds still come on top. On every day the last wave comes well before the end. The week's own plan never changes.

const WEEK := "res://data/run/layouts/wild_week.tres"
const SMALL_ENEMIES: Dictionary[StringName, String] = {
	&"beetle_rocks": "res://entities/hazards/pest/pest.tscn",
	&"firefly_glade": "res://entities/hazards/moth/small_moth.tscn",
}
## Small enemies on Friday without the card.
const FRIDAY_ENEMIES: Dictionary[StringName, int] = {&"beetle_rocks": 4, &"firefly_glade": 0}
const THURSDAY := 3
const FRIDAY := 4
const SEED := 4321
## The spec's.
const MORE_ENEMIES := 2
const RUSH := 3
## Its wave, from 0.
const RUSH_WAVE := 3
## The time left after the last wave, at least (s).
const TIME_LEFT := 60.0
const SHORTER := 60.0

var level: Node
var day: Day
var spawner: CustomerSpawner
var pests: PestSpawner
var plan: RunPlan


func run() -> void:
	RunState.reset()
	RunState.forced_place = &""
	plan = load(WEEK) as RunPlan
	var own := _numbers()
	for place in CardDeck.PLACES:
		await _load(place, &"", THURSDAY)
		var thursday := _today()
		await _load(place, &"", FRIDAY)
		var friday := _today()
		check("%s: Friday without a card" % place, friday.pests == FRIDAY_ENEMIES[place]
				and friday.waves == plan.days[FRIDAY].wave_sizes and friday.length == plan.days[FRIDAY].day_length, str(friday))
		for card in CardDeck.TROUBLES:
			await _load(place, card, THURSDAY)
			check("%s, %s: Thursday is the same" % [place, card], _today() == thursday, str(_today()))
			await _load(place, card, FRIDAY)
			_check_friday("%s, %s" % [place, card], card, friday)
			if card == &"more_enemies":
				_check_enemies(place)
	check("the week's own plan hasn't changed", _numbers() == own)
	await _rush_hour()
	await _short_day_and_horn()
	level.free()
	RunState.reset()


## Only what [param card] changes is different from [param without].
func _check_friday(label: String, card: StringName, without: Dictionary) -> void:
	var now := _today()
	var wanted := without.duplicate(true)
	match card:
		&"more_enemies":
			wanted.pests += MORE_ENEMIES
		&"rush_hour":
			var waves: PackedInt32Array = wanted.waves
			waves[RUSH_WAVE] += RUSH
			wanted.waves = waves
			wanted.customers += RUSH
			# More orders, dealt anew.
			wanted.orders = now.orders
			check("%s: every order is the week's own" % label, now.orders.size() == without.orders.size() + RUSH
					and now.orders.all(func(id: StringName) -> bool: return without.orders.has(id)), str(now.orders))
		&"short_day":
			wanted.length -= SHORTER
			var share: float = wanted.length / without.length
			for i in wanted.times.size():
				wanted.times[i] *= share
			check("%s: the waves are squeezed too" % label, is_equal_approx(now.times[-1], 176.0), str(now.times))
			check("%s: and the gold customer's time" % label, spawner._part_time >= plan.days[FRIDAY].part_from * share
					and spawner._part_time <= plan.days[FRIDAY].part_to * share and spawner._part_time < now.times[1],
					"%.1f s" % spawner._part_time)
	check("%s: the last wave comes with time to serve it" % label, now.times[-1] <= now.length - TIME_LEFT)
	check("%s: Friday" % label, now == wanted and now != without, "%s, wanted %s" % [now, wanted])


func _check_enemies(place: StringName) -> void:
	day.start_now()
	var small := pests.pests().filter(func(pest: Pest) -> bool: return pest != pests.guard())
	check("%s: %d small enemies are out" % [place, FRIDAY_ENEMIES[place] + MORE_ENEMIES],
			small.size() == FRIDAY_ENEMIES[place] + MORE_ENEMIES, "%d" % small.size())
	check("%s: the place's own, and the guard" % place, pests.guard() != null
			and small.all(func(pest: Pest) -> bool: return pest.scene_file_path == SMALL_ENEMIES[place]))
	var routes := {}
	for pest: Pest in small:
		routes[pests.route_of(pest)] = true
	check("%s: on every route" % place, routes.size() == pests.routes.size(), "%d of %d" % [routes.size(), pests.routes.size()])


## Serves everybody, and jumps to each wave once nobody's waiting.
func _rush_hour() -> void:
	await _load(&"beetle_rocks", &"rush_hour", FRIDAY)
	disable_pests()
	# The gold customer too.
	var total := plan.days[FRIDAY].customer_count() + RUSH + 1
	check("rush hour: the day has them all", day.day_customers() == total and day.customers_left() == total,
			"%d, %d left" % [day.day_customers(), day.customers_left()])
	check("rush hour: the count is up to the same minimum", Hud.count_text(day) == "0 / %d" % plan.days[FRIDAY].min_served,
			Hud.count_text(day))
	var came := [0]
	spawner.customer_spawned.connect(func(_c: Character, _h: Home) -> void: came[0] += 1)
	day.start_now()
	var most_held := 0
	for i in 60 * FPS:
		if spawner.customers_left() == 0:
			break
		var waiting := spawner.waiting_customers().filter(func(c: Character) -> bool: return c.wants_package())
		if spawner._waves_out == RUSH_WAVE + 1:
			most_held = maxi(most_held, spawner.held_over())
		for customer: Character in waiting:
			day.deliveries.delivered.emit("handed_over", Home.of_customer(customer), customer.global_position)
			customer.serve_by_mailbox(null)
			# Not waiting for the balloon.
			customer.queue_free()
		if waiting.is_empty() and spawner._waves_out < spawner.wave_times.size():
			spawner._elapsed = spawner.wave_times[spawner._waves_out]
		await physics_frame
	check("rush hour: more than there are homes, so some wait their turn", most_held > 0
			and spawner.wave_sizes[RUSH_WAVE] > spawner.get_homes().size(), "%d held, %d homes" % [most_held, spawner.get_homes().size()])
	check("rush hour: all of them come out", came[0] == total and spawner.customers_left() == 0, "%d of %d" % [came[0], total])
	check("rush hour: and count as served", day.served == total, "%d" % day.served)
	day.end_day()
	var record: Dictionary = RunState.records[-1]
	check("rush hour: the record has them", record.customers == total and record.served == total, str(record))
	var results := level.find_children("*", "DayResults", true, false)[0] as DayResults
	await wait_seconds(day.results_delay + 0.5)
	check("rush hour: and so do the results", results.stat_text("Served") == "%d / %d" % [total, total],
			results.stat_text("Served"))


func _short_day_and_horn() -> void:
	var horn := CopterBook.book().part(&"horn")
	await _load(&"beetle_rocks", &"short_day", FRIDAY, true)
	var wanted := plan.days[FRIDAY].day_length - SHORTER + horn.fine_amount
	check("short day: the horn's seconds are on top", horn.fine_amount > 0.0 and is_equal_approx(day.day_length, wanted),
			"%.0f s, wanted %.0f" % [day.day_length, wanted])
	for each in plan.days:
		check("%s: the last wave comes with time to serve it" % each.day_name, each.wave_times[-1] <= each.day_length - TIME_LEFT)


## The board on day [param index] of a week at [param place], with [param card] picked on
## Thursday evening ("" for none).
func _load(place: StringName, card: StringName, index: int, horn := false) -> void:
	if is_instance_valid(level):
		level.free()
	RunState.start_new_run(SEED)
	RunState.cards.assign([place, &"three_part", &"surprise"])
	if card != &"":
		RunState.cards.append(card)
	RunState.day_index = index
	if horn:
		RunState.win_part(&"horn")
	level = load_level()
	await wait_frames(3)
	day = level.get_node(^"Day") as Day
	spawner = day.spawner
	pests = day.pest_spawner


## Everything about today a trouble could change.
func _today() -> Dictionary:
	var held := spawner._held
	spawner._held = spawner.day_customers()
	var orders := spawner.upcoming_orders().map(func(item: DeliveryItem) -> StringName: return item.id)
	spawner._held = held
	return {
		"pests": pests.max_for_day(),
		"waves": spawner.wave_sizes.duplicate(),
		"times": spawner.wave_times.duplicate(),
		"recipes": spawner.recipe_counts.duplicate(),
		"orders": orders,
		"customers": day.day_customers(),
		"minimum": day.minimum(),
		"length": day.day_length,
	}


## The numbers in the week's plan.
func _numbers() -> Array:
	return plan.days.map(func(each: DayPlan) -> Array:
		return [each.wave_sizes.duplicate(), each.wave_times.duplicate(), each.day_length, each.min_served])

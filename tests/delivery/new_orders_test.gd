extends GameTest
## The three-part orders and "Surprise me!". Three things in any order make a pond, also put
## in one by one at the packing table, and any two of them make what they made before or
## nothing. Over the seeds, with either place and either evening: a card changes nothing on
## the evening it's picked, and then the days the spec says. A day has two surprises in place
## of favourites, none in the first wave, and nothing else in it moves. A customer who wants
## a surprise takes any sealed package, by hand, by throw and by mail, and pays for each thing
## in it. One who ordered exactly what lies there gets it first, though further off. A
## surprise alone gives no box a tick, and shows the "?" in its bubble and on its ticket.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const WEEK := "res://data/run/layouts/wild_week.tres"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const FIREWOOD := preload("res://data/items/firewood.tres")
const FISH_STUMP := preload("res://data/items/fish_stump.tres")
const TANK := preload("res://data/items/glowing_tank.tres")
const MUSHROOM_LOG := preload("res://data/items/mushroom_log.tres")
const MUSHROOM_POND := preload("res://data/items/mushroom_pond.tres")
const MOONLIT_POND := preload("res://data/items/moonlit_pond.tres")
const SURPRISE := preload("res://data/items/surprise.tres")
const PONDS: Array[DeliveryItem] = [MUSHROOM_POND, MOONLIT_POND]
const ORDERINGS := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
const SEEDS := 50
const SEED := 4321
## The spec's extra money for a three-part order, and the surprises in a day.
const POND_PAY := 20
const SPEC_SURPRISES := 2
const FAR := Vector3(0, 0, 25)

var world: Node3D
var elf: Elf
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	RunState.reset()
	await wait_frames(1)
	_any_order()
	# The places the cards pick, not the tests' own.
	RunState.forced_place = &""
	for i in CardDeck.PLACES.size():
		for evening: int in [1, 2]:
			_three_part_days(CardDeck.PLACES[i], PONDS[i], PONDS[1 - i], evening)
			_surprise_days(CardDeck.PLACES[i], evening)
	_small_bags()
	RunState.reset()

	world = make_world(Vector3(80, 1, 80))
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	await wait_frames(3)
	await _at_the_table()
	await _takes_anything()
	await _exact_first()
	await _no_tick()


func _any_order() -> void:
	var pairs := {[BOWL, LOG]: FISH_STUMP, [BOWL, JAR]: null, [LOG, JAR]: MUSHROOM_LOG, [BOWL, LAMP]: TANK, [LOG, LAMP]: null}
	for pond in PONDS:
		var parts := pond.ingredients
		check("%s: three things, $%d more" % [pond.display_name, POND_PAY], parts.size() == 3
				and pond.pay_bonus == POND_PAY, "%d, $%d" % [parts.size(), pond.pay_bonus])
		var wrong := []
		for ordering: Array in ORDERINGS:
			var box := make_open_box(null, 0, Vector3.ZERO)
			for i: int in ordering:
				box.take_in(parts[i])
			if not box.seal() or not box.is_sealed() or box.item != pond:
				wrong.append(ordering)
			box.free()
		check("%s: any order makes it" % pond.display_name, wrong.is_empty(), str(wrong))
		for pair: Array in pairs:
			if not parts.has(pair[0]) or not parts.has(pair[1]):
				continue
			for flip: bool in [false, true]:
				var box := make_open_box(null, 0, Vector3.ZERO)
				box.take_in(pair[1 if flip else 0])
				box.take_in(pair[0 if flip else 1])
				var makes: DeliveryItem = pairs[pair]
				check("%s: only the %s and the %s: %s" % [pond.display_name, pair[0].id, pair[1].id,
						makes.display_name if makes else "nothing"], RecipeBook.product_of(box.contents()) == makes
						and box.seal() == (makes != null))
				box.free()
	check("a surprise isn't a recipe", SURPRISE.takes_any and not RecipeBook.book().recipes.has(SURPRISE))


## The card picked on [param evening] (1 is Tuesday's), with [param place].
func _three_part_days(place: StringName, pond: DeliveryItem, other: DeliveryItem, evening: int) -> void:
	var label := "%s, picked on evening %d" % [place, evening]
	var place_recipe := CardDeck.card(place).recipe
	var expected := [FISH_STUMP, place_recipe, FISH_STUMP, FISH_STUMP, pond]
	# The day after its evening, and Friday.
	expected[evening + 1] = pond
	for day in 5:
		_run_with(place, &"three_part", evening, day, SEED)
		var before := DayDemand.recipe(day)
		check("%s: day %d's recipe" % [label, day], before == expected[day], "%s" % before.id)
		check("%s: day %d: the pond is only on the board from the next morning" % [label, day],
				RunState.is_open(pond) == (day > evening) and not RunState.is_open(other))
		if day == evening:
			RunState.cards.append(&"three_part")
			check("%s: that evening nothing changes today" % label, DayDemand.recipe(day) == before
					and not RunState.is_open(pond))
			check("%s: but tomorrow's is known" % label, DayDemand.recipe(day + 1) == pond)
			RunState.running = false
			check("%s: a lost run has no card" % label, DayDemand.three_part(day + 1) == null)


## The same day's bag with the surprise card and without.
func _surprise_days(place: StringName, evening: int) -> void:
	var label := "%s, picked on evening %d" % [place, evening]
	var plan := load(WEEK) as RunPlan
	var wrong := []
	var early := []
	var first_wave := []
	var left_out := []
	var places := {}
	for day in 5:
		var singles := plan.days[day].single_counts()
		for i in SEEDS:
			_run_with(place, &"surprise", evening, day, SEED + i)
			var bag := _todays_bag(singles)
			if day == evening:
				RunState.cards.append(&"surprise")
				if _todays_bag(singles) != bag:
					early.append([day, SEED + i])
			# The same week without the card.
			RunState.cards.assign(RunState.cards.map(func(id: StringName) -> StringName:
					return &"fragile" if id == &"surprise" else id))
			var without := _todays_bag(singles)
			var favourite := DayDemand.favourite(day)
			var count := bag.count(SURPRISE)
			var rest := bag.duplicate()
			for at in rest.size():
				if rest[at] == SURPRISE:
					rest[at] = favourite
					places[at] = true
					if at < singles[0]:
						first_wave.append([day, SEED + i])
			if count != (SPEC_SURPRISES if day > evening else 0) or rest != without:
				wrong.append([day, SEED + i, count])
			for item in DayDemand.open_items(day):
				if not bag.has(item):
					left_out.append([day, SEED + i, item.id])
	check("%s: %d surprises a day after it, and nothing else moves" % [label, SPEC_SURPRISES],
			wrong.is_empty(), str(wrong.slice(0, 3)))
	check("%s: none that same day" % label, early.is_empty(), str(early.slice(0, 3)))
	check("%s: none in the first wave" % label, first_wave.is_empty(), str(first_wave.slice(0, 3)))
	check("%s: every open item is still ordered" % label, left_out.is_empty(), str(left_out.slice(0, 3)))
	check("%s: they come at any time after it" % label, places.size() > SPEC_SURPRISES * 2, str(places.keys()))


## Too few orders for two surprises: the favourite keeps one.
func _small_bags() -> void:
	_run_with(&"beetle_rocks", &"surprise", 1, 3, SEED)
	var wrong := []
	for size in range(1, 8):
		var bag := DayDemand.bag(JAR, [BOWL, FIREWOOD], size, 0, SEED)
		if not bag.has(JAR) or bag.size() != size or bag.count(SURPRISE) > SPEC_SURPRISES:
			wrong.append(size)
	check("the favourite never goes altogether", wrong.is_empty(), str(wrong))


func _todays_bag(singles: PackedInt32Array) -> Array[DeliveryItem]:
	var favourite := DayDemand.favourite(RunState.day_index)
	var others := DayDemand.open_items(RunState.day_index).filter(
			func(item: DeliveryItem) -> bool: return item != favourite)
	var total := 0
	for count in singles:
		total += count
	return DayDemand.bag(favourite, others, total, singles[0], RunState.day_seed())


## A run on the morning of day [param day] that picks [param card] on [param evening], and
## cards that change no order on the others.
func _run_with(place: StringName, card: StringName, evening: int, day: int, with_seed: int) -> void:
	RunState.start_new_run(with_seed)
	var picks: Array[StringName] = [place, &"fragile", &"fragile", &"short_day"]
	picks[evening] = card
	RunState.cards.assign(picks.slice(0, day))
	RunState.day_index = day


## An elf puts the three in a box on the table one by one, and seals it there.
func _at_the_table() -> void:
	var table := add_scene(TABLE_SCENE, Vector3(-20, 0, 0), world) as PackingTable
	for pond in PONDS:
		var box := make_open_box(null, 0, Vector3(0, 0, 20), world)
		table.place(box)
		elf.global_position = table.global_position + Vector3(-1.0, 0, 0)
		elf.velocity = Vector3.ZERO
		elf.rotation.y = -PI * 0.5
		# A log second: the first two make a Fish Stump.
		for item in pond.ingredients:
			elf._pick_up(ItemBin.make_item(item, load(PACKAGE_SCENE), 0.0))
			await wait_frames(2)
			await _press(&"p1_grab", 2)
		check("table: a %s's three things go in one box" % pond.display_name, table.current() == box
				and box.contents() == pond.ingredients and not elf.is_carrying(), "%d in it" % box.count)
		await _press(&"p1_use", ceili((table.seal_time + 0.2) * FPS))
		check("table: and seal into it", box.is_sealed() and box.item == pond,
				str(box.item.id if box.item else &"nothing"))
		table.take(box)
		box.free()
	table.free()
	elf.global_position = FAR


func _takes_anything() -> void:
	var home := _home(Vector3.ZERO)
	# What it is, and how many things are in it.
	for kind: Array in [[BOWL, 1], [LAMP, 1], [FIREWOOD, 2], [FISH_STUMP, 2], [MUSHROOM_POND, 3]]:
		var item: DeliveryItem = kind[0]
		var extra: int = item.pay_bonus + deliveries.surprise_bonus * int(kind[1])
		for way: String in ["handed_over", "lawn", "mailbox", "doorstep"]:
			var customer := _customer(home, SURPRISE)
			await _reset()
			match way:
				"handed_over":
					elf._pick_up(_package(item, FAR))
					_stand_by(customer)
					await wait_frames(2)
					await _press(&"p1_grab", 6)
				"lawn":
					_throw_down(item, customer.global_position + Vector3(1.0, 0, 0))
				"mailbox":
					deliveries._on_package_mailed(_package(item, FAR), customer)
				"doorstep":
					customer.catches_throws = true
					var package := _package(item, customer.global_position + Vector3(0, 1, 3))
					deliveries._on_package_thrown(package, {})
					package._get_caught(customer.global_position + Vector3.UP, customer, customer)
			check("a surprise: %s, %s: $%d more" % [item.display_name, way, extra], results == [way]
					and customer.has_package and deliveries.score == int(deliveries.points[way]) + extra,
					"%s, $%d" % [results, deliveries.score])
			_clear(customer)
	check("the spec's bonus", deliveries.surprise_bonus == 4, "$%d" % deliveries.surprise_bonus)

	# Without the surprise, no extra.
	var usual := _customer(home, FISH_STUMP)
	await _reset()
	_throw_down(FISH_STUMP, usual.global_position)
	check("an ordinary order pays no surprise bonus", deliveries.score
			== int(deliveries.points.lawn) + FISH_STUMP.pay_bonus, "$%d" % deliveries.score)
	_clear(usual)

	# Not an open box, a loose thing or somebody else's.
	var customer := _customer(home, SURPRISE)
	await _reset()
	var open := make_open_box(BOWL, 1, Vector3(5, 0, 5), world)
	var loose := ItemBin.make_item(BOWL, load(PACKAGE_SCENE), 0.0)
	var addressed := _package(BOWL, FAR)
	var other := _home(Vector3(20, 0, 0))
	addressed.address = other
	var plain := _package(null, FAR)
	check("a surprise takes a plain package, for no extra", DeliveryRules.goes_to(plain, home, customer)
			and deliveries._bonus(plain, customer) == 0)
	check("but no open box, loose item or package for another home", not DeliveryRules.goes_to(open, home, customer)
			and not DeliveryRules.goes_to(loose, home, customer) and not DeliveryRules.goes_to(addressed, home, customer))
	loose.free()
	other.free()
	_clear(customer)
	home.free()


## A surprise and somebody who ordered a lamp, side by side, and a lamp nearer the surprise.
func _exact_first() -> void:
	var homes: Array[Home] = [_home(Vector3(-0.8, 0, 0)), _home(Vector3(0.8, 0, 0))]
	# The order they're looked at in mustn't matter.
	for flip: bool in [false, true]:
		for how: String in ["landed", "set down", "hit the surprise"]:
			var customers: Array[Character] = [_customer(homes[0], LAMP if flip else SURPRISE),
					_customer(homes[1], SURPRISE if flip else LAMP)]
			var surprise := customers[1 if flip else 0]
			var exact := customers[0 if flip else 1]
			await _reset()
			var at := surprise.global_position.lerp(exact.global_position, 0.1)
			_deliver_lamp(how, at, surprise)
			check("%s: the exact order gets it, further off%s" % [how, " (first)" if flip else ""],
					results == ["lawn"] and exact.has_package and surprise.wants_package(), str(results))
			check("%s: and pays no surprise bonus" % how, deliveries.score
					== int(deliveries.points.lawn) + LAMP.pay_bonus, "$%d" % deliveries.score)
			# The next one, with nobody left who ordered it.
			await _reset()
			_deliver_lamp(how, at, surprise)
			check("%s: the next one is the surprise's" % how, results == ["lawn"] and surprise.has_package, str(results))
			_clear(surprise)
			_clear(exact)
	# Two surprises: the nearer one, as ever.
	var near := _customer(homes[0], SURPRISE)
	var far := _customer(homes[1], SURPRISE)
	await _reset()
	_throw_down(BOWL, near.global_position.lerp(far.global_position, 0.3))
	check("two surprises: the nearer one gets it", near.has_package and far.wants_package())
	_clear(near)
	_clear(far)
	for home in homes:
		home.free()


func _deliver_lamp(how: String, at: Vector3, surprise: Character) -> void:
	match how:
		"landed":
			_throw_down(LAMP, at)
		"set down":
			deliveries._on_package_set_down(_package(LAMP, at))
		"hit the surprise":
			deliveries._on_landed(at, surprise, _package(LAMP, at), {})


func _no_tick() -> void:
	var overlay := BoxBubbles.new()
	world.add_child(overlay)
	var icons := CustomerIcons.new()
	world.add_child(icons)
	var tickets := OrderTickets.new()
	world.add_child(tickets)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 10), Vector3.ZERO)
	camera.current = true
	for i in 2:
		_home(Vector3(-4 + 8 * i, 0, -3))
	# One out and one to come, both surprises.
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 1
	spawner.respawn_delay = 60.0
	spawner.items = [SURPRISE] as Array[DeliveryItem]
	world.add_child(spawner)
	elf.global_position = Vector3(0, 0, 4)
	elf.rotation.y = 0.0
	var box := make_open_box(LAMP, 1, Vector3(0, 0, 3), world)
	await wait_seconds(1.5)
	var waiting := spawner.waiting_customers()
	check("setup: a surprise waits and one is next", waiting.size() == 1 and waiting[0].wanted_item == SURPRISE
			and spawner.upcoming_orders() == ([SURPRISE] as Array[DeliveryItem]))
	if waiting.is_empty():
		return
	var picture := ItemPicture.sticker_for(SURPRISE.model)
	check("a \"?\" in their bubble", icons.bubble_for(waiting[0]) != null
			and icons.bubble_for(waiting[0]).texture == picture)
	var plain_tickets := 0
	for ticket: Control in tickets.tickets() + tickets.next_tickets():
		plain_tickets += int(tickets.ticket_picture(ticket) == picture and tickets.ticket_ingredients(ticket).is_empty())
	check("and on their ticket and the next, with nothing under it", tickets.tickets().size() == 1
			and tickets.next_tickets().size() == 1 and plain_tickets == 2, "%d" % plain_tickets)
	check("no tick for surprises alone", overlay.bubble_for(box) != null and not overlay.bubble_for(box).has_tick())
	spawner._upcoming[0] = LAMP
	await wait_frames(2)
	check("a tick once the next one wants a lamp", overlay.bubble_for(box) != null and overlay.bubble_for(box).has_tick())
	spawner._upcoming[0] = SURPRISE
	waiting[0].wanted_item = LAMP
	await wait_frames(2)
	check("and when somebody waiting does", overlay.bubble_for(box) != null and overlay.bubble_for(box).has_tick())


## A package of [param item] thrown by nobody comes down at [param at].
func _throw_down(item: DeliveryItem, at: Vector3) -> void:
	deliveries._on_landed(at, null, _package(item, at), {})


func _reset() -> void:
	await wait_frames(1)
	results.clear()
	deliveries.score = 0


func _clear(customer: Character) -> void:
	customer.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf.global_position = FAR


func _stand_by(customer: Character) -> void:
	elf.global_position = flat(customer.global_position) + Vector3(0, 0, 1.0)
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0


func _press(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await wait_frames(frames)
	Input.action_release(action)
	await wait_frames(2)


func _home(at: Vector3) -> Home:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.has_yard = false
	home.customer_distance = 1.0
	home.position = at
	world.add_child(home)
	return home


func _customer(home: Home, wanted: DeliveryItem) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.catches_throws = false
	customer.routine = Character.Routine.STAND
	customer.wanted_item = wanted
	customer.transform = home.customer_spot()
	world.add_child(customer)
	home.customer = customer
	return customer


## A sealed package of [param item] (null: a plain one).
func _package(item: DeliveryItem, at: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = true
	package.position = at
	world.add_child(package)
	return package

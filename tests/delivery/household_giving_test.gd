extends GameTest
## Giving to a household (ElfHandOver.gifts, DeliveryRules.recipient). One press of Grab at any
## of them gives everyone there what's for them, each paid for and popped over its own person,
## also those out of reach and when the one faced gets nothing. What's for nobody stays in the
## arms in order, someone at the next home gets nothing, and an exact order comes before a
## surprise. Anyone knocked down, getting up or going home is passed over. What's outlined is
## who gets something. A throw that hits the wrong one reaches the one it's for, however far
## along, fragile or not. With nobody there it's for, the one hit shakes their head and a
## fragile one breaks. Builds its own scene for each case: two homes facing +Z, a spawner, a
## Deliveries and an elf facing them.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const FIREWOOD := preload("res://data/items/firewood.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const SURPRISE := preload("res://data/items/surprise.tres")
const FAR := Vector3(0, 0, 25)
## Where the elf stands from the one it faces, out to the side away from the others.
const OUT := 1.4
const ASIDE := 0.6

var world: Node3D
var spawner: CustomerSpawner
var deliveries: Deliveries
var elf: Elf
var people: Array[Character] = []
var results: Array[String] = []
var handed: Array[Character] = []


func run() -> void:
	await _test_all_three()
	await _test_rest_stays()
	await _test_faced_gets_nothing()
	await _test_next_home()
	await _test_surprise()
	await _test_same_order()
	await _test_passed_over()
	await _test_coming_out()
	await _test_recipient()
	await _test_throws()
	world.free()


func _test_all_three() -> void:
	# At either end of the row, with the stack in another order than theirs.
	for faced: int in [0, 2]:
		var label := "facing person %d" % faced
		await _start([LAMP, JAR, FIREWOOD])
		var places := people.map(func(c: Character) -> Vector3: return c.global_position)
		_face(faced)
		var stack := await _give([JAR, FIREWOOD, LAMP])
		check("%s, setup: the others are out of reach" % label, range(3).all(func(i: int) -> bool:
				return (_away(people[i]) > elf.hand_over_range) == (i != faced)), str(people.map(_away)))
		check("%s: all three are outlined" % label, _is_same(elf.outline().targets(), people),
				str(elf.outline().targets()))
		await _press_grab()
		check("%s: one press gives each theirs" % label, people[0].carried_package() == stack[2]
				and people[1].carried_package() == stack[0] and people[2].carried_package() == stack[1]
				and not elf.is_carrying(), "%d left" % elf.carried_packages().size())
		check("%s: they pay three times" % label, results == ["handed_over", "handed_over", "handed_over"]
				and deliveries.score == _pay(LAMP) + _pay(JAR) + _pay(FIREWOOD),
				"%s, $%d" % [results, deliveries.score])
		var pops := deliveries.find_children("*", "Label3D", true, false)
		check("%s: with a pop over each" % label, pops.size() == 3 and places.all(func(at: Vector3) -> bool:
				return pops.any(func(pop: Label3D) -> bool: return flat(pop.global_position - at).length() < 0.1)),
				"%d pops" % pops.size())
		var heights := pops.map(func(pop: Label3D) -> float: return pop.global_position.y)
		heights.sort()
		check("%s: none over another" % label, heights.size() == 3 and heights[1] - heights[0] > 1.0
				and heights[2] - heights[1] > 1.0, str(heights))


func _test_rest_stays() -> void:
	await _start([LAMP, JAR])
	_face(0)
	var stack := await _give([LAMP, FIREWOOD, JAR])
	await _press_grab()
	check("two match: the third stays in the arms", people[0].has_package and people[1].has_package
			and elf.carried_packages() == [stack[1]], str(elf.carried_packages()))

	# Of two alike it's the upper one, and the others keep their order.
	await _start([LAMP])
	_face(0)
	stack = await _give([LAMP, LAMP, JAR])
	await _press_grab()
	check("the topmost one goes, the rest stay in order", people[0].carried_package() == stack[1]
			and elf.carried_packages() == [stack[0], stack[2]], str(elf.carried_packages()))


func _test_faced_gets_nothing() -> void:
	await _start([FISHBOWL, JAR, LAMP])
	_face(0)
	var stack := await _give([LAMP, FIREWOOD])
	check("only the furthest wants something: Grab is for them", elf.hand_over().has_target()
			and elf.hand_over().wrong_customer_in_reach() == null and _away(people[2]) > elf.hand_over_range)
	check("and only they are outlined", _is_same(elf.outline().targets(), [people[2]]), str(elf.outline().targets()))
	await _press_grab()
	check("they get it, and the faced one doesn't shake their head", people[2].carried_package() == stack[0]
			and people[0].wants_package() and people[1].wants_package() and not people[0].is_shaking_head()
			and elf.carried_packages() == [stack[1]])
	await _press_grab()
	check("nothing left for anyone: the faced one does", people[0].is_shaking_head()
			and elf.carried_packages() == [stack[1]] and results == ["handed_over"], str(results))


func _test_next_home() -> void:
	await _start([LAMP, JAR])
	var next := spawner.put_out_household(spawner.get_homes()[1], [FIREWOOD], true).customers[0]
	await until(next.household.is_landed, 3.0)
	# Between the two, a little nearer to the first.
	_face(0)
	elf.global_position.x = lerpf(people[0].global_position.x, next.global_position.x, 0.47)
	var stack := await _give([FIREWOOD, LAMP, JAR])
	check("setup: one at the next home is in reach too, further off", _away(next) < elf.hand_over_range
			and _away(next) > _away(people[0]) and elf.faces(next.global_position), "%.2f m" % _away(next))
	await _press_grab()
	check("someone at the next home gets nothing", next.wants_package() and not next.is_shaking_head()
			and handed == people and elf.carried_packages() == [stack[0]], "%d handed" % handed.size())
	await _press_grab()
	check("until the next press", next.carried_package() == stack[0])


func _test_surprise() -> void:
	await _start([SURPRISE, LAMP, JAR])
	_face(0)
	var stack := await _give([FIREWOOD, JAR, LAMP])
	await _press_grab()
	check("a surprise gets what nobody ordered", people[0].carried_package() == stack[0]
			and people[1].carried_package() == stack[2] and people[2].carried_package() == stack[1])

	await _start([SURPRISE, LAMP, JAR])
	_face(0)
	await _give([LAMP])
	await _press_grab()
	check("with one only, it's for who ordered it", people[1].has_package and people[0].wants_package()
			and not people[0].is_shaking_head())


func _test_same_order() -> void:
	for faced: int in [0, 2]:
		await _start([LAMP, JAR, LAMP])
		_face(faced)
		await _give([LAMP])
		await _press_grab()
		check("two want the same: the one faced gets it (%d)" % faced, people[faced].has_package
				and people[2 - faced].wants_package())


func _test_passed_over() -> void:
	for how: String in ["down", "getting up", "going home"]:
		await _start([LAMP, JAR, FIREWOOD])
		if how == "going home":
			people[1].go_home_time = 30.0
			people[1].go_home(people[1].household.home.door_position())
		else:
			people[1].set_physics_process(false)
			people[1].state = Character.State.DOWN if how == "down" else Character.State.GETTING_UP
		_face(0)
		var stack := await _give([LAMP, JAR, FIREWOOD])
		check("one %s isn't outlined" % how, _is_same(elf.outline().targets(), [people[0], people[2]]))
		await _press_grab()
		check("one %s is passed over" % how, not people[1].has_package and people[0].has_package
				and people[2].has_package and elf.carried_packages() == [stack[1]])
		if how != "going home":
			check("one %s still waits" % how, people[1].wants_package())

	await _start([LAMP, JAR])
	people[1].set_physics_process(false)
	people[1].state = Character.State.DOWN
	_face(0)
	await _give([JAR])
	await _press_grab()
	check("only one lying down wants it: the faced one shakes their head", people[0].is_shaking_head()
			and elf.is_carrying() and people[1].wants_package())


## Those still hopping out of the door are served like anyone waiting.
func _test_coming_out() -> void:
	await _start([LAMP, JAR, FIREWOOD], false, false)
	_face(0)
	await _give([LAMP, JAR, FIREWOOD])
	check("setup: they're still coming out", people.all(func(c: Character) -> bool: return c.is_coming_out()))
	await _press_grab()
	check("still coming out, each gets theirs", people.all(func(c: Character) -> bool: return c.has_package)
			and results.size() == 3, str(results))


func _test_recipient() -> void:
	await _start([JAR, SURPRISE, LAMP])
	var lamp := _package(LAMP)
	check("it's for themselves first", DeliveryRules.recipient(lamp, people[2]) == people[2]
			and DeliveryRules.recipient(lamp, people[1]) == people[1])
	check("then for an exact order", DeliveryRules.recipient(lamp, people[0]) == people[2])
	check("then for a surprise", DeliveryRules.recipient(_package(FISHBOWL), people[0]) == people[1])
	var bowl := _package(FISHBOWL)
	people[1].serve_by_mailbox(_package(JAR))
	check("nobody left who wants it: nobody", DeliveryRules.recipient(bowl, people[0]) == null)
	# With no household they're alone, whoever stands beside them.
	people[0].household = null
	check("alone, it's never for anyone else", DeliveryRules.recipient(lamp, people[0]) == null
			and people[2].wants_package())


func _test_throws() -> void:
	for taped: bool in [false, true]:
		for catches: bool in [false, true]:
			var label := "%s, %s" % ["fragile" if taped else "plain", "they catch" if catches else "they don't catch"]
			await _start([JAR, FISHBOWL, LAMP], catches)
			check("setup: too far along to be theirs by landing", flat(people[2].global_position
					- people[0].global_position).length() > deliveries.drop_range)
			var box := await _throw_at(people[0], LAMP, taped)
			check("%s: the one it's for gets it" % label, people[2].has_package and people[0].wants_package()
					and people[1].wants_package() and results == ["lawn"], str(results))
			check("%s: whole, and nobody shakes their head" % label, is_instance_valid(box) and not box.is_broken()
					and not people[0].is_shaking_head())
			check("%s: they fetch it" % label, await until(func() -> bool:
					return people[2].carried_package() == box, 4.0))

			await _start([JAR, FISHBOWL], catches)
			box = await _throw_at(people[0], LAMP, taped)
			check("%s, for nobody there: the one hit shakes their head" % label, people[0].is_shaking_head()
					and people[0].wants_package() and people[1].wants_package() and not people[1].is_shaking_head()
					and results == ["wrong_item"], str(results))
			check("%s, for nobody there: it %s" % [label, "breaks" if taped else "stays whole"],
					(not is_instance_valid(box) or box.is_broken()) == taped)


## A fresh world with a household wanting [param orders] at the first home, all
## landed unless [param landed] is off.
func _start(orders: Array[DeliveryItem], catches := false, landed := true) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	results.clear()
	handed.clear()
	for x: float in [0.0, -2.9]:
		var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
		home.has_mailbox = false
		home.has_yard = false
		# Clear of the house, which would push them off their places.
		home.customer_distance = 1.0
		home.position = Vector3(x, 0, 0)
		world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.waiting_count = 0
	spawner.catches_throws = catches
	world.add_child(spawner)
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	elf.package_handed_over.connect(func(_p: Package, to: Character) -> void: handed.append(to))
	await wait_frames(3)
	spawner.start()
	var household := spawner.put_out_household(spawner.get_homes()[0], orders, true)
	people = household.customers.duplicate()
	if landed:
		await until(household.is_landed, 3.0)


## Puts the elf in front of person [param i], facing the homes, with the others on one side.
func _face(i: int) -> void:
	var side := -1.0 if i == 0 else 1.0
	elf.global_position = flat(people[i].global_position) + Vector3(side * ASIDE, 0, OUT)
	elf.rotation.y = 0.0


## Puts packages of [param items] in the elf's arms, the first at the bottom.
func _give(items: Array[DeliveryItem]) -> Array[Package]:
	var stack: Array[Package] = []
	for item in items:
		stack.append(_package(item))
		elf._pick_up(stack[-1])
	await wait_frames(3)
	return stack


func _package(item: DeliveryItem, at := FAR + Vector3(10, 0.3, 0), taped := false) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.lifetime = 0.0
	package.position = at
	world.add_child(package)
	package.fragile = taped
	return package


## Throws a package of [param item] straight at [param customer], and waits until it's down.
func _throw_at(customer: Character, item: DeliveryItem, taped: bool) -> Package:
	var target := customer.global_position + Vector3.UP * 0.8
	var from := target + Vector3(0, 0.2, 5)
	var box := _package(item, from, taped)
	var hit: Array[Object] = []
	box.landed.connect(func(_at: Vector3, what: Object) -> void: hit.append(what))
	deliveries._on_package_thrown(box, {})
	var across := flat(target - from)
	box.launch(from, ThrowArc.launch_velocity(across, across.length(), 10.0, Vector3.ZERO,
			ThrowArc.default_gravity(), from.y - target.y))
	await until(func() -> bool: return not hit.is_empty(), 3.0)
	check("setup: it hits the one it's thrown at", not hit.is_empty() and Character.from_collider(hit[0]) == customer)
	return box


func _press_grab() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
	await after_grab()


func _pay(item: DeliveryItem) -> int:
	return int(deliveries.points["handed_over"]) + item.pay_bonus


func _away(customer: Character) -> float:
	return flat(customer.global_position - elf.global_position).length()


## Whether [param a] and [param b] are the same things in any order.
func _is_same(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(each: Variant) -> bool: return b.has(each))

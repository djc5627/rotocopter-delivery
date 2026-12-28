extends GameTest
## Fragile boxes. With the card, from the morning after it's picked, every package sealed has
## tape on it, wherever it's sealed, and customers catch throws. A thrown one breaks on the
## ground (1.5 m from its customer too), a tree, a home's roof, the raider, a beetle, someone
## who isn't waiting and a customer it isn't for: the box is gone and each thing in it lies
## loose on open ground, never in a creek. Its customer catches it as it passes within
## catch_reach, no higher than catch_height, however fast it flies; the nearest one who
## ordered exactly that, before a surprise it reaches first. Set down, knocked loose or
## dropped by the raider it's whole, and one knocked loose into its customer isn't a delivery.
## Every kind of delivery pays fragile_bonus more. Without the card a throw landing 1.5 m
## away is a delivery, and a customer who catches throws still only takes what's theirs.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
const FIREWOOD := preload("res://data/items/firewood.tres")
const FISH_STUMP := preload("res://data/items/fish_stump.tres")
const POND := preload("res://data/items/mushroom_pond.tres")
const SURPRISE := preload("res://data/items/surprise.tres")
const FAR := Vector3(0, 0, 25)
## How far beside its customer a throw lands: in drop_range, out of catch_reach.
const BESIDE := 1.5
const SEED := 4321

var world: Node3D
var elf: Elf
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	RunState.reset()
	_the_card()
	await _on_the_board()
	RunState.reset()
	Package.seal_fragile = false

	world = make_world(Vector3(80, 1, 80))
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	elf = add_scene(ELF_SCENE, FAR, world) as Elf
	await wait_frames(3)
	await _sealing()
	await _on_the_ground()
	await _on_things()
	await _on_people()
	await _on_hazards()
	await _spilling()
	await _caught()
	await _who_catches()
	await _only_a_throw()
	await _real_throw()
	await _bonus()
	await _without()


func _the_card() -> void:
	RunState.start_new_run(SEED)
	RunState.cards.assign([&"beetle_rocks", &"fragile"])
	check("the card counts from the morning after its evening", not RunState.has_card_on(&"fragile", 1)
			and RunState.has_card_on(&"fragile", 2) and RunState.has_card_on(&"fragile", 4))
	RunState.running = false
	check("and not once the run is lost", not RunState.has_card_on(&"fragile", 2))


## The real board on the evening it's picked and the day after, and on that day without it.
func _on_the_board() -> void:
	for week: Array in [[&"fragile", 1, false], [&"fragile", 2, true], [&"surprise", 2, false]]:
		RunState.start_new_run(SEED)
		RunState.cards.assign([&"beetle_rocks", week[0]])
		RunState.day_index = week[1]
		var level := load_level()
		await wait_frames(3)
		var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
		check("board: %s picked on Tuesday, day %d: %s" % [week[0], week[1], "fragile" if week[2] else "as ever"],
				Package.seal_fragile == week[2] and spawner.catches_throws == week[2])
		level.free()


func _sealing() -> void:
	for on: bool in [true, false]:
		Package.seal_fragile = on
		var counter := add_scene(COUNTER_SCENE, Vector3(-20, 0, 0), world) as PackageCounter
		var table := add_scene(TABLE_SCENE, Vector3(-20, 0, 5), world) as PackingTable
		var boxes: Array[Package] = []
		for i in 3:
			boxes.append(make_open_box(LOG, 1, Vector3(-20, 0, 10 + i), world))
		counter.place(boxes[1], 0)
		table.place(boxes[2], 0)
		await wait_frames(2)
		check("sealing: an open box is never fragile", boxes.all(func(box: Package) -> bool: return not box.fragile))
		for box in boxes:
			box.work_seal(1.0, 1.0)
		check("sealing: on the ground, shelf and table: %s" % ("taped" if on else "no tape"),
				boxes.all(func(box: Package) -> bool: return box.is_sealed() and box.fragile == on))
		var taped := (boxes[0].get_node(^"Mesh") as MeshInstance3D).mesh
		var other := _package(FIREWOOD, FAR, not on)
		check("sealing: it shows", taped != (other.get_node(^"Mesh") as MeshInstance3D).mesh)
		Package.seal_fragile = not on
		check("sealing: and it stays as it was sealed", boxes[0].fragile == on)
		counter.free()
		table.free()
		await _clear()
	Package.seal_fragile = false


func _on_the_ground() -> void:
	var customer := _customer(Vector3.ZERO, BOWL)
	var at := Vector3(BESIDE, 0, 0)
	var box := _throw(BOWL, at, at + Vector3(0, 1, 5))
	await _landed(box)
	_check_broken("ground, %.1f m from its customer" % BESIDE, [BOWL])
	check("ground: it's no delivery", results.is_empty() and customer.wants_package()
			and BESIDE < deliveries.drop_range, str(results))
	await _clear()


func _on_things() -> void:
	var tree := add_scene(TREE_SCENE, Vector3.ZERO, world) as Node3D
	await wait_frames(2)
	await _landed(_throw(BOWL, Vector3(0, 0.6, 0), Vector3(0, 0.8, 5), 5.0))
	_check_broken("tree", [BOWL])
	check("tree: on the thrower's side", _lying().size() == 1 and _lying()[0].global_position.z > 0.2,
			str(_places()))
	tree.free()
	await _clear()

	# Over the ridge: it spills in front all the same.
	var home := _home(Vector3.ZERO)
	await wait_frames(2)
	var shape := home.get_wall_shape()
	var wall := (shape.shape as BoxShape3D).size
	var top := shape.global_position.y + wall.y * 0.5
	await _landed(_throw(POND, Vector3(0, top, shape.global_position.z - wall.z * 0.4), Vector3(0, top + 1.0, 4), 80.0))
	_check_broken("roof", POND.ingredients)
	check("roof: outside, in front", _lying().all(func(item: Package) -> bool:
			return item.global_position.z > shape.global_position.z + wall.z * 0.5), str(_places()))
	home.free()
	await _clear()

	var counter := add_scene(COUNTER_SCENE, Vector3.ZERO, world) as PackageCounter
	await wait_frames(2)
	await _landed(_throw(BOWL, Vector3(0, 0.5, 0), Vector3(0, 0.8, 4), 5.0))
	_check_broken("shelf", [BOWL])
	check("shelf: and doesn't land on it", counter.free_slots().size() == counter.slot_count)
	counter.free()
	await _clear()


func _on_people() -> void:
	var customer := _customer(Vector3.ZERO, JAR)
	await _landed(_throw(BOWL, Vector3(0, 0.8, 0), Vector3(0, 1, 5), 10.0))
	_check_broken("a customer it isn't for", [BOWL])
	check("a customer it isn't for: they shake their head", results == ["wrong_item"] and customer.wants_package()
			and customer.is_shaking_head() and customer.state != Character.State.DOWN, str(results))
	await _clear()

	var bystander := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	bystander.routine = Character.Routine.STAND
	world.add_child(bystander)
	await wait_frames(2)
	await _landed(_throw(BOWL, Vector3(0, 0.8, 0), Vector3(0, 1, 5), 10.0))
	_check_broken("somebody not waiting", [BOWL])
	check("somebody not waiting: goes down", bystander.state == Character.State.DOWN and results == ["bonk"], str(results))
	await _clear()


func _on_hazards() -> void:
	var thief := _thief()
	var stolen := _package(JAR, FAR, true)
	thief._take(stolen)
	await _landed(_throw(BOWL, thief.global_position + Vector3.UP * 0.6, thief.global_position + Vector3(0, 0.8, 3), 5.0))
	check("raider: he goes down", thief.state() == Thief.State.DOWN and results == ["thief_bonk"], str(results))
	_check_broken("raider", [BOWL])
	await wait_seconds(1.0)
	check("raider: what he had is whole", is_instance_valid(stolen) and not stolen.is_broken()
			and stolen.is_sealed() and stolen.loose_time() > 0.0)
	thief.free()
	await _clear()

	var pest := add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	pest.start(PackedVector3Array([Vector3.ZERO, Vector3(3, 0, 0)]), PackedVector3Array([Vector3(-20, 0, 0)]), true)
	await wait_frames(2)
	var health := pest.health()
	await _landed(_throw(BOWL, pest.global_position + Vector3.UP * 0.4, pest.global_position + Vector3(0, 0.8, 2), 5.0))
	check("beetle: it's hurt", not is_instance_valid(pest) or pest.health() < health)
	_check_broken("beetle", [BOWL])
	if is_instance_valid(pest):
		pest.free()
	await _clear()


func _spilling() -> void:
	for item: DeliveryItem in [FIREWOOD, FISH_STUMP, POND]:
		await _landed(_throw(item, Vector3.ZERO, Vector3(0, 1, 5)))
		_check_broken(item.display_name, item.ingredients)
		# Firewood spills one log, with nothing to lie beside.
		if item.ingredients.size() < 2:
			await _clear()
			continue
		var apart := INF
		var lying := _lying()
		for i in lying.size():
			for j in i:
				apart = minf(apart, flat(lying[i].global_position - lying[j].global_position).length())
		check("%s: side by side" % item.display_name, apart > Gathered.SPACING - 0.05, "%.2f m" % apart)
		await _clear()
	var creek := add_scene(CREEK_SCENE, Vector3.ZERO, world) as Creek
	await wait_frames(2)
	var into := creek.global_position
	check("creek: setup", creek.contains(into))
	await _landed(_throw(POND, into, into + Vector3(5, 1, 0)))
	_check_broken("creek", POND.ingredients)
	check("creek: nothing lies in it", _lying().all(func(item: Package) -> bool:
			return not creek.contains(flat(item.global_position))), str(_places()))
	creek.free()
	await _clear()
	# Items, and boxes that aren't sealed.
	var loose := ItemBin.make_item(BOWL, load(PACKAGE_SCENE), 0.0)
	Package.seal_fragile = true
	var open := make_open_box(BOWL, 1, Vector3(5, 0, 5), world)
	world.add_child(loose)
	for thing: Package in [loose, open]:
		thing.launch(Vector3(0, 1, 5), Vector3(0, 3, -4))
		await until(func() -> bool: return not thing.is_flying(), 3.0)
	check("a loose thing and an open box don't break", is_instance_valid(loose) and is_instance_valid(open)
			and not loose.is_broken() and not open.is_broken() and open.count == 1)
	Package.seal_fragile = false
	await _clear()


func _caught() -> void:
	# How far beside them it passes, and whether that's caught.
	for pass_by: Array in [[0.9, true], [1.2, false]]:
		for speed: float in [8.0, 60.0]:
			var customer := _customer(Vector3.ZERO, BOWL)
			await wait_frames(2)
			check("setup: %.1f m is %s reach" % [pass_by[0], "in" if pass_by[1] else "out of"],
					(pass_by[0] <= _reach()) == pass_by[1])
			var box := _package(BOWL, FAR, true)
			deliveries._on_package_thrown(box, {})
			# Low and flat. The fast one goes 1 m a frame, and no frame ends within reach.
			box.launch(Vector3(pass_by[0], 1.2, 4.5), Vector3(0, 0.5, -speed))
			await _landed(box)
			check("passing at %.1f m, %.0f m/s: %s" % [pass_by[0], speed, "caught" if pass_by[1] else "not caught"],
					customer.has_package == pass_by[1] and results == (["doorstep"] if pass_by[1] else []), str(results))
			if pass_by[1]:
				check("caught: it's whole, in their arms", is_instance_valid(box) and not box.is_broken()
						and customer.carried_package() == box and _lying().is_empty())
			await _clear()
	# Right over their head.
	var under := _customer(Vector3.ZERO, BOWL)
	await wait_frames(2)
	await _landed(_throw(BOWL, Vector3(0, 0, -4), Vector3(0, 1, 4), 60.0))
	check("too high over them: not caught", under.wants_package() and results.is_empty(), str(results))
	_check_broken("too high over them", [BOWL])
	await _clear()
	# Straight at them.
	var straight := _customer(Vector3.ZERO, BOWL)
	await wait_frames(2)
	await _landed(_throw(BOWL, Vector3(0, 0.8, 0), Vector3(0, 1, 5), 20.0))
	check("straight at them: caught", straight.has_package and results == ["doorstep"], str(results))
	await _clear()


func _who_catches() -> void:
	# What each orders and how far beside the throw they are; it reaches the first one first.
	for pair: Array in [
			["an exact order further on beats a surprise", SURPRISE, 0.3, BOWL, 0.8, 1],
			["an exact order beats a surprise further on", BOWL, 0.8, SURPRISE, 0.3, 0],
			["the nearer of two", BOWL, 0.8, BOWL, 0.2, 1],
			["the nearer of two, reached first", BOWL, 0.2, BOWL, 0.8, 0],
			["nobody gets another's", JAR, 0.8, BOWL, 0.2, 1],
			["a surprise, with nobody else", SURPRISE, 0.8, JAR, 5.0, 0]]:
		var customers: Array[Character] = [_customer(Vector3(-pair[2], 0, 0.5), pair[1]),
				_customer(Vector3(pair[4], 0, -0.5), pair[3])]
		await wait_frames(2)
		var box := _package(BOWL, FAR, true)
		deliveries._on_package_thrown(box, {})
		box.launch(Vector3(0, 1.2, 4), Vector3(0, 1.0, -8))
		await _landed(box)
		check("who catches: %s" % pair[0], customers[pair[5]].has_package and customers[1 - pair[5]].wants_package()
				and results == ["doorstep"], str(results))
		await _clear()


func _only_a_throw() -> void:
	var customer := _customer(Vector3.ZERO, BOWL)
	elf._pick_up(_package(BOWL, FAR, true))
	elf.global_position = Vector3(BESIDE, 0, elf.set_down_distance)
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	# Too far to hand it over.
	elf.hand_over_range = 0.1
	await wait_frames(2)
	var box := elf.carried_package()
	await _press(&"p1_grab")
	check("set down: whole, and theirs", is_instance_valid(box) and not box.is_broken() and results == ["lawn"]
			and customer.has_package, str(results))
	await _clear()

	for at: float in [0.0, 10.0]:
		# In its customer's way, and out of it.
		var near := _customer(Vector3.ZERO, BOWL)
		await wait_frames(2)
		elf.global_position = Vector3(at, 0, 1.2)
		elf._pick_up(_package(BOWL, FAR, true))
		var knocked := elf.knock_carried_loose(Vector3.FORWARD, 2.0)
		elf.global_position = FAR
		await until(func() -> bool: return not is_instance_valid(knocked) or not knocked.is_flying(), 3.0)
		await wait_seconds(0.2)
		check("knocked loose%s: whole and nobody's" % (" into its customer" if at == 0.0 else ""),
				is_instance_valid(knocked) and not knocked.is_broken() and knocked.loose_time() > 0.0
				and near.wants_package() and results.is_empty(), str(results))
		await _clear()


## An elf's own button, at a customer with a box for them and with one that isn't.
func _real_throw() -> void:
	for wanted: DeliveryItem in [BOWL, JAR]:
		var customer := _customer(Vector3.ZERO, wanted)
		elf.global_position = Vector3(0.7, 0, elf.free_throw_distance)
		elf.velocity = Vector3.ZERO
		elf.rotation.y = 0.0
		elf._pick_up(_package(BOWL, FAR, true))
		await wait_frames(3)
		var box := elf.carried_package()
		await _press(&"p1_use")
		check("the button: thrown", not elf.is_carrying())
		await _landed(box)
		check("the button: %s" % ("caught" if wanted == BOWL else "broken beside somebody else"),
				customer.has_package == (wanted == BOWL)
				and results == (["doorstep"] if wanted == BOWL else ["wrong_item"]), str(results))
		if wanted == JAR:
			_check_broken("the button", [BOWL])
		await _clear()


func _bonus() -> void:
	check("the spec's numbers", deliveries.fragile_bonus == 4 and is_equal_approx(_reach(), 1.0))
	for item: DeliveryItem in [BOWL, POND]:
		for way: String in ["handed_over", "lawn", "mailbox", "doorstep"]:
			var paid := []
			for taped: bool in [false, true]:
				var customer := _customer(Vector3.ZERO, item)
				var box := _package(item, Vector3(0.8, 0.3, 0), taped)
				await wait_frames(1)
				results.clear()
				deliveries.score = 0
				match way:
					"handed_over":
						customer.catch(box, box.global_position, Vector3.FORWARD)
						deliveries._on_package_handed_over(box, customer)
					"lawn":
						deliveries._on_package_set_down(box)
					"mailbox":
						deliveries._on_package_mailed(box, customer)
						check("bonus: the one they get from the mailbox looks the same",
								customer.carried_package().fragile == taped)
					"doorstep":
						deliveries._on_package_thrown(box, {})
						box.launch(Vector3(0, 1, 4), Vector3(0, 1, -8))
						await until(func() -> bool: return not results.is_empty(), 3.0)
				check("bonus: %s" % way, results == [way], str(results))
				paid.append(deliveries.score)
				await _clear()
			check("bonus: %s, %s: $%d more" % [item.display_name, way, deliveries.fragile_bonus],
					paid[1] == paid[0] + deliveries.fragile_bonus, str(paid))


func _without() -> void:
	var customer := _customer(Vector3.ZERO, BOWL)
	customer.catches_throws = false
	var at := Vector3(BESIDE, 0, 0)
	var box := _throw(BOWL, at, at + Vector3(0, 1, 5), 45.0, false)
	await _landed(box)
	check("without the card: landing %.1f m away is a delivery" % BESIDE, results == ["lawn"]
			and customer.has_package and is_instance_valid(box) and not box.is_broken(), str(results))
	await _clear()
	# One who catches throws, and isn't after this.
	var other := _customer(Vector3.ZERO, JAR)
	await wait_frames(2)
	box = _throw(BOWL, Vector3(0, 0.8, 0), Vector3(0, 1, 5), 10.0, false)
	await _landed(box)
	check("without the card: they only catch what's theirs", other.wants_package() and results == ["wrong_item"]
			and is_instance_valid(box) and not box.is_broken() and box.loose_time() >= 0.0, str(results))
	await _clear()


## Exactly [param things] lie loose on the ground, out of their box.
func _check_broken(label: String, things: Array) -> void:
	var lying := _lying().filter(func(package: Package) -> bool: return package.is_item())
	var kinds := lying.map(func(item: Package) -> StringName: return item.item.id)
	var wanted := things.map(func(item: DeliveryItem) -> StringName: return item.id)
	kinds.sort()
	wanted.sort()
	check("%s: broken, and what was in it is loose" % label, kinds == wanted, str(kinds))
	check("%s: on the ground" % label, lying.all(func(item: Package) -> bool:
			return item.loose_time() >= 0.0 and absf(item.global_position.y) < 0.4), str(_places()))


## What lies loose, sealed boxes too.
func _lying() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package.loose_time() >= 0.0 and not package.in_arms and flat(package.global_position - FAR).length() > 1.0:
			found.append(package)
	return found


func _places() -> Array:
	return _lying().map(func(item: Package) -> Vector3: return item.global_position)


## A sealed box thrown from [param from] so that it comes down at [param at].
func _throw(item: DeliveryItem, at: Vector3, from: Vector3, angle := 45.0, taped := true) -> Package:
	var box := _package(item, from, taped)
	deliveries._on_package_thrown(box, {})
	var across := flat(at - from)
	box.launch(from, ThrowArc.launch_velocity(across, across.length(), angle, Vector3.ZERO,
			ThrowArc.default_gravity(), from.y - at.y))
	return box


## Until [param box] has stopped flying, or is gone.
func _landed(box: Package) -> void:
	# By its id: a lambda can't hold one that's freed meanwhile.
	var id := box.get_instance_id()
	check("setup: it comes down", await until(func() -> bool:
			return not is_instance_id_valid(id) or not (instance_from_id(id) as Package).is_flying(), 5.0))
	await wait_frames(3)


func _clear() -> void:
	if elf.is_carrying():
		elf._let_go().free()
	elf.global_position = FAR
	for group: StringName in [&"packages", &"characters"]:
		for node in get_nodes_in_group(group):
			node.free()
	await wait_frames(2)
	results.clear()


func _press(action: StringName) -> void:
	Input.action_press(action)
	await wait_frames(3)
	Input.action_release(action)
	await wait_frames(2)


func _reach() -> float:
	var sample := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	var reach := sample.catch_reach
	sample.free()
	return reach


func _thief() -> Thief:
	var thief := add_scene(THIEF_SCENE, Vector3.ZERO, world) as Thief
	thief.start(Vector3(-6, 0, 0), Vector3.ZERO, Rect2(-1, -1, 2, 2))
	return thief


func _home(at: Vector3) -> Home:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.has_yard = false
	home.position = at
	world.add_child(home)
	return home


## Somebody waiting at [param at] for [param wanted] who catches throws.
func _customer(at: Vector3, wanted: DeliveryItem) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.catches_throws = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = wanted
	customer.position = at
	world.add_child(customer)
	return customer


func _package(item: DeliveryItem, at: Vector3, taped: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = true
	package.fragile = taped
	package.position = at
	world.add_child(package)
	return package

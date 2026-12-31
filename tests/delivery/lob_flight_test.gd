extends GameTest
## A lob over everything (ElfThrow.lob_to, Package.lobbed), on the real board. It lands where
## it's told, air_time later, near or far. From the post office and from right behind each home
## it reaches the customer in front and is delivered, where a plain throw hits the home. It
## goes over a beetle beside the thrower and one on the way, and hits one where it lands, and
## a bystander from close by. It goes in a crate that needs it, fragile or not. A fragile one
## is caught by its customer and breaks beside them. Aimed inside a home it ends up on the
## ground outside, and a loose thing lobbed over the creek lies there to be picked up. It's a
## plain box again once it's down. Of a stack it throws the one it's told, else the top one.
##
## Everything flies at once, in two goes, as each takes air_time.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const CRATE_SCENE := "res://entities/copter/part_crate.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const SIX := preload("res://data/copter/versions/six.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LAMP := preload("res://data/items/lamp.tres")
## In the post office, in the street (nothing near), and spots over the creek from there.
const OFFICE := Vector3(-2.3, 0, -5.2)
const STREET := Vector3(-1, 0, 1.4)
const OVER_CREEK := Vector3(6.5, 0, -5)
const CRATE_AT := Vector3(-4.5, 0, 4.2)
## How far off a landing may be (m), and how far behind a home the elf stands.
const NEAR := 0.3
const BEHIND := 0.7

var level: Node
var elf: Elf
var spawner: CustomerSpawner
var results: Array[Array] = []
## What each box landed on: package to {at, collider, frames}.
var landings: Dictionary[Package, Dictionary] = {}


func run() -> void:
	RunState.reset()
	Package.seal_fragile = false
	level = load_level()
	await wait_frames(3)
	disable_pests()
	elf = get_first_node_in_group(&"players") as Elf
	spawner = level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	# Only the customers put out here.
	spawner.set_physics_process(false)
	(level.find_children("*", "Deliveries", true, false)[0] as Deliveries).delivered.connect(
			func(result: String, home: Home, _at: Vector3) -> void: results.append([result, home]))
	await _ordinary()
	await _fragile_and_beetles()


func _ordinary() -> void:
	var crate := (load(CRATE_SCENE) as PackedScene).instantiate() as PartCrate
	crate.setup(SIX, LAMP, 3)
	crate.position = CRATE_AT
	level.add_child(crate)
	var homes := spawner.get_homes()
	check("setup: three homes", homes.size() == 3, str(homes.size()))
	var waiting: Dictionary[Home, Household] = {}
	for home in homes:
		waiting[home] = spawner.put_out_household(home, [BOWL, JAR] as Array[DeliveryItem], true)
	await until(func() -> bool: return crate.is_open() and _all_out(waiting.values()), 5.0)
	check("setup: they're out, and don't catch throws", _all_out(waiting.values())
			and not waiting[homes[0]].customers[0].catches_throws and crate.is_open())
	await wait_frames(2)

	# Which one of a stack.
	_stand(OFFICE)
	var stack: Array[Package] = [_give(BOWL), _give(BOWL), _give(BOWL)]
	var stranger := _box(BOWL)
	_lob(OFFICE, stranger)
	check("stack: one it doesn't carry stays put", not stranger.is_flying() and elf.carried_packages() == stack)
	stranger.free()
	_lob(waiting[homes[0]].customers[0].global_position, stack[0])
	check("stack: the one it's told", stack[0].is_flying() and stack[0].lobbed
			and elf.carried_packages() == [stack[1], stack[2]])
	_lob(waiting[homes[1]].customers[0].global_position)
	check("stack: else the top one", stack[2].is_flying() and elf.carried_packages() == [stack[1]])
	_lob(waiting[homes[2]].customers[0].global_position)
	check("posting is only by hand", (stack[0].landing_mask & ElfThrow.MAILBOX_TARGETS_LAYER) == 0)

	# From right behind each home: a lob, and a plain throw.
	var plain: Dictionary[Home, Package] = {}
	for home in homes:
		var customer := waiting[home].customers[1]
		var behind := Vector3(customer.global_position.x, 0, home.to_global(Vector3(0, 0, -home.depth - BEHIND)).z)
		_stand(behind, customer.global_position)
		_give(JAR)
		_lob(customer.global_position)
		plain[home] = _give(LAMP)
		elf._throw.lob()
		_watch(plain[home])

	# Boxes and loose things, near and far.
	var aims: Dictionary[Package, Vector3] = {}
	for aim: Vector3 in [OVER_CREEK, Vector3(13, 0, 0.5), STREET + Vector3(0, 0, -0.9), Vector3(-13.3, 0, 1.4)]:
		_stand(STREET)
		aims[_give(BOWL, false)] = aim
		_lob(aim)
	# Close behind a home, coming down through it, and right inside one.
	_stand(OFFICE)
	var through := homes[2].to_global(Vector3(-homes[2].width * 0.5 - 0.35, 0, -homes[2].depth * 0.5))
	aims[_give(LAMP)] = through
	_lob(through)
	var lost := _give(LAMP)
	_lob(homes[2].to_global(Vector3(0, 0, -homes[2].depth * 0.5)))
	# Into the crate.
	_give(LAMP)
	_lob(crate.global_position)
	_give(LAMP).fragile = true
	_lob(crate.global_position + Vector3(0.9, 0, 0.5))

	await wait_seconds(elf._throw.air_time + 0.1)
	for box in aims:
		var landing: Dictionary = landings.get(box, {})
		check("to %s: there, air_time later" % aims[box], not landing.is_empty()
				and flat(landing.at - aims[box]).length() < NEAR
				and absf(landing.frames - elf._throw.air_time * FPS) <= 2.0, str(landing))
	for home in homes:
		check("%s: a plain throw from behind hits it" % home.name, landings.has(plain[home])
				and home.is_ancestor_of(landings[plain[home]].collider), str(landings.get(plain[home])))
		check("%s: from the office and from behind, both delivered" % home.name,
				results.count(["lawn", home]) == 2, str(results))
	await wait_seconds(1.0)
	for home in homes:
		check("%s: and they have them" % home.name, waiting[home].waiting().is_empty())
	check("crate: both are in, the fragile one too", crate.count_in() == 2, str(crate.count_in()))
	check("inside a home: it lies outside, on the ground", is_instance_valid(lost) and lost.loose_time() > 0.0
			and lost.global_position.y < 0.6 and lost._solid_at(lost.global_position) == null
			and flat(lost.global_position - homes[2].global_position).length() < 3.0, str(lost.global_position))

	var fish: Package = aims.keys()[0]
	var lies := flat(fish.global_position)
	_stand(lies + Vector3(0, 0, 0.8), lies)
	check("over the creek: it stays, and it's a plain thing again", fish.loose_time() > 0.0 and fish.lifetime == 0.0
			and not fish.lobbed)
	await wait_frames(2)
	elf.grab().press()
	check("over the creek: it can be picked up", elf.carried_packages() == [fish],
			"at %s, for %s" % [lies, elf.grab_target()])
	elf.give_up(fish)
	fish.launch(STREET + Vector3.UP, Vector3.UP)
	check("launched again it's no lob", fish.is_flying() and not fish.lobbed)
	fish.free()
	crate.free()
	for home in homes:
		for customer in waiting[home].customers.duplicate():
			if is_instance_valid(customer):
				customer.free()
		home.customers.clear()
	results.clear()


func _fragile_and_beetles() -> void:
	spawner.catches_throws = true
	var homes := spawner.get_homes()
	var caught := spawner.put_out_household(homes[0], [BOWL] as Array[DeliveryItem], true)
	var missed := spawner.put_out_household(homes[2], [BOWL] as Array[DeliveryItem], true)
	var bystander := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	bystander.routine = Character.Routine.STAND
	bystander.position = Vector3(-4, 0, 4.5)
	level.add_child(bystander)
	await until(func() -> bool: return _all_out([caught, missed]), 5.0)
	# Beside the thrower, on the way, and where it lands: none of them moves.
	var way := Vector3(0, 0, 1.4) - Vector3(-6, 0, 1.4)
	var pests: Array[Pest] = []
	for share: float in [0.13, 0.5, 1.0]:
		var pest := add_scene(PEST_SCENE, Vector3(-6, 0, 1.4) + way * share, level) as Pest
		pest.start(PackedVector3Array([pest.position]), PackedVector3Array([pest.position]), true)
		pest.set_physics_process(false)
		pests.append(pest)
	await wait_frames(2)
	var health := pests[0].health()

	_stand(OFFICE)
	var to_catch := _give(BOWL)
	to_catch.fragile = true
	_lob(caught.customers[0].global_position)
	var customer := missed.customers[0]
	var across := flat(customer.global_position - OFFICE).normalized().rotated(Vector3.UP, PI * 0.5)
	var to_break := _give(BOWL)
	to_break.fragile = true
	var beside := to_break.catch_reach + 0.5
	# A broken box is freed.
	var broke := [false]
	to_break.landed.connect(func(_at: Vector3, _on: Object) -> void: broke[0] = to_break.is_broken())
	_lob(customer.global_position + across * beside)
	_stand(bystander.position + Vector3(1.0, 0, 0), bystander.position)
	_give(JAR)
	_lob(bystander.position)
	_stand(Vector3(-6, 0, 1.4), Vector3.ZERO)
	_give(JAR)
	_lob(pests[2].position)
	await wait_seconds(elf._throw.air_time + 0.1)
	check("fragile: its customer catches it", caught.customers.is_empty() or caught.customers[0].has_package)
	check("fragile: whole, and paid as a throw", results.has(["doorstep", homes[0]]), str(results))
	check("fragile: beside its customer it breaks", broke[0] and customer.wants_package()
			and not results.any(func(result: Array) -> bool: return result[1] == homes[2]), str(results))
	check("bystander: one from close by knocks them down", bystander.state == Character.State.DOWN)
	check("beetles: not the one beside the thrower, nor on the way", pests[0].health() == health
			and pests[1].health() == health, "%d, %d of %d" % [pests[0].health(), pests[1].health(), health])
	check("beetles: the one where it lands", not is_instance_valid(pests[2]) or pests[2].health() < health)

	# The same way as a plain throw, it would have hit either.
	for i in 2:
		_stand(Vector3(-6, 0, 1.4), Vector3.ZERO)
		var box := _give(JAR)
		_lob(Vector3(0, 0, 1.4))
		box.lobbed = false
		await until(func() -> bool: return not is_instance_valid(box) or not box.is_flying(), 2.0)
		check("beetles: a plain throw hits number %d" % (i + 1), not is_instance_valid(pests[i])
				or pests[i].health() < health)
		if is_instance_valid(pests[i]):
			pests[i].free()


func _all_out(households: Array) -> bool:
	return households.all(func(household: Household) -> bool:
			return household.customers.all(func(customer: Character) -> bool: return not customer.is_coming_out()))


func _stand(at: Vector3, towards := Vector3.ZERO) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.look_at(Vector3(towards.x, at.y, towards.z))


func _box(item: DeliveryItem, packed := true) -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.item = item
	box.packed = packed
	level.add_child(box)
	return box


## Puts a new box, or a loose item, on top of what the elf carries.
func _give(item: DeliveryItem, packed := true) -> Package:
	var box := _box(item, packed)
	elf._pick_up(box)
	return box


func _lob(point: Vector3, box: Package = null) -> void:
	_watch(box if box else elf.carried_package())
	elf._throw.lob_to(point, box)


func _watch(box: Package) -> void:
	var from := Engine.get_physics_frames()
	box.landed.connect(func(at: Vector3, collider: Object) -> void:
		landings[box] = {at = at, collider = collider, frames = Engine.get_physics_frames() - from}, CONNECT_ONE_SHOT)

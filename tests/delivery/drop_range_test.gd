extends GameTest
## A package left near a waiting customer counts the same whichever customer it
## is and whichever side it's on: within Deliveries.drop_range it's theirs, past
## it it isn't, at a home facing the camera and at one turned like the town's.
## Set down with Grab in range it counts too, but only for a customer it's for:
## nobody shakes their head at a box that's put aside. Between two customers it
## goes to the one it's for, not the nearer one. Builds its own scene.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const SIDES := 8

var world: Node3D
var elf: Elf
var deliveries: Deliveries
var results: Array[String] = []


func run() -> void:
	world = make_world(Vector3(80, 1, 80))
	deliveries = Deliveries.new()
	world.add_child(deliveries)
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	elf = add_scene(ELF_SCENE, Vector3(0, 0, 25), world) as Elf
	await wait_frames(3)
	for degrees: float in [0.0, 70.0]:
		await _all_round(degrees)
	await _set_down()
	await _between_two()


## Landings all round a customer, just inside the range and just outside it.
func _all_round(degrees: float) -> void:
	var home := _home(Vector3.ZERO, degrees)
	var inside := 0
	var outside := 0
	for i in SIDES:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / SIDES)
		for near: bool in [false, true]:
			var customer := _customer(home, LAMP)
			await wait_frames(1)
			results.clear()
			var at := customer.global_position + way * (deliveries.drop_range + (-0.05 if near else 0.05))
			var package := _package(LAMP, at)
			deliveries._on_landed(at, null, package, {})
			var took := results == ["lawn"] and customer.has_package
			inside += int(near and took)
			outside += int(not near and took)
			customer.free()
			package.free()
	check("home turned %.0f: counts on every side in range" % degrees, inside == SIDES, "%d of %d" % [inside, SIDES])
	check("home turned %.0f: on no side past it" % degrees, outside == 0, "%d of %d" % [outside, SIDES])
	home.free()


## Set down with the elf's back to the customer, who Grab isn't for then.
func _set_down() -> void:
	var home := _home(Vector3.ZERO, 0.0)
	for wanted: DeliveryItem in [LAMP, JAR]:
		var customer := _customer(home, wanted)
		await wait_frames(1)
		results.clear()
		elf._pick_up(_package(LAMP, Vector3(0, 0, 20)))
		var package := elf.carried_package()
		elf.global_position = flat(customer.global_position) + Vector3(0, 0, 0.8)
		elf.velocity = Vector3.ZERO
		elf.rotation.y = PI
		await wait_frames(2)
		Input.action_press("p1_grab")
		await wait_frames(3)
		Input.action_release("p1_grab")
		await wait_frames(2)
		var gap := flat(package.global_position - customer.global_position).length()
		check("setup: set down in range", not elf.is_carrying() and gap < deliveries.drop_range, "%.2f m" % gap)
		if wanted == LAMP:
			check("set down by its customer, it's theirs", results == ["lawn"] and customer.has_package, str(results))
		else:
			check("set down by someone else, nothing happens", results.is_empty() and customer.wants_package()
					and not customer.is_shaking_head() and package.loose_time() >= 0.0, str(results))
		customer.free()
		if is_instance_valid(package):
			package.free()
		elf.global_position = Vector3(0, 0, 25)
	home.free()


## Two customers in range, the nearer one wanting something else.
func _between_two() -> void:
	var homes: Array[Home] = [_home(Vector3(-1.3, 0, 0), 0.0), _home(Vector3(1.3, 0, 0), 0.0)]
	var jar := _customer(homes[0], JAR)
	var lamp := _customer(homes[1], LAMP)
	await wait_frames(1)
	results.clear()
	var at := jar.global_position.lerp(lamp.global_position, 0.4)
	deliveries._on_landed(at, null, _package(LAMP, at), {})
	check("it goes to the one it's for, not the nearer one", results == ["lawn"] and lamp.has_package
			and jar.wants_package() and not jar.is_shaking_head(), str(results))


func _home(at: Vector3, degrees: float) -> Home:
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.has_yard = false
	home.customer_distance = 1.0
	home.position = at
	home.rotation_degrees.y = degrees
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


func _package(item: DeliveryItem, at: Vector3) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = true
	package.position = at
	world.add_child(package)
	return package

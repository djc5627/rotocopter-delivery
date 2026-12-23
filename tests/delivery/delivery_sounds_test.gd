extends GameTest
## The sounds (Sfx) of customers, deliveries, moving items, packing and fishing,
## by how many times each has played. Each part builds its own bare world.
## Every count is read after a wait longer than the sound's gap and any arc, so a
## late second play would show.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const POST_OFFICE_SCENE := "res://entities/post_office/post_office.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const PACKAGE_SCENE := preload("res://entities/package/package.tscn")
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
## In the post office's zone, clear of its bins, table and counter.
const INSIDE := Vector3(-2.8, 0, 0.5)
## Longer than an item's arc into a box.
const A_WHILE := 0.5

var world: Node3D
var elf: Elf


func run() -> void:
	await wait_frames(1)
	await _wave()
	await _deliveries()
	await _in_the_arms()
	await _into_a_box()
	await _into_the_bins()
	await _packing()
	await _fishing()


## A wave of 3 is one sound, and the next wave another.
func _wave() -> void:
	_build()
	for i in 5:
		add_scene(HOME_SCENE, Vector3((i - 2) * 10.0, 0, 0), world)
	var spawner := CustomerSpawner.new()
	spawner.wave_times = PackedFloat32Array([0.0, 1.0])
	spawner.wave_sizes = PackedInt32Array([3, 1])
	world.add_child(spawner)
	await wait_seconds(0.7)
	check("a wave of 3 is one new_customers", spawner.spawned_count == 3 and _plays(&"new_customers") == 1,
			"%d out, %d plays" % [spawner.spawned_count, _plays(&"new_customers")])
	await wait_seconds(0.7)
	check("the next wave is another", spawner.spawned_count == 4 and _plays(&"new_customers") == 2,
			"%d out, %d plays" % [spawner.spawned_count, _plays(&"new_customers")])


## Throws a jar, then a lamp, at a customer who wants a lamp.
func _deliveries() -> void:
	_build(Vector3(10, 0, 12))
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.has_yard = false
	home.customer_distance = 1.0
	world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.waiting_count = 1
	spawner.items = [LAMP] as Array[DeliveryItem]
	world.add_child(spawner)
	var deliveries := Deliveries.new()
	world.add_child(deliveries)
	var results: Array[String] = []
	deliveries.delivered.connect(func(result: String, _h: Home, _at: Vector3) -> void: results.append(result))
	await until(func() -> bool: return is_instance_valid(home.customer), 1.0)
	elf.global_position = home.customer.global_position + home.global_basis.z * elf.free_throw_distance
	elf.global_position.y = 0.0
	for item: DeliveryItem in [JAR, LAMP]:
		results.clear()
		elf._pick_up(_item(item, Vector3(20, 0, 20), true))
		await wait_frames(2)
		await _tap(&"touch_use")
		await until(func() -> bool: return not results.is_empty(), 2.0)
		await wait_seconds(0.2)
		if item == JAR:
			check("a wrong item is silent", results == ["wrong_item"] and _plays(&"delivery_paid") == 0 and _plays(&"day_won") == 0,
					"%s, %d plays" % [results, _plays(&"delivery_paid")])
		else:
			check("a paid delivery is one delivery_paid", results == ["lawn"] and _plays(&"delivery_paid") == 1,
					"%s, %d plays" % [results, _plays(&"delivery_paid")])
			check("and one woohoo with it", _plays(&"day_won") == 1, "%d plays" % _plays(&"day_won"))


## Grabbing at nothing, taking an item, setting it down.
func _in_the_arms() -> void:
	_build()
	await wait_frames(3)
	await _tap(&"touch_grab")
	check("grabbing at nothing is silent", _plays(&"item_moved") == 0, "%d plays" % _plays(&"item_moved"))
	var lamp := _item(LAMP, Vector3(0, 0, -0.8))
	await wait_frames(3)
	await _tap(&"touch_grab")
	await wait_seconds(A_WHILE)
	check("taking an item is one item_moved", elf.carried_package() == lamp and _plays(&"item_moved") == 1,
			"%d plays" % _plays(&"item_moved"))
	await _tap(&"touch_grab")
	await wait_seconds(A_WHILE)
	check("setting it down adds none", not elf.is_carrying() and lamp.loose_time() > 0.0
			and _plays(&"item_moved") == 1, "%d plays" % _plays(&"item_moved"))


## Every way into an open box: put in, thrown in, gathered into and swept up.
func _into_a_box() -> void:
	_build()
	var box := make_open_box(null, 0, Vector3(0, 0, -0.9), world)
	elf._pick_up(_item(LAMP, Vector3(20, 0, 20)))
	await wait_frames(3)
	await _tap(&"touch_grab")
	await wait_seconds(A_WHILE)
	_check_in_box("putting an item in a box", box, 1)

	Sfx.reset()
	box.global_position = Vector3(0, 0.23, -2.5)
	elf._pick_up(_item(LAMP, Vector3(20, 0, 20)))
	await wait_frames(3)
	await _tap(&"touch_use")
	await until(func() -> bool: return box.count == 2, 2.0)
	await wait_seconds(A_WHILE)
	_check_in_box("throwing one in", box, 2)

	Sfx.reset()
	box.global_position = Vector3(0, 0.23, -0.9)
	Gathered.give(elf, LAMP, Vector3(0, 0.5, -1.5))
	await wait_seconds(A_WHILE)
	_check_in_box("gathering one into it", box, 3)

	box.count = 0
	elf._pick_up(box)
	await wait_frames(3)
	Sfx.reset()
	_item(LAMP, Vector3(0, 0, -1.0))
	await wait_seconds(A_WHILE)
	_check_in_box("a carried box taking one in", box, 1)


func _check_in_box(what: String, box: Package, count: int) -> void:
	check("%s is one item_moved" % what, box.count == count and _plays(&"item_moved") == 1,
			"%d in it, %d plays" % [box.count, _plays(&"item_moved")])


## A box of 3 emptied into the bins: one sound as each lands.
func _into_the_bins() -> void:
	_build(Vector3(-9, 0, 0.5))
	var office := add_scene(POST_OFFICE_SCENE, Vector3.ZERO, world)
	var deposit := office.get_node(^"DepositZone") as DepositZone
	var bin := office.get_node(^"LampBin") as ItemBin
	await wait_frames(3)
	var box := make_open_box(LAMP, 3, INSIDE, world)
	await until(func() -> bool: return box.count == 0, 1.0)
	await wait_seconds(deposit.hop_time * 0.5)
	check("silent until they land", bin.stock() == 3 and _plays(&"item_moved") == 0,
			"%d in the bin, %d plays" % [bin.stock(), _plays(&"item_moved")])
	await wait_seconds(deposit.hop_time * 0.5 + deposit.hop_stagger * 3 + 0.2)
	check("3 items landing in a bin are 3 item_moved", _plays(&"item_moved") == 3,
			"%d plays" % _plays(&"item_moved"))
	box.free()
	Sfx.reset()
	deposit.hop_time = 0.0
	_item(LAMP, INSIDE)
	await wait_seconds(A_WHILE)
	check("with no arc it still sounds", bin.stock() == 4 and _plays(&"item_moved") == 1,
			"%d in the bin, %d plays" % [bin.stock(), _plays(&"item_moved")])


## A package going to the counter, and one dropped in front with the counter full.
func _packing() -> void:
	_build(Vector3(-9, 0, 0.5))
	var office := add_scene(POST_OFFICE_SCENE, Vector3.ZERO, world)
	await wait_frames(3)
	var table := office.find_children("*", "PackingTable", true, false)[0] as PackingTable
	var counter := table._counter_with_room()
	for full: bool in [false, true]:
		while full and counter.has_room():
			var filler := ItemBin.make_item(LAMP, PACKAGE_SCENE, 0.0)
			filler.packed = true
			counter.add_package(filler)
		Sfx.reset()
		var lamp := _item(LAMP, Vector3(20, 0, 20))
		table.place(lamp)
		table.work(table.pack_time * 0.5, Callable())
		await wait_seconds(0.2)
		check("half packed is silent", table.current() == lamp and _plays(&"box_packed") == 0)
		table.work(table.pack_time, Callable())
		await wait_seconds(0.2)
		check("packing is one box_packed, counter full: %s" % full, lamp.is_sealed()
				and counter.packages().has(lamp) != full and _plays(&"box_packed") == 1,
				"on the counter %s, %d plays" % [counter.packages().has(lamp), _plays(&"box_packed")])


func _fishing() -> void:
	_build()
	var spot := add_scene(SPOT_SCENE, Vector3(0, 0, -1.0), world) as FishingSpot
	spot.bite_min = 0.5
	spot.bite_max = 0.5
	await wait_frames(3)
	elf.touch_use = true
	await wait_seconds(spot.cast_time * 0.5)
	check("silent while casting", spot.phase() == FishingSpot.Phase.CASTING and _plays(&"fish_cast") == 0)
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.WAITING, 1.0)
	elf.touch_use = false
	await wait_seconds(0.2)
	check("the bobber landing is one fish_cast", spot.phase() == FishingSpot.Phase.WAITING
			and _plays(&"fish_cast") == 1 and _plays(&"fish_bite") == 0,
			"%d casts, %d bites" % [_plays(&"fish_cast"), _plays(&"fish_bite")])
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.BITE, 1.0)
	await wait_seconds(spot.bite_window * 0.5)
	check("a bite is one fish_bite", spot.phase() == FishingSpot.Phase.BITE
			and _plays(&"fish_cast") == 1 and _plays(&"fish_bite") == 1,
			"%d casts, %d bites" % [_plays(&"fish_cast"), _plays(&"fish_bite")])


## Clears the last world and builds a new one: a floor and an elf at [param at],
## facing -Z. No sound has played.
func _build(at := Vector3.ZERO) -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	elf = add_scene(ELF_SCENE, at, world) as Elf
	Sfx.reset()


## A loose [param item] at [param at], where it stays, or a package of it.
func _item(item: DeliveryItem, at: Vector3, sealed := false) -> Package:
	var package := ItemBin.make_item(item, PACKAGE_SCENE, 0.0)
	package.packed = sealed
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## Presses and releases one of the elf's buttons (touch_grab or touch_use).
func _tap(button: StringName) -> void:
	elf.set(button, true)
	await wait_frames(2)
	elf.set(button, false)
	await wait_frames(2)


func _plays(id: StringName) -> int:
	return Sfx.play_count(id)

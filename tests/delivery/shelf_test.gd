extends GameTest
## The package shelf: wired to a CustomerSpawner, each spawned customer gets
## a package addressed to their home in a free slot. A full shelf queues the
## order and fills the slot when one is taken. Walking past the shelf picks
## nothing up; an empty-handed elf pressing the button takes the nearest shelf
## package (or a pile's, if the pile is nearer), carries it, and can lob it
## like any other. Builds its own worlds: a floor, a row of GreyboxHomes facing
## +Z, a spawner (waiting_count 3), a shelf out in front and an elf (no camera,
## so D walks toward +X).

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PILE_SCENE := "res://entities/package_pile/package_pile.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_COUNT := 4
const SEED := 1234
## Where the shelf stands, from the world's origin (the homes are at z 0).
const SHELF_AT := Vector3(0, 0, 15)
## How far in front of the shelf's slot line (flat, +Z) the elf stands.
const IN_FRONT := 0.7


func run() -> void:
	# Five slots, three customers: every order on the shelf.
	var a := _build_world(Vector3.ZERO, -1)
	await wait_frames(3)
	var shelf: PackageShelf = a.shelf
	var spawner: CustomerSpawner = a.spawner
	var elf: Elf = a.elf
	var on_shelf := _on_shelf(shelf)
	var homes := _waiting_homes(a.homes)
	check("the spawner has waiting_count customers", homes.size() == spawner.waiting_count,
			"%d of %d" % [homes.size(), spawner.waiting_count])
	check("one package on the shelf per customer", on_shelf.size() == homes.size()
			and shelf.queued_count() == 0,
			"%d on the shelf, %d queued" % [on_shelf.size(), shelf.queued_count()])
	var addresses := on_shelf.map(func(p: Package) -> GreyboxHome: return p.address)
	check("each addressed to a waiting customer's home",
			homes.all(func(h: GreyboxHome) -> bool: return addresses.count(h) == 1),
			"addresses %s, homes %s" % [_names(addresses), _names(homes)])
	var first := shelf.packages()[0]
	check("a shelf package rests on its slot, on top of the shelf", first != null
			and first.global_position.distance_to(shelf.slot_position(0)) < 0.01
			and first.global_position.y > SHELF_AT.y + shelf.shelf_height,
			"at %s, slot %s" % [first.global_position if first else Vector3.INF, shelf.slot_position(0)])
	check("shelf packages aren't in group packages and touch nothing",
			on_shelf.all(_is_shelved))

	# Walking along the shelf, close enough to walk over a loose package, picks nothing up.
	await wait_seconds(elf.walk_pickup_delay + 0.1)
	check("before walking past, shelf packages have lain long enough to be walked over",
			first != null and first.loose_time() >= elf.walk_pickup_delay,
			"loose %.2f s" % (first.loose_time() if first else -1.0))
	var start := shelf.slot_position(0) + Vector3(-1.0, 0, 0)
	elf.global_position = Vector3(start.x, SHELF_AT.y, SHELF_AT.z + 0.6)
	await wait_frames(2)
	var closest := INF
	_key_now(KEY_D, true)
	# Long enough to walk from 1 m before the first slot to 0.5 m past the last.
	var walk := shelf.slot_position(shelf.slot_count - 1).x - start.x + 1.5
	for i in ceili((walk / elf.walk_speed + elf.walk_speed / elf.acceleration) * FPS):
		await wait_frames(1)
		for package in on_shelf:
			closest = minf(closest, _flat(package.global_position - elf.global_position).length())
	_key_now(KEY_D, false)
	await wait_frames(10)
	check("walking past came within walk_pickup_range of a shelf package",
			closest <= elf.walk_pickup_range, "closest %.2f m" % closest)
	check("walked to the far end", elf.global_position.x > shelf.slot_position(shelf.slot_count - 1).x,
			"x %.2f" % elf.global_position.x)
	check("walking past without pressing picks nothing up", not elf.is_carrying()
			and elf.act_presses == 0 and _on_shelf(shelf).size() == on_shelf.size(),
			"carrying %s, %d presses, %d on the shelf" % [elf.is_carrying(), elf.act_presses,
				_on_shelf(shelf).size()])

	# In front of slot 1, with slots 0 and 2 in reach too: the press takes slot 1's.
	var wanted := shelf.packages()[1]
	var slot1 := shelf.slot_position(1)
	elf.global_position = Vector3(slot1.x, SHELF_AT.y, SHELF_AT.z + IN_FRONT)
	# Facing the shelf (-Z): the action picks what the elf faces first.
	elf.rotation.y = 0.0
	await wait_frames(2)
	var neighbour := _flat(shelf.slot_position(0) - elf.global_position).length()
	check("slot 0's package is in pickup_range too", neighbour <= elf.pickup_range,
			"%.2f m of %.2f" % [neighbour, elf.pickup_range])
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("pressing at slot 1 carries slot 1's package", wanted != null
			and elf.carried_package() == wanted,
			"carrying %s, wanted %s" % [elf.carried_package(), wanted])
	check("its slot is free", shelf.packages()[1] == null and _on_shelf(shelf).size() == on_shelf.size() - 1,
			"%d on the shelf" % _on_shelf(shelf).size())
	check("the taken package is back in group packages", is_instance_valid(wanted)
			and wanted.is_in_group(&"packages"))

	# Another elf walking up to the carried package can't take it out of its hands.
	var other: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	other.player_index = 2
	(a.world as Node3D).add_child(other)
	var box_at := wanted.global_position
	other.global_position = Vector3(box_at.x, SHELF_AT.y, box_at.z + 0.5)
	await wait_frames(10)
	var near := _flat(wanted.global_position - other.global_position).length()
	check("another elf stands within walk_pickup_range of the carried package", near <= other.walk_pickup_range,
			"%.2f m" % near)
	check("the carried shelf package stays in the elf's hands", elf.carried_package() == wanted
			and not other.is_carrying(), "carrying %s, other carrying %s" % [elf.is_carrying(), other.is_carrying()])
	other.queue_free()
	await wait_frames(2)

	# Lobbed away from the shelf, it lands and rests on the ground (its collisions are back).
	elf.rotation.y = PI
	await wait_frames(1)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	await wait_seconds(2.0)
	check("the lobbed shelf package rests on the ground", is_instance_valid(wanted)
			and not elf.is_carrying() and wanted.global_position.y > SHELF_AT.y
			and wanted.global_position.y < SHELF_AT.y + 0.5
			and wanted.global_position.z > SHELF_AT.z + IN_FRONT + 1.0,
			"at %s" % (wanted.global_position if is_instance_valid(wanted) else Vector3.INF))

	# Its elf would answer the same keys: done with this world.
	(a.world as Node).queue_free()
	await wait_frames(2)

	# Two slots, three customers: two on the shelf, one queued.
	var b := _build_world(Vector3(300, 0, 0), 2)
	await wait_frames(3)
	var small: PackageShelf = b.shelf
	var small_homes := _waiting_homes(b.homes)
	check("a full shelf holds slot_count packages", _on_shelf(small).size() == small.slot_count,
			"%d on the shelf" % _on_shelf(small).size())
	check("the rest of the orders are queued", small.queued_count() == small_homes.size() - small.slot_count,
			"%d queued" % small.queued_count())
	var shelved := _on_shelf(small).map(func(p: Package) -> GreyboxHome: return p.address)
	var left: Array = small_homes.filter(func(h: GreyboxHome) -> bool: return not shelved.has(h))
	var taken := small.take(small.packages()[0])
	check("take returns the package", taken != null and taken.is_in_group(&"packages"))
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	check("take gives the package back its own collisions", taken != null
			and taken.collision_layer == fresh.collision_layer and taken.collision_mask == fresh.collision_mask,
			"layer %d, mask %d (want %d, %d)" % [taken.collision_layer if taken else -1,
				taken.collision_mask if taken else -1, fresh.collision_layer, fresh.collision_mask])
	fresh.free()
	var refilled := small.packages()[0]
	check("after a take, the queued order goes on the free slot", refilled != null
			and refilled != taken and small.queued_count() == 0,
			"slot 0 %s, %d queued" % [refilled, small.queued_count()])
	check("addressed to the customer who was waiting for a slot", refilled != null and left.size() == 1
			and refilled.address == left[0],
			"%s vs %s" % [_names([refilled.address if refilled else null]), _names(left)])
	check("take of a package not on the shelf returns null", small.take(taken) == null)
	taken.queue_free()

	# A pile in reach too: the nearer of the two is taken.
	var small_elf: Elf = b.elf
	var pile: PackagePile = (load(PILE_SCENE) as PackedScene).instantiate()
	var slot := small.slot_position(1)
	slot.y = SHELF_AT.y
	(b.world as Node3D).add_child(pile)
	pile.global_position = slot + Vector3(1.3, 0, 0.3)
	var on_slot := small.packages()[1]
	small_elf.global_position = slot + Vector3(0.2, 0, IN_FRONT)
	await wait_frames(2)
	var pile_far := _flat(pile.global_position - small_elf.global_position).length()
	check("the pile is in pickup_range too, further than the shelf package",
			pile_far <= small_elf.pickup_range and pile_far > _flat(on_slot.global_position
				- small_elf.global_position).length(), "pile %.2f m" % pile_far)
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("with the shelf package nearer, the shelf's is taken", small_elf.carried_package() == on_slot
			and pile.taken == 0, "carrying %s, pile taken %d" % [small_elf.carried_package(), pile.taken])
	var held := small_elf.carried_package()
	small_elf._let_go()
	held.queue_free()
	await wait_frames(2)
	slot = small.slot_position(0)
	slot.y = SHELF_AT.y
	pile.global_position = slot + Vector3(-1.4, 0, 0.3)
	small_elf.global_position = slot + Vector3(-0.7, 0, 1.0)
	await wait_frames(2)
	var shelf_reach := _flat(small.packages()[0].global_position - small_elf.global_position).length() \
			if small.packages()[0] else INF
	var pile_reach := _flat(pile.global_position - small_elf.global_position).length()
	check("a shelf package is in pickup_range of the pile spot too, further than the pile",
			shelf_reach <= small_elf.pickup_range and pile_reach < shelf_reach,
			"shelf %.2f m, pile %.2f m" % [shelf_reach, pile_reach])
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)
	check("with the pile nearer, the pile's is taken", small_elf.is_carrying() and pile.taken == 1
			and small_elf.carried_package().address == null,
			"carrying %s, pile taken %d" % [small_elf.is_carrying(), pile.taken])


## The packages on [param shelf], without the empty slots.
func _on_shelf(shelf: PackageShelf) -> Array:
	return shelf.packages().filter(func(p: Package) -> bool: return p != null)


## True for a package in its shelf state: out of group packages, frozen, touching nothing.
func _is_shelved(p: Package) -> bool:
	return not p.is_in_group(&"packages") and p.collision_layer == 0 and p.collision_mask == 0 and p.freeze


func _waiting_homes(homes: Array) -> Array:
	return homes.filter(func(h: GreyboxHome) -> bool:
		return is_instance_valid(h.customer) and h.customer.wants_package())


func _names(nodes: Array) -> String:
	return str(nodes.map(func(n: Node) -> String: return n.name if n else "null"))


## A world at [param offset]: a floor, HOME_COUNT homes in a row facing +Z, a
## spawner (waiting_count 3), a shelf at SHELF_AT wired to it ([param slots]
## slots, or its default) and an elf.
func _build_world(offset: Vector3, slots: int) -> Dictionary:
	var world := Node3D.new()
	world.position = offset
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	var homes: Array = []
	for i in HOME_COUNT:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 3
	world.add_child(spawner)
	var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	if slots > 0:
		shelf.slot_count = slots
	shelf.spawner = spawner
	shelf.position = SHELF_AT
	world.add_child(shelf)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = SHELF_AT + Vector3(0, 0, 4)
	world.add_child(elf)
	return {world = world, homes = homes, spawner = spawner, shelf = shelf, elf = elf}


func _key_now(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _key(code: Key, pressed: bool) -> void:
	_key_now(code, pressed)
	await wait_frames(2)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

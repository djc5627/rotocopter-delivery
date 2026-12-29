extends GameTest
## The BoxBubbles overlay: one bubble with a picture per item over the pile an
## elf's Grab is for or it's boxing up, and over the package it holds, clear of it and
## of a carrying elf's hat. None with no elf near, nor over a
## plain package, a loose item or a stack of them in the arms; a sealed package shows its one item. Two
## elves at a pile share a bubble, it follows a carried package, and it goes when
## the elf walks away or the pile is freed.
##
## A pile that makes a recipe shows the recipe's picture alone. The bubble is green
## with a tick while a waiting customer or a NEXT order wants what the box makes or
## the package holds, and not once that customer is served. No tick for a box that
## makes nothing, for what nobody wants, nor for a package addressed to a home
## where nobody waits. The part customer's order gives a tick before they come out and
## while they wait, and none once they've gone, been served or the day has stopped.
##
## A bare world with a camera: the elf stands at the origin facing -Z, a second
## one is parked far off, and each part puts its own things ahead.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const TANK := preload("res://data/items/glowing_tank.tres")
const POND := preload("res://data/items/moonlit_pond.tres")
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const AHEAD := Vector3(0, 0, -1.0)
const PARKED := Vector3(8, 0, 0)

var world: Node3D
var camera: Camera3D
var elf: Elf
var elf2: Elf
var overlay: BoxBubbles


func run() -> void:
	world = make_world()
	camera = Camera3D.new()
	world.add_child(camera)
	# About the board camera's pitch.
	camera.look_at_from_position(Vector3(0, 14, 6.5), Vector3.ZERO)
	camera.current = true
	elf = add_scene(ELF_SCENE, PARKED, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = -PARKED
	world.add_child(elf2)
	overlay = BoxBubbles.new()
	world.add_child(overlay)
	await wait_frames(3)
	await _in_reach()
	await _sealing()
	await _nothing_to_show()
	await _put_into()
	await _worked_at()
	await _carried()
	await _stack()
	await _freed()
	await _recipe()
	await _wanted_by_customer()
	await _wanted_next()
	for how: String in ["given up", "served", "the day over"]:
		await _wanted_by_part_customer(how)


func _in_reach() -> void:
	var box := make_pile([LAMP, LAMP, LAMP], AHEAD, world)
	await wait_frames(3)
	check("no bubble with no elf near", overlay.bubbles().is_empty())
	elf.global_position = Vector3.ZERO
	await wait_frames(3)
	var bubble := overlay.bubble_for(box)
	check("a pile of 3 in Grab reach has a bubble", bubble != null and overlay.bubbles().size() == 1)
	if bubble:
		var lamp := ItemPicture.sticker_for(LAMP.model)
		check("it shows 3 lamps", bubble.pictures.size() == 3
				and bubble.pictures.all(func(t: Texture2D) -> bool: return t == lamp), str(bubble.pictures))
		var top := camera.unproject_position(box.global_position + Vector3.UP * 0.4)
		check("it's straight above the box, clear of it", bubble.rect().end.y < top.y
				and absf(bubble.position.x - top.x) < 2.0, "tip %s, box top %s" % [bubble.position, top])
		box.pile_up([LAMP, LAMP])
		await wait_frames(2)
		check("taking one out leaves 2 pictures", bubble.pictures.size() == 2, str(bubble.pictures.size()))
		var log_item := load("res://data/items/log.tres") as DeliveryItem
		box.add_to_pile(log_item)
		await wait_frames(2)
		check("a log put in with them shows as a log", bubble.pictures
				== ([lamp, lamp, ItemPicture.sticker_for(log_item.model)] as Array[Texture2D]), str(bubble.pictures))
	elf2.global_position = AHEAD * 2.0
	elf2.rotation.y = PI
	await wait_frames(3)
	check("setup: both elves' Grab is for the box", elf.grab_target() == box and elf2.grab_target() == box)
	check("two elves at one box give one bubble", overlay.bubbles().size() == 1
			and overlay.bubble_for(box) != null, str(overlay.bubbles().size()))
	elf2.global_position = -PARKED
	elf.global_position = PARKED
	await wait_frames(3)
	check("walking away hides it", overlay.bubbles().is_empty())
	box.free()


## While a box is part sealed its bubble is higher, clear of the ring round it.
func _sealing() -> void:
	var box := make_pile([LAMP], AHEAD, world)
	elf.global_position = Vector3.ZERO
	# It settles on the ground first.
	await wait_seconds(0.5)
	var before := overlay.bubble_for(box).position.y
	box.work_seal(0.5, 1.0)
	await wait_frames(2)
	var ring := box.get_node(^"SealRing") as ProgressRing
	var top := camera.unproject_position(ring.global_position + Vector3.FORWARD * ring.radius * 1.1).y
	check("part sealed, its bubble is clear of the ring", ring.visible and overlay.bubble_for(box).position.y < top
			and overlay.bubble_for(box).position.y < before, "tip at %.0f, ring from %.0f" % [overlay.bubble_for(box).position.y, top])
	box.lose_sealing()
	await wait_frames(2)
	check("with that lost it's back down", absf(overlay.bubble_for(box).position.y - before) < 1.0,
			"%.1f, was %.1f" % [overlay.bubble_for(box).position.y, before])
	box.free()
	elf.global_position = PARKED
	await wait_frames(3)


func _nothing_to_show() -> void:
	elf.global_position = Vector3.ZERO
	var things := {
		"a plain package": _package(null, true),
		"a loose item": _package(LAMP, false),
		"a sealed lamp": _package(LAMP, true),
	}
	for each: Package in things.values():
		each.global_position = Vector3(0, 0.23, 8)
	for label: String in things:
		var thing := things[label] as Package
		thing.global_position = AHEAD + Vector3.UP * 0.23
		await wait_frames(3)
		check("setup: Grab is for %s" % label, elf.grab_target() == thing, str(elf.grab_target()))
		var bubble := overlay.bubble_for(thing)
		if label == "a sealed lamp":
			check("a sealed lamp shows one picture", bubble != null and bubble.pictures.size() == 1)
		else:
			check("no bubble over %s" % label, overlay.bubbles().is_empty())
		thing.free()


## Holding a lamp, the pile it would go on has the bubble (the lamp has none).
func _put_into() -> void:
	var box := make_pile([LAMP], AHEAD, world)
	elf._pick_up(_package(JAR, false))
	await wait_frames(3)
	check("setup: Grab would put the jar on the pile", elf.put_target() == box, str(elf.put_target()))
	check("the pile a carried item would go on has the only bubble", overlay.bubble_for(box) != null
			and overlay.bubbles().size() == 1, str(overlay.bubbles().size()))
	elf._pick_up(_package(BOWL, false))
	elf._pick_up(_package(LOG, false))
	await wait_frames(3)
	check("nor has a stack of items", elf.carried_packages().size() == 3 and overlay.bubble_for(box) != null
			and overlay.bubbles().size() == 1, str(overlay.bubbles().size()))
	for each in elf.carried_packages():
		each.free()
	box.free()


## Working at a pile, its bubble shows though Grab is for something nearer.
func _worked_at() -> void:
	elf.global_position = Vector3.ZERO
	var box := make_pile([LAMP], AHEAD, world)
	await wait_frames(2)
	elf.touch_use = true
	await wait_frames(3)
	var nearer := _package(null, true)
	nearer.global_position = Vector3(0.3, 0.23, -0.5)
	await wait_frames(3)
	check("the pile it's boxing up keeps its bubble", elf.shown_grab_target() == nearer and elf.pack().target() == box
			and overlay.bubble_for(box) != null, "Grab for %s" % elf.shown_grab_target())
	elf.touch_use = false
	nearer.free()
	box.free()


func _carried() -> void:
	var box := _package(LAMP, true)
	await wait_frames(2)
	elf._pick_up(box)
	await wait_frames(3)
	var bubble := overlay.bubble_for(box)
	check("a carried package has a bubble", bubble != null and bubble.pictures.size() == 1)
	if bubble == null:
		return
	var before := bubble.position
	# Walked, not placed: a frozen box in its arms doesn't follow a jump.
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(1.0)
	elf.touch_move = Vector2.ZERO
	await wait_seconds(0.5)
	check("setup: the box is still in its arms", elf.carried_package() == box
			and flat(box.global_position - elf.global_position).length() < 0.7)
	var on_screen := camera.unproject_position(box.global_position)
	check("it follows the box", bubble.position.distance_to(before) > 50.0
			and absf(bubble.position.x - on_screen.x) < 10.0 and bubble.position.y < on_screen.y,
			"from %s to %s, box at %s" % [before, bubble.position, on_screen])
	var hat := elf.get_node(^"Visual/Hat") as MeshInstance3D
	var hat_top := _highest(hat, camera)
	check("it clears the elf's hat", bubble.rect().end.y < hat_top.y,
			"bottom %.1f, hat top %.1f" % [bubble.rect().end.y, hat_top.y])
	elf.touch_move = Vector2.DOWN
	await wait_seconds(0.5)
	elf.touch_move = Vector2.ZERO
	await wait_seconds(0.5)
	check("setup: it faces the camera", box.global_position.z > elf.global_position.z)
	hat_top = _highest(hat, camera)
	check("also facing the camera", bubble.rect().end.y < hat_top.y,
			"bottom %.1f, hat top %.1f" % [bubble.rect().end.y, hat_top.y])
	elf.rotation.y = 0.0
	box.free()
	await wait_frames(2)
	check("freeing the carried box takes its bubble", overlay.bubbles().is_empty())


## Three packages in the arms: one bubble with a sticker each, bottom first, clear of the
## stack and the hat, green when somebody wants only the bottom one. The boxes sway as
## the elf walks and stand still when it does; one alone never does.
func _stack() -> void:
	elf.global_position = Vector3.ZERO
	await wait_frames(2)
	elf._pick_up(_package(LAMP, true))
	await wait_frames(2)
	var hands := elf.get_node(^"CarryPoint") as Node3D
	var alone := elf.carried_package()
	check("one package is held straight, at the hands, its back where an item's would be",
			alone.basis.is_equal_approx(Basis.IDENTITY) and is_zero_approx(alone.position.x) and is_zero_approx(alone.position.y)
			and is_equal_approx(alone.position.z + alone.box_size().z * 0.5, Package.ITEM_SIZE.z * 0.5), str(alone.transform))
	elf._pick_up(_package(LOG, true))
	elf._pick_up(_package(BOWL, true))
	await wait_frames(3)
	var stack := elf.carried_packages()
	var bubble := overlay.bubble_for(stack[2])
	check("a stack has one bubble, over the top one", bubble != null and overlay.bubbles().size() == 1,
			str(overlay.bubbles().size()))
	if bubble == null:
		return
	check("with a sticker for each, bottom first", _shows(stack[2], [LAMP, LOG, BOWL]), str(bubble.pictures))
	check("not green with nobody to want them", not bubble.wanted)
	var top := camera.unproject_position(stack[2].global_position + Vector3.UP * 0.25)
	check("clear of the stack and the hat", bubble.rect().end.y < top.y and bubble.rect().end.y
			< _highest(elf.get_node(^"Visual/Hat") as MeshInstance3D, camera).y, "%s, stack top %s" % [bubble.rect(), top])
	var spawner := CustomerSpawner.new()
	spawner.waiting_count = 0
	spawner.order_preview = 1
	spawner.items = [LAMP] as Array[DeliveryItem]
	world.add_child(spawner)
	await wait_frames(3)
	check("green when only the bottom one is wanted", bubble.wanted and overlay.is_wanted(stack[0])
			and not overlay.is_wanted(stack[1]) and not overlay.is_wanted(stack[2]))
	spawner.free()

	var still := stack[2].transform
	check("they're crooked on each other", absf(stack[1].rotation.y - stack[0].rotation.y) > 0.05
			and absf(stack[2].rotation.y - stack[1].rotation.y) > 0.05)
	var swing := 0.0
	elf.touch_move = Vector2.RIGHT
	for i in 60:
		await wait_frames(1)
		swing = maxf(swing, absf(stack[2].position.x - still.origin.x))
	elf.touch_move = Vector2.ZERO
	check("walking, the top one sways", swing > 0.01 and swing < 0.15, "%.3f m" % swing)
	check("and the bottom one stays in the hands", stack[0].transform.basis.is_equal_approx(Basis.IDENTITY)
			and stack[0].global_position.distance_to(hands.global_position) < 0.25)
	await wait_seconds(1.0)
	check("standing, it's still again", stack[2].transform.is_equal_approx(still))
	for each in stack:
		each.free()
	await wait_frames(2)


func _freed() -> void:
	elf.global_position = Vector3.ZERO
	var box := make_pile([LAMP], AHEAD, world)
	await wait_frames(3)
	check("setup: the box has a bubble", overlay.bubble_for(box) != null)
	box.free()
	await wait_frames(2)
	check("freeing the box takes its bubble", overlay.bubbles().is_empty())


## A fishbowl shows as itself; with a lamp it's a Glowing Tank; with a log too a Moonlit
## Pond; with a spore jar instead of the log it's three items again.
func _recipe() -> void:
	elf.global_position = Vector3.ZERO
	var box := make_pile([BOWL], AHEAD, world)
	await wait_frames(3)
	check("a fishbowl alone shows a fishbowl", _shows(box, [BOWL]))
	box.add_to_pile(LAMP)
	await wait_frames(2)
	check("with a lamp it shows only the Glowing Tank", _shows(box, [TANK]))
	box.add_to_pile(LOG)
	await wait_frames(2)
	check("with a log too it shows only the Moonlit Pond", _shows(box, [POND]))
	box.pile_up([BOWL, LAMP, JAR])
	await wait_frames(2)
	check("with a spore jar instead it shows the three items", _shows(box, [BOWL, LAMP, JAR]))
	box.free()


## One customer waits, with no orders after theirs.
func _wanted_by_customer() -> void:
	var homes: Array[Home] = []
	for i in 2:
		var home := add_scene(HOME_SCENE, Vector3(-20 + 40 * i, 0, -20), world) as Home
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 5
	spawner.waiting_count = 1
	spawner.respawn_delay = 60.0
	spawner.order_preview = 0
	spawner.items = [LAMP] as Array[DeliveryItem]
	world.add_child(spawner)
	await wait_frames(3)
	var waiting := spawner.waiting_customers()
	check("setup: one customer waits and no order is next", waiting.size() == 1
			and spawner.upcoming_orders().is_empty(), str(waiting.size()))
	if waiting.is_empty():
		return
	var customer := waiting[0]
	var theirs := homes[0] if homes[0].customer == customer else homes[1]
	var other := homes[1] if theirs == homes[0] else homes[0]

	var box := make_pile([LAMP], AHEAD, world)
	await wait_frames(3)
	check("a box of the lamp they want has a tick", _ticked(box))
	var bubble := overlay.bubble_for(box)
	if bubble == null:
		return
	check("and is green", bubble.fill() == overlay.wanted_color, str(bubble.fill()))
	customer.wanted_item = TANK
	await wait_frames(2)
	check("no tick for a lamp when they want a Glowing Tank", not _ticked(box))
	check("and it's the plain colour", bubble.fill() == overlay.fill_color, str(bubble.fill()))
	# Both on one frame, as the box may still be settling.
	var plain := bubble.rect()
	bubble.wanted = true
	var ticked := bubble.rect()
	check("the badge is in the ticked bubble's rect, above and right of it", ticked.encloses(plain)
			and ticked.position.y < plain.position.y and ticked.end.x > plain.end.x
			and is_equal_approx(ticked.end.y, plain.end.y), "%s, plain %s" % [ticked, plain])
	box.add_to_pile(BOWL)
	await wait_frames(2)
	check("with a fishbowl it's the tank they want: tick", _ticked(box))
	customer.wanted_item = null
	await wait_frames(2)
	check("a tick for a customer who takes anything", _ticked(box))
	box.add_to_pile(JAR)
	await wait_frames(2)
	check("but none for a box that makes nothing", overlay.bubble_for(box) != null and not _ticked(box))
	box.free()

	customer.wanted_item = LAMP
	var package := _package(LAMP, true)
	await wait_frames(3)
	check("a sealed lamp has a tick", _ticked(package))
	package.address = other
	await wait_frames(2)
	check("not addressed to a home where nobody waits", overlay.bubble_for(package) != null
			and not _ticked(package))
	package.address = theirs
	await wait_frames(2)
	check("but addressed to theirs it has", _ticked(package))
	package.address = null
	await wait_frames(2)
	check("setup: the tick is back before they're served", _ticked(package))
	var delivered := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	delivered.item = LAMP
	customer.serve_by_mailbox(delivered)
	await wait_frames(3)
	check("no tick once they're served", overlay.bubble_for(package) != null and not _ticked(package))
	package.free()
	spawner.free()
	for home in homes:
		home.free()
	await wait_frames(2)


## Nobody waits, but the next order is for a lamp.
func _wanted_next() -> void:
	var spawner := CustomerSpawner.new()
	spawner.waiting_count = 0
	spawner.order_preview = 1
	spawner.items = [LAMP] as Array[DeliveryItem]
	world.add_child(spawner)
	var box := make_pile([LAMP], AHEAD, world)
	await wait_frames(3)
	check("setup: only a next order", spawner.waiting_customers().is_empty()
			and spawner.upcoming_orders() == ([LAMP] as Array[DeliveryItem]))
	check("a box of what's next has a tick", _ticked(box))
	box.free()
	box = make_pile([BOWL], AHEAD, world)
	await wait_frames(3)
	check("one of anything else has none", overlay.bubble_for(box) != null and not _ticked(box))
	box.free()
	spawner.free()


## Nobody else wants anything: the only customer offers a copter part for a Glowing
## Tank. [param how] is how that ends.
func _wanted_by_part_customer(how: String) -> void:
	var home := add_scene(HOME_SCENE, Vector3(-20, 0, -20), world) as Home
	var spawner := CustomerSpawner.new()
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([0])
	spawner.items = [LAMP] as Array[DeliveryItem]
	world.add_child(spawner)
	var box := make_pile([BOWL], AHEAD, world)
	box.add_to_pile(LAMP)
	await wait_frames(3)
	check("%s: setup: nobody wants a tank" % how, overlay.bubble_for(box) != null and not _ticked(box))
	spawner.set_part(CopterBook.book().parts[0], TANK, 0.3)
	await wait_frames(2)
	check("%s: before the day starts, a tick for the part's order" % how,
			spawner.waiting_customers().is_empty() and spawner.upcoming_orders().is_empty() and _ticked(box))
	var lamp := _package(LAMP, true)
	check("%s: none for anything else" % how, not overlay.is_wanted(lamp))
	lamp.free()
	spawner.start()
	await until(func() -> bool: return spawner.part_customer() != null, 2.0)
	await wait_frames(2)
	check("%s: a tick while they wait" % how, spawner.part_customer() != null and _ticked(box))
	match how:
		"given up":
			spawner.lose_customer(home)
		"served":
			var delivered := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
			delivered.item = TANK
			spawner.part_customer().serve_by_mailbox(delivered)
		"the day over":
			# Before they come out: one already out can still be served, as anyone can.
			spawner.free()
			spawner = CustomerSpawner.new()
			spawner.auto_start = false
			spawner.wave_times = PackedFloat32Array([0.0])
			spawner.wave_sizes = PackedInt32Array([0])
			world.add_child(spawner)
			spawner.set_part(CopterBook.book().parts[0], TANK, 60.0)
			spawner.start()
			await wait_frames(2)
			check("%s: setup: still to come, ticked" % how, _ticked(box))
			spawner.stop()
	await wait_frames(3)
	check("%s: no tick after" % how, overlay.bubble_for(box) != null and not _ticked(box))
	box.free()
	spawner.free()
	home.free()
	await wait_frames(2)


func _ticked(box: Package) -> bool:
	var bubble := overlay.bubble_for(box)
	return bubble != null and bubble.has_tick()


## Whether [param box]'s bubble shows exactly [param items]' stickers.
func _shows(box: Package, items: Array) -> bool:
	var bubble := overlay.bubble_for(box)
	return bubble != null and bubble.pictures == items.map(
			func(item: DeliveryItem) -> Texture2D: return ItemPicture.sticker_for(item.model))


## A package (or a loose item) lying ahead.
func _package(item: DeliveryItem, packed: bool) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = item
	package.packed = packed
	package.position = AHEAD + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## Where on screen the highest point of [param part] is.
func _highest(part: MeshInstance3D, camera: Camera3D) -> Vector2:
	var highest := Vector2(0.0, INF)
	for point in part.mesh.get_faces():
		var at := camera.unproject_position(part.global_transform * point)
		if at.y < highest.y:
			highest = at
	return highest

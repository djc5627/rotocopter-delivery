extends GameTest
## Grab and slots (ElfGrab, ElfReach.put_spot), a check per row of the spec's Grab
## table, by button: empty hands take anything off a slot or the ground whole, or
## one item from a bin; an item goes in an open box with room, on a slot or the
## ground; anything goes on a free slot; an open box with room takes in the item on
## a slot and stands there; and with none of those it's set down. The nearest in
## front counts, a package's customer comes before any slot, and only the one slot
## or thing is outlined. With a log, a box or a package on the table Use has nothing
## to do there.
##
## A bare world: the elf at the origin facing -Z, and each part makes its own
## things. The buttons are driven with touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const LOG := preload("res://data/items/log.tres")
## In front of the elf, in reach.
const AHEAD := Vector3(0, 0, -1.0)
const PARKED := Vector3(20, 0, 20)
const KINDS: Array[String] = ["an item", "a log", "an empty box", "a box of 2", "a full box", "a package"]
const PLACES: Array[String] = ["the shelf", "the table"]
## The shelf's slot in front of the elf: not the first free one.
const SHELF_SLOT := 2

var world: Node3D
var elf: Elf
## The shelf or table in front, and its slot there.
var slots: ItemSlots
var slot := 0


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)
	await _take()
	await _take_from_a_bin()
	await _put_in_a_box()
	await _stand_on_a_slot()
	await _plate()
	await _set_down()
	await _taken_slot()
	await _beside_an_item()
	await _nearest_first()
	await _customer_first()
	await _nothing_to_do_at_the_table()
	await _bubble()


## Empty hands, anything on a slot or the ground: taken, whole.
func _take() -> void:
	for place: String in PLACES + (["the ground"] as Array[String]):
		for kind in KINDS:
			await _reset(place)
			var thing := _thing(kind, AHEAD)
			var inside := thing.contents()
			if slots:
				slots.place(thing, slot)
			await wait_frames(2)
			var label := "%s on %s" % [kind, place]
			check("%s is outlined" % label, _grab_outline() == thing, str(_grab_outline()))
			await _press()
			check("%s is taken whole" % label, elf.carried_package() == thing and thing.contents() == inside
					and (slots == null or slots.thing_at(slot) == null), "carrying %s" % elf.carried_package())


## Empty hands, a bin: one item out.
func _take_from_a_bin() -> void:
	await _reset()
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = LAMP
	bin.stored = true
	bin.start_stock = 3
	bin.position = AHEAD
	world.add_child(bin)
	await wait_frames(2)
	await _press()
	check("a bin gives one item", elf.is_carrying() and elf.carried_package().is_item()
			and elf.carried_package().item == LAMP and bin.stock() == 2, "%d left" % bin.stock())
	# It's like any other item: in a box it goes.
	bin.free()
	var box := make_open_box(JAR, 1, AHEAD, world)
	await wait_frames(2)
	await _press()
	check("which goes in a box like any other", box.count == 2 and not elf.is_carrying(), "%d in it" % box.count)


## An item, an open box with room: in it.
func _put_in_a_box() -> void:
	for place: String in PLACES + (["the ground"] as Array[String]):
		for item: DeliveryItem in [LAMP, LOG]:
			await _reset(place)
			var box := make_open_box(JAR, 1, AHEAD, world)
			if slots:
				slots.place(box, slot)
			var held := _thing("a log" if item == LOG else "an item")
			elf._pick_up(held)
			await wait_frames(2)
			var label := "%s, a box on %s" % [item.id, place]
			check("%s: the box is outlined" % label, _grab_outline() == box, str(_grab_outline()))
			var sounds := Sfx.play_count(&"item_moved")
			await _press()
			check("%s: it goes in" % label, not elf.is_carrying() and not is_instance_valid(held)
					and box.contents() == ([JAR, item] as Array[DeliveryItem])
					and (slots == null or slots.thing_at(slot) == box), str(box.contents()))
			check("%s: with its sound" % label, Sfx.play_count(&"item_moved") == sounds + 1)


## Anything, a free slot: it stands there, and only that slot is outlined.
func _stand_on_a_slot() -> void:
	for place in PLACES:
		for kind in KINDS:
			await _reset(place)
			var thing := _thing(kind)
			var inside := thing.contents()
			elf._pick_up(thing)
			await wait_frames(2)
			var label := "%s, %s" % [kind, place]
			check("%s: only the slot is outlined" % label, slots.slot_node(slot) != null
					and elf.outline().targets() == ([slots.slot_node(slot)] as Array[Node3D])
					and elf.outline().shown_count() > 0, str(elf.outline().targets()))
			await _press()
			check("%s: it stands on the slot in front" % label, slots.thing_at(slot) == thing
					and not elf.is_carrying() and thing.contents() == inside and thing.freeze
					and not thing.is_in_group(&"packages"), str(slots.things()))


## An open box with room, an item on a slot: the item goes in and the box stands
## there.
func _plate() -> void:
	for place in PLACES:
		for count: int in [0, 1]:
			await _reset(place)
			var item := _thing("an item")
			slots.place(item, slot)
			var box := make_open_box(JAR if count else null, count, PARKED, world)
			elf._pick_up(box)
			await wait_frames(2)
			var label := "a box of %d, an item on %s" % [count, place]
			check("%s: the item is outlined" % label, elf.outline().targets() == ([item] as Array[Node3D]),
					str(elf.outline().targets()))
			var expected: Array[DeliveryItem] = [LAMP]
			if count:
				expected.push_front(JAR)
			var sounds := Sfx.play_count(&"item_moved")
			await _press()
			check("%s: it goes in, and the box stands there" % label, slots.thing_at(slot) == box
					and box.contents() == expected and not elf.is_carrying() and not is_instance_valid(item),
					"%s, %s" % [slots.things(), box.contents()])
			check("%s: with one item_moved" % label, Sfx.play_count(&"item_moved") == sounds + 1)
			await _press()
			check("%s: and comes off with it" % label, elf.carried_package() == box and box.contents() == expected)


## Nothing in front: down on the ground.
func _set_down() -> void:
	for kind in KINDS:
		await _reset()
		var thing := _thing(kind)
		elf._pick_up(thing)
		await wait_frames(2)
		check("%s, nothing in front: nothing is outlined" % kind, elf.outline().targets().is_empty())
		await _press()
		check("%s: it's set down" % kind, _on_the_ground(thing), "at %s" % thing.global_position)
	# A slot behind doesn't count.
	await _reset("the shelf")
	elf.rotation.y = PI
	var item := _thing("an item")
	elf._pick_up(item)
	await wait_frames(2)
	await _press()
	check("nor does a slot behind the elf", _on_the_ground(item) and slots.free_slots().size() == slots.things().size())


## What can't go where a slot is taken is set down on the ground, and what's there
## stays as it is. (Every slot of the shelf is taken, or the next one would do.)
func _taken_slot() -> void:
	for place in PLACES:
		for pair: Array in [["a full box", "an item"], ["an item", "an item"], ["an item", "a full box"],
				["an item", "a package"], ["a package", "an item"], ["a package", "an empty box"],
				["an empty box", "a package"], ["an empty box", "an empty box"], ["a package", "a package"]]:
			await _reset(place)
			for i in slots.things().size():
				slots.place(_thing(pair[1]), i)
			var before := slots.things()
			var counts := before.map(func(each: Package) -> int: return each.count)
			var held := _thing(pair[0])
			var count := held.count
			elf._pick_up(held)
			await wait_frames(2)
			var label := "%s, %s on %s" % [pair[0], pair[1], place]
			check("%s: nothing is outlined" % label, elf.outline().targets().is_empty(), str(elf.outline().targets()))
			await _press()
			check("%s: it's set down" % label, _on_the_ground(held) and held.count == count
					and slots.things() == before
					and before.map(func(each: Package) -> int: return each.count) == counts,
					"at %s, %s" % [held.global_position, slots.things()])


## Plating is for slots only: a box set down beside an item stays empty.
func _beside_an_item() -> void:
	await _reset()
	var item := _thing("an item", AHEAD)
	var box := make_open_box(null, 0, PARKED, world)
	# Carried, it would pull the item in before it's set down.
	box.box_pull_range = 0.0
	elf._pick_up(box)
	await wait_frames(2)
	check("setup: the item is in front, in reach", elf.faces(item.global_position)
			and flat(item.global_position - elf.global_position).length() < elf.pickup_range and box.can_take_in(LAMP))
	check("a box isn't for an item on the ground", elf.put_target() == null, str(elf.put_target()))
	await _press()
	await wait_seconds(0.5)
	check("set down beside it, the box stays empty", _on_the_ground(box) and box.count == 0
			and is_instance_valid(item) and item.is_inside_tree(), "%d in it" % box.count)


## Boxes, items to plate and free slots are ranked together, nearest first.
func _nearest_first() -> void:
	for near_box: bool in [true, false]:
		await _reset("the table")
		# The table is 1 m off.
		var box := make_open_box(null, 0, Vector3(0.6, 0, -0.5) if near_box else Vector3(0.6, 0, -1.1), world)
		var item := _thing("an item")
		elf._pick_up(item)
		await wait_frames(2)
		check("setup: both are in reach", flat(box.global_position).length() < elf.pickup_range
				and elf.faces(box.global_position))
		await _press()
		check("an item goes %s, the nearer" % ("in the box" if near_box else "on the table"),
				box.count == int(near_box) and slots.free_slots().is_empty() != near_box, "%d in it" % box.count)
	# Between two of the shelf's slots, a bit nearer one or the other.
	for nearer_item: bool in [true, false]:
		await _reset("the shelf")
		var item := _thing("an item")
		slots.place(item, slot)
		var other := slot - 1
		elf.global_position = flat(slots.slot_position(slot).lerp(slots.slot_position(other),
				0.35 if nearer_item else 0.65)) - AHEAD
		var box := make_open_box(null, 0, PARKED, world)
		elf._pick_up(box)
		await wait_frames(2)
		await _press()
		check("a box goes on the %s slot, the nearer" % ("item's" if nearer_item else "free"),
				slots.thing_at(slot if nearer_item else other) == box and box.count == int(nearer_item),
				"%s, %d in it" % [slots.things(), box.count])


## A package with its customer in front starts the hand-over, and one it isn't for
## complains, with a nearer free slot in reach. Without them it goes on the slot.
func _customer_first() -> void:
	# No mailbox: the elf would face that instead.
	var home := (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.has_mailbox = false
	home.position = Vector3(0, 0, -30)
	world.add_child(home)
	var other_home := add_scene(HOME_SCENE, Vector3(30, 0, -30), world) as Home
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.transform = home.transform * home.get_doorstep().transform
	world.add_child(customer)
	home.customer = customer
	await wait_frames(2)
	for wrong: bool in [false, true]:
		await _reset("the table")
		var label := "a customer it isn't for" if wrong else "its customer"
		elf.global_position = flat(customer.global_position) + Vector3.BACK * 1.25
		slots.global_position = elf.global_position + Vector3(0.9, 0, -0.6)
		var package := _thing("a package")
		package.address = other_home if wrong else home
		elf._pick_up(package)
		await wait_frames(2)
		check("setup: %s is in front, a free slot nearer" % label, elf.hand_over().has_target() != wrong
				and (elf.hand_over().wrong_customer_in_reach() == customer) == wrong
				and slots.can_place(package, 0) and elf.faces(slots.slot_position(0))
				and flat(slots.slot_position(0) - elf.global_position).length()
				< flat(customer.global_position - elf.global_position).length())
		check("%s: the slot isn't outlined" % label, not elf.outline().targets().has(slots.slot_node(0)),
				str(elf.outline().targets()))
		elf.touch_grab = true
		await wait_frames(6)
		check("%s: a press %s" % [label, "keeps the package" if wrong else "starts the hand-over"],
				elf.carried_package() == package and slots.thing_at(0) == null
				and (elf.hand_over_progress() > 0.0) != wrong, "progress %.2f" % elf.hand_over_progress())
		elf.touch_grab = false
		await wait_frames(2)
		# The same press with nobody there.
		home.customer = null
		customer.is_customer = false
		customer.global_position += Vector3(0, 0, -8)
		await wait_frames(2)
		await _press()
		check("%s gone, it goes on the slot" % label, slots.thing_at(0) == package, str(slots.things()))
		customer.is_customer = true
		customer.transform = home.transform * home.get_doorstep().transform
		home.customer = customer
		await wait_frames(2)
	customer.free()
	home.free()
	other_home.free()


## With an empty box or a package on the table Use isn't for it: nothing is
## outlined, no wood is asked for or spent, and nothing fills. With an item, a log
## too, it is.
func _nothing_to_do_at_the_table() -> void:
	for wood: int in [0, 3]:
		for kind: String in ["an item", "a log", "an empty box", "a package"]:
			await _reset("the table")
			var table := slots as PackingTable
			var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
			bin.item = LOG
			bin.stored = true
			bin.start_stock = wood
			bin.position = Vector3(8, 0, 0)
			world.add_child(bin)
			var thing := _thing(kind)
			table.place(thing, 0)
			await wait_seconds(elf.whack_cooldown)
			var works := thing.is_item()
			var label := "%s on the table, %d wood" % [kind, wood]
			check("%s: Use is %s" % [label, "for it" if works else "not for it"],
					elf.use_target() == (table if works else null) and elf.shown_use_target() == elf.use_target(),
					str(elf.use_target()))
			elf.touch_use = true
			await wait_seconds(0.3)
			var popups := table.get_children().filter(func(node: Node) -> bool: return node is Label3D).size()
			check("%s: %s" % [label, "it works, or asks for wood" if works else "nothing happens there"],
					popups == int(works and wood == 0) and (table.progress() > 0.0) == (works and wood > 0)
					and table.current() == thing and (elf.pack().target() == table) == works,
					"%d popups, progress %.2f" % [popups, table.progress()])
			await wait_seconds(table.craft_time)
			if not works:
				check("%s: nor after a long hold" % label, table.current() == thing and bin.stock() == wood
						and table.progress() == 0.0)
			elf.touch_use = false
			await wait_frames(2)
			bin.free()


## The bubble over a box shows for one on a slot too, and a free slot has none.
func _bubble() -> void:
	await _reset("the shelf")
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 14, 6.5), Vector3.ZERO)
	camera.current = true
	var overlay := BoxBubbles.new()
	world.add_child(overlay)
	elf._pick_up(_thing("an item"))
	await wait_frames(3)
	check("a free slot has no bubble", elf.shown_grab_target() == slots.slot_node(slot) and overlay.bubbles().is_empty())
	var box := _thing("a box of 2")
	slots.place(box, slot)
	await wait_frames(3)
	check("a box on a slot has one", elf.shown_grab_target() == box and overlay.bubble_for(box) != null
			and overlay.bubbles().size() == 1, str(overlay.bubbles()))
	overlay.free()
	camera.free()


## Empty hands at the origin facing -Z, nothing lying about, and [param place] in
## front with nothing on it: "the shelf", "the table" or anything else for neither.
func _reset(place := "") -> void:
	elf.touch_grab = false
	elf.touch_use = false
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	if slots:
		slots.free()
		slots = null
	if place == "the shelf":
		slots = add_scene(COUNTER_SCENE, Vector3.ZERO, world) as ItemSlots
		slot = SHELF_SLOT
		slots.global_position = AHEAD - flat(slots.slot_position(slot))
	elif place == "the table":
		slots = add_scene(TABLE_SCENE, AHEAD, world) as ItemSlots
		slot = 0
	elf.global_position = Vector3.ZERO
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_frames(2)


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## The one thing outlined that Grab is for.
func _grab_outline() -> Node3D:
	var target := elf.shown_grab_target()
	return target if elf.outline().targets().has(target) else null


func _on_the_ground(thing: Package) -> bool:
	return is_instance_valid(thing) and not elf.is_carrying() and thing.is_in_group(&"packages") \
			and thing.loose_time() >= 0.0 and thing.global_position.y < 0.5


## One of [param kind] (KINDS), lying loose at [param at].
func _thing(kind: String, at := PARKED) -> Package:
	if kind.contains("box"):
		var box := make_open_box(null if kind == "an empty box" else JAR, 0, at, world)
		box.count = 0
		for i in {"an empty box": 0, "a box of 2": 2, "a full box": box.box_capacity}[kind]:
			box.take_in(JAR)
		return box
	var thing := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	thing.item = LOG if kind == "a log" else LAMP
	thing.packed = kind == "a package"
	thing.lifetime = 0.0
	thing.position = at + Vector3.UP * 0.23
	world.add_child(thing)
	thing.release()
	return thing

extends GameTest
## Grab and slots (ElfGrab, ElfReach.put_spot), by button: empty hands take a package or a
## whole pile off a slot, one thing off the ground or one item from a bin; items go on a
## free slot or on a pile with room, all at once, two of the same on two slots; a package goes on a free
## slot; and with none of those it's set down. A pile lifted off a slot goes back in the bins
## with one press at any of them, each thing in its own (pile_test has the real post office).
## The nearest in front counts, a package's customer comes before any slot, and only the one
## slot or thing is outlined. (Packages on packages: stack_test.) With a package on the table
## Use has nothing to do there.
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
const BOWL := preload("res://data/items/fishbowl.tres")
## In front of the elf, in reach.
const AHEAD := Vector3(0, 0, -1.0)
const PARKED := Vector3(20, 0, 20)
const KINDS: Array[String] = ["an item", "a log", "a package"]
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
	await _take_a_pile()
	await _take_from_a_bin()
	await _stand_on_a_slot()
	await _on_a_pile()
	await _set_down()
	await _taken_slot()
	await _nearest_first()
	await _customer_first()
	await _nothing_to_do_at_the_table()
	await _bubble()


## Empty hands, a package on a slot, or anything on the ground: taken.
func _take() -> void:
	for place: String in PLACES + (["the ground"] as Array[String]):
		for kind in KINDS:
			if place != "the ground" and kind != "a package":
				continue
			await _reset(place)
			var thing := _thing(kind, AHEAD)
			if slots:
				slots.place(thing, slot)
			await wait_frames(2)
			var label := "%s on %s" % [kind, place]
			check("%s is outlined" % label, _grab_outline() == thing, str(_grab_outline()))
			await _press()
			check("%s is taken" % label, elf.carried_package() == thing
					and (slots == null or slots.thing_at(slot) == null), "carrying %s" % elf.carried_package())


## Empty hands, a pile on a slot: all of it, in the order it was put down, and one press more
## puts it back there.
func _take_a_pile() -> void:
	for place in PLACES:
		for count: int in [1, 2, 3]:
			var three: Array[DeliveryItem] = [JAR, LOG, LAMP]
			var items := three.slice(0, count)
			await _reset(place)
			put_on(slots, slot, items)
			var pile := slots.thing_at(slot)
			await wait_frames(2)
			var label := "a pile of %d on %s" % [items.size(), place]
			check("%s is outlined" % label, _grab_outline() == pile, str(_grab_outline()))
			var sounds := Sfx.play_count(&"item_moved")
			await _press()
			check("%s is lifted whole, in order" % label, _held() == items and slots.thing_at(slot) == null
					and not is_instance_valid(pile), str(_held()))
			check("%s: with one item_moved" % label, Sfx.play_count(&"item_moved") == sounds + 1)
			await _press()
			check("%s: the next press puts it all back" % label, not elf.is_carrying()
					and slots.thing_at(slot) != null and slots.thing_at(slot).contents() == items, str(slots.things()))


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
	bin.free()


## Anything, a free slot: it stands there, and only that slot is outlined.
func _stand_on_a_slot() -> void:
	for place in PLACES:
		for kind in KINDS:
			await _reset(place)
			var thing := _thing(kind)
			var item := thing.item
			elf._pick_up(thing)
			await wait_frames(2)
			var label := "%s, %s" % [kind, place]
			check("%s: only the slot is outlined" % label, slots.slot_node(slot) != null
					and elf.outline().targets() == ([slots.slot_node(slot)] as Array[Node3D])
					and elf.outline().shown_count() > 0, str(elf.outline().targets()))
			await _press()
			var there := slots.thing_at(slot)
			check("%s: it stands on the slot in front" % label, there != null and not elf.is_carrying()
					and there.freeze and not there.is_in_group(&"packages"), str(slots.things()))
			if there == null:
				continue
			if kind == "a package":
				check("%s: as it was" % label, there == thing)
			else:
				check("%s: as a pile of one" % label, there.contents() == ([item] as Array[DeliveryItem])
						and not is_instance_valid(thing))


## A stack of three with one press: all on one slot, on its pile as far as it goes, and two of
## the same on two slots (the table has only one). What finds no slot stays in the arms.
func _on_a_pile() -> void:
	# What's there, what's held, what's on the slot in front after it, how many slots have
	# something then, and how many stay in the arms, at the shelf and at the table.
	var cases: Array[Array] = [
		[[], [LAMP, LOG, JAR], [LAMP, LOG, JAR], 1, 0, 0],
		[[LAMP], [LOG, JAR], [LAMP, LOG, JAR], 1, 0, 0],
		[[LAMP, LOG], [JAR, BOWL], [LAMP, LOG, JAR], 2, 0, 1],
		[[], [LOG, LOG, LOG], [LOG], 3, 0, 2],
		[[], [LOG, LOG, LAMP], [LOG, LAMP], 2, 0, 1],
		[[LOG], [LOG, LAMP], [LOG, LAMP], 2, 0, 1],
	]
	for place in PLACES:
		for each in cases:
			await _reset(place)
			if not each[0].is_empty():
				var there: Array[DeliveryItem] = []
				there.assign(each[0])
				put_on(slots, slot, there)
			for item: DeliveryItem in each[1]:
				elf.take_new_item(item, PARKED)
			await wait_frames(2)
			var label := "%s, %d on it and %d held" % [place, each[0].size(), each[1].size()]
			var target := elf.shown_grab_target()
			check("%s: the slot or its pile is outlined" % label,
					target == (slots.thing_at(slot) if slots.thing_at(slot) else slots.slot_node(slot)), str(target))
			var sounds := Sfx.play_count(&"item_moved")
			await _press()
			var at_table := place == "the table"
			var wanted: Array[DeliveryItem] = []
			wanted.assign(each[2])
			check("%s: what makes a pile goes on it" % label, slots.thing_at(slot).contents() == wanted,
					str(slots.thing_at(slot).contents()))
			check("%s: the rest goes on other slots" % label, slots.things().size() - slots.free_slots().size()
					== (1 if at_table else each[3]) and _held().size() == each[5 if at_table else 4],
					"%s, %d in the arms" % [slots.things(), _held().size()])
			check("%s: with one item_moved" % label, Sfx.play_count(&"item_moved") == sounds + 1)
	# A pile with the only thing held isn't for it: the free slot beside it is.
	await _reset("the shelf")
	put_on(slots, slot, [LOG])
	elf.global_position = flat(slots.slot_position(slot).lerp(slots.slot_position(slot - 1), 0.35)) - AHEAD
	elf.take_new_item(LOG, PARKED)
	await wait_frames(2)
	await _press()
	check("a log doesn't go on a log", slots.thing_at(slot).count == 1 and not elf.is_carrying()
			and slots.things().size() - slots.free_slots().size() == 2, str(slots.things()))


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
		for pair: Array in [["an item", "a full pile"], ["an item", "a package"], ["a package", "a pile"]]:
			await _reset(place)
			for i in slots.things().size():
				if pair[1] == "a package":
					slots.place(_thing(pair[1]), i)
				else:
					var items: Array[DeliveryItem] = [LAMP, LOG, JAR]
					put_on(slots, i, items if pair[1] == "a full pile" else items.slice(0, 1))
			var before := slots.things()
			var counts := before.map(func(each: Package) -> int: return each.count)
			var held := _thing(pair[0])
			elf._pick_up(held)
			await wait_frames(2)
			var label := "%s, %s on %s" % [pair[0], pair[1], place]
			# But for a pile it could box up on the table, which is Use's.
			check("%s: Grab outlines nothing" % label, elf.shown_grab_target() == null, str(elf.outline().targets()))
			await _press()
			check("%s: it's set down" % label, _on_the_ground(held) and slots.things() == before
					and before.map(func(each: Package) -> int: return each.count) == counts,
					"at %s, %s" % [held.global_position, slots.things()])


## Things on the ground, piles and free slots are ranked together, nearest first.
func _nearest_first() -> void:
	for near_item: bool in [true, false]:
		await _reset("the table")
		# The table is 1 m off.
		var other := _thing("an item", Vector3(0.6, 0, -0.5) if near_item else Vector3(0.6, 0, -1.1))
		elf._pick_up(_thing("a log"))
		await wait_frames(2)
		check("setup: both are in reach", flat(other.global_position).length() < elf.pickup_range
				and elf.faces(other.global_position))
		await _press()
		check("with an item %s the table, a press %s" % (["nearer than", "takes it too"] if near_item
				else ["farther than", "puts the log there"]), elf.carried_packages().size() == (2 if near_item else 0)
				and slots.free_slots().is_empty() != near_item, "%d in the arms" % elf.carried_packages().size())
	# Between two of the shelf's slots, a bit nearer one or the other.
	for nearer_pile: bool in [true, false]:
		await _reset("the shelf")
		put_on(slots, slot, [LAMP])
		var other := slot - 1
		elf.global_position = flat(slots.slot_position(slot).lerp(slots.slot_position(other),
				0.35 if nearer_pile else 0.65)) - AHEAD
		elf._pick_up(_thing("a log"))
		await wait_frames(2)
		await _press()
		check("an item goes on the %s, the nearer" % ("pile" if nearer_pile else "free slot"),
				slots.thing_at(slot).count == (2 if nearer_pile else 1) and (slots.thing_at(other) == null) == nearer_pile,
				str(slots.things()))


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
	for wrong: bool in [true, false]:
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
		check("%s: a press %s" % [label, "keeps the package" if wrong else "hands it over"],
				(elf.carried_package() == package) == wrong and slots.thing_at(0) == null
				and customer.has_package != wrong, "carrying %s" % elf.carried_package())
		elf.touch_grab = false
		await wait_frames(2)
		if not wrong:
			break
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


## With a package on the table Use isn't for it: nothing is outlined and
## nothing happens.
func _nothing_to_do_at_the_table() -> void:
	await _reset("the table")
	var table := slots as PackingTable
	var thing := _thing("a package")
	table.place(thing, 0)
	await wait_seconds(elf.whack_cooldown)
	check("a package on the table: Use isn't for it", elf.use_target() == null
			and elf.shown_use_target() == null, str(elf.use_target()))
	elf.touch_use = true
	await wait_seconds(0.3)
	check("a package on the table: nothing happens there", table.current() == thing
			and elf.pack().target() == null, str(table.current()))
	elf.touch_use = false
	await wait_frames(2)


## A pile on a slot has a bubble, and a free slot has none.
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
	put_on(slots, slot, [JAR, JAR])
	var pile := slots.thing_at(slot)
	await wait_frames(3)
	check("a pile on a slot has one", elf.shown_grab_target() == pile and overlay.bubble_for(pile) != null
			and overlay.bubbles().size() == 1, str(overlay.bubbles()))
	overlay.free()
	camera.free()


## Empty hands at the origin facing -Z, nothing lying about, and [param place] in
## front with nothing on it: "the shelf", "the table" or anything else for neither.
func _reset(place := "") -> void:
	elf.touch_grab = false
	elf.touch_use = false
	for held in elf.carried_packages():
		held.free()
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
	await after_grab()


## What the elf's items are, the bottom one first.
func _held() -> Array[DeliveryItem]:
	var items: Array[DeliveryItem] = []
	for each in elf.carried_packages():
		items.append(each.item)
	return items


## The one thing outlined that Grab is for.
func _grab_outline() -> Node3D:
	var target := elf.shown_grab_target()
	return target if elf.outline().targets().has(target) else null


func _on_the_ground(thing: Package) -> bool:
	return is_instance_valid(thing) and not elf.is_carrying() and thing.is_in_group(&"packages") \
			and thing.loose_time() >= 0.0 and thing.global_position.y < 0.5


## One of [param kind] (KINDS), lying loose at [param at].
func _thing(kind: String, at := PARKED) -> Package:
	var thing := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	thing.item = LOG if kind == "a log" else LAMP
	thing.packed = kind == "a package"
	thing.lifetime = 0.0
	thing.position = at + Vector3.UP * 0.23
	world.add_child(thing)
	thing.release()
	return thing

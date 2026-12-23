extends GameTest
## The packing table and its wood. Anything goes on it when it's empty, and
## comes off again with a press, but only a packable item is worked on. Holding Use seals the item, or at an empty table
## makes a box into the arms of whoever finishes it; either takes one wood from
## the wood bin on finishing, not before. With no wood a press pops up "Needs
## wood!" once and nothing fills, and when it runs out midway the ring waits.
## Letting go keeps the ring, two elves take half the time, and putting something
## on or taking it off starts over. Once something is finished every elf holding
## has to press again. The table is outlined for Use throughout, and a whack
## comes first.
##
## A bare world (no camera): a table at the origin, a counter far behind it, a
## wood bin off to the side, an elf at the table's front facing it (-Z) and a
## second one at its back. The buttons are driven with touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const FRONT := Vector3(0, 0, 0.9)
const BACK := Vector3(0, 0, -0.9)
const COUNTER_AT := Vector3(0, 0, -8)
const WOOD_AT := Vector3(8, 0, 0)
const PARKED := Vector3(20, 0, 20)
## The two jobs: sealing what's on the table, and making a box at an empty one.
const JOBS: Array[String] = ["sealing", "making a box"]

var world: Node3D
var elf: Elf
var elf2: Elf
var table: PackingTable
var counter: PackageCounter
var wood: ItemBin
## Packages the table has sealed since the last _reset().
var sealed: Array[Package] = []


func run() -> void:
	world = make_world()
	counter = add_scene(COUNTER_SCENE, COUNTER_AT, world) as PackageCounter
	wood = _bin(LOG, WOOD_AT, world)
	elf = add_scene(ELF_SCENE, FRONT, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = BACK
	world.add_child(elf2)
	await wait_frames(2)
	await _put_on()
	await _anything_on()
	await _seal()
	await _make_a_box()
	await _no_wood()
	await _runs_out()
	await _share_the_work()
	await _new_press_after_sealing()
	await _new_press_after_a_box()
	await _starts_over()
	await _whack_first()
	await _which_bin()


## A lamp goes on whole and comes off on the press.
func _put_on() -> void:
	await _reset()
	var lamp := _item(LAMP)
	elf._pick_up(lamp)
	await wait_frames(2)
	check("with a lamp the table is outlined for Grab", elf.shown_grab_target() == table.slot_node(0))
	await _tap()
	check("a lamp goes on the empty table", table.current() == lamp and not elf.is_carrying())
	check("Grab is for the lamp, Use for the table, both outlined", elf.shown_grab_target() == lamp
			and elf.shown_use_target() == table and elf.outline().targets() == ([lamp, table] as Array[Node3D]))
	await _tap()
	check("a tap takes it back", elf.carried_package() == lamp and table.is_empty())
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(0.5)
	check("set down, it lies on the ground", lamp.is_in_group(&"packages") and lamp.global_position.y > 0.1
			and lamp.global_position.y < 0.4, "at %s" % lamp.global_position)


## A log, a box, full or empty, and a package go on the table too, with no popup,
## and then Use isn't for it. While there's a lamp on it a second one is set down.
func _anything_on() -> void:
	for each: String in ["a log", "an empty box", "a box of 1 lamp", "a package", "a second lamp"]:
		await _reset()
		var on_it: Package = null
		if each == "a second lamp":
			on_it = _item(LAMP)
			table.place(on_it)
		var thing: Package
		if each.contains("box"):
			thing = make_open_box(null if each == "an empty box" else LAMP, 0 if each == "an empty box" else 1, PARKED, world)
		else:
			thing = _item(LOG if each == "a log" else LAMP)
			thing.packed = each == "a package"
		var count := thing.count
		elf._pick_up(thing)
		await wait_frames(2)
		if on_it == null:
			check("%s: the table is outlined for Grab only" % each, elf.shown_grab_target() == table.slot_node(0)
					and elf.shown_use_target() == null)
			await _tap()
			check("%s goes on the table" % each, table.current() == thing and not elf.is_carrying()
					and thing.count == count and _popups() == 0)
			check("%s there: Use isn't for the table" % each, elf.use_target() == null and elf.shown_use_target() == null)
			continue
		check("%s: nothing is outlined" % each, elf.shown_grab_target() == null and elf.shown_use_target() == null)
		await _tap()
		check("%s is set down at the table" % each, table.current() == on_it and not elf.is_carrying()
				and thing.loose_time() >= 0.0 and _popups() == 0)
		check("the table itself refuses %s" % each, not table.place(thing) and thing.get_parent() == world)
	# A box in front that it fits takes a jar the table can't.
	await _reset()
	table.place(_item(LAMP))
	var box := make_open_box(JAR, 1, FRONT + Vector3(0.3, 0, -0.25), world)
	elf._pick_up(_item(JAR))
	await wait_frames(2)
	await _tap()
	check("at a full table a jar still goes in a box beside it", box.count == 2 and not elf.is_carrying())


## Sealing takes one wood as it finishes, and gives a package on the counter: a
## big one for a big item.
func _seal() -> void:
	for item: DeliveryItem in [LAMP, BOWL, make_big_item()]:
		await _reset()
		var thing := _item(item)
		elf._pick_up(thing)
		await _tap()
		elf.touch_use = true
		await wait_seconds(table.pack_time - 0.1)
		check("%s: nearly done, no wood is gone yet" % item.id, wood.stock() == wood.start_stock
				and thing.is_item() and table.progress() > 0.8, "%d wood, progress %.2f" % [wood.stock(), table.progress()])
		await wait_seconds(0.2)
		check("%s: sealing it took one wood" % item.id, wood.stock() == wood.start_stock - 1, "%d" % wood.stock())
		check("%s: it's a package on the counter" % item.id, sealed == [thing] and thing.is_sealed()
				and thing.item == item and counter.packages().has(thing) and table.is_empty())
		check("%s: in %s box" % [item.id, "a big" if item.big else "a small"], thing.is_big() == item.big)
		var bottom := thing.global_position.y - thing.box_size().y * 0.5
		check("%s: resting on it" % item.id, absf(bottom - counter.counter_height) < 0.02, "bottom at %.2f" % bottom)
		check("%s: the ring is gone" % item.id, is_zero_approx(table.progress()) and not _ring().visible)


## Making a box takes one wood as it finishes and puts an empty box in the arms,
## one that lasts and takes things in.
func _make_a_box() -> void:
	await _reset()
	# Unlike pack_time, so using that instead shows.
	table.craft_time = table.pack_time * 0.5
	check("an empty table is outlined for Use", elf.shown_use_target() == table
			and elf.outline().targets() == ([table] as Array[Node3D]))
	elf.touch_use = true
	await wait_seconds(table.craft_time - 0.1)
	check("nearly done, no wood is gone and the hands are empty", wood.stock() == wood.start_stock
			and not elf.is_carrying() and table.progress() > 0.8, "%d wood, %.2f" % [wood.stock(), table.progress()])
	await wait_seconds(0.2)
	var box := elf.carried_package()
	check("after craft_time an empty box is in the arms", box != null and box.is_open_box() and box.count == 0
			and table.is_empty(), "carrying %s" % box)
	check("for one wood, and nothing counts as sealed", wood.stock() == wood.start_stock - 1 and sealed.is_empty(),
			"%d wood" % wood.stock())
	await wait_seconds(0.5)
	check("holding on doesn't throw it", box != null and elf.carried_package() == box)
	elf.touch_use = false
	if box == null:
		return
	var fresh := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	elf.global_position = Vector3(5, 0, 5)
	await wait_frames(2)
	await _tap()
	await wait_seconds(fresh.lifetime + 0.5)
	check("set down, it lasts, with a package's own collisions", fresh.lifetime > 0.0 and is_instance_valid(box)
			and box.loose_time() > fresh.lifetime and box.take_in(LAMP)
			and box.collision_layer == fresh.collision_layer and box.collision_mask == fresh.collision_mask)
	fresh.free()


## With no wood: one popup per press however long it's held, no ring and no
## swing. The table is still outlined, and wood brought in gets the hold going.
func _no_wood() -> void:
	for job in JOBS:
		await _reset(0)
		_start(job)
		await wait_frames(2)
		check("%s, no wood: still outlined" % job, elf.shown_use_target() == table)
		elf.touch_use = true
		await wait_frames(2)
		check("%s, no wood: a press pops up Needs wood!" % job, _popups() == 1, "%d" % _popups())
		check("%s, no wood: it isn't a swing" % job, is_zero_approx(elf._whack_cooldown_left)
				and flat(elf.global_position - FRONT).length() < 0.02)
		var most := 1
		for i in 30:
			await wait_frames(1)
			most = maxi(most, _popups())
		check("%s, no wood: only one, and nothing fills" % job, most == 1 and is_zero_approx(table.progress())
				and not _ring().visible and not elf.is_carrying(), "%d popups, %.2f" % [most, table.progress()])
		wood.deposit(1)
		await wait_frames(10)
		check("%s: wood brought in, the hold fills it" % job, table.progress() > 0.05, "%.2f" % table.progress())
		elf.touch_use = false
		await wait_seconds(1.5)
		wood.start_stock = 0
		var popups := _popups()
		await _work(0.05)
		check("%s: a new press with no wood pops up again" % job, popups == 0 and _popups() == 1,
				"%d, then %d" % [popups, _popups()])


## Running out midway: the ring stays where it is, and goes on with new wood.
func _runs_out() -> void:
	for job in JOBS:
		await _reset()
		_start(job)
		elf.touch_use = true
		await wait_seconds(0.6)
		wood.take().free()
		while wood.can_take():
			wood.take().free()
		await wait_frames(1)
		var kept := table.progress()
		await wait_seconds(maxf(table.craft_time, table.pack_time))
		check("%s: out of wood midway, the ring waits" % job, kept > 0.2 and is_equal_approx(table.progress(), kept)
				and _ring().visible and not elf.is_carrying() and sealed.is_empty() and _popups() == 0,
				"%.2f, then %.2f" % [kept, table.progress()])
		wood.deposit(1)
		await wait_seconds((1.0 - kept) * table.pack_time + 0.1)
		check("%s: with new wood it's finished" % job, wood.stock() == 0
				and (elf.is_carrying() if job == "making a box" else sealed.size() == 1))


## Letting go halfway keeps the ring, and two elves take half the time.
func _share_the_work() -> void:
	for job in JOBS:
		await _reset()
		var time := table.pack_time if job == "sealing" else table.craft_time
		_start(job)
		await _work(time * 0.5)
		var kept := table.progress()
		await wait_seconds(0.5)
		check("%s: letting go halfway keeps the ring" % job, absf(kept - 0.5) < 0.06
				and is_equal_approx(table.progress(), kept) and _ring().visible, "%.2f, then %.2f" % [kept, table.progress()])
		await _reset()
		_start(job)
		elf.touch_use = true
		elf2.touch_use = true
		var frames := 0
		while wood.stock() == wood.start_stock and frames < time * FPS + 30:
			await wait_frames(1)
			frames += 1
		check("%s: two elves take half the time" % job, absf(frames / float(FPS) - time * 0.5) < 0.1,
				"%.2f s of %.2f" % [frames / float(FPS), time])


## Two elves holding through a seal: the table is empty and there's wood, but
## neither starts making a box until it presses again.
func _new_press_after_sealing() -> void:
	await _reset()
	_start("sealing")
	elf.touch_use = true
	elf2.touch_use = true
	await wait_seconds(table.pack_time * 0.5 + 0.1)
	check("setup: it's sealed, and there's wood for more", sealed.size() == 1 and wood.stock() == wood.start_stock - 1
			and wood.stock() > 0)
	var most := 0.0
	for i in ceili((table.craft_time + 0.3) * FPS):
		await wait_frames(1)
		most = maxf(most, table.progress())
	check("holding on, neither makes a box", is_zero_approx(most) and not elf.is_carrying() and not elf2.is_carrying()
			and wood.stock() == wood.start_stock - 1, "progress up to %.2f, %d wood" % [most, wood.stock()])
	for each: Elf in [elf, elf2]:
		each.touch_use = false
		await wait_frames(2)
		var before := table.progress()
		each.touch_use = true
		await wait_seconds(0.2)
		check("a new press of player %d's does" % each.player_index, table.progress() > before + 0.05)
		each.touch_use = false
		await wait_frames(2)


## Two elves holding through a box being made: one gets it, and the other doesn't
## start the next.
func _new_press_after_a_box() -> void:
	await _reset()
	elf.touch_use = true
	elf2.touch_use = true
	await wait_seconds(table.craft_time * 0.5 + 0.1)
	check("one box is made, for one of them", int(elf.is_carrying()) + int(elf2.is_carrying()) == 1
			and wood.stock() == wood.start_stock - 1, "%d wood" % wood.stock())
	await wait_seconds(table.craft_time + 0.3)
	check("holding on, the other doesn't make one too", int(elf.is_carrying()) + int(elf2.is_carrying()) == 1
			and is_zero_approx(table.progress()) and wood.stock() == wood.start_stock - 1,
			"progress %.2f, %d wood" % [table.progress(), wood.stock()])


## Taking the item off, or putting one on where a box was being made, loses the
## progress and ends the other elf's hold.
func _starts_over() -> void:
	for job in JOBS:
		await _reset()
		_start(job)
		elf2.touch_use = true
		await wait_seconds(0.6)
		check("setup: %s is part done" % job, table.progress() > 0.2 and _ring().visible)
		if job == "making a box":
			elf._pick_up(_item(JAR))
			await wait_frames(1)
		await _tap()
		await wait_seconds(0.3)
		check("%s: %s starts over" % [job, "taking it off" if job == "sealing" else "putting a jar on"],
				table.is_empty() == (job == "sealing") and elf.is_carrying() == (job == "sealing")
				and is_zero_approx(table.progress()) and not _ring().visible, "progress %.2f" % table.progress())
		elf2.touch_use = false
		await wait_frames(2)
		elf2.touch_use = true
		await wait_seconds(0.2)
		check("%s: a new press works at it" % job, table.progress() > 0.05)


## A beetle in whack reach comes before the table, also while the whack is on
## its cooldown.
func _whack_first() -> void:
	await _reset(0)
	var pest := add_scene(PEST_SCENE, FRONT + Vector3(0.6, 0, -0.5), world) as Pest
	pest.max_health = 1
	pest.start(PackedVector3Array([pest.position]), PackedVector3Array())
	pest.set_physics_process(false)
	await wait_frames(2)
	check("setup: Use is for the beetle", elf.use_target() == pest and elf.reach().work_table_in_reach() == table)
	elf._whack_cooldown_left = 1.0
	await _work(0.05)
	check("in the cooldown a press doesn't turn to the table", _popups() == 0 and elf.packing_table() == null
			and pest.is_active())
	elf._whack_cooldown_left = 0.0
	await _work(0.05)
	check("after it, it whacks", pest.state() == Pest.State.DOWN and _popups() == 0)
	pest.free()


## The wood comes from the nearest stored bin of something not packable under the
## table's own post office, unless wood_bin says otherwise.
func _which_bin() -> void:
	await _reset()
	var office := Node3D.new()
	office.position = Vector3(-15, 0, 0)
	world.add_child(office)
	var other := add_scene(TABLE_SCENE, Vector3.ZERO, office) as PackingTable
	check("another post office's bin isn't used", other.wood() == null and not other.has_wood())
	var lamps := _bin(LAMP, Vector3(1, 0, 0), office)
	var source := _bin(LOG, Vector3(1.5, 0, 0), office)
	source.stored = false
	var far := _bin(LOG, Vector3(4, 0, 0), office)
	check("nor one of lamps, or one that isn't stored", other.wood() == far and lamps.can_take() and source.can_take())
	var near := _bin(LOG, Vector3(2, 0, 0), office)
	check("the nearest is", other.wood() == near)
	other.wood_bin = far
	check("unless one is set", other.wood() == far)
	office.free()


## Puts a lamp on the table for "sealing"; for "making a box" it stays empty.
func _start(job: String) -> void:
	if job == "sealing":
		check("setup: a lamp is on the table", table.place(_item(LAMP)))


## An empty table and [param stock] wood, nothing lying about, both elves
## empty-handed at it, facing it.
func _reset(stock := 3) -> void:
	for each: Elf in [elf, elf2]:
		each.touch_grab = false
		each.touch_use = false
		if each.is_carrying():
			each.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	for package in counter.packages():
		if package:
			package.free()
	if table:
		table.free()
	table = add_scene(TABLE_SCENE, Vector3.ZERO, world) as PackingTable
	table.item_packed.connect(func(package: Package) -> void: sealed.append(package))
	sealed.clear()
	wood.start_stock = stock
	await wait_seconds(elf.whack_cooldown)
	elf.global_position = FRONT
	elf.rotation.y = 0.0
	elf2.global_position = BACK
	elf2.rotation.y = PI
	for each: Elf in [elf, elf2]:
		each.velocity = Vector3.ZERO
	await wait_frames(2)


## A stored bin with 3 of [param item].
func _bin(item: DeliveryItem, at: Vector3, parent: Node3D) -> ItemBin:
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = item
	bin.stored = true
	bin.start_stock = 3
	bin.position = at
	parent.add_child(bin)
	return bin


## A loose [param item] far off.
func _item(item: DeliveryItem) -> Package:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	package.position = PARKED + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## A tap of the elf's Grab.
func _tap() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


## Holds the elf's Use for [param seconds].
func _work(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


func _ring() -> ProgressRing:
	return table.get_node(^"Ring") as ProgressRing


## How many "Needs wood!" are over the table.
func _popups() -> int:
	return table.get_children().filter(func(node: Node) -> bool:
			return node is Label3D and (node as Label3D).text == table.needs_wood_text).size()

extends GameTest
## Boxing up a pile by holding Use (ElfPack): on the table it takes
## seal_time, with full hands too. On a shelf or the ground nothing can be. Two elves take half as long. Letting go keeps
## the progress; lifting the pile or adding to it loses it. A finished job needs a new press,
## and a hit stops the work. The package pops up where the pile was, and a recipe's name over
## it. Use picks what's in front, then what's nearest: beside a fishing spot, facing the
## pile boxes it up and facing the water casts, and a tree nearer than a pile comes first. A
## pile that makes nothing shakes and stays.
##
## A bare world (no camera), an elf at the origin facing -Z and a second one across
## the box.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const AHEAD := Vector3(0, 0, -0.9)

var world: Node3D
var elf: Elf
var elf2: Elf


func run() -> void:
	await _at_the_table()
	await _not_on_a_shelf()
	await _full_hands()
	await _two_elves()
	await _keeps_and_loses()
	await _hit()
	await _recipe()
	await _useless()
	await _what_use_is_for()
	await _not_on_the_ground()


## The table: how long it takes, and what comes of it.
func _at_the_table() -> void:
	await _build()
	var slots := add_scene(TABLE_SCENE, AHEAD, world) as ItemSlots
	await wait_frames(1)
	var i := slots.nearest_free_slot(elf.global_position)
	put_on(slots, i, [LAMP])
	var box := slots.thing_at(i)
	await wait_frames(3)
	check("the pile is outlined for Use", elf.shown_use_target() == box, str(elf.shown_use_target()))
	# The box is taller than the pile's shape, and stands on the same spot.
	var foot := func() -> Vector3: return box.global_position + Vector3.DOWN * box.body_size().y * 0.5
	var at: Vector3 = foot.call()
	elf.touch_use = true
	await wait_seconds(slots.seal_time - 0.1)
	var ring := box.get_node_or_null(^"SealRing") as ProgressRing
	check("nearly done, still a pile, with a ring", box.is_pile() and box.seal_progress() > 0.8
			and ring != null and ring.visible and absf(ring.get_progress() - box.seal_progress()) < 0.001,
			"%.2f" % box.seal_progress())
	await until(box.is_sealed, 0.2)
	check("after %.1f s it's a package, where it was" % slots.seal_time, box.is_sealed()
			and box.item == LAMP and foot.call().is_equal_approx(at) and slots.thing_at(i) == box, "%s, was %s" % [foot.call(), at])
	check("it pops up", (box.get_node(^"Mesh") as Node3D).scale.x < 0.5)
	await wait_seconds(box.pop_time + 0.1)
	check("to its full size", (box.get_node(^"Mesh") as Node3D).scale.is_equal_approx(Vector3.ONE))
	check("the ring is gone, and nothing pops up for one item", ring != null and not ring.visible
			and _names().is_empty())
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	check("Grab lifts the package", elf.carried_package() == box and slots.thing_at(i) == null)


## A pile on a shelf is never boxed up: a press only shakes it.
func _not_on_a_shelf() -> void:
	await _build()
	var shelf := add_scene(COUNTER_SCENE, AHEAD, world) as ItemSlots
	await wait_frames(1)
	var i := shelf.nearest_free_slot(elf.global_position)
	put_on(shelf, i, [LAMP, BOWL])
	var pile := shelf.thing_at(i)
	await wait_frames(3)
	check("on a shelf: it would make something, but Use isn't for it", pile.can_seal() and elf.use_target() == null
			and elf.shown_use_target() == null, str(elf.use_target()))
	elf.touch_use = true
	await wait_frames(8)
	check("on a shelf: a press shakes it", pile.is_shaking())
	await wait_seconds(shelf.seal_time * 2.0)
	check("on a shelf: holding on never boxes it up", pile.is_pile() and pile.seal_progress() == 0.0)
	elf.touch_use = false


## With things in the arms it boxes up all the same, and holds on to them. Only a pile that
## makes something, and only in front: else Use throws.
func _full_hands() -> void:
	for packed: bool in [false, true]:
		var label := "packages" if packed else "items"
		for case: String in ["makes something", "makes nothing", "is behind"]:
			await _build()
			var table := add_scene(TABLE_SCENE, -AHEAD if case == "is behind" else AHEAD, world) as ItemSlots
			put_on(table, 0, [LAMP])
			if case == "makes nothing":
				put_on(table, 0, [LAMP])
			for n in 2:
				var thing := ItemBin.make_item(LAMP, table.package_scene, 0.0)
				thing.packed = packed
				world.add_child(thing)
				elf._pick_up(thing)
			await wait_frames(3)
			var pile := table.thing_at(0)
			var works := case == "makes something"
			check("%s, a pile that %s: what Use is for" % [label, case], elf.use_target() == (pile if works else null),
					str(elf.use_target()))
			await _use(table.seal_time + 0.1)
			check("%s, a pile that %s: %s" % [label, case, "boxed up, and nothing thrown" if works else "one is thrown"],
					pile.is_sealed() == works and elf.carried_packages().size() == (2 if works else 1),
					"%d held" % elf.carried_packages().size())
			check("%s, a pile that %s: it stays where it was" % [label, case], table.thing_at(0) == pile)


func _two_elves() -> void:
	await _build()
	var box := make_pile([LAMP], AHEAD, world)
	var time := (box.get_parent() as ItemSlots).seal_time
	await wait_frames(3)
	elf.touch_use = true
	elf2.touch_use = true
	var frames := 0
	while box.is_pile() and frames < time * FPS + 30:
		await wait_frames(1)
		frames += 1
	check("two elves take half as long", absf(frames / float(FPS) - time * 0.5) < 0.1,
			"%.2f s" % (frames / float(FPS)))


## Letting go keeps it. Lifting it, or putting something on it, loses it and ends the
## other elf's hold too.
func _keeps_and_loses() -> void:
	for how: String in ["lifting it", "putting a jar on it"]:
		await _build()
		var box := make_pile([LAMP], AHEAD, world)
		var slots := box.get_parent() as ItemSlots
		await wait_frames(3)
		await _use(slots.seal_time * 0.5)
		var kept := box.seal_progress()
		await wait_seconds(0.5)
		check("letting go keeps it", absf(kept - 0.5) < 0.06 and is_equal_approx(box.seal_progress(), kept),
				"%.2f, then %.2f" % [kept, box.seal_progress()])
		elf2.touch_use = true
		await wait_frames(6)
		check("setup: the other elf goes on with it", box.seal_progress() > kept and elf2.pack().target() == box)
		if how == "lifting it":
			elf.touch_grab = true
			await wait_frames(2)
			elf.touch_grab = false
			check("setup: it's lifted", elf.is_carrying() and slots.thing_at(0) == null)
			elf.touch_grab = false
			await wait_frames(2)
			check("%s ends the other elf's hold" % how, elf2.pack().target() == null)
			# On its slot again, as a new pile.
			slots.put_item(elf.give_up(elf.carried_package()), 0)
			box = slots.thing_at(0)
		else:
			put_on(slots, 0, [LAMP])
		await wait_frames(3)
		check("%s loses it, and the other elf's hold is over" % how, is_zero_approx(box.seal_progress())
				and elf2.pack().target() == null and box.is_pile())
		var ring := box.get_node_or_null(^"SealRing") as ProgressRing
		check("%s: no ring" % how, ring == null or not ring.visible)
	# Two piles in a row need two presses.
	await _build()
	var first := make_pile([LAMP], AHEAD, world)
	var second := make_pile([LAMP], AHEAD + Vector3(0.75, 0, 0.2), world)
	await wait_frames(3)
	elf.touch_use = true
	await wait_seconds(2.3)
	check("holding on after one doesn't start the next", int(first.is_sealed()) + int(second.is_sealed()) == 1
			and is_zero_approx(first.seal_progress() + second.seal_progress()))
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(0.3)
	check("a new press does", first.seal_progress() + second.seal_progress() > 0.05)


func _useless() -> void:
	await _build()
	var box := make_pile([BOWL, BOWL], AHEAD, world)
	await wait_frames(3)
	check("a pile that makes nothing isn't outlined for Use", elf.use_target() == null and elf.shown_use_target() == null)
	elf.touch_use = true
	await wait_frames(8)
	var holder := box.get_node(^"Mesh/Pile") as Node3D
	check("it shakes, and it's no swing", box.is_shaking() and absf(holder.rotation.z) > 0.001
			and is_zero_approx(elf._whack_cooldown_left))
	await wait_seconds(1.5)
	check("it stays a pile and stands straight again", box.is_pile() and box.count == 2 and not box.is_shaking()
			and is_zero_approx(holder.rotation.z) and is_zero_approx(box.seal_progress()))


## Items lying on the ground aren't boxed up, however long.
func _not_on_the_ground() -> void:
	await _build()
	var lying := Gathered.drop(world, LAMP, AHEAD + Vector3.UP * 0.3, AHEAD)
	await wait_seconds(0.3)
	check("setup: Grab is for the lamp on the ground", elf.shown_grab_target() == lying)
	check("Use isn't", elf.shown_use_target() == null)
	await _use(3.0)
	check("held there, it's still a loose lamp", is_instance_valid(lying) and lying.is_item())


func _hit() -> void:
	await _build()
	var box := make_pile([LAMP], AHEAD, world)
	await wait_frames(3)
	elf.touch_use = true
	await wait_seconds(0.5)
	check("setup: it's sealing", elf.pack().target() == box)
	elf.stop_work()
	var kept := box.seal_progress()
	await wait_seconds(0.5)
	check("a hit stops the work, and the box keeps it", elf.pack().target() == null and kept > 0.1
			and is_equal_approx(box.seal_progress(), kept), "%.2f, then %.2f" % [kept, box.seal_progress()])


func _recipe() -> void:
	await _build()
	var box := make_pile([LAMP, BOWL], AHEAD, world)
	await wait_frames(3)
	await _use(1.1)
	check("a lamp and a fishbowl seal into a Glowing Tank", box.is_sealed() and box.item.id == &"glowing_tank",
			str(box.item))
	check("and its name pops up", _names() == ["Glowing Tank!"], str(_names()))


func _what_use_is_for() -> void:
	# The water to the left, the pile to the right.
	for facing: String in ["the box", "the water"]:
		await _build()
		var spot := add_scene(SPOT_SCENE, Vector3(-1.0, 0, 0), world) as FishingSpot
		var box := make_pile([LAMP], Vector3(0.9, 0, 0), world)
		elf.rotation.y = PI * 0.5 if facing == "the water" else -PI * 0.5
		await wait_frames(3)
		elf.touch_use = true
		await wait_seconds(0.3)
		check("facing %s, Use is for it" % facing, (box.seal_progress() > 0.05) == (facing == "the box")
				and (spot.state() != FishingSpot.State.IDLE) == (facing == "the water"),
				"sealed %.2f, spot %s" % [box.seal_progress(), spot.state()])
	# Both in front: the nearer one.
	for nearer: String in ["the tree", "the box"]:
		await _build()
		var tree := add_scene(TREE_SCENE, Vector3(-0.25, 0, -1.0 if nearer == "the tree" else -1.3), world)
		var box := make_pile([LAMP], Vector3(0.3, 0, -1.3 if nearer == "the tree" else -0.8), world)
		await wait_frames(3)
		check("%s is nearer: Use is for it" % nearer, elf.use_target() == (tree if nearer == "the tree" else box),
				str(elf.use_target()))


## Every name popped up over a box.
func _names() -> Array:
	return world.find_children("*", "Label3D", true, false).map(func(node: Node) -> String: return (node as Label3D).text)


func _use(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


func _build() -> void:
	if world:
		world.free()
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = AHEAD * 2.0
	elf2.rotation.y = PI
	world.add_child(elf2)
	await wait_frames(2)

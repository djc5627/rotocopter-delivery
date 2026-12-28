extends GameTest
## Sealing an open box by holding Use (ElfPack): on the ground it takes
## field_seal_time, on a slot of the shelf or the table seal_time, and for no wood.
## Two elves take half as long. Letting go keeps the progress; picking the box up or
## changing what's in it loses it. A finished job needs a new press, and a hit
## stops the work. The package stays where the box was, and a recipe's name pops up.
## Use picks what's in front, then what's nearest: beside a fishing spot, facing the
## box seals and facing the water casts, and a tree nearer than a box comes first. A
## box that makes nothing shakes and stays open, and an empty one does nothing.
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
const JAR := preload("res://data/items/spore_jar.tres")
const AHEAD := Vector3(0, 0, -0.9)

var world: Node3D
var elf: Elf
var elf2: Elf


func run() -> void:
	await _each_place()
	await _two_elves()
	await _keeps_and_loses()
	await _hit()
	await _recipe()
	await _useless()
	await _what_use_is_for()
	await _lasts()


## The ground, the shelf and the table: how long each takes, and what comes of it.
func _each_place() -> void:
	for place: String in ["the ground", "the shelf", "the table"]:
		await _build()
		var box := make_open_box(LAMP, 1, AHEAD, world)
		var slots: ItemSlots = null
		if place != "the ground":
			slots = add_scene(COUNTER_SCENE if place == "the shelf" else TABLE_SCENE, AHEAD, world) as ItemSlots
			await wait_frames(1)
			slots.place(box, slots.nearest_free_slot(elf.global_position))
			check("setup: %s is quicker than the ground" % place, slots.seal_time < box.field_seal_time - 0.5)
		await wait_frames(3)
		var time := slots.seal_time if slots else box.field_seal_time
		check("%s: the box is outlined for Use" % place, elf.shown_use_target() == box, str(elf.shown_use_target()))
		var at := box.global_position
		elf.touch_use = true
		await wait_seconds(time - 0.1)
		var ring := box.get_node_or_null(^"SealRing") as ProgressRing
		check("%s: nearly done, still open, with a ring" % place, box.is_open_box() and box.seal_progress() > 0.8
				and ring != null and ring.visible and absf(ring.get_progress() - box.seal_progress()) < 0.001,
				"%.2f" % box.seal_progress())
		await wait_seconds(0.2)
		check("%s: after %.1f s it's a package, where it was" % [place, time], box.is_sealed() and box.item == LAMP
				and flat(box.global_position - at).length() < 0.05 and (slots == null or slots.things().has(box)))
		check("%s: the ring is gone, and nothing pops up for one item" % place, ring != null and not ring.visible
				and _names().is_empty())


func _two_elves() -> void:
	await _build()
	var box := make_open_box(LAMP, 1, AHEAD, world)
	await wait_frames(3)
	elf.touch_use = true
	elf2.touch_use = true
	var frames := 0
	while box.is_open_box() and frames < box.field_seal_time * FPS + 30:
		await wait_frames(1)
		frames += 1
	check("two elves take half as long", absf(frames / float(FPS) - box.field_seal_time * 0.5) < 0.1,
			"%.2f s" % (frames / float(FPS)))


## Letting go keeps it. Picking up, or putting something in, loses it and ends the
## other elf's hold too.
func _keeps_and_loses() -> void:
	for how: String in ["picking it up", "putting a jar in"]:
		await _build()
		var box := make_open_box(LAMP, 1, AHEAD, world)
		await wait_frames(3)
		await _use(box.field_seal_time * 0.5)
		var kept := box.seal_progress()
		await wait_seconds(0.5)
		check("letting go keeps it", absf(kept - 0.5) < 0.06 and is_equal_approx(box.seal_progress(), kept),
				"%.2f, then %.2f" % [kept, box.seal_progress()])
		elf2.touch_use = true
		await wait_frames(6)
		check("setup: the other elf goes on with it", box.seal_progress() > kept and elf2.pack().target() == box)
		if how == "picking it up":
			elf.touch_grab = true
			await wait_frames(2)
			elf.touch_grab = false
			check("setup: it's picked up", elf.carried_package() == box)
		else:
			box.take_in(LAMP)
		await wait_frames(3)
		check("%s loses it, and the other elf's hold is over" % how, is_zero_approx(box.seal_progress())
				and elf2.pack().target() == null and box.is_open_box())
		var ring := box.get_node(^"SealRing") as ProgressRing
		check("%s: the ring is gone" % how, not ring.visible)
	# Two boxes in a row need two presses.
	await _build()
	var first := make_open_box(LAMP, 1, AHEAD, world)
	var second := make_open_box(LAMP, 1, AHEAD + Vector3(0.75, 0, 0.2), world)
	await wait_frames(3)
	elf.touch_use = true
	await wait_seconds(first.field_seal_time * 2.0 + 0.3)
	check("holding on after one doesn't start the next", int(first.is_sealed()) + int(second.is_sealed()) == 1
			and is_zero_approx(first.seal_progress() + second.seal_progress()))
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(0.3)
	check("a new press does", first.seal_progress() + second.seal_progress() > 0.05)


func _hit() -> void:
	await _build()
	var box := make_open_box(LAMP, 1, AHEAD, world)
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
	var box := make_open_box(LAMP, 1, AHEAD, world)
	box.take_in(BOWL)
	await wait_frames(3)
	await _use(box.field_seal_time + 0.1)
	check("a lamp and a fishbowl seal into a Glowing Tank", box.is_sealed() and box.item.id == &"glowing_tank",
			str(box.item))
	check("and its name pops up", _names() == ["Glowing Tank!"], str(_names()))


func _useless() -> void:
	await _build()
	var box := make_open_box(LAMP, 1, AHEAD, world)
	box.take_in(JAR)
	await wait_frames(3)
	check("a box that makes nothing isn't outlined for Use", elf.use_target() == null and elf.shown_use_target() == null)
	elf.touch_use = true
	await wait_frames(8)
	check("it shakes, and it's no swing", box.is_shaking() and absf((box._open_box as Node3D).rotation.z) > 0.001
			and is_zero_approx(elf._whack_cooldown_left))
	await wait_seconds(box.field_seal_time)
	check("it stays open and stands straight again", box.is_open_box() and box.count == 2 and not box.is_shaking()
			and is_zero_approx((box._open_box as Node3D).rotation.z) and is_zero_approx(box.seal_progress()))
	await _build()
	var empty := make_open_box(null, 0, AHEAD, world)
	await wait_frames(3)
	await _use(0.05)
	check("an empty box doesn't shake", not empty.is_shaking() and empty.is_open_box())


func _what_use_is_for() -> void:
	# The water to the left, the box to the right.
	for facing: String in ["the box", "the water"]:
		await _build()
		var spot := add_scene(SPOT_SCENE, Vector3(-1.0, 0, 0), world) as FishingSpot
		var box := make_open_box(LAMP, 1, Vector3(0.9, 0, 0), world)
		elf.rotation.y = PI * 0.5 if facing == "the water" else -PI * 0.5
		await wait_frames(3)
		elf.touch_use = true
		await wait_seconds(0.3)
		check("facing %s, Use is for it" % facing, (box.seal_progress() > 0.05) == (facing == "the box")
				and (spot.phase() != FishingSpot.Phase.IDLE) == (facing == "the water"),
				"sealed %.2f, spot %s" % [box.seal_progress(), spot.phase()])
	# Both in front: the nearer one.
	for nearer: String in ["the tree", "the box"]:
		await _build()
		var tree := add_scene(TREE_SCENE, Vector3(-0.25, 0, -1.0 if nearer == "the tree" else -1.3), world)
		var box := make_open_box(LAMP, 1, Vector3(0.3, 0, -1.3 if nearer == "the tree" else -0.8), world)
		await wait_frames(3)
		check("%s is nearer: Use is for it" % nearer, elf.use_target() == (tree if nearer == "the tree" else box),
				str(elf.use_target()))


## A box made at a table and sealed out on the ground, after lying there longer than
## a package's lifetime, stays there for good.
func _lasts() -> void:
	await _build()
	var table := add_scene(TABLE_SCENE, Vector3(6, 0, 0), world) as PackingTable
	var bin := (load("res://entities/post_office/item_bin.tscn") as PackedScene).instantiate() as ItemBin
	bin.item = load("res://data/items/log.tres")
	bin.stored = true
	bin.start_stock = 1
	bin.position = Vector3(8, 0, 0)
	world.add_child(bin)
	await wait_frames(1)
	await wait_seconds(table.refill_time + 0.1)
	var box := table.current()
	check("setup: the table made a box", box != null and box.is_open_box())
	elf._pick_up(table.take(box))
	await _grab()
	var fresh := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	var wait := fresh.lifetime + 1.0
	fresh.free()
	await wait_seconds(wait)
	box.take_in(LAMP)
	await _use(box.field_seal_time + 0.1)
	check("setup: it's sealed on the ground", box.is_sealed() and box.loose_time() > 1.0)
	await wait_seconds(wait + 1.0)
	check("sealed out there, it doesn't age away", is_instance_valid(box) and box.is_sealed()
			and box.is_in_group(&"packages") and box.scale.is_equal_approx(Vector3.ONE))


func _grab() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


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

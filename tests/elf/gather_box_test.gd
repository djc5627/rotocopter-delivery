extends GameTest
## Where gathered things go (Gathered): into the best open box on the ground
## within box_catch_range of the elf, whether they're harvested, fished, chopped
## or whacked out of a beetle; else loose on the ground, clear of each other.
## The same item before an empty box, then the nearest; never a full or
## other-kind box, one in someone's arms, on a counter or on a table. What's
## thrown out of a beetle lands on the ground.
##
## A bare world: the elf at the origin facing -Z, with what it gathers from in
## front (the spore patch, its regrow out of the way and harvest_time
## shortened, unless a part puts something else there). The presses are touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const JAR := preload("res://data/items/spore_jar.tres")
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")

var world: Node3D
var elf: Elf
var patch: ItemBin


func run() -> void:
	await _fills_a_box()
	await _no_box()
	await _best_box()
	await _refused()
	await _in_arms()
	await _on_furniture()
	await _whacked()
	await _whacked_no_box()
	await _thrown_at()
	await _caught()
	await _chopped()
	await _by_a_creek()


## Three harvests with an empty box beside the elf. Each jar is counted at once
## while a copy arcs into the box.
func _fills_a_box() -> void:
	await _build()
	var box := make_open_box(null, 0, Vector3(0.9, 0, 0), world)
	await wait_frames(2)
	elf.touch_use = true
	await until(func() -> bool: return box.count > 0, 1.0)
	var copy := box.get_node_or_null("HoppingIn") as Node3D
	check("a harvested jar is counted at once, still in the air", box.count == 1 and copy != null
			and flat(copy.global_position - box.global_position).length() > 0.3, "%d in it" % box.count)
	var lifted := 0.0
	for i in ceili(box.hop_time * FPS):
		if is_instance_valid(copy):
			lifted = maxf(lifted, copy.global_position.y)
		await wait_frames(1)
	await wait_frames(3)
	check("it arcs in and is gone after hop_time", lifted > box.hop_height * 0.8 and not is_instance_valid(copy),
			"%.2f m high" % lifted)
	await wait_seconds(patch.harvest_time * 3.0)
	elf.touch_use = false
	check("three harvests fill the box", box.count == 3 and box.item == JAR and patch.stock() == 0,
			"%d in it, stock %d" % [box.count, patch.stock()])
	check("and none lie on the ground", _loose(JAR).is_empty(), "%d loose" % _loose(JAR).size())


## With only a box just out of range the jars land on the ground, clear of each
## other and of the mound, and the harvest goes on.
func _no_box() -> void:
	await _build()
	var far := make_open_box(null, 0, Vector3(elf.box_catch_range + 0.2, 0, 0), world)
	await _harvest(3)
	var jars := _loose(JAR)
	check("with no box in range each harvest leaves a loose jar", jars.size() == 3 and patch.stock() == 0,
			"%d loose, stock %d" % [jars.size(), patch.stock()])
	check("not in the box out of range", far.count == 0, "%d in it" % far.count)
	await wait_seconds(0.5)
	var closest := INF
	var to_mound := INF
	var to_elf := INF
	for i in jars.size():
		to_mound = minf(to_mound, flat(jars[i].global_position - patch.global_position).length())
		to_elf = minf(to_elf, flat(jars[i].global_position - elf.global_position).length())
		for k in i:
			closest = minf(closest, flat(jars[i].global_position - jars[k].global_position).length())
	check("they lie clear of each other and the mound", closest >= elf.set_down_spacing - 0.05 and to_mound > 0.6,
			"%.2f m apart, %.2f m from the patch" % [closest, to_mound])
	check("and not under the elf", to_elf > 0.5, "%.2f m from it" % to_elf)
	check("and never age away", jars.all(func(jar: Package) -> bool: return jar.lifetime == 0.0))
	far.global_position.x = elf.box_catch_range - 0.1
	patch.reset_stock()
	await _harvest(1)
	check("moved into range, that box gets the next", far.count == 1, "%d in it" % far.count)


## A box with a jar in it, farther off, beats a nearer empty one, whichever was
## there first; of two empty ones the nearer wins.
func _best_box() -> void:
	for same_first: bool in [true, false]:
		await _build()
		var same: Package
		var empty: Package
		if same_first:
			same = make_open_box(JAR, 1, Vector3(1.5, 0, 0), world)
		empty = make_open_box(null, 0, Vector3(-0.8, 0, 0), world)
		if not same_first:
			same = make_open_box(JAR, 1, Vector3(1.5, 0, 0), world)
		await _harvest(1)
		check("the same kind farther off beats a nearer empty box", same.count == 2 and empty.count == 0,
				"%d and %d" % [same.count, empty.count])
	await _build()
	var far := make_open_box(null, 0, Vector3(1.5, 0, 0), world)
	var near := make_open_box(null, 0, Vector3(-0.8, 0, 0), world)
	await _harvest(1)
	check("of two empty boxes the nearer wins", near.count == 1 and far.count == 0,
			"%d and %d" % [near.count, far.count])


## A full box of jars and a box of lamps both refuse a jar.
func _refused() -> void:
	await _build()
	var full := make_open_box(JAR, 3, Vector3(0.9, 0, 0), world)
	var lamps := make_open_box(LAMP, 1, Vector3(-0.9, 0, 0), world)
	await _harvest(1)
	check("a full box and a box of lamps refuse a jar, which lands on the ground", full.count == full.box_capacity
			and lamps.count == 1 and lamps.item == LAMP and _loose(JAR).size() == 1,
			"%d, %d, %d loose" % [full.count, lamps.count, _loose(JAR).size()])


## A box in another elf's arms gets nothing, and set down in the same place it
## gets the next jar.
func _in_arms() -> void:
	await _build()
	var other := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = Vector3(1.0, 0, 0)
	world.add_child(other)
	var box := make_open_box(null, 0, other.position, world)
	await wait_frames(2)
	other._pick_up(box)
	await _harvest(1)
	check("a box in another elf's arms gets nothing", box.count == 0 and _loose(JAR).size() == 1
			and flat(box.global_position - elf.global_position).length() <= elf.box_catch_range,
			"%d in it, %d loose" % [box.count, _loose(JAR).size()])
	other.touch_grab = true
	await wait_frames(2)
	other.touch_grab = false
	await _harvest(1)
	check("set down, it gets the next", not other.is_carrying() and box.count == 1, "%d in it" % box.count)


## A box in range on a counter or a table gets nothing.
func _on_furniture() -> void:
	await _build()
	var counter := add_scene(COUNTER_SCENE, Vector3(1.4, 0, 0.3), world) as PackageCounter
	var table := add_scene(TABLE_SCENE, Vector3(-1.4, 0, 0.3), world) as PackingTable
	var on_counter := make_open_box(null, 0, Vector3(5, 0, 5), world)
	var on_table := make_open_box(null, 0, Vector3(6, 0, 5), world)
	await wait_frames(2)
	counter.add_package_at(on_counter, 1)
	table.place(on_table)
	check("setup: both stand in range", [on_counter, on_table].all(func(box: Package) -> bool:
			return flat(box.global_position - elf.global_position).length() <= elf.box_catch_range)
			and table.current() == on_table)
	await _harvest(1)
	check("boxes on a counter and a table get nothing", on_counter.count == 0 and on_table.count == 0
			and _loose(JAR).size() == 1, "%d, %d, %d loose" % [on_counter.count, on_table.count, _loose(JAR).size()])


## A whacked beetle's lamp goes into the box near the elf, and lasts there. The
## box is measured from the elf: it's out of range of the beetle.
func _whacked() -> void:
	await _build(false)
	var pest := _add_pest(Vector3(0, 0, -1.2))
	var box := make_open_box(null, 0, Vector3(0, 0, elf.box_catch_range - 0.3), world)
	await wait_frames(2)
	await _tap()
	check("a whacked beetle's lamp goes in the box", pest.state() == Pest.State.DOWN and box.count == 1
			and box.item == LAMP and _loose(LAMP).is_empty()
			and flat(box.global_position - pest.global_position).length() > elf.box_catch_range,
			"%d in it, %d loose" % [box.count, _loose(LAMP).size()])
	await wait_seconds(pest.drop_lifetime + 0.5)
	check("and is still there after drop_lifetime", is_instance_valid(box) and box.count == 1)


## With no box it lies past the beetle, and goes after drop_lifetime.
func _whacked_no_box() -> void:
	await _build(false)
	var pest := _add_pest(Vector3(0, 0, -1.2))
	await wait_frames(2)
	var from := pest.global_position
	var lifetime := pest.drop_lifetime
	await _tap()
	var lamps := _loose(LAMP)
	check("with no box the lamp lands past the beetle", lamps.size() == 1
			and lamps[0].global_position.z < from.z - 0.5, "%d loose" % lamps.size())
	await wait_seconds(lifetime + 0.2)
	check("and is gone after drop_lifetime", _loose(LAMP).is_empty(), "%d loose" % _loose(LAMP).size())


## A package thrown at a beetle, with an empty box near the elf and the beetle.
func _thrown_at() -> void:
	await _build(false)
	var pest := _add_pest(Vector3(0, 0, -1.6))
	var box := make_open_box(null, 0, Vector3(1.0, 0, -1.0), world)
	elf._pick_up(add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package)
	await wait_frames(2)
	await _tap()
	await until(func() -> bool: return pest.state() == Pest.State.DOWN, 1.0)
	await wait_frames(2)
	check("a beetle knocked over by a throw drops its lamp on the ground", pest.state() == Pest.State.DOWN
			and _loose(LAMP).size() == 1 and box.count == 0
			and flat(box.global_position - elf.global_position).length() <= elf.box_catch_range,
			"state %d, %d loose, %d in the box" % [pest.state(), _loose(LAMP).size(), box.count])


func _caught() -> void:
	await _build(false)
	var spot := add_scene(SPOT_SCENE, Vector3(0, 0, -1.0), world) as FishingSpot
	spot.bite_min = 0.2
	spot.bite_max = 0.2
	var box := make_open_box(null, 0, Vector3(1.0, 0, 0), world)
	await wait_frames(2)
	elf.touch_use = true
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.WAITING, spot.cast_time + 0.5)
	elf.touch_use = false
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.BITE, 1.0)
	await _tap()
	check("a catch goes in the box", box.count == 1 and box.item == spot.item and _loose(spot.item).is_empty(),
			"%d in it, %d loose" % [box.count, _loose(spot.item).size()])


func _chopped() -> void:
	await _build(false)
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	var box := make_open_box(null, 0, Vector3(1.0, 0, 0), world)
	await wait_frames(2)
	for i in tree.hits_per_log:
		check("no log before whack %d" % (i + 1), box.count == 0)
		await _tap()
		await wait_seconds(elf.whack_cooldown)
		elf.global_position = Vector3.ZERO
	check("a chopped log goes in the box", box.count == 1 and box.item == LOG and _loose(LOG).is_empty(),
			"%d in it, %d loose" % [box.count, _loose(LOG).size()])


## Something that would land in a creek lands beside it.
func _by_a_creek() -> void:
	await _build(false)
	var creek := add_scene(CREEK_SCENE, Vector3(0, 0, -3), world) as Creek
	await wait_frames(2)
	var item := Gathered.drop(world, JAR, Vector3(0, 0.3, 0), creek.position)
	check("what would land in a creek lands beside it", creek.contains(creek.position)
			and not creek.contains(item.global_position), "at %s" % item.global_position)


## A fresh world with the elf, and the spore patch in front of it unless
## [param with_patch] is false.
func _build(with_patch := true) -> void:
	if is_instance_valid(world):
		world.free()
	# The first part needs the tree set up.
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	if with_patch:
		patch = add_scene(PATCH_SCENE, Vector3(0, 0, -1.1), world) as ItemBin
		patch.regrow_time = 100.0
		patch.harvest_time = 0.2
	await wait_frames(3)


## Holds Use until the patch is [param count] down.
func _harvest(count: int) -> void:
	await wait_frames(2)
	var wanted := patch.stock() - count
	elf.touch_use = true
	await until(func() -> bool: return patch.stock() <= wanted, patch.harvest_time * count + 0.5)
	elf.touch_use = false
	await wait_frames(2)
	check("setup: %d harvested" % count, patch.stock() == wanted, "stock %d" % patch.stock())


func _tap() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## A beetle with a lamp to drop, standing still at [param at] facing away from
## the elf, its drop_lifetime shortened.
func _add_pest(at: Vector3) -> Pest:
	var pest := (load(PEST_SCENE) as PackedScene).instantiate() as Pest
	pest.drop_item = LAMP
	pest.drop_lifetime = 1.0
	# It stays down, so where it is can be read.
	pest.fall_time = 5.0
	world.add_child(pest)
	pest.start(PackedVector3Array([at, at + Vector3(0, 0, -20)]), PackedVector3Array([at]), true)
	pest.patrol_speed = 0.0
	return pest


## The loose [param item]s on the ground.
func _loose(item: DeliveryItem) -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.is_item() and package.item == item \
				and package.loose_time() >= 0.0:
			found.append(package)
	return found

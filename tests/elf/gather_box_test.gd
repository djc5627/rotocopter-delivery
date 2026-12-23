extends GameTest
## Where gathered things go (Gathered): loose on the ground, clear of each other,
## and never into an open box, however near it is to the elf, to what it came from
## or to where it lands, nor one in someone's arms. That's so whether they're
## harvested, fished, chopped or whacked out of a beetle.
##
## A bare world: the elf at the origin facing -Z, with what it gathers from in
## front (the spore patch, its regrow out of the way and harvest_time
## shortened, unless a part puts something else there). The presses are touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const JAR := preload("res://data/items/spore_jar.tres")
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")

## Where the open boxes stand: by the elf, and by what it gathers from.
const BOXES: Array[Vector3] = [Vector3(0.9, 0, 0), Vector3(-1.2, 0, -1.4)]

var world: Node3D
var elf: Elf
var patch: ItemBin


func run() -> void:
	await _harvested(true)
	await _harvested(false)
	await _harvested_by_a_carrier()
	await _whacked()
	await _whacked_no_box()
	await _thrown_at()
	await _caught()
	await _chopped()
	await _by_a_creek()


## Three harvests, with open boxes about or none: the jars land on the ground, clear
## of each other and of the mound, and stay there. With room, not under the elf.
func _harvested(with_boxes: bool) -> void:
	await _build()
	var boxes: Array[Package] = []
	if with_boxes:
		boxes = _boxes()
	await _harvest(3)
	var jars := _loose(JAR)
	check("each harvest leaves a loose jar", jars.size() == 3 and patch.stock() == 0,
			"%d loose, stock %d" % [jars.size(), patch.stock()])
	await wait_seconds(0.5)
	if with_boxes:
		_check_empty("harvested", boxes)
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
	if not with_boxes:
		check("and not under the elf", to_elf > 0.5, "%.2f m from it" % to_elf)
	check("and never age away", jars.all(func(jar: Package) -> bool: return jar.lifetime == 0.0))


## Nor does one go in the box in another elf's arms.
func _harvested_by_a_carrier() -> void:
	await _build()
	var other := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	other.player_index = 2
	other.position = Vector3(1.0, 0, 0)
	world.add_child(other)
	var box := make_open_box(null, 0, other.position, world)
	await wait_frames(2)
	other._pick_up(box)
	await _harvest(1)
	await wait_seconds(0.5)
	var jars := _loose(JAR)
	check("a box in another elf's arms stays empty by a jar", box.count == 0 and jars.size() == 1
			and flat(jars[0].global_position - box.global_position).length() < 1.5, "%d in it" % box.count)


## A whacked beetle's lamp.
func _whacked() -> void:
	await _build(false)
	var pest := _add_pest(Vector3(0, 0, -1.2))
	var boxes := _boxes()
	await wait_frames(2)
	await _tap()
	check("a whacked beetle's lamp lands on the ground", pest.state() == Pest.State.DOWN and _loose(LAMP).size() == 1,
			"%d loose" % _loose(LAMP).size())
	await wait_seconds(0.5)
	_check_empty("whacked out of a beetle", boxes)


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


## A package thrown at a beetle, with open boxes about.
func _thrown_at() -> void:
	await _build(false)
	var pest := _add_pest(Vector3(0, 0, -1.6))
	var boxes := _boxes()
	elf._pick_up(add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package)
	await wait_frames(2)
	await _tap()
	await until(func() -> bool: return pest.state() == Pest.State.DOWN, 1.0)
	await wait_frames(2)
	check("a beetle knocked over by a throw drops its lamp on the ground", pest.state() == Pest.State.DOWN
			and _loose(LAMP).size() == 1, "state %d, %d loose" % [pest.state(), _loose(LAMP).size()])
	_check_empty("thrown out of a beetle", boxes)


func _caught() -> void:
	await _build(false)
	var spot := add_scene(SPOT_SCENE, Vector3(0, 0, -1.0), world) as FishingSpot
	spot.bite_min = 0.2
	spot.bite_max = 0.2
	var boxes := _boxes()
	await wait_frames(2)
	elf.touch_use = true
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.WAITING, spot.cast_time + 0.5)
	elf.touch_use = false
	await until(func() -> bool: return spot.phase() == FishingSpot.Phase.BITE, 1.0)
	await _tap()
	check("a catch lands on the bank", _loose(spot.item).size() == 1, "%d loose" % _loose(spot.item).size())
	await wait_seconds(0.5)
	_check_empty("caught", boxes)


func _chopped() -> void:
	await _build(false)
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.1), world) as ChoppableTree
	var boxes := _boxes()
	# And one where the log would land.
	boxes.append(make_open_box(null, 0, tree.position + Vector3.FORWARD * tree.log_toss, world))
	await wait_frames(2)
	for i in tree.hits_per_log:
		check("no log before whack %d" % (i + 1), _loose(LOG).is_empty())
		await _tap()
		await wait_seconds(elf.whack_cooldown)
		elf.global_position = Vector3.ZERO
	var logs := _loose(LOG)
	check("a chopped log lands on the ground, clear of the box there", logs.size() == 1
			and flat(logs[0].global_position - boxes.back().global_position).length() > Gathered.SPACING - 0.05,
			"%d loose" % logs.size())
	await wait_seconds(0.5)
	_check_empty("chopped", boxes)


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
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	pest.drop_item = LAMP
	pest.drop_lifetime = 1.0
	# It stays down, so where it is can be read.
	pest.fall_time = 5.0
	world.add_child(pest)
	pest.start(PackedVector3Array([at, at + Vector3(0, 0, -20)]), PackedVector3Array([at]), true)
	pest.patrol_speed = 0.0
	return pest


## An empty open box at each of BOXES.
func _boxes() -> Array[Package]:
	var made: Array[Package] = []
	for at in BOXES:
		made.append(make_open_box(null, 0, at, world))
	return made


func _check_empty(what: String, boxes: Array[Package]) -> void:
	var counts := boxes.map(func(box: Package) -> int: return box.count)
	check("%s, nothing goes in a box nearby" % what, counts.all(func(count: int) -> bool: return count == 0)
			and boxes.all(func(box: Package) -> bool: return box.can_take_in(LAMP)), str(counts))


## The loose [param item]s on the ground.
func _loose(item: DeliveryItem) -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.is_item() and package.item == item \
				and package.loose_time() >= 0.0:
			found.append(package)
	return found

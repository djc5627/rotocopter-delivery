extends GameTest
## Harvesting the spore patch (ItemBin.harvest, ElfGather): holding Use at
## the patch gathers one spore per harvest_time, again and again while held
## (onto the ground here, with no box about: see gather_box_test.gd); letting go
## loses the progress; it stops at an empty patch or out of reach; a tap never takes a spore into the hands; a beetle in whack reach is
## whacked instead of starting a harvest; Use's marker is on the patch
## while it can be harvested, and off once it's empty.
##
## A bare world (no camera): the elf faces -Z with the real spore patch scene
## 1 m in front (inside pickup_range, clear of its mound). The patch's regrow
## is pushed out of the way and its harvest_time shortened (and read back) to
## keep the test quick.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const SPORE_JAR := "res://data/items/spore_jar.tres"

var world: Node3D
var elf: Elf
var patch: ItemBin
var jar: DeliveryItem
## Where the elf stands for every check.
var spot := Vector3.ZERO


func run() -> void:
	jar = load(SPORE_JAR) as DeliveryItem
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, spot, world) as Elf
	patch = add_scene(PATCH_SCENE, spot + Vector3(0, 0, -1.0), world) as ItemBin
	await wait_frames(3)
	check("the spore patch scene harvests", patch.harvest, "harvest %s" % patch.harvest)
	check("the elf has a Gather child", elf.gather() != null)
	if not patch.harvest or elf.gather() == null:
		return
	patch.regrow_time = 100.0
	patch.harvest_time = 0.4
	check("setup: the patch holds spore jars, full", patch.item == jar and patch.stock() == patch.max_stock
			and patch.max_stock >= 3, "stock %d of %d" % [patch.stock(), patch.max_stock])

	await _marker()
	await _tap()
	await _hold()
	await _let_go()
	await _until_empty()
	await _out_of_reach()
	await _beetle_first()


## The marker is on the patch while the elf can harvest it.
func _marker() -> void:
	await _reset()
	check("Use's marker is on the patch", elf.shown_use_target() == patch,
			"marker over %s" % elf.shown_use_target())


## A tap (press and release) at the patch puts nothing in the hands or on the ground.
func _tap() -> void:
	await _reset()
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_seconds(patch.harvest_time * 1.5)
	check("a tap puts nothing in the hands", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("nor on the ground, and the patch keeps its stock", _jars() == 0
			and patch.stock() == patch.max_stock, "%d jars, stock %d" % [_jars(), patch.stock()])


## Holding for 2.5 harvest_times gathers 2 spores and leaves the patch 2 down,
## with the ring filling over the patch meanwhile and hidden after.
func _hold() -> void:
	await _reset()
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.5)
	var ring := patch.harvest_ring()
	check("the ring fills over the patch while held", ring.visible and absf(ring.get_progress() - 0.5) < 0.1,
			"visible %s, progress %.2f" % [ring.visible, ring.get_progress()])
	await wait_seconds(patch.harvest_time * 2.0)
	Input.action_release("p1_use")
	await wait_frames(2)
	check("2.5 harvest_times of holding gather 2 spores", _jars() == 2, "%d jars" % _jars())
	check("and the patch is 2 down", patch.stock() == patch.max_stock - 2, "stock %d" % patch.stock())
	check("its hands stay empty", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the ring hides on letting go", not ring.visible, "progress %.2f" % ring.get_progress())


## Let go at half a harvest_time and hold again: nothing at 0.9 of a
## harvest_time into the second hold (progress isn't kept), one spore after it.
func _let_go() -> void:
	await _reset()
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.5)
	Input.action_release("p1_use")
	await wait_frames(2)
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.9)
	check("letting go loses the progress: nothing at 0.9 into the second hold", _jars() == 0,
			"%d jars" % _jars())
	await wait_seconds(patch.harvest_time * 0.3)
	Input.action_release("p1_use")
	await wait_frames(2)
	check("a full harvest_time into the second hold gathers one", _jars() == 1,
			"%d jars" % _jars())


## A long hold with no box empties the patch and then stops, the jars on the
## ground, whatever else the elf has gathered: nothing it carries fills up.
func _until_empty() -> void:
	await _reset()
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * (patch.max_stock + 0.5))
	check("the harvest goes on until the patch is empty", patch.stock() == 0 and _jars() == patch.max_stock,
			"%d jars, stock %d" % [_jars(), patch.stock()])
	check("and stops there", elf.gather().harvest_bin() == null and elf.shown_use_target() != patch)
	Input.action_release("p1_use")
	await wait_frames(2)


## Walking out of reach mid-hold stops it, and coming back still holding
## doesn't start it again (a new press is needed).
func _out_of_reach() -> void:
	await _reset()
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 0.5)
	elf.global_position = spot + Vector3(0, 0, elf.pickup_range * 2.0)
	await wait_seconds(patch.harvest_time)
	elf.global_position = spot
	await wait_seconds(patch.harvest_time * 1.2)
	Input.action_release("p1_use")
	await wait_frames(2)
	check("leaving reach stops the harvest", _jars() == 0 and patch.stock() == patch.max_stock,
			"%d jars, stock %d" % [_jars(), patch.stock()])


## A beetle in whack reach in front: the press whacks it, and holding on
## starts no harvest.
func _beetle_first() -> void:
	await _reset()
	var at := spot + Vector3(0.4, 0, -elf.whack_range * 0.5)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	pest.drop_item = null
	world.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = at
	var knocks := [0]
	pest.knocked_down.connect(func(_p: Vector3, _t: bool) -> void: knocks[0] += 1)
	await wait_frames(1)
	check("setup: the press would whack the beetle", elf.use_target() == pest,
			"target %s" % elf.use_target())
	Input.action_press("p1_use")
	await wait_seconds(patch.harvest_time * 1.5)
	Input.action_release("p1_use")
	await wait_frames(2)
	check("the press whacks the beetle", knocks[0] == 1, "%d knocks" % knocks[0])
	check("and starts no harvest", _jars() == 0 and patch.stock() == patch.max_stock,
			"%d jars, stock %d" % [_jars(), patch.stock()])
	pest.queue_free()


## Empty hands, nothing lying about, a full patch, the elf on its spot facing it, the
## button up.
func _reset() -> void:
	Input.action_release("p1_use")
	await wait_frames(2)
	for package in get_nodes_in_group(&"packages"):
		package.free()
	patch.reset_stock()
	elf.global_position = spot
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(3)


## How many spore jars there are, all of them loose.
func _jars() -> int:
	return get_nodes_in_group(&"packages").filter(func(package: Package) -> bool:
			return package.is_item() and package.item == jar and package.loose_time() >= 0.0).size()

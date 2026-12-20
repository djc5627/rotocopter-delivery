extends GameTest
## Harvesting the spore patch (ItemBin.harvest, ElfGather): holding the action
## button at the patch bags one spore per harvest_time, again and again while
## held; letting go loses the progress; it stops at a full bag or out of
## reach; a tap never takes a spore into the hands; a beetle in whack reach is
## whacked instead of starting a harvest; the target marker is on the patch
## while it can be harvested, and off with a full bag.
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
var bag: ElfBag
var patch: ItemBin
var jar: DeliveryItem
## Where the elf stands for every check.
var spot := Vector3.ZERO


func run() -> void:
	jar = load(SPORE_JAR) as DeliveryItem
	await wait_frames(1)
	world = make_world()
	elf = add_scene(ELF_SCENE, spot, world) as Elf
	bag = elf.bag()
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
	await _full_bag()
	await _stops_when_full()
	await _out_of_reach()
	await _beetle_first()


## The marker is on the patch while the elf can harvest it.
func _marker() -> void:
	await _reset()
	check("the target marker is on the patch", elf.target_marker_target() == patch,
			"marker over %s" % elf.target_marker_target())


## A tap (press and release) at the patch puts nothing in the hands or the bag.
func _tap() -> void:
	await _reset()
	Input.action_press("p1_act")
	await wait_frames(2)
	Input.action_release("p1_act")
	await wait_seconds(patch.harvest_time * 1.5)
	check("a tap puts nothing in the hands", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("nor in the bag, and the patch keeps its stock", bag.items().is_empty()
			and patch.stock() == patch.max_stock, "bag %d, stock %d" % [bag.items().size(), patch.stock()])


## Holding for 2.5 harvest_times bags 2 spores and leaves the patch 2 down,
## with the ring filling over the patch meanwhile and hidden after.
func _hold() -> void:
	await _reset()
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 0.5)
	var ring := patch.harvest_ring()
	check("the ring fills over the patch while held", ring.visible and absf(ring.get_progress() - 0.5) < 0.1,
			"visible %s, progress %.2f" % [ring.visible, ring.get_progress()])
	await wait_seconds(patch.harvest_time * 2.0)
	Input.action_release("p1_act")
	await wait_frames(2)
	check("2.5 harvest_times of holding bag 2 spores", bag.items().size() == 2 and bag.items().count(jar) == 2,
			"bag %s" % [bag.items()])
	check("and the patch is 2 down", patch.stock() == patch.max_stock - 2, "stock %d" % patch.stock())
	check("its hands stay empty", not elf.is_carrying(), "carrying %s" % elf.carried_package())
	check("the ring hides on letting go", not ring.visible, "progress %.2f" % ring.get_progress())


## Let go at half a harvest_time and hold again: nothing at 0.9 of a
## harvest_time into the second hold (progress isn't kept), one spore after it.
func _let_go() -> void:
	await _reset()
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 0.5)
	Input.action_release("p1_act")
	await wait_frames(2)
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 0.9)
	check("letting go loses the progress: nothing at 0.9 into the second hold", bag.items().is_empty(),
			"bag %d" % bag.items().size())
	await wait_seconds(patch.harvest_time * 0.3)
	Input.action_release("p1_act")
	await wait_frames(2)
	check("a full harvest_time into the second hold bags one", bag.items().size() == 1,
			"bag %d" % bag.items().size())


## With a full bag the marker is off the patch and holding takes nothing.
func _full_bag() -> void:
	await _reset()
	for i in elf.bag_size:
		bag.add(jar)
	await wait_frames(2)
	check("with a full bag the marker is off the patch", elf.target_marker_target() != patch,
			"marker over %s" % elf.target_marker_target())
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 1.5)
	Input.action_release("p1_act")
	await wait_frames(2)
	check("with a full bag holding takes nothing", patch.stock() == patch.max_stock
			and bag.items().size() == elf.bag_size and not elf.is_carrying(),
			"stock %d, bag %d, carrying %s" % [patch.stock(), bag.items().size(), elf.carried_package()])


## One slot free: a long hold bags one and stops there (the patch keeps the rest).
func _stops_when_full() -> void:
	await _reset()
	for i in elf.bag_size - 1:
		bag.add(jar)
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 2.5)
	check("the harvest stops once the bag is full", bag.items().size() == elf.bag_size
			and patch.stock() == patch.max_stock - 1 and elf.gather().harvest_bin() == null,
			"bag %d, stock %d" % [bag.items().size(), patch.stock()])
	Input.action_release("p1_act")
	await wait_frames(2)


## Walking out of reach mid-hold stops it, and coming back still holding
## doesn't start it again (a new press is needed).
func _out_of_reach() -> void:
	await _reset()
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 0.5)
	elf.global_position = spot + Vector3(0, 0, elf.pickup_range * 2.0)
	await wait_seconds(patch.harvest_time)
	elf.global_position = spot
	await wait_seconds(patch.harvest_time * 1.2)
	Input.action_release("p1_act")
	await wait_frames(2)
	check("leaving reach stops the harvest", bag.items().is_empty() and patch.stock() == patch.max_stock,
			"bag %d, stock %d" % [bag.items().size(), patch.stock()])


## A beetle in whack reach in front: the press whacks it, and holding on
## starts no harvest.
func _beetle_first() -> void:
	await _reset()
	var at := spot + Vector3(0.4, 0, -elf.whack_range * 0.5)
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	pest.drop_item = null
	world.add_child(pest)
	pest.start(PackedVector3Array([at]), PackedVector3Array())
	await wait_frames(2)
	pest.global_position = at
	var knocks := [0]
	pest.knocked_down.connect(func(_p: Vector3, _t: bool) -> void: knocks[0] += 1)
	await wait_frames(1)
	check("setup: the press would whack the beetle", elf.action_target() == pest,
			"target %s" % elf.action_target())
	Input.action_press("p1_act")
	await wait_seconds(patch.harvest_time * 1.5)
	Input.action_release("p1_act")
	await wait_frames(2)
	check("the press whacks the beetle", knocks[0] == 1, "%d knocks" % knocks[0])
	check("and starts no harvest", bag.items().is_empty() and patch.stock() == patch.max_stock,
			"bag %d, stock %d" % [bag.items().size(), patch.stock()])
	pest.queue_free()


## Empty bag and hands, a full patch, the elf on its spot facing it, the
## button up.
func _reset() -> void:
	Input.action_release("p1_act")
	await wait_frames(2)
	bag.clear()
	patch.reset_stock()
	elf.global_position = spot
	elf.rotation.y = 0.0
	elf.velocity = Vector3.ZERO
	await wait_frames(3)

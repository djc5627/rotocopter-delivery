extends GameTest
## The pond and the ground patch: an elf walking at the pond stops at its
## bank; contains() follows the radius; a box thrown into it goes back to the
## counter (or vanishes with none) and an unpacked item vanishes; a package
## over it isn't drained until it comes down, nor one in an elf's arms; where a
## creek's drain runs into it a box is returned only once, with the counter
## free or full; a fishing spot on its bank still fishes; an elf crosses a
## ground patch at full speed.
## Each part builds its own world, with the pond at the origin. With no
## camera, touch_move (0, -1) walks an elf along -Z.

const POND_SCENE := "res://world/neighbourhood/pond.tscn"
const PATCH_SCENE := "res://world/neighbourhood/ground_patch.tscn"
const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const SPOT_SCENE := "res://world/props/fishing_spot/fishing_spot.tscn"
const LAMP := "res://data/items/lamp.tres"
const ELF_RADIUS := 0.32  # the elf's capsule (elf.tscn)
const COUNTER_AT := Vector3(0, 0, 12)

var world: Node3D
var pond: Pond


func run() -> void:
	await _contains()
	await _stops_an_elf()
	await _thrown_in()
	await _no_counter()
	await _not_in_mid_air()
	await _not_in_arms()
	await _creek_runs_in(false)
	await _creek_runs_in(true)
	await _fishing()
	await _ground_patch()


func _contains() -> void:
	await _build_world()
	pond.position = Vector3(3, 0, -2)
	var centre := pond.global_position
	check("the pond is in group ponds, on the fences layer only", pond.is_in_group(&"ponds")
			and pond.collision_layer == Pond.FENCE_LAYER and pond.collision_mask == 0,
			"layer %d, mask %d" % [pond.collision_layer, pond.collision_mask])
	check("contains is true at the centre and just inside the radius", pond.contains(centre)
			and pond.contains(centre + Vector3.RIGHT * (pond.radius - 0.05))
			and pond.contains(centre + Vector3.BACK * (pond.radius - 0.05)))
	var outside := centre + Vector3.RIGHT * (pond.radius + 0.05)
	var corner := centre + Vector3(1, 0, 1) * pond.radius * 0.9
	check("and false just outside, and at a square's corner", not pond.contains(outside)
			and not pond.contains(corner))
	check("a margin widens it", pond.contains(outside, 0.1))
	pond.radius += 1.0
	await wait_frames(2)
	var bank := (pond.get_child(1, true) as CollisionShape3D).shape as CylinderShape3D
	check("a new radius rebuilds the bank", is_equal_approx(bank.radius, pond.radius) and pond.contains(outside),
			"bank %.2f, radius %.2f" % [bank.radius, pond.radius])


func _stops_an_elf() -> void:
	await _build_world()
	var elf := add_scene(ELF_SCENE, Vector3(0, 0, pond.radius + 1.5), world) as Elf
	await wait_frames(3)
	elf.touch_move = Vector2(0, -1)
	var went_in := false
	var nearest := INF
	# Long enough to walk right across.
	for i in ceili((pond.radius * 2.0 + 3.0) / elf.walk_speed * FPS):
		await wait_frames(1)
		went_in = went_in or pond.contains(elf.global_position)
		nearest = minf(nearest, flat(elf.global_position - pond.global_position).length())
	elf.touch_move = Vector2.ZERO
	check("an elf walking at the pond never gets in", not went_in, "%.2f m from the centre" % nearest)
	check("it gets right up to the bank", absf(nearest - (pond.radius + ELF_RADIUS)) < 0.1,
			"%.2f m from the centre, expected about %.2f" % [nearest, pond.radius + ELF_RADIUS])


## A box thrown in is back on the counter; an unpacked item thrown in, and one
## dropped in, vanish.
func _thrown_in() -> void:
	await _build_world()
	var counter := add_scene(COUNTER_SCENE, COUNTER_AT, world) as PackageCounter
	await wait_frames(3)
	var from := Vector3(-pond.radius - 2.0, 1.0, 0)
	var box := launch_package_at(Vector3.ZERO, from, 45.0, world)
	box.item = load(LAMP) as DeliveryItem
	box.lifetime = 0.0
	var landed_in := [false]
	box.landed.connect(func(point: Vector3, _collider: Object) -> void: landed_in[0] = pond.contains(point))
	await until(func() -> bool: return not box.is_flying(), 3.0)
	check("setup: the box flies over the bank and lands in the water", landed_in[0])
	await wait_frames(5)
	check("a box thrown in is back on the counter, in one slot", is_instance_valid(box)
			and counter.packages().count(box) == 1, "slots %s" % [counter.packages()])

	var thrown := launch_package_at(Vector3.ZERO, from, 45.0, world)
	thrown.item = load(LAMP) as DeliveryItem
	thrown.packed = false
	thrown.lifetime = 0.0
	var dropped := _add_loose(Vector3(1, 1, 0))
	dropped.packed = false
	# In an array: a lambda can't capture a package that gets freed.
	var items := [thrown, dropped]
	await until(func() -> bool: return not _live(items[0]) and not _live(items[1]), 3.0)
	check("an unpacked item thrown in vanishes", not _live(thrown))
	check("and one dropped in", not _live(dropped))
	check("and neither goes on the counter", counter.packages().count(null) == counter.slot_count - 1,
			"slots %s" % [counter.packages()])


func _no_counter() -> void:
	await _build_world()
	var box := _add_loose(Vector3(0, 0.3, 0))
	var beside := _add_loose(Vector3(pond.radius + 0.6, 0.3, 0))
	await wait_seconds(0.5)
	check("with no counter a box in the pond vanishes", not _live(box))
	check("one on the ground beside it stays", _live(beside))


## A box thrown over the pond isn't drained on the way, nor is one loose in
## the air above it until it comes down.
func _not_in_mid_air() -> void:
	await _build_world()
	var counter := add_scene(COUNTER_SCENE, COUNTER_AT, world) as PackageCounter
	await wait_frames(3)
	var over := launch_package_at(Vector3(pond.radius + 2.0, 0, 0), Vector3(-pond.radius - 1.0, 1.0, 0), 45.0, world)
	over.lifetime = 0.0
	var crossed := [false]
	await until(func() -> bool:
		crossed[0] = crossed[0] or (over.is_flying() and pond.contains(over.global_position))
		return not over.is_flying(), 3.0)
	await wait_seconds(0.5)
	check("a box thrown across the pond lands past it, not drained", crossed[0] and _live(over)
			and not pond.contains(over.global_position), "crossed %s, on the counter %s"
			% [crossed[0], counter.packages().has(over)])

	var falling := _add_loose(Vector3(0, 3, 0))
	await wait_seconds(0.3)
	check("a loose box in the air over the pond isn't drained", _live(falling) and falling.loose_time() > 0.0
			and pond.contains(falling.global_position) and falling.global_position.y > Pond.TOUCH_HEIGHT,
			"at %s" % falling.global_position)
	await wait_seconds(1.0)
	check("once it's down it's on the counter", counter.packages().count(falling) == 1,
			"slots %s" % [counter.packages()])


## A box an elf carries isn't drained, even low over the water. The pond's
## bank is off, so the elf can stand in the middle of it.
func _not_in_arms() -> void:
	await _build_world()
	pond.collision_layer = 0
	var elf := add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	var held := add_scene(PACKAGE_SCENE, Vector3(6, 0.3, 6), world) as Package
	held.lifetime = 0.0
	await wait_frames(3)
	elf._pick_up(held)
	# Low enough that only being carried saves it.
	pond.position.y = held.global_position.y
	check("setup: the carried box is low over the water", pond.contains(held.global_position)
			and held.global_position.y - pond.global_position.y <= Pond.TOUCH_HEIGHT)
	await wait_seconds(0.5)
	check("a box in an elf's arms isn't drained", elf.carried_package() == held and _live(held),
			"carrying %s" % elf.carried_package())


## A creek's drain end inside the pond: a box both would take is returned only
## once, to a slot, or loose in front of a [param full] counter, where it stays.
func _creek_runs_in(full: bool) -> void:
	await _build_world()
	var label := "full counter" if full else "free counter"
	var creek := (load(CREEK_SCENE) as PackedScene).instantiate() as Creek
	creek.drain = true
	# Flows along -Z, its end just inside the pond's edge.
	creek.position = Vector3(0, 0, pond.radius - Creek.DRAIN_RANGE + creek.length * 0.5)
	world.add_child(creek)
	var counter := add_scene(COUNTER_SCENE, COUNTER_AT, world) as PackageCounter
	await wait_frames(3)
	if full:
		for i in counter.slot_count:
			counter.add_package((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
	var before := counter.packages()
	var at := Vector3(0, 0.3, pond.radius - 0.1)
	check("%s: setup: the spot is in the pond and at the creek's drain" % label, pond.contains(at)
			and creek.at_end(at) and counter.has_room() != full)
	var box := _add_loose(at)
	await wait_seconds(1.0)
	if full:
		check("%s: the box lies loose in front of it" % label, _live(box)
				and flat(box.global_position - counter.drop_position()).length() < 0.5
				and counter.packages() == before, "at %s" % box.global_position)
	else:
		check("%s: the box takes one slot" % label, counter.packages().count(box) == 1
				and counter.packages().count(null) == counter.slot_count - 1 and not _live(box),
				"slots %s" % [counter.packages()])


## A spot on the bank, its bobber over the water: cast, wait, catch.
func _fishing() -> void:
	await _build_world()
	var spot := add_scene(SPOT_SCENE, Vector3(0, 0, pond.radius + 0.5), world) as FishingSpot
	spot.bite_min = 1.0
	spot.bite_max = 1.0
	var elf := add_scene(ELF_SCENE, spot.position + Vector3(0, 0, 0.8), world) as Elf
	await wait_frames(3)
	check("setup: the bobber is over the water, the spot on the bank", pond.contains(spot.bobber().global_position)
			and not pond.contains(spot.global_position))
	Input.action_press("p1_use")
	await wait_seconds(spot.cast_time)
	await wait_frames(3)
	Input.action_release("p1_use")
	check("the elf casts into the pond", spot.phase() == FishingSpot.Phase.WAITING, "phase %d" % spot.phase())
	await wait_seconds(spot.bite_min + spot.bite_window * 0.5)
	Input.action_press("p1_use")
	await wait_frames(3)
	Input.action_release("p1_use")
	# Long enough for the pond to drain it if it had come down in the water.
	await wait_seconds(0.5)
	var caught := get_nodes_in_group(&"packages").filter(func(package: Package) -> bool:
			return package.item == spot.item and package.loose_time() > 0.0)
	check("and the catch lies on the bank", caught.size() == 1
			and not pond.contains((caught[0] as Package).global_position), "%d caught" % caught.size())
	var dropped := Gathered.drop(world, spot.item, spot.global_position,
			pond.global_position + Vector3(0, 0, pond.radius - 0.3))
	check("what would land in the water lands on the bank", not pond.contains(dropped.global_position),
			"at %s" % dropped.global_position)


func _ground_patch() -> void:
	await _build_world()
	pond.free()
	var patch := add_scene(PATCH_SCENE, Vector3.ZERO, world) as GroundPatch
	patch.size = Vector2(5, 7)
	var plane := patch.mesh as PlaneMesh
	check("a ground patch is a plane of its size and colour, with no collision", plane != null
			and plane.size.is_equal_approx(patch.size)
			and (plane.material as StandardMaterial3D).albedo_color == patch.color
			and patch.find_children("*", "CollisionObject3D", true, false).is_empty())
	var elf := add_scene(ELF_SCENE, Vector3(0, 0, patch.size.y * 0.5 + 1.0), world) as Elf
	await wait_frames(3)
	elf.touch_move = Vector2(0, -1)
	var edge := patch.size.y * 0.5
	await until(func() -> bool: return elf.global_position.z < edge, 3.0)
	var slowest := INF
	var last := elf.global_position
	var crossed := false
	for i in ceili(patch.size.y / elf.walk_speed * FPS) + 30:
		await physics_frame
		slowest = minf(slowest, (last.z - elf.global_position.z) * FPS)
		last = elf.global_position
		if elf.global_position.z < -edge:
			crossed = true
			break
	elf.touch_move = Vector2.ZERO
	check("an elf walks across it at full speed", crossed and slowest > elf.walk_speed * 0.95,
			"crossed %s, slowest %.2f m/s of %.2f" % [crossed, slowest, elf.walk_speed])


## True while [param p] exists and is still a loose package (not vanishing).
func _live(p: Variant) -> bool:
	return is_instance_valid(p) and p.is_in_group(&"packages")


## A fresh floor with a pond at the origin.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = make_world()
	pond = add_scene(POND_SCENE, Vector3.ZERO, world) as Pond
	await wait_frames(2)


## A packed lamp (no lifetime) let go at [param at].
func _add_loose(at: Vector3) -> Package:
	var package := add_scene(PACKAGE_SCENE, at, world) as Package
	package.item = load(LAMP) as DeliveryItem
	package.lifetime = 0.0
	package.release()
	return package

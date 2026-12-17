extends GameTest
## Creek and bridge: the water pushes elves along its flow on top of their
## walking (faster with it, slower against, drifting when standing), and the
## push never builds up in their velocity; an elf on a bridge doesn't drift;
## loose packages drift (under a bridge too), flying and carried ones don't;
## overlapping pieces push at push_speed, not double; the board thief wading
## across is carried downstream; a drain piece's end sends a loose box back to
## a counter slot and makes a loose unpacked item vanish (with no counter, a
## package's order goes back to the shelf), while a plain piece's end leaves it
## be.
## Each part builds its own world at the origin: a flat floor and the pieces
## it needs. With no camera, an elf's "up" input walks it along -Z, and an
## unrotated creek flows along -Z too.

const CREEK_SCENE := "res://world/neighbourhood/creek.tscn"
const BRIDGE_SCENE := "res://world/neighbourhood/bridge.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const SHELF_SCENE := "res://entities/package_shelf/package_shelf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const LAMP := "res://data/items/lamp.tres"

var world: Node3D


func run() -> void:
	await _pieces_load()
	await _elf_with_and_against()
	await _elf_drifts_standing()
	await _push_does_not_build_up()
	await _bridge_stops_drift()
	await _packages_drift()
	await _overlap_is_not_double()
	await _thief_carried_downstream()
	await _drain()
	await _drain_without_counter()


func _pieces_load() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.rotation.y = PI * 0.5  # flows along -X
	var bridge := _add_bridge(Vector3.ZERO)
	await wait_frames(2)
	check("a creek is in group creeks with no layers or monitoring", creek.is_in_group(&"creeks")
			and creek.collision_layer == 0 and creek.collision_mask == 0 and not creek.monitoring,
			"layer %d, mask %d" % [creek.collision_layer, creek.collision_mask])
	check("a rotated creek pushes along its -Z at push_speed",
			creek.push().is_equal_approx(Vector3(-creek.push_speed, 0, 0)), "%s" % creek.push())
	var water := creek.get_child(0, true) as MeshInstance3D
	var plane := water.mesh as PlaneMesh if water else null
	check("its water is a plane of its size with the flow shader", plane != null
			and plane.size.is_equal_approx(Vector2(creek.width, creek.length))
			and water.material_override is ShaderMaterial)
	check("a bridge is in group bridges and covers its deck only", bridge.is_in_group(&"bridges")
			and bridge.covers(Vector3(bridge.length * 0.5 - 0.05, 0, 0))
			and not bridge.covers(Vector3(0, 0, bridge.width * 0.5 + 0.05)))
	check("the bridge has no collision", bridge.find_children("*", "CollisionObject3D", true, false).is_empty())


## Two elves walk for 2 s in a long creek: the one going with the flow covers
## more ground than the one going against it, by about 2 x push_speed x 2 s.
func _elf_with_and_against() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.length = 20.0
	creek.width = 4.0
	var with_flow := _add_elf(Vector3(-1, 0, 7))
	var against := _add_elf(Vector3(1, 0, -7))
	await wait_frames(3)
	var start_with := with_flow.global_position
	var start_against := against.global_position
	with_flow.touch_move = Vector2(0, -1)
	against.touch_move = Vector2(0, 1)
	await wait_seconds(2.0)
	with_flow.touch_move = Vector2.ZERO
	against.touch_move = Vector2.ZERO
	var went_with := start_with.z - with_flow.global_position.z
	var went_against := against.global_position.z - start_against.z
	var expected := 2.0 * creek.push_speed * 2.0
	check("an elf walking with the flow covers more ground than one against it", went_with > went_against,
			"%.2f m with, %.2f m against" % [went_with, went_against])
	check("by about 2 x push_speed x 2 s", absf((went_with - went_against) - expected) < expected * 0.15,
			"%.2f m apart, expected about %.2f" % [went_with - went_against, expected])


## An elf standing in the water drifts along the flow at about push_speed.
func _elf_drifts_standing() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.length = 8.0
	var elf := _add_elf(Vector3(0, 0, 2))
	await wait_frames(3)
	var start := elf.global_position
	await wait_seconds(1.0)
	var moved := elf.global_position - start
	check("a standing elf drifts along the flow at about push_speed",
			absf(-moved.z - creek.push_speed) < creek.push_speed * 0.1 and absf(moved.x) < 0.05,
			"%.2f m/s along, %.2f m across" % [-moved.z, moved.x])


## An elf walking downstream out of the creek is faster in the water, then
## back to walk_speed within a few frames of leaving it.
func _push_does_not_build_up() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	var elf := _add_elf(Vector3(0, 0, 1.5))
	await wait_frames(3)
	elf.touch_move = Vector2(0, -1)
	var end_z := -creek.length * 0.5
	var in_water := 0.0
	var last := elf.global_position
	var frames := 0
	# In the water, after reaching full speed.
	while elf.global_position.z > end_z and frames < 300:
		await wait_frames(1)
		frames += 1
		var step := (elf.global_position - last).length() * 60.0
		last = elf.global_position
		if frames > 10 and elf.global_position.z > end_z + 0.3:
			in_water = maxf(in_water, step)
	await wait_frames(6)
	last = elf.global_position
	await wait_frames(1)
	var after := (elf.global_position - last).length() * 60.0
	elf.touch_move = Vector2.ZERO
	check("in the water it walks faster than walk_speed", in_water > elf.walk_speed + creek.push_speed * 0.8,
			"%.2f m/s" % in_water)
	check("a few frames after leaving it's back to walk_speed", absf(after - elf.walk_speed) < elf.walk_speed * 0.05,
			"%.2f m/s, walk_speed %.2f" % [after, elf.walk_speed])


## On a bridge over the creek, a standing elf doesn't drift; a loose package
## under the deck still does.
func _bridge_stops_drift() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.length = 8.0
	var bridge := _add_bridge(Vector3.ZERO)
	var elf := _add_elf(Vector3(-0.5, 0, 0))
	var package := _add_package(Vector3(0.5, 0.3, 0.2))
	await wait_seconds(0.3)
	check("the elf and the package start on the bridge", bridge.covers(elf.global_position)
			and bridge.covers(package.global_position) and creek.contains(elf.global_position))
	var elf_start := elf.global_position
	var package_start := package.global_position
	await wait_seconds(1.0)
	check("an elf standing on a bridge doesn't drift", elf.global_position.distance_to(elf_start) < 0.05,
			"moved %.2f m" % elf.global_position.distance_to(elf_start))
	check("a package under the bridge still drifts", package_start.z - package.global_position.z > creek.push_speed * 0.5,
			"moved %.2f m along" % (package_start.z - package.global_position.z))


## A loose package drifts along the flow; one flying and one in an elf's arms
## (on a bridge, at a drain's end) don't.
func _packages_drift() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.length = 8.0
	creek.width = 3.0
	var loose := _add_package(Vector3(-1, 0.3, 2.5))
	var flying := _add_package(Vector3(1, 0.3, 0))
	await wait_seconds(0.5)
	var loose_start := loose.global_position
	flying.launch(Vector3(1, 0.5, 0), Vector3(0, 6, 0))
	await wait_seconds(1.0)
	var moved := loose.global_position - loose_start
	check("a loose package drifts along the flow at about push_speed",
			-moved.z > creek.push_speed * 0.8 and -moved.z < creek.push_speed * 1.1 and absf(moved.x) < 0.1,
			"%.2f m/s along, %.2f m across" % [-moved.z, moved.x])
	check("a flying one doesn't drift", flying.is_flying()
			and Vector2(flying.global_position.x - 1, flying.global_position.z).length() < 0.01,
			"flying %s, at %s" % [flying.is_flying(), flying.global_position])

	# Carried, standing on a bridge over a drain piece's downstream end.
	await _build_world()
	var drain := _add_creek(Vector3.ZERO)
	drain.drain = true
	var end := Vector3(0, 0, -drain.length * 0.5 + 0.1)
	var bridge := _add_bridge(end)
	var elf := _add_elf(end)
	var held := _add_package(Vector3(5, 0.3, 5))
	await wait_frames(3)
	elf._pick_up(held)
	await wait_seconds(1.0)
	check("one in an elf's arms at a drain's end stays in its arms", drain.at_end(elf.global_position)
			and bridge.covers(elf.global_position) and elf.carried_package() == held
			and is_instance_valid(held) and held.is_in_group(&"packages")
			and held.position.is_zero_approx(), "carrying %s" % elf.carried_package())


## Two pieces over the same water: a standing elf and a loose package drift at
## push_speed, not double.
func _overlap_is_not_double() -> void:
	await _build_world()
	var a := _add_creek(Vector3.ZERO)
	var b := _add_creek(Vector3(0, 0, -1))
	a.length = 8.0
	b.length = 8.0
	var elf := _add_elf(Vector3(-0.4, 0, 1.5))
	var package := _add_package(Vector3(0.4, 0.3, 1.5))
	await wait_seconds(0.5)
	check("the elf and the package are in both pieces", a.contains(elf.global_position)
			and b.contains(elf.global_position) and a.contains(package.global_position)
			and b.contains(package.global_position))
	var elf_start := elf.global_position
	var package_start := package.global_position
	await wait_seconds(1.0)
	var elf_speed := elf_start.z - elf.global_position.z
	var package_speed := package_start.z - package.global_position.z
	check("in overlapping pieces an elf drifts at push_speed, not double",
			absf(elf_speed - a.push_speed) < a.push_speed * 0.1, "%.2f m/s" % elf_speed)
	check("and a loose package too", package_speed > a.push_speed * 0.8 and package_speed < a.push_speed * 1.1,
			"%.2f m/s" % package_speed)


## The board thief walking in across a creek is carried downstream: it comes
## out of the water well downstream of its straight line.
func _thief_carried_downstream() -> void:
	await _build_world()
	var creek := _add_creek(Vector3.ZERO)
	creek.length = 20.0
	await wait_frames(2)
	var thief: BoardThief = (load(THIEF_SCENE) as PackedScene).instantiate()
	thief.takes_loose = true  # Steals loose boxes as before the raider.
	world.add_child(thief)
	# Edge to gate along -X, square across the flow (-Z).
	thief.start(Vector3(6, 0, 0), Vector3(-6, 0, 0), Rect2(-20, -20, 1, 1))
	var exit_z := INF
	var furthest_upstream := -INF
	for i in 60 * 6:
		await wait_frames(1)
		if not is_instance_valid(thief):
			break
		furthest_upstream = maxf(furthest_upstream, thief.global_position.z)
		if thief.global_position.x < -creek.width * 0.5:
			exit_z = thief.global_position.z
			break
	var expected := creek.push_speed * creek.width / thief.walk_speed
	check("the thief wades across", exit_z != INF)
	check("it comes out displaced downstream", exit_z < -expected * 0.6 and furthest_upstream < 0.01,
			"out at z %.2f, about %.2f expected" % [exit_z, -expected])


## A loose box drifting to a drain piece's end goes back to a counter slot; an
## unpacked item there just vanishes; a box at a plain piece's end stays.
func _drain() -> void:
	await _build_world()
	var counter: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	counter.position = Vector3(0, 0, 8)
	world.add_child(counter)
	var drain := _add_creek(Vector3(6, 0, 0))
	drain.drain = true
	var plain := _add_creek(Vector3(-6, 0, 0))
	await wait_frames(3)

	var box := _add_package(Vector3(5.7, 0.3, 1.0))
	box.item = load(LAMP) as DeliveryItem
	var item := _add_package(Vector3(6.3, 0.3, 1.0))
	item.item = load(LAMP) as DeliveryItem
	item.packed = false
	var other := _add_package(Vector3(-6, 0.3, 1.0))
	other.item = load(LAMP) as DeliveryItem
	await wait_seconds(0.5)
	check("counter: halfway down, the box and the item are still loose", _live(box) and _live(item)
			and counter.packages().count(null) == counter.slot_count)
	await wait_seconds(3.5)
	check("counter: a box reaching a drain's end is back in a counter slot", is_instance_valid(box)
			and counter.packages().has(box) and not box.is_in_group(&"packages") and not box.is_spent(),
			"slots %s" % [counter.packages()])
	check("counter: an unpacked item reaching it vanishes, not onto the counter", not _live(item)
			and (not is_instance_valid(item) or not counter.packages().has(item))
			and counter.packages().count(null) == counter.slot_count - 1,
			"%d free slots" % counter.packages().count(null))
	check("counter: a box reaching a plain piece's end is left there", _live(other)
			and other.global_position.z < -plain.length * 0.5 + Creek.DRAIN_RANGE,
			"at %s" % (other.global_position if is_instance_valid(other) else Vector3.INF))


## With no counter (older boards): a loose package drifting to a drain piece's
## end vanishes and its order is back on the shelf while its customer waits;
## one at a plain piece's end stays.
func _drain_without_counter() -> void:
	await _build_world()
	var homes: Array[GreyboxHome] = []
	for i in 4:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 10.0 - 15.0, 0, -25)
		world.add_child(home)
		homes.append(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = 1234
	spawner.waiting_count = 2
	spawner.patience_enabled = false
	world.add_child(spawner)
	var shelf: PackageShelf = (load(SHELF_SCENE) as PackedScene).instantiate()
	shelf.spawner = spawner
	shelf.position = Vector3(0, 0, 8)
	world.add_child(shelf)
	var drain := _add_creek(Vector3(6, 0, 0))
	drain.drain = true
	var plain := _add_creek(Vector3(-6, 0, 0))
	await wait_frames(3)

	var home: GreyboxHome = null
	for h in homes:
		if is_instance_valid(h.customer) and h.customer.wants_package():
			home = h
			break
	check("a customer is waiting", home != null)
	if home == null:
		return
	var mine: Package = null
	for p in shelf.packages():
		if p and p.address == home:
			mine = shelf.take(p)
			break
	check("its package came off the shelf", mine != null and _count_for(shelf, home) == 0,
			"%d for it on the shelf" % _count_for(shelf, home))
	if mine == null:
		return
	_place(mine, Vector3(6, 0.3, 1.0))
	var other := _add_package(Vector3(-6, 0.3, 1.0))
	await wait_seconds(0.5)
	check("halfway down, it's still there", _live(mine) and _count_for(shelf, home) == 0)
	await wait_seconds(3.5)
	check("a loose package reaching a drain's end vanishes", not _live(mine))
	check("its order is back on the shelf", _count_for(shelf, home) == 1,
			"%d for it on the shelf" % _count_for(shelf, home))
	check("one reaching a plain piece's end is left there", _live(other)
			and other.global_position.z < -plain.length * 0.5 + Creek.DRAIN_RANGE,
			"at %s" % (other.global_position if is_instance_valid(other) else Vector3.INF))


func _count_for(shelf: PackageShelf, home: GreyboxHome) -> int:
	return shelf.packages().filter(func(p: Package) -> bool: return p != null and p.address == home).size()


## True while [param p] exists and is still a loose package (not vanishing).
func _live(p: Variant) -> bool:
	return is_instance_valid(p) and p.is_in_group(&"packages")


func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	await wait_frames(2)


func _add_creek(at: Vector3) -> Creek:
	var creek: Creek = (load(CREEK_SCENE) as PackedScene).instantiate()
	creek.position = at
	world.add_child(creek)
	return creek


func _add_bridge(at: Vector3) -> Bridge:
	var bridge: Bridge = (load(BRIDGE_SCENE) as PackedScene).instantiate()
	bridge.position = at
	world.add_child(bridge)
	return bridge


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = at
	world.add_child(elf)
	return elf


## A loose package (no lifetime) dropped at [param at].
func _add_package(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	_place(package, at)
	return package


## Puts [param p] loose at [param at] in the world, falling and ageing.
func _place(p: Package, at: Vector3) -> void:
	p.lifetime = 0.0
	if p.get_parent() != world:
		p.reparent(world)
	p.global_position = at
	p.release()

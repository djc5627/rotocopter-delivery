extends GameTest
## A crate by the copter (entities/copter/part_crate.tscn). It comes down, lands, and is solid
## and open from then on. A loose sealed box it needs lying within take_range goes in and its
## Package is gone. One just outside, a wrong one, a loose item, one that's carried or eaten
## and one more than it needs stay out, and the nearest go in first. It says it's full once.
## A fragile one thrown there goes in, one that lands just outside breaks. spill() gives back
## as many boxes as went in, as they were, on open ground. Bursting and floating off leave
## nothing behind. Nobody ends up in it, or in a dead end beside it, when it lands on them.

const CRATE := "res://entities/copter/part_crate.tscn"
const ELF := "res://entities/elf/elf.tscn"
const PACKAGE := "res://entities/package/package.tscn"
const CREEK := "res://world/neighbourhood/creek.tscn"
const SIX := preload("res://data/copter/versions/six.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
## An elf's own radius (m), from its scene.
const ELF_RADIUS := 0.32
## Where an elf leaning on the wall to the left of the crate stands (_corner()).
const LEANING := -0.67

var world: Node3D
var crate: PartCrate
var heard: Array[String] = []


func run() -> void:
	RunState.reset()
	Package.seal_fragile = false
	await _coming_down()
	await _what_goes_in()
	await _the_nearest()
	await _full()
	await _by_hand()
	await _fragile_throws()
	await _spilling()
	await _spilling_in_a_corner()
	await _bursting()
	await _floating_off()
	await _under_it()
	await _two_under_it()
	await _beside_the_wall()
	await _dead_end()


func _coming_down() -> void:
	await _start(2, false)
	var box := _box(BOWL, Vector3(0, 0, 1.1))
	await wait_seconds(crate.drop_time * 0.5)
	check("coming: not landed, open or solid", not crate.has_landed() and not crate.is_open() and not _is_solid())
	check("coming: a box it wants stays out, however near", not crate.needs(box) and crate.count_in() == 0
			and box.is_in_group(&"packages"))
	await wait_seconds(crate.drop_time * 0.5 + 0.2)
	check("landed: open and solid", crate.has_landed() and crate.is_open() and _is_solid())
	check("landed: the box goes in", crate.count_in() == 1, str(crate.count_in()))
	check("landed: it knows what it was given", crate.version == SIX and crate.item == BOWL and crate.count == 2
			and crate.is_in_group(&"part_crates"))
	check("landed: the part is set out in it", crate.part_model() != null and crate.part_model().transform.is_equal_approx(SIX.crate_pose)
			and crate.part_model().scene_file_path == SIX.model.resource_path)
	await _stop()


func _what_goes_in() -> void:
	await _start(3)
	# In range, and clear of the crate, or it would push them out.
	var near := Vector2(0.55, 1.0)
	check("setup: that's in range", near.length() < crate.take_range)
	var out := _box(BOWL, Vector3(0, 0, crate.take_range + 0.05))
	var wrong := _box(JAR, Vector3(near.x, 0, near.y))
	var loose := _box(BOWL, Vector3(-near.x, 0, near.y), false)
	var carried := _box(BOWL, Vector3(near.x, 0, -near.y))
	carried.in_arms = true
	var eaten := _box(BOWL, Vector3(-near.x, 0, -near.y))
	var eater := Node.new()
	world.add_child(eater)
	eaten.start_eating(eater)
	await wait_seconds(0.5)
	check("out: just outside, a wrong one, a loose item, carried, eaten", crate.count_in() == 0
			and [out, wrong, loose, carried, eaten].all(func(box: Package) -> bool: return box.is_in_group(&"packages")),
			"%d in" % crate.count_in())
	check("needs: it goes by the item and the box, not by where", crate.needs(out) and crate.needs(carried)
			and not crate.needs(wrong) and not crate.needs(loose))
	carried.in_arms = false
	await wait_frames(3)
	check("in: once it's let go", crate.count_in() == 1 and heard == ["in 1"], str(heard))
	check("in: it's out of group \"packages\" at once", not is_instance_valid(carried) or not carried.is_in_group(&"packages"))
	eaten.stop_eating()
	await wait_seconds(crate.box_hop_time + 0.2)
	check("in: and the other once nothing eats it, both gone", crate.count_in() == 2 and not is_instance_valid(carried)
			and not is_instance_valid(eaten), str(heard))
	await _stop()


func _the_nearest() -> void:
	await _start(2)
	var far := _box(BOWL, Vector3(0.6, 0, 1.0))
	var nearer := _box(BOWL, Vector3(-0.3, 0, -1.05))
	var nearest := _box(BOWL, Vector3(0, 0, 1.0))
	var boxes: Array[Package] = [far, nearer, nearest]
	for box in boxes:
		box.in_arms = true
	await wait_seconds(0.3)
	var away := boxes.map(func(box: Package) -> float: return flat(box.global_position).length())
	check("setup: all three in range, the last the nearest", away[0] > away[1] and away[1] > away[2]
			and away[0] < crate.take_range, str(away))
	# All let go on the same frame.
	for box in boxes:
		box.in_arms = false
	await wait_seconds(0.6)
	check("more than it needs: the farthest stays out", crate.count_in() == 2 and is_instance_valid(far)
			and far.is_in_group(&"packages") and not is_instance_valid(nearer) and not is_instance_valid(nearest),
			str(crate.count_in()))
	await _stop()


func _full() -> void:
	await _start(2)
	_box(BOWL, Vector3(0, 0, 1.1))
	await wait_seconds(0.3)
	_box(BOWL, Vector3(0, 0, 1.1))
	await wait_seconds(0.3)
	check("full: closed, still standing", not crate.is_open() and crate.has_landed() and _is_solid())
	var extra := _box(BOWL, Vector3(0, 0, 1.1))
	await wait_seconds(0.5)
	crate.take(extra)
	check("full: no more goes in, and it said so once", crate.count_in() == 2 and heard == ["in 1", "in 2", "filled"]
			and extra.is_in_group(&"packages") and not crate.needs(extra), str(heard))
	await _stop()


func _by_hand() -> void:
	await _start(3)
	var box := _box(BOWL, Vector3(0, 0, 3))
	var wrong := _box(JAR, Vector3(1, 0, 3))
	crate.take(wrong)
	check("take: a wrong one stays", crate.count_in() == 0 and wrong.is_in_group(&"packages"))
	crate.take(box)
	check("take: counted at once, and out of group \"packages\"", crate.count_in() == 1 and heard == ["in 1"]
			and not box.is_in_group(&"packages"), str(heard))
	crate.refuse()
	check("refuse: it says so, and nothing else happens", heard == ["in 1", "refused"] and crate.is_open(), str(heard))
	await _stop()


func _fragile_throws() -> void:
	for week: Array in [["just inside", -0.1, true], ["just outside", 0.1, false]]:
		await _start(2)
		var land := Vector3(0, 0, crate.take_range + float(week[1]))
		var box := _throw(land)
		var landings: Array[Vector3] = []
		box.landed.connect(func(at: Vector3, _on: Object) -> void: landings.append(at))
		await _come_to_ground(box)
		await wait_seconds(0.6)
		var items := get_nodes_in_group(&"packages").filter(func(node: Node) -> bool: return (node as Package).is_item())
		check("fragile, thrown %s: %s" % [week[0], "in" if week[2] else "it breaks"], crate.count_in() == (1 if week[2] else 0)
				and items.size() == (0 if week[2] else 1) and not is_instance_valid(box),
				"%d in, %d items" % [crate.count_in(), items.size()])
		# Or a customer close by would come for the box too (Deliveries).
		check("fragile, thrown %s: %s" % [week[0], "no landing to report" if week[2] else "it reports the landing"],
				landings.size() == (0 if week[2] else 1), str(landings))
		await _stop()
	# One it has no use for breaks right beside it, and so does one after it's full.
	await _start(1)
	var other := _throw(Vector3(0, 0, 1.1), JAR)
	await _come_to_ground(other)
	check("fragile, a wrong one: it breaks", crate.count_in() == 0 and heard.is_empty()
			and get_nodes_in_group(&"packages").any(func(node: Node) -> bool: return (node as Package).is_item()))
	await _clear()
	crate.take(_box(BOWL, Vector3(0, 0, 3)))
	var late := _throw(Vector3(0, 0, 1.1))
	await _come_to_ground(late)
	check("fragile, once it's full: it breaks", crate.count_in() == 1 and get_nodes_in_group(&"packages").size() == 1
			and (get_nodes_in_group(&"packages")[0] as Package).is_item())
	await _stop()
	# Into the tray itself.
	await _start(1)
	_throw(Vector3(0, 0.55, 0))
	await wait_seconds(2.0)
	check("fragile, onto it: in", crate.count_in() == 1, str(crate.count_in()))
	await _stop()


func _spilling() -> void:
	for sealing: bool in [false, true]:
		await _start(3)
		var kept := _box(BOWL, Vector3(0, 0, 4))
		kept.fragile = true
		var plain := _box(BOWL, Vector3(1, 0, 4))
		check("setup: one of each", kept.fragile and not plain.fragile)
		crate.take(kept)
		crate.take(plain)
		await wait_seconds(0.5)
		Package.seal_fragile = sealing
		var spilled := crate.spill()
		Package.seal_fragile = false
		var tapes := spilled.map(func(box: Package) -> bool: return box.fragile)
		check("spill: as many as went in, as they were", spilled.size() == 2 and tapes == [true, false]
				and spilled.all(func(box: Package) -> bool: return box.is_sealed() and box.item == BOWL), str(tapes))
		check("spill: it has none and takes nothing more", crate.count_in() == 0 and not crate.is_open()
				and not crate.needs(spilled[0]))
		check("spill: once", crate.spill().is_empty())
		# Longer than Package.lifetime is unless it's told otherwise.
		await wait_seconds(4.5)
		check("spill: they lie there for good, apart and clear of it", spilled.all(_lies_clear)
				and flat(spilled[0].global_position - spilled[1].global_position).length() > 0.8, str(_places()))
		await _stop()


## With a post right in front, a wall to its left and the copter to its right, and water behind: they
## still land in the open.
func _spilling_in_a_corner() -> void:
	await _start(3)
	_wall(Vector3(0, 0, 1.3), Vector3(1.2, 2, 0.4))
	_wall(Vector3(-1.5, 0, 0), Vector3(0.6, 2, 8))
	_wall(Vector3(1.6, 0, 0), Vector3(1.2, 2, 1.4))
	var creek := add_scene(CREEK, Vector3(0, 0, -1.6), world) as Creek
	creek.rotation.y = PI * 0.5
	var other := _crate(1, Vector3(1.7, 0, -2.2))
	await wait_frames(3)
	for i in 3:
		crate.take(_box(BOWL, Vector3(i, 0, 5)))
	check("setup: right behind it is water", creek.contains(Vector3(0, 0, -1.4)))
	var spots: Array[Vector3] = []
	for box in crate.spill():
		spots.append(flat(box.global_position))
	var dry := spots.all(func(at: Vector3) -> bool: return not creek.contains(at))
	var free := spots.all(func(at: Vector3) -> bool: return not crate.covers(at, 0.3) and not other.covers(at, 0.3))
	var inside := spots.all(func(at: Vector3) -> bool: return at.x > -1.2 and not (absf(at.x) < 0.9 and absf(at.z - 1.3) < 0.5))
	var off_copter := spots.all(func(at: Vector3) -> bool: return absf(at.x - 1.6) > 0.9 or absf(at.z) > 1.0)
	check("spill, hemmed in: in the open", spots.size() == 3 and dry and free and inside and off_copter, str(spots))
	await _stop()


func _bursting() -> void:
	await _start(1)
	var part := crate.part_model()
	part.reparent(world)
	crate.burst()
	await wait_frames(2)
	check("burst: not solid, and it takes nothing", not _is_solid() and not crate.is_open())
	check("burst: bits fly", world.has_node("CrateBits") and world.get_node("CrateBits").get_child_count() > 10)
	await wait_seconds(crate.burst_time + 0.2)
	check("burst: all gone but the part", not is_instance_valid(crate) and not world.has_node("CrateBits")
			and is_instance_valid(part) and part.get_parent() == world)
	await _stop()


func _floating_off() -> void:
	await _start(1)
	crate.float_off()
	await wait_seconds(crate.swell_time + crate.rise_time * 0.7)
	check("float off: up in the air and not solid", is_instance_valid(crate) and not _is_solid()
			and (crate.get_node("Model") as Node3D).position.y > 1.0 and not crate.is_open())
	await wait_seconds(crate.rise_time * 0.3 + 0.2)
	check("float off: gone", not is_instance_valid(crate))
	await _stop()
	# One that hasn't landed yet goes back up.
	await _start(1, false)
	await wait_seconds(crate.drop_time * 0.8)
	crate.float_off()
	await wait_seconds(crate.drop_time * 0.2 + 0.1)
	check("float off, still coming down: it never lands", is_instance_valid(crate) and not _is_solid() and not crate.is_open()
			and not crate.has_landed())
	await wait_seconds(crate.rise_time)
	check("float off, still coming down: gone", not is_instance_valid(crate))
	await _stop()


## In the open: out the shortest way, a little at a time, and a loose box too.
func _under_it() -> void:
	for spot: Array in [[Vector3(0.6, 0, 0.1), Vector3.RIGHT], [Vector3(-0.6, 0, 0.1), Vector3.LEFT],
			[Vector3(0.1, 0, 0.3), Vector3.BACK], [Vector3(0.1, 0, -0.3), Vector3.FORWARD]]:
		await _start(1, false)
		var elf := add_scene(ELF, spot[0], world) as Elf
		var box := _box(JAR, spot[0])
		var step := 0.0
		var last := elf.global_position
		while not crate.has_landed():
			await physics_frame
			step = maxf(step, flat(elf.global_position - last).length())
			last = elf.global_position
		await wait_seconds(0.3)
		check("under it at %s: out that way" % spot[0], not crate.covers(elf.global_position, ELF_RADIUS)
				and flat(elf.global_position - spot[0]).normalized().dot(spot[1]) > 0.99, str(elf.global_position))
		check("under it at %s: gently" % spot[0], step > 0.0 and step < crate.push_speed / FPS * 2.5, "%.3f m in a frame" % step)
		check("under it at %s: the box too" % spot[0], not crate.covers(box.global_position, 0.2)
				and box.global_position.y < 0.5, str(box.global_position))
		await _stop()


## Two elves going out the same way don't end up in one another or in the crate, and can
## walk off.
func _two_under_it() -> void:
	for corner: bool in [false, true]:
		await _start(1, false)
		if corner:
			_corner(true)
		var x := LEANING if corner else 0.0
		var one := add_scene(ELF, Vector3(x, 0, 0.0), world) as Elf
		var two := (load(ELF) as PackedScene).instantiate() as Elf
		two.player_index = 2
		two.position = Vector3(x + 0.05, 0, 0.65)
		world.add_child(two)
		await until(crate.has_landed, 5.0)
		await wait_seconds(0.3)
		var a := one.global_position
		var b := two.global_position
		var where := "by the wall" if corner else "in the open"
		check("two under it, %s: both out" % where, not crate.covers(a, ELF_RADIUS - 0.02)
				and not crate.covers(b, ELF_RADIUS - 0.02), "%s %s" % [a, b])
		check("two under it, %s: apart" % where, flat(a - b).length() > ELF_RADIUS * 2.0 - 0.03, "%.2f m" % flat(a - b).length())
		one.touch_move = Vector2.DOWN
		two.touch_move = Vector2.DOWN
		await wait_seconds(0.6)
		check("two under it, %s: both walk off" % where, one.global_position.z > a.z + 0.8 and two.global_position.z > b.z + 0.8,
				"%s %s" % [one.global_position, two.global_position])
		await _stop()


## As the left crate stands: the board's edge 0.17 m to its left and the copter close by on its
## right. Wherever an elf is under it, walking or knocked out, it ends up outside, on the
## board, and can walk to the crate's front.
func _beside_the_wall() -> void:
	for x: float in [LEANING, 0.0, 0.8]:
		for z: float in [-0.8, 0.0, 0.8]:
			for doing: String in (["standing", "walking in", "knocked out"] if x == LEANING else ["standing"]):
				await _start(1, false)
				_corner(true)
				var elf := add_scene(ELF, Vector3(x, 0, z), world) as Elf
				await wait_frames(2)
				if doing == "knocked out":
					check("setup: it goes down", (elf.get_node(^"Hearts") as ElfHearts).hit(99, Vector3.RIGHT))
				var step := 0.0
				var last := elf.global_position
				# Walking back into it all the while.
				var into := (func() -> void: elf.touch_move = Vector2(-signf(elf.global_position.x), -signf(elf.global_position.z)))
				while not crate.has_landed():
					if doing == "walking in":
						into.call()
					await physics_frame
					step = maxf(step, flat(elf.global_position - last).length())
					last = elf.global_position
				elf.touch_move = Vector2.ZERO
				await physics_frame
				step = maxf(step, flat(elf.global_position - last).length())
				check("by the wall, %s at %s: never a jump" % [doing, Vector2(x, z)], step < 0.15, "%.3f m in a frame" % step)
				await wait_frames(5)
				var at := elf.global_position
				check("by the wall, %s at %s: out, and not over the edge" % [doing, Vector2(x, z)],
						not crate.covers(at, ELF_RADIUS - 0.02) and at.x > -0.995 + ELF_RADIUS - 0.02, str(at))
				check("by the wall, %s at %s: it can get to the front" % [doing, Vector2(x, z)], _can_walk_to_front(at), str(at))
				await _stop()


## With no way round the copter, the back is a dead end: nobody is put there, though it's the
## shortest way out and there's room.
func _dead_end() -> void:
	await _start(1, false)
	_corner(false)
	var elf := add_scene(ELF, Vector3(0, 0, -0.6), world) as Elf
	await until(crate.has_landed, 5.0)
	await wait_frames(3)
	check("a dead end behind it: out in front", elf.global_position.z > 0.9, str(elf.global_position))
	await _stop()


## The board's edge on the left and behind, and the copter on the right: with a way round
## behind it, or right up to the edge.
func _corner(way_round: bool) -> void:
	_wall(Vector3(-0.995 - 0.5, 0, 0), Vector3(1, 3, 12))
	_wall(Vector3(0, 0, -2.65 - 0.5), Vector3(14, 3, 1))
	if way_round:
		_wall(Vector3(2.55, 0, -0.95), Vector3(2.97, 1.35, 1.35))
	else:
		_wall(Vector3(2.55, 0, -1.6), Vector3(2.97, 1.35, 2.7))


## Whether an elf at [param from] can walk to in front of the crate, by steps of 0.2 m.
func _can_walk_to_front(from: Vector3) -> bool:
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = ELF_RADIUS - 0.02
	body.height = 0.4
	query.shape = body
	query.collision_mask = 1
	var seen := {Vector2i.ZERO: true}
	var next: Array[Vector2i] = [Vector2i.ZERO]
	while not next.is_empty() and seen.size() < 4000:
		var cell: Vector2i = next.pop_front()
		var spot := flat(from) + Vector3(cell.x, 0, cell.y) * 0.2
		query.transform.origin = spot + Vector3.UP * 0.3
		if not space.intersect_shape(query, 1).is_empty():
			continue
		if spot.z > 1.1 and absf(spot.x) < 0.6:
			return true
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if not seen.has(cell + step):
				seen[cell + step] = true
				next.append(cell + step)
	return false


## A new world with a crate at its middle that wants [param count] bowls, landed or not.
func _start(count: int, landed := true) -> void:
	world = make_world()
	heard.clear()
	crate = _crate(count, Vector3.ZERO, landed)
	crate.box_in.connect(func(from: PartCrate) -> void: heard.append("in %d" % from.count_in()))
	crate.filled.connect(func(_from: PartCrate) -> void: heard.append("filled"))
	crate.refused.connect(func(_from: PartCrate) -> void: heard.append("refused"))
	if landed:
		await until(crate.has_landed, 10.0)
	await wait_frames(2)


func _stop() -> void:
	world.free()
	await wait_frames(1)


func _clear() -> void:
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_frames(1)


func _crate(count: int, at: Vector3, quick := false) -> PartCrate:
	var made := (load(CRATE) as PackedScene).instantiate() as PartCrate
	made.setup(SIX, BOWL, count)
	made.position = at
	if quick:
		made.drop_time = 0.1
	world.add_child(made)
	return made


## A loose thing lying at [param at] that never ages.
func _box(item: DeliveryItem, at: Vector3, packed := true) -> Package:
	var box := (load(PACKAGE) as PackedScene).instantiate() as Package
	box.lifetime = 0.0
	box.item = item
	box.packed = packed
	box.position = at + Vector3.UP * (box.body_size().y * 0.5 + 0.02)
	world.add_child(box)
	box.release()
	return box


## A fragile box thrown from in front of the crate, coming down at [param at].
func _throw(at: Vector3, item: DeliveryItem = BOWL) -> Package:
	var box := launch_package_at(at, Vector3(at.x, 1.2, 6), 45.0, world)
	box.item = item
	box.packed = true
	box.fragile = true
	return box


## Waits until [param box] isn't flying any more, or is gone.
func _come_to_ground(box: Package) -> void:
	var id := box.get_instance_id()
	await until(func() -> bool: return not is_instance_id_valid(id) or not (instance_from_id(id) as Package).is_flying(), 3.0)
	await wait_frames(2)


func _wall(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at + Vector3.UP * size.y * 0.5
	world.add_child(body)


func _is_solid() -> bool:
	return is_instance_valid(crate) and not world.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(Vector3(0, 0.3, 3), Vector3(0, 0.3, 0), 1)).is_empty()


## Whether [param box] (untyped: it may be gone) lies on the ground beside the crate.
func _lies_clear(box: Variant) -> bool:
	return is_instance_valid(box) and box.loose_time() > 0.0 and box.global_position.y < 0.5 \
			and not crate.covers(box.global_position, 0.3)


func _places() -> Array:
	return get_nodes_in_group(&"packages").map(func(node: Node3D) -> Vector3: return node.global_position)

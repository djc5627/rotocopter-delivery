extends GameTest
## The handcart on its own: four slots at the bed's corners, loading into the
## nearest free slot, taking a package back out, catching a package launched
## into its catch zone (and bouncing one off when full), grab() / park()
## moving its shape onto a CharacterBody3D and back, and from_collider().
## Builds its own world: a floor, handcarts turned a little, packages from
## package.tscn and a plain CharacterBody3D standing in for an elf.

const CART_SCENE := "res://entities/handcart/handcart.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
## How far out from its slot, diagonally past the corner, a "beside the
## corner" point is, in m.
const BESIDE := 0.55

var _world: Node3D
var _floor: StaticBody3D


func run() -> void:
	_build_world()
	var cart := _add_cart(Vector3(0, 0, 0), 0.5)
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	var reach := elf.pickup_range
	elf.free()
	await wait_frames(3)

	# Load four packages, each placed nearest a different slot, in a shuffled order.
	var loaded_events: Array[Package] = []
	cart.package_loaded.connect(func(p: Package) -> void: loaded_events.append(p))
	var order := [3, 0, 2, 1]
	var by_slot: Array[Package] = [null, null, null, null]
	var scene_layer := 0
	var scene_mask := 0
	var scene_lifetime := 0.0
	for slot: int in order:
		var package := _add_package(_beside(cart, slot, BESIDE))
		scene_layer = package.collision_layer
		scene_mask = package.collision_mask
		scene_lifetime = package.lifetime
		var ok := cart.load_package(package)
		check("loading beside slot %d goes into slot %d" % [slot, slot],
				ok and cart.packages()[slot] == package,
				"ok %s, slots %s" % [ok, _slot_names(cart)])
		by_slot[slot] = package
	var held := cart.packages()
	check("four packages in four different slots", held.count(null) == 0
			and by_slot.all(func(p: Package) -> bool: return held.count(p) == 1),
			_slot_names(cart))
	check("package_loaded emitted for each", loaded_events.size() == 4, "%d" % loaded_events.size())
	check("loaded packages are frozen, touch nothing and aren't in group packages",
			held.all(_is_stowed), "stowed: %d of 4" % held.filter(_is_stowed).size())
	var half := _half_height(held[0])
	var quadrants := {}
	var on_corners := true
	for i in held.size():
		var local := cart.to_local(held[i].global_position)
		quadrants[Vector2(signf(local.x), signf(local.z))] = true
		on_corners = on_corners and absf(local.x) >= cart.bed_size.x * 0.25 \
				and absf(local.z) >= cart.bed_size.y * 0.25 \
				and absf(local.x) <= cart.bed_size.x * 0.5 and absf(local.z) <= cart.bed_size.y * 0.5 \
				and absf(local.y - (cart.bed_height + half)) < 0.02
	check("each rests on the bed at its own corner", on_corners and quadrants.size() == 4,
			"locals %s" % [held.map(func(p: Package) -> Vector3: return cart.to_local(p.global_position))])
	var box := _box_size(held[0])
	var overlap := ""
	for i in held.size():
		for j in range(i + 1, held.size()):
			var d := cart.to_local(held[i].global_position) - cart.to_local(held[j].global_position)
			if absf(d.x) < box.x - 0.01 and absf(d.z) < box.z - 0.01:
				overlap += "%d-%d " % [i, j]
	check("no two packages overlap", overlap == "", overlap)
	var fifth := _add_package(_beside(cart, 0, BESIDE))
	check("a fifth load_package() returns false", not cart.load_package(fifth)
			and not cart.has_room() and not cart.packages().has(fifth)
			and fifth.is_in_group(&"packages"), _slot_names(cart))
	fifth.queue_free()

	# nearest_in_reach() from beside each corner returns that corner's package.
	for slot in 4:
		var from := _beside(cart, slot, BESIDE)
		var got := cart.nearest_in_reach(from, reach)
		check("beside corner %d, nearest_in_reach gives its package" % slot, got == by_slot[slot],
				"got slot %d" % held.find(got))
	var far := cart.bed_center() + Vector3(3, 0, 0)
	check("from 3 m away, nearest_in_reach gives null", cart.nearest_in_reach(far, reach) == null)

	# Still there long after a loose package would have aged away.
	await wait_seconds(scene_lifetime + 0.5)
	var still := cart.packages()
	check("loaded packages don't age away", by_slot.all(func(p: Package) -> bool: return still.has(p)),
			"waited %.1f s, %s" % [scene_lifetime + 0.5, _slot_names(cart)])

	# take() gives slot 1's package back and frees the slot.
	var taken_events: Array[Package] = []
	cart.package_taken.connect(func(p: Package) -> void: taken_events.append(p))
	var wanted := by_slot[1]
	var taken := cart.take(wanted)
	check("take() returns the package", taken == wanted and taken_events == [wanted])
	check("the taken package has its collisions, lifetime and group back", taken != null
			and taken.collision_layer == scene_layer and taken.collision_mask == scene_mask
			and is_equal_approx(taken.lifetime, scene_lifetime) and taken.is_in_group(&"packages"),
			"layer %d mask %d lifetime %.1f" % [taken.collision_layer, taken.collision_mask, taken.lifetime])
	check("its slot is free", cart.packages()[1] == null and cart.has_room(), _slot_names(cart))
	check("take() of a package not in the cart gives null", cart.take(taken) == null)
	taken.queue_free()
	# Placed nearest slot 2 (taken), so it can only go in slot 1 if the slot freed.
	var refill := _add_package(_beside(cart, 2, BESIDE))
	check("a new load goes into the freed slot", cart.load_package(refill) and cart.packages()[1] == refill,
			_slot_names(cart))

	# grab() / park() with a loaded cart.
	var body := _add_body(cart.grip_position() + Vector3(0.4, 0, 0.3))
	await wait_frames(2)
	var body_layer := cart.collision_layer
	var zone := cart.get_node("CatchZone") as Area3D
	var zone_layer := zone.collision_layer
	var shapes_before := _shape_count(body)
	var grabbed_by: Array = []
	cart.grabbed.connect(func(b: Node3D) -> void: grabbed_by.append(b))
	check("grab() succeeds on a parked cart", cart.grab(body) and grabbed_by == [body])
	check("the pusher gets a second shape", _shape_count(body) == shapes_before + 1,
			"%d shapes, was %d" % [_shape_count(body), shapes_before])
	check("the cart's body and catch zone are on no layer", cart.collision_layer == 0
			and zone.collision_layer == 0, "body %d, zone %d" % [cart.collision_layer, zone.collision_layer])
	check("pushed: not parked, pusher is the body", not cart.is_parked() and cart.pusher() == body)
	var other := _add_body(cart.grip_position() + Vector3(-0.3, 0, 0.3))
	check("a cart being pushed can't be grabbed again", not cart.grab(other) and cart.pusher() == body)
	other.queue_free()
	var forward := -cart.global_basis.z
	var to_grip := cart.grip_position() - body.global_position
	check("the body stands behind the grip, facing the cart's front",
			Vector2(to_grip.x, to_grip.z).length() < 0.5 and (-body.global_basis.z).dot(forward) > 0.99,
			"grip %.2f m away" % Vector2(to_grip.x, to_grip.z).length())
	check("loading a pushed cart fails", not cart.load_package(_add_package(cart.bed_center())))
	var relative := body.global_transform.affine_inverse() * cart.global_transform
	var cart_was := cart.global_position
	body.global_position += Vector3(2.0, 0.5, 1.0)
	body.rotation.y += 0.7
	await wait_frames(2)
	var now_relative := body.global_transform.affine_inverse() * cart.global_transform
	check("moving the body moves the cart with it", cart.global_position.distance_to(cart_was) > 2.0
			and now_relative.origin.distance_to(relative.origin) < 0.01
			and now_relative.basis.z.dot(relative.basis.z) > 0.999,
			"moved %.2f m, offset drift %.3f" % [cart.global_position.distance_to(cart_was),
				now_relative.origin.distance_to(relative.origin)])
	check("its packages ride along", by_slot[3] and by_slot[3].global_position.distance_to(cart.slot_position(3)) < 0.01
			and cart.global_position.y > 0.4, "cart y %.2f" % cart.global_position.y)
	var parked_events := [0]
	cart.parked.connect(func() -> void: parked_events[0] += 1)
	cart.park()
	check("park(): parked, body back on its layer and the catch zone on its", cart.is_parked()
			and cart.pusher() == null and cart.collision_layer == body_layer and body_layer != 0
			and zone.collision_layer == zone_layer and zone_layer != 0 and parked_events[0] == 1,
			"body %d, zone %d" % [cart.collision_layer, zone.collision_layer])
	await wait_frames(1)
	check("park(): the pusher's extra shape is gone and the cart's own is on",
			_shape_count(body) == shapes_before and not (cart.get_node("Shape") as CollisionShape3D).disabled,
			"%d shapes" % _shape_count(body))
	check("park(): the cart sits on the ground, upright", absf(cart.global_position.y) < 0.01
			and cart.global_basis.y.dot(Vector3.UP) > 0.999, "y %.3f" % cart.global_position.y)
	body.queue_free()

	# A package launched to come down over slot 3 of an empty cart goes into slot 3.
	var catcher := _add_cart(Vector3(10, 0, 0), -0.4)
	await wait_frames(2)
	var caught_events: Array[Package] = []
	catcher.package_loaded.connect(func(p: Package) -> void: caught_events.append(p))
	var thrown := _launch_at(catcher, 3)
	await wait_seconds(2.0)
	check("a package launched over the bed lands in the nearest free slot",
			is_instance_valid(thrown) and catcher.packages()[3] == thrown, _slot_names(catcher))
	check("it stops flying, is out of group packages, package_loaded emitted",
			is_instance_valid(thrown) and not thrown.is_flying() and not thrown.is_in_group(&"packages")
			and caught_events == [thrown])
	check("it rests on the bed in its slot", is_instance_valid(thrown)
			and thrown.global_position.distance_to(catcher.slot_position(3)) < 0.02)

	# Full: a launched package doesn't load and ends up loose on the ground.
	for slot in [0, 1, 2]:
		catcher.load_package(_add_package(_beside(catcher, slot, BESIDE)), slot)
	check("the catcher is full", not catcher.has_room(), _slot_names(catcher))
	var bounced := _launch_at(catcher, 3)
	bounced.lifetime = 0.0
	await wait_seconds(3.0)
	var off_bed := catcher.to_local(bounced.global_position)
	check("with the cart full, a launched package doesn't load",
			not catcher.packages().has(bounced) and not bounced.is_flying()
			and bounced.is_in_group(&"packages") and caught_events.size() == 4,
			"loaded events %d" % caught_events.size())
	check("it ends up loose on the ground, off the bed", bounced.global_position.y < 0.4
			and (absf(off_bed.x) > catcher.bed_size.x * 0.5 or absf(off_bed.z) > catcher.bed_size.y * 0.5),
			"at %s (cart space %s)" % [bounced.global_position, off_bed])

	# from_collider() finds the cart from its body and its catch zone.
	var catch_zone := catcher.get_node("CatchZone") as Area3D
	check("from_collider(body) and from_collider(catch zone) give the cart",
			Handcart.from_collider(catcher) == catcher and Handcart.from_collider(catch_zone) == catcher)
	check("from_collider(floor) gives null", Handcart.from_collider(_floor) == null)
	var space := catcher.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(catcher.bed_center() + Vector3.UP * 3.0,
			catcher.bed_center() + Vector3.DOWN * 1.0, 1 | 256)
	down.collide_with_areas = true
	var zone_hit := space.intersect_ray(down)
	down.collide_with_areas = false
	var body_hit := space.intersect_ray(down)
	check("a ray down onto the bed hits the catch zone, then the body, both the cart's",
			not zone_hit.is_empty() and zone_hit.collider == catch_zone
			and Handcart.from_collider(zone_hit.collider) == catcher
			and not body_hit.is_empty() and Handcart.from_collider(body_hit.collider) == catcher,
			"zone %s, body %s" % [zone_hit.get("collider"), body_hit.get("collider")])


func _build_world() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_floor = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	_floor.add_child(shape)
	_world.add_child(_floor)


func _add_cart(at: Vector3, yaw: float) -> Handcart:
	var cart: Handcart = (load(CART_SCENE) as PackedScene).instantiate()
	cart.position = at
	cart.rotation.y = yaw
	_world.add_child(cart)
	return cart


func _add_package(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	_world.add_child(package)
	package.global_position = at
	return package


func _add_body(at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.6
	shape.shape = capsule
	shape.position = Vector3.UP * 0.8
	body.add_child(shape)
	_world.add_child(body)
	body.global_position = Vector3(at.x, 0.0, at.z)
	return body


## A point at ground level, [param distance] m out from slot [param slot]
## diagonally past its corner of the bed.
func _beside(cart: Handcart, slot: int, distance: float) -> Vector3:
	var marker := cart.get_node("Slot%d" % slot) as Node3D
	var local := marker.position
	var outward := Vector3(signf(local.x), 0.0, signf(local.z)).normalized()
	var point := cart.to_global(Vector3(local.x, 0.0, local.z) + outward * distance)
	return Vector3(point.x, cart.global_position.y, point.z)


## Launches a package from 4 m out past slot [param slot]'s corner, 1.5 m up,
## to come down on the top of the catch zone right over that slot.
func _launch_at(cart: Handcart, slot: int) -> Package:
	var zone := cart.get_node("CatchZone") as Area3D
	var zone_box := (zone.get_node("Shape") as CollisionShape3D).shape as BoxShape3D
	var zone_top := zone.global_position.y + zone_box.size.y * 0.5
	var marker := cart.get_node("Slot%d" % slot) as Node3D
	var target := Vector3(marker.global_position.x, zone_top, marker.global_position.z)
	var origin := _beside(cart, slot, 4.0) + Vector3.UP * 1.5
	var side := target - origin
	var flat := Vector2(side.x, side.z).length()
	var gravity := ThrowArc.default_gravity()
	var velocity := ThrowArc.launch_velocity(side, flat, 45.0, Vector3.ZERO, gravity, origin.y - zone_top)
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	_world.add_child(package)
	package.launch(origin, velocity)
	return package


func _is_stowed(p: Package) -> bool:
	return p != null and p.freeze and p.collision_layer == 0 and p.collision_mask == 0 \
			and not p.is_in_group(&"packages")


func _shape_count(body: Node) -> int:
	return body.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D).size()


func _half_height(package: Package) -> float:
	return _box_size(package).y * 0.5


func _box_size(package: Package) -> Vector3:
	var shape := package.get_node("Shape") as CollisionShape3D
	return (shape.shape as BoxShape3D).size


func _slot_names(cart: Handcart) -> String:
	return str(cart.packages().map(func(p: Package) -> String: return p.name if p else "-"))

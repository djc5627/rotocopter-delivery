extends GameTest
## Use with something in the open box in the arms (ElfThrow.tip_out): everything in
## it lands loose in a row ahead of the elf, apart, whichever way it faces, and the
## empty box stays in the arms. Nothing is thrown until the next press, which throws
## the empty box. Nothing lands inside something solid or past a fence the elf is up
## against. In the post office the items go to their bins.
##
## A bare world: the elf stands at the origin, driven by touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const POST_OFFICE_SCENE := "res://entities/post_office/post_office.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")
const JAR := preload("res://data/items/spore_jar.tres")
## In the box, in the order they went in.
const MIX: Array[DeliveryItem] = [LAMP, LOG, JAR]

var world: Node3D
var elf: Elf
var thrown: Array[Package] = []


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.package_thrown.connect(func(package: Package, _t: Dictionary) -> void: thrown.append(package))
	await wait_frames(3)
	for degrees: int in [0, 90, 180, 270, 45]:
		await _tips_out(degrees)
	await _holding_on()
	await _solid()
	await _fence()
	await _post_office()


func _tips_out(degrees: int) -> void:
	var label := "facing %d degrees" % degrees
	await _reset(degrees)
	var box := _carry_mix()
	await wait_frames(2)
	var sounds := Sfx.play_count(&"item_moved")
	await _tap()
	check("%s: the empty box stays in the arms" % label, elf.carried_package() == box and box.is_open_box()
			and box.count == 0 and thrown.is_empty(), "%d in it, %d thrown" % [box.count, thrown.size()])
	check("%s: with one item_moved" % label, Sfx.play_count(&"item_moved") == sounds + 1)
	# Past how long a package lies about by default.
	await wait_seconds(1.0)
	var items := _items()
	var stays := func(each: Package) -> bool: return each.loose_time() > 0.5 and each.lifetime == 0.0
	check("%s: what was in it lies loose" % label, _kinds(items) == MIX and items.all(stays), "%d items" % items.size())
	if items.size() != MIX.size():
		return
	var forward := flat(-elf.global_basis.z).normalized()
	var in_row := func(each: Package) -> bool:
		return absf(each.global_position.dot(forward) - elf.tip_out_distance) < 0.1
	check("%s: in a row ahead" % label, items.all(in_row), str(_places(items)))
	var in_reach := func(each: Package) -> bool:
		return elf.faces(each.global_position) and flat(each.global_position).length() < elf.pickup_range
	check("%s: all where the elf can grab them" % label, items.all(in_reach), str(_places(items)))
	check("%s: the first straight ahead" % label,
			flat(items[0].global_position).distance_to(forward * elf.tip_out_distance) < 0.1, str(items[0].global_position))
	check("%s: apart" % label, _closest(items) > Gathered.SPACING - 0.05, "%.2f m" % _closest(items))


## Holding on after tipping out does nothing more. The next press throws the box.
func _holding_on() -> void:
	await _reset()
	var box := _carry_mix()
	await wait_frames(2)
	elf.touch_use = true
	await wait_seconds(elf.whack_cooldown + 0.3)
	check("holding on, the box stays in the arms", elf.carried_package() == box and box.count == 0 and thrown.is_empty())
	elf.touch_use = false
	await wait_frames(2)
	await _tap()
	check("the next press throws the empty box", thrown == ([box] as Array[Package]) and not elf.is_carrying()
			and box.is_flying())
	check("and leaves the items", _items().size() == 3, "%d" % _items().size())


## With a block where the first would land, and a loose package where the second
## would, they land beside those.
func _solid() -> void:
	await _reset()
	var block := _block(Vector3(0.5, 1.0, 0.5), Vector3(0, 0.5, -elf.tip_out_distance), Elf.WORLD_LAYER)
	var lying := make_open_box(null, 0, Vector3(Gathered.SPACING, 0, -elf.tip_out_distance), world)
	_carry_mix()
	await wait_frames(3)
	check("setup: a spot is taken by something solid", _in_solid(Vector3(0, 0.25, -elf.tip_out_distance), Vector3.ONE * 0.1))
	await _tap()
	var items := _items()
	var in_the_open := func(each: Package) -> bool: return not _in_solid(each.global_position, _size(each))
	check("by a block, all 3 land outside it", items.size() == 3 and items.all(in_the_open), str(_places(items)))
	items.append(lying)
	check("apart from each other and what lies there", _closest(items) > Gathered.SPACING - 0.05,
			"%.2f m" % _closest(items))
	block.free()


## Up against a thin fence, the box in the arms reaches through it, but nothing
## lands on the other side.
func _fence() -> void:
	await _reset()
	var fence := _block(Vector3(8, 1, 0.05), Vector3(0, 0.5, -0.4), Elf.FENCES_LAYER)
	var box := _carry_mix()
	await wait_frames(3)
	check("setup: the box is through the fence", box.global_position.z < fence.position.z
			and elf.global_position.z > fence.position.z, "box at %s" % box.global_position)
	await _tap()
	var items := _items()
	var this_side := func(each: Package) -> bool: return each.global_position.z > fence.position.z
	check("at a fence, all 3 land on the elf's side", items.size() == 3 and items.all(this_side), str(_places(items)))
	fence.free()


## In the post office each goes to its own bin.
func _post_office() -> void:
	var office := add_scene(POST_OFFICE_SCENE, Vector3(2.4, 0, -0.9), world) as Node3D
	await _reset(180)
	var zone := (office.get_node(^"DepositZone") as DepositZone).zone
	var wood := office.get_node(^"WoodBin") as ItemBin
	var before := wood.stock()
	var box := _carry_mix()
	await wait_seconds(0.3)
	check("setup: carried there, it keeps its 3", box.count == 3 and zone.contains(elf.global_position)
			and zone.contains(Vector3(0, 0, elf.tip_out_distance)))
	await _tap()
	await wait_frames(3)
	var stocks: Array[int] = [(office.get_node(^"LampBin") as ItemBin).stock(),
			(office.get_node(^"SporeJarBin") as ItemBin).stock(), wood.stock() - before]
	check("tipped out in the post office, each goes to its bin", stocks == ([1, 1, 1] as Array[int])
			and _items().is_empty(), "lamps, jars and new logs %s, %d loose" % [stocks, _items().size()])
	check("and the empty box stays in the arms", elf.carried_package() == box and box.count == 0)
	# The end bins, where part of the row would land outside the zone, and at its left
	# edge facing out.
	var places := {"at the lamp bin": office.get_node(^"LampBin").global_position + Vector3(0, 0, 1.2),
			"at the wood bin": wood.global_position + Vector3(0, 0, 1.2),
			"at the edge, facing out": office.to_global(Vector3(-4.6, 0, 1.4))}
	for label: String in places:
		await _reset(90 if label.contains("edge") else 0)
		elf.global_position = places[label]
		var had := _stock(office)
		_carry_mix()
		await wait_frames(3)
		check("setup: %s, in the zone" % label, zone.contains(elf.global_position))
		await _tap()
		await wait_frames(3)
		check("%s, all 3 go to their bins" % label, _stock(office) == had + 3 and _items().is_empty(),
				"%d in, left at %s" % [_stock(office) - had, _places(_items())])
	office.free()


## How much all of [param office]'s bins hold.
func _stock(office: Node3D) -> int:
	var total := 0
	for bin: ItemBin in office.find_children("*", "ItemBin", true, false):
		total += bin.stock()
	return total


## An open box of MIX in the elf's arms.
func _carry_mix() -> Package:
	var box := make_open_box(null, 0, Vector3(20, 0, 20), world)
	for item in MIX:
		box.take_in(item)
	elf._pick_up(box)
	return box


## The loose items on the ground, in the order they landed.
func _items() -> Array[Package]:
	var found: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and package.is_item() and not package.is_queued_for_deletion():
			found.append(package)
	return found


func _kinds(things: Array[Package]) -> Array[DeliveryItem]:
	var kinds: Array[DeliveryItem] = []
	for thing in things:
		kinds.append(thing.item)
	return kinds


func _places(things: Array[Package]) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for thing in things:
		places.append(thing.global_position)
	return places


## The least flat distance between any two of [param things].
func _closest(things: Array[Package]) -> float:
	var closest := INF
	for i in things.size():
		for k in i:
			closest = minf(closest, flat(things[i].global_position - things[k].global_position).length())
	return closest


func _size(package: Package) -> Vector3:
	return ((package.get_node(^"Shape") as CollisionShape3D).shape as BoxShape3D).size


## Whether a box of [param size] at [param at] is in something solid (not the floor).
func _in_solid(at: Vector3, size: Vector3) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, 0.1, size.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.4, at.z))
	query.collision_mask = Gathered.SOLID_LAYERS
	return not world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _block(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	world.add_child(body)
	return body


func _tap() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Empty-handed at the origin, turned [param degrees] from -Z, nothing lying about.
func _reset(degrees := 0) -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(elf.whack_cooldown + 0.1)
	elf.global_position = Vector3.ZERO
	elf.velocity = Vector3.ZERO
	elf.rotation.y = deg_to_rad(degrees)
	thrown.clear()
	await wait_frames(2)

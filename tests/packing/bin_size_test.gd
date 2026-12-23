extends GameTest
## ItemBin.size_scale: at 1.5 every part of a bin (holder, sign, crate, copy on
## top, count, harvest ring height, where deposits go in and what it collides
## with) is 1.5 times bigger and as much further from its origin, whether it's
## set before or after the bin is ready and when the holder is made anew. The
## body itself is never scaled and its shape is the bin's own. At 1 the spore
## patch is just as its scene has it. An elf walks up to a big bin, takes from
## it and tips a box out by it, into it.
##
## In a bare world with its own bins, DepositZone and elf: no post office.

const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const CRATE := preload("res://entities/post_office/holders/crate.tscn")
const RACK := preload("res://entities/post_office/holders/rack.tscn")
const BIG := 1.5
## Where the elf starts walking to the bin at the origin, from the side.
const START := Vector3(-3.0, 0, 0)

var world: Node3D


func run() -> void:
	world = make_world()
	await _with_holder()
	await _plain()
	await _shapes()
	await _patch()
	await _elf()


## A crate and a sign: set before and after ready, then with both made anew.
func _with_holder() -> void:
	var normal := _bin(1.0, CRATE)
	var before := _bin(BIG, CRATE)
	var after := _bin(1.0, CRATE)
	await wait_frames(2)
	after.harvest_ring()
	after.size_scale = BIG
	await wait_frames(2)
	_compare("set before ready", normal, before, BIG)
	_compare("set after ready", normal, after, BIG)

	for bin: ItemBin in [normal, before]:
		bin.item = FISHBOWL
		bin.holder = RACK
	await wait_frames(2)
	_compare("holder made anew", normal, before, BIG)
	before.size_scale = 0.5
	before.size_scale = 1.0
	await wait_frames(2)
	_compare("back at 1", normal, before, 1.0)
	for bin: ItemBin in [normal, before, after]:
		bin.free()


## No holder: the crate with a copy on top and the count.
func _plain() -> void:
	var normal := _bin(1.0)
	var big := _bin(BIG)
	await wait_frames(2)
	_compare("plain crate", normal, big, BIG)
	for bin: ItemBin in [normal, big]:
		bin.model_scale = 2.0
	await wait_frames(2)
	_compare("plain crate, new model_scale", normal, big, BIG)
	normal.free()
	big.free()


## Checks every part of [param big] is [param times] the size it is on
## [param normal], and as many times further from the bin's origin.
func _compare(label: String, normal: ItemBin, big: ItemBin, times: float) -> void:
	var parts := _parts(normal)
	var big_parts := _parts(big)
	check("%s: both have the same parts" % label, parts.keys() == big_parts.keys() and parts.size() >= 3,
			"%s, %s" % [parts.keys(), big_parts.keys()])
	for part: String in parts:
		var was: AABB = parts[part]
		var now: AABB = big_parts.get(part, AABB())
		check("%s: %s is %.1f times as big" % [label, part, times], was.size.length() > 0.05
				and now.position.distance_to(was.position * times) < 0.01
				and now.size.distance_to(was.size * times) < 0.01, "%s, was %s" % [now, was])
	var top := normal.to_local(normal.top_position())
	var big_top := big.to_local(big.top_position())
	check("%s: deposits go in %.1f times as high" % [label, times], top.y > 0.1
			and big_top.is_equal_approx(top * times), "%s, was %s" % [big_top, top])
	var ring := normal.harvest_ring().height
	check("%s: the harvest ring is %.1f times as high" % [label, times],
			is_equal_approx(big.harvest_ring().height, ring * times),
			"%.2f m, was %.2f m" % [big.harvest_ring().height, ring])
	check("%s: the body isn't scaled" % label, _shape(big).global_basis.is_equal_approx(Basis.IDENTITY),
			str(_shape(big).global_basis))


## Bins of different sizes don't change each other's shape.
func _shapes() -> void:
	var big := _bin(BIG)
	var normal := _bin(1.0)
	var bigger := _bin(1.0)
	await wait_frames(2)
	bigger.size_scale = 2.0
	var original := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	var built := (_shape(original).shape as BoxShape3D).size
	check("no two sizes share a shape", _shape(big).shape != _shape(normal).shape
			and _shape(big).shape != _shape(bigger).shape and _shape(normal).shape != _shape(bigger).shape)
	for bin: ItemBin in [big, normal, bigger]:
		var size := (_shape(bin).shape as BoxShape3D).size
		check("a bin at %.1f is that many times the crate" % bin.size_scale,
				size.is_equal_approx(built * bin.size_scale), "%s, scene's %s" % [size, built])
	for bin: ItemBin in [original, big, normal, bigger]:
		bin.free()


## At 1 the spore patch is as its scene has it; at 1.5 all of it grows, and its
## cylinder with it.
func _patch() -> void:
	var scene := load(PATCH_SCENE) as PackedScene
	var built := scene.instantiate() as ItemBin
	var patch := add_scene(PATCH_SCENE, Vector3.ZERO, world) as ItemBin
	await wait_frames(2)
	var moved: Array[String] = []
	var seen := 0
	for node in built.find_children("*", "Node3D", true, false):
		var path := built.get_path_to(node)
		# The model's scale has always come from model_scale.
		if path == ^"Model":
			continue
		seen += 1
		if (node as Node3D).transform != (patch.get_node(path) as Node3D).transform:
			moved.append(str(path))
	check("at 1 nothing in the spore patch has moved", seen > 10 and moved.is_empty(), "%s of %d" % [moved, seen])
	check("at 1 it keeps the scene's own shape", _shape(patch).shape == _shape(built).shape)
	built.free()

	var big := scene.instantiate() as ItemBin
	big.size_scale = BIG
	world.add_child(big)
	await wait_frames(2)
	_compare("spore patch", patch, big, BIG)
	patch.free()
	big.free()


## An elf walks into the side of a stored 1.5 bin, takes a lamp from there, and
## then tips a box of them out by it.
func _elf() -> void:
	var office := Node3D.new()
	world.add_child(office)
	var zone := SafeZone.new()
	zone.size = Vector2(4.0, 4.0)
	office.add_child(zone)
	var deposit := DepositZone.new()
	deposit.zone = zone
	office.add_child(deposit)
	var bin := _bin(BIG, CRATE, office)
	bin.deposit(2)
	var elf := add_scene(ELF_SCENE, START, world) as Elf
	await wait_frames(3)

	elf.touch_move = Vector2.RIGHT
	await wait_seconds(1.5)
	elf.touch_move = Vector2.ZERO
	await wait_frames(5)
	var radius := ((elf.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D).shape
			as CapsuleShape3D).radius
	var side := (_shape(bin).shape as BoxShape3D).size.x * 0.5
	check("the elf is stopped by the big bin's side", side > 0.6
			and absf(-elf.global_position.x - (side + radius)) < 0.08,
			"at %s, side %.2f m out, elf %.2f m" % [elf.global_position, side, radius])
	elf.touch_grab = true
	await wait_frames(3)
	elf.touch_grab = false
	await wait_frames(3)
	var carried := elf.carried_package()
	check("it takes one from there", carried != null and carried.item == LAMP and bin.stock() == 1,
			"carrying %s, %d left" % [carried, bin.stock()])
	if carried:
		carried.free()

	elf.global_position = START
	await wait_frames(2)
	var box := make_open_box(LAMP, 3, START, world)
	elf._pick_up(box)
	await wait_frames(5)
	check("setup: outside, the box keeps its 3", box.count == 3, "%d" % box.count)
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(1.5)
	elf.touch_move = Vector2.ZERO
	check("setup: carried up to it, the box still has its 3", box.count == 3 and zone.contains(elf.global_position),
			"%d in it, elf at %s" % [box.count, elf.global_position])
	elf.touch_use = true
	var landed := await until(func() -> bool: return bin.stock() == 4, 1.0)
	elf.touch_use = false
	check("a box tipped out by it goes in", landed and box.count == 0 and elf.carried_package() == box, "%d in it, bin %d" % [box.count, bin.stock()])


func _bin(size: float, holder: PackedScene = null, parent: Node = world) -> ItemBin:
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = LAMP
	bin.stored = true
	bin.holder = holder
	bin.size_scale = size
	parent.add_child(bin)
	return bin


func _shape(bin: ItemBin) -> CollisionShape3D:
	return bin.get_node(^"Body/Shape") as CollisionShape3D


## The box round each part of [param bin] that shows, in the bin's space, by
## name, and round its shape. The holder, sign and count are among them.
func _parts(bin: ItemBin) -> Dictionary[String, AABB]:
	var parts: Dictionary[String, AABB] = {}
	for child in bin.get_children():
		var part := child as Node3D
		if part == null or part.top_level or part is PhysicsBody3D or not part.visible:
			continue
		var boxes: Array[AABB] = []
		_collect(part, bin, boxes)
		if not boxes.is_empty():
			parts[part.name] = boxes.reduce(func(all: AABB, each: AABB) -> AABB: return all.merge(each))
	var shape := _shape(bin)
	var size := Vector3.ZERO
	if shape.shape is BoxShape3D:
		size = (shape.shape as BoxShape3D).size
	elif shape.shape is CylinderShape3D:
		var cylinder := shape.shape as CylinderShape3D
		size = Vector3(cylinder.radius * 2.0, cylinder.height, cylinder.radius * 2.0)
	parts["Shape"] = bin.global_transform.affine_inverse() * shape.global_transform * AABB(-size * 0.5, size)
	return parts


func _collect(node: Node3D, bin: ItemBin, into: Array[AABB]) -> void:
	if not node.visible:
		return
	if node is GeometryInstance3D and (node as GeometryInstance3D).get_aabb().has_surface():
		into.append(bin.global_transform.affine_inverse() * node.global_transform * (node as GeometryInstance3D).get_aabb())
	# The sign's sticker and number are internal.
	for child in node.get_children(true):
		if child is Node3D:
			_collect(child as Node3D, bin, into)

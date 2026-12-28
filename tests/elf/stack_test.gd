extends GameTest
## An elf carrying a stack of packages (Elf.carried_packages): standing still at the shelf,
## press after press of Grab lifts them off it one on another, up to stack_size, and puts
## them back one at a time; on open ground it sets them down the same way. One it just
## put down isn't for its Grab until it's been out of the cone or out of reach. Items and
## open boxes don't stack, a nearer free slot wins over a package further off, and what's
## outlined is what the press is for. A hit scatters two or more, loses none and leaves a
## single one in the arms; a knock-out drops them all. Nothing in the arms, at whatever
## height, is a beetle's, the water's or lost.
##
## A bare world: the elf at the origin facing -Z, driven with touch_grab.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const AHEAD := Vector3(0, 0, -1.0)
const PARKED := Vector3(20, 0, 20)
## The shelf's middle slot, of 5, in front of the elf.
const MIDDLE := 2

var world: Node3D
var elf: Elf
var shelf: PackageCounter


func run() -> void:
	world = make_world()
	await _reset()
	await _shelf_there_and_back(3)
	await _shelf_there_and_back(5)
	await _ground()
	await _turning_away()
	await _only_packages()
	await _nearer_first()
	await _hit(3)
	await _hit(2)
	await _hit(1)
	await _knocked_out()
	await _left_alone()
	await _one_freed()


## [param count] packages on the shelf: three presses lift three, a fourth doesn't take
## another, and three put three back.
func _shelf_there_and_back(count: int) -> void:
	await _reset(true)
	var first: int = MIDDLE - floori(count / 2.0)
	for i in count:
		shelf.place(_package(), first + i)
	await wait_frames(2)
	var label := "%d on the shelf" % count
	for i in 3:
		var target := elf.shown_grab_target()
		await _press()
		check("%s: press %d lifts the one outlined" % [label, i + 1], elf.carried_packages().size() == i + 1
				and elf.carried_package() == target, "%d in the arms" % elf.carried_packages().size())
	var stack := elf.carried_packages()
	check("%s: one on another, frozen" % label, stack[0].global_position.y < stack[1].global_position.y - 0.3
			and stack[1].global_position.y < stack[2].global_position.y - 0.3
			and stack.all(func(each: Package) -> bool: return each.freeze and each.in_arms and each.collision_layer == 0))
	check("%s: it walks as with one" % label, is_equal_approx(elf.top_speed(), elf.walk_speed * elf.carry_speed_scale))
	for i in 3:
		await _press()
		check("%s: press %d puts the top one back" % [label, i + 1],
				elf.carried_packages() == stack.slice(0, 2 - i) and shelf.slot_of(stack[2 - i]) >= 0,
				"%d in the arms, on slot %d" % [elf.carried_packages().size(), shelf.slot_of(stack[2 - i])])


func _ground() -> void:
	await _reset()
	var stack := await _give(3)
	var fourth := _package(AHEAD)
	await wait_frames(2)
	check("with three, a fourth isn't outlined", elf.shown_grab_target() == null, str(elf.shown_grab_target()))
	fourth.free()
	for i in 3:
		await _press()
		check("on the ground, press %d sets the top one down" % (i + 1), elf.carried_packages() == stack.slice(0, 2 - i)
				and stack[2 - i].loose_time() >= 0.0 and not stack[2 - i].in_arms and stack[2 - i].collision_layer != 0,
				"%d in the arms" % elf.carried_packages().size())
	await _press()
	check("a fourth press takes none up again", not elf.is_carrying() and elf.shown_grab_target() == null)


func _turning_away() -> void:
	await _reset()
	var stack := await _give(1)
	await _press()
	var spot := stack[0].global_position
	check("setup: it's down, in front", elf.faces(spot) and not elf.is_carrying())
	elf.rotation.y = PI
	await wait_frames(2)
	elf.rotation.y = 0.0
	await wait_frames(2)
	check("after turning away and back it's outlined", elf.shown_grab_target() == stack[0])
	await _press()
	check("and a press takes it up", elf.carried_packages() == stack)
	await _press()
	elf.global_position = Vector3(0, 0, 3)
	await wait_frames(2)
	elf.global_position = Vector3.ZERO
	await wait_frames(2)
	await _press()
	check("the same after walking away and back", elf.carried_packages() == stack)


func _only_packages() -> void:
	for kind: String in ["an item", "an open box"]:
		await _reset()
		await _give(1)
		var thing := _package(AHEAD) if kind == "an item" else make_open_box(LAMP, 1, AHEAD, world)
		if kind == "an item":
			thing.packed = false
		await wait_frames(2)
		await _press()
		check("%s doesn't go on a package" % kind, not elf.is_carrying() and not thing.in_arms)
		await _reset()
		elf._pick_up(thing if is_instance_valid(thing) else _thing(kind))
		_package(AHEAD)
		await wait_frames(2)
		await _press()
		check("a package doesn't go on %s" % kind, elf.carried_packages().size() < 2
				and not (elf.is_carrying() and elf.carried_package().is_sealed()))


## A free slot and a package on the ground: the nearer is outlined, and wins.
func _nearer_first() -> void:
	for near_package: bool in [true, false]:
		await _reset(true)
		for i in shelf.slot_count:
			if i != MIDDLE:
				shelf.place(make_open_box(null, 0, PARKED, world), i)
		await _give(1)
		var other := _package(Vector3(0.55, 0, -0.45) if near_package else Vector3(0.7, 0, -1.05))
		await wait_frames(2)
		var wanted: Node3D = other if near_package else shelf.slot_node(MIDDLE)
		check("the nearer is outlined (%s)" % wanted.name, elf.shown_grab_target() == wanted, str(elf.shown_grab_target()))
		await _press()
		check("and it's what the press is for", elf.carried_packages().size() == (2 if near_package else 0),
				"%d in the arms" % elf.carried_packages().size())


func _hit(count: int) -> void:
	await _reset()
	var stack := await _give(count)
	elf.hearts().hit(1, Vector3.RIGHT)
	await wait_seconds(1.5)
	if count == 1:
		check("a hit leaves a single package in the arms", elf.carried_packages() == stack)
		return
	check("a hit knocks all %d out of the arms" % count, not elf.is_carrying())
	check("all %d lie loose, none lost" % count, stack.all(func(each: Package) -> bool:
			return is_instance_valid(each) and each.loose_time() >= 0.0 and not each.in_arms and each.global_position.y < 0.5))
	var near := INF
	for a in stack:
		var away := flat(a.global_position).length()
		check("one landed about drop_distance off", absf(away - elf.hearts().drop_distance) < 0.6 and a.global_position.x > 0.0,
				"%.2f m, at %s" % [away, a.global_position])
		for b in stack:
			if a != b:
				near = minf(near, flat(a.global_position - b.global_position).length())
	check("fanned out, not on each other", near > 0.6, "%.2f m apart" % near)


func _knocked_out() -> void:
	await _reset()
	var stack := await _give(3)
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.RIGHT)
	await wait_seconds(1.5)
	check("a knock-out drops all three", not elf.is_carrying() and stack.all(func(each: Package) -> bool:
			return is_instance_valid(each) and each.loose_time() >= 0.0))


## In the arms, none of the three is loose for a beetle, a pond or the lost packages.
func _left_alone() -> void:
	await _reset()
	var stack := await _give(3)
	check("no beetle goes for any of them", Pest.loose_packages(self).is_empty(), str(Pest.loose_packages(self)))
	check("nor does another elf", elf.reach().loose_packages().is_empty())
	check("nor the water", stack.all(func(each: Package) -> bool:
			# Not only because it's frozen.
			each.freeze = false
			var adrift := Creek.is_adrift(each)
			each.freeze = true
			return not adrift))
	shelf = add_scene(COUNTER_SCENE, PARKED, world) as PackageCounter
	var lost := LostPackages.new()
	lost.board_area = Rect2(50, 50, 1, 1)
	lost.return_delay = 0.2
	lost.counter = shelf
	world.add_child(lost)
	await wait_seconds(0.5)
	check("nor are they lost, out of the board's area", elf.carried_packages() == stack
			and stack.all(func(each: Package) -> bool: return shelf.slot_of(each) < 0))
	elf.knock_carried_loose(Vector3.RIGHT, 1.5)
	await wait_seconds(1.5)
	check("setup: loose there, they would be", stack.all(func(each: Package) -> bool: return shelf.slot_of(each) >= 0))
	lost.free()


## The top one gone some other way leaves the rest in the arms.
func _one_freed() -> void:
	await _reset()
	var stack := await _give(3)
	stack[2].free()
	check("with the top one freed the next is on top", elf.carried_package() == stack[1]
			and elf.carried_packages().size() == 2)
	await _press()
	check("and is what's set down", elf.carried_package() == stack[0] and stack[1].loose_time() >= 0.0)


func _give(count: int) -> Array[Package]:
	for i in count:
		elf._pick_up(_package())
	await wait_frames(2)
	return elf.carried_packages()


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)


func _thing(kind: String) -> Package:
	if kind == "an open box":
		return make_open_box(LAMP, 1, PARKED, world)
	var item := _package()
	item.packed = false
	return item


## A sealed lamp, lying loose at [param at].
func _package(at := PARKED) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = LAMP
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## A new elf at the origin facing -Z, nothing else, and the shelf in front if asked for.
func _reset(with_shelf := false) -> void:
	if elf:
		elf.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	if shelf:
		shelf.free()
		shelf = null
	if with_shelf:
		shelf = (load(COUNTER_SCENE) as PackedScene).instantiate() as PackageCounter
		# As at the post office.
		shelf.slot_count = 5
		shelf.slot_spacing = 0.9
		shelf.position = AHEAD
		world.add_child(shelf)
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)

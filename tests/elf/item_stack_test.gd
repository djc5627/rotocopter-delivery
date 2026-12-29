extends GameTest
## An elf carrying a stack of loose items, of any mix (Elf.can_stack_item): one Grab lifts
## every one in reach that fits, in front first and then nearest, more off the ground go
## on top, and each press at a bin takes one more, up to stack_size. One more press sets them
## all down again. Items never go on a package, nor packages on items. One being
## eaten stays. Use throws the top one. A hit scatters two or more, loses none and leaves a
## single one in the arms. It walks as with one.
##
## A bare world: the elf at the origin facing -Z, driven with touch_grab and touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")
const FISHBOWL := preload("res://data/items/fishbowl.tres")
const PARKED := Vector3(20, 0, 20)
## In front of the elf and in reach, nearest first.
const SPOTS: Array[Vector3] = [Vector3(0, 0, -0.5), Vector3(0.4, 0, -0.7), Vector3(-0.4, 0, -0.95), Vector3(0.2, 0, -1.25)]

var world: Node3D
var elf: Elf


func run() -> void:
	world = make_world()
	await _off_the_ground()
	await _behind()
	await _on_top()
	await _put_down()
	await _from_a_bin()
	await _not_with_packages()
	await _being_eaten()
	await _thrown()
	for count: int in [3, 2, 1]:
		await _hit(count)
	await _knocked_out()
	await _rests_on_the_one_below()


## Each model stands on the one under it, whatever they are.
func _rests_on_the_one_below() -> void:
	for kinds: Array in [[LOG, LOG, LOG], [FISHBOWL, LOG, LAMP], [LAMP, FISHBOWL, LOG], [LOG, LAMP, FISHBOWL]]:
		await _reset()
		for kind: DeliveryItem in kinds:
			elf._pick_up(_item(kind))
		var stack := elf.carried_packages()
		var worst := 0.0
		for i in range(1, 3):
			var under := stack[i - 1].transform * stack[i - 1].held_bounds()
			var over := stack[i].transform * stack[i].held_bounds()
			worst = maxf(worst, absf(over.position.y - under.end.y))
		check("no gap in %s" % [kinds.map(func(kind: DeliveryItem) -> StringName: return kind.id)], worst < 0.05,
				"%.3f m" % worst)


func _off_the_ground() -> void:
	await _reset()
	var kinds: Array[DeliveryItem] = [LOG, FISHBOWL, LAMP, LOG]
	var lying: Array[Package] = []
	for i in 4:
		lying.append(_item(kinds[i], SPOTS[i]))
	await wait_frames(2)
	check("the nearest is outlined", elf.shown_grab_target() == lying[0], str(elf.shown_grab_target()))
	var sounds := Sfx.play_count(&"item_moved")
	await _press()
	check("one press lifts the nearest three, the nearest at the bottom", elf.carried_packages() == lying.slice(0, 3),
			"%d in the arms" % elf.carried_packages().size())
	check("with one sound", Sfx.play_count(&"item_moved") == sounds + 1)
	check("a fourth is left", lying[3].loose_time() >= 0.0 and not lying[3].in_arms)
	check("it walks as with one", is_equal_approx(elf.top_speed(), elf.walk_speed * elf.carry_speed_scale))
	var stack := elf.carried_packages()
	check("one on another", stack[0].global_position.y < stack[1].global_position.y - 0.1
			and stack[1].global_position.y < stack[2].global_position.y - 0.1)
	check("with three the fourth isn't outlined", elf.shown_grab_target() == null, str(elf.shown_grab_target()))


func _behind() -> void:
	await _reset()
	var behind := _item(LOG, Vector3(0, 0, 0.7))
	var other := _item(LOG, Vector3(0.4, 0, 0.9))
	await wait_frames(2)
	await _press()
	check("those behind are taken together too", elf.carried_packages() == ([behind, other] as Array[Package]))
	# All round, as spores land: three in one go, whichever way it faces.
	for turn in 8:
		await _reset()
		elf.rotation.y = TAU * turn / 8.0
		for i in 3:
			_item(LOG, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 0.9)
		await wait_frames(2)
		await _press()
		check("three round it are taken in one go, turned %d degrees" % (45 * turn), elf.carried_packages().size() == 3,
				"%d in the arms" % elf.carried_packages().size())


func _on_top() -> void:
	await _reset()
	elf._pick_up(_item(LAMP))
	var held := elf.carried_package()
	var a := _item(LOG, SPOTS[1])
	var b := _item(LOG, SPOTS[0])
	var c := _item(LOG, SPOTS[2])
	await wait_frames(2)
	await _press()
	check("holding one, a press puts the nearest two that fit on top",
			elf.carried_packages() == ([held, b, a] as Array[Package]) and not c.in_arms,
			"%d in the arms" % elf.carried_packages().size())


func _put_down() -> void:
	await _reset()
	for i in 3:
		elf._pick_up(_item(LOG))
	await wait_frames(2)
	var stack := elf.carried_packages()
	await _press()
	check("a press sets all three down", not elf.is_carrying() and stack.all(func(each: Package) -> bool:
			return each.loose_time() >= 0.0 and each.global_position.y < 0.5), "%d in the arms" % elf.carried_packages().size())
	await _press()
	check("the next takes all three up again", elf.carried_packages().size() == 3,
			"%d in the arms" % elf.carried_packages().size())


func _from_a_bin() -> void:
	await _reset()
	var bin := _bin(LAMP, 5)
	elf._pick_up(_item(LOG))
	await wait_frames(2)
	for i in 2:
		check("the bin is outlined (%d in the arms)" % (i + 1), elf.shown_grab_target() == bin, str(elf.shown_grab_target()))
		await _press()
		check("a press takes one more out of it", elf.carried_packages().size() == i + 2 and bin.stock() == 4 - i
				and elf.carried_package().item == LAMP, "%d in the arms, %d left" % [elf.carried_packages().size(), bin.stock()])
	await _press()
	check("a fourth press sets them down, and takes none", not elf.is_carrying() and bin.stock() == 3,
			"%d in the arms, %d left" % [elf.carried_packages().size(), bin.stock()])
	bin.free()
	await _reset()
	bin = _bin(LAMP, 0)
	elf._pick_up(_item(LOG))
	await wait_frames(2)
	await _press()
	check("at an empty one it's set down", not elf.is_carrying())
	bin.free()


func _not_with_packages() -> void:
	for package_first: bool in [true, false]:
		await _reset()
		var held := _item(LAMP)
		var lying := _item(LAMP, SPOTS[2])
		(held if package_first else lying).packed = true
		elf._pick_up(held)
		await wait_frames(2)
		await _press()
		check("%s: set down, not stacked" % ("an item on a package" if package_first else "a package on an item"),
				not elf.is_carrying() and not lying.in_arms and held.loose_time() >= 0.0)
	await _reset()
	var bin := _bin(LAMP, 2)
	var package := _item(LAMP)
	package.packed = true
	elf._pick_up(package)
	await wait_frames(2)
	await _press()
	check("nor is one from a bin put on a package", not elf.is_carrying() and bin.stock() == 2)
	bin.free()


func _being_eaten() -> void:
	await _reset()
	var eaten := _item(LOG, SPOTS[0])
	var other := _item(LOG, SPOTS[1])
	eaten.start_eating(world)
	await wait_frames(2)
	await _press()
	check("one being eaten stays", elf.carried_packages() == ([other] as Array[Package]) and not eaten.in_arms)


func _thrown() -> void:
	await _reset()
	for i in 3:
		elf._pick_up(_item(LOG))
	await wait_frames(2)
	var stack := elf.carried_packages()
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	check("Use throws the top one", elf.carried_packages() == stack.slice(0, 2) and stack[2].is_flying())
	await wait_seconds(1.5)
	check("which lands about free_throw_distance off", absf(-stack[2].global_position.z - elf.free_throw_distance) < 1.0
			and stack[2].loose_time() >= 0.0, str(stack[2].global_position))


func _hit(count: int) -> void:
	await _reset()
	for i in count:
		elf._pick_up(_item(LOG))
	await wait_frames(2)
	var stack := elf.carried_packages()
	elf.hearts().hit(1, Vector3.RIGHT)
	await wait_seconds(1.5)
	if count == 1:
		check("a hit leaves a single item in the arms", elf.carried_packages() == stack)
		return
	check("a hit knocks all %d out of the arms, and none is lost" % count, not elf.is_carrying()
			and stack.all(func(each: Package) -> bool:
			return is_instance_valid(each) and each.loose_time() >= 0.0 and not each.in_arms and each.global_position.y < 0.5))


func _knocked_out() -> void:
	await _reset()
	elf._pick_up(_item(LOG))
	var held := elf.carried_package()
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.RIGHT)
	await wait_seconds(1.5)
	check("a knock-out drops even one", not elf.is_carrying() and held.loose_time() >= 0.0)


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
	await after_grab()


## A stored bin of [param item] in front, with [param stock] in it.
func _bin(item: DeliveryItem, stock: int) -> ItemBin:
	var bin := (load(BIN_SCENE) as PackedScene).instantiate() as ItemBin
	bin.item = item
	bin.stored = true
	bin.start_stock = stock
	bin.position = Vector3(0, 0, -1.0)
	world.add_child(bin)
	return bin


## A loose [param item] lying at [param at].
func _item(item: DeliveryItem, at := PARKED) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = item
	package.packed = false
	package.lifetime = 0.0
	package.position = at + Vector3.UP * 0.23
	world.add_child(package)
	package.release()
	return package


## A new elf at the origin facing -Z, and nothing else.
func _reset() -> void:
	if elf:
		elf.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)

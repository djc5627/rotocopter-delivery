extends GameTest
## Throwing an item near an open box (Package.box_pull_range): it goes into the
## nearest one it fits, on the ground or in a teammate's arms, whether it lands near it or flies
## past it. Whatever is in the box. Not into a full one, one out of range, or one
## behind the thrower, and a thrown box never goes into another.
##
## A bare world: the elf stands at the origin facing -Z, driven by touch buttons.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const LOG := preload("res://data/items/log.tres")

var world: Node3D
var elf: Elf
var pull: float


func run() -> void:
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	await wait_frames(3)
	var land := Vector3.FORWARD * elf.free_throw_distance
	var probe := _log()
	pull = probe.box_pull_range
	probe.free()

	await _case("an empty box where it lands", [[null, 0, land]], 0)
	await _case("a box to the side of where it lands", [[LOG, 1, land + Vector3.RIGHT * (pull - 0.3)]], 0)
	await _case("a box past where it lands", [[LOG, 2, land + Vector3.FORWARD * (pull - 0.4)]], 0)
	await _case("a box it flies past", [[null, 0, Vector3(0.5, 0, -1.6)]], 0)
	await _case("the nearer of two boxes", [[null, 0, land + Vector3.RIGHT * 1.2], [null, 0, land + Vector3.LEFT * 0.6]], 1)
	await _case("the box it fits, past a full one", [[LOG, 3, land], [LOG, 1, land + Vector3.RIGHT]], 1)
	await _case("a box of another kind", [[LAMP, 1, land]], 0)
	await _case("a box out of range", [[null, 0, land + Vector3.RIGHT * (pull + 0.6)]], -1)
	await _case("a box behind the elf", [[null, 0, Vector3(0, 0, 1.0)]], -1)
	await _off_the_ground(land)
	await _thrown_box(land)
	await _to_a_teammate("a teammate's empty box", null, 0, land, true)
	await _to_a_teammate("a teammate's box of logs", LOG, 2, land + Vector3.RIGHT, true)
	await _to_a_teammate("a teammate's full box", LOG, 3, land, false)
	await _to_a_teammate("a teammate's box of lamps", LAMP, 1, land, true)
	await _to_a_teammate("a teammate too far off", null, 0, land + Vector3.RIGHT * (pull + 1.5), false)


## Throws a log with [param boxes] ([item, count, where]) about. It should go
## into the box at index [param into], or into none (-1).
func _case(label: String, boxes: Array, into: int) -> void:
	await _reset()
	var made: Array[Package] = []
	for box: Array in boxes:
		made.append(make_open_box(box[0], box[1], box[2] + Vector3.UP * 0.1, world))
	await wait_seconds(0.5)
	var thrown := _log()
	elf._pick_up(thrown)
	await _tap_use()
	await wait_seconds(2.0)
	for i in made.size():
		var expected: int = boxes[i][1] + (1 if i == into else 0)
		check("%s: box %d holds %d" % [label, i, expected], made[i].count == expected, "%d" % made[i].count)
	if into >= 0:
		check("%s: the log is in it" % label, not is_instance_valid(thrown) and made[into].contents().back() == LOG)
	else:
		check("%s: the log lies loose" % label, is_instance_valid(thrown) and thrown.loose_time() > 0.0)


## By presses: Grab a log off the ground, then Use throws it into the box.
func _off_the_ground(land: Vector3) -> void:
	await _reset()
	var box := make_open_box(null, 0, land + Vector3.UP * 0.1, world)
	var lying := _log()
	world.add_child(lying)
	lying.global_position = Vector3(0, 0.2, -0.8)
	lying.release()
	await wait_seconds(0.5)
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
	check("setup: Grab takes the log off the ground", elf.carried_package() == lying)
	await _tap_use()
	await wait_seconds(2.0)
	check("a log grabbed off the ground and thrown goes in the box", box.count == 1 and box.item == LOG
			and not is_instance_valid(lying), "%d in it" % box.count)


func _thrown_box(land: Vector3) -> void:
	await _reset()
	var box := make_open_box(null, 0, land + Vector3(0.8, 0.1, 0), world)
	var thrown := make_open_box(LOG, 2, Vector3.ZERO, world)
	elf._pick_up(thrown)
	await _tap_use()
	await wait_seconds(2.0)
	check("a thrown box keeps its items", is_instance_valid(thrown) and thrown.count == 2 and box.count == 0)


## Throws a log towards a second elf at [param at], who faces the thrower with a
## box in the arms.
func _to_a_teammate(label: String, item: DeliveryItem, count: int, at: Vector3, caught: bool) -> void:
	await _reset()
	var mate := add_scene(ELF_SCENE, at, world) as Elf
	mate.player_index = 2
	mate.rotation.y = PI
	await wait_frames(2)
	var box := make_open_box(item, count, Vector3(0, 0, 20), world)
	mate._pick_up(box)
	var thrown := _log()
	elf._pick_up(thrown)
	await wait_frames(2)
	await _tap_use()
	await wait_seconds(2.0)
	check("%s: %s" % [label, "it catches the log" if caught else "it's left alone"],
			box.count == count + (1 if caught else 0) and is_instance_valid(thrown) != caught, "%d in it" % box.count)
	check("%s: they still carry it" % label, mate.carried_package() == box)
	mate.free()


func _log() -> Package:
	return ItemBin.make_item(LOG, load(PACKAGE_SCENE) as PackedScene, 0.0)


func _tap_use() -> void:
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_use = false
	await wait_frames(2)


## Empty-handed at the origin facing -Z, out of any cooldown, nothing lying about.
func _reset() -> void:
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(elf.whack_cooldown + 0.1)
	elf.global_position = Vector3.ZERO
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0
	await wait_frames(2)

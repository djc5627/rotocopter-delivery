extends GameTest
## Packing at the real post office, by one elf's presses: a log and a fishbowl fetched from
## their bins and put on the stump become a Fish Stump with one hold of Use, and the
## package can be lifted. On a shelf slot they only wait. A stack of a whole recipe is fetched with one press at each bin.
##
## Undoing a pile: lifted, it goes back in the bins with one Grab at any of them, each thing in
## its own; or, from the front of the shelf, set down with one press on the open floor.
## With only things from a bin in the arms, Grab at a bin takes one more instead.
##
## A bare world with a post office at the origin and one elf, driven with touch_grab and
## touch_use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const POST_OFFICE_SCENE := "res://entities/post_office/post_office.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const STUMP := preload("res://data/items/fish_stump.tres")
## The shelf's slot used here, near the fishbowl and wood bins.
const SLOT := 1
## How far off the shelf's or the bins' middle the elf stands, in m.
const STAND_OFF := 0.72

var office: Node3D
var shelf: PackageCounter
var elf: Elf


func run() -> void:
	var world := make_world()
	office = add_scene(POST_OFFICE_SCENE, Vector3.ZERO, world) as Node3D
	elf = add_scene(ELF_SCENE, Vector3(0, 0, 8), world) as Elf
	await wait_frames(3)
	shelf = office.get_node(^"PackageCounter") as PackageCounter
	await _a_whole_recipe()
	await _one_more_from_a_bin()
	await _back_from_the_aisle()
	await _back_with_one_shut()
	await _back_on_the_floor()
	_fits_its_slot()


## Every mix of one to three things: the models stay within a slot, and don't run into each
## other (each as a circle, or a long one as a rectangle).
func _fits_its_slot() -> void:
	var kinds: Array[DeliveryItem] = [LAMP, BOWL, LOG, JAR]
	var pile := shelf.package_scene.instantiate() as Package
	office.add_child(pile)
	var widest := 0.0
	var closest := INF
	var smallest := INF
	var lowest := 0.0
	for code in 125:
		var items: Array[DeliveryItem] = []
		for digit: int in [code % 5, floori(code / 5.0) % 5, floori(code / 25.0)]:
			if digit < 4:
				items.append(kinds[digit])
		if items.is_empty():
			continue
		pile.pile_up(items)
		var holder := pile.get_node(^"Mesh/Pile") as Node3D
		var rooms: Array[Rect2] = []
		for model in holder.get_children():
			var bounds := ItemPicture._bounds(model, Transform3D.IDENTITY)
			rooms.append(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z))
			smallest = minf(smallest, (model as Node3D).scale.x / pile.unpacked_scale)
			lowest = maxf(lowest, absf(bounds.position.y))
		for i in rooms.size():
			widest = maxf(widest, maxf(absf(rooms[i].position.x), absf(rooms[i].end.x)))
			for k in i:
				closest = minf(closest, _gap(rooms[i], rooms[k]))
	check("everything stands on the slot", lowest < 0.01, "%.3f m off" % lowest)
	check("no pile is wider than a slot", widest > 0.2 and widest * 2.0 <= minf(shelf.slot_spacing, 0.8) + 0.01,
			"%.2f m" % (widest * 2.0))
	check("nothing in one runs into another", closest > -0.02, "%.3f m" % closest)
	check("nor shrinks to less than half", smallest > 0.5, "%.2f" % smallest)
	pile.free()


## How far apart two things in a pile are on the ground, seen from above, in m.
func _gap(a: Rect2, b: Rect2) -> float:
	var a_long := a.size.y > a.size.x * 1.5
	var b_long := b.size.y > b.size.x * 1.5
	if a_long and b_long:
		return maxf(maxf(a.position.x - b.end.x, b.position.x - a.end.x), maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	if a_long:
		return _gap(b, a)
	var middle := a.get_center()
	var radius := maxf(a.size.x, a.size.y) * 0.5
	if b_long:
		return middle.distance_to(middle.clamp(b.position, b.end)) - radius
	return middle.distance_to(b.get_center()) - radius - maxf(b.size.x, b.size.y) * 0.5


func _a_whole_recipe() -> void:
	await _reset()
	await _at_bin("WoodBin")
	await _press()
	await _at_bin("FishbowlBin")
	await _press()
	check("a press at each bin has a log and a fishbowl", _held() == ([LOG, BOWL] as Array[DeliveryItem]), str(_held()))
	await _at_slot(true)
	await _press()
	var pile := shelf.thing_at(SLOT)
	check("one press puts both on one slot", not elf.is_carrying() and pile != null
			and pile.contents() == ([LOG, BOWL] as Array[DeliveryItem]), str(shelf.things()))
	if pile == null:
		return
	await _hold_use()
	check("a hold of Use there doesn't box it up", pile.is_pile() and shelf.thing_at(SLOT) == pile)
	await _press()
	var table := office.get_node(^"PackingTable") as PackingTable
	await _stand(flat(table.global_position) + Vector3(0, 0, -0.9), PI)
	await _press()
	pile = table.current()
	check("lifted, one press puts both on the stump", not elf.is_carrying() and pile != null
			and pile.contents() == ([LOG, BOWL] as Array[DeliveryItem]), str(table.things()))
	if pile == null:
		return
	await _hold_use()
	check("one hold of Use makes it a Fish Stump", pile.is_sealed() and pile.item == STUMP)
	await wait_seconds(1.0)
	check("which stays there", table.current() == pile)
	await _press()
	check("until Grab lifts it", elf.carried_package() == pile and table.is_empty())
	pile.free()


func _hold_use() -> void:
	elf.touch_use = true
	await wait_seconds(shelf.seal_time + 0.1)
	elf.touch_use = false
	await wait_frames(2)


func _one_more_from_a_bin() -> void:
	await _reset()
	await _at_bin("WoodBin")
	for i in 3:
		await _press()
	check("three presses at a bin take three", elf.carried_packages().size() == 3 and _bin("WoodBin").stock() == 1,
			"%d in the arms, %d left" % [elf.carried_packages().size(), _bin("WoodBin").stock()])


## From between the bins and the shelf: one Grab at the lamp bin, which has none and is for
## none of it.
func _back_from_the_aisle() -> void:
	await _reset()
	await _pile_up_and_lift(true)
	await _at_bin("LampBin")
	check("with a lifted pile an empty bin is outlined", elf.shown_grab_target() == _bin("LampBin")
			and _bin("LampBin").stock() == 0, str(elf.shown_grab_target()))
	await _press()
	check("one Grab there has everything back in its own bin", not elf.is_carrying() and _bin("WoodBin").stock() == 4
			and _bin("FishbowlBin").stock() == 4 and _bin("LampBin").stock() == 0,
			"%d in the arms, %d wood, %d bowls" % [elf.carried_packages().size(), _bin("WoodBin").stock(),
			_bin("FishbowlBin").stock()])


func _back_with_one_shut() -> void:
	await _reset()
	await _pile_up_and_lift(true)
	_bin("WoodBin").shut = true
	await _at_bin("FishbowlBin")
	await _press()
	check("what has no open bin stays in the arms", _held() == ([LOG, LOG] as Array[DeliveryItem])
			and _bin("FishbowlBin").stock() == 4, str(_held()))
	_bin("WoodBin").shut = false


## From in front of the shelf, turned round to the open floor.
func _back_on_the_floor() -> void:
	await _reset()
	await _pile_up_and_lift(false)
	elf.rotation.y = PI
	await wait_frames(2)
	check("turned round, nothing is in reach in front", elf.shown_grab_target() == null, str(elf.shown_grab_target()))
	await _press()
	check("one press sets them all down", not elf.is_carrying())
	await wait_seconds(0.5)
	check("and all are back in their bins", _bin("WoodBin").stock() == 4 and _bin("FishbowlBin").stock() == 4
			and get_nodes_in_group(&"packages").is_empty(), "%d wood, %d bowls, %d about" % [_bin("WoodBin").stock(),
			_bin("FishbowlBin").stock(), get_nodes_in_group(&"packages").size()])


## Two logs and a fishbowl out of their bins, onto the slot, and lifted again from the aisle or
## from in front of the shelf.
func _pile_up_and_lift(from_aisle: bool) -> void:
	put_on(shelf, SLOT, [_bin("WoodBin").take().item, _bin("WoodBin").take().item, _bin("FishbowlBin").take().item])
	await _at_slot(from_aisle)
	await _press()
	check("setup: the pile is lifted whole", _held() == ([LOG, LOG, BOWL] as Array[DeliveryItem])
			and shelf.thing_at(SLOT) == null, str(_held()))


## In the aisle, facing the bin called [param bin_name].
func _at_bin(bin_name: String) -> void:
	await _stand(flat(_bin(bin_name).global_position) + Vector3(0, 0, STAND_OFF), 0.0)


## At the slot, from the aisle or from in front of the shelf.
func _at_slot(from_aisle: bool) -> void:
	await _stand(flat(shelf.slot_position(SLOT)) + Vector3(0, 0, -STAND_OFF if from_aisle else STAND_OFF),
			PI if from_aisle else 0.0)


func _stand(at: Vector3, facing: float) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = facing
	await wait_frames(3)


func _press() -> void:
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	await wait_frames(2)
	await after_grab()


func _held() -> Array[DeliveryItem]:
	var items: Array[DeliveryItem] = []
	for each in elf.carried_packages():
		items.append(each.item)
	return items


func _bin(bin_name: String) -> ItemBin:
	return office.get_node(bin_name) as ItemBin


## Empty hands and shelf, four logs and four fishbowls in their bins.
func _reset() -> void:
	for each in elf.carried_packages() + shelf.things():
		if each:
			each.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	for bin_name: String in ["LampBin", "SporeJarBin", "FishbowlBin", "WoodBin"]:
		_bin(bin_name)._reset_count()
	for bin_name: String in ["FishbowlBin", "WoodBin"]:
		_bin(bin_name).deposit(4 - _bin(bin_name).stock())
	await wait_frames(2)

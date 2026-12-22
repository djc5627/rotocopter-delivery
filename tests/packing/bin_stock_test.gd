extends GameTest
## Item bins that run out and switch off, on the greybox board (its first
## layout) with pests, the day and the thief spawner off. A bin with
## max_stock = 3 gives three items (stock() 3, 2, 1, 0) and then nothing;
## emptied, it regrows one after regrow_time and stops at max_stock. A
## bottomless bin (the default) never runs out. An inactive bin gives
## nothing, isn't in group "item_bins", is hidden and not solid. The spore
## patch shows one cap per item left. An empty-handed elf facing an empty
## patch, with a bottomless bin behind it, takes from the bin.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
## Open street in front of the post office, where the test's bins stand.
const SPOT := Vector3(-1.0, 0, 1.5)
## Inside the post office room, where the elves wait when not used.
const INSIDE := Vector3(0, 0, -3)

var level: Node
var elf: Elf
var lamp: DeliveryItem
var jar: DeliveryItem


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	await wait_frames(3)
	disable_pests()
	for node in level.find_children("*", "Day", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	lamp = load(LAMP) as DeliveryItem
	jar = load(SPORE_JAR) as DeliveryItem
	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has an elf", not elves.is_empty(), "found %d" % elves.size())
	if elves.is_empty():
		return
	elf = elves[0]
	for i in elves.size():
		elves[i].global_position = INSIDE + Vector3(2.0 + i, 0, 0)

	await _stock_and_regrow()
	await _bottomless()
	await _inactive()
	await _caps()
	await _elf_skips_empty()


## Three takes give items and count the stock down; the fourth gives null.
## Then it regrows one per regrow_time, and stops at max_stock.
func _stock_and_regrow() -> void:
	var bin := _bin(BIN_SCENE, lamp, SPOT + Vector3(6, 0, 0))
	bin.max_stock = 3
	bin.regrow_time = 2.0
	await wait_frames(2)
	var counts: Array[int] = [bin.stock()]
	var items := 0
	for i in 3:
		var package := bin.take()
		if package:
			items += 1
			package.free()
		counts.append(bin.stock())
	check("three takes give three items", items == 3, "%d items" % items)
	check("stock goes 3, 2, 1, 0", counts == [3, 2, 1, 0], str(counts))
	var fourth := bin.take()
	check("the fourth take gives nothing", fourth == null, "got %s" % fourth)
	check("empty, it can't be taken from", not bin.can_take())
	if fourth:
		fourth.free()

	# Emptied this frame: the clock started at the first take, this same frame.
	await wait_seconds(bin.regrow_time - 0.1)
	check("still empty just before regrow_time", bin.stock() == 0,
			"stock %d after %.1f s" % [bin.stock(), bin.regrow_time - 0.1])
	await wait_seconds(0.2)
	check("one back just after regrow_time", bin.stock() == 1 and bin.can_take(),
			"stock %d after %.1f s" % [bin.stock(), bin.regrow_time + 0.1])
	await wait_seconds(bin.max_stock * bin.regrow_time + 1.0)
	check("it regrows up to max_stock and stops there", bin.stock() == bin.max_stock,
			"stock %d, max %d" % [bin.stock(), bin.max_stock])
	bin.queue_free()


## The default bin is bottomless: ten takes in a row all give items.
func _bottomless() -> void:
	var bin := _bin(BIN_SCENE, lamp, SPOT + Vector3(6, 0, 0))
	await wait_frames(2)
	var items := 0
	for i in 10:
		var package := bin.take()
		if package:
			items += 1
			package.free()
	check("a bottomless bin gives 10 items in a row", items == 10 and bin.stock() == -1,
			"%d items, stock %d" % [items, bin.stock()])
	bin.queue_free()


## Switched off: nothing to take, out of "item_bins", hidden, not solid.
func _inactive() -> void:
	var bin := _bin(BIN_SCENE, lamp, SPOT + Vector3(6, 0, 0))
	await wait_frames(2)
	check("setup: an active bin is in item_bins and visible",
			bin.is_in_group(&"item_bins") and bin.visible and bin.can_take())
	bin.active = false
	await wait_frames(2)
	var package := bin.take()
	check("an inactive bin's take() gives null", package == null, "got %s" % package)
	if package:
		package.free()
	check("an inactive bin can't be taken from", not bin.can_take())
	check("an inactive bin isn't in item_bins", not bin.is_in_group(&"item_bins"))
	check("an inactive bin is hidden", not bin.visible)
	var shape := bin.get_node("Body/Shape") as CollisionShape3D
	check("an inactive bin's body collides with nothing", shape.disabled)
	bin.queue_free()


## The patch shows 3 caps full and 1 after two takes.
func _caps() -> void:
	var patch := _bin(PATCH_SCENE, null, SPOT + Vector3(6, 0, 0))
	await wait_frames(2)
	check("the patch holds spore jars, 3 of them", patch.item == jar and patch.stock() == 3,
			"item %s, stock %d" % [patch.item.resource_path if patch.item else "none", patch.stock()])
	check("the patch shows no item model", not (patch.get_node("Model") as Node3D).visible)
	check("full, the patch shows 3 caps", _visible_caps(patch) == 3, "%d caps" % _visible_caps(patch))
	for i in 2:
		var package := patch.take()
		if package:
			package.free()
	check("after two takes, the patch shows 1 cap", _visible_caps(patch) == 1,
			"%d caps, stock %d" % [_visible_caps(patch), patch.stock()])
	patch.queue_free()


## An empty-handed elf facing an empty patch, with a bottomless lamp bin in
## reach behind it, presses and carries a lamp. Full, the patch in front has
## Use's marker, as something to harvest (checked first, so the empty case means
## something). The patch is a harvest bin, so a press never takes from it.
func _elf_skips_empty() -> void:
	var reach := elf.pickup_range
	var patch := _bin(PATCH_SCENE, null, SPOT + Vector3(0, 0, -1.0))
	var bin := _bin(BIN_SCENE, lamp, SPOT + Vector3(0, 0, 1.0))
	await wait_frames(2)
	elf.global_position = SPOT
	elf.rotation.y = 0.0
	await wait_frames(2)
	check("setup: the patch and the bin are both within pickup_range",
			flat(patch.global_position - elf.global_position).length() <= reach
			and flat(bin.global_position - elf.global_position).length() <= reach,
			"patch %.2f m, bin %.2f m, reach %.2f" % [
				flat(patch.global_position - elf.global_position).length(),
				flat(bin.global_position - elf.global_position).length(), reach])
	check("setup: the elf faces the patch", elf.faces(patch.global_position))
	check("full, Use's marker shows over the patch in front", elf.use_marker_target() == patch,
			"marker over %s" % elf.use_marker_target())
	for i in patch.max_stock:
		var package := patch.take()
		if package:
			package.free()
	await wait_frames(2)
	check("empty, only Grab's marker shows, over the bin behind",
			elf.use_marker_target() == null and elf.target_marker_target() == bin,
			"markers over %s and %s" % [elf.use_marker_target(), elf.target_marker_target()])
	await _press()
	var carried := elf.carried_package()
	check("a press takes from the bin, not the empty patch", carried != null and carried.item == lamp,
			"carrying %s" % (carried.item.resource_path if carried and carried.item else "nothing"))
	check("the patch stays empty", patch.stock() == 0, "stock %d" % patch.stock())


## Instances an item bin scene (with [param item] unless null) at [param at]
## under the level.
func _bin(path: String, item: DeliveryItem, at: Vector3) -> ItemBin:
	var bin: ItemBin = (load(path) as PackedScene).instantiate()
	if item:
		bin.item = item
	bin.position = at
	level.add_child(bin)
	return bin


func _visible_caps(patch: ItemBin) -> int:
	var count := 0
	for child in patch.get_node("Stock").get_children():
		if (child as Node3D).visible:
			count += 1
	return count


func _press() -> void:
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)

extends GameTest
## Stored item bins, on the greybox board with pests, the day's clock and the
## thief spawner off. A stored bin with start_stock 0 gives nothing; deposit(2)
## lets two takes through and not a third; it never regrows; its Count label
## shows the count (greyed at 0) and is hidden on a bottomless bin;
## reset_stock() and the Day's day_started fill a max_stock bin and leave what
## was deposited before "Go!" in a stored one; an elf's press at a stored bin
## with stock carries an unpacked item, and with hand_out off takes nothing.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const LAMP := "res://data/items/lamp.tres"
## Open street in front of the post office, where the test's bins stand.
const SPOT := Vector3(-1.0, 0, 1.5)
## Inside the post office room, where the elves wait when not used.
const INSIDE := Vector3(0, 0, -3)

var level: Node
var elf: Elf
var lamp: DeliveryItem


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

	await _empty_deposit_take()
	await _no_regrow()
	await _label_hidden_when_bottomless()
	await _reset()
	await _elf_picks()
	await _no_hand_out()


## Starts empty: nothing to take. deposit(2): two takes, then nothing. The
## label follows each change and is greyed at 0.
func _empty_deposit_take() -> void:
	var bin := _bin(true, 0, SPOT + Vector3(6, 0, 0))
	await wait_frames(2)
	var label := bin.get_node("Count") as Label3D
	check("a stored bin at start_stock 0 has stock 0", bin.stock() == 0, "stock %d" % bin.stock())
	check("empty, a stored bin can't be taken from", not bin.can_take())
	var first := bin.take()
	check("empty, take() gives nothing", first == null, "got %s" % first)
	if first:
		first.free()
	check("a stored bin shows its Count label", label.visible)
	check("the label reads 0", label.text == "0", "text '%s'" % label.text)
	var grey := label.modulate

	bin.deposit(2)
	check("deposit(2) makes the stock 2", bin.stock() == 2, "stock %d" % bin.stock())
	check("the label reads 2 after deposit(2)", label.text == "2", "text '%s'" % label.text)
	check("the label isn't greyed above 0", label.modulate != grey,
			"modulate %s at 2, %s at 0" % [label.modulate, grey])
	var texts: Array[String] = []
	var items := 0
	for i in 2:
		var package := bin.take()
		if package:
			items += 1
			package.free()
		texts.append(label.text)
	check("two takes after deposit(2) give two items", items == 2, "%d items" % items)
	check("the label counts down 1, 0", texts == (["1", "0"] as Array[String]), str(texts))
	check("the label is greyed again at 0", label.modulate == grey, "modulate %s" % label.modulate)
	var third := bin.take()
	check("a third take gives nothing", third == null and bin.stock() == 0,
			"got %s, stock %d" % [third, bin.stock()])
	if third:
		third.free()
	bin.queue_free()


## A stored bin never regrows, even with max_stock and regrow_time set: taken
## down, it stays down for several regrow_times.
func _no_regrow() -> void:
	var bin := _bin(true, 0, SPOT + Vector3(6, 0, 0))
	bin.max_stock = 3
	bin.regrow_time = 0.3
	await wait_frames(2)
	bin.deposit(1)
	var package := bin.take()
	if package:
		package.free()
	check("setup: deposit then take leaves 0", bin.stock() == 0, "stock %d" % bin.stock())
	var wait := bin.regrow_time * 4.0
	await wait_seconds(wait)
	check("a stored bin hasn't regrown", bin.stock() == 0,
			"stock %d after %.1f s (regrow_time %.1f)" % [bin.stock(), wait, bin.regrow_time])
	bin.queue_free()


## A bottomless bin hides its Count label; switching it to stored shows it.
func _label_hidden_when_bottomless() -> void:
	var bin := _bin(false, 0, SPOT + Vector3(6, 0, 0))
	await wait_frames(2)
	var label := bin.get_node("Count") as Label3D
	check("a bottomless bin hides its Count label", not label.visible)
	bin.stored = true
	check("set to stored, it shows the label", label.visible)
	bin.queue_free()


## reset_stock() fills a max_stock bin and leaves a stored one alone (elves can
## deposit before "Go!"); so does the Day's day_started.
func _reset() -> void:
	var stored := _bin(true, 2, SPOT + Vector3(6, 0, 0))
	var limited := _bin(false, 0, SPOT + Vector3(8, 0, 0))
	limited.max_stock = 3
	await wait_frames(2)
	check("a stored bin starts at start_stock", stored.stock() == stored.start_stock,
			"stock %d, start %d" % [stored.stock(), stored.start_stock])

	await _move_away(stored, limited)
	var held := stored.stock()
	stored.reset_stock()
	limited.reset_stock()
	check("reset_stock() leaves a stored bin alone", stored.stock() == held,
			"stock %d, %d before" % [stored.stock(), held])
	check("reset_stock() fills a max_stock bin", limited.stock() == limited.max_stock,
			"stock %d, max %d" % [limited.stock(), limited.max_stock])

	var days := level.find_children("*", "Day", true, false)
	check("the board has a Day", not days.is_empty())
	if not days.is_empty():
		await _move_away(stored, limited)
		held = stored.stock()
		(days[0] as Day).day_started.emit()
		await wait_frames(1)
		check("day_started leaves a stored bin alone", stored.stock() == held,
				"stock %d, %d before" % [stored.stock(), held])
		check("day_started fills a max_stock bin", limited.stock() == limited.max_stock,
				"stock %d, max %d" % [limited.stock(), limited.max_stock])
	stored.queue_free()
	limited.queue_free()


## Changes both bins' stock away from where a day starts: the stored one up
## by 3 and down by 1, the max_stock one down by 2.
func _move_away(stored: ItemBin, limited: ItemBin) -> void:
	stored.deposit(3)
	for package in [stored.take(), limited.take(), limited.take()]:
		if package:
			(package as Package).free()
	check("setup: both bins are away from their start",
			stored.stock() != stored.start_stock and limited.stock() != limited.max_stock,
			"stored %d (start %d), limited %d (max %d)" % [
				stored.stock(), stored.start_stock, limited.stock(), limited.max_stock])
	await wait_frames(1)


## An empty-handed elf facing a stored bin with stock presses and carries an
## unpacked lamp, and the stock drops by one.
func _elf_picks() -> void:
	var bin := _bin(true, 0, SPOT + Vector3(0, 0, -1.0))
	await wait_frames(2)
	bin.deposit(2)
	elf.global_position = SPOT
	elf.rotation.y = 0.0
	await wait_frames(2)
	check("setup: the elf faces the bin within pickup_range",
			elf.faces(bin.global_position)
			and flat(bin.global_position - elf.global_position).length() <= elf.pickup_range,
			"%.2f m, reach %.2f" % [flat(bin.global_position - elf.global_position).length(),
					elf.pickup_range])
	await _press()
	var carried := elf.carried_package()
	check("a press at a stored bin carries its item",
			carried != null and carried.item == lamp,
			"carrying %s" % (carried.item.resource_path if carried and carried.item else "nothing"))
	check("the carried item is unpacked", carried != null and not carried.packed)
	check("the stored bin went down by one", bin.stock() == 1, "stock %d" % bin.stock())
	if carried:
		carried.free()
	bin.free()


## With hand_out off a press at the bin takes nothing, though take() and
## deposit() work; switched on, the same press does.
func _no_hand_out() -> void:
	var bin := _bin(true, 2, SPOT + Vector3(0, 0, -1.0))
	bin.hand_out = false
	elf.global_position = SPOT
	elf.rotation.y = 0.0
	await wait_frames(2)
	check("hand_out off: Grab isn't for the bin", elf.grab_target() == null, "%s" % elf.grab_target())
	await _press()
	check("a press takes nothing", not elf.is_carrying() and bin.stock() == 2, "stock %d" % bin.stock())
	bin.deposit(1)
	var package := bin.take()
	check("deposit() and take() still work", package != null and bin.stock() == 2, "stock %d" % bin.stock())
	if package:
		package.free()
	bin.hand_out = true
	await _press()
	check("switched on, a press takes one", elf.is_carrying() and bin.stock() == 1, "stock %d" % bin.stock())


## Instances an item bin holding lamps at [param at] under the level, stored
## with [param start] if [param is_stored].
func _bin(is_stored: bool, start: int, at: Vector3) -> ItemBin:
	var bin: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	bin.item = lamp
	bin.stored = is_stored
	bin.start_stock = start
	bin.position = at
	level.add_child(bin)
	return bin


func _press() -> void:
	await _key(KEY_SPACE, true)
	await _key(KEY_SPACE, false)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)

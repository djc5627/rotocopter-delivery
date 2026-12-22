extends GameTest
## BoxKeeper: boxes stay overnight and their contents don't. A filled box on
## the ground, a package on counter slot 1, a box on the table and one in an
## elf's arms are saved when the results screen starts the next day, and the
## next board has four empty boxes in those places. Loose items, a log on the
## table and a package a customer has don't come back, a box whose place is
## taken goes to the counter, and a new run starts with none.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const LOG := "res://data/items/log.tres"
const SEED := 4711
## Open ground on Wild, clear of the stand.
const ON_GROUND := Vector3(-2.0, 0.0, 3.0)
const TURN := 0.6
const ELF_AT := Vector3(2.0, 0.0, 3.0)

var level: Node


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	await _load_board()
	check("a new run starts with no boxes", _boxes().is_empty(), "%d" % _boxes().size())
	await _overnight()
	await _items_go()
	await _place_taken()
	await _new_run()
	RunState.reset()


func _overnight() -> void:
	var filled := make_open_box(load(LAMP), 2, ON_GROUND, level)
	filled.rotation.y = TURN
	var counter := _counter()
	check("setup: a package on slot 1", counter.add_package_at(_package(), 1))
	check("setup: a box on the table", _table().place(_empty_box()))
	var elf := get_first_node_in_group(&"players") as Elf
	elf.global_position = ELF_AT
	elf._pick_up(_empty_box())
	# A customer has this one.
	var caught := _package()
	level.add_child(caught)
	caught.global_position = ON_GROUND + Vector3(0, 0.3, 1.5)
	caught.carry()
	var item := ItemBin.make_item(load(LAMP), load(PACKAGE_SCENE), 0.0)
	level.add_child(item)
	item.global_position = ON_GROUND + Vector3(1.0, 0.3, 0)
	item.release()
	await wait_frames(20)
	var was_at := filled.global_position
	var elf_at := elf.global_position

	# The results screen's button, as the next day starts.
	var results := level.get_node("DayResults") as DayResults
	results.reload_on_play_again = false
	results.visible = true
	results._shown_for = results.arm_delay + 1.0
	results._play_again_now()
	check("it's the next day", RunState.day_index == 1, "%d" % RunState.day_index)
	check("four boxes are saved", RunState.boxes.size() == 4, str(RunState.boxes))
	await _load_board()

	var boxes := _boxes()
	check("four boxes the next day", boxes.size() == 4, "%d" % boxes.size())
	check("all open and empty", boxes.all(func(box: Package) -> bool: return box.is_open_box() and box.count == 0))
	check("the loose item is gone", _items().is_empty(), "%d" % _items().size())
	var near := _nearest(boxes, was_at)
	check("one within 0.1 m of where it was", near and flat(near.global_position - was_at).length() < 0.1,
			"%s, was %s" % [near.global_position if near else null, was_at])
	check("turned the same way", near and absf(angle_difference(near.global_rotation.y, TURN)) < 0.05)
	var fresh := _package()
	check("with a fresh package's collisions", near and near.collision_layer == fresh.collision_layer
			and near.collision_mask == fresh.collision_mask,
			"layer %d, mask %d" % [near.collision_layer, near.collision_mask] if near else "")
	fresh.free()
	check("on the ground", near and absf(near.global_position.y - was_at.y) < 0.1)
	var on_counter := _counter().packages()
	check("one in slot 1, the other slots free", on_counter[1] != null and _counter().free_slots() == [0, 2],
			str(on_counter))
	check("one on the table", _table().current() != null and _table().current().is_open_box())
	var dropped := _nearest(boxes, elf_at)
	check("one where the elf stood", dropped and flat(dropped.global_position - elf_at).length() < 0.1,
			"%s, stood %s" % [dropped.global_position if dropped else null, elf_at])


## A log on the table doesn't come back.
func _items_go() -> void:
	RunState.boxes.clear()
	await _load_board()
	check("setup: a log on the table",
			_table().place(ItemBin.make_item(load(LOG), load(PACKAGE_SCENE), 0.0)))
	await _next_day()
	check("the log on the table is gone", _table().current() == null and _boxes().is_empty())


## A slot that doesn't exist and one two boxes want: each still comes back.
func _place_taken() -> void:
	RunState.boxes.clear()
	for slot: int in [99, 0, 0]:
		RunState.boxes.append({"place": BoxKeeper.Place.COUNTER, "slot": slot})
	await _load_board()
	check("boxes with no slot of their own go to the counter's free ones",
			_boxes().size() == 3 and not _counter().has_room(), "%d boxes" % _boxes().size())


func _new_run() -> void:
	(level.get_node("BoxKeeper") as BoxKeeper).save_boxes()
	check("setup: there are boxes to forget", RunState.boxes.size() == 3)
	RunState.start_new_run(SEED)
	await _load_board()
	check("a new run has no boxes", _boxes().is_empty(), "%d" % _boxes().size())


func _next_day() -> void:
	(level.get_node("BoxKeeper") as BoxKeeper).save_boxes()
	RunState.advance()
	await _load_board()


## A fresh board in place of the last one, as the reload between days does.
func _load_board() -> void:
	if is_instance_valid(level):
		level.free()
	level = load_level()
	disable_pests()
	await wait_frames(20)


func _counter() -> PackageCounter:
	return get_first_node_in_group(&"package_counters") as PackageCounter


func _table() -> PackingTable:
	return get_first_node_in_group(&"packing_tables") as PackingTable


func _package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = load(LAMP)
	package.packed = true
	package.lifetime = 0.0
	return package


func _empty_box() -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.open = true
	box.lifetime = 0.0
	return box


func _boxes() -> Array[Package]:
	var found: Array[Package] = []
	for node in level.find_children("*", "Package", true, false):
		if not (node as Package).is_item():
			found.append(node)
	return found


func _items() -> Array[Package]:
	var found: Array[Package] = []
	for node in level.find_children("*", "Package", true, false):
		if (node as Package).is_item():
			found.append(node)
	return found


func _nearest(boxes: Array[Package], to: Vector3) -> Package:
	var best: Package = null
	for box in boxes:
		if best == null or box.global_position.distance_to(to) < best.global_position.distance_to(to):
			best = box
	return best

extends GameTest
## Each morning starts tidy: whatever was left at the end of the day (open boxes on the
## ground, on the shelf and in an elf's arms, and a package) is gone the next day, and
## there's one open box, the table's own. Between the days the board is loaded afresh, as
## the evening's reload does.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := preload("res://data/items/lamp.tres")
const SEED := 4711
## In the woods, clear of the trees.
const WOODS := Vector3(-7.0, 0.0, -6.0)

var level: Node


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	level = load_level()
	disable_pests()
	await wait_frames(3)
	make_open_box(LAMP, 2, WOODS, level)
	var shelf := get_first_node_in_group(&"package_counters") as PackageCounter
	check("setup: a box on the shelf", shelf.place(_box(), 0))
	var package := _box()
	package.open = false
	package.packed = true
	check("setup: a package on the shelf", shelf.place(package, 1))
	(get_first_node_in_group(&"players") as Elf)._pick_up(_box())
	await wait_seconds(1.0)
	check("setup: three left, and the table's own", _open_boxes().size() == 4, "%d" % _open_boxes().size())

	var evening := level.get_node(^"Evening") as Evening
	evening.reload_on_next_day = false
	evening._start_next_day()
	level.free()
	level = load_level()
	disable_pests()
	await wait_seconds(1.0)
	var table := get_first_node_in_group(&"packing_tables") as PackingTable
	shelf = get_first_node_in_group(&"package_counters") as PackageCounter
	check("setup: it's Tuesday", RunState.day_index == 1, "%d" % RunState.day_index)
	check("one open box, on the table, empty", _open_boxes() == ([table.current()] as Array[Package])
			and table.current().count == 0, str(_open_boxes()))
	check("nothing on the shelf, or in anybody's arms", shelf.free_slots().size() == shelf.slot_count
			and get_nodes_in_group(&"players").all(func(elf: Node) -> bool: return not (elf as Elf).is_carrying()))
	RunState.reset()


## An open box of two lamps, not in the tree.
func _box() -> Package:
	var box := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	box.open = true
	box.item = LAMP
	box.count = 2
	return box


func _open_boxes() -> Array[Package]:
	var found: Array[Package] = []
	for node in level.find_children("*", "Package", true, false):
		if (node as Package).is_open_box():
			found.append(node)
	return found

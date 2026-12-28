extends GameTest
## Each morning starts tidy: whatever was left at the end of the day (items on the
## ground and in an elf's arms, a pile and a package on the shelf) is gone the next day. Between the days the board is loaded afresh, as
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
	Gathered.drop(level, LAMP, WOODS + Vector3.UP * 0.3, WOODS)
	var shelf := get_first_node_in_group(&"package_counters") as PackageCounter
	put_on(shelf, 0, [LAMP, LAMP])
	check("setup: a pile on the shelf", shelf.thing_at(0) != null and shelf.thing_at(0).count == 2)
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = LAMP
	check("setup: a package on the shelf", shelf.place(package, 1))
	(get_first_node_in_group(&"players") as Elf).take_new_item(LAMP, WOODS)
	await wait_seconds(1.0)
	check("setup: four things about", _things().size() == 4, "%d" % _things().size())

	var evening := level.get_node(^"Evening") as Evening
	evening.reload_on_next_day = false
	evening._start_next_day()
	level.free()
	level = load_level()
	disable_pests()
	await wait_seconds(1.0)
	shelf = get_first_node_in_group(&"package_counters") as PackageCounter
	check("setup: it's Tuesday", RunState.day_index == 1, "%d" % RunState.day_index)
	check("nothing lies about", _things().is_empty(), str(_things()))
	check("nothing on the shelf, or in anybody's arms", shelf.free_slots().size() == shelf.slot_count
			and get_nodes_in_group(&"players").all(func(elf: Node) -> bool: return not (elf as Elf).is_carrying()))
	RunState.reset()


func _things() -> Array[Node]:
	return level.find_children("*", "Package", true, false)

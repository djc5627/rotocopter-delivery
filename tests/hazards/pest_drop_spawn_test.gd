extends GameTest
## The drop passed on: a PestSpawner with a drop_item gives it to each beetle
## it sends, and after one is knocked over, bursts and is freed, a new one comes
## within spawn_interval + 1 s. A LayoutLoader puts a layout's pest_drop on its
## PestSpawner, and a layout without one clears it.
##
## A bare world; the spawner's timings are shortened on the test's own
## instance and read back in the checks.

const LAMP := "res://data/items/lamp.tres"
const LAYOUT_A := "res://tests/layouts/test_layout_a.tscn"
const SAVE_PATH := "user://pest_drop_spawn_test_layout.cfg"
const ROUTE := [Vector3(0, 0, 0), Vector3(2, 0, 0)]
const EDGE := Vector3(0, 0, -2)

var world: Node3D
var lamp: DeliveryItem


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	await wait_frames(1)
	world = make_world()
	await _spawner()
	_layout()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


## Two beetles out, both with the spawner's drop_item; one knocked over bursts
## and is freed, and a new one (with it too) comes within spawn_interval + 1 s.
func _spawner() -> void:
	var customers := CustomerSpawner.new()
	customers.auto_start = false
	world.add_child(customers)
	var spawner := PestSpawner.new()
	spawner.spawn_seed = 99
	spawner.customer_spawner = customers
	spawner.first_delay = 0.1
	spawner.spawn_interval = 0.5
	spawner.max_by_day = PackedInt32Array([2])
	spawner.drop_item = lamp
	spawner.routes.append(PackedVector3Array(ROUTE))
	spawner.edges = PackedVector3Array([EDGE])
	world.add_child(spawner)
	var came: Array[Pest] = []
	spawner.pest_came.connect(func(pest: Pest) -> void: came.append(pest))
	await wait_frames(2)
	customers.customer_spawned.emit(null, null)
	await until(func() -> bool: return came.size() >= 2, spawner.first_delay + spawner.spawn_interval + 0.5)
	check("two beetles come", came.size() == 2, "%d" % came.size())
	check("each with the spawner's drop_item", came.all(func(p: Pest) -> bool: return p.drop_item == lamp),
			"%s" % [came.map(func(p: Pest) -> DeliveryItem: return p.drop_item)])
	if came.size() < 2:
		return
	# Let them pop out, then knock one over.
	await wait_seconds(0.3)
	var pest := came[0]
	var freed := [false]
	pest.gone.connect(func() -> void: freed[0] = true)
	check("setup: it can be knocked over", pest.knock_down(Vector3.RIGHT), "state %d" % pest.state())
	await until(func() -> bool: return freed[0], pest.fall_time + 2.0)
	check("it bursts and is freed", freed[0], "state %d" % (pest.state() if is_instance_valid(pest) else -1))
	await until(func() -> bool: return came.size() >= 3, spawner.spawn_interval + 1.0)
	check("a new one comes within spawn_interval + 1 s of it being freed", came.size() == 3,
			"%d came" % came.size())
	if came.size() == 3:
		check("with the drop_item too", came[2].drop_item == lamp)


## A layout built in code with pest_drop = the lamp, and test layout A without
## one: loading the first puts the lamp on the PestSpawner; switching to A
## clears it.
func _layout() -> void:
	LayoutLoader.start_id = ""
	var with_drop := BoardLayout.new()
	with_drop.id = "pest_drop_test"
	with_drop.pest_drop = lamp
	var scene := PackedScene.new()
	scene.pack(with_drop)
	with_drop.free()
	var board := Node3D.new()
	var holder := Node3D.new()
	world.add_child(holder)
	var loader := LayoutLoader.new()
	loader.layout_parent = holder
	loader.layouts = [scene, load(LAYOUT_A) as PackedScene]
	loader.reload_on_switch = false
	loader.save_path = SAVE_PATH
	var spawner := PestSpawner.new()
	spawner.enabled = false
	loader.pest_spawner = spawner
	board.add_child(loader)
	board.add_child(spawner)
	world.add_child(board)
	check("the layout's pest_drop reaches the spawner", loader.current() != null
			and loader.current().pest_drop == lamp and spawner.drop_item == lamp, "drop %s" % spawner.drop_item)
	loader.next_layout()
	check("a layout without one clears it", loader.current_index() == 1 and spawner.drop_item == null,
			"index %d, drop %s" % [loader.current_index(), spawner.drop_item])

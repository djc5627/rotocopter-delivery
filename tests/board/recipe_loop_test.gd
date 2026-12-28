extends GameTest
## A recipe from bin to doorstep on the board, by player 1's button presses only. It
## puts a lamp from its bin in the box on the table, puts a fishbowl from its bin in with
## it, seals the two into a Glowing Tank, lifts it off, which has a new box there, and
## hands that to the customer who wants one, for $20.

const GLOWING_TANK := "res://data/items/glowing_tank.tres"
const PAY := 20

var level: Node


func run() -> void:
	RunState.reset()
	level = load_level()
	await wait_frames(3)
	disable_pests()
	# This week has no lamps of its own.
	open_every_bin()
	var table := get_first_node_in_group(&"packing_tables") as PackingTable
	var deliveries := level.find_children("*", "Deliveries", true, false)[0] as Deliveries
	var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	var office := get_first_node_in_group(&"post_office") as Node3D
	var wood := office.get_node(^"WoodBin") as ItemBin
	wood.deposit(2)
	var p1: Elf
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			p1 = node
	var tank := load(GLOWING_TANK) as DeliveryItem
	# One customer, now, who wants a Glowing Tank.
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	# The orders ahead are already drawn.
	spawner._upcoming.fill(tank)
	(level.find_children("*", "Day", true, false)[0] as Day).start_now()
	await wait_frames(1)
	# Starting the day turned it on.
	(level.find_children("*", "ThiefSpawner", true, false)[0] as ThiefSpawner).enabled = false
	await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 5.0)
	var waiting := spawner.waiting_customers()
	check("setup: a customer wants a Glowing Tank", waiting.size() > 0 and waiting[0].wanted_item == tank)
	if waiting.is_empty():
		return
	var customer: Character = waiting[0]

	(office.get_node(^"LampBin") as ItemBin).deposit(1)
	(office.get_node(^"FishbowlBin") as ItemBin).deposit(1)
	check("setup: the table has its box", await until(func() -> bool: return not table.is_empty(), 1.0))
	var wood_before := wood.stock()
	var shape := (table.get_node("Body/Shape") as CollisionShape3D).shape as BoxShape3D
	var by_table := table.to_global(Vector3(-shape.size.x * 0.5 - 0.45, 0, 0))
	await _fetch(p1, office.get_node(^"LampBin") as ItemBin)
	await _stand(p1, by_table, table.global_position)
	await _tap(KEY_SPACE)
	var box := table.current()
	check("a lamp in a box on the table", box != null and box.is_open_box() and box.count == 1)
	if box == null:
		return
	await _fetch(p1, office.get_node(^"FishbowlBin") as ItemBin)
	await _stand(p1, by_table, table.global_position)
	await _tap(KEY_SPACE)
	check("the fishbowl goes in with it", box.count == 2 and not p1.is_carrying() and table.current() == box)
	await _hold(KEY_F, table.seal_time + 0.2)
	check("sealed, it's a Glowing Tank, for no wood", box.is_sealed() and box.item == tank
			and wood.stock() == wood_before, "%s, %d wood" % [box.item, wood.stock()])
	await _tap(KEY_SPACE)
	check("player 1 takes it", p1.carried_package() == box)
	await wait_seconds(table.refill_time + 0.1)
	check("and a new box is there, for no wood", table.current() != null and table.current().is_open_box()
			and wood.stock() == wood_before, "%d wood" % wood.stock())
	var out := flat(customer.global_position - Home.of_customer(customer).global_position).normalized()
	await _stand(p1, customer.global_position + out * 0.9, customer.global_position)
	var before := deliveries.score
	await _hold(KEY_SPACE, 0.3)
	check("the customer has it, for $%d" % PAY, customer.has_package and deliveries.score - before == PAY,
			"has it %s, $%d" % [customer.has_package, deliveries.score - before])


## Takes one from [param bin].
func _fetch(elf: Elf, bin: ItemBin) -> void:
	await _stand(elf, bin.global_position + Vector3(0, 0, 0.75), bin.global_position)
	await _tap(KEY_SPACE)
	check("setup: it takes a %s from its bin" % bin.item.display_name, elf.is_carrying()
			and elf.carried_package().item == bin.item and bin.stock() == 0)


## Puts [param elf] at [param at], facing [param towards].
func _stand(elf: Elf, at: Vector3, towards: Vector3) -> void:
	elf.global_position = Vector3(at.x, 0, at.z)
	elf.look_at(Vector3(towards.x, 0, towards.z))
	await wait_frames(3)


func _tap(code: Key) -> void:
	await _hold(code, 2.0 / FPS)


func _hold(code: Key, seconds: float) -> void:
	_key(code, true)
	await wait_seconds(seconds)
	_key(code, false)
	await wait_frames(2)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

extends GameTest
## The whole loop on the board without its bins (the deposit zone is off), by button presses only: from one
## log and one spore jar on the ground at the stand, player 1 puts the log on
## the table and makes it into a box, player 2 puts the jar in and seals it,
## and player 1 takes the package off the counter and hands it to a customer
## who wants a spore jar, for $12.

const LOG := "res://data/items/log.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const PAY := 12

var level: Node
var table: PackingTable


func run() -> void:
	RunState.reset()
	level = load_level()
	await wait_frames(3)
	disable_pests()
	table = get_first_node_in_group(&"packing_tables") as PackingTable
	var counter := get_first_node_in_group(&"package_counters") as PackageCounter
	var deliveries := level.find_children("*", "Deliveries", true, false)[0] as Deliveries
	var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	var p1: Elf
	var p2: Elf
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			p1 = node
		else:
			p2 = node
	var jar := load(SPORE_JAR) as DeliveryItem
	# The table still works on logs and boxes brought to it, which the deposit
	# zone would put in the bins: off until the table uses the wood bin.
	table.get_parent().get_node(^"DepositZone").process_mode = Node.PROCESS_MODE_DISABLED

	# One customer, now, who wants a jar.
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	# The orders ahead are already drawn.
	spawner._upcoming.fill(jar)
	(level.find_children("*", "Day", true, false)[0] as Day).start_now()
	await wait_frames(1)
	# Starting the day turned it on.
	(level.find_children("*", "ThiefSpawner", true, false)[0] as ThiefSpawner).enabled = false
	await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 5.0)
	var waiting := spawner.waiting_customers()
	check("setup: a customer wants a spore jar", waiting.size() > 0 and waiting[0].wanted_item == jar)
	if waiting.is_empty():
		return
	var customer: Character = waiting[0]

	# Each elf beside the table, what it needs on the ground behind it.
	var shape := (table.get_node("Body/Shape") as CollisionShape3D).shape as BoxShape3D
	var side := shape.size.x * 0.5 + 0.45
	_place_item(load(LOG), Vector3(-side - 0.9, 0, 0))
	_place_item(jar, Vector3(side + 0.9, 0, 0))
	await _stand(p1, table.to_global(Vector3(-side, 0, 0)), table.to_global(Vector3(-side - 0.9, 0, 0)))
	await _tap(KEY_SPACE)
	check("player 1 picks up the log", p1.is_carrying() and p1.carried_package().is_item())
	await _stand(p1, p1.global_position, table.global_position)
	await _tap(KEY_SPACE)
	check("the log goes on the table", table.current() != null and not p1.is_carrying())
	await _hold(KEY_F, table.craft_time + 0.2)
	check("held Use makes it a box", table.current() != null and table.current().is_open_box()
			and table.current().count == 0)

	await _stand(p2, table.to_global(Vector3(side, 0, 0)), table.to_global(Vector3(side + 0.9, 0, 0)))
	await _tap(KEY_ENTER)
	check("player 2 picks up the jar", p2.is_carrying() and p2.carried_package().item == jar)
	await _stand(p2, p2.global_position, table.global_position)
	await _tap(KEY_ENTER)
	check("the jar goes in the box", not p2.is_carrying() and table.current() != null and table.current().count == 1)
	await _hold(KEY_SLASH, table.pack_time + 0.2)
	var package := counter.packages()[0]
	check("held Use seals it onto the counter", package != null and package.is_sealed() and package.item == jar)
	if package == null:
		return

	await _stand(p1, Vector3(package.global_position.x, 0, counter.global_position.z + 0.75), package.global_position)
	await _tap(KEY_SPACE)
	check("player 1 takes the package", p1.carried_package() == package)
	var out := flat(customer.global_position - Home.of_customer(customer).global_position).normalized()
	await _stand(p1, customer.global_position + out * 0.9, customer.global_position)
	var before := deliveries.score
	await _hold(KEY_SPACE, p1.hand_over_time + 0.3)
	check("the customer has it, for $%d" % PAY, customer.has_package and deliveries.score - before == PAY,
			"has it %s, $%d" % [customer.has_package, deliveries.score - before])


func _place_item(item: DeliveryItem, local: Vector3) -> void:
	var package := ItemBin.make_item(item, load(PACKAGE_SCENE) as PackedScene, 0.0)
	level.add_child(package)
	package.global_position = table.to_global(local) + Vector3.UP * 0.25
	package.release()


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

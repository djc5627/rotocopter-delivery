extends GameTest
## The whole loop on the board, by player 1's button presses only. It harvests 3 jars at the
## spore patch, lifts them with one press, walks into the post office, and they go in their bin.
## It takes a jar from the bin, puts it
## on the table and boxes it up there, neither for any wood, takes the package and
## hands it to a customer who wants a spore jar, for $12.
##
## The elf is put at each place in turn, but walks the last bit into the post
## office.

const SPORE_JAR := "res://data/items/spore_jar.tres"
const PAY := 12

var level: Node


func run() -> void:
	RunState.reset()
	level = load_level()
	await wait_frames(3)
	disable_pests()
	var table := get_first_node_in_group(&"packing_tables") as PackingTable
	var deliveries := level.find_children("*", "Deliveries", true, false)[0] as Deliveries
	var spawner := level.find_children("*", "CustomerSpawner", true, false)[0] as CustomerSpawner
	var office := get_first_node_in_group(&"post_office") as Node3D
	var zone := (office.get_node(^"DepositZone") as DepositZone).zone
	var jars := office.get_node(^"SporeJarBin") as ItemBin
	var wood := office.get_node(^"WoodBin") as ItemBin
	wood.deposit(2)
	var patch := level.find_children("SporePatch", "ItemBin", true, false)[0] as ItemBin
	var p1: Elf
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 1:
			p1 = node
	var jar := load(SPORE_JAR) as DeliveryItem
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

	var shape := (table.get_node("Body/Shape") as CollisionShape3D).shape as BoxShape3D
	var by_table := table.to_global(Vector3(-shape.size.x * 0.5 - 0.45, 0, 0))
	await _stand(p1, patch.global_position + Vector3(-1.0, 0, 0), patch.global_position)
	await _hold(KEY_F, patch.harvest_time * 3 + 0.2)
	var loose := p1.reach().loose_packages()
	check("held Use harvests 3 jars onto the ground", loose.size() == 3, "%d loose" % loose.size())
	var middle := Vector3.ZERO
	for each in loose:
		middle += each.global_position / 3.0
	await _stand(p1, middle + Vector3(-0.9, 0, 0), middle)
	await _tap(KEY_SPACE)
	var held := p1.carried_packages()
	check("one tap lifts all three", held.size() == 3 and held.all(func(each: Package) -> bool:
			return each.item == jar), "%d in the arms" % held.size())

	# In past the counter's left end, from the street in front.
	var door := office.to_global(Vector3(-2.4, 0, 3.0))
	await _stand(p1, door, door + Vector3.FORWARD)
	await wait_seconds(0.3)
	check("setup: outside the post office it still has them", p1.carried_packages().size() == 3 and jars.stock() == 0
			and not zone.contains(p1.global_position), "%d in the bin" % jars.stock())
	_key(KEY_W, true)
	await until(func() -> bool: return zone.contains(p1.global_position), 3.0)
	_key(KEY_W, false)
	await wait_frames(2)
	check("walked in, they're in their bin", not p1.is_carrying() and jars.stock() == 3,
			"%d in the bin, elf at %s" % [jars.stock(), p1.global_position])

	await _stand(p1, jars.global_position + Vector3(0, 0, 0.75), jars.global_position)
	await _tap(KEY_SPACE)
	check("a tap at the bin takes a jar", p1.is_carrying() and p1.carried_package().is_item()
			and p1.carried_package().item == jar and jars.stock() == 2, "%d in the bin" % jars.stock())
	await _stand(p1, by_table, table.global_position)
	await _tap(KEY_SPACE)
	var package := table.current()
	check("the jar goes on the table", package != null and package.is_pile()
			and package.contents() == ([jar] as Array[DeliveryItem]) and wood.stock() == 2 and not p1.is_carrying(),
			"%d wood" % wood.stock())
	await _hold(KEY_F, table.seal_time + 0.2)
	check("held Use boxes it up, for no wood", package != null and package.is_sealed() and package.item == jar
			and table.current() == package and wood.stock() == 2, "%d wood" % wood.stock())
	if package == null:
		return
	await _tap(KEY_SPACE)
	check("player 1 takes the package", p1.carried_package() == package)
	var out := flat(customer.global_position - Home.of_customer(customer).global_position).normalized()
	await _stand(p1, customer.global_position + out * 0.9, customer.global_position)
	var before := deliveries.score
	await _hold(KEY_SPACE, 0.3)
	check("the customer has it, for $%d" % PAY, customer.has_package and deliveries.score - before == PAY,
			"has it %s, $%d" % [customer.has_package, deliveries.score - before])


## Puts [param elf] at [param at], facing [param towards].
func _stand(elf: Elf, at: Vector3, towards: Vector3) -> void:
	elf.global_position = Vector3(at.x, 0, at.z)
	elf.look_at(Vector3(towards.x, 0, towards.z))
	await wait_frames(3)


func _tap(code: Key) -> void:
	await _hold(code, 2.0 / FPS)
	await after_grab()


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

extends GameTest
## A box still in the air as the day ends: the customer gets it, but it pays nothing and
## shows no money, as the day's money has already gone into the run.

const SEED := 2468


func run() -> void:
	RunState.reset()
	RunState.start_new_run(SEED)
	var level := load_level()
	disable_pests()
	var day := level.get_node(^"Day") as Day
	var run_node := level.get_node(^"Run") as Run
	var deliveries := run_node.deliveries
	await wait_frames(3)
	day.start_now()
	await until(func() -> bool: return not run_node.spawner.waiting_customers().is_empty(), 20.0)
	var customer := run_node.spawner.waiting_customers()[0]
	var box := (load("res://entities/package/package.tscn") as PackedScene).instantiate() as Package
	box.lifetime = 0.0
	box.item = customer.wanted_item
	box.packed = true
	level.add_child(box)
	var elf := get_nodes_in_group(&"players")[0] as Elf
	elf._pick_up(box)
	# From the middle of the board: in front of some homes is its edge.
	var at := customer.global_position + flat(-customer.global_position).normalized() * 3.5
	elf.global_position = Vector3(at.x, elf.global_position.y, at.z)
	var way := customer.global_position - elf.global_position
	elf.rotation.y = atan2(-way.x, -way.z)
	await wait_frames(3)
	Input.action_press(&"p1_use")
	await wait_frames(6)
	Input.action_release(&"p1_use")
	check("setup: the box is in the air", not elf.is_carrying() and not customer.has_package)
	day.end_day(true)
	var money := deliveries.score
	var popup := deliveries.last_popup_text
	await wait_seconds(1.8)
	check("the customer still gets it", not is_instance_valid(customer) or customer.has_package)
	check("but it adds no money", deliveries.score == money, "$%d, then $%d" % [money, deliveries.score])
	check("and shows none", deliveries.last_popup_text == popup, deliveries.last_popup_text)
	RunState.reset()

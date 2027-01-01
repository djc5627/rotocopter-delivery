extends GameTest
## Copter parts of two kinds at once, on the real board, worked by an elf's own buttons.
##
## "Everything's ready" with "Finds roll home": one honk, and every log and nothing else ends up
## in its bin. "Freeze the town" with "Carry six", "Pack anywhere" and "Hold to lob": in the
## ice, one hold boxes up six fish, the next lobs one to a customer across the board, and that
## customer's time hasn't moved.

const BOWL := preload("res://data/items/fishbowl.tres")
const LOG := preload("res://data/items/log.tres")
const FASTER := 3.0

var level: Node
var elf: Elf
var day: Day
var boosts: RunBoosts
var copter: Copter


func run() -> void:
	await _ready_and_roll()
	await _freeze_pack_and_lob()
	RunState.reset()


func _board(versions: Dictionary[StringName, StringName]) -> void:
	if level:
		level.free()
		await wait_frames(2)
	RunState.reset()
	RunState.forced_place = &"beetle_rocks"
	level = load_level()
	await wait_frames(3)
	disable_pests()
	# It would set player 1's touch_move.
	level.find_children("*", "TouchControls", true, false)[0].free()
	(level.find_children("*", "ThiefSpawner", true, false)[0] as Node).set_physics_process(false)
	boosts = level.find_children("*", "RunBoosts", true, false)[0] as RunBoosts
	day = get_first_node_in_group(&"days") as Day
	copter = get_first_node_in_group(Copter.GROUP) as Copter
	for part in versions:
		RunState.win_part(part, versions[part])
	copter.show_parts(RunState.parts, RunState.versions)
	boosts.apply()
	elf = null
	for each: Elf in get_nodes_in_group(&"players"):
		if each.player_index == 1:
			elf = each
	day.start_now()
	await wait_frames(3)


func _honk() -> void:
	elf.global_position = copter.global_position + Vector3(0.3, 0, 1.9)
	await wait_frames(2)
	await _hold(copter.horn().honk_time + 0.1)


func _hold(seconds: float) -> void:
	elf.touch_use = true
	await wait_seconds(seconds)
	elf.touch_use = false
	await wait_frames(2)


func _bin(item: DeliveryItem) -> ItemBin:
	return (get_first_node_in_group(&"depositors") as DepositZone).bin_for(item)


func _ready_and_roll() -> void:
	await _board({&"horn": &"ready", &"wheels": &"roll"})
	boosts._roll_home.roll_speed *= FASTER
	var trees := get_nodes_in_group(&"choppable_trees").filter(
			func(tree: ChoppableTree) -> bool: return tree.old_tree() == null)
	var logs := 0
	for tree: ChoppableTree in trees:
		logs += tree.logs_per_tree
	var had := _bin(LOG).stock()
	await _honk()
	check("one honk: every log is out", not copter.horn().can_honk()
			and get_nodes_in_group(&"packages").size() == logs and logs >= 9,
			"%d out of %d" % [get_nodes_in_group(&"packages").size(), logs])
	await until(func() -> bool: return get_nodes_in_group(&"packages").is_empty(), 20.0)
	check("all of them rolled into the bin, once each", _bin(LOG).stock() == had + logs
			and get_nodes_in_group(&"packages").is_empty(), "%d more, %d about"
			% [_bin(LOG).stock() - had, get_nodes_in_group(&"packages").size()])


func _freeze_pack_and_lob() -> void:
	await _board({&"horn": &"freeze", &"engine": &"six", &"wheels": &"pack", &"propeller": &"lob"})
	var spawner := day.spawner
	await until(func() -> bool: return not spawner.waiting_customers().is_empty(), 10.0)
	await wait_seconds(1.5)
	var customer := spawner.waiting_customers()[0]
	customer.wanted_item = BOWL
	await _honk()
	check("setup: frozen", day.is_frozen())
	var share := spawner.patience_share(customer)
	# Open ground in front of the copter, with the customer in the lob's way to go.
	elf.global_position = Vector3(-3.5, 0, 3.0)
	for i in 6:
		elf.take_new_item(BOWL, elf.global_position)
	check("setup: six fish", elf.carried_packages().size() == 6)
	await _hold(elf.lob().aim_after + 1.3)
	check("one hold: six boxes", elf.carried_packages().size() == 6
			and elf.carried_packages().all(func(box: Package) -> bool: return box.is_sealed()))
	elf.touch_use = true
	await wait_seconds(elf.lob().aim_after + 0.1)
	check("the next aims", elf.lob().is_aiming())
	elf.lob()._move_cursor(customer.global_position)
	await wait_frames(3)
	check("at the customer", elf.lob().stuck_to() == customer)
	check("whose time stood still", day.is_frozen() and is_equal_approx(spawner.patience_share(customer), share),
			"%.4f, was %.4f" % [spawner.patience_share(customer), share])
	var served := day.served
	elf.touch_use = false
	await until(func() -> bool: return day.served > served, 4.0)
	check("lobbed, it's served in the ice", day.served == served + 1 and day.is_frozen()
			and elf.carried_packages().size() == 5, "%d served, %d held" % [day.served, elf.carried_packages().size()])

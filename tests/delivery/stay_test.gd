extends GameTest
## Customers go back inside (CustomerSpawner.stay_time). One nobody serves goes
## stay_time after landing, not before, silently and with nothing missed, and
## the next customer gets their home. One served in the last second is served. A
## package for them that's in the air, or held by an elf within door_hold_range,
## holds the door, up to door_hold_max; the wrong package, one held further off
## and an empty-handed elf don't. One who's knocked down goes once they're up
## again. stay_bonus counts for those already waiting, stop() stops the clock, and
## with stay_time 0 nobody leaves. Run sets stay_time from the day's plan. Each part builds its own world: a floor, one
## Home at the middle facing +Z, and a spawner whose customers want a lamp.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SPORE_JAR := "res://data/items/spore_jar.tres"
const SEED := 4321
const STAY := 2.0
const HOLD_MAX := 1.0
## Slack on every timing check, in seconds.
const SLACK := 0.1

var world: Node3D
var spawner: CustomerSpawner
var customer: Character
## Seconds from the customer coming out to their time being up.
var due := 0.0
## How often customer_left, customer_gave_up and all_done fired.
var left := 0
var gave_up := 0
var done := 0


func run() -> void:
	await _test_leaves()
	await _test_home_used_again()
	await _test_served_late()
	await _test_in_the_air()
	await _test_held_close()
	await _test_knocked_down()
	await _test_bonus()
	await _test_stop()
	await _test_never()
	await _test_run_sets_it()


func _test_leaves() -> void:
	await _build()
	check("still coming out: the whole wait is left", customer.is_coming_out()
			and is_equal_approx(spawner.stay_left(customer), STAY) and customer.stay_share == 1.0,
			"%.2f s left, share %.2f" % [spawner.stay_left(customer), customer.stay_share])
	await wait_seconds(due - STAY * 0.5)
	check("half way: half the wait is left", absf(spawner.stay_left(customer) - STAY * 0.5) < SLACK
			and absf(customer.stay_share - 0.5) < SLACK,
			"%.2f s left, share %.2f" % [spawner.stay_left(customer), customer.stay_share])
	await wait_seconds(STAY * 0.5 - SLACK)
	check("not gone before stay_time", _is_waiting() and left == 0 and done == 0,
			"%d left, all_done %d times" % [left, done])
	check("counted while they wait", spawner.customers_left() == 1, "%d" % spawner.customers_left())
	await wait_seconds(SLACK * 2.0)
	check("going in after stay_time, their home still taken", left == 1 and is_instance_valid(customer)
			and customer.is_going_in() and spawner._free_homes().is_empty(), "%d left" % left)
	await wait_seconds(customer.come_out_time)
	check("then gone", not is_instance_valid(customer) and left == 1, "%d left" % left)
	check("nobody was missed or gave up", spawner.missed == 0 and gave_up == 0,
			"%d missed, %d gave up" % [spawner.missed, gave_up])
	check("no customers left, and all_done fired once", spawner.customers_left() == 0 and done == 1,
			"%d left, all_done %d times" % [spawner.customers_left(), done])
	check("their home is free again", spawner._free_homes().size() == 1
			and (spawner.get_homes()[0].customer == null), "%d free" % spawner._free_homes().size())


## One home, one wave of 2: the second gets the home once the first goes in.
func _test_home_used_again() -> void:
	# A shout would be a new Label3D anywhere in the tree.
	var said: Array[String] = []
	var listen := func(node: Node) -> void:
		if node is Label3D:
			said.append((node as Label3D).text)
	await _build(2)
	var first := customer
	node_added.connect(listen)
	await wait_seconds(due - SLACK)
	check("the second is held over while the first waits", spawner.held_over() == 1
			and _is_waiting(), "%d held" % spawner.held_over())
	await wait_seconds(SLACK * 2.0 + first.come_out_time)
	var out := spawner.waiting_customers()
	check("the second comes out at the same home", not is_instance_valid(first) and out.size() == 1
			and spawner.spawned_count == 2 and spawner.held_over() == 0,
			"%d out, %d spawned, %d held" % [out.size(), spawner.spawned_count, spawner.held_over()])
	check("all_done waits for the second", done == 0, "%d times" % done)
	node_added.disconnect(listen)
	check("no words pop up as they go", said.is_empty(), str(said))


func _test_served_late() -> void:
	await _build()
	var elf := _add_elf(1.0, LAMP)
	await wait_seconds(due - 0.5)
	check("late: under a second left", _is_waiting() and spawner.stay_left(customer) < 1.0,
			"%.2f s" % spawner.stay_left(customer))
	Input.action_press("p1_grab")
	await wait_frames(3)
	Input.action_release("p1_grab")
	check("served in the last second", customer.has_package and not elf.is_carrying())
	await wait_seconds(0.5 + HOLD_MAX + SLACK)
	check("served: they don't go inside", left == 0 and is_instance_valid(customer)
			and not customer.gave_up, "%d left" % left)
	check("served: all_done fired once", done == 1, "%d times" % done)


func _test_in_the_air() -> void:
	await _build()
	await wait_seconds(due - SLACK)
	var package := _throw_up(LAMP)
	await wait_seconds(SLACK + HOLD_MAX - SLACK)
	check("a package for them in the air holds the door", package.is_flying() and _is_waiting()
			and spawner.stay_left(customer) == 0.0, "flying %s, %d left" % [package.is_flying(), left])
	await wait_seconds(SLACK * 2.0)
	check("in the air: not past door_hold_max", package.is_flying() and left == 1,
			"flying %s, %d left" % [package.is_flying(), left])

	await _build()
	await wait_seconds(due - SLACK)
	package = _throw_up(SPORE_JAR)
	await wait_seconds(SLACK * 2.0)
	check("the wrong package in the air doesn't", package.is_flying() and left == 1,
			"flying %s, %d left" % [package.is_flying(), left])


func _test_held_close() -> void:
	await _build()
	var elf := _add_elf(spawner.door_hold_range - 0.3, LAMP)
	await wait_seconds(due + HOLD_MAX - SLACK)
	check("a package held close by holds the door", elf.is_carrying() and _is_waiting(),
			"%d left" % left)
	await wait_seconds(SLACK * 2.0)
	check("held: not past door_hold_max", elf.is_carrying() and left == 1, "%d left" % left)

	await _build()
	_add_elf(spawner.door_hold_range - 0.3, LAMP)
	await wait_seconds(due + SLACK)
	var held_on := _is_waiting()
	(get_first_node_in_group(&"players") as Elf).global_position.z += 5.0
	await wait_seconds(SLACK)
	check("the elf walks off: they go at once", held_on and left == 1,
			"held %s, %d left" % [held_on, left])

	await _build()
	_add_elf(spawner.door_hold_range - 0.3, SPORE_JAR)
	await wait_seconds(due + SLACK)
	check("the wrong package held close by doesn't", left == 1, "%d left" % left)

	await _build()
	_add_elf(spawner.door_hold_range + 0.3, LAMP)
	await wait_seconds(due + SLACK)
	check("held too far off doesn't", left == 1, "%d left" % left)

	await _build()
	_add_elf(1.0, "")
	await wait_seconds(due + SLACK)
	check("an empty-handed elf doesn't", left == 1, "%d left" % left)


func _test_knocked_down() -> void:
	await _build()
	await wait_seconds(due - SLACK)
	customer.bonk(null, customer.global_position, Vector3.BACK)
	await wait_seconds(SLACK * 3.0)
	check("knocked down as their time runs out: not sent in", _is_waiting()
			and customer.state == Character.State.DOWN and left == 0, "%d left" % left)
	var went := await until(func() -> bool: return left == 1, 20.0)
	check("they go in once they're back on their feet", went, "%d left" % left)


func _test_bonus() -> void:
	await _build()
	await wait_seconds(due - SLACK)
	spawner.stay_bonus = 1.0
	await wait_seconds(1.0)
	check("stay_bonus keeps out someone already waiting", _is_waiting(), "%d left" % left)
	await wait_seconds(SLACK * 2.0)
	check("and they go once it's over", left == 1, "%d left" % left)


func _test_stop() -> void:
	await _build()
	await wait_seconds(due - SLACK)
	spawner.stop()
	var before := spawner.stay_left(customer)
	await wait_seconds(1.0)
	var after := spawner.stay_left(customer) if _is_waiting() else -1.0
	check("after stop() the clock stands still and nobody goes in", before > 0.0 and after == before,
			"%.2f s left, was %.2f" % [after, before])


func _test_never() -> void:
	await _build(1, 0.0)
	spawner.stay_bonus = 0.5
	await wait_seconds(due + STAY)
	check("with stay_time 0 nobody leaves, bonus or not", _is_waiting() and left == 0
			and spawner.stay_left(customer) == INF and customer.stay_share == 1.0,
			"%d left, share %.2f" % [left, customer.stay_share])


## Run copies the day's stay_time onto the spawner.
func _test_run_sets_it() -> void:
	await _build(1, 0.0)
	var today := DayPlan.new()
	today.stay_time = 33.0
	var board_run := Run.new()
	board_run.plan = RunPlan.new()
	board_run.plan.days.append(today)
	board_run.spawner = spawner
	RunState.reset()
	world.add_child(board_run)
	check("Run gives the spawner the day's stay_time", spawner.stay_time == today.stay_time,
			"%.1f s" % spawner.stay_time)
	RunState.reset()


func _is_waiting() -> bool:
	return is_instance_valid(customer) and customer.wants_package()


## A fresh world with one wave of [param count], and its first customer just out.
func _build(count := 1, stay := STAY) -> void:
	if is_instance_valid(world):
		world.free()
	left = 0
	gave_up = 0
	done = 0
	world = make_world()
	world.add_child((load(HOME_SCENE) as PackedScene).instantiate())
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([count])
	spawner.items = [load(LAMP) as DeliveryItem]
	spawner.stay_time = stay
	spawner.door_hold_max = HOLD_MAX
	spawner.customer_left.connect(func(_c: Character, _h: Home) -> void: left += 1)
	spawner.customer_gave_up.connect(func(_c: Character, _h: Home) -> void: gave_up += 1)
	spawner.all_done.connect(func() -> void: done += 1)
	world.add_child(spawner)
	await until(func() -> bool: return spawner.spawned_count > 0, 1.0)
	customer = spawner.waiting_customers()[0]
	due = customer.come_out_time + stay


## A packed box of the item at [param path], not in the tree yet.
func _package(path: String) -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = load(path) as DeliveryItem
	package.packed = true
	return package


## An elf [param distance] in front of the customer, facing them, holding the item at
## [param path] packed (nothing with "").
func _add_elf(distance: float, path: String) -> Elf:
	var at := customer.global_position + Vector3.BACK * distance
	var elf := add_scene(ELF_SCENE, at, world) as Elf
	if path != "":
		elf._pick_up(_package(path))
	return elf


## Throws the item at [param path], packed, straight up far from the customer: in
## the air for about 4 s.
func _throw_up(path: String) -> Package:
	var package := _package(path)
	world.add_child(package)
	package.launch(Vector3(30, 1, 10), Vector3.UP * 20.0)
	return package

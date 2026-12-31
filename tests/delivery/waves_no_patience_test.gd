extends GameTest
## Customers wait until they're served, however long that takes: on a day Run has set
## up from a DayPlan, two customers are both still out
## LONG_WAIT seconds after they came, with a bubble, still counted and with nothing
## missed. Served then, both count. Split from waves_test.gd
## because the wait is long. Builds its own world: a floor, two Homes, a spawner and a
## Run with a one-day plan that leaves everything it can at its default.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
const SEED := 4321
## Seconds they're left waiting. They once went back inside after 80 and 120 s.
const LONG_WAIT := 200.0

var spawner: CustomerSpawner
var served := 0


func run() -> void:
	RunState.reset()
	var world := make_world()
	for i in 2:
		add_scene(HOME_SCENE, Vector3(i * 10.0 - 5.0, 0, 0), world)
	spawner = CustomerSpawner.new()
	spawner.auto_start = false
	spawner.items = [load(LAMP) as DeliveryItem]
	spawner.customer_served.connect(func(_c: Character, _h: Home) -> void: served += 1)
	world.add_child(spawner)
	var today := DayPlan.new()
	today.wave_times = PackedFloat32Array([0.0])
	today.wave_sizes = PackedInt32Array([2])
	var board_run := Run.new()
	board_run.plan = RunPlan.new()
	board_run.plan.days.append(today)
	board_run.spawner = spawner
	board_run.new_run_seed = SEED
	world.add_child(board_run)
	await wait_frames(3)
	spawner.start()
	await wait_frames(2)
	var out := spawner.waiting_customers()
	check("setup: two are out", out.size() == 2,
			"%d out" % out.size())
	if out.size() != 2:
		return

	await wait_seconds(LONG_WAIT)
	_check_waiting("the first", out[0])
	_check_waiting("the second", out[1])
	check("nobody was missed, and both are still counted", spawner.missed == 0 and spawner.customers_left() == 2,
			"%d missed, %d left" % [spawner.missed, spawner.customers_left()])
	for customer: Variant in out:
		if is_instance_valid(customer):
			_serve(customer as Character)
	await wait_frames(3)
	check("served after all that, both count", served == 2 and spawner.customers_left() == 0,
			"%d served" % served)
	RunState.reset()


## [param customer] may have been freed.
func _check_waiting(label: String, customer: Variant) -> void:
	var there := is_instance_valid(customer)
	var who: Character = customer if there else null
	check("%s is still waiting after %d s" % [label, LONG_WAIT], there and who.wants_package()
			and not who.gave_up and who.shows_wanted_icon() and spawner.waiting_customers().has(who),
			"still there: %s" % there)


func _serve(customer: Character) -> void:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = customer.wanted_item
	customer.serve_by_mailbox(package)

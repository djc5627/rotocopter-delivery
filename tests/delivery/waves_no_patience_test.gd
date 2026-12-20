extends GameTest
## CustomerSpawner waves: customers have no patience. One customer left
## waiting LONG_WAIT seconds is still waiting, has not given up, and is still
## counted in customers_left(). Split from waves_test.gd because the wait is
## long. Builds its own world: a floor, one Home and a spawner with one wave
## of one.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const SEED := 4321
## Seconds the customer is left waiting (the old patience was 40 to 70 s).
const LONG_WAIT := 200.0


func run() -> void:
	var world := make_world()
	var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
	world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	world.add_child(spawner)
	await wait_frames(3)
	var waiting := spawner.waiting_customers()
	check("one customer out", waiting.size() == 1, "%d" % waiting.size())
	if waiting.is_empty():
		return
	var customer := waiting[0]
	await wait_seconds(LONG_WAIT)
	var valid := is_instance_valid(customer)
	check("still waiting after %d s" % LONG_WAIT, valid and customer.wants_package()
			and not customer.gave_up and spawner.missed == 0 and spawner.customers_left() == 1,
			"freed %s, gave up %s, %d missed, %d left" % [not valid, valid and customer.gave_up,
			spawner.missed, spawner.customers_left()])

extends GameTest
## Patience: each customer the CustomerSpawner puts out has a ProgressRing
## over their head showing the share of patience_time left, green, then yellow
## below patience_yellow, red below patience_red. At zero they give up, missed
## goes up and customer_gave_up fires once; after give_up_linger they shrink
## away over give_up_shrink_time and are freed, and a new customer comes out.
## An elf's hand-over hold on a customer pauses their patience and hides
## their ring. Builds its own worlds: a floor, two GreyboxHomes facing +Z and
## a spawner with a short patience_time (one customer waiting); the second
## world adds an elf.

const HOME_SCENE := "res://world/neighbourhood/greybox_home.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const SEED := 4321
const PATIENCE := 2.0
const RESPAWN := 0.5

var gave_up: Array = []


func run() -> void:
	var spawner := _build_world(Vector3.ZERO)
	spawner.customer_gave_up.connect(func(c: Character, h: GreyboxHome) -> void: gave_up.append([c, h]))
	await wait_frames(3)
	var customers := spawner.waiting_customers()
	check("one customer waiting", customers.size() == 1, "%d" % customers.size())
	if customers.is_empty():
		return
	var customer := customers[0]
	var ring := spawner.patience_ring(customer)
	check("the customer has a patience ring", ring != null)
	if ring == null:
		return
	check("the ring shows at the start, over their head", ring.visible and ring.lit_segments() > 0
			and _flat(ring.global_position - customer.global_position).length() < 0.05
			and ring.global_position.y > customer.global_position.y + 1.5,
			"visible %s, at %s, %d lit" % [ring.visible, ring.global_position, ring.lit_segments()])
	check("the ring is green at the start", ring.get_color() == spawner.patience_green_color,
			str(ring.get_color()))
	var full_lit := ring.lit_segments()

	# Yellow once the share left drops below patience_yellow.
	await wait_seconds(spawner.patience_time * (1.0 - spawner.patience_yellow) + 0.1)
	check("the ring turns yellow below patience_yellow", ring.get_color() == spawner.patience_yellow_color,
			"%s, %.2f s left" % [ring.get_color(), spawner.patience_left(customer)])
	check("the ring empties as patience runs down", ring.lit_segments() < full_lit,
			"%d of %d lit" % [ring.lit_segments(), full_lit])
	# Red below patience_red.
	await wait_seconds(spawner.patience_time * (spawner.patience_yellow - spawner.patience_red))
	check("the ring turns red below patience_red", ring.get_color() == spawner.patience_red_color,
			"%s, %.2f s left" % [ring.get_color(), spawner.patience_left(customer)])
	check("still waiting before patience runs out", customer.wants_package() and gave_up.is_empty()
			and spawner.missed == 0)

	# Out of patience: no later than patience_time after the start.
	var waited := 0
	while customer.wants_package() and waited < 60:
		await wait_frames(1)
		waited += 1
	check("at zero patience the customer gives up", customer.gave_up)
	check("missed goes up by one", spawner.missed == 1, "%d missed" % spawner.missed)
	check("customer_gave_up fires once, with the customer", gave_up.size() == 1 and gave_up[0][0] == customer,
			"%d emitted" % gave_up.size())
	check("the patience ring goes", not is_instance_valid(ring) or not ring.visible)

	# Lingers, then shrinks away and is freed; a new customer comes out.
	await wait_seconds(spawner.give_up_linger - 0.2)
	check("they linger after giving up", is_instance_valid(customer))
	await wait_seconds(0.2 + spawner.give_up_shrink_time * 0.5)
	var visual := customer.get_node("Visual") as Node3D if is_instance_valid(customer) else null
	check("then they shrink", visual != null and visual.scale.x < 0.9 and visual.scale.x > 0.0,
			str(visual.scale) if visual else "gone")
	await wait_seconds(spawner.give_up_shrink_time * 0.5 + 0.1)
	check("and are freed", not is_instance_valid(customer))
	var fresh := spawner.waiting_customers()
	check("a new customer waits", fresh.size() == 1 and fresh[0] != customer and fresh[0].wants_package(),
			"%d waiting" % fresh.size())
	check("the new customer has its own patience ring, counting down", fresh.size() == 1
			and spawner.patience_ring(fresh[0]) != null and spawner.patience_ring(fresh[0]).visible
			and spawner.patience_left(fresh[0]) > 0.0
			and spawner.patience_left(fresh[0]) < spawner.patience_time)

	await _check_pause()


## An elf holding a hand-over on a customer for longer than patience_time
## pauses their patience and hides their ring; letting go resumes it.
func _check_pause() -> void:
	var spawner := _build_world(Vector3(300, 0, 0))
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(300, 0, 8)
	spawner.get_parent().add_child(elf)
	await wait_frames(3)
	var customer := spawner.waiting_customers()[0]
	var ring := spawner.patience_ring(customer)
	# A hold long enough to outlast the patience without handing over.
	elf.hand_over_time = spawner.patience_time * 4.0
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate())
	elf.global_position = Vector3(customer.global_position.x, 0.0, customer.global_position.z + 1.0)
	await wait_frames(2)
	await _key(KEY_SPACE, true)
	await wait_frames(2)
	check("the elf's hold is on the customer", elf.hand_over_target() == customer)
	var left := spawner.patience_left(customer)
	await wait_seconds(spawner.patience_time * 1.5)
	check("a hand-over hold longer than the patience doesn't make them give up",
			is_instance_valid(customer) and customer.wants_package() and spawner.missed == 0,
			"%d missed" % spawner.missed)
	check("patience doesn't run down during the hold", absf(spawner.patience_left(customer) - left) < 0.05,
			"%.2f then %.2f" % [left, spawner.patience_left(customer)])
	check("the patience ring is hidden during the hold", is_instance_valid(ring) and not ring.visible)
	check("the elf's ring shows over them instead", elf.get_hand_over_ring().visible)
	await _key(KEY_SPACE, false)
	await wait_frames(2)
	check("letting go shows the patience ring again", is_instance_valid(ring) and ring.visible)
	await wait_seconds(left + 0.2)
	check("after letting go, patience runs out again", is_instance_valid(customer) and customer.gave_up
			and spawner.missed == 1,
			"%.2f s left" % spawner.patience_left(customer))


## A world at [param offset]: a floor, two homes facing +Z and a spawner with
## a short patience, waiting for one customer.
func _build_world(offset: Vector3) -> CustomerSpawner:
	var world := Node3D.new()
	world.position = offset
	root.add_child(world)
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 40)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	floor.add_child(shape)
	world.add_child(floor)
	for i in 2:
		var home: GreyboxHome = (load(HOME_SCENE) as PackedScene).instantiate()
		home.name = "Home%d" % i
		home.position = Vector3(i * 12.0 - 6.0, 0, 0)
		world.add_child(home)
	var spawner := CustomerSpawner.new()
	spawner.spawn_seed = SEED
	spawner.waiting_count = 1
	spawner.patience_time = PATIENCE
	spawner.respawn_delay = RESPAWN
	world.add_child(spawner)
	return spawner


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)

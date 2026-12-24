extends GameTest
## A customer whose time is nearly up shuffles towards its door, then hops in
## (Character.show_leaving and go_in, worked by the CustomerSpawner). Only the
## visual moves, never past the door; the bubble's anchor goes with it; it glances
## at the door; more time brings it back gently; being served or knocked down puts
## it back on the body at once. The hop starts where the visual is, even in the
## middle of a nag's jump, and ends small at the open door, where the customer is
## freed. Nothing can hit or serve them on the way. Builds its own scenes: a
## mushroom home turned 70 degrees with a spawner.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const ITEM := "res://data/items/fishbowl.tres"
const TURN := 70.0
const STAY := 6.0
const LEAVING := 4.0
## The most the visual may move in one frame of shuffling, in m.
const MAX_STEP := 0.03

var world: Node3D
var home: Home
var spawner: CustomerSpawner
var customer: Character
var visual: Node3D


func run() -> void:
	await _test_shuffle()
	await _test_short_gap()
	await _test_more_time()
	await _test_served()
	await _test_claims()
	await _test_knock_down()
	await _test_go_in()
	await _test_go_in_mid_jump()
	await _test_after_stop()


func _test_shuffle() -> void:
	await _start()
	var spot := customer.global_position
	await wait_seconds(customer.come_out_time + STAY - LEAVING - 0.2)
	check("before leaving_time: the visual is on the body", visual.position.length() < 0.001,
			"%.3f m off" % visual.position.length())
	var way := flat(home.door_position() - spot)
	var last := visual.position
	var biggest_step := 0.0
	var off_line := 0.0
	var body_moved := 0.0
	var anchor_off := 0.0
	var turned := 0.0
	var halfway := 0.0
	var frames := roundi((LEAVING + 0.1) * FPS)
	for i in frames:
		await physics_frame
		biggest_step = maxf(biggest_step, visual.position.distance_to(last))
		last = visual.position
		var moved := flat(visual.global_position - customer.global_position)
		off_line = maxf(off_line, (moved - moved.project(way.normalized())).length())
		body_moved = maxf(body_moved, customer.global_position.distance_to(spot))
		anchor_off = maxf(anchor_off, flat(customer.head_top() - visual.global_position).length())
		turned = maxf(turned, flat(-customer.global_basis.z).angle_to(flat(-visual.global_basis.z)))
		if i == frames / 2:
			halfway = moved.length()
	var went := flat(visual.global_position - customer.global_position)
	check("the visual ends leaving_shuffle towards the door",
			absf(went.length() - customer.leaving_shuffle) < 0.03 and went.normalized().dot(way.normalized()) > 0.99,
			"%.2f m, way %.2f" % [went.length(), went.normalized().dot(way.normalized())])
	check("half way through it's half way there", absf(halfway - customer.leaving_shuffle * 0.5) < 0.05,
			"%.2f m" % halfway)
	check("straight at the door, smoothly", off_line < 0.01 and biggest_step < MAX_STEP,
			"%.3f m off, steps up to %.3f" % [off_line, biggest_step])
	check("the body stays, still waiting", body_moved < 0.02 and customer.wants_package()
			and customer.collision_layer != 0, "%.3f m" % body_moved)
	check("the bubble's anchor goes with the visual", anchor_off < 0.001, "%.3f m off" % anchor_off)
	check("it glances back at the door", turned > PI * customer.glance_share * 0.8, "%.0f degrees" % rad_to_deg(turned))
	await _end()


## The door closer than leaving_shuffle: it stops there.
func _test_short_gap() -> void:
	await _start()
	var door := customer.global_position + home.global_basis.z * -0.3
	spawner.stop()
	await wait_seconds(customer.come_out_time + customer.come_out_squash_time + 0.1)
	var furthest := 0.0
	for i in ceili(customer.leaving_ease_time * FPS) + 10:
		customer.show_leaving(1.0, door)
		await physics_frame
		furthest = maxf(furthest, flat(visual.position).length())
	check("a door 0.3 m away: it stops at the door", absf(furthest - 0.3) < 0.01, "%.2f m" % furthest)
	await _end()


func _test_more_time() -> void:
	await _start()
	await _shuffle_most()
	spawner.stay_bonus = 60.0
	var last := visual.transform
	var biggest_step := 0.0
	var biggest_turn := 0.0
	var before := flat(visual.position).length()
	for i in ceili(customer.leaving_ease_time * FPS) + 5:
		await physics_frame
		biggest_step = maxf(biggest_step, visual.position.distance_to(last.origin))
		biggest_turn = maxf(biggest_turn, visual.basis.z.angle_to(last.basis.z))
		last = visual.transform
	check("more time: back on the body", before > 0.3 and visual.transform.is_equal_approx(Transform3D.IDENTITY),
			"from %.2f m to %s" % [before, visual.transform])
	check("more time: gently", biggest_step < MAX_STEP and rad_to_deg(biggest_turn) < 25.0,
			"steps up to %.3f m, %.0f degrees" % [biggest_step, rad_to_deg(biggest_turn)])
	await _end()


func _test_served() -> void:
	await _start()
	await _shuffle_most()
	var before := flat(visual.position).length()
	var package := _package()
	world.add_child(package)
	customer.catch(package, customer.global_position + Vector3.UP, home.global_basis.z * -1.0)
	check("served: the visual is back on the body", before > 0.3 and flat(visual.position).length() < 0.001,
			"from %.2f m to %.2f" % [before, flat(visual.position).length()])
	await wait_frames(20)
	check("served: it stays there, package in hand", flat(visual.position).length() < 0.001
			and customer.carried_package() == package and not customer.is_going_in())
	await _end()


## A throw landing close by, which they walk over to.
func _test_claims() -> void:
	await _start()
	await _shuffle_most()
	var package := _package()
	package.position = customer.global_position + home.global_basis.z * 3.0
	world.add_child(package)
	customer.claim(package)
	check("claiming a package: the visual is back on the body", visual.transform.is_equal_approx(Transform3D.IDENTITY)
			and customer.state == Character.State.COLLECTING)
	await wait_frames(10)
	check("claiming: it stays there", flat(visual.position).length() < 0.001)
	await _end()


func _test_knock_down() -> void:
	await _start()
	await _shuffle_most()
	var before := flat(visual.position).length()
	customer.bonk(null, customer.global_position + Vector3.UP, home.global_basis.x * 8.0)
	var torso := customer.get_node_or_null("Ragdoll/Torso") as Node3D
	var away := flat(torso.global_position - customer.global_position).length() if torso else -1.0
	check("knocked down: the ragdoll starts on the body", before > 0.3 and torso != null and away < 0.25
			and customer.state == Character.State.DOWN, "%.2f m" % away)
	var furthest := 0.0
	while customer.state == Character.State.DOWN or customer.state == Character.State.GETTING_UP:
		await physics_frame
		furthest = maxf(furthest, flat(visual.position).length())
	check("knocked down: no shuffle until it's up", furthest < 0.001, "%.2f m" % furthest)
	await _end()


func _test_go_in() -> void:
	await _start()
	await wait_seconds(customer.come_out_time + STAY - 0.1)
	var last := visual.global_position
	while not customer.is_going_in():
		last = visual.global_position
		await physics_frame
	check("the hop starts where the shuffle got to", last.distance_to(visual.global_position) < 0.1
			and flat(visual.position).length() > 0.5, "%.3f m away" % last.distance_to(visual.global_position))
	check("the home's door opens", home.is_physics_processing())
	check("no more bubble, and it's not waiting", not customer.shows_wanted_icon()
			and not customer.wants_package() and spawner.waiting_customers().is_empty())

	var layer := customer.collision_layer
	var zone := (customer.get_node("BonkZone") as Area3D).collision_layer
	var knocked := customer.bonk(null, customer.global_position + Vector3.UP, home.global_basis.x * 8.0)
	check("nothing hits it on the way", layer == 0 and zone == 0 and not knocked and customer.is_going_in()
			and customer.state != Character.State.DOWN, "layers %d, %d" % [layer, zone])

	var spot := customer.global_position
	var door := home.door_position()
	var from := flat(door - visual.global_position).length()
	var frames := 0
	var highest := 0.0
	var backwards := 0.0
	var body_moved := 0.0
	var free_early := false
	var last_away := from
	var last_pose := visual.global_transform
	var door_open := 0.0
	while is_instance_valid(customer) and frames < 300:
		last_pose = visual.global_transform
		var away := flat(door - last_pose.origin).length()
		backwards = maxf(backwards, away - last_away)
		last_away = away
		highest = maxf(highest, last_pose.origin.y - spot.y)
		body_moved = maxf(body_moved, customer.global_position.distance_to(spot))
		free_early = free_early or not spawner._free_homes().is_empty()
		door_open = home.door_open_amount()
		await physics_frame
		frames += 1
	check("it's freed at the end, after a hop", not is_instance_valid(customer) and frames > 10, "%d frames" % frames)
	check("it ends at the door, small", last_away < 0.1 and last_pose.basis.get_scale().y < 0.5,
			"%.2f m away, scale %.2f" % [last_away, last_pose.basis.get_scale().y])
	check("it hops, always nearer the door, and the body stays", highest > 0.3 and backwards < 0.01
			and body_moved < 0.001, "%.2f m high, %.3f back, body %.3f" % [highest, backwards, body_moved])
	check("the door is still open as it goes through", door_open >= 1.0, "%.2f" % door_open)
	await wait_frames(2)
	check("its home is taken until then, and free after", not free_early and spawner._free_homes().size() == 1)
	check("the door shuts behind it", await until(func() -> bool: return home.door_open_amount() <= 0.0, 2.0))
	await _end()


func _test_go_in_mid_jump() -> void:
	await _start()
	await wait_seconds(customer.come_out_time + STAY - 1.0)
	customer.nag.go_frantic(0.0)
	await until(func() -> bool: return visual.position.y > customer.nag.jump_max * 0.7, 1.0)
	var before := visual.position
	var went := customer.go_in(home.door_position())
	check("in the middle of a jump: the hop starts from there", went and before.y > 0.5
			and visual.position.distance_to(before) < 0.001, "%s, was %s" % [visual.position, before])
	await _end()


## The day ending on the way doesn't leave them there.
func _test_after_stop() -> void:
	await _start()
	await wait_seconds(customer.come_out_time + STAY - 0.1)
	await until(func() -> bool: return customer.is_going_in(), 1.0)
	spawner.stop()
	check("the day ends on the way in: still freed", await until(func() -> bool:
			return not is_instance_valid(customer), 2.0))
	await _end()


## Waits until the customer is most of the way through its last seconds.
func _shuffle_most() -> void:
	await wait_seconds(customer.come_out_time + STAY - 0.7)


## A sealed package of what the customer wants.
func _package() -> Package:
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.lifetime = 0.0
	package.item = customer.wanted_item
	return package


## A fresh world with one customer just out, and nobody to follow it.
func _start() -> void:
	world = make_world()
	home = (load(HOME_SCENE) as PackedScene).instantiate() as Home
	home.style = Home.Style.MUSHROOM
	home.width = 1.6
	home.depth = 1.5
	home.wall_height = 1.32
	home.roof_height = 1.4
	home.has_mailbox = false
	home.has_yard = false
	home.customer_distance = 1.0
	home.position = Vector3(-3, 0, 2)
	home.rotation.y = deg_to_rad(TURN)
	world.add_child(home)
	spawner = CustomerSpawner.new()
	spawner.spawn_seed = 7
	spawner.auto_start = false
	spawner.wave_times = PackedFloat32Array([0.0])
	spawner.wave_sizes = PackedInt32Array([1])
	spawner.items = [load(ITEM) as DeliveryItem]
	spawner.stay_time = STAY
	spawner.leaving_time = LEAVING
	world.add_child(spawner)
	await wait_frames(3)
	spawner.start()
	customer = spawner.waiting_customers()[0]
	visual = customer.get_node("Visual") as Node3D


func _end() -> void:
	world.queue_free()
	await wait_frames(2)

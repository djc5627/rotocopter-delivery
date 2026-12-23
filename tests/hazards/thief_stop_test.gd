extends GameTest
## Stopping the board thief: an empty-handed elf's press facing it within
## whack_range (a whack), or a thrown package, knocks it over once; walking
## into it, or a press with it behind the elf or out of reach, doesn't. What it stole drops
## loose, still addressed, for an elf to pick up, and it runs off the way it
## came without ever sending escaped. At the counter, with the thief behind
## the elf, a press takes a box and knocks nothing over.
## Each part builds its own world, as in board_thief_test.gd: a floor, a home
## to address packages to, and a thief coming in from +X. Its target is
## usually a box on a one-slot counter whose stand point is at (2, 0, 18), with
## the thief standing STAND_OFF out from it so no elf near the thief has the
## box in reach.

const HOME_SCENE := "res://world/neighbourhood/home.tscn"
const COUNTER_SCENE := "res://entities/post_office/package_counter.tscn"
const LAMP := "res://data/items/lamp.tres"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const COUNTER_AT := Vector3(0, 0, 15)
const EDGE := Vector3(9, 0, 18)
const GATE := Vector3(6, 0, 18)
const AREA := Rect2(-8, 12, 16, 12)
## How far inside or outside whack_range an elf is put, in m.
const MARGIN := 0.15
## How far from the thief an elf stands for the whack checks, in m.
const NEAR := 0.8
## Where the thief stands to take its target box.
const TARGET_STAND := Vector3(2, 0, 18)
## The thieves' shelf_stand_off here: far enough that the box stays out of
## the elves' pickup_range.
const STAND_OFF := 2.0

var world: Node3D
var counter: PackageCounter
var homes: Array[Home] = []
var thief: Thief
var knocks := 0
## by_throw of every knocked_down.
var throws: Array[bool] = []
var escapes := 0
var gones := 0
## True once _add_target has built this world's target: thieves stand
## STAND_OFF out from it.
var far_target := false


func run() -> void:
	await _whack()
	await _carrier_faces_it()
	await _knocks_the_nearest()
	await _counter_with_a_thief_behind()
	await _throw()
	await _throws_point_blank()
	await _drops_what_it_stole()
	await _knocked_on_the_way_in()


## Facing it just out of whack_range, a press knocks nothing over; behind it
## at NEAR, nothing, even pressing the button; turned to face it at NEAR,
## nothing without a press; a press knocks it down, the elf leans into it, and
## it stays down for down_time, then runs off.
func _whack() -> void:
	await _build_world(false)
	_add_target()
	await _start_rummaging()
	# On its +Z side; rotation 0 faces -Z, at the thief.
	var elf := _add_elf(thief.global_position + Vector3(0, 0, _whack_range() + MARGIN))
	await wait_seconds(0.3)
	await _press()
	check("facing it just out of whack_range, a press doesn't knock it over", elf.faces(thief.global_position)
			and elf.use_presses == 1 and knocks == 0 and thief.is_active(), "%d knocks" % knocks)

	elf.global_position = thief.global_position + Vector3(0, 0, NEAR)
	elf.rotation.y = PI
	await wait_seconds(elf.whack_cooldown + 0.1)
	check("with it NEAR behind, nothing happens", NEAR < elf.whack_range and knocks == 0
			and thief.is_active(), "%d knocks" % knocks)
	await _press()
	check("pressing the button with it behind knocks nothing over", elf.use_presses == 2 and knocks == 0
			and thief.is_active(), "%d presses, %d knocks" % [elf.use_presses, knocks])

	var visual := elf.get_node("Visual") as Node3D
	await wait_seconds(maxf(elf.whack_cooldown, elf.knock_lean_time) + 0.1)
	var rest := visual.transform
	var at := thief.global_position
	elf.global_position = thief.global_position + Vector3(0, 0, NEAR)
	elf.rotation.y = 0.0
	await wait_seconds(0.3)
	check("turned to face it, walking into it doesn't knock it over", knocks == 0 and thief.is_active(),
			"%d knocks" % knocks)
	Input.action_press("p1_use")
	await wait_frames(1)
	Input.action_release("p1_use")
	check("a press facing it knocks it over", knocks == 1 and not thief.is_active()
			and thief.state() == Thief.State.DOWN, "%d knocks, state %d" % [knocks, thief.state()])
	var leaned := 0.0
	var lean_towards := Vector3.ZERO
	for i in ceili(elf.knock_lean_time * FPS) + 3:
		var angle := visual.global_basis.y.angle_to(Vector3.UP)
		if angle > leaned:
			leaned = angle
			lean_towards = _flat(visual.global_basis.y).normalized()
		await wait_frames(1)
	check("the elf leans towards the thief", leaned > deg_to_rad(elf.knock_lean_degrees * 0.8)
			and lean_towards.z < -0.9, "%.0f degrees towards %s" % [rad_to_deg(leaned), lean_towards])
	check("and is upright again after", visual.transform.is_equal_approx(rest))
	var up := (thief.get_node("Visual") as Node3D).global_basis.y
	check("the thief lies tipped away from the elf", up.z < -0.95, "its up is %s" % up)
	check("still facing it, it's knocked over once", knocks == 1)
	var down_for := ceili(thief.down_time * FPS) - ceili(elf.knock_lean_time * FPS) - 4
	await wait_frames(down_for - 4)
	check("it stays down for down_time", thief.state() == Thief.State.DOWN
			and thief.global_position.is_equal_approx(at))
	await wait_frames(10)
	check("then runs off", thief.state() == Thief.State.FLEEING
			and not thief.global_position.is_equal_approx(at), "state %d" % thief.state())
	check("back on its feet", (thief.get_node("Visual") as Node3D).basis.is_equal_approx(Basis.IDENTITY))


## A carrying elf doesn't knock it over: with the thief NEAR behind, nothing;
## turned to face it, still nothing; just after the box is knocked loose,
## still nothing without a press.
func _carrier_faces_it() -> void:
	await _build_world(false)
	_add_target()
	await _start_rummaging()
	var elf := _add_elf(thief.global_position + Vector3(0, 0, NEAR))
	elf.rotation.y = PI
	var carried := _add_package()
	elf._pick_up(carried)
	await wait_seconds(0.3)
	check("carrying, with it NEAR behind, nothing happens", knocks == 0 and thief.is_active(),
			"%d knocks" % knocks)
	elf.rotation.y = 0.0
	await wait_frames(1)
	await wait_seconds(0.3)
	check("carrying and facing it, the elf still doesn't knock it over", knocks == 0 and thief.is_active(),
			"%d knocks, state %d" % [knocks, thief.state()])
	check("and keeps its box", elf.carried_package() == carried)
	elf.knock_carried_loose(Vector3.RIGHT, 2.0)
	await wait_frames(2)
	await wait_seconds(0.3)
	check("after its box is knocked loose, facing it with no press, the elf doesn't knock it over",
			knocks == 0 and thief.is_active() and not elf.is_carrying() and elf.whack_target() == thief,
			"%d knocks, state %d" % [knocks, thief.state()])


## Two thieves in front, held still, the nearer one second in the group: a
## press whacks it first, the next press (after whack_cooldown) the other; one
## right under the elf is knocked over the way the elf faces.
func _knocks_the_nearest() -> void:
	await _build_world(false)
	_start_thief()
	var far := thief
	_start_thief()
	var near := thief
	far.set_physics_process(false)
	near.set_physics_process(false)
	var elf := _add_elf(Vector3(0, 0, 18))
	elf.set_physics_process(false)
	await wait_frames(2)
	# Rotation 0 faces -Z: both in front.
	far.global_position = Vector3(0.2, 0, 18.0 - elf.whack_range * 0.8)
	near.global_position = Vector3(-0.2, 0, 18.0 - elf.whack_range * 0.4)
	# This is about which one is hit, not the recharge.
	elf.whack().recharge_time = 0.0
	elf.set_physics_process(true)
	await wait_frames(1)
	await _press()
	check("the nearest thief is knocked over first", not near.is_active() and far.is_active(),
			"near %s, far %s" % [near.is_active(), far.is_active()])
	await wait_seconds(elf.whack_cooldown)
	await _press()
	check("then the next nearest", not far.is_active() and knocks == 2, "%d knocks" % knocks)
	await wait_seconds(elf.whack_cooldown)
	# Right on top of it there's no direction to knock it in, so it's the elf's facing.
	_start_thief()
	thief.set_physics_process(false)
	thief.global_position = elf.global_position
	elf.rotation.y = 0.0
	await _press()
	thief.set_physics_process(true)
	await wait_seconds(thief.fall_time + 0.1)
	var up := (thief.get_node("Visual") as Node3D).global_basis.y
	check("from the same spot it's knocked the way the elf faces", knocks == 3 and up.z < -0.95,
			"%d knocks, its up is %s" % [knocks, up])


## At the counter, rummaging, with the elf facing away from it: a press takes a
## box and doesn't knock the thief over.
func _counter_with_a_thief_behind() -> void:
	await _build_world(true)
	await _start_rummaging()
	var empty := counter.packages().count(null)
	var elf := _add_elf(thief.global_position + Vector3(0.3, 0, 0.3))
	elf.rotation.y = PI
	await wait_frames(2)
	check("there's a counter box in reach, the thief behind within whack_range",
			elf._counter_package_in_reach() != null and elf.whack_target() == null and thief.is_active()
			and _flat(thief.global_position - elf.global_position).length() <= elf.whack_range)
	await _grab()
	check("a press takes a box and knocks nothing over", knocks == 0 and thief.is_active()
			and elf.is_carrying() and not counter.packages().has(elf.carried_package()),
			"%d knocks, carrying %s" % [knocks, elf.is_carrying()])


func _throw() -> void:
	await _build_world(false)
	_add_target()
	await _start_rummaging()
	var package := _add_package()
	package.address = homes[0]
	var hits := []
	package.landed.connect(func(_at: Vector3, collider: Object) -> void: hits.append(collider))
	_throw_at_thief(package)
	await _until(func() -> bool: return not hits.is_empty(), 2.0)
	check("a thrown package hits it and knocks it over", hits.size() == 1
			and Thief.from_collider(hits[0]) == thief and knocks == 1 and not thief.is_active(),
			"hit %s, %d knocks" % [hits, knocks])
	check("the package knows it knocked someone down", package.knocked_someone_down())
	check("it bounces back off", package.linear_velocity.z > 0.5 and not package.is_flying(),
			"at %s" % package.linear_velocity)
	await wait_frames(2)
	var up := (thief.get_node("Visual") as Node3D).global_basis.y
	check("the thief tips the way the package was going", up.z < -0.05, "its up is %s" % up)

	# A second one flies straight through a thief that's down.
	var second := _add_package()
	var second_hits := []
	second.landed.connect(func(_at: Vector3, collider: Object) -> void: second_hits.append(collider))
	_throw_at_thief(second)
	await _until(func() -> bool: return not second_hits.is_empty(), 2.0)
	check("a second throw doesn't hit it", second_hits.size() == 1
			and Thief.from_collider(second_hits[0]) == null and knocks == 1
			and not second.knocked_someone_down(), "hit %s" % [second_hits])

	await wait_seconds(1.0)
	check("the first lies loose, not spent, still addressed", not package.is_spent()
			and package.loose_time() > 0.5 and package.is_in_group(&"packages") and package.address == homes[0])
	await _grab_up(package)


## A carrying elf right up against the thief throws from inside its BonkZone.
func _throws_point_blank() -> void:
	await _build_world(false)
	_add_target()
	await _start_rummaging()
	# Held still away from its package, so the elf can't get at that instead.
	thief.set_physics_process(false)
	thief.global_position = Vector3(-3, 0, 18)
	var zone := (thief.get_node("BonkZone/Shape") as CollisionShape3D).shape as CapsuleShape3D
	var elf := _add_elf(thief.global_position + Vector3(0, 0, 0.3))
	elf.rotation.y = PI
	var away := _add_package()
	elf._pick_up(away)
	await wait_frames(2)
	var behind := _flat(away.global_position - thief.global_position).length()
	await _press()
	check("thrown away from a thief right behind, it misses", behind < zone.radius
			and not elf.is_carrying() and knocks == 0, "from %.2f m, %d knocks" % [behind, knocks])
	away.free()
	# Facing it from right up against it: a carrier's press is a throw, never
	# a whack.
	elf.global_position = thief.global_position + Vector3(0, 0, 0.1)
	elf.rotation.y = 0.0
	var package := _add_package()
	elf._pick_up(package)
	await wait_frames(2)
	var start := _flat(package.global_position - thief.global_position).length()
	check("not knocked over by walking into it", knocks == 0)
	await _press()
	check("thrown at a thief from right up against it, it knocks it over by throw", start < zone.radius
			and not elf.is_carrying() and throws == [true], "from %.2f m, knocks %s" % [start, throws])


func _drops_what_it_stole() -> void:
	await _build_world(false)
	var stolen := _add_target()
	stolen.address = homes[0]
	await _start_rummaging()
	thief.grab_time = 0.5
	await _until(func() -> bool: return thief.carried_package() != null, 3.0)
	# Past the gate, on its last stretch.
	await _until(func() -> bool: return thief.global_position.x > GATE.x + 0.5, 10.0)
	check("carrying, past its gate", thief.carried_package() == stolen and not stolen.is_in_group(&"packages"))
	var held_at := stolen.global_position
	check("the first hit knocks it over", thief.knock_down(Vector3.FORWARD) and knocks == 1)
	check("what it stole drops from where it was", thief.carried_package() == null
			and stolen.get_parent() == world and stolen.global_position.is_equal_approx(held_at),
			"at %s, held at %s" % [stolen.global_position, held_at])
	check("loose, still addressed", stolen.is_in_group(&"packages") and stolen.address == homes[0]
			and not stolen.freeze and stolen.loose_time() >= 0.0 and not stolen.is_spent())
	check("a second hit does nothing", not thief.knock_down(Vector3.FORWARD) and knocks == 1)
	await wait_frames(1)
	check("nothing can hit it any more", (thief.get_node("BonkZone") as Area3D).collision_layer == 0)
	var nearest_gate := await _watch_it_leave()
	check("knocked over past the gate, it doesn't go back to it", nearest_gate > 0.45,
			"%.2f m from it" % nearest_gate)
	check("gone once, without escaped", gones == 1 and escapes == 0 and not is_instance_valid(thief),
			"%d gone, %d escaped" % [gones, escapes])
	check("the package stays, on the ground", is_instance_valid(stolen) and stolen.global_position.y > 0.1
			and stolen.global_position.y < 0.5 and stolen.loose_time() > 1.0, "at %s" % stolen.global_position)
	var slid := _flat(stolen.global_position - held_at).length()
	check("right below where it was held", slid < 0.4, "%.2f m away" % slid)
	await _grab_up(stolen)


func _knocked_on_the_way_in() -> void:
	await _build_world(false)
	_add_target()
	_start_thief()
	await wait_frames(2)
	check("can be hit as it pops out, before the gate", thief.state() == Thief.State.ENTERING
			and thief.is_active())
	await _until(func() -> bool: return thief.global_position.x < EDGE.x - 1.0, 5.0)
	var from_gate := _flat(thief.global_position - GATE).length()
	thief.knock_down(Vector3.RIGHT)
	var nearest_gate := await _watch_it_leave()
	check("knocked over on the way in, it goes straight back", gones == 1 and nearest_gate > from_gate - 0.01,
			"%.2f m from the gate, knocked over %.2f m from it" % [nearest_gate, from_gate])
	check("leaving without escaped", escapes == 0 and not is_instance_valid(thief))


## Waits for the thief to be gone; returns how near its gate it came.
func _watch_it_leave() -> float:
	var nearest := INF
	for i in 600:
		if gones > 0:
			break
		nearest = minf(nearest, _flat(thief.global_position - GATE).length())
		await wait_frames(1)
	await wait_frames(2)
	return nearest


## Walks a new elf up to [param package] with its keys, and checks Grab picks it up.
func _grab_up(package: Package) -> void:
	var elf := _add_elf(package.global_position + Vector3(0, 0, 2.0))
	await wait_frames(5)
	check("an elf out of reach hasn't got it", not elf.is_carrying())
	Input.action_press("p1_up")
	await _until(func() -> bool: return _flat(package.global_position - elf.global_position).length() < 0.6, 2.0)
	Input.action_release("p1_up")
	await wait_frames(2)
	check("walking up to it doesn't take it", not elf.is_carrying())
	Input.action_press("p1_grab")
	await wait_frames(2)
	Input.action_release("p1_grab")
	check("Grab picks it up", elf.carried_package() == package
			and package.address == homes[0], "carrying %s" % elf.carried_package())


## Throws [param package] flat at the thief's chest, from 3 m away on its +Z side.
func _throw_at_thief(package: Package) -> void:
	package.launch(thief.global_position + Vector3(0, 1.0, 3.0), Vector3(0, 1.0, -10.0))


## A tap of player 1's Grab.
func _grab() -> void:
	Input.action_press("p1_grab")
	await wait_frames(2)
	Input.action_release("p1_grab")
	await wait_frames(2)


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(2)


## The default whack_range, before there's an elf to ask.
func _whack_range() -> float:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	var reach := elf.whack_range
	elf.free()
	return reach


## Clears the last world and builds a new one; with [param with_counter], a
## counter with three packed boxes.
func _build_world(with_counter: bool) -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	knocks = 0
	throws = []
	escapes = 0
	gones = 0
	homes = []
	counter = null
	far_target = false
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 60)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	for i in 1:
		var home: Home = (load(HOME_SCENE) as PackedScene).instantiate()
		home.position = Vector3(i * 10.0 - 15.0, 0, 0)
		world.add_child(home)
		homes.append(home)
	if with_counter:
		counter = (load(COUNTER_SCENE) as PackedScene).instantiate()
		counter.position = COUNTER_AT
		world.add_child(counter)
		# Its _ready (sizing its slots) may wait for the first frame.
		await wait_frames(1)
		for i in 3:
			var boxed: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
			boxed.item = load(LAMP) as DeliveryItem
			boxed.packed = true
			counter.add_package(boxed)
	await wait_frames(3)


func _start_thief() -> void:
	thief = (load(THIEF_SCENE) as PackedScene).instantiate()
	if far_target:
		thief.shelf_stand_off = STAND_OFF
	world.add_child(thief)
	thief.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void:
		knocks += 1
		throws.append(by_throw))
	thief.escaped.connect(func(_at: Vector3) -> void: escapes += 1)
	thief.gone.connect(func() -> void: gones += 1)
	thief.start(EDGE, GATE, AREA)


## Starts a thief and waits until it stands rummaging, which it then keeps at.
func _start_rummaging() -> void:
	_start_thief()
	thief.grab_time = 1000.0
	await _until(func() -> bool: return thief.state() == Thief.State.TAKING, 10.0)
	check("it's rummaging", thief.state() == Thief.State.TAKING, "state %d" % thief.state())


func _add_package() -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	return package


## The thief's target: a box on a one-slot counter facing +Z, placed so the
## thief stands at TARGET_STAND to take it.
func _add_target() -> Package:
	far_target = true
	var small: PackageCounter = (load(COUNTER_SCENE) as PackedScene).instantiate()
	small.slot_count = 1
	world.add_child(small)
	small.global_position = TARGET_STAND - Vector3(0, 0, STAND_OFF)
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	small.add_package(package)
	return package


func _add_elf(at: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = Vector3(at.x, 0, at.z)
	world.add_child(elf)
	return elf


## Waits until [param done] is true, or [param seconds] have passed.
func _until(done: Callable, seconds: float) -> void:
	for i in ceili(seconds * FPS):
		if done.call():
			return
		await wait_frames(1)


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

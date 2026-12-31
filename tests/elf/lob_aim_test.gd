extends GameTest
## Aiming a lob with the part "Hold to lob" (ElfLob). A quick press throws once, as it comes
## up, a tap at once, and without the part it throws as it goes down. Held for aim_after it
## aims: the elf stands still and faces the marker, which starts where the throw would land and
## goes where the stick says at aim_speed, whatever the elf's own speed, inside the board and
## out of anything solid and the overgrown corner, sliding along it and over to its other side. It sticks to customers and
## crates that something in the arms is for, follows them, comes off again, and throws their
## box; loose items never stick. Where it shows is where it lands. Grab, a hit, a knock-out,
## the day ending, the elf's controls going off, empty arms, another controller and letting go
## in a pause each stop it with the load kept, and holding on doesn't start it again. Nor does
## holding on after packing or ringing, which come before it.
##
## A bare world, made anew for each case, with the elf at the origin facing -Z, driven with
## touch_use, touch_grab and touch_move. Then the real board.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const CHARACTER_SCENE := "res://entities/characters/character.tscn"
const CRATE_SCENE := "res://entities/copter/part_crate.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const BELL_SCENE := "res://entities/post_office/day_bell.tscn"
const SIX := preload("res://data/copter/versions/six.tres")
const LAMP := preload("res://data/items/lamp.tres")
const BOWL := preload("res://data/items/fishbowl.tres")
const JAR := preload("res://data/items/spore_jar.tres")
const PARKED := Vector3(20, 0, 20)
const AHEAD := Vector3(0, 0, -1.0)
## How far off a landing may be (m).
const NEAR := 0.1

## Ends as a Day does.
class FakeDay extends Node:
	signal day_ended(passed: bool)


var world: Node3D
var elf: Elf
## Everything thrown: [package, aim, lobbed].
var thrown: Array[Array] = []


func run() -> void:
	Package.seal_fragile = false
	await _quick_press()
	await _around_aim_after()
	await _tap()
	await _key()
	await _without_the_part()
	await _starts()
	await _moves()
	await _same_speed_however_fast_the_elf()
	await _lands_there()
	await _sticks()
	await _the_right_one_of_a_stack()
	await _sticks_to_a_crate()
	await _items()
	await _stops()
	await _pause()
	await _empty_arms()
	await _grab_before_it_aims()
	await _stump_first()
	await _bell_first()
	await _outline()
	world.free()
	await _board()
	await _overgrown()
	RunState.reset()


func _quick_press() -> void:
	await _build()
	await _give([LAMP, LAMP])
	elf.touch_use = true
	await wait_frames(3)
	check("quick: nothing while it's down", thrown.is_empty() and elf.lob().is_waiting() and not elf.lob().is_aiming())
	elf.touch_use = false
	await wait_frames(1)
	check("quick: a plain throw as it comes up", thrown.size() == 1 and not thrown[0][2] and not elf.lob().is_waiting())
	await wait_frames(20)
	check("quick: only one", thrown.size() == 1 and elf.carried_packages().size() == 1)


## Up again just before the frame that would aim, and just after.
func _around_aim_after() -> void:
	var frames := ceili(0.15 * FPS)
	await _build()
	check("setup: aim_after is a whole number of frames", is_equal_approx(elf.lob().aim_after * FPS, frames),
			"%s" % elf.lob().aim_after)
	for extra: int in [-1, 0, 1, 2]:
		await _build()
		await _give([LAMP])
		elf.touch_use = true
		await wait_frames(frames + extra)
		var aimed := elf.lob().is_aiming()
		elf.touch_use = false
		await wait_frames(2)
		check("held %d frames: one throw, %s" % [frames + extra, "a lob" if extra > 0 else "a plain one"],
				thrown.size() == 1 and thrown[0][2] == (extra > 0) and aimed == (extra > 0), str(thrown))


## Down and up again between two frames.
func _tap() -> void:
	await _build()
	await _give([LAMP, LAMP, LAMP])
	elf._use_tapped = true
	await wait_frames(1)
	check("a tap throws at once", thrown.size() == 1 and not thrown[0][2] and not elf.lob().is_waiting())
	elf.touch_use = true
	await wait_frames(3)
	elf._use_tapped = true
	await wait_frames(1)
	check("pressed again between two frames: the first one goes, the second waits", thrown.size() == 2
			and elf.lob().is_waiting() and elf.carried_packages().size() == 1)


## The real key, held: its event sets off a tap too.
func _key() -> void:
	await _build()
	await _give([LAMP])
	var key := InputMap.action_get_events(&"p1_use")[0].duplicate() as InputEventKey
	key.pressed = true
	Input.parse_input_event(key)
	await wait_frames(4)
	check("a held key isn't a tap", thrown.is_empty() and elf.lob().is_waiting())
	await wait_seconds(elf.lob().aim_after)
	check("a held key aims", thrown.is_empty() and elf.lob().is_aiming())
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await wait_frames(3)
	check("and lobs as it comes up", thrown.size() == 1 and thrown[0][2])


func _without_the_part() -> void:
	await _build()
	elf.can_lob = false
	await _give([LAMP, LAMP])
	elf.touch_use = true
	await wait_frames(1)
	check("without the part: thrown as it goes down", thrown.size() == 1 and not thrown[0][2])
	await wait_seconds(elf.lob().aim_after * 2.0)
	check("without the part: holding on does nothing", thrown.size() == 1 and not elf.lob().is_aiming()
			and elf.lob().marker() == null)


func _starts() -> void:
	await _build()
	await _give([LAMP])
	var lands := elf._throw.plain_landing()
	await _aim()
	check("it starts where the throw would land", flat(elf.lob().point() - lands).length() < 0.01,
			"%s, for %s" % [elf.lob().point(), lands])
	check("with a marker there, orange", elf.lob().marker() != null and _is_marked(elf.lob().point())
			and _marker_color() == elf.lob().free_color)


func _moves() -> void:
	await _build()
	await _give([LAMP])
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(0.3)
	check("setup: the elf walks", elf.global_position.x > 0.3)
	await _aim()
	await wait_seconds(0.2)
	var at := elf.global_position
	var from := elf.lob().point()
	await wait_seconds(0.25)
	var went := flat(elf.lob().point() - from)
	check("aiming, the elf stands still", flat(elf.global_position - at).length() < 0.001 and elf.velocity.length() < 0.001)
	check("the marker moves at aim_speed", went.normalized().is_equal_approx(Vector3.RIGHT)
			and absf(went.length() - elf.lob().aim_speed * 0.25) < 0.05, "%.2f m" % went.length())
	from = elf.lob().point()
	elf.touch_move = Vector2(0.0, 0.5)
	await wait_seconds(0.2)
	went = flat(elf.lob().point() - from)
	check("half tilted, half as fast", went.normalized().is_equal_approx(Vector3.BACK)
			and absf(went.length() - elf.lob().aim_speed * 0.1) < 0.05, "%.2f m" % went.length())
	elf.touch_move = Vector2.ZERO
	await wait_seconds(0.5)
	check("the elf faces it", (-elf.global_basis.z).angle_to(flat(elf.lob().point() - elf.global_position)) < 0.02)
	at = elf.global_position
	elf.push_back(Vector3.LEFT, 0.1)
	await wait_seconds(0.2)
	check("it can still be pushed", elf.global_position.x < at.x - 0.9 and elf.lob().is_aiming())
	elf.touch_move = Vector2.RIGHT
	await wait_seconds(3.0)
	check("with no board it stays within reach_without_edge",
			elf.lob().point().x < elf.lob().reach_without_edge + 3.0, str(elf.lob().point()))
	elf.touch_use = false
	at = elf.global_position
	await wait_seconds(0.2)
	check("after the throw it walks again", thrown.size() == 1 and elf.global_position.x > at.x + 0.1)


## Travel light and Wind up are for the elf only.
func _same_speed_however_fast_the_elf() -> void:
	var went: Array[float] = []
	for fast: bool in [false, true]:
		await _build()
		elf.runs_light = fast
		elf.winds_up = fast
		await _give([LAMP])
		elf.wound().wind()
		check("setup: the elf is %s" % ("fast" if fast else "slow"), (elf.top_speed() > elf.walk_speed) == fast)
		await _aim()
		var from := elf.lob().point()
		elf.touch_move = Vector2.LEFT
		await wait_seconds(0.2)
		went.append(flat(elf.lob().point() - from).length())
	check("a fast elf's marker is no faster", went[0] > 1.0 and is_equal_approx(went[0], went[1]), str(went))


func _lands_there() -> void:
	await _build()
	await _give([LAMP])
	var landed: Array[Vector3] = []
	(elf.carried_package()).landed.connect(func(at: Vector3, _on: Object) -> void: landed.append(at))
	await _aim()
	elf.touch_move = Vector2(0.6, -0.4)
	await wait_seconds(0.8)
	elf.touch_move = Vector2.ZERO
	await wait_frames(2)
	var showed := elf.lob().point()
	elf.touch_use = false
	await wait_frames(2)
	check("let go: a lob, and the marker is gone", thrown.size() == 1 and thrown[0][2] and not elf.lob().is_aiming()
			and elf.lob().marker() == null)
	await wait_seconds(elf._throw.air_time + 0.1)
	check("it lands where the marker showed", landed.size() == 1 and flat(landed[0] - showed).length() < NEAR,
			"%s, for %s" % [landed, showed])


func _sticks() -> void:
	await _build()
	var customer := _customer(LAMP, Vector3(5, 0, -3.5))
	var stranger := _customer(BOWL, Vector3(-3, 0, -3.5))
	await _give([LAMP])
	await _aim()
	await _move_to(stranger.global_position)
	check("not to a customer it isn't for", elf.lob().stuck_to() == null and _marker_color() == elf.lob().free_color
			and flat(elf.lob().point() - stranger.global_position).length() < 0.3)
	var reach := elf.lob().aim_stick
	await _move_to(customer.global_position + Vector3.LEFT * (reach + 0.1))
	check("nor from further than aim_stick", elf.lob().stuck_to() == null)
	await _move_to(customer.global_position + Vector3.LEFT * (reach - 0.1))
	check("to one it's for", elf.lob().stuck_to() == customer
			and flat(elf.lob().point() - customer.global_position).length() < 0.01)
	check("and it's green", _is_marked(customer.global_position) and _marker_color() == elf.lob().stuck_color)
	customer.global_position += Vector3(-0.5, 0, 0.5)
	await wait_frames(2)
	check("it follows them", elf.lob().stuck_to() == customer
			and flat(elf.lob().point() - customer.global_position).length() < 0.01)
	var nearer := _customer(LAMP, elf.lob().cursor() + Vector3.BACK * 0.5)
	await wait_frames(2)
	check("the nearest to the cursor of two", elf.lob().stuck_to() == nearer)
	nearer.free()
	await wait_frames(2)
	check("one that's gone lets go of it", elf.lob().stuck_to() == customer)
	await _move_to(customer.global_position + Vector3.LEFT * (reach + 0.2))
	check("it comes off again", elf.lob().stuck_to() == null
			and flat(elf.lob().point() - elf.lob().cursor()).length() < 0.01 and _marker_color() == elf.lob().free_color)
	await _move_to(customer.global_position)
	elf.touch_use = false
	await until(func() -> bool: return not customer.wants_package(), 3.0)
	check("let go: they get it", not customer.wants_package())


## The customer's own box, wherever it is in the stack, and the top one for nobody.
func _the_right_one_of_a_stack() -> void:
	await _build()
	# Housemates: near the one who wants a jar only the jar will do.
	var both := Household.new()
	var people: Array[Character] = []
	for i in 2:
		people.append(_customer([JAR, LAMP][i], Vector3(5 + i * 4, 0, -3.5)))
		people[i].household = both
		both.customers.append(people[i])
	await _give([JAR, LAMP, BOWL])
	var stack := elf.carried_packages()
	await _aim()
	await _move_to(people[1].global_position)
	check("stack: stuck to the second, with theirs to throw", elf.lob().stuck_to() == people[1]
			and elf.lob().load_to_throw() == stack[1])
	await _move_to(people[0].global_position)
	elf.touch_use = false
	await wait_frames(2)
	check("stack: throws the box for whoever it's on", thrown.size() == 1 and thrown[0][0] == stack[0]
			and flat(thrown[0][1] - people[0].global_position).length() < 0.01)
	await _aim()
	elf.touch_use = false
	await wait_frames(2)
	check("stack: else the top one", thrown.size() == 2 and thrown[1][0] == stack[2] and elf.carried_packages() == [stack[1]])
	await wait_seconds(elf._throw.air_time)
	people[1].has_package = true
	await _aim()
	await _move_to(people[1].global_position)
	check("nor to one who has theirs", elf.lob().stuck_to() == null)


func _sticks_to_a_crate() -> void:
	await _build()
	var crate := (load(CRATE_SCENE) as PackedScene).instantiate() as PartCrate
	crate.setup(SIX, BOWL, 1)
	crate.position = Vector3(5, 0, -3.5)
	crate.drop_time = 0.1
	world.add_child(crate)
	await until(crate.has_landed, 3.0)
	await _give([LAMP])
	await _aim()
	await _move_to(crate.global_position)
	check("a crate that needs none of it: the marker keeps out", elf.lob().stuck_to() == null
			and not crate.covers(elf.lob().point(), 0.3), str(elf.lob().point()))
	elf.touch_use = false
	await wait_frames(2)
	thrown.clear()
	await _give([BOWL, LAMP])
	await _aim()
	await _move_to(crate.global_position + Vector3.LEFT)
	check("a crate that needs one: on it, and green", elf.lob().stuck_to() == crate and _is_marked(crate.global_position)
			and _marker_color() == elf.lob().stuck_color)
	elf.touch_use = false
	await until(func() -> bool: return crate.count_in() == 1, 3.0)
	check("and it goes in", crate.count_in() == 1 and elf.carried_packages().size() == 1)
	await _aim()
	await _move_to(crate.global_position)
	check("a full one doesn't count", elf.lob().stuck_to() == null)


func _items() -> void:
	await _build()
	# Takes anything, if it's in a box.
	var customer := _customer(null, Vector3(5, 0, -3.5))
	await _give([LAMP, BOWL], false)
	var stack := elf.carried_packages()
	await _aim()
	await _move_to(customer.global_position)
	check("items don't stick", elf.lob().is_aiming() and elf.lob().stuck_to() == null)
	await _move_to(Vector3(6, 0, 2))
	elf.touch_use = false
	await wait_frames(2)
	check("items: the top one goes", thrown.size() == 1 and thrown[0][0] == stack[1] and thrown[0][2]
			and elf.carried_packages() == [stack[0]])


func _stops() -> void:
	var day := FakeDay.new()
	day.add_to_group(&"days")
	root.add_child(day)
	var ways: Dictionary[String, Callable] = {
		"Grab": func() -> void: elf.touch_grab = true,
		"a hit": func() -> void: elf.hearts().hit(1, Vector3.BACK),
		"the day ending": func() -> void: day.day_ended.emit(true),
		"the elf's controls going off": func() -> void: elf.controls_off = true,
		"another controller": func() -> void: elf.joypad_id = 5,
		"the part going": func() -> void: elf.can_lob = false,
	}
	for way in ways:
		await _build()
		# Grab could hand it over, or set it down.
		var customer := _customer(LAMP, AHEAD * 1.4)
		await _give([LAMP])
		await _aim()
		await _move_to(Vector3(6, 0, 2))
		ways[way].call()
		await wait_frames(2)
		check("%s stops it, the box kept" % way, not elf.lob().is_aiming() and elf.lob().marker() == null
				and elf.carried_packages().size() == 1 and thrown.is_empty() and customer.wants_package())
		elf.controls_off = false
		elf.can_lob = true
		await wait_seconds(elf.lob().aim_after * 2.0)
		check("%s: holding on doesn't start it again" % way, not elf.lob().is_aiming() and not elf.lob().is_waiting())
		elf.touch_grab = false
		elf.touch_use = false
		await wait_frames(2)
		check("%s: nor does letting go throw" % way, thrown.is_empty() and elf.carried_packages().size() == 1)
		await _aim()
		check("%s: a new press aims" % way, elf.lob().is_aiming())
	day.free()

	await _build()
	await _give([LAMP, LAMP])
	await _aim()
	elf.hearts().hit(1, Vector3.BACK)
	await wait_frames(2)
	check("a hit knocks a stack loose as ever", not elf.lob().is_aiming() and not elf.is_carrying() and thrown.is_empty())
	await _build()
	await _give([LAMP])
	await _aim()
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	await wait_frames(2)
	check("a knock-out stops it", not elf.lob().is_aiming() and elf.lob().marker() == null and thrown.is_empty())


func _pause() -> void:
	for keep: bool in [true, false]:
		await _build()
		await _give([LAMP])
		await _aim()
		var at := elf.lob().point()
		paused = true
		elf.touch_move = Vector2.RIGHT
		elf.touch_use = keep
		await wait_frames(10)
		check("paused: nothing moves or flies", thrown.is_empty() and elf.lob().point() == at)
		elf.touch_move = Vector2.ZERO
		paused = false
		await wait_frames(3)
		check("held on through a pause it goes on" if keep else "let go in a pause: it's off, the box kept",
				elf.lob().is_aiming() == keep and elf.is_carrying() and thrown.is_empty())


## As the post office takes what was gathered out of its arms.
func _empty_arms() -> void:
	for wait: float in [0.05, 0.4]:
		await _build()
		await _give([LAMP], false)
		elf.touch_use = true
		await wait_seconds(wait)
		elf.give_up(elf.carried_package()).free()
		await wait_frames(1)
		check("empty arms after %.2f s: it's off" % wait, not elf.lob().is_aiming() and not elf.lob().is_waiting())
		elf.touch_use = false
		await wait_frames(2)
		check("and letting go does nothing", thrown.is_empty())


func _grab_before_it_aims() -> void:
	await _build()
	var customer := _customer(LAMP, AHEAD * 1.4)
	await _give([LAMP])
	await after_grab()
	elf.touch_use = true
	await wait_frames(2)
	elf.touch_grab = true
	await wait_frames(2)
	check("Grab before it aims hands over as ever", customer.carried_package() != null and not elf.lob().is_waiting()
			and thrown.is_empty())


func _stump_first() -> void:
	await _build()
	var table := add_scene(TABLE_SCENE, Vector3(0, 0, -0.9), world) as ItemSlots
	await wait_frames(1)
	put_on(table, 0, [LAMP])
	await _give([BOWL])
	elf.touch_use = true
	await until(table.thing_at(0).is_sealed, table.seal_time * 1.5)
	check("the stump in front comes first", table.thing_at(0).is_sealed() and thrown.is_empty())
	await wait_seconds(elf.lob().aim_after * 3.0)
	check("holding on after packing doesn't aim", not elf.lob().is_aiming() and not elf.lob().is_waiting())
	elf.touch_use = false
	await wait_frames(2)
	check("nor throw", thrown.is_empty() and elf.is_carrying())


func _bell_first() -> void:
	await _build()
	var bell := add_scene(BELL_SCENE, AHEAD, world) as DayBell
	bell.left = 0
	var rung := [false]
	bell.rung.connect(func() -> void: rung[0] = true)
	await _give([BOWL])
	elf.touch_use = true
	await until(func() -> bool: return rung[0], bell.ring_time * 1.5)
	check("a bell that can be rung comes first", rung[0] and thrown.is_empty())
	# It can't be rung any more, so the same press would throw or aim.
	bell.left = 3
	await wait_seconds(elf.lob().aim_after * 3.0)
	check("holding on after ringing doesn't aim", not elf.lob().is_aiming() and not elf.lob().is_waiting())
	elf.touch_use = false
	await wait_frames(2)
	check("a bell that can't be rung doesn't stop it", thrown.is_empty() and elf.is_carrying())
	await _aim()
	check("nor keep it from aiming", elf.lob().is_aiming())


func _outline() -> void:
	await _build()
	_customer(LAMP, AHEAD * 1.4)
	await _give([LAMP])
	check("setup: Grab's customer is outlined", not elf.outline().targets().is_empty())
	await _aim()
	await wait_frames(1)
	check("nothing is while it aims", elf.outline().targets().is_empty() and elf.shown_grab_target() == null
			and elf.shown_use_target() == null)
	elf.touch_grab = true
	await wait_frames(3)
	check("and it's back after", not elf.outline().targets().is_empty())


## The board's edge, and across and along its homes.
func _board() -> void:
	RunState.reset()
	thrown.clear()
	var level := load_level()
	await wait_frames(3)
	disable_pests()
	# The second one: TouchControls drives the first.
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 2:
			elf = node as Elf
	elf.can_lob = true
	elf.package_thrown.connect(_on_thrown)
	for node in level.find_children("*", "CustomerSpawner", true, false):
		node.set_physics_process(false)
	elf.global_position = Vector3(-4, 0, 1.4)
	await wait_frames(2)
	await _give([LAMP], true, level)
	await _aim()
	var edge := level.find_children("*", "BoardEdge", true, false)[0] as BoardEdge
	var lost := level.find_children("*", "LostPackages", true, false)[0] as LostPackages
	var inside := Rect2(Vector2(edge.global_position.x, edge.global_position.z) - edge.size * 0.5, edge.size)
	for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner := inside.get_center() + inside.size * 0.5 * way
		# One side and then the other, well past the edge.
		for side: Vector2 in [Vector2(way.x, 0), Vector2(0, way.y)]:
			elf.touch_move = side
			await wait_seconds(inside.size.x * absf(side.x) / elf.lob().aim_speed + inside.size.y * absf(side.y) / elf.lob().aim_speed)
		var at := elf.lob().point()
		check("%s: into the corner, on the board" % way, inside.has_point(Vector2(at.x, at.z))
				and not lost.is_out_of_reach(at) and _is_clear(at)
				and Vector2(at.x, at.z).distance_to(corner) < 2.0, str(at))
	elf.touch_move = Vector2.ZERO

	var home := (level.find_children("Home3", "Home", true, false)[0]) as Home
	var middle := home.to_global(Vector3(0, 0, -home.depth * 0.5))
	await _move_to(middle + Vector3(-3.0, 0, 0))
	var before := elf.lob().point()
	var shut := 0
	var jumps := 0
	elf.touch_move = Vector2.RIGHT
	while elf.lob().cursor().x < middle.x + 3.0:
		await wait_frames(1)
		shut += int(not _is_clear(elf.lob().point()))
		jumps += int(flat(elf.lob().point() - before).length() > 0.6)
		before = elf.lob().point()
	elf.touch_move = Vector2.ZERO
	check("across a home: never in it, and one hop over", shut == 0 and jumps == 1, "%d in, %d hops" % [shut, jumps])
	check("and out on the other side", flat(before - elf.lob().cursor()).length() < 0.01)

	# Along its front, just inside.
	await _move_to(home.to_global(Vector3(-0.35, 0, -0.4)))
	before = elf.lob().point()
	var worst := 0.0
	elf.touch_move = Vector2(0.4, 0)
	while elf.lob().cursor().x < home.global_position.x + 0.3:
		var cursor_was := elf.lob().cursor()
		await wait_frames(1)
		var went := flat(elf.lob().point() - before).length()
		worst = maxf(worst, absf(went - flat(elf.lob().cursor() - cursor_was).length()))
		before = elf.lob().point()
	elf.touch_move = Vector2.ZERO
	check("along a home's front it slides evenly", worst < 0.06, "%.3f m off" % worst)

	# Everything solid it can be put by: it lands right there.
	var worst_landing := 0.0
	for spot: Vector3 in [middle, Vector3(2.4, 0, 3.6), Vector3(-2.3, 0, -6.6), Vector3(10.6, 0, 3.6), Vector3(3.2, 0, -7.0)]:
		if not elf.is_carrying():
			await _give([LAMP], true, level)
			await _aim()
		var landed := [Vector3.INF]
		elf.carried_package().landed.connect(func(at: Vector3, _on: Object) -> void: landed[0] = at)
		await _move_to(spot)
		var showed := elf.lob().point()
		check("%s: beside it" % spot, _is_clear(showed) and flat(showed - spot).length() < 3.5, str(showed))
		elf.touch_use = false
		await wait_seconds(elf._throw.air_time + 0.1)
		worst_landing = maxf(worst_landing, flat(landed[0] - showed).length())
	check("each lands where the marker showed", worst_landing < NEAR, "%.2f m off" % worst_landing)
	level.free()


## On a day with the corner behind the creek shut, no marker goes in: nobody could fetch it.
func _overgrown() -> void:
	RunState.reset()
	RunState.forced_place = &""
	var level := load_level()
	await wait_frames(3)
	disable_pests()
	for node in get_nodes_in_group(&"players"):
		if (node as Elf).player_index == 2:
			elf = node as Elf
	elf.can_lob = true
	var patch := level.find_children("*", "BramblePatch", true, false)[0] as BramblePatch
	var middle := flat(patch.global_position)
	# Walled in right round the brambles.
	var shut := Rect2(Vector2(middle.x, middle.z) - patch.size * 0.5, patch.size).grow(0.3)
	elf.global_position = Vector3(1, 0, 1.4)
	await wait_frames(2)
	await _give([LAMP], true, level)
	await _aim()
	for spot: Vector3 in [middle, Vector3(5.5, 0, -8.5), Vector3(13, 0, -9.3), Vector3(6, 0, -3.5)]:
		await _move_to(spot)
		var at := elf.lob().point()
		check("overgrown, %s: outside, on open ground" % spot, not shut.has_point(Vector2(at.x, at.z)) and _is_clear(at)
				and flat(elf.lob().cursor() - spot).length() < 0.1, str(at))
	level.free()
	RunState.forced_place = &"beetle_rocks"


## Whether a box could lie at [param at]: nothing solid there, by a slab of its size.
func _is_clear(at: Vector3) -> bool:
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.84, 0.3, 0.67)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.transform.origin = at + Vector3.UP * 0.3
	query.collision_mask = Gathered.SOLID_LAYERS
	return elf.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Drives the cursor to [param to] with the stick, to within a few cm.
func _move_to(to: Vector3) -> void:
	var step := elf.lob().aim_speed / FPS
	for i in 400:
		var way := flat(to - elf.lob().cursor())
		if way.length() < 0.02:
			break
		var tilt := way.normalized() * minf(way.length() / step, 1.0)
		elf.touch_move = Vector2(tilt.x, tilt.z)
		await wait_frames(1)
	elf.touch_move = Vector2.ZERO
	await wait_frames(2)


## Presses Use and holds it until the elf aims.
func _aim() -> void:
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await until(func() -> bool: return elf.lob().is_aiming(), 1.0)
	await wait_frames(2)


func _is_marked(at: Vector3) -> bool:
	var marker := elf.lob().marker()
	return marker != null and flat(marker.global_position - at).length() < 0.02


func _marker_color() -> Color:
	var ring := (elf.lob().marker() as ElfLob.Marker)._ring
	return Color((ring.mesh.surface_get_material(3) as StandardMaterial3D).albedo_color, 1.0)


func _on_thrown(package: Package, target: Dictionary) -> void:
	thrown.append([package, target.aim, package.lobbed])


func _customer(item: DeliveryItem, at: Vector3) -> Character:
	var customer := (load(CHARACTER_SCENE) as PackedScene).instantiate() as Character
	customer.is_customer = true
	customer.routine = Character.Routine.STAND
	customer.wanted_item = item
	customer.position = at
	world.add_child(customer)
	return customer


## Puts [param items] in the elf's arms, the first at the bottom, boxed or loose.
func _give(items: Array[DeliveryItem], boxed := true, parent: Node = null) -> void:
	for item in items:
		var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
		package.item = item
		package.packed = boxed
		package.lifetime = 0.0
		package.position = PARKED
		(parent if parent else world).add_child(package)
		elf._pick_up(package)
	await wait_frames(2)


func _build() -> void:
	if is_instance_valid(world):
		world.free()
	world = make_world()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	elf.can_lob = true
	elf.package_thrown.connect(_on_thrown)
	thrown.clear()
	await wait_frames(2)

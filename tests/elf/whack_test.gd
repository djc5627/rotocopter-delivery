extends GameTest
## The elf's whack, on the greybox board (Wild) with the pest and thief
## spawners and the day off, and beetles and a raider placed by hand.
## Walking into a beetle it faces does nothing; an empty-handed press whacks a
## beetle (or the raider) in front within whack_range and whack_cone_degrees,
## knocking it over and scoring "pest" (or "thief"); one out of reach or
## behind isn't; the whack hops the elf towards what it hits, whack_step at most,
## stopping WHACK_STOP_SHORT from it; the whack beats taking from a bin (and use_target() is the
## beetle); a press at nothing hops the elf whack_hop forward; a second press
## within whack_cooldown does nothing, after it it works; a carrier's press
## never whacks. The recharge after a whack is off here: see recharge_test.gd.

const LEVEL := "res://levels/greybox_board/greybox_board.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const BIN_SCENE := "res://entities/post_office/item_bin.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"
## Open street on the village side, between the post office's front and the creek.
const SPOT := Vector3(-1.0, 0, 1.5)
## Inside the post office room, where the elves wait when not used.
const INSIDE := Vector3(0, 0, -3)

var level: Node
var elf: Elf
var deliveries: Deliveries
## Every result Deliveries sent.
var results: Array[String] = []
## by_throw of every knocked_down from the hazards this test placed.
var knocks: Array[bool] = []
var hazards: Array[Node] = []


func run() -> void:
	RunState.reset()
	level = load_level(LEVEL)
	await wait_frames(3)
	disable_pests()
	for node in level.find_children("*", "Day", true, false):
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for node in level.find_children("*", "ThiefSpawner", true, false):
		(node as ThiefSpawner).enabled = false
	for node in level.find_children("*", "Deliveries", true, false):
		deliveries = node as Deliveries
	check("the board has Deliveries", deliveries != null)
	if deliveries == null:
		return
	deliveries.delivered.connect(func(result: String, _home: Home, _at: Vector3) -> void: results.append(result))
	var elves: Array[Elf] = []
	for node in get_nodes_in_group(&"players"):
		if node is Elf:
			elves.append(node)
	elves.sort_custom(func(a: Elf, b: Elf) -> bool: return a.player_index < b.player_index)
	check("the board has an elf", not elves.is_empty(), "found %d" % elves.size())
	if elves.is_empty():
		return
	elf = elves[0]
	for i in elves.size():
		elves[i].whack().recharge_time = 0.0
		elves[i].global_position = INSIDE + Vector3(2.0 + i, 0, 0)

	await _walk_into_gone()
	await _whack_pest()
	await _whack_thief()
	await _reach_edge()
	await _step_in()
	await _priority()
	await _swing()
	await _cooldown()
	await _carrying()


## An empty-handed elf walking (with its keys) into a beetle it faces, for a
## second, gets right up to it and leaves it active.
func _walk_into_gone() -> void:
	await _reset()
	# Which way the up key walks (it follows the camera).
	await _key(KEY_W, true)
	var ahead := flat(elf.move_direction()).normalized()
	await _key(KEY_W, false)
	await wait_seconds(0.3)
	check("setup: the up key walks the elf somewhere", ahead.length() > 0.5, "%s" % ahead)
	elf.global_position = SPOT
	elf.velocity = Vector3.ZERO
	_face(ahead)
	var pest := _add_pest(SPOT + ahead * 1.2)
	await wait_frames(1)
	var nearest := INF
	var in_reach := 0
	await _key(KEY_W, true)
	for i in FPS:
		await wait_frames(1)
		nearest = minf(nearest, flat(pest.global_position - elf.global_position).length())
		if elf.whack_target() == pest:
			in_reach += 1
	await _key(KEY_W, false)
	check("walking into a beetle it faces gets right up to it, in whack reach",
			nearest < pest.hit_range and in_reach >= 10,
			"%.2f m at nearest, %d frames in reach" % [nearest, in_reach])
	check("walking into a beetle for a second leaves it active", pest.is_active() and knocks.is_empty(),
			"state %d, knocks %s" % [pest.state(), knocks])


## A beetle 1.3 m in front: a press knocks it over (DOWN, by_throw false),
## the elf leans into it, and "pest" is scored once.
func _whack_pest() -> void:
	await _reset()
	var pest := _add_pest(SPOT + Vector3.FORWARD * 1.3)
	await wait_frames(1)
	check("setup: 1.3 m is inside whack_range", 1.3 <= elf.whack_range, "whack_range %.2f" % elf.whack_range)
	check("Use is for the beetle", elf.shown_use_target() == pest,
			"for %s" % elf.shown_use_target())
	var visual := elf.get_node("Visual") as Node3D
	var leaned := 0.0
	await _key(KEY_F, true)
	for i in 6:
		leaned = maxf(leaned, visual.global_basis.y.angle_to(Vector3.UP))
		await wait_frames(1)
	await _key(KEY_F, false)
	check("a press whacks a beetle 1.3 m in front: it's DOWN", pest.state() == Pest.State.DOWN
			and knocks == [false], "state %d, knocks %s" % [pest.state(), knocks])
	check("the elf leans into it", leaned > deg_to_rad(elf.knock_lean_degrees * 0.5),
			"%.0f degrees" % rad_to_deg(leaned))
	check("\"pest\" is scored once", results == ["pest"], str(results))


## The raider 1.3 m in front: a press knocks it over and "thief" is scored.
func _whack_thief() -> void:
	await _reset()
	var thief: Thief = (load(THIEF_SCENE) as PackedScene).instantiate()
	level.add_child(thief)
	_watch(thief)
	thief.start(SPOT + Vector3(8, 0, 0), SPOT + Vector3(5, 0, 0), Rect2(-8, -8, 16, 16))
	thief.set_physics_process(false)
	thief.global_position = SPOT + Vector3.FORWARD * 1.3
	await wait_frames(2)
	check("setup: the raider is active", thief.is_active(), "state %d" % thief.state())
	await _press()
	check("a press whacks the raider 1.3 m in front: it's DOWN", thief.state() == Thief.State.DOWN
			and knocks == [false], "state %d, knocks %s" % [thief.state(), knocks])
	check("\"thief\" is scored once", results == ["thief"], str(results))


## A beetle 0.1 m inside whack_range in front is knocked over by a press; one
## 0.2 m outside it, or 1.0 m behind, isn't. whack_range is past chop_range.
func _reach_edge() -> void:
	await _reset()
	check("a whack reaches further than a chop, and than picking up", elf.whack_range > elf.chop_range + 0.1
			and elf.whack_range > elf.pickup_range + 0.1,
			"%.2f m, %.2f m, %.2f m" % [elf.whack_range, elf.chop_range, elf.pickup_range])
	var near := elf.whack_range - 0.1
	var pest := _add_pest(SPOT + Vector3.FORWARD * near)
	pest.set_physics_process(false)
	await wait_frames(1)
	await _press()
	check("a press whacks a beetle %.1f m in front" % near, pest.state() == Pest.State.DOWN and knocks == [false],
			"state %d, knocks %s" % [pest.state(), knocks])
	await _reset()
	var far := elf.whack_range + 0.2
	pest = _add_pest(SPOT + Vector3.FORWARD * far)
	pest.set_physics_process(false)
	await wait_frames(1)
	await _press()
	check("a press with a beetle %.1f m in front doesn't knock it over" % far, pest.is_active() and knocks.is_empty(),
			"state %d, knocks %s" % [pest.state(), knocks])
	await _reset()
	pest = _add_pest(SPOT + Vector3.BACK * 1.0)
	await wait_frames(1)
	await _press()
	check("a press with a beetle 1.0 m right behind doesn't knock it over", pest.is_active() and knocks.is_empty(),
			"state %d, knocks %s" % [pest.state(), knocks])


## A whack hops the elf straight at the beetle, off to one side of the way it
## faces: whack_step from far, less from nearer (it stops WHACK_STOP_SHORT away),
## and not at all from nearer than that.
func _step_in() -> void:
	for distance: float in [elf.whack_range - 0.1, Elf.WHACK_STOP_SHORT + elf.whack_step * 0.5,
			Elf.WHACK_STOP_SHORT - 0.2]:
		await _reset()
		var towards := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(40.0))
		var at := SPOT + towards * distance
		var pest := _add_pest(at)
		pest.set_physics_process(false)
		await wait_frames(1)
		var from := elf.global_position
		await _press()
		await wait_seconds(Elf.WHACK_HOP_TIME + 0.1)
		var moved := flat(elf.global_position - from)
		var expected := clampf(distance - Elf.WHACK_STOP_SHORT, 0.0, elf.whack_step)
		check("whacking a beetle %.2f m away hops the elf %.2f m straight at it" % [distance, expected],
				knocks == [false] and (moved - towards * expected).length() < 0.05,
				"moved %s, %.2f m from it, knocks %s" % [moved, flat(at - elf.global_position).length(), knocks])


## A beetle and a lamp bin both in reach in front: use_target() is the
## beetle, and the press knocks it over, leaving the elf empty-handed.
func _priority() -> void:
	await _reset()
	var bin: ItemBin = (load(BIN_SCENE) as PackedScene).instantiate()
	bin.item = load(LAMP) as DeliveryItem
	bin.position = SPOT + Vector3(-0.4, 0, -1.0)
	level.add_child(bin)
	var pest := _add_pest(SPOT + Vector3(0.4, 0, -1.2))
	await wait_frames(2)
	check("setup: the bin is in pickup reach, in front", elf.grab_target() == bin,
			"pick %s" % elf.grab_target())
	check("use_target() is the beetle", elf.use_target() == pest, "target %s" % elf.use_target())
	await _press()
	check("the press knocks the beetle over", pest.state() == Pest.State.DOWN and knocks == [false],
			"state %d, knocks %s" % [pest.state(), knocks])
	check("and the elf stays empty-handed", not elf.is_carrying())
	bin.queue_free()


## A press with nothing in reach hops the elf about whack_hop forward, with
## no move input, and leans it forward.
func _swing() -> void:
	await _reset()
	check("setup: nothing in reach", elf.use_target() == null, "target %s" % elf.use_target())
	var from := elf.global_position
	var forward := flat(-elf.global_basis.z).normalized()
	var visual := elf.get_node("Visual") as Node3D
	var leaned := 0.0
	Input.action_press("p1_use")
	for i in 12:
		await wait_frames(1)
		leaned = maxf(leaned, visual.global_basis.y.angle_to(Vector3.UP))
	Input.action_release("p1_use")
	await wait_seconds(0.3)
	var moved := flat(elf.global_position - from)
	var along := moved.dot(forward)
	check("a press at nothing hops the elf about whack_hop forward", elf.whack_hop > 0.0
			and absf(along - elf.whack_hop) <= 0.15 and (moved - forward * along).length() < 0.05,
			"%.2f m forward, %.2f m sideways, whack_hop %.2f" % [along, (moved - forward * along).length(),
			elf.whack_hop])
	check("and leans forward", leaned > deg_to_rad(elf.knock_lean_degrees * 0.5),
			"%.0f degrees" % rad_to_deg(leaned))


## Two beetles in front: a press whacks one; a second press within
## whack_cooldown leaves the other up; after it, a press whacks it.
func _cooldown() -> void:
	await _reset()
	var a := _add_pest(SPOT + Vector3(-0.3, 0, -0.9))
	var b := _add_pest(SPOT + Vector3(0.3, 0, -1.1))
	await wait_frames(1)
	await _press()
	var first := a if a.state() == Pest.State.DOWN else b
	var second := b if first == a else a
	check("the first press whacks one beetle", first.state() == Pest.State.DOWN and second.is_active(),
			"states %d, %d" % [a.state(), b.state()])
	check("setup: the other is still in whack reach", elf.whack_target() == second,
			"target %s" % elf.whack_target())
	# _press takes 4 frames, well inside the cooldown.
	await _press()
	check("a second press within whack_cooldown does nothing", second.is_active() and knocks.size() == 1
			and 8.0 / FPS < elf.whack_cooldown, "state %d, knocks %s" % [second.state(), knocks])
	await wait_seconds(elf.whack_cooldown)
	await _press()
	check("after whack_cooldown a press whacks the other", second.state() == Pest.State.DOWN
			and knocks == [false, false], "state %d, knocks %s" % [second.state(), knocks])


## A carrier facing a beetle 1 m away presses: the box leaves its arms (a
## throw or lob), and no whack knocks the beetle over (the thrown box may
## still bonk it, by_throw).
func _carrying() -> void:
	await _reset()
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	level.add_child(package)
	elf._pick_up(package)
	var pest := _add_pest(SPOT + Vector3.FORWARD * 1.0)
	await wait_frames(1)
	check("setup: carrying, with a beetle 1 m in front outside its hit_range",
			elf.is_carrying() and pest.is_active() and 1.0 > pest.hit_range)
	var presses := elf.use_presses
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	var let_go := not elf.is_carrying()
	await wait_seconds(1.0)
	check("the carrier's press acts as before (the box leaves its arms)", elf.use_presses == presses + 1
			and let_go, "%d presses, carrying %s" % [elf.use_presses - presses, not let_go])
	check("a carrier's press never whacks", not knocks.has(false), "knocks %s" % [knocks])


## Frees the hazards and loose packages, clears the records, and puts Elf1
## empty-handed at SPOT facing -Z, out of any cooldown or hop.
func _reset() -> void:
	for node in hazards:
		if is_instance_valid(node):
			node.free()
	hazards.clear()
	if elf.is_carrying():
		elf.carried_package().free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	await wait_seconds(maxf(elf.whack_cooldown, elf.knock_lean_time) + 0.1)
	elf.global_position = SPOT
	elf.velocity = Vector3.ZERO
	_face(Vector3.FORWARD)
	await wait_frames(1)
	knocks.clear()
	results.clear()


## A beetle at [param at] on a route of just that point, facing the elf.
func _add_pest(at: Vector3) -> Pest:
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	level.add_child(pest)
	_watch(pest)
	pest.start(PackedVector3Array([Vector3(at.x, 0, at.z)]), PackedVector3Array())
	var toward := flat(elf.global_position - at)
	if toward.length_squared() > 0.0001:
		pest.global_rotation = Vector3(0, atan2(-toward.x, -toward.z), 0)
	return pest


func _watch(hazard: Hazard) -> void:
	hazards.append(hazard)
	hazard.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))


func _face(direction: Vector3) -> void:
	elf.rotation.y = atan2(-direction.x, -direction.z)


func _press() -> void:
	await _key(KEY_F, true)
	await _key(KEY_F, false)


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	await wait_frames(2)

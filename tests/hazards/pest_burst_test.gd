extends GameTest
## A beaten beetle, or guard, whacked: after fall_time and a beat
## it goes up in smoke where it lies and is freed, dropping nothing; meanwhile a press can't whack it,
## and the day ending doesn't send it walking off. The smoke covers it, stands taller
## than a hit's dust, uses none of the game's random numbers and clears by itself. One
## with gets_up drops nothing either and is up again after down_time.
##
## A bare world (a floor, no safe zones), the beetle on a one-point route,
## facing the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const PEST_AT := Vector3(0, 0, 0)
## Its edge, 3 m to the side (square to the whack).
const EDGE := Vector3(0, 0, -3)

var world: Node3D
var knocks: Array[bool] = []


func run() -> void:
	# The tree is set up after the first frame.
	await wait_frames(1)
	for kind: String in [PEST_SCENE, GUARD_SCENE]:
		await _goes_up(kind)
	await _gets_up()


## Whacked from the west, it never gets up or walks off, even when told to leave: it bursts where it lies.
func _goes_up(path: String) -> void:
	_build_world()
	var kind := path.get_file().get_basename()
	var pest := _add_pest(PEST_AT, [EDGE], path)
	# Long enough that only bursting can end it in time.
	pest.down_time = 10.0
	var elf := _add_elf(PEST_AT + Vector3.LEFT * 1.2, Vector3.RIGHT)
	elf.whack().recharge_time = 0.0
	await wait_frames(2)
	check("setup (%s): the elf would whack it" % kind, elf.whack_target() == pest, "target %s" % elf.whack_target())
	var gone_at: Array[Vector3] = []
	pest.gone.connect(func() -> void: gone_at.append(pest.global_position))
	Input.action_press("p1_use")
	await until(func() -> bool: return pest.state() == Pest.State.DOWN, 0.2)
	Input.action_release("p1_use")
	check("%s: the press knocks it over" % kind, knocks == [false] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	var knocked_at := pest.global_position
	pest.leave()
	await wait_seconds(pest.fall_time)
	check("%s: it's lying there first, whole, though told to leave" % kind, gone_at.is_empty()
			and pest.state() == Pest.State.DOWN and _bursts().is_empty(), "%d bursts" % _bursts().size())
	check("%s: and can't be whacked" % kind, elf.whack_target() != pest and not pest.take_hit(Vector3.RIGHT))
	seed(5)
	var expected := randi()
	seed(5)
	await until(func() -> bool: return not gone_at.is_empty(), Pest.BURST_DELAY + 0.1)
	check("%s: then it's gone, right there" % kind, gone_at.size() == 1 and gone_at[0].is_equal_approx(knocked_at),
			"gone at %s, knocked over at %s" % [gone_at, knocked_at])
	await wait_frames(1)
	check("%s: freed" % kind, not is_instance_valid(pest))
	check("%s: in one burst of smoke, where it lay" % kind, _bursts().size() == 1
			and _bursts()[0].global_position.is_equal_approx(knocked_at), "%d bursts" % _bursts().size())
	check("%s: which uses none of the game's random numbers" % kind, randi() == expected)
	await wait_seconds(0.1)
	var top := 0.0
	for burst in _bursts():
		for puff: ToyPart in burst.get_children():
			top = maxf(top, puff.position.y + puff.radius * puff.scale.y)
	check("%s: taller than it" % kind, top > 1.0, "%.2f m" % top)
	await wait_seconds(1.0)
	check("%s: the smoke clears" % kind, _bursts().is_empty(), "%d left" % _bursts().size())
	check("%s: it dropped nothing" % kind, get_nodes_in_group(&"packages").is_empty(),
			"%d packages" % get_nodes_in_group(&"packages").size())


func _bursts() -> Array[Node]:
	return world.get_children().filter(func(node: Node) -> bool:
		return node is SmokeBurst and not node.is_queued_for_deletion())


## With gets_up: whacked, it drops nothing, is still DOWN just before
## down_time and up again just after.
func _gets_up() -> void:
	_build_world()
	var pest := _add_pest(PEST_AT, [EDGE])
	pest.gets_up = true
	pest.down_time = 1.0
	var elf := _add_elf(PEST_AT + Vector3.LEFT * 1.2, Vector3.RIGHT)
	await wait_frames(2)
	await _press()
	check("with gets_up the press knocks it over", knocks == [false] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	await wait_seconds(pest.down_time - 0.2)
	check("it's still down just before down_time, not leaving", pest.state() == Pest.State.DOWN,
			"state %d" % pest.state())
	check("and dropped nothing", get_nodes_in_group(&"packages").is_empty() and not elf.is_carrying(),
			"%d packages" % get_nodes_in_group(&"packages").size())
	await wait_seconds(0.3)
	check("it's up again after down_time", pest.is_active(), "state %d" % pest.state())


func _build_world() -> void:
	if is_instance_valid(world):
		world.free()
	knocks = []
	world = make_world()


## A beetle at [param at] on a route of just that point, with [param edges].
func _add_pest(at: Vector3, edges: Array, path := PEST_SCENE) -> Pest:
	var pest: Pest = (load(path) as PackedScene).instantiate()
	# One hit beats it: how many it takes is pest_health_test.gd's.
	pest.max_health = 1
	world.add_child(pest)
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	pest.start(PackedVector3Array([at]), PackedVector3Array(edges))
	pest.global_position = at
	return pest


## An elf at [param at] facing [param direction]; the beetles face it.
func _add_elf(at: Vector3, direction: Vector3) -> Elf:
	var elf: Elf = (load(ELF_SCENE) as PackedScene).instantiate()
	elf.position = at
	world.add_child(elf)
	elf.rotation.y = atan2(-direction.x, -direction.z)
	for node in get_nodes_in_group(&"pests"):
		var pest := node as Pest
		var toward := flat(at - pest.global_position)
		pest.global_rotation = Vector3(0, atan2(-toward.x, -toward.z), 0)
	return elf


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(2)

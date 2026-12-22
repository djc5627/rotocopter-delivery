extends GameTest
## A beetle with a drop_item, whacked: it drops one loose unpacked item of it
## about a metre past it (away from the elf), then after fall_time and a beat
## it's LEAVING at about flee_speed and is freed at its edge; meanwhile a
## press can't whack it. A beetle without one drops nothing and is up again
## after down_time. (Throws, the drop's lifetime and picking it up are in
## pest_drop_pickup_test.gd; the spawner and layouts in pest_drop_spawn_test.gd.)
##
## A bare world (a floor, no safe zones), the beetle on a one-point route,
## facing the elf.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const LAMP := "res://data/items/lamp.tres"
const PEST_AT := Vector3(0, 0, 0)
## Its edge, 3 m to the side (square to the whack).
const EDGE := Vector3(0, 0, -3)

var world: Node3D
var lamp: DeliveryItem
var knocks: Array[bool] = []


func run() -> void:
	lamp = load(LAMP) as DeliveryItem
	# The tree is set up after the first frame.
	await wait_frames(1)
	await _drops_and_flees()
	await _no_drop_item()


## Whacked from the west: one lamp lands loose 2 m or less from it, east of
## it; it's LEAVING within fall_time + 1 s (never up again), walks at about
## flee_speed, can't be whacked meanwhile, and is freed at its edge.
func _drops_and_flees() -> void:
	_build_world()
	var pest := _add_pest(PEST_AT, [EDGE])
	pest.drop_item = lamp
	# Long enough that only fleeing can make it LEAVING in time.
	pest.down_time = 10.0
	var elf := _add_elf(PEST_AT + Vector3.LEFT * 1.2, Vector3.RIGHT)
	await wait_frames(2)
	check("setup: the elf would whack the beetle", elf.whack_target() == pest, "target %s" % elf.whack_target())
	var gone_at: Array[Vector3] = []
	pest.gone.connect(func() -> void: gone_at.append(pest.global_position))
	await _press()
	check("the press knocks it over", knocks == [false] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	var knocked_at := pest.global_position
	await wait_seconds(1.0 - 4.0 / FPS)
	var drops := _lamps_near(knocked_at, 2.0)
	check("within 1 s one loose unpacked lamp lies within 2 m of it", drops.size() == 1
			and _unpacked_lamps().size() == 1, "%d near, %d in all" % [drops.size(), _unpacked_lamps().size()])
	if drops.size() == 1:
		var offset := flat(drops[0].global_position - knocked_at)
		check("on the far side from the elf, about 1 m out", offset.x > 0.4 and offset.length() < 2.0,
				"%s from it" % offset)
	# 1 s after the knock has passed: fall_time + 1 s is later.
	var is_leaving := func() -> bool:
		return not is_instance_valid(pest) or pest.state() == Pest.State.LEAVING
	var leaving: bool = await until(is_leaving, pest.fall_time)
	check("it's LEAVING within fall_time + 1 s", leaving and is_instance_valid(pest)
			and pest.state() == Pest.State.LEAVING, "state %d" % (pest.state() if is_instance_valid(pest) else -1))
	if not is_instance_valid(pest):
		return
	# Walking speed, frame by frame.
	var from := pest.global_position
	await wait_seconds(0.25)
	var speed := flat(pest.global_position - from).length() / (ceilf(0.25 * FPS) / FPS) if is_instance_valid(pest) else 0.0
	check("it walks off at about flee_speed", absf(speed - pest.flee_speed) <= pest.flee_speed * 0.15,
			"%.2f m/s, flee_speed %.2f" % [speed, pest.flee_speed])
	# Put the elf facing it within whack_range, past whack_cooldown.
	if is_instance_valid(pest) and pest.state() == Pest.State.LEAVING:
		elf.global_position = pest.global_position + Vector3.LEFT * 0.8
		elf.rotation.y = atan2(-1.0, 0.0)
		await wait_frames(1)
		var in_reach := flat(pest.global_position - elf.global_position).length() <= elf.whack_range
		await _press()
		check("leaving, a press facing it within reach doesn't knock it over", in_reach and knocks.size() == 1
				and elf.whack_target() != pest and pest.state() == Pest.State.LEAVING,
				"in reach %s, knocks %s" % [in_reach, knocks])
	await until(func() -> bool: return not gone_at.is_empty(), 2.0)
	check("and it's freed at its edge", gone_at.size() == 1 and flat(gone_at[0] - EDGE).length() < 0.2,
			"gone at %s" % [gone_at])
	await wait_frames(1)
	check("gone", not is_instance_valid(pest))


## No drop_item: whacked, it drops nothing, is still DOWN just before
## down_time and up again just after.
func _no_drop_item() -> void:
	_build_world()
	var pest := _add_pest(PEST_AT, [EDGE])
	pest.down_time = 1.0
	var elf := _add_elf(PEST_AT + Vector3.LEFT * 1.2, Vector3.RIGHT)
	await wait_frames(2)
	await _press()
	check("without a drop_item the press knocks it over", knocks == [false] and pest.state() == Pest.State.DOWN,
			"knocks %s, state %d" % [knocks, pest.state()])
	await wait_seconds(pest.down_time - 0.2)
	check("it's still down just before down_time, not leaving", pest.state() == Pest.State.DOWN,
			"state %d" % pest.state())
	check("and dropped nothing", get_nodes_in_group(&"packages").is_empty() and not elf.is_carrying(),
			"%d packages" % get_nodes_in_group(&"packages").size())
	await wait_seconds(0.3)
	check("it's up again after down_time", pest.is_active(), "state %d" % pest.state())


## Loose unpacked lamps within [param reach] (flat, m) of [param at].
func _lamps_near(at: Vector3, reach: float) -> Array[Package]:
	var result: Array[Package] = []
	for package in _unpacked_lamps():
		if package.loose_time() >= 0.0 and flat(package.global_position - at).length() <= reach:
			result.append(package)
	return result


func _unpacked_lamps() -> Array[Package]:
	var result: Array[Package] = []
	for node in get_nodes_in_group(&"packages"):
		var package := node as Package
		if package and not package.is_queued_for_deletion() and package.item == lamp and not package.packed:
			result.append(package)
	return result


func _build_world() -> void:
	if is_instance_valid(world):
		world.free()
	knocks = []
	world = make_world()


## A beetle at [param at] on a route of just that point, with [param edges].
func _add_pest(at: Vector3, edges: Array) -> Pest:
	var pest: Pest = (load(PEST_SCENE) as PackedScene).instantiate()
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

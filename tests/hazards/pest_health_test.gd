extends GameTest
## A beetle's health: three hits, whacks or throws, beat it, and only the last
## drops its lamp. The others shove it back stagger_distance, but never into a safe
## zone, and then it chases the elf that whacked it at once, or after a throw the
## nearest one, within lose_range and even past its sight; with none there it goes
## back to its route. Winding up or lunging it's committed: a hit takes health, but
## only the last one stops the lunge. With staggers off it
## carries on, and every whack counts. Getting up refills its health. The raider still goes down in one.
##
## A bare world with a fresh elf and pest for each part. The elf whacks with real
## presses of Use, and throws are boxes launched at the pest. Its recharge is off
## here: see tests/elf/recharge_test.gd.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP: DeliveryItem = preload("res://data/items/lamp.tres")
## How far apart the elf and the pest start: inside whack_range.
const GAP := 1.2

var world: Node3D
var elf: Elf
var pest: Pest
## What the pest or raider sent: health left at each hurt, by_throw at each
## knocked_down.
var hurts: Array[int] = []
var knocks: Array[bool] = []


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _beaten([false, false, false])
	await _beaten([true, true, true])
	await _beaten([false, true, false])
	await _windup(false)
	await _windup(true)
	await _hit_lunging()
	await _shove()
	await _hit_chasing()
	await _whacked_unseen()
	await _thrown_from_afar()
	await _thrown_from_too_far()
	await _staggers_off()
	await _gets_up()
	await _raider()


## A throw or a whack for each of [param throws], as many as it has health: only the
## last beats it.
func _beaten(throws: Array[bool]) -> void:
	var what := " then ".join(throws.map(func(throw: bool) -> String: return "a throw" if throw else "a whack"))
	await _setup()
	pest.drop_item = LAMP
	var visual := pest.get_node("Visual") as Node3D
	check("setup (%s): one hit for each of its health" % what, throws.size() == pest.max_health, "%d" % pest.max_health)
	var expected: Array[int] = []
	for i in throws.size() - 1:
		var each := "%s, hit %d" % [what, i + 1]
		var box := await _hit(throws[i])
		expected.append(pest.max_health - 1 - i)
		check("%s: it's still active, with one health less" % each, pest.is_active() and pest.health() == expected[-1]
				and hurts == expected, "state %d, health %d, hurts %s" % [pest.state(), pest.health(), hurts])
		check("%s: with no lamp and no knocked_down" % each, knocks.is_empty() and _lamps() == 0,
				"knocks %s, %d lamps" % [knocks, _lamps()])
		check("%s: it's staggered and squashed" % each, pest.state() == Pest.State.STAGGERED
				and visual.scale.y < 0.95, "state %d, scale %s" % [pest.state(), visual.scale])
		if box:
			check("%s: a throw that only hurt it knocked no one down, and bounced off" % each,
					not box.knocked_someone_down() and box.linear_velocity.z > 0.5, "%s" % box.linear_velocity)
			box.free()
		await wait_seconds(maxf(elf.whack_cooldown, pest.hit_squash_time) + 0.05)
		check("%s: the squash ends at its normal size" % each, visual.scale.is_equal_approx(Vector3.ONE),
				"scale %s" % visual.scale)
		_stand(pest.global_position + Vector3.BACK * GAP)
	var last := await _hit(throws[-1])
	expected.append(0)
	check("%s: the last beats it" % what, pest.state() == Pest.State.DOWN and pest.health() == 0
			and hurts == expected and knocks == [throws[-1]],
			"state %d, hurts %s, knocks %s" % [pest.state(), hurts, knocks])
	if last:
		check("%s: that throw knocked it down" % what, last.knocked_someone_down())
	await wait_seconds(pest.fall_time + Pest.FLEE_DELAY + 0.1)
	check("%s: it drops one lamp and flees" % what, _lamps() == 1 and pest.state() == Pest.State.LEAVING,
			"%d lamps, state %d" % [_lamps(), pest.state()])


## A pest whacked halfway through its wind-up, watched for longer than the rest of
## it: it loses the health but isn't shoved, and lunges all the same, unless that
## was its last ([param beaten]).
func _windup(beaten: bool) -> void:
	await _setup()
	pest.alert_time = 0.1
	if beaten:
		pest.max_health = 1
	var winding := await until(func() -> bool: return pest.state() == Pest.State.WINDING_UP, 2.0)
	await wait_seconds(pest.windup_time * 0.5)
	check("setup: it's winding up", winding and pest.state() == Pest.State.WINDING_UP, "state %d" % pest.state())
	var at := pest.global_position
	await _press()
	check("a whack as it winds up counts", hurts == [pest.max_health - 1], "%s" % [hurts])
	if not beaten:
		check("but doesn't shove it or stop it", pest.state() == Pest.State.WINDING_UP
				and pest.global_position.is_equal_approx(at), "state %d, moved %s" % [pest.state(), pest.global_position - at])
	var lunged := false
	for i in ceili((pest.windup_time * 0.5 + 0.3) * FPS):
		lunged = lunged or pest.state() == Pest.State.LUNGING
		await physics_frame
	if beaten:
		check("the last hit as it winds up knocks it over, with no lunge", not lunged and pest.state() == Pest.State.DOWN
				and _lost() == 0, "lunged %s, state %d, lost %d" % [lunged, pest.state(), _lost()])
	else:
		check("and the lunge still comes, and hurts", lunged and _lost() == pest.lunge_damage,
				"lunged %s, lost %d" % [lunged, _lost()])


## Hit just after its lunge starts, it loses the health and goes on to hit the elf.
func _hit_lunging() -> void:
	await _setup(Vector3.BACK, PackedVector3Array(), false, pest.lunge_range - 0.1)
	check("setup: it lunges", await until(func() -> bool: return pest.state() == Pest.State.LUNGING, 3.0))
	pest.take_hit(Vector3.FORWARD, false, elf)
	await wait_frames(2)
	check("a hit as it lunges counts but doesn't stop it", pest.health() == pest.max_health - 1
			and pest.state() == Pest.State.LUNGING and _lost() == 0, "health %d, state %d" % [pest.health(), pest.state()])
	await until(func() -> bool: return pest.state() != Pest.State.LUNGING, 1.0)
	check("and it still hits the elf", _lost() == pest.lunge_damage, "lost %d" % _lost())


## Hit while it's chasing, it's shoved the whole stagger_distance. By a throw, since
## it rears up before it's in reach of a whack, and from the side: one straight at
## a pest coming the other way can start a frame inside its BonkZone and miss.
func _hit_chasing() -> void:
	await _setup(Vector3.BACK, PackedVector3Array(), false, 3.4)
	check("setup: it chases", await until(func() -> bool: return pest.state() == Pest.State.CHASING, 1.0))
	var box := add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package
	box.launch(pest.global_position + Vector3(-1.0, 0.8, 0), Vector3(10.0, 0.5, 0))
	var before := pest.state()
	var from := pest.global_position
	for i in FPS / 2:
		if not hurts.is_empty():
			break
		before = pest.state()
		from = pest.global_position
		await physics_frame
	await wait_seconds(pest.stagger_time * 0.5)
	var moved := pest.global_position - from
	# It may take a step of the chase or the shove on the frame it's hit.
	check("hit while it chases, it's shoved stagger_distance", before == Pest.State.CHASING
			and pest.state() == Pest.State.STAGGERED and pest.health() == pest.max_health - 1
			and moved.distance_to(Vector3.RIGHT * pest.stagger_distance) < 0.05,
			"from state %d, %s" % [before, moved])


## The shove is stagger_distance long, over by partway through the daze; with a
## safe zone in the way it stops at its edge.
func _shove() -> void:
	await _setup()
	var from := pest.global_position
	await _press()
	check("the shove isn't a teleport", -pest.global_position.z + from.z < pest.stagger_distance * 0.9,
			"%s" % (pest.global_position - from))
	await wait_seconds(pest.stagger_time * 0.5)
	var moved := pest.global_position - from
	check("a whack shoves it stagger_distance away", pest.state() == Pest.State.STAGGERED
			and moved.distance_to(Vector3.FORWARD * pest.stagger_distance) < 0.05, "%s" % moved)
	await _setup()
	var room := pest.stagger_distance * 0.5
	var zone := SafeZone.new()
	zone.size = Vector2(4, 4)
	zone.center = Vector2.ZERO
	zone.position = from + Vector3.FORWARD * (room + pest.safe_margin + 2.0)
	world.add_child(zone)
	await _press()
	await wait_seconds(pest.stagger_time * 0.5)
	var went := from.z - pest.global_position.z
	# It stops at the last whole step that fits.
	var step := pest.stagger_distance / (pest.stagger_time * Pest.SHOVE_SHARE) / FPS
	check("but only up to a safe zone's edge", went > room - step - 0.001 and went <= room + 0.001
			and pest.state() == Pest.State.STAGGERED, "%.2f m of %.2f" % [went, room])
	zone.free()


## Whacked by an elf it can't see, it chases that elf straight after its daze, with
## no alert first.
func _whacked_unseen() -> void:
	await _setup(Vector3.FORWARD, PackedVector3Array(), true)
	check("setup: it hasn't noticed the elf", pest.target() == null)
	await _press()
	check("setup: the whack counted", pest.health() == pest.max_health - 1 and pest.target() == null, "health %d" % pest.health())
	await until(func() -> bool: return pest.state() != Pest.State.STAGGERED, pest.stagger_time + 0.1)
	check("whacked by an elf it can't see, it then chases that elf at once", pest.state() == Pest.State.CHASING
			and pest.target() == elf, "state %d, target %s" % [pest.state(), pest.target()])


## Hit by a throw with two elves past spot_range but within lose_range, on either
## side of it, it goes for the nearer straight after its daze.
func _thrown_from_afar() -> void:
	await _setup(Vector3.FORWARD, PackedVector3Array(), false, 100.0)
	var gap := (pest.spot_range + pest.lose_range) * 0.5
	# The farther one first in the group, so it isn't just the first it finds.
	elf.global_position = Vector3.LEFT * (gap + 1.0)
	var mate := (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	mate.player_index = 2
	mate.position = Vector3.RIGHT * gap
	world.add_child(mate)
	await wait_seconds(0.2)
	check("setup: both are too far off to be noticed", pest.target() == null
			and Vector2(gap + 1.0, pest.stagger_distance).length() < pest.lose_range, "%.2f m and %.2f m" % [gap, gap + 1.0])
	await _throw()
	check("setup: the throw counted", pest.health() == pest.max_health - 1 and pest.target() == null, "health %d" % pest.health())
	await until(func() -> bool: return pest.state() != Pest.State.STAGGERED, pest.stagger_time + 0.1)
	check("hit by a throw, it chases the nearest elf within lose_range", pest.state() == Pest.State.CHASING
			and pest.target() == mate, "state %d, target %s" % [pest.state(), pest.target()])
	mate.free()


## Hit by a throw with the only elf past lose_range, it walks its route again.
func _thrown_from_too_far() -> void:
	await _setup(Vector3.FORWARD, PackedVector3Array([Vector3.FORWARD * 4.0, Vector3.FORWARD * 9.0]), false, 100.0)
	elf.global_position = Vector3.BACK * (pest.lose_range + 0.5)
	await _throw()
	check("setup: the throw counted with nobody near", pest.health() == pest.max_health - 1, "health %d" % pest.health())
	await until(func() -> bool: return pest.state() != Pest.State.STAGGERED, pest.stagger_time + 0.1)
	var at := pest.global_position
	await wait_seconds(0.3)
	check("with none within lose_range, it goes back to its route", pest.target() == null
			and pest.state() == Pest.State.PATROLLING and pest.global_position.z < at.z - 0.3,
			"state %d, moved %s" % [pest.state(), pest.global_position - at])


## With staggers off: a whack takes health but doesn't move it, and it reacts at
## once; a second one straight after whack_cooldown counts too.
func _staggers_off() -> void:
	await _setup(Vector3.FORWARD, PackedVector3Array(), true)
	pest.max_health = 4
	pest.staggers = false
	pest.alert_time = 5.0
	var from := pest.global_position
	await _press()
	check("with staggers off it isn't shoved, and turns on the elf at once", pest.health() == 3
			and pest.global_position.is_equal_approx(from) and pest.state() == Pest.State.ALERTED
			and pest.target() == elf, "health %d, state %d" % [pest.health(), pest.state()])
	await wait_seconds(elf.whack_cooldown)
	_stand(from + Vector3.BACK * GAP)
	await _press()
	check("and a second whack after whack_cooldown counts", pest.health() == 2 and hurts == [3, 2],
			"health %d, hurts %s" % [pest.health(), hurts])


## Beaten with nothing to drop, it gets up again with full health.
func _gets_up() -> void:
	await _setup()
	pest.down_time = 0.5
	pest.knock_down(Vector3.FORWARD)
	check("knock_down beats it at full health", pest.state() == Pest.State.DOWN and pest.health() == 0,
			"state %d, health %d" % [pest.state(), pest.health()])
	await wait_seconds(pest.down_time + 0.05)
	check("it gets up with full health", pest.is_active() and pest.health() == pest.max_health,
			"state %d, health %d" % [pest.state(), pest.health()])


func _raider() -> void:
	await _setup()
	pest.free()
	var thief := add_scene(THIEF_SCENE, Vector3.ZERO, world) as Thief
	thief.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	thief.start(Vector3.ZERO, Vector3.FORWARD, Rect2(-1, -4, 2, 2))
	thief.set_physics_process(false)
	await wait_frames(2)
	check("setup: the raider is up", thief.is_active() and elf.whack_target() == thief)
	await _press()
	check("the raider goes down in one whack", thief.state() == Thief.State.DOWN and knocks == [false],
			"state %d, knocks %s" % [thief.state(), knocks])
	thief.free()


## A new pest at the origin facing [param facing] (the elf by default), patrolling
## [param route], and a new empty-handed elf [param gap] south of it, facing it.
## With [param blind] it notices nobody by itself.
func _setup(facing := Vector3.BACK, route := PackedVector3Array(), blind := false, gap := GAP) -> void:
	for node: Node in [elf, pest]:
		if is_instance_valid(node):
			node.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	hurts.clear()
	knocks.clear()
	elf = add_scene(ELF_SCENE, Vector3.BACK * gap, world) as Elf
	elf.whack().recharge_time = 0.0
	pest = add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	if blind:
		pest.spot_range = 0.0
	pest.hurt.connect(func(left: int) -> void: hurts.append(left))
	pest.knocked_down.connect(func(_at: Vector3, by_throw: bool) -> void: knocks.append(by_throw))
	# Far off, so fleeing takes a while.
	pest.start(route, PackedVector3Array([Vector3.FORWARD * 25.0]), true)
	pest.global_position = Vector3.ZERO
	pest.global_rotation.y = atan2(-facing.x, -facing.z)
	await wait_frames(2)


## Hits the pest from the south. Returns the box, for a throw.
func _hit(by_throw: bool) -> Package:
	if by_throw:
		return await _throw()
	await _press()
	return null


## A box thrown at the pest from just south of it, until it hits.
func _throw() -> Package:
	var box := add_scene(PACKAGE_SCENE, Vector3.ZERO, world) as Package
	box.launch(pest.global_position + Vector3(0, 0.8, 1.0), Vector3(0, 0.5, -10.0))
	await until(func() -> bool: return not box.is_flying(), 0.5)
	await wait_frames(1)
	return box


## Puts the elf at [param at], facing north.
func _stand(at: Vector3) -> void:
	elf.global_position = at
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0


func _press() -> void:
	Input.action_press("p1_use")
	await wait_frames(2)
	Input.action_release("p1_use")
	await wait_frames(1)


## Unpacked lamps lying about.
func _lamps() -> int:
	return get_nodes_in_group(&"packages").filter(
			func(node: Node) -> bool: return (node as Package).is_item() and (node as Package).item == LAMP).size()


func _lost() -> int:
	return elf.hearts().max_hearts - elf.hearts().count()

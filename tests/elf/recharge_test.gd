extends GameTest
## The elf's recharge (ElfWhack): after a whack that hurts a beetle or stops the
## raider, its next one only counts once recharge_time has passed. A press before
## that is only a swing: it hops and leans at the beetle and pulses the ring, but
## takes nothing, doesn't delay the refill, and never falls through to a bin or a
## table, nor does one within whack_cooldown. Each elf has its own. Misses, tree
## chops and throws don't start it, and trees and tables don't wait for it. The
## ring lies flat round the elf's feet only while it fills, isn't the hand-over
## ring, and goes when the elf is knocked out.
##
## A bare world (no camera, so up is -Z) with fresh elves for each part, and a
## tough beetle that doesn't move. The presses are real presses of Use.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const PATCH_SCENE := "res://world/props/spore_patch/spore_patch.tscn"
const TABLE_SCENE := "res://entities/post_office/packing_table.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HEALTH := 10
## Where the beetle stands from the elf: to one side of the way it faces, and
## further than a hop stops short.
const AHEAD := Vector3(0.8, 0, -1.4)

var world: Node3D
var elf: Elf
var elf2: Elf
var pest: Pest


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _refill()
	await _early_swing()
	await _two_elves()
	await _no_fall_through(PATCH_SCENE)
	await _no_fall_through(TABLE_SCENE)
	await _miss_and_throw()
	await _tree()
	await _raider()
	await _knocked_out()


## A whack too soon takes nothing, and the next counts right after recharge_time,
## counted from the first. The ring fills meanwhile and is only there until then.
func _refill() -> void:
	await _setup()
	var whack := elf.whack()
	var ring := whack.ring()
	check("setup: an early press fits between the cooldowns", elf.whack_cooldown * 2.0 + 0.2 < whack.recharge_time)
	check("it starts ready, with no ring", whack.is_ready() and whack.progress() == 1.0 and not ring.visible)
	var hit_at := Engine.get_physics_frames()
	await _press()
	check("the first whack counts and empties it", pest.health() == HEALTH - 1 and not whack.is_ready()
			and whack.progress() < 0.1, "health %d, %.2f full" % [pest.health(), whack.progress()])
	check("the ring shows, nearly empty, in the elf's colour", ring.visible and ring.lit_segments() <= 3
			and ring.get_color() == elf.color, "%d lit, %s" % [ring.lit_segments(), ring.get_color()])
	check("it isn't the hand-over ring", ring != elf.get_hand_over_ring() and not elf.get_hand_over_ring().visible)
	await wait_seconds(elf.whack_cooldown)
	_stand()
	await _press()
	check("one after whack_cooldown but too soon takes nothing", pest.health() == HEALTH - 1
			and elf.use_presses == 2, "health %d" % pest.health())
	_stand()
	while Engine.get_physics_frames() - hit_at < whack.recharge_time * 0.75 * FPS:
		await physics_frame
	check("three quarters through, so is the ring", absf(whack.progress() - 0.75) < 0.05
			and absf(ring.lit_segments() - ring.segments * 0.75) <= 1.5,
			"%.2f full, %d lit" % [whack.progress(), ring.lit_segments()])
	await until(whack.is_ready, whack.recharge_time * 2.0)
	var took := (Engine.get_physics_frames() - hit_at) / float(FPS)
	check("the early press didn't delay it", absf(took - whack.recharge_time) < 0.06, "full after %.2f s" % took)
	await wait_frames(1)
	check("the ring goes when it's full", not ring.visible)
	await _press()
	check("and then a whack counts", pest.health() == HEALTH - 2, "health %d" % pest.health())


## A press too soon hops towards the beetle and leans at it, and the ring grows
## and shrinks back, level and round the elf's feet all along.
func _early_swing() -> void:
	await _setup()
	var whack := elf.whack()
	var ring := whack.ring()
	await _press()
	await wait_seconds(elf.whack_cooldown)
	_stand()
	await wait_frames(2)
	check("setup: the ring is its own size", ring.visible and is_equal_approx(ring.scale.x, 1.0), "%s" % ring.scale)
	var visual := elf.visual()
	var leaned := 0.0
	var lean_way := Vector3.ZERO
	var biggest := 0.0
	var tilted := 0.0
	var off := 0.0
	var height := 0.0
	Input.action_press("p1_use")
	for i in ceili(maxf(whack.pulse_time, elf.knock_lean_time) * FPS) + 3:
		# Between frames, once everything in this one has run.
		await process_frame
		var tilt := visual.global_basis.y.angle_to(Vector3.UP)
		if tilt > leaned:
			leaned = tilt
			lean_way = flat(visual.global_basis.y).normalized()
		biggest = maxf(biggest, ring.scale.x)
		tilted = maxf(tilted, ring.global_basis.y.angle_to(Vector3.UP))
		off = maxf(off, flat(ring.global_position - elf.global_position).length())
		height = maxf(height, ring.global_position.y - elf.global_position.y)
	Input.action_release("p1_use")
	var way := AHEAD.normalized()
	var hop := clampf(AHEAD.length() - Elf.WHACK_STOP_SHORT, 0.0, elf.whack_step)
	check("setup: that press was too soon", pest.health() == HEALTH - 1 and not whack.is_ready())
	check("a press too soon still hops towards the beetle", hop > 0.2
			and elf.global_position.distance_to(way * hop) < 0.05, "moved %s" % elf.global_position)
	check("and leans at it", leaned > deg_to_rad(elf.knock_lean_degrees * 0.5) and lean_way.dot(way) > 0.98,
			"%.0f degrees to %s" % [rad_to_deg(leaned), lean_way])
	check("the ring pulses", absf(biggest - 1.0 - whack.pulse_grow) < 0.03 and is_equal_approx(ring.scale.x, 1.0),
			"up to %.2f, then %.2f" % [biggest, ring.scale.x])
	check("it stays flat, on the ground round the elf's feet", tilted < 0.001 and off < 0.01 and height < 0.1,
			"%.3f tilted, %.3f m off, %.2f m up" % [tilted, off, height])


## While one elf's recharges, another can hit the same beetle.
func _two_elves() -> void:
	await _setup()
	elf2 = (load(ELF_SCENE) as PackedScene).instantiate() as Elf
	elf2.player_index = 2
	elf2.position = AHEAD + Vector3(0, 0, -1.2)
	elf2.rotation.y = PI
	world.add_child(elf2)
	await wait_frames(2)
	await _press()
	check("setup: the first elf's whack counted", pest.health() == HEALTH - 1 and not elf.whack().is_ready())
	check("the second elf's isn't started by it", elf2.whack().is_ready() and not elf2.whack().ring().visible)
	await _press("p2_use")
	check("so its whack counts meanwhile", pest.health() == HEALTH - 2 and not elf2.whack().is_ready()
			and not elf.whack().is_ready(), "health %d" % pest.health())


## With a beetle and what's in [param path] (a spore patch or a table) both in
## reach, neither a press within whack_cooldown nor one while it recharges starts
## work there. With the beetle gone, one does, still recharging.
func _no_fall_through(path: String) -> void:
	await _setup()
	var what := path.get_file().get_basename()
	var place := add_scene(path, Vector3(-0.3, 0, -1.0), world) as Node3D
	if place is PackingTable:
		# A box to seal.
		(place as PackingTable).place(make_open_box(load("res://data/items/lamp.tres"), 1, Vector3(9, 0, 9), world))
	await wait_frames(2)
	await _press()
	_stand()
	await _press("p1_use", false)
	check("%s: a press within whack_cooldown starts nothing there" % what, not _working()
			and pest.health() == HEALTH - 1)
	check("%s: and doesn't pulse the ring or hop" % what, is_equal_approx(elf.whack().ring().scale.x, 1.0)
			and elf.global_position.length() < 0.01, "%s, at %s" % [elf.whack().ring().scale, elf.global_position])
	Input.action_release("p1_use")
	await wait_seconds(elf.whack_cooldown)
	_stand()
	await _press("p1_use", false)
	check("%s: nor does one while it recharges" % what, not _working() and pest.health() == HEALTH - 1
			and not elf.whack().is_ready())
	Input.action_release("p1_use")
	pest.free()
	await wait_frames(2)
	_stand()
	await _press("p1_use", false)
	check("%s: with the beetle gone one does, still recharging" % what, _working() and not elf.whack().is_ready())
	Input.action_release("p1_use")
	place.free()


## Neither a swing at nothing nor a throw that hurts the beetle starts it.
func _miss_and_throw() -> void:
	await _setup()
	pest.position = Vector3(0, 0, -(elf.whack_range + 0.5))
	await _press()
	check("a miss doesn't start it", elf.whack().is_ready() and not elf.whack().ring().visible
			and elf.global_position.length() > elf.whack_hop * 0.2, "moved %s" % elf.global_position)
	await wait_seconds(elf.whack_cooldown)
	_stand()
	elf._pick_up((load(PACKAGE_SCENE) as PackedScene).instantiate() as Package)
	await _press()
	var hurt := await until(func() -> bool: return pest.health() < HEALTH, 2.0)
	check("nor does a throw that hurts the beetle", hurt and elf.whack().is_ready()
			and not elf.whack().ring().visible, "health %d" % pest.health())


## A chop doesn't start it, and a tree can be chopped while it fills.
func _tree() -> void:
	await _setup()
	var tree := add_scene(TREE_SCENE, Vector3(0, 0, -1.2), world) as ChoppableTree
	tree.hits_per_log = 1
	pest.position = Vector3(20, 0, 0)
	await wait_frames(2)
	await _press()
	check("a chop doesn't start it", _logs() == 1 and elf.whack().is_ready() and not elf.whack().ring().visible,
			"%d logs" % _logs())
	await wait_seconds(elf.whack_cooldown)
	_stand()
	pest.position = AHEAD
	await _press()
	check("setup: a whack starts it", pest.health() == HEALTH - 1 and not elf.whack().is_ready())
	pest.position = Vector3(20, 0, 0)
	await wait_seconds(elf.whack_cooldown)
	_stand()
	await _press()
	check("a tree can be chopped while it fills", _logs() == 2 and not elf.whack().is_ready(), "%d logs" % _logs())
	tree.free()


## Stopping the raider starts it too.
func _raider() -> void:
	await _setup()
	pest.position = Vector3(20, 0, 0)
	var thief := add_scene(THIEF_SCENE, Vector3.ZERO, world) as Thief
	thief.start(AHEAD, AHEAD + Vector3.FORWARD, Rect2(-1, -4, 2, 2))
	thief.set_physics_process(false)
	thief.global_position = AHEAD
	await wait_frames(2)
	check("setup: the raider is up", thief.is_active() and elf.whack_target() == thief)
	await _press()
	check("stopping the raider starts it", thief.state() == Thief.State.DOWN and not elf.whack().is_ready()
			and elf.whack().ring().visible)
	thief.free()


## Being knocked out clears it, and the ring with it.
func _knocked_out() -> void:
	await _setup()
	await _press()
	check("setup: it's filling", not elf.whack().is_ready() and elf.whack().ring().visible)
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.BACK)
	check("knocked out, it's cleared and the ring is gone", elf.hearts().is_knocked_out()
			and elf.whack().is_ready() and not elf.whack().ring().visible)
	await wait_frames(3)
	check("and it stays gone", not elf.whack().ring().visible)


## A new elf at the origin facing -Z, and a new beetle at AHEAD that takes HEALTH
## hits and never moves.
func _setup() -> void:
	for node: Variant in [elf, elf2, pest]:
		if is_instance_valid(node):
			node.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	elf = add_scene(ELF_SCENE, Vector3.ZERO, world) as Elf
	pest = add_scene(PEST_SCENE, AHEAD, world) as Pest
	pest.max_health = HEALTH
	pest.staggers = false
	pest.start(PackedVector3Array(), PackedVector3Array(), true)
	pest.set_physics_process(false)
	pest.global_position = AHEAD
	await wait_frames(2)


## Puts the elf back at the origin, facing -Z, out of any hop.
func _stand() -> void:
	elf._stop_moving()
	elf.global_position = Vector3.ZERO
	elf.rotation.y = 0.0


func _press(action := "p1_use", release := true) -> void:
	Input.action_press(action)
	await wait_frames(2)
	if release:
		Input.action_release(action)
		await wait_frames(1)


## True while the elf harvests or works at a table or a box.
func _working() -> bool:
	return elf.gather().harvest_bin() != null or elf.pack().target() != null


## Logs lying about.
func _logs() -> int:
	return get_nodes_in_group(&"packages").filter(
			func(node: Node) -> bool: return (node as Package).is_item()).size()

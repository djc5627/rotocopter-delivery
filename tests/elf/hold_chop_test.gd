extends GameTest
## Holding Use at a tree goes on chopping it (ElfChop; the beat itself: chop_beat_test.gd): one
## hold gives a log and, held on, takes the tree down to a stump, a whack each time the dial goes
## round, from off to one side too. A stump that grows back isn't chopped by the same hold. The
## hold ends, and a new press is needed, when Use isn't held as the dial ends, a beetle, moth or raider comes into whack reach
## (even between two whacks; it's never whacked by the hold), the elf picks something up, is
## hit or is knocked out, or the tree is out of reach. A hold that began on nothing or on a
## beetle never starts chopping, and one begun at the tree within the cooldown does. Builds
## its own world, with a fresh elf and tree for each part. Use is held with touch_use,
## walking is done with keys.

const TREE_SCENE := "res://world/props/tree/choppable_tree.tscn"
const ELF_SCENE := "res://entities/elf/elf.tscn"
const LOG := "res://data/items/log.tres"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const HAZARDS := {
	"beetle": "res://entities/hazards/pest/pest.tscn",
	"moth": "res://entities/hazards/moth/small_moth.tscn",
	"raider": "res://entities/hazards/thief/thief.tscn",
}
## Where the elf stands to chop a tree at the origin, facing it (-Z).
const STAND := Vector3(0, 0, 1.1)
## Too far to chop from, still facing it.
const AWAY := Vector3(0, 0, 3.0)

var world: Node3D
var elf: Elf
var tree: ChoppableTree


func run() -> void:
	await _one_log()
	await _to_a_stump()
	await _let_go()
	for hazard: String in HAZARDS:
		await _hazard_comes(hazard)
	await _beetle_passes()
	await _began_on_nothing()
	await _began_on_a_beetle()
	await _within_the_cooldown()
	await _picks_up()
	await _is_hit()
	await _knocked_out()
	await _out_of_reach()
	world.free()


func _one_log() -> void:
	await _build()
	elf.touch_use = true
	await wait_frames(2)
	check("the first whack is on the press", tree.hits() == 1, "%d hits" % tree.hits())
	var needs := (tree.hits_per_log - 1) * elf.chop().dial_time() + 0.2
	await wait_seconds(needs)
	check("holding for %.1f s gives one log" % needs, _logs() == 1, "%d logs, %d hits" % [_logs(), tree.hits()])
	check("with one press", elf.use_presses == 1, "%d presses" % elf.use_presses)


## From beside the way it faces, where a hop ahead each whack would take it past the trunk.
func _to_a_stump() -> void:
	for degrees: float in [0.0, 50.0]:
		await _build()
		elf.rotation.y = deg_to_rad(degrees)
		# Not grown back until the hold has been seen to stop at the stump.
		tree.regrow_time = 1.0
		await wait_frames(2)
		var whacks := tree.hits_per_log * tree.logs_per_tree
		elf.touch_use = true
		var frames := 0
		while tree.is_choppable() and frames < (whacks * elf.chop().dial_time() + 2.0) * FPS:
			await physics_frame
			frames += 1
		var took := float(frames) / FPS
		check("facing %d degrees off, one hold makes it a stump" % degrees, not tree.is_choppable()
				and _logs() == tree.logs_per_tree and elf.use_presses == 1, "%d logs" % _logs())
		# Each comes on the first frame after its dial, so up to a frame late.
		var least := (whacks - 1) * elf.chop().dial_time()
		check("a whack every dial", took > least - 0.05 and took < least + float(whacks) / FPS + 0.05,
				"%.2f s, for %.2f" % [took, least])
		var back := await until(tree.is_choppable, tree.regrow_time + 0.5)
		await wait_seconds(elf.chop().dial_time() * 1.5)
		check("grown back, the same hold leaves it alone", back and elf.use_target() == tree
				and tree.hits() == 0, "%d hits" % tree.hits())
		await _press_again("and a new press chops it")


func _let_go() -> void:
	await _build()
	await _hold_one_whack()
	elf.touch_use = false
	await _nothing_more("letting go stops it")
	await _press_again("and a new press goes on")


## An enemy that comes into whack reach mid-hold stops it and isn't hit, and the hold
## doesn't go on once it's gone.
func _hazard_comes(kind: String) -> void:
	await _build()
	await _hold_one_whack()
	var hazard := await _add_hazard(kind)
	var health := (hazard as Pest).health() if hazard is Pest else 0
	check("setup: a whack would be for the %s" % kind, elf.whack_target() == hazard, "%s" % elf.whack_target())
	await _nothing_more("a %s in reach stops the chopping" % kind)
	var hurt := not hazard.is_active() or (hazard is Pest and (hazard as Pest).health() < health)
	check("and the hold doesn't hit the %s" % kind, not hurt and elf.whack().is_ready())
	hazard.free()
	await _nothing_more("with the %s gone the hold doesn't go on" % kind)
	await _press_again("a new press does, after the %s" % kind)


## In reach for a few frames only, between two whacks.
func _beetle_passes() -> void:
	await _build()
	await _hold_one_whack()
	var pest := await _add_hazard("beetle")
	pest.free()
	check("setup: it came and went between two whacks", elf._whack_cooldown_left > 0.0)
	await _nothing_more("a beetle passing between two whacks stops it")


func _began_on_nothing() -> void:
	await _build()
	elf.global_position = AWAY
	await wait_frames(2)
	check("setup: nothing in reach", elf.use_target() == null)
	elf.touch_use = true
	_key(KEY_W, true)
	var there := await until(func() -> bool: return elf.use_target() == tree, 3.0)
	await wait_seconds(elf.whack_cooldown * 2.0)
	_key(KEY_W, false)
	check("a hold that began on nothing doesn't chop the tree it walks up to", there
			and elf.use_target() == tree and tree.hits() == 0, "%d hits" % tree.hits())
	await _press_again("a new press there does")


func _began_on_a_beetle() -> void:
	await _build()
	var pest := await _add_hazard("beetle") as Pest
	var health := pest.health()
	elf.touch_use = true
	await wait_frames(2)
	check("setup: the press whacked the beetle", pest.health() == health - 1, "%d of %d" % [pest.health(), health])
	pest.free()
	await wait_seconds(elf.whack_cooldown * 2.0)
	check("a hold that began on a beetle doesn't go on to the tree", elf.use_target() == tree
			and tree.hits() == 0, "%d hits" % tree.hits())


## A first press at the tree too soon after a swing: held, it chops as soon as that's over, and
## there's no dial before that. Let go, it doesn't.
func _within_the_cooldown() -> void:
	for held: bool in [true, false]:
		await _build()
		elf.global_position = AWAY
		elf.touch_use = true
		await wait_frames(2)
		elf.touch_use = false
		_stand()
		await wait_frames(2)
		elf.touch_use = true
		await wait_frames(2)
		check("a first press within whack_cooldown of a swing doesn't chop yet", tree.hits() == 0
				and elf._whack_cooldown_left > 0.0 and elf.chop().tree() == null, "%d hits" % tree.hits())
		elf.touch_use = held
		await wait_seconds(elf.whack_cooldown)
		check("held on, it does once that's over" if held else "let go, it never does",
				tree.hits() == int(held) and elf.chop().tree() == (tree if held else null), "%d hits" % tree.hits())


func _picks_up() -> void:
	await _build()
	var item := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	item.item = load(LOG)
	item.packed = false
	item.lifetime = 0.0
	item.position = STAND + Vector3(0.7, 0.2, 0)
	world.add_child(item)
	item.release()
	await wait_seconds(0.5)
	await _hold_one_whack()
	elf.touch_grab = true
	await wait_frames(2)
	elf.touch_grab = false
	check("setup: it picked the log up", elf.carried_package() == item, "%s" % elf.carried_package())
	item.free()
	await _nothing_more("picking something up stops it, with empty hands again too")
	await _press_again("a new press goes on after that")


func _is_hit() -> void:
	await _build()
	await _hold_one_whack()
	# Pushed at the trunk, so the tree stays in reach.
	elf.hearts().hit(1, Vector3.FORWARD)
	await wait_frames(2)
	check("setup: hit, but still up", elf.hearts().count() == elf.hearts().max_hearts - 1
			and not elf.hearts().is_knocked_out())
	await _nothing_more("a hit stops it")


func _knocked_out() -> void:
	await _build()
	elf.hearts().respawn_time = elf.hearts().lie_time + 0.3
	await _hold_one_whack()
	elf.hearts().hit(elf.hearts().max_hearts, Vector3.FORWARD)
	check("setup: knocked out", elf.hearts().is_knocked_out())
	var up := await until(func() -> bool: return not elf.hearts().is_knocked_out(), 5.0)
	_stand()
	check("setup: it came back", up)
	await _nothing_more("back on its feet, the same hold doesn't go on")
	await _press_again("a new press does then")


func _out_of_reach() -> void:
	await _build()
	await _hold_one_whack()
	elf.global_position = Vector3(0, 0, elf.chop_range + 0.2)
	await wait_frames(3)
	check("setup: just out of reach, facing it", elf.use_target() == null)
	_stand()
	await _nothing_more("a tree that was out of reach needs a new press")
	await _press_again("which chops it")


## A fresh world: a tree at the origin and an elf at STAND facing it.
func _build() -> void:
	if world:
		world.free()
	world = make_world()
	tree = add_scene(TREE_SCENE, Vector3.ZERO, world) as ChoppableTree
	elf = add_scene(ELF_SCENE, STAND, world) as Elf
	await wait_frames(3)


func _stand() -> void:
	elf.global_position = STAND
	elf.velocity = Vector3.ZERO
	elf.rotation.y = 0.0


## Starts a hold and leaves it just after its first whack.
func _hold_one_whack() -> void:
	elf.touch_use = true
	await wait_frames(4)
	check("setup: the hold has whacked once", tree.hits() == 1, "%d hits" % tree.hits())


## Checks no whack comes in the time the next would, with the hits as they were.
func _nothing_more(label: String) -> void:
	var before := tree.hits()
	await wait_seconds(elf.chop().dial_time() * 1.5)
	var target := elf.use_target()
	check(label, tree.hits() == before and _logs() == 0 and (target == tree or target is Hazard),
			"%d hits, then %d, at %s" % [before, tree.hits(), target])


## Lets go and presses again: that chops, so the elf could have all along.
func _press_again(label: String) -> void:
	var before := tree.hits()
	elf.touch_use = false
	await wait_frames(2)
	elf.touch_use = true
	await wait_frames(2)
	check(label, tree.hits() == before + 1, "%d hits, then %d" % [before, tree.hits()])
	elf.touch_use = false


## An enemy standing still in whack reach, beyond the tree's near side.
func _add_hazard(kind: String) -> Hazard:
	var hazard := add_scene(HAZARDS[kind], STAND + Vector3(-0.8, 0, -1.2), world) as Hazard
	hazard.set_physics_process(false)
	if hazard is Pest:
		(hazard as Pest).start(PackedVector3Array([hazard.position]), PackedVector3Array())
	elif hazard is Thief:
		(hazard as Thief).start(hazard.position, hazard.position + Vector3.LEFT, Rect2())
	await wait_frames(3)
	return hazard


## The loose logs lying about.
func _logs() -> int:
	return get_nodes_in_group(&"packages").filter(func(node: Node) -> bool:
			return node is Package and (node as Package).item == load(LOG)).size()


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)

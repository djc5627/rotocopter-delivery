extends GameTest
## Fighting the guard with real keys and presses. An elf that just mashes Use, and
## keeps after it, is hit before it falls (most of its swings come before its
## recharge, ElfWhack, is full); one that walks sideways through each wind-up and lunge, and
## whacks only while it rests, beats it with every heart left. It falls after max_health
## hits and drops one lamp.
##
## A bare world (no camera, so "up" is -Z). Its beat is along X through the origin.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const GUARD_SCENE := "res://entities/hazards/pest/guard.tscn"
const LAMP: DeliveryItem = preload("res://data/items/lamp.tres")
## How near the elf walks to whack it, inside whack_range (m).
const CLOSE := 1.2
## Half the length of its beat (m).
const HALF_BEAT := 1.5
const KEYS: Dictionary[Key, Vector3] = {
	KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT,
}
## Give up on a fight after this long (s).
const TIMEOUT := 60.0

var world: Node3D
var elf: Elf
var guard: Pest
## Health left at each hit that counted, and the state the guard was in.
var hurts: Array[int] = []
var hurt_in: Array[Pest.State] = []
## Presses of Use made with the guard in whack reach.
var swings := 0
var knocks := 0
var lunges := 0
## Frames since the fight began, until Use may be pressed again, and until it's
## let go.
var frames := 0
var wait_left := 0
var held_left := 0


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _masher()
	await _careful()


func _masher() -> void:
	# Its first press counts, and it takes four swings to hop into the guard.
	await _setup(1.4)
	var hit_at := -1.0
	var left_then := 0
	while guard.is_active() and not elf.hearts().is_knocked_out() and frames < TIMEOUT * FPS:
		_go(_to_guard() if _to_guard().length() > CLOSE or elf.whack_target() == null else Vector3.ZERO)
		_mash()
		await _step()
		if hit_at < 0.0 and _lost() > 0:
			hit_at = frames / float(FPS)
			left_then = guard.health()
	_go(Vector3.ZERO)
	check("mashing Use, the elf is hit before the guard falls", hit_at > 0.0 and left_then > 0,
			"first hit after %.1f s with the guard on %d; over after %.1f s, guard on %d, %d hearts lost" % [
			hit_at, left_then, frames / float(FPS), guard.health(), _lost()])
	check("and most of its swings at the guard do nothing", hurts.size() > 0 and swings > hurts.size() * 2,
			"%d swings, %d hits" % [swings, hurts.size()])


func _careful() -> void:
	await _setup(HALF_BEAT)
	var sideways := Vector3.ZERO
	while guard.is_active() and frames < TIMEOUT * FPS:
		var to := _to_guard()
		match guard.state():
			Pest.State.WINDING_UP, Pest.State.LUNGING:
				if sideways == Vector3.ZERO:
					# Straight on from here, on the side its post is, to stay inside its leash.
					sideways = to.normalized().cross(Vector3.UP)
					if sideways.dot(elf.global_position) > 0.0:
						sideways = -sideways
				_go(sideways)
			Pest.State.RECOVERING:
				sideways = Vector3.ZERO
				_go(to if to.length() > CLOSE or elf.whack_target() == null else Vector3.ZERO)
				if elf.whack_target() == guard:
					_mash()
			Pest.State.PATROLLING:
				# Back in front of it, to be seen.
				var front := guard.global_position - guard.global_basis.z * 1.6 - elf.global_position
				_go(flat(front) if front.length() > 0.3 else Vector3.ZERO)
			_:
				_go(Vector3.ZERO)
		await _step()
	_go(Vector3.ZERO)
	check("whacking only while it rests beats it", guard.state() == Pest.State.DOWN and knocks == 1,
			"%.1f s, state %d, health %d" % [frames / float(FPS), guard.state(), guard.health()])
	check("with every heart left", _lost() == 0, "%d lost to %d lunges" % [_lost(), lunges])
	check("setup: it lunged, and was only hit while resting", lunges >= 2
			and hurt_in.all(func(state: Pest.State) -> bool: return state == Pest.State.RECOVERING),
			"%d lunges, hit in %s" % [lunges, hurt_in])
	var countdown := range(guard.max_health - 1, -1, -1)
	check("it falls after max_health hits that count", hurts == Array(countdown, TYPE_INT, &"", null), "%s" % [hurts])
	await wait_seconds(guard.fall_time + Pest.FLEE_DELAY + 0.1)
	var lamps := get_nodes_in_group(&"packages").filter(
			func(node: Node) -> bool: return (node as Package).is_item() and (node as Package).item == LAMP)
	check("and drops one lamp and flees", lamps.size() == 1 and guard.state() == Pest.State.LEAVING,
			"%d lamps, state %d" % [lamps.size(), guard.state()])


## A new guard at the west end of its beat, and a new elf [param gap] m in front of
## it.
func _setup(gap: float) -> void:
	for node: Node in [elf, guard]:
		if is_instance_valid(node):
			node.free()
	for node in get_nodes_in_group(&"packages"):
		node.free()
	hurts.clear()
	hurt_in.clear()
	swings = 0
	knocks = 0
	lunges = 0
	frames = 0
	wait_left = 0
	# Not still down from the last fight.
	Input.action_release("p1_use")
	elf = add_scene(ELF_SCENE, Vector3.RIGHT * (gap - HALF_BEAT), world) as Elf
	elf.rotation.y = PI * 0.5
	guard = add_scene(GUARD_SCENE, Vector3.ZERO, world) as Pest
	guard.drop_item = LAMP
	guard.leash_range = 0.0
	guard.hurt.connect(func(left: int) -> void:
		hurts.append(left)
		hurt_in.append(guard.state()))
	guard.knocked_down.connect(func(_at: Vector3, _by_throw: bool) -> void: knocks += 1)
	guard.start(PackedVector3Array([Vector3.LEFT * HALF_BEAT, Vector3.RIGHT * HALF_BEAT]),
			PackedVector3Array([Vector3.FORWARD * 25.0]), true)
	await wait_frames(2)


## One frame of the fight.
func _step() -> void:
	var before := guard.state()
	await physics_frame
	frames += 1
	wait_left -= 1
	held_left -= 1
	if held_left == 0:
		Input.action_release("p1_use")
	if guard.state() == Pest.State.LUNGING and before != Pest.State.LUNGING:
		lunges += 1


## Presses Use as fast as whack_cooldown lets it swing.
func _mash() -> void:
	if wait_left > 0:
		return
	# A press takes a frame to land, so a frame less now and then falls just short.
	wait_left = ceili(elf.whack_cooldown * FPS) + 2
	held_left = 3
	swings += int(elf.whack_target() == guard)
	Input.action_press("p1_use")


## Walks along [param direction] with the nearest of the eight ways the keys give,
## or stands with zero.
func _go(direction: Vector3) -> void:
	var way := direction.normalized()
	for code: Key in KEYS:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = way.dot(KEYS[code]) > 0.38
		Input.parse_input_event(event)


func _to_guard() -> Vector3:
	return flat(guard.global_position - elf.global_position)


func _lost() -> int:
	return elf.hearts().max_hearts - elf.hearts().count()

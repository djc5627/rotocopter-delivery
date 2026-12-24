extends GameTest
## Fighting the guard, the beetle one and the big moth, with real keys and presses, its leash included. An elf that just
## mashes Use, on the spot or keeping after it, is knocked out before it falls; one
## that walks sideways through each wind-up and lunge, and whacks only while it
## rests, beats it with every heart left. It falls after max_health hits and drops
## nothing.
##
## A bare world (no camera, so "up" is -Z). Its beat is along X through the origin.

const ELF_SCENE := "res://entities/elf/elf.tscn"
const GUARDS := ["res://entities/hazards/pest/guard.tscn", "res://entities/hazards/moth/big_moth.tscn"]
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
## Which guard it's fighting, and what its checks start with.
var guard_scene := ""
var tag := ""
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
	for scene: String in GUARDS:
		guard_scene = scene
		tag = "%s: " % scene.get_file().get_basename()
		for walks: bool in [true, false]:
			await _masher(walks)
		await _careful()


func _masher(walks: bool) -> void:
	await _setup(1.4)
	while guard.is_active() and not elf.hearts().is_knocked_out() and frames < TIMEOUT * FPS:
		if walks:
			_go(_to_guard() if _to_guard().length() > CLOSE or elf.whack_target() == null else Vector3.ZERO)
		_mash()
		await _step()
	_go(Vector3.ZERO)
	var what := "walking after it" if walks else "on the spot"
	check(tag + "mashing Use %s, the elf is knocked out before the guard falls" % what, elf.hearts().is_knocked_out()
			and guard.is_active() and guard.health() > 0, "%.1f s, guard on %d of %d, %d hearts lost to %d lunges" % [
			frames / float(FPS), guard.health(), guard.max_health, _lost(), lunges])
	check(tag + "and most of its swings at the guard do nothing (%s)" % what, hurts.size() > 0 and swings > hurts.size() * 2,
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
				# Back in its sight, on its post's side, so inside its leash.
				var beside := guard.global_position - guard.global_position.limit_length(1.6) - elf.global_position
				_go(flat(beside) if beside.length() > 0.3 else Vector3.ZERO)
			_:
				_go(Vector3.ZERO)
		await _step()
	_go(Vector3.ZERO)
	check(tag + "whacking only while it rests beats it", guard.state() == Pest.State.DOWN and knocks == 1,
			"%.1f s, %d hits, state %d, health %d" % [frames / float(FPS), hurts.size(), guard.state(), guard.health()])
	check(tag + "with every heart left", _lost() == 0, "%d lost to %d lunges" % [_lost(), lunges])
	check(tag + "setup: it lunged, and was only hit while resting", lunges >= 2
			and hurt_in.all(func(state: Pest.State) -> bool: return state == Pest.State.RECOVERING),
			"%d lunges, hit in %s" % [lunges, hurt_in])
	var countdown := range(guard.max_health - 1, -1, -1)
	check(tag + "it falls after max_health hits that count", hurts == Array(countdown, TYPE_INT, &"", null), "%s" % [hurts])
	await wait_seconds(guard.fall_time + Pest.BURST_DELAY + 0.1)
	check(tag + "and is gone, dropping nothing", get_nodes_in_group(&"packages").is_empty() and not is_instance_valid(guard),
			"%d packages" % get_nodes_in_group(&"packages").size())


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
	guard = add_scene(guard_scene, Vector3.ZERO, world) as Pest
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

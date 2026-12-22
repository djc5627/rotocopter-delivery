extends GameTest
## Fighting a beetle with real keys and presses. An elf that just mashes Use loses a
## heart or more, whether it stands still or keeps walking at the beetle; one that hits,
## then walks sideways out of each lunge, beats it with every heart left.
##
## It can't be stunlocked: after a hit that staggers it, it's winding up again before
## that elf's next hit counts. The elves here that chase it press on the very frame
## their recharge is full, stopping close to it, running right into it or waiting where
## they stand, in the open or with a safe zone behind it, where the shove is short.
##
## A bare world (no camera, so "up" is -Z).

const ELF_SCENE := "res://entities/elf/elf.tscn"
const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
## How near a chasing elf stops, inside whack_range (m).
const CLOSE := 1.2
const KEYS: Dictionary[Key, Vector3] = {
	KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT,
}
## Give up on a fight after this long (s).
const TIMEOUT := 20.0
## States a hit doesn't stagger it in.
const COMMITTED: Array[Pest.State] = [Pest.State.WINDING_UP, Pest.State.LUNGING]

var world: Node3D
var elf: Elf
var pest: Pest
## The state it was in at each hit that counted.
var hurt_in: Array[Pest.State] = []
var lunges := 0
## Frames from each hit that staggered it until it wound up.
var windups: Array[int] = []
## Hits that counted before it had wound up again after one that staggered it.
var stunlocks := 0
var frames := 0
## The frame of the last hit that staggered it, until it winds up (-1).
var _staggered_at := -1
var _wait_left := 0
var _held_left := 0


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _stands()
	await _walks_at_it()
	for near: float in [CLOSE, 0.0, INF]:
		for pinned: bool in [false, true]:
			await _chases(near, pinned)
	await _careful()


func _stands() -> void:
	await _setup(3.0)
	while _on():
		_mash()
		await _step()
	check("mashing Use on the spot costs a heart or more", _over() and _lost() >= 1, _result())


func _walks_at_it() -> void:
	await _setup(3.0)
	while _on():
		_go(_to_pest())
		_mash()
		await _step()
	check("mashing Use and walking at it does too", _over() and _lost() >= 1, _result())
	_no_stunlock("walking at it")


## An elf that keeps after it, to [param near] m from it, and presses as soon as its
## recharge is full. [param pinned]: a safe zone starts 0.2 m behind where the
## beetle can go.
func _chases(near: float, pinned: bool) -> void:
	var what := "%s, %s" % [{CLOSE: "stopping close", 0.0: "running right in", INF: "waiting"}[near],
			"pinned" if pinned else "in the open"]
	await _setup(1.9, pinned)
	while _on():
		_go(_to_pest() if _to_pest().length() > near else Vector3.ZERO)
		_whack_when_ready()
		await _step()
	check("hitting it as soon as the ring is full costs a heart or more (%s)" % what, _over() and _lost() >= 1, _result())
	_no_stunlock(what)


func _careful() -> void:
	await _setup(3.0)
	var sideways := Vector3.ZERO
	while _on():
		if COMMITTED.has(pest.state()):
			if sideways == Vector3.ZERO:
				sideways = _to_pest().cross(Vector3.UP)
			_go(sideways)
		else:
			sideways = Vector3.ZERO
			# After it when it's stopped, and waiting for it when it comes.
			var comes := pest.state() == Pest.State.CHASING or not elf.whack().is_ready()
			_go(Vector3.ZERO if comes or _to_pest().length() < CLOSE else _to_pest())
			_whack_when_ready()
		await _step()
	check("hitting it, then sidestepping each lunge, beats it", pest.state() == Pest.State.DOWN, _result())
	check("with every heart left", _lost() == 0, _result())
	check("setup: it did lunge, and wasn't hit then", lunges >= 1
			and hurt_in.all(func(state: Pest.State) -> bool: return not COMMITTED.has(state)), _result())


func _no_stunlock(what: String) -> void:
	var slowest: int = windups.max() if not windups.is_empty() else -1
	check("it winds up before that elf's next hit counts (%s)" % what, stunlocks == 0 and not windups.is_empty()
			and slowest < elf.whack().recharge_time * FPS,
			"%d stunlocked, winding up %s frames after a hit" % [stunlocks, windups])


## A new beetle at the origin and a new elf [param gap] m west of it, facing each
## other. [param pinned]: with a safe zone just east of the beetle.
func _setup(gap: float, pinned := false) -> void:
	_go(Vector3.ZERO)
	Input.action_release("p1_use")
	for node in world.get_children():
		if node.name != "Floor":
			node.free()
	hurt_in.clear()
	windups.clear()
	lunges = 0
	stunlocks = 0
	frames = 0
	_staggered_at = -1
	_wait_left = 0
	elf = add_scene(ELF_SCENE, Vector3.LEFT * gap, world) as Elf
	elf.rotation.y = -PI * 0.5
	pest = add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	if pinned:
		var zone := SafeZone.new()
		zone.size = Vector2(6, 40)
		zone.center = Vector2.ZERO
		zone.position = Vector3.RIGHT * (3.0 + pest.safe_margin + 0.2)
		world.add_child(zone)
	pest.hurt.connect(_on_hurt)
	pest.start(PackedVector3Array([Vector3.ZERO]), PackedVector3Array(), true)
	pest.global_rotation.y = PI * 0.5
	await wait_frames(2)


## Still going: neither is beaten, and there's time left.
func _on() -> bool:
	return not _over() and frames < TIMEOUT * FPS


func _over() -> bool:
	return not pest.is_active() or elf.hearts().is_knocked_out()


func _on_hurt(_left: int) -> void:
	hurt_in.append(pest.state())
	stunlocks += int(_staggered_at >= 0)
	_staggered_at = -1 if COMMITTED.has(pest.state()) else frames


## One frame of the fight.
func _step() -> void:
	var before := pest.state()
	await physics_frame
	frames += 1
	_wait_left -= 1
	_held_left -= 1
	if _held_left == 0:
		Input.action_release("p1_use")
	lunges += int(pest.state() == Pest.State.LUNGING and before != Pest.State.LUNGING)
	if pest.state() == Pest.State.WINDING_UP and _staggered_at >= 0:
		windups.append(frames - _staggered_at)
		_staggered_at = -1


## Presses Use as fast as whack_cooldown lets it swing.
func _mash() -> void:
	if _wait_left > 0:
		return
	# A press takes a frame to land, so a frame less now and then falls just short.
	_wait_left = ceili(elf.whack_cooldown * FPS) + 2
	_held_left = 3
	Input.action_press("p1_use")


## Presses Use only when it would hurt the beetle.
func _whack_when_ready() -> void:
	if elf.whack().is_ready() and elf.whack_target() == pest:
		_mash()


## Walks along [param direction] with the nearest of the eight ways the keys give,
## or stands with zero.
func _go(direction: Vector3) -> void:
	var way := direction.normalized()
	for code: Key in KEYS:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = way.dot(KEYS[code]) > 0.38
		Input.parse_input_event(event)


func _to_pest() -> Vector3:
	return flat(pest.global_position - elf.global_position)


func _lost() -> int:
	return elf.hearts().max_hearts - elf.hearts().count()


func _result() -> String:
	return "%d hearts lost to %d lunges, %.1f s, %d of %d hits, in %s" % [_lost(), lunges, frames / float(FPS),
			hurt_in.size(), pest.max_health, hurt_in.map(func(state: Pest.State) -> String: return Pest.State.find_key(state))]

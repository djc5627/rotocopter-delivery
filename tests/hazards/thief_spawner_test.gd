extends GameTest
## The thief spawner sends board thieves one at a time: the first is due
## first_delay after it starts, each next one interval after the last is gone
## (or freed), and only while there's something to steal; each comes warn_time
## after it was due, once a warning has shown at its gate. enabled off sends
## none, and the same spawn_seed picks the same ways in. Ways in are picked
## away from the elves: never one whose gate an elf stands on, and the
## farthest when every gate has an elf near it. Each part builds its own small
## world: a floor and loose packages, with the spawner away from the origin so
## its local edges, gates and steal_area must be turned into world ones.

const PACKAGE_SCENE := "res://entities/package/package.tscn"
const THIEF_SCENE := "res://entities/hazards/board_thief/board_thief.tscn"
const SPAWNER_AT := Vector3(0, 0, 30)
const EDGES := [Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]
const GATES := [Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]
const AREA := Rect2(-3, -3, 6, 6)

var world: Node3D
var spawner: ThiefSpawner
## The scene's loose_delay, read once.
var loose_delay := 0.0


func run() -> void:
	var probe := (load(THIEF_SCENE) as PackedScene).instantiate() as BoardThief
	loose_delay = probe.loose_delay
	probe.free()
	await _timings()
	await _nothing_to_steal()
	await _disabled()
	await _same_seed()
	await _away_from_elf()
	await _farthest()
	await _warning()


func _timings() -> void:
	await _build_world()
	for x in [-0.5, 0.0, 0.5]:
		_add_loose(SPAWNER_AT + Vector3(x, 0.3, 0.5))
	await wait_seconds(loose_delay + 0.1)
	_add_spawner(4321, 1.0, 1.5)
	# Where the first one starts, before it walks.
	var came_at := []
	spawner.thief_came.connect(func(t: BoardThief) -> void: came_at.append(_way_of(t)))
	await wait_seconds(spawner.first_delay + spawner.warn_time - 0.1)
	check("none before first_delay + warn_time", spawner.current_thief() == null and _thieves() == 0,
			"%d thieves" % _thieves())
	await wait_seconds(0.2)
	var thief := spawner.current_thief()
	check("one just after first_delay + warn_time", thief != null and _thieves() == 1, "%d thieves" % _thieves())
	if thief == null:
		return
	check("a child of the spawner, started at one of its edges (in world space)",
			thief.get_parent() == spawner and came_at.size() == 1 and came_at[0] >= 0, "ways %s" % [came_at])

	# Let it steal and get away; there are packages left for the next.
	var gone_frame := [-1]
	thief.gone.connect(func() -> void: gone_frame[0] = Engine.get_process_frames())
	var most := 0
	var lived := 0
	for i in 20 * FPS:
		if gone_frame[0] >= 0:
			break
		most = maxi(most, _thieves())
		lived += 1
		await wait_frames(1)
	check("it steals and is gone", gone_frame[0] >= 0 and not is_instance_valid(thief))
	check("never two at once, for longer than interval", most == 1 and lived > spawner.interval * FPS,
			"at most %d, over %.1f s" % [most, float(lived) / FPS])
	var next := await _until_thief(10.0)
	var gap := float(Engine.get_process_frames() - gone_frame[0]) / FPS
	check("the next comes interval + warn_time after gone",
			next != null and absf(gap - spawner.interval - spawner.warn_time) < 3.0 / FPS,
			"%.3f s, interval %.2f s, warn_time %.2f s" % [gap, spawner.interval, spawner.warn_time])
	if next == null:
		return

	# Freed without sending gone: the next still comes interval later.
	next.free()
	var freed_at := Engine.get_process_frames()
	var third := await _until_thief(10.0)
	gap = float(Engine.get_process_frames() - freed_at) / FPS
	check("one freed without gone counts as gone",
			third != null and absf(gap - spawner.interval - spawner.warn_time) < 3.0 / FPS,
			"%.3f s, interval %.2f s, warn_time %.2f s" % [gap, spawner.interval, spawner.warn_time])


func _nothing_to_steal() -> void:
	await _build_world()
	_add_spawner(4321, 0.5, 1.0)
	await wait_seconds(spawner.first_delay + 1.5)
	check("with nothing to steal, none comes", spawner.current_thief() == null and _thieves() == 0,
			"%d thieves" % _thieves())
	# Loose just outside the area: still nothing to steal.
	_add_loose(SPAWNER_AT + Vector3(AREA.end.x + 1.0, 0.3, 0))
	await wait_seconds(loose_delay + 0.5)
	check("nor with a package outside steal_area", _thieves() == 0, "%d thieves" % _thieves())
	_add_loose(SPAWNER_AT + Vector3(0, 0.3, 1))
	await wait_seconds(loose_delay * 0.5)
	check("nor with one loose for less than loose_delay", _thieves() == 0, "%d thieves" % _thieves())
	await wait_seconds(loose_delay * 0.5 + spawner.warn_time + 0.1)
	check("one comes once there's something to steal", spawner.current_thief() != null and _thieves() == 1,
			"%d thieves" % _thieves())


func _disabled() -> void:
	await _build_world()
	_add_loose(SPAWNER_AT + Vector3(0, 0.3, 1))
	await wait_seconds(loose_delay + 0.1)
	_add_spawner(4321, 0.5, 1.0, false)
	await wait_seconds(spawner.first_delay + 1.5)
	check("enabled off sends none", spawner.current_thief() == null and _thieves() == 0,
			"%d thieves" % _thieves())
	spawner.enabled = true
	await wait_seconds(spawner.first_delay + spawner.warn_time + 0.1)
	check("turned on, one comes", spawner.current_thief() != null and _thieves() == 1,
			"%d thieves" % _thieves())


func _same_seed() -> void:
	var first := await _ways_in(777, 6)
	var again := await _ways_in(777, 6)
	var other := await _ways_in(778, 6)
	var used := {}
	for way: int in first:
		used[way] = true
	check("the same seed picks the same ways in", first.size() == 6 and first == again,
			"%s and %s" % [first, again])
	check("more than one way in is used", used.size() > 1 and not used.has(-1), "%s" % [first])
	check("another seed picks other ways in", other.size() == 6 and other != first, "%s and %s" % [first, other])


func _away_from_elf() -> void:
	# An elf on gate 0; with a smaller safe_distance the other three are safe.
	var ways := await _ways_in(4321, 20, [GATES[0]], 2.5)
	var used := {}
	for way: int in ways:
		used[way] = true
	check("an elf on a gate: that way is never picked", ways.size() == 20 and not used.has(0) and not used.has(-1),
			"%s" % [ways])
	check("an elf on a gate: the other safe ways are still picked at random", used.size() > 1, "%s" % [ways])


func _farthest() -> void:
	# One elf near the middle: every gate is closer than safe_distance, and
	# gate 1 is the farthest from it.
	var elf_at := Vector3(0.5, 0, 0)
	var ways := await _ways_in(4321, 6, [elf_at])
	var distances := []
	for gate: Vector3 in GATES:
		distances.append(snappedf(Vector2(gate.x - elf_at.x, gate.z - elf_at.z).length(), 0.01))
	check("an elf near every gate (none is safe)", distances.all(
			func(d: float) -> bool: return d < spawner.safe_distance),
			"distances %s, safe_distance %.1f" % [distances, spawner.safe_distance])
	check("the farthest way is picked every time", ways.size() == 6 and ways.all(func(w: int) -> bool: return w == 1),
			"%s, distances %s" % [ways, distances])


func _warning() -> void:
	await _build_world()
	_add_loose(SPAWNER_AT + Vector3(0, 0.3, 1))
	await wait_seconds(loose_delay + 0.1)
	_add_spawner(4321, 0.2, 100.0)
	var came := []
	spawner.thief_came.connect(func(t: BoardThief) -> void: came.append(_way_of(t)))
	await wait_seconds(spawner.first_delay + spawner.warn_time * 0.5)
	var warning := spawner.current_warning()
	var way := spawner.warning_way()
	check("a warning shows during warn_time, and no thief yet",
			warning != null and way >= 0 and _thieves() == 0 and spawner.current_thief() == null,
			"warning %s, way %d, %d thieves" % [warning, way, _thieves()])
	if warning == null or way < 0:
		return
	var gate := spawner.to_global(GATES[way])
	var flat := Vector2(warning.global_position.x - gate.x, warning.global_position.z - gate.z).length()
	check("the warning is above that way's gate", flat < 0.01 and warning.global_position.y > gate.y + 1.0,
			"%.2f m off, %.2f m up" % [flat, warning.global_position.y - gate.y])
	check("the warning is a red-orange \"!\" over everything",
			warning.text == "!" and warning.no_depth_test and warning.billboard == BaseMaterial3D.BILLBOARD_ENABLED
			and warning.modulate.r > warning.modulate.g and warning.modulate.g > warning.modulate.b,
			"'%s' %s" % [warning.text, warning.modulate])
	# Turned off during the warning: it carries on and the thief still comes.
	spawner.enabled = false
	await wait_seconds(spawner.warn_time * 0.5 + 0.1)
	check("then the thief is out, by the warned way", spawner.current_thief() != null and _thieves() == 1
			and came == [way], "%d thieves, came by %s, warned %d" % [_thieves(), came, way])
	check("and the warning is gone", not is_instance_valid(warning) and spawner.current_warning() == null)


## The ways in (indices into EDGES) of the first [param count] thieves from a
## spawner seeded with [param spawn_seed], each freed as soon as it comes.
## [param elves] are stand-in elves (in group "players") at those spawner-local
## spots; [param safe_distance] above 0 overrides the spawner's.
func _ways_in(spawn_seed: int, count: int, elves := [], safe_distance := 0.0) -> Array:
	await _build_world()
	_add_loose(SPAWNER_AT + Vector3(0, 0.3, 1))
	await wait_seconds(loose_delay + 0.1)
	for at: Vector3 in elves:
		var elf := Node3D.new()
		elf.add_to_group(&"players")
		world.add_child(elf)
		elf.global_position = SPAWNER_AT + at
	_add_spawner(spawn_seed, 0.1, 0.1)
	if safe_distance > 0.0:
		spawner.safe_distance = safe_distance
	var ways := []
	spawner.thief_came.connect(func(thief: BoardThief) -> void:
		ways.append(_way_of(thief))
		thief.queue_free())
	for i in ceili((count * (0.1 + spawner.warn_time) + 5.0) * FPS):
		if ways.size() >= count:
			break
		await wait_frames(1)
	return ways


## Clears the last world and builds a new one with just a floor.
func _build_world() -> void:
	if is_instance_valid(world):
		world.queue_free()
		await wait_frames(2)
	spawner = null
	world = Node3D.new()
	root.add_child(world)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	shape.position = Vector3.DOWN * 0.5
	ground.add_child(shape)
	world.add_child(ground)
	await wait_frames(3)


func _add_spawner(spawn_seed: int, first_delay: float, interval: float, enabled := true) -> void:
	spawner = ThiefSpawner.new()
	spawner.spawn_seed = spawn_seed
	spawner.first_delay = first_delay
	spawner.interval = interval
	spawner.enabled = enabled
	spawner.edges = PackedVector3Array(EDGES)
	spawner.gates = PackedVector3Array(GATES)
	spawner.steal_area = AREA
	spawner.position = SPAWNER_AT
	world.add_child(spawner)


## A package let go at [param at], as if it had just landed there.
func _add_loose(at: Vector3) -> Package:
	var package: Package = (load(PACKAGE_SCENE) as PackedScene).instantiate()
	package.lifetime = 0.0
	world.add_child(package)
	package.global_position = at
	package.release()
	return package


## Board thieves out now (not on their way to being freed).
func _thieves() -> int:
	return get_nodes_in_group(&"board_thieves").filter(
			func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()


## Which of EDGES (in the spawner's space) [param thief] stands at, or -1.
func _way_of(thief: BoardThief) -> int:
	for i in EDGES.size():
		if thief.global_position.distance_to(spawner.to_global(EDGES[i])) < 0.01:
			return i
	return -1


## Waits for the spawner's next thief, up to [param seconds]; null if none came.
func _until_thief(seconds: float) -> BoardThief:
	for i in ceili(seconds * FPS):
		var thief := spawner.current_thief()
		if thief:
			return thief
		await wait_frames(1)
	return null

extends GameTest
## Mischief: knocking a bystander down scores mischief_per_bonk and the HUD
## shows the total; hitting them again while they're down scores nothing;
## once they're back up, knocking them down scores again.

var level: Node3D
var folk: Character
var thrower: Thrower
var tracker: DeliveryTracker
var hud: Hud
var scored: Array[int] = []


func run() -> void:
	level = load_level("res://levels/test_ride.tscn")
	await wait_frames(5)
	thrower = level.get_node("Cart/Thrower")
	tracker = level.get_node("DeliveryTracker")
	hud = level.get_node("Hud")
	folk = level.get_node("TestChunk/Characters/Folk5")  # a bystander on Home5's lawn
	level.get_node("Cart").process_mode = Node.PROCESS_MODE_DISABLED
	tracker.mischief_scored.connect(func(points: int, _total: int, _at: Vector3) -> void: scored.append(points))
	var per_bonk := tracker.mischief_per_bonk

	check("bystander isn't waiting for a package", not folk.wants_package())
	check("HUD starts at zero", hud.mischief_text() == "MISCHIEF 0", hud.mischief_text())

	_throw_at(folk.global_position + Vector3.UP * 1.0, Vector3(-6, 0, 0))
	await _wait_for(func() -> bool: return folk.state == Character.State.DOWN, 2.0)
	await wait_frames(2)
	check("knocking them down scores", tracker.mischief == per_bonk and scored == [per_bonk],
			"%d, %s" % [tracker.mischief, scored])
	check("HUD shows the total", hud.mischief_text() == "MISCHIEF %d" % per_bonk, hud.mischief_text())

	# Hit again while they're down.
	await wait_seconds(0.3)
	var torso: RigidBody3D = folk._ragdoll.torso
	_throw_at(torso.global_position + torso.linear_velocity * 0.15, Vector3(0, 0.3, 2.5), 0.15)
	await _wait_for(func() -> bool: return tracker.bonks == 2, 1.0)
	await wait_frames(2)
	check("second hit counts as a bonk", tracker.bonks == 2, "%d" % tracker.bonks)
	check("but scores nothing while they're down", tracker.mischief == per_bonk, "%d" % tracker.mischief)

	# Back on their feet: fair game again.
	# Down, up, angry, then fetching its cap (which can take up to fetch_timeout).
	await _wait_for(_on_feet, folk.max_down_time + folk.get_up_time + folk.angry_time + folk.fetch_timeout + 1.0)
	check("got back up", _on_feet(), Character.State.keys()[folk.state])
	# Lead them: they're walking.
	_throw_at(folk.global_position + folk.velocity * 0.4 + Vector3.UP * 1.0, Vector3(-6, 0, 0))
	await _wait_for(func() -> bool: return folk.state == Character.State.DOWN, 2.0)
	await wait_frames(2)
	check("knocking them down again scores again", tracker.mischief == per_bonk * 2, "%d" % tracker.mischief)


func _throw_at(target: Vector3, from_offset: Vector3, flight: float = 0.4) -> void:
	var package: Package = thrower.package_scene.instantiate()
	level.add_child(package)
	thrower.thrown.emit(package)
	var origin := target + from_offset
	var g := ThrowArc.default_gravity()
	var v := (target - origin) / flight + Vector3.UP * 0.5 * g * flight
	package.launch(origin, v)


## Waits until [param condition] is true, or [param seconds] pass.
func _wait_for(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < ceili(seconds * FPS):
		await wait_frames(1)
		frames += 1


## Up and about again, cap back on (walking its beat, or back to it).
func _on_feet() -> bool:
	return folk.state in [Character.State.WALKING, Character.State.RETURNING]

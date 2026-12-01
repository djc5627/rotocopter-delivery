extends GameTest
## After a bonk: down, pop up facing the thrower, shout and shake a fist, fetch
## the cap, return to the beat and carry on walking.

var frame := 0
var level: Node3D
var folk: Character
var thrower: Thrower
var visited: Array[String] = []
var shouted := ""
var saw_fist := false
var face_dot := -2.0
var hat_gap_at_fetch := -1.0
var hat_back_frame := -1


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		thrower = level.get_node("Cart/Thrower")
		folk = level.get_node("TestChunk/Characters/Folk3")  # not a customer
		level.get_node("Cart").process_mode = Node.PROCESS_MODE_DISABLED
		var package: Package = thrower.package_scene.instantiate()
		level.add_child(package)
		thrower.thrown.emit(package)
		var target := folk.global_position + Vector3.UP
		var origin := target + Vector3(-6, 0, 0)
		var flight := 0.4
		package.launch(origin, (target - origin) / flight + Vector3.UP * 0.5 * ThrowArc.default_gravity() * flight)
		return false
	var s: String = Character.State.keys()[folk.state]
	if visited.is_empty() or visited.back() != s:
		visited.append(s)
		if s == "ANGRY":
			# Package came from -X: the folk should face -X (its -Z towards -X).
			face_dot = (-folk.global_basis.z).dot(Vector3.LEFT)
			for child: Node in folk.get_children():
				if child is Label3D:
					shouted = (child as Label3D).text
		if s == "FETCHING" and folk._ragdoll.hat:
			hat_gap_at_fetch = Vector2(folk._ragdoll.hat.global_position.x - folk.global_position.x,
					folk._ragdoll.hat.global_position.z - folk.global_position.z).length()
		if s == "RETURNING":
			hat_back_frame = frame
	if folk.state == Character.State.ANGRY and folk.get_node("Visual/Fist").visible:
		saw_fist = true
	var done := visited.size() > 2 and s == "WALKING"
	if not done and frame < 1200:
		return false
	print("states: ", " > ".join(visited), "  (%.1f s)" % ((frame - 5) / 60.0))
	check("went through every state in order", " > ".join(visited) == "WALKING > DOWN > GETTING_UP > ANGRY > FETCHING > RETURNING > WALKING")
	check("faced where the package came from (dot %.2f)" % face_dot, face_dot > 0.9)
	check("shouted \"%s\"" % shouted, shouted in Character.SHOUTS)
	check("shook a fist", saw_fist)
	check("cap was off when fetching started (%.2f m away)" % hat_gap_at_fetch, hat_gap_at_fetch > 0.6)
	check("cap back on the head", folk.get_node_or_null("Visual/Cap") != null and not folk._ragdoll.has_loose_hat())
	var off := folk._nearest_on_beat(folk.global_position).distance_to(folk.global_position)
	check("back on its beat (%.2f m off)" % off, off < 0.3)
	complete()
	return false



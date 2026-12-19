extends GameTest
## After a bonk: down, pop up facing the thrower, shout and shake a fist, fetch
## the cap, return to the beat and carry on walking.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var world: Node3D
var folk: Character
var visited: Array[String] = []
var shouted := ""
var saw_fist := false
var face_dot := -2.0
var hat_gap_at_fetch := -1.0
var hat_back_frame := -1


func run() -> void:
	world = make_world()
	folk = (load(CHARACTER) as PackedScene).instantiate()
	folk.name = "Folk3"  # not a customer
	folk.routine = Character.Routine.PACE_ALONG
	world.add_child(folk)
	# Paces along x, the line the package comes in on, so it can't walk out of the way.
	folk.set_beat(folk.global_transform, Vector3.RIGHT)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		# A low, quick throw from -X, so the walking folk is still there when it lands.
		var target := folk.global_position + Vector3.UP
		launch_package_at(target, target + Vector3(-6, 0, 0), 10.0, world)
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

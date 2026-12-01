extends GameTest
## A side-on hit sends the folk mostly forward along the road, and it is back
## on its feet quickly.

var frame := 0
var level: Node3D
var folks: Array[Character] = []
var hit_frame := {}
var start_pos := {}
var land_pos := {}
var up_frame := {}


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		level.get_node("Cart").process_mode = Node.PROCESS_MODE_DISABLED
		var thrower: Thrower = level.get_node("Cart/Thrower")
		for n: String in ["Folk2", "Folk5"]:  # one each side, both standing
			var folk: Character = level.get_node("TestChunk/Characters/" + n)
			folks.append(folk)
			start_pos[n] = folk.global_position
			var package: Package = thrower.package_scene.instantiate()
			level.add_child(package)
			thrower.thrown.emit(package)
			# Throw straight across from the road side.
			var target := folk.global_position + Vector3.UP
			var across := -folk.global_basis.z  # faces the road
			var origin := target + across * 6.0
			var flight := 0.4
			package.launch(origin, (target - origin) / flight + Vector3.UP * 0.5 * ThrowArc.default_gravity() * flight)
		return false
	for folk: Character in folks:
		var n := String(folk.name)
		if folk.state == Character.State.DOWN and not hit_frame.has(n):
			hit_frame[n] = frame
		if folk.state == Character.State.GETTING_UP and not land_pos.has(n):
			land_pos[n] = folk.global_position
		if folk.state == Character.State.ANGRY and not up_frame.has(n):
			up_frame[n] = frame
	if up_frame.size() < folks.size() and frame < 600:
		return false
	for folk: Character in folks:
		var n := String(folk.name)
		if not land_pos.has(n):
			check("%s got up" % n, false)
			continue
		var moved: Vector3 = land_pos[n] - start_pos[n]
		var forward := moved.dot(folk.road_forward)
		var side := absf(moved.dot(folk.road_forward.cross(Vector3.UP)))
		var secs: float = (up_frame[n] - hit_frame[n]) / 60.0
		check("%s flew %.1f m forward, %.1f m sideways" % [n, forward, side], forward > side and forward > 1.5)
		check("%s up and shouting %.2f s after the hit" % [n, secs], secs < 2.2)
	complete()
	return false



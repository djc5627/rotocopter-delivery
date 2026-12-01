extends GameTest
## A waiting customer hit by a package isn't knocked back: it stays on its
## feet, faces the thrower, hugs the package and says thanks.

var frame := 0
var level: Node3D
var folk: Character
var package: Package
var start := Vector3.ZERO
var caught_frame := -1
var max_move := 0.0
var went_down := false
var saw_receiving := false
var shouts: Array[String] = []
var throw_origin := Vector3.ZERO
var held_while_receiving := false
var layer_while_receiving := -1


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
		folk = level.get_node("TestChunk/Characters/Folk1")
		folk.routine = Character.Routine.STAND
		folk.caught.connect(func(_p: Package, _pt: Vector3) -> void:
			caught_frame = frame
			start = folk.global_position)
		folk.child_entered_tree.connect(func(n: Node) -> void:
			if n is Label3D: shouts.append((n as Label3D).text))
		package = _throw_at(folk)
		return false
	if caught_frame > 0 and frame - caught_frame < 40:
		var d := folk.global_position - start
		max_move = maxf(max_move, Vector2(d.x, d.z).length())
		if folk.state == Character.State.INFLATING:
			saw_receiving = true
			held_while_receiving = folk.carried_package() == package
			layer_while_receiving = folk.collision_layer
			if frame - caught_frame == 10:
				var to_thrower := throw_origin - folk.global_position
				to_thrower.y = 0.0
				var facing := -folk.global_basis.z
				check("faces the thrower (dot %.2f)" % facing.dot(to_thrower.normalized()), facing.dot(to_thrower.normalized()) > 0.8)
	if is_instance_valid(folk) and folk.state == Character.State.DOWN:
		went_down = true
	if frame < 60 * 3:
		return false
	check("caught it", caught_frame > 0)
	check("never knocked down", not went_down)
	check("stood its ground (moved %.2f m)" % max_move, max_move < 0.3)
	check("announced the new job right away", saw_receiving and shouts.size() >= 1 and shouts[0] in Character.REASSIGNED)
	check("holding the package", held_while_receiving)
	check("packages pass through now", layer_while_receiving == 0)
	complete()
	return false


func _throw_at(target_folk: Character) -> Package:
	var thrower: Thrower = level.get_node("Cart/Thrower")
	var p: Package = thrower.package_scene.instantiate()
	level.add_child(p)
	thrower.thrown.emit(p)
	var target := target_folk.global_position + Vector3.UP
	var across := -target_folk.global_basis.z
	across.y = 0.0
	across = across.normalized()
	throw_origin = target + across * 6.0
	var flight := 0.4
	p.launch(throw_origin, (target - throw_origin) / flight + Vector3.UP * 0.5 * ThrowArc.default_gravity() * flight)
	return p



extends GameTest
## After saying thanks, a balloon pops out of the customer's package, fully
## inflated over the box on its rope.

var frame := 0
var level: Node3D
var folk: Character
var package: Package
var inflated_frame := -1
var catch_frame := -1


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
		folk.caught.connect(func(_p: Package, _pt: Vector3) -> void: catch_frame = frame)
		package = _throw_at(folk)
		return false
	if folk.balloon and inflated_frame < 0 and is_instance_valid(folk.balloon):
		folk.balloon.inflated.connect(func() -> void: inflated_frame = frame)
		inflated_frame = 0
	if inflated_frame > 0 and frame == inflated_frame + 5:
		var b := folk.balloon
		var visual := b.get_node("Visual") as Node3D
		var above := b.global_position.y - package.global_position.y
		print("inflated %.2f s after the catch" % ((inflated_frame - catch_frame) / 60.0))
		check("balloon full size (%.2f)" % visual.scale.x, absf(visual.scale.x - 1.0) < 0.1)
		check("balloon %.2f m over the box" % above, above > b.rope_length + 0.5)
		var rope := b.get_node("Rope") as MeshInstance3D
		check("rope visible", rope.visible)
		check("state INFLATING", folk.state == Character.State.INFLATING)
		complete()
		return false
	if frame > 60 * 6:
		check("balloon inflated in time", false)
		complete()
		return false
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
	var origin := target + across * 6.0
	var flight := 0.4
	p.launch(origin, (target - origin) / flight + Vector3.UP * 0.5 * ThrowArc.default_gravity() * flight)
	return p



extends GameTest
## A delivery (balloon added, customer removed) doesn't reset where the other
## folk are standing.

var frame := 0
var level: Node3D
var other: Character
var spot := Vector3.ZERO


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
		var chunk: Chunk = level.get_node("TestChunk")
		var road := chunk.global_transform * chunk.frame_at(34.0)
		other = level.get_node("TestChunk/Characters/Folk2")
		other.set_beat(Transform3D(road.basis, road.origin), Vector3.ZERO, -road.basis.z)
		spot = other.global_position
		var folk: Character = level.get_node("TestChunk/Characters/Folk1")
		folk.routine = Character.Routine.STAND
		var thrower: Thrower = level.get_node("Cart/Thrower")
		var p: Package = thrower.package_scene.instantiate()
		level.add_child(p)
		thrower.thrown.emit(p)
		var target := folk.global_position + Vector3.UP
		var origin := target + Vector3(-6.0, 0.0, 0.0)
		p.launch(origin, (target - origin) / 0.4 + Vector3.UP * 0.5 * ThrowArc.default_gravity() * 0.4)
		return false
	if frame < 60 * 9:
		return false
	var tracker: DeliveryTracker = level.get_node("DeliveryTracker")
	check("delivered (%d)" % tracker.deliveries, tracker.deliveries == 1)
	check("customer gone", not level.has_node("TestChunk/Characters/Folk1"))
	check("other folk stayed put (moved %.2f m)" % other.global_position.distance_to(spot), other.global_position.distance_to(spot) < 0.3)
	complete()
	return false



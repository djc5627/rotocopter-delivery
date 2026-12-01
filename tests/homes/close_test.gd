extends GameTest
## A package landing near a waiting customer is "close enough": they walk
## over, grumble, pick it up and carry it; the combo breaks. One landing
## further away isn't claimed.

var frame := 0
var level: Node3D
var tracker: DeliveryTracker
var near_folk: Character
var far_folk: Character
var near_package: Package
var shouts: Array[String] = []
var popups: Array[String] = []
var saw_collecting := false
var saw_lifting := false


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
		tracker = level.get_node("DeliveryTracker")
		tracker.combo = 3
		level.get_node("DeliveryFeedback").child_entered_tree.connect(func(n: Node) -> void:
			if n is Label3D: popups.append((n as Label3D).text))
		near_folk = level.get_node("TestChunk/Characters/Folk1")
		far_folk = level.get_node("TestChunk/Characters/Folk4")
		near_folk.child_entered_tree.connect(func(n: Node) -> void:
			if n is Label3D: shouts.append((n as Label3D).text))
		near_package = _drop_near(near_folk, 1.3)
		_drop_near(far_folk, 5.0)
		return false
	if is_instance_valid(near_folk) and near_folk.state == Character.State.COLLECTING:
		saw_collecting = true
	if is_instance_valid(near_folk) and near_folk.state == Character.State.LIFTING:
		saw_lifting = true
	if frame < 60 * 9:
		return false
	print("popups ", popups, " shouts ", shouts)
	check("one close-enough delivery (%d)" % tracker.close_deliveries, tracker.close_deliveries == 1)
	check("combo broken (%d)" % tracker.combo, tracker.combo == 0)
	check("CLOSE ENOUGH popup", popups.has("CLOSE ENOUGH"))
	check("walked over to it", saw_collecting)
	check("balloon took them off", saw_lifting)
	check("grumbled first", shouts.size() >= 1 and shouts[0] in Character.GRUMBLES)
	check("far customer still waiting", far_folk.wants_package())
	complete()
	return false


## Drops a package straight down onto the ground [param gap] metres in front
## of the folk (towards the road).
func _drop_near(folk: Character, gap: float) -> Package:
	var thrower: Thrower = level.get_node("Cart/Thrower")
	var p: Package = thrower.package_scene.instantiate()
	level.add_child(p)
	thrower.thrown.emit(p)
	var road: Vector3 = folk.road_forward.cross(Vector3.UP)
	var chunk: Chunk = level.get_node("TestChunk")
	# Towards the road centre line.
	var centre := chunk.to_global(chunk.frame_at(folk.road_distance).origin)
	var toward := centre - folk.global_position
	toward.y = 0.0
	toward = toward.normalized()
	var spot := folk.global_position + toward * gap + Vector3.UP * 3.0
	p.launch(spot, Vector3.ZERO)
	return p



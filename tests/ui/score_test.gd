extends GameTest
## Direct hits on waiting customers are deliveries and raise the combo; hits
## on anyone else are bonks.

var frame := 0
var level: Node3D
var popups: Array[String] = []
var tracker: DeliveryTracker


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
		level.get_node("DeliveryFeedback").child_entered_tree.connect(func(n: Node) -> void:
			if n is Label3D: popups.append((n as Label3D).text))
		for n: String in ["Folk1", "Folk2", "Folk4"]:
			_throw_at(level.get_node("TestChunk/Characters/" + n))
		return false
	if frame < 60 * 14:
		return false
	print("popups ", popups, " tally ", tracker.tally, " close ", tracker.close_deliveries)
	check("2 deliveries (%d)" % tracker.deliveries, tracker.deliveries == 2)
	check("1 bonk (%d)" % tracker.bonks, tracker.bonks == 1)
	check("combo 2 (%d)" % tracker.combo, tracker.combo == 2)
	check("no DELIVERED popups", not popups.any(func(t): return t.begins_with("DELIVERED")))
	check("BONK popups", popups.count("BONK!") == 1)
	complete()
	return false


func _throw_at(target_folk: Character) -> void:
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



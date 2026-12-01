extends GameTest
## Customers wave with a package icon; other folk don't.

var frame := 0
var level: Node3D


func run() -> void:
	level = load("res://levels/test_ride.tscn").instantiate()
	root.add_child(level)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 90:
		return false
	for n: String in ["Folk1", "Folk4", "Folk6"]:
		var c: Character = level.get_node("TestChunk/Characters/" + n)
		check("%s is a waiting customer" % n, c.wants_package())
		check("%s shows the icon" % n, c.get_node("Wanted").visible)
		var fl: Node3D = c.get_node("Visual/FistL")
		check("%s fists up (%.2f)" % [n, fl.position.y], fl.visible and fl.position.y > 1.6)
	for n: String in ["Folk2", "Folk3", "Folk5"]:
		var c: Character = level.get_node("TestChunk/Characters/" + n)
		check("%s not a customer, no icon" % n, not c.wants_package() and not c.get_node("Wanted").visible)
	complete()
	return false



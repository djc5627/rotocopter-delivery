extends GameTest
## Customers wave and show what they want overhead (shows_wanted_icon(): a
## bubble in the CustomerIcons overlay); other folk don't. Nobody carries a
## 3D icon (a Wanted node) any more.

const CHARACTER := "res://entities/characters/character.tscn"
const CUSTOMERS: Array[String] = ["Folk1", "Folk4", "Folk6"]
const BYSTANDERS: Array[String] = ["Folk2", "Folk3", "Folk5"]

var frame := 0
var world: Node3D


func run() -> void:
	world = make_world()
	var x := -10.0
	for n: String in CUSTOMERS + BYSTANDERS:
		var c: Character = (load(CHARACTER) as PackedScene).instantiate()
		c.name = n
		c.is_customer = n in CUSTOMERS
		c.position = Vector3(x, 0, 0)
		world.add_child(c)
		x += 4.0
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 90:
		return false
	for n: String in CUSTOMERS:
		var c: Character = world.get_node(n)
		check("%s is a waiting customer" % n, c.wants_package())
		check("%s shows the icon" % n, c.shows_wanted_icon())
		check("%s has no 3D icon" % n, not c.has_node("Wanted"))
		var fl: Node3D = c.get_node("Visual/FistL")
		check("%s hands up (%.2f)" % [n, fl.position.y], fl.visible
				and fl.position.y > CustomerLook.SHOULDER.y + 0.4)
	for n: String in BYSTANDERS:
		var c: Character = world.get_node(n)
		check("%s not a customer, no icon" % n, not c.wants_package() and not c.shows_wanted_icon())
	complete()
	return false

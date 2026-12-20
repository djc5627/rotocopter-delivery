extends GameTest
## Customers wave both fists up; other folk don't. Nothing floats over a
## customer's head (what they want shows only on the OrderBoard).

const CHARACTER := "res://entities/characters/character.tscn"
const CUSTOMERS: Array[String] = ["Folk1", "Folk4", "Folk6"]
const BYSTANDERS: Array[String] = ["Folk2", "Folk3", "Folk5"]
## Height above the feet, in m, above which nothing should float.
const OVERHEAD := 2.3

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
		var overhead := _overhead(c)
		check("%s has no icon over its head" % n, not c.has_node("Wanted") and overhead.is_empty(), str(overhead))
		var fl: Node3D = c.get_node("Visual/FistL")
		check("%s fists up (%.2f)" % [n, fl.position.y], fl.visible and fl.position.y > 1.6)
	for n: String in BYSTANDERS:
		var c: Character = world.get_node(n)
		check("%s not a customer, no icon" % n, not c.wants_package() and not c.has_node("Wanted")
				and _overhead(c).is_empty())
	complete()
	return false


## Visible meshes on [param c] higher than [constant OVERHEAD] above its feet
## (the old icon bobbed at about 2.75 m; waving fists stay near 2 m).
func _overhead(c: Character) -> Array:
	return c.find_children("*", "VisualInstance3D", true, false).filter(
			func(v: VisualInstance3D) -> bool:
				return v.is_visible_in_tree() and v.global_position.y - c.global_position.y > OVERHEAD)

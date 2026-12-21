extends GameTest
## Customers wave with a package icon; other folk don't. Every mesh of the
## icon (the box and its strings) wears the yellow outline: a material_overlay
## whose outline_color is the character's wanted_outline_color.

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
		check("%s shows the icon" % n, c.get_node("Wanted").visible)
		var meshes := _icon_meshes(c)
		var bare := meshes.filter(func(m: MeshInstance3D) -> bool: return not _outlined(c, m))
		check("%s: every icon mesh has the outline (%d meshes)" % [n, meshes.size()],
				meshes.size() >= 3 and bare.is_empty(), "without: %s" % [bare.map(
				func(m: MeshInstance3D) -> String: return "%s %s" % [m.name, m.material_overlay])])
		var fl: Node3D = c.get_node("Visual/FistL")
		check("%s fists up (%.2f)" % [n, fl.position.y], fl.visible and fl.position.y > 1.6)
	for n: String in BYSTANDERS:
		var c: Character = world.get_node(n)
		check("%s not a customer, no icon" % n, not c.wants_package() and not c.get_node("Wanted").visible)
	complete()
	return false


## The visible meshes under [param c]'s Wanted icon.
static func _icon_meshes(c: Character) -> Array:
	return c.get_node("Wanted").find_children("*", "MeshInstance3D", true, false).filter(
			func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and not m.is_queued_for_deletion())


## True if [param m] wears an outline overlay in [param c]'s wanted_outline_color.
static func _outlined(c: Character, m: MeshInstance3D) -> bool:
	var overlay := m.material_overlay as ShaderMaterial
	if overlay == null:
		return false
	var color: Variant = overlay.get_shader_parameter(&"outline_color")
	return color is Color and (color as Color).is_equal_approx(c.wanted_outline_color) \
			and c.wanted_outline_color.is_equal_approx(Color(1.0, 0.85, 0.2)) \
			and float(overlay.get_shader_parameter(&"width")) > 0.0

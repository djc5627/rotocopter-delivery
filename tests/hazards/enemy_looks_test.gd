extends GameTest
## What the beetle and the raider look like: each draws in a few meshes, the
## beetle's and the moths' flashing eyes sit in their heads, the moths throw their wings
## up as they rear, and the raider's arms go up only with a
## package, which clears its hood.

const PEST_SCENE := "res://entities/hazards/pest/pest.tscn"
const THIEF_SCENE := "res://entities/hazards/thief/thief.tscn"
const PACKAGE_SCENE := "res://entities/package/package.tscn"
const LAMP := "res://data/items/lamp.tres"

var world: Node3D


func run() -> void:
	await wait_frames(1)
	world = make_world()
	await _beetle()
	await _moth("big_moth", 1.0)
	await _moth("small_moth", 0.65)
	await _raider()


func _beetle() -> void:
	var pest := add_scene(PEST_SCENE, Vector3.ZERO, world) as Pest
	# Hidden until it's sent out.
	pest.visible = true
	await wait_frames(2)
	var meshes := _drawn(pest.get_node("Visual"))
	check("a beetle is its body, its face, two jaws and two eyes", meshes.size() == 6, "%d meshes" % meshes.size())
	for side: String in ["EyeLeft", "EyeRight"]:
		var eye := pest.get_node("Visual/" + side) as MeshInstance3D
		var at := BeetleModel.EYE_AT * Vector3(-1.0 if side == "EyeLeft" else 1.0, 1, 1)
		check("%s is where the model has its lid and pupil" % side, eye.position.is_equal_approx(at)
				and is_equal_approx((eye.mesh as SphereMesh).radius, BeetleModel.EYE_RADIUS), "at %s" % eye.position)
	var bounds := _bounds(pest.get_node("Visual"))
	check("it faces -Z, and stands on the ground", bounds.position.z < -bounds.end.z
			and absf(bounds.position.y) < 0.03, "%s" % bounds)
	pest.free()


func _moth(id: String, size: float) -> void:
	var pest := add_scene("res://entities/hazards/moth/%s.tscn" % id, Vector3.ZERO, world) as Pest
	pest.visible = true
	await wait_frames(2)
	var visual := pest.get_node("Visual")
	var model := pest.get_node("Visual/Model") as MothModel
	check("%s: its own size" % id, model != null and is_equal_approx(model.moth_size, size))
	var meshes := _drawn(visual)
	check("%s: its body, its face, two wings and two eyes" % id, meshes.size() == 6, "%d meshes" % meshes.size())
	for side: String in ["EyeLeft", "EyeRight"]:
		var eye := visual.get_node(side) as MeshInstance3D
		var at := MothModel.EYE_AT * Vector3(-1.0 if side == "EyeLeft" else 1.0, 1, 1) * size
		check("%s: %s is where the model has its lid and pupil" % [id, side], eye.position.is_equal_approx(at)
				and is_equal_approx((eye.mesh as SphereMesh).radius, MothModel.EYE_RADIUS * size), "at %s" % eye.position)
	var flat := _bounds(visual)
	check("%s: it stands on the ground" % id, absf(flat.position.y) < 0.03, "%s" % flat)
	pest.set_physics_process(false)
	model.open_jaws(1.0)
	await wait_frames(1)
	var up := _bounds(visual)
	check("%s: its wings go up" % id, up.end.y > flat.end.y + 0.1 * size and up.size.x < flat.size.x,
			"%s, was %s" % [up, flat])
	pest.free()


func _raider() -> void:
	var thief := (load(THIEF_SCENE) as PackedScene).instantiate() as Thief
	world.add_child(thief)
	thief.visible = true
	await wait_frames(2)
	var down: Array[Node3D] = [thief.get_node("Visual/HandLeft"), thief.get_node("Visual/HandRight")]
	var held := thief.get_node("Visual/HeldPackage") as Node3D
	check("with nothing, its arms are down", down[0].visible and down[1].visible and not held.visible)
	check("the raider is its body, its face, its sack and two arms", _drawn(thief.get_node("Visual")).size() == 5,
			"%d meshes" % _drawn(thief.get_node("Visual")).size())
	thief._show_held(true)
	check("holding one, only the raised arms show", not down[0].visible and not down[1].visible and held.visible)
	var hands := _bounds(held)
	var package := (load(PACKAGE_SCENE) as PackedScene).instantiate() as Package
	package.item = load(LAMP) as DeliveryItem
	package.packed = true
	world.add_child(package)
	thief.set_physics_process(false)
	thief._take(package)
	await wait_frames(2)
	var box := _bounds(package)
	check("its hands reach the package, and no higher", hands.end.y > box.position.y
			and hands.end.y < box.end.y + 0.1 and hands.position.x < box.position.x
			and hands.end.x > box.end.x, "hands %s, box %s" % [hands, box])
	var hood := _bounds(thief.get_node("Visual/Body"))
	check("the package clears its hood", box.position.y > hood.end.y - 0.02,
			"hood up to %.2f, package from %.2f" % [hood.end.y, box.position.y])
	thief.free()


## The meshes shown under [param node].
func _drawn(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for each: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if each.mesh and each.is_visible_in_tree():
			found.append(each)
	return found


## The bounds (world) of what's shown under [param node].
func _bounds(node: Node) -> AABB:
	var total := AABB()
	for each in _drawn(node):
		var bounds := each.global_transform * each.get_aabb()
		total = bounds if total.size == Vector3.ZERO else total.merge(bounds)
	return total

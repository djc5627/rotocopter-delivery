extends GameTest
## After saying thanks, a balloon pops out of the customer's package, fully
## inflated over the box on its rope.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var world: Node3D
var folk: Character
var package: Package
var inflated_frame := -1
var catch_frame := -1


func run() -> void:
	world = make_world()
	folk = (load(CHARACTER) as PackedScene).instantiate()
	folk.name = "Folk1"
	folk.is_customer = true
	folk.routine = Character.Routine.STAND
	world.add_child(folk)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		folk.caught.connect(func(_p: Package, _pt: Vector3) -> void: catch_frame = frame)
		var target := folk.global_position + Vector3.UP
		package = launch_package_at(target, target - folk.global_basis.z * 6.0, 45.0, world)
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

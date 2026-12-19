extends GameTest
## A throw at a standing bystander bonks them (once) and the package bounces
## back toward the thrower.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var bonks := 0
var bonked_by: Package = null
var thrown_package: Package = null
var throw_from := Vector3.ZERO
var world: Node3D
var folk: Character


func run() -> void:
	world = make_world()
	folk = (load(CHARACTER) as PackedScene).instantiate()
	folk.name = "Folk2"
	folk.routine = Character.Routine.STAND
	world.add_child(folk)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		folk.bonked.connect(func(p: Package, _pt: Vector3, _v: Vector3) -> void:
			bonks += 1
			bonked_by = p)
		var target := folk.global_position + Vector3.UP
		throw_from = target - folk.global_basis.z * 6.0
		thrown_package = launch_package_at(target, throw_from, 45.0, world)
		return false
	if frame < 5 + 120:
		return false
	check("package bonked the folk", bonked_by != null and bonked_by == thrown_package)
	check("bonked once (%d)" % bonks, bonks == 1)
	if is_instance_valid(thrown_package):
		var toward_thrower := flat(throw_from - folk.global_position).normalized()
		var back := flat(thrown_package.global_position - folk.global_position).dot(toward_thrower)
		check("package bounced back toward the thrower (%.2f m)" % back, back > 0.0)
	complete()
	return false

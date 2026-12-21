extends GameTest
## A package hitting a waiting customer is caught: jointed to the ragdoll's
## chest, it rises with them on the balloon, and the icon goes away.

const CHARACTER := "res://entities/characters/character.tscn"

var frame := 0
var world: Node3D
var folk: Character
var bystander: Character
var package: Package
var caught_frame := -1
var max_gap := 0.0
var package_travel := 0.0
var package_start := Vector3.ZERO
var package_rise := 0.0
var held_frames := 0
var bystander_package: Package


func run() -> void:
	world = make_world()
	folk = _add_folk("Folk1", Vector3(-4, 0, 0), true)
	bystander = _add_folk("Folk2", Vector3(4, 0, 0), false)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		folk.caught.connect(func(_p: Package, _pt: Vector3) -> void: caught_frame = frame)
		package = _throw_at(folk)
		# A bystander gets bonked, not a catch.
		bystander_package = _throw_at(bystander)
		return false
	if caught_frame > 0 and folk._ragdoll and folk._ragdoll.torso and folk._ragdoll.held:
		held_frames += 1
		if package_start == Vector3.ZERO:
			package_start = package.global_position
		var torso := folk._ragdoll.torso
		var expected := torso.global_transform * Transform3D(Basis.IDENTITY, CharacterRagdoll.HOLD_OFFSET)
		max_gap = maxf(max_gap, package.global_position.distance_to(expected.origin))
		package_travel = package.global_position.distance_to(package_start)
		package_rise = maxf(package_rise, package.global_position.y - package_start.y)
	if frame < 60 * 4:
		return false
	check("customer caught it", caught_frame > 0)
	check("customer has its package, icon gone", folk.has_package and not folk.get_node("Wanted").visible)
	check("package held for a while (%d frames)" % held_frames, held_frames > 30)
	check("package stayed at the chest (max gap %.2f m)" % max_gap, max_gap < 0.25)
	check("package flew with them (%.1f m)" % package_travel, package_travel > 1.5)
	check("carried up by the balloon (package rose %.1f m)" % package_rise, package_rise > 2.0)
	check("bystander did not catch (bonked package not held)", not is_instance_valid(bystander_package) or not bystander_package.is_held())
	complete()
	return false


func _add_folk(folk_name: String, at: Vector3, customer: bool) -> Character:
	var c: Character = (load(CHARACTER) as PackedScene).instantiate()
	c.name = folk_name
	c.is_customer = customer
	c.routine = Character.Routine.STAND
	c.position = at
	world.add_child(c)
	return c


## Throws a package at [param target_folk] from 6 m in front of them.
func _throw_at(target_folk: Character) -> Package:
	var target := target_folk.global_position + Vector3.UP
	return launch_package_at(target, target - target_folk.global_basis.z * 6.0, 45.0, world)

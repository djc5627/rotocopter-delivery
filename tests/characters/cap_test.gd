extends GameTest
## Caps and builds: customers wear the red mushroom cap on a normal body;
## bystanders get another hat shape, a colour from bystander_cap_colors and a
## build (all picked by name, so the same every run). The cap keeps its
## colour when it flies off, and the ragdoll's torso matches the build.

const CHARACTER := "res://entities/characters/character.tscn"
## Folk names (they pick hats, colours and builds) and which are customers.
const FOLKS := {"Folk1": true, "Folk2": false, "Folk3": false, "Folk4": true, "Folk5": false, "Folk6": true}


func run() -> void:
	var world := make_world()
	var folks: Array[Character] = []
	var x := -10.0
	for folk_name: String in FOLKS:
		var spawned: Character = (load(CHARACTER) as PackedScene).instantiate()
		spawned.name = folk_name
		spawned.is_customer = FOLKS[folk_name]
		spawned.routine = Character.Routine.STAND
		spawned.position = Vector3(x, 0, 0)
		world.add_child(spawned)
		folks.append(spawned)
		x += 4.0
	await wait_frames(5)

	var bystander_colors := {}
	for folk in folks:
		var shown := _cap_color(folk)
		var size: Array = Character.BUILD_SIZES[folk.resolved_build()]
		var body := (folk.get_node("Visual/Body") as MeshInstance3D).mesh as CapsuleMesh
		check("%s's body matches its build" % folk.name, is_equal_approx(body.radius, size[0])
				and is_equal_approx(body.height, size[1]), "%.2f x %.2f" % [body.radius, body.height])
		if folk.is_customer:
			check("%s (customer) wears the customer cap" % folk.name, shown.is_equal_approx(folk.customer_cap_color))
			check("%s (customer) wears the mushroom on a normal body" % folk.name,
					folk.resolved_hat() == Character.HatStyle.MUSHROOM and folk.resolved_build() == Character.Build.NORMAL)
		else:
			check("%s (bystander) wears a bystander colour" % folk.name, shown in folk.bystander_cap_colors
					and not shown.is_equal_approx(folk.customer_cap_color))
			check("%s (bystander) wears another hat" % folk.name, folk.resolved_hat() != Character.HatStyle.MUSHROOM
					and (folk.get_node("Visual/Cap") as MeshInstance3D).mesh == CharacterLook.hat_mesh(folk.resolved_hat()))
			check("%s's mushroom spots are hidden" % folk.name, not (folk.get_node("Visual/Cap/Spot1") as Node3D).visible)
			bystander_colors[shown] = true
	check("bystanders don't all match", bystander_colors.size() > 1, "%d colours" % bystander_colors.size())

	# Every build, on a spare character: the face sits on the body's surface.
	for b: Character.Build in [Character.Build.NORMAL, Character.Build.TALL, Character.Build.ROUND]:
		var spare: Character = (load(CHARACTER) as PackedScene).instantiate()
		spare.build = b
		world.add_child(spare)
		var body_node := spare.get_node("Visual/Body") as MeshInstance3D
		var capsule := body_node.mesh as CapsuleMesh
		var eye := spare.get_node("Visual/EyeL") as Node3D
		var top := body_node.position.y + capsule.height * 0.5
		check("%s: eyes on the front of the body" % Character.Build.keys()[b],
				absf(-eye.position.z - (capsule.radius - 0.03)) < 0.01 and eye.position.y < top)
		spare.free()

	# Knock one over: the cap keeps its colour in the air.
	var folk: Character = world.get_node("Folk5")
	var before := _cap_color(folk)
	var target := folk.global_position + Vector3.UP
	launch_package_at(target, target - folk.global_basis.z * 6.0, 45.0, world)
	await until(func() -> bool: return folk.state == Character.State.DOWN, 2.0)
	await wait_frames(10)
	check("knocked down", folk.state == Character.State.DOWN)
	check("flying cap keeps its colour", folk._ragdoll != null and folk._ragdoll.hat != null
			and _cap_color(folk).is_equal_approx(before))
	if folk._ragdoll == null:
		return
	var torso_shape := folk._ragdoll.torso.get_child(0) as CollisionShape3D
	var capsule_shape := torso_shape.shape as CapsuleShape3D if torso_shape else null
	var folk_body := (folk._ragdoll.torso.get_node("Body") as MeshInstance3D).mesh as CapsuleMesh
	check("ragdoll torso matches the build", capsule_shape != null and is_equal_approx(capsule_shape.radius, folk_body.radius)
			and is_equal_approx(capsule_shape.height, folk_body.height))


func _cap_color(folk: Character) -> Color:
	var cap := folk.find_child("Cap", true, false) as MeshInstance3D
	if cap == null and folk._ragdoll and folk._ragdoll.hat:
		cap = folk._ragdoll.hat.find_child("Cap", true, false) as MeshInstance3D
	if cap == null:
		return Color.BLACK
	return (cap.get_active_material(0) as StandardMaterial3D).albedo_color

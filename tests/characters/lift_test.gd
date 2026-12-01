extends GameTest
## After the balloon inflates, the customer is carried up and away as a
## ragdoll hanging from its package, the cap stays behind, and everything
## but the cap is removed once it's high up.

var frame := 0
var level: Node3D
var folk: Character
var package: Package
var balloon: Balloon
var lift_frame := -1
var start_y := 0.0
var max_rise := 0.0
var max_gap := 0.0
var start_pos := Vector3.ZERO
var drift := Vector3.ZERO
var shouts: Array[String] = []
var hat: Node3D
var chunk_children_before := 0
var catch_frame := -1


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
		folk = level.get_node("TestChunk/Characters/Folk1")
		folk.routine = Character.Routine.STAND
		folk.caught.connect(func(_p: Package, _pt: Vector3) -> void: catch_frame = frame)
		folk.child_entered_tree.connect(func(n: Node) -> void:
			if n is Label3D: shouts.append((n as Label3D).text))
		package = _throw_at(folk)
		return false
	if is_instance_valid(folk) and folk.state == Character.State.LIFTING and lift_frame < 0:
		lift_frame = frame
		balloon = folk.balloon
		start_y = folk._ragdoll.torso.global_position.y
		start_pos = folk._ragdoll.torso.global_position
		hat = folk._ragdoll.hat
	if lift_frame > 0 and is_instance_valid(folk) and folk._ragdoll and folk._ragdoll.torso:
		var torso := folk._ragdoll.torso
		max_rise = maxf(max_rise, torso.global_position.y - start_y)
		drift = torso.global_position - start_pos
		var expected := torso.global_transform * Transform3D(Basis.IDENTITY, CharacterRagdoll.HOLD_OFFSET)
		max_gap = maxf(max_gap, package.global_position.distance_to(expected.origin))
		if frame - lift_frame == 60 or frame - lift_frame == 60 * 4:
			print("after %.0f s: rise" % ((frame - lift_frame) / 60.0), " rise %.1f m, drift %s, balloon-package %.2f m" % [max_rise, drift, balloon.global_position.distance_to(package.global_position)])
	if frame < 60 * 16:
		return false
	check("lifted off %.2f s after the catch" % ((lift_frame - catch_frame) / 60.0), lift_frame > 0 and lift_frame - catch_frame < 72)
	check("shouted about the new job (%s)" % [shouts], shouts.size() == 1 and shouts[0] in Character.REASSIGNED)
	check("rose high (%.1f m)" % max_rise, max_rise > 12.0)
	check("drifted away sideways (%.1f m)" % Vector2(drift.x, drift.z).length(), Vector2(drift.x, drift.z).length() > 4.0)
	check("package stayed in its arms (max gap %.2f m)" % max_gap, max_gap < 0.3)
	check("customer, package and balloon removed", not is_instance_valid(folk) and not is_instance_valid(package) and not is_instance_valid(balloon))
	check("cap left behind on the ground (y %.1f)" % (hat.global_position.y if is_instance_valid(hat) else 99.0), is_instance_valid(hat) and hat.global_position.y < 1.0)
	complete()
	return false


func _throw_at(target_folk: Character) -> Package:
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
	return p



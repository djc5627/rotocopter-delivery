class_name CharacterRagdoll
extends Node3D
## A cheap ragdoll for a Character: a torso, two floppy legs and a loose cap.
##
## Knocking down moves the character's own meshes onto physics bodies (so the
## ragdoll looks exactly like the character), and standing up moves them back.
## The cap is its own body that stays wherever it lands until picked up.
##
## The torso and legs are on the "characters" layer and carry the character
## as metadata, so packages can keep bonking a character while it's down
## (Character.from_collider finds it). The loose cap only collides with the
## world: hitting a cap on the ground shouldn't knock its owner over.
##
## A customer catching a package holds it against its chest: the package is
## jointed to the torso, with the fists moved round to hug it.

## Mesh nodes (under the character's Visual) that ride on each body.
const TORSO_PARTS: Array[String] = ["Body", "EyeL", "EyeR", "Grin", "Fist", "FistL"]
const LEG_PARTS: Array[String] = ["LegL", "LegR"]
const CAP_PART := "Cap"
## How far a held package can wobble on its joint, in degrees.
const HOLD_WOBBLE := 20.0

var character: Character
var torso: RigidBody3D
var hat: RigidBody3D
## The package being hugged, or null.
var held: RigidBody3D
## Where its middle is held, in the torso's space (in front of the chest).
var hold_offset := Vector3.ZERO

var _legs: Array[RigidBody3D] = []
var _joints: Array[Joint3D] = []
var _hold_joint: Joint3D
## Mesh node -> [original parent, original local transform].
var _homes := {}


func _init(owner_character: Character) -> void:
	character = owner_character
	name = "Ragdoll"
	top_level = true


## True while the torso and legs are bodies (the character is down).
func is_down() -> bool:
	return torso != null


## True while the cap is lying somewhere instead of on the character's head.
func has_loose_hat() -> bool:
	return hat != null


## Turns the character's meshes into bodies, moving at [param velocity] and
## spinning at [param spin]. Knocks the cap off too, if it's still on,
## unless [param keep_hat]: then it rides on the torso.
func knock_down(visual: Node3D, velocity: Vector3, spin: Vector3, hat_velocity: Vector3, hat_spin: Vector3,
		keep_hat: bool = false) -> void:
	var material := PhysicsMaterial.new()
	material.friction = 0.9
	material.bounce = 0.25

	var body_mesh := visual.get_node("Body") as Node3D
	torso = _make_body("Torso", body_mesh.global_transform, 1.0, material)
	# Match the body (characters come in different builds, and customers in
	# different looks).
	var torso_shape := CapsuleShape3D.new()
	var torso_at := Transform3D.IDENTITY
	var capsule := (body_mesh as MeshInstance3D).mesh as CapsuleMesh if body_mesh is MeshInstance3D else null
	torso_shape.radius = capsule.radius if capsule else 0.3
	torso_shape.height = capsule.height if capsule else 0.85
	var look := body_mesh.get_node_or_null(NodePath(CustomerLook.NODE_NAME)) as CustomerLook
	if look:
		var bottom := CustomerLook.TORSO_BOTTOM + look.up()
		torso_shape.radius = CustomerLook.TORSO_RADIUS
		torso_shape.height = look.crown() - bottom
		torso_at.origin.y = (look.crown() + bottom) * 0.5 - body_mesh.position.y
	_add_shape(torso, torso_shape, torso_at)
	for part: String in TORSO_PARTS:
		_carry(visual.get_node_or_null(part), torso)
	torso.linear_velocity = velocity
	torso.angular_velocity = spin

	for part: String in LEG_PARTS:
		var leg_mesh := visual.get_node(part) as Node3D
		var leg := _make_body(part, leg_mesh.global_transform, 0.15, material)
		var leg_shape := BoxShape3D.new()
		leg_shape.size = Vector3(0.12, 0.6, 0.12)
		_add_shape(leg, leg_shape, Transform3D.IDENTITY)
		_carry(leg_mesh, leg)
		leg.linear_velocity = velocity
		_legs.append(leg)
		# Hip joint at the top of the leg; the cone points down the leg.
		var hip := leg_mesh.global_transform.origin + leg_mesh.global_basis.y * 0.3
		var joint := ConeTwistJoint3D.new()
		add_child(joint)
		joint.global_transform = Transform3D(Basis(Vector3.BACK, -PI * 0.5), hip)
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(70.0))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(20.0))
		joint.node_a = joint.get_path_to(torso)
		joint.node_b = joint.get_path_to(leg)
		_joints.append(joint)

	var cap_mesh := visual.get_node_or_null(CAP_PART) as Node3D
	if cap_mesh and keep_hat:
		_carry(cap_mesh, torso)
	elif cap_mesh and hat == null:
		hat = _make_body("Hat", cap_mesh.global_transform, 0.3, material)
		var hat_shape := CylinderShape3D.new()
		hat_shape.radius = 0.5
		hat_shape.height = 0.3
		_add_shape(hat, hat_shape, Transform3D(Basis.IDENTITY, Vector3.UP * 0.18))
		hat.collision_layer = 0
		hat.collision_mask = 1
		hat.remove_meta("character")
		_carry(cap_mesh, hat)
		hat.linear_velocity = hat_velocity
		hat.angular_velocity = hat_spin


## Holds [param package] against the chest, jointed to the torso so it
## tumbles with it (with a little wobble). Call after knock_down.
func hold(package: Package) -> void:
	if torso == null:
		return
	let_go()
	held = package
	# The torso's middle is the body's.
	hold_offset = Character.carry_offset(package) - _body_home()
	var at := torso.global_transform * Transform3D(Basis.IDENTITY, hold_offset)
	package.global_transform = at
	package.linear_velocity = torso.linear_velocity
	package.angular_velocity = torso.angular_velocity
	var joint := Generic6DOFJoint3D.new()
	add_child(joint)
	joint.global_transform = at
	for axis: String in ["x", "y", "z"]:
		joint.set("angular_limit_%s/upper_angle" % axis, deg_to_rad(HOLD_WOBBLE))
		joint.set("angular_limit_%s/lower_angle" % axis, -deg_to_rad(HOLD_WOBBLE))
	joint.node_a = joint.get_path_to(torso)
	joint.node_b = joint.get_path_to(package)
	_hold_joint = joint
	# Arms round the box.
	for fist_name: String in ["Fist", "FistL"]:
		var fist := torso.get_node_or_null(fist_name) as Node3D
		if fist:
			fist.visible = true
			var side := 1.0 if fist_name == "Fist" else -1.0
			fist.transform = Transform3D(Basis.IDENTITY, hold_offset + Character.hug_reach(package) * side)


## Where the body's middle is on the character when it's standing.
func _body_home() -> Vector3:
	return (_homes[torso.get_node(^"Body")][1] as Transform3D).origin


## Stops holding the package and returns it (or null if there wasn't one).
func let_go() -> RigidBody3D:
	if _hold_joint:
		_hold_joint.queue_free()
		_hold_joint = null
	var package := held
	held = null
	if package and not is_instance_valid(package):
		return null
	return package


## Sets the collision layer and mask of the torso and legs (not the cap).
func set_body_collision(layer: int, mask: int) -> void:
	for body: RigidBody3D in [torso] + _legs:
		if body:
			body.collision_layer = layer
			body.collision_mask = mask


## Mass of the torso and legs together, in kg.
func body_mass() -> float:
	var total := 0.0
	for body: RigidBody3D in [torso] + _legs:
		if body:
			total += body.mass
	return total


## Gives the body that was hit (or the torso) an extra shove.
func shove(collider: Object, velocity_change: Vector3) -> void:
	var body := collider as RigidBody3D
	if body == null or not is_ancestor_of(body):
		body = torso if torso else hat
	if body:
		body.linear_velocity += velocity_change
		body.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 6.0


## True once the torso has nearly stopped moving.
func is_settled(max_speed: float, max_spin: float) -> bool:
	return torso == null or (torso.linear_velocity.length() < max_speed and torso.angular_velocity.length() < max_spin)


## Moves the torso and leg meshes back onto the character and removes their
## bodies. The cap stays where it is.
func stand_up() -> void:
	for joint: Joint3D in _joints:
		joint.queue_free()
	_joints.clear()
	for body: RigidBody3D in [torso] + _legs:
		_return_meshes(body)
		body.queue_free()
	_legs.clear()
	torso = null


## Puts the cap back on the character's head and removes its body.
func pick_up_hat() -> void:
	if hat:
		_return_meshes(hat)
		hat.queue_free()
		hat = null


func _make_body(body_name: String, at: Transform3D, mass: float, material: PhysicsMaterial) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = body_name
	body.mass = mass
	body.physics_material_override = material
	body.collision_layer = Character.CHARACTER_LAYER
	body.collision_mask = 1 | Character.CHARACTER_LAYER
	body.angular_damp = 1.0
	body.set_meta("character", character)
	add_child(body)
	body.global_transform = at.orthonormalized()
	return body


func _add_shape(body: RigidBody3D, shape: Shape3D, at: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = at
	body.add_child(collision)


## Moves a mesh node onto a body, remembering where it came from.
func _carry(mesh: Node3D, body: RigidBody3D) -> void:
	if mesh == null:
		return
	_homes[mesh] = [mesh.get_parent(), mesh.transform]
	mesh.reparent(body, true)


func _return_meshes(body: RigidBody3D) -> void:
	for mesh: Node in body.get_children():
		if _homes.has(mesh):
			var home: Array = _homes[mesh]
			mesh.reparent(home[0], false)
			(mesh as Node3D).transform = home[1]
			_homes.erase(mesh)

extends GameTest
## Ragdoll: a hit knocks the folk down and flings the cap, a second hit while
## down still counts, and the folk gets back up on the ground afterwards.

const CHARACTER := "res://entities/characters/character.tscn"
const PACKAGE := "res://entities/package/package.tscn"

var frame := 0
var world: Node3D
var folk: Character
var bonks := 0
var max_tilt := 0.0
var max_hat_gap := 0.0
var down_frame := -1
var up_frame := -1
var rebonked := false


func run() -> void:
	world = make_world()
	folk = (load(CHARACTER) as PackedScene).instantiate()
	folk.name = "Folk5"
	folk.routine = Character.Routine.STAND
	world.add_child(folk)
	await completed


func _physics_process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	if frame == 5:
		folk.bonked.connect(func(_p: Package, _pt: Vector3, _v: Vector3) -> void: bonks += 1)
		var target := folk.global_position + Vector3.UP
		launch_package_at(target, target + Vector3(-6, 0, 0), 45.0, world)
		return false
	if folk.state == Character.State.DOWN:
		if down_frame < 0:
			down_frame = frame
		var torso: RigidBody3D = folk._ragdoll.torso
		max_tilt = maxf(max_tilt, rad_to_deg(torso.global_basis.y.angle_to(Vector3.UP)))
		if folk._ragdoll.hat:
			max_hat_gap = maxf(max_hat_gap, folk._ragdoll.hat.global_position.distance_to(torso.global_position))
		if frame - down_frame == 20 and not rebonked:
			rebonked = true
			_throw_quick(torso.global_position + torso.linear_velocity * 0.15, Vector3(0, 0.3, 2.5), 0.15)
	elif down_frame >= 0 and up_frame < 0:
		up_frame = frame
	if up_frame < 0 and frame < 600:
		return false
	check("knocked down (frame %d)" % down_frame, down_frame > 0)
	check("tumbled (max tilt %.0f deg)" % max_tilt, max_tilt > 60.0)
	check("cap flew off (max gap %.2f m)" % max_hat_gap, max_hat_gap > 0.8)
	check("second hit while down counted (bonks %d)" % bonks, bonks == 2)
	var down_s := (up_frame - down_frame) / 60.0
	check("got up after %.2f s" % down_s, up_frame > 0 and down_s >= folk.min_down_time and down_s <= folk.max_down_time + 1.6)
	if up_frame > 0:
		var q := PhysicsRayQueryParameters3D.create(folk.global_position + Vector3.UP * 2, folk.global_position + Vector3.DOWN * 3, 1)
		var hit := folk.get_world_3d().direct_space_state.intersect_ray(q)
		var ground_y: float = hit.position.y if hit else -99.0
		check("standing on the ground (gap %.2f)" % (folk.global_position.y - ground_y), absf(folk.global_position.y - ground_y) < 0.15)
		check("meshes back on the character", folk.get_node_or_null("Visual/Body") != null and folk.get_node_or_null("Visual/LegL") != null)
		check("collision back on", folk.collision_layer == Character.CHARACTER_LAYER)
		check("ragdoll bodies gone", folk._ragdoll.torso == null)
	complete()
	return false


## A quick, nearly straight throw that reaches [param target] after
## [param flight] seconds, from [param from_offset] away: fast enough to hit
## the tumbling ragdoll where it's led to be.
func _throw_quick(target: Vector3, from_offset: Vector3, flight: float) -> void:
	var origin := target + from_offset
	var package := add_scene(PACKAGE, origin, world) as Package
	var g := ThrowArc.default_gravity()
	package.launch(origin, (target - origin) / flight + Vector3.UP * 0.5 * g * flight)

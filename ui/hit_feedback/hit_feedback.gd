class_name HitFeedback
extends Node3D
## Makes bonks feel good: a tiny freeze-frame, a camera kick and a burst of
## cardboard bits and dust where the package hit. Running into a character
## with the cart gets a bigger kick and a dust burst; running into a mushroom
## bird gets a kick and a puff of cap flecks and spores. The elf being
## knocked off the cart gets a kick and a dust puff where it lands.

@export var tracker: DeliveryTracker
## Optional: the camera rig to kick on every bonk.
@export var camera_rig: CameraRig
## Optional: the cart, for running into characters.
@export var cart: CartController

@export_group("Freeze-frame")
## Real seconds the game nearly stops on a hit (0 = off).
@export_range(0.0, 0.5, 0.005) var hitstop_time := 0.07
## Game speed during the freeze (0 = full stop).
@export_range(0.0, 1.0, 0.01) var hitstop_speed := 0.05

@export_group("Camera")
## Strength of the camera kick on a hit (0 = off, 1 = full).
@export_range(0.0, 1.0, 0.05) var kick_strength := 0.6
## Strength of the camera kick when the cart runs into a character.
@export_range(0.0, 1.0, 0.05) var ram_kick_strength := 1.0
## Strength of the camera kick when the cart runs into a mushroom bird.
@export_range(0.0, 1.0, 0.05) var bird_kick_strength := 0.8
## Strength of the camera kick when the elf is knocked off the cart.
@export_range(0.0, 1.0, 0.05) var knock_off_kick_strength := 1.0

@export_group("Particles")
## Number of cardboard bits per hit.
@export_range(0, 64) var bit_count := 12
## Number of dust puffs per hit.
@export_range(0, 64) var puff_count := 6
@export var bit_color := Color(0.78, 0.6, 0.4)
@export var puff_color := Color(1.0, 0.97, 0.9)
## Number of cap flecks when the cart runs into a mushroom bird.
@export_range(0, 64) var fleck_count := 10
## Colour of those flecks (the bird's cap).
@export var fleck_color := Color(0.86, 0.16, 0.14)

## Counts freezes, so only the most recent one ends the freeze.
var _hitstop_serial := 0


func _ready() -> void:
	top_level = true
	if tracker:
		tracker.character_bonked.connect(_on_character_bonked)
		tracker.customer_delivered.connect(_on_customer_delivered)
	if cart:
		cart.rammed.connect(_on_cart_rammed)
		cart.rammed_bird.connect(_on_cart_rammed_bird)
		cart.knocked_off.connect(_on_cart_knocked_off)


func _on_character_bonked(_character: Character, at: Vector3) -> void:
	_burst(at)
	if camera_rig:
		camera_rig.kick(kick_strength)
	_hitstop()


## A direct-hit delivery gets the same punch as a bonk.
func _on_customer_delivered(character: Character, at: Vector3, close_enough: bool, _combo: int) -> void:
	if not close_enough:
		_on_character_bonked(character, at)


func _on_cart_rammed(_character: Character, at: Vector3) -> void:
	if puff_count > 0:
		var puff := SphereMesh.new()
		puff.radius = 0.16
		puff.height = 0.32
		puff.radial_segments = 8
		puff.rings = 4
		_emit(at, puff, puff_color, puff_count * 2, 0.55, Vector2(1.5, 3.5), 0.0, Vector2(0.8, 1.8))
	if camera_rig:
		camera_rig.kick(ram_kick_strength)
	_hitstop()


## A puff of spores and red cap flecks, and a camera kick. No freeze-frame:
## it's a stumble, not a score.
func _on_cart_rammed_bird(_bird: MushroomBird, at: Vector3) -> void:
	if fleck_count > 0:
		var fleck := BoxMesh.new()
		fleck.size = Vector3(0.14, 0.04, 0.14)
		_emit(at, fleck, fleck_color, fleck_count, 0.8, Vector2(2.5, 5.0), 9.8, Vector2(0.6, 1.2))
	if puff_count > 0:
		var puff := SphereMesh.new()
		puff.radius = 0.14
		puff.height = 0.28
		puff.radial_segments = 8
		puff.rings = 4
		_emit(at, puff, puff_color, puff_count * 2, 0.5, Vector2(1.2, 3.0), 0.0, Vector2(0.8, 1.6))
	if camera_rig:
		camera_rig.kick(bird_kick_strength)


## A camera kick at once, and a dust puff where the elf hits the road once
## its tumble lands. No freeze-frame.
func _on_cart_knocked_off(_from: Vector3) -> void:
	if camera_rig:
		camera_rig.kick(knock_off_kick_strength)
	if puff_count <= 0:
		return
	var at := cart.elf_landing_position()
	await get_tree().create_timer(cart.knock_off_fall_time, false).timeout
	if not is_inside_tree():
		return
	var puff := SphereMesh.new()
	puff.radius = 0.16
	puff.height = 0.32
	puff.radial_segments = 8
	puff.rings = 4
	_emit(at, puff, puff_color, puff_count * 2, 0.55, Vector2(1.0, 2.5), 0.0, Vector2(0.8, 1.8))


func _hitstop() -> void:
	if hitstop_time <= 0.0:
		return
	_hitstop_serial += 1
	var serial := _hitstop_serial
	Engine.time_scale = hitstop_speed
	# A timer that ignores the time scale, so it ends on real time.
	await get_tree().create_timer(hitstop_time, true, false, true).timeout
	# A later hit restarts the freeze; only the last one ends it.
	if serial == _hitstop_serial:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _burst(at: Vector3) -> void:
	if bit_count > 0:
		var bit := BoxMesh.new()
		bit.size = Vector3(0.12, 0.03, 0.09)
		_emit(at, bit, bit_color, bit_count, 0.9, Vector2(3.0, 6.0), 9.8, Vector2(0.6, 1.2))
	if puff_count > 0:
		var puff := SphereMesh.new()
		puff.radius = 0.12
		puff.height = 0.24
		puff.radial_segments = 8
		puff.rings = 4
		_emit(at, puff, puff_color, puff_count, 0.45, Vector2(1.0, 2.5), 0.0, Vector2(0.8, 1.6))


## One-shot burst of [param amount] meshes, removed when it's done.
func _emit(at: Vector3, mesh: Mesh, color: Color, amount: int, lifetime: float,
		speed: Vector2, gravity: float, size: Vector2) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(mesh as PrimitiveMesh).material = material
	var particles := CPUParticles3D.new()
	particles.mesh = mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = speed.x
	particles.initial_velocity_max = speed.y
	particles.gravity = Vector3.DOWN * gravity
	particles.angular_velocity_min = -720.0
	particles.angular_velocity_max = 720.0
	particles.particle_flag_align_y = false
	particles.scale_amount_min = size.x
	particles.scale_amount_max = size.y
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	particles.color_ramp = fade
	# Local coordinates plus a fixed box around the hit point: in world
	# coordinates the renderer culls the burst as if it sat at the world
	# origin, so it vanishes once the camera has passed that point. The node
	# never moves, so local and world look the same.
	particles.local_coords = true
	particles.custom_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	add_child(particles)
	particles.global_position = at
	particles.emitting = true
	particles.finished.connect(particles.queue_free)

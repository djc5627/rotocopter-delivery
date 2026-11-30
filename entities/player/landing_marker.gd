class_name LandingMarker
extends Node3D
## Aim arrow shown while the Thrower is charging.
##
## A flat arrow runs from beside the cart to where the package will land, with
## a small ring at the landing spot. Seen from above, a thrown package travels
## in a straight line (only gravity acts on it, and that pulls straight down),
## so the arrow is the package's true path from above. It angles forward
## because the package keeps the cart's forward speed.
##
## It traces the same ThrowArc the package will fly, so it follows hills and
## stops on anything in the way. Must come after the Thrower in the tree, so it
## reads this frame's charge.

@export var thrower: Thrower
## Physics layers to land on. Keep this the same as Package.landing_mask.
@export_flags_3d_physics var landing_mask := 1 | 8

@export_group("Arrow")
## Width of the arrow's shaft, in metres.
@export_range(0.02, 2.0, 0.01) var shaft_width := 0.22
## Length and width of the arrowhead.
@export_range(0.05, 3.0, 0.05) var head_length := 0.8
@export_range(0.05, 3.0, 0.05) var head_width := 0.7
## Gap between the cart's side and the start of the arrow.
@export_range(0.0, 3.0, 0.05) var start_gap := 0.35
## How far above the ground the arrow floats, to avoid z-fighting.
@export_range(0.0, 0.5, 0.005) var lift := 0.05
## Arrow colour normally.
@export var aim_color := Color(1.0, 0.84, 0.3, 0.9)
## Arrow colour when it's on the mailbox of a home that wants a package.
@export var perfect_color := Color(0.4, 1.0, 0.45, 0.95)

@export_group("Landing ring")
## Size of the ring at the landing spot.
@export_range(0.1, 3.0, 0.05) var ring_size := 0.9
## Size change of the ring's gentle pulse (0 = none).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.12
## Pulses per second.
@export_range(0.0, 10.0, 0.1) var pulse_rate := 4.0

const FLAT_THICKNESS := 0.02

## Where the package would land if released now (valid while visible).
var landing_point := Vector3.ZERO
## True while the throw would land in the mailbox of a home that wants it.
var on_wanted_mailbox := false

var _pulse_phase := 0.0

@onready var _shaft: MeshInstance3D = $Shaft
@onready var _head: MeshInstance3D = $Head
@onready var _ring: Node3D = $Ring
# Shared by every part of the arrow, so one colour change tints them all.
@onready var _material: StandardMaterial3D = (_shaft.mesh as PrimitiveMesh).material


func _ready() -> void:
	# Placed in world space, so it doesn't ride along with the cart.
	top_level = true
	global_transform = Transform3D.IDENTITY
	visible = false


func _process(delta: float) -> void:
	var state := thrower.launch_state() if thrower else {}
	if state.is_empty():
		visible = false
		_pulse_phase = 0.0
		return
	var hit := ThrowArc.trace(get_world_3d().direct_space_state, state.origin, state.velocity,
			ThrowArc.default_gravity(), landing_mask)
	if hit.is_empty():
		visible = false
		return
	visible = true
	landing_point = hit.position
	var zone := hit.collider as DeliveryZone
	var home: Home = zone.get_home() if zone else null
	on_wanted_mailbox = home != null and home.wants_package()
	_material.albedo_color = perfect_color if on_wanted_mailbox else aim_color
	_pulse_phase = fmod(_pulse_phase + TAU * pulse_rate * delta, TAU)

	# Start beside the cart at road height, in line with the package's path.
	var cart := thrower.cart
	var origin: Vector3 = state.origin
	var flat_path := Vector3(landing_point.x - origin.x, 0.0, landing_point.z - origin.z)
	var start := Vector3(origin.x, cart.global_position.y, origin.z) + flat_path.normalized() * start_gap
	_place_arrow(start + Vector3.UP * lift, landing_point + Vector3.UP * lift)

	# A mailbox zone is an invisible box, so lie flat there instead of on its side.
	var normal: Vector3 = Vector3.UP if hit.collider is DeliveryZone else hit.normal
	var size := ring_size * (1.0 + sin(_pulse_phase) * pulse_amount)
	_ring.global_transform = Transform3D(_basis_on(normal).scaled(Vector3.ONE * size),
			landing_point + normal * lift)


## Lays the shaft and head flat from start to the tip at end.
func _place_arrow(start: Vector3, end: Vector3) -> void:
	var span := end - start
	var length := span.length()
	if length < 0.01:
		_shaft.visible = false
		_head.visible = false
		return
	var forward := span / length
	var across := Vector3.UP.cross(forward)
	across = Vector3.RIGHT if across.length_squared() < 0.0001 else across.normalized()
	var up := forward.cross(across)

	# The head keeps its size; a very short arrow is all head.
	var head := minf(head_length, length)
	_head.visible = true
	# PrismMesh: triangle in its XY plane with the point at +Y.
	_head.global_transform = Transform3D(
			Basis(across * head_width, forward * head, -up * FLAT_THICKNESS),
			end - forward * head * 0.5)

	var shaft_length := length - head
	_shaft.visible = shaft_length > 0.01
	if _shaft.visible:
		_shaft.global_transform = Transform3D(
				Basis(across * shaft_width, up * FLAT_THICKNESS, forward * shaft_length),
				start + forward * shaft_length * 0.5)


## A basis whose up axis is the surface normal.
func _basis_on(normal: Vector3) -> Basis:
	var up := normal.normalized()
	var forward := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var right := forward.cross(up).normalized()
	return Basis(right, up, right.cross(up))

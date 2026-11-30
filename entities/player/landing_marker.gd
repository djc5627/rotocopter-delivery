class_name LandingMarker
extends Node3D
## Ring on the ground showing where the package will land if released now.
##
## Visible only while the Thrower is charging. It traces the same ThrowArc the
## package will fly, so it follows hills and stops on anything in the way.
## Must come after the Thrower in the tree, so it reads this frame's charge.

@export var thrower: Thrower
## Physics layers to land on. Keep this the same as Package.landing_mask.
@export_flags_3d_physics var landing_mask := 1 | 8
## How far above the hit surface the ring floats, to avoid z-fighting.
@export_range(0.0, 0.2, 0.005) var surface_lift := 0.03
## Size change of the gentle pulse (0 = none).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.12
## Pulses per second.
@export_range(0.0, 10.0, 0.1) var pulse_rate := 4.0
## Ring size at no charge and at full charge.
@export_range(0.1, 3.0, 0.05) var min_size := 1.4
@export_range(0.1, 3.0, 0.05) var max_size := 2.0

var _pulse_phase := 0.0


func _ready() -> void:
	# Placed in world space, so it doesn't ride along with the cart.
	top_level = true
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
	_pulse_phase = fmod(_pulse_phase + TAU * pulse_rate * delta, TAU)
	var size := lerpf(min_size, max_size, thrower.charge) * (1.0 + sin(_pulse_phase) * pulse_amount)
	# A mailbox zone is an invisible box, so lie flat there instead of on its side.
	var normal: Vector3 = Vector3.UP if hit.collider is DeliveryZone else hit.normal
	global_transform = Transform3D(_basis_on(normal).scaled(Vector3.ONE * size),
			hit.position + normal * surface_lift)


## A basis whose up axis is the surface normal.
func _basis_on(normal: Vector3) -> Basis:
	var up := normal.normalized()
	var forward := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var right := forward.cross(up).normalized()
	return Basis(right, up, right.cross(up))

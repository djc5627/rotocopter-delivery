class_name Balloon
extends RigidBody3D
## A Hollow Post delivery balloon that pops out of a package on a rope.
##
## inflate() grows it out of the top of the package it's tied to, following
## that package while it inflates (frozen, moved by script). lift_off() then
## makes it a real body tied to the package by a joint at the knot. It
## shoots up (launch_speed, with the load yanked up behind it), then
## settles into a fast climb, drifting towards drift_direction (where the Old Clock is) and carrying
## whatever hangs from the package. The rope is a thin mesh stretched from
## the knot to the package every frame.

## Emitted once the balloon is fully inflated.
signal inflated

## Envelope colours, one picked at random per balloon.
@export var colors: Array[Color] = [
	Color(1.0, 0.82, 0.25), Color(1.0, 0.5, 0.62), Color(0.5, 0.78, 1.0), Color(1.0, 0.6, 0.3),
]
## Metres of rope between the knot and the package.
@export_range(0.2, 5.0, 0.05) var rope_length := 1.3
## Seconds to inflate.
@export_range(0.05, 3.0, 0.05) var inflate_time := 0.6

@export_group("Lift")
## Upward speed the balloon shoots off at, in m/s.
@export_range(0.0, 60.0, 0.5) var launch_speed := 18.0
## Share of launch_speed the load starts with: lower yanks it up harder.
@export_range(0.0, 1.0, 0.05) var launch_load_share := 0.55
## Extra climb speed right after launch, fading away (m/s) ...
@export_range(0.0, 40.0, 0.5) var launch_boost := 12.0
## ... over about this many seconds.
@export_range(0.05, 5.0, 0.05) var launch_decay := 0.9
## Speed it keeps climbing at once the launch has faded, in m/s.
@export_range(0.0, 20.0, 0.1) var rise_speed := 6.0
## Sideways drift speed, in m/s.
@export_range(0.0, 10.0, 0.1) var drift_speed := 2.0
## World direction the balloons drift in (towards the Old Clock).
@export var drift_direction := Vector3(0.3, 0.0, -1.0)
## How quickly it gets up to those speeds (higher is stiffer).
@export_range(0.1, 20.0, 0.1) var response := 2.5
## A slow wobble side to side while rising, in m/s.
@export_range(0.0, 3.0, 0.05) var sway := 0.5

var _anchor: Node3D
var _inflate_left := 0.0
var _inflating := false
var _lifting := false
## Mass hanging from the balloon (the package and whoever holds it), in kg.
var _load_mass := 0.0
var _lift_time := 0.0
var _joint: PinJoint3D

@onready var _visual: Node3D = $Visual
@onready var _knot: Node3D = $Visual/Knot
@onready var _rope: MeshInstance3D = $Rope


func _ready() -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	var envelope := $Visual/Envelope as MeshInstance3D
	var material := (envelope.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	material.albedo_color = colors.pick_random()
	envelope.material_override = material
	_rope.top_level = true
	_visual.scale = Vector3.ONE * 0.05


## Starts inflating out of [param anchor] (the package), tied to it.
func inflate(anchor: Node3D) -> void:
	_anchor = anchor
	_inflating = true
	_inflate_left = inflate_time
	_follow(0.0)


## Lets go of the ground: becomes a body tied to the package at the knot,
## lifting [param load_mass] kg (the package and whoever holds it).
func lift_off(load_mass: float) -> void:
	_inflating = false
	_lifting = true
	_load_mass = load_mass
	freeze = false
	gravity_scale = 0.0
	lock_rotation = true
	linear_velocity = Vector3.UP * launch_speed
	var package := _anchor as PhysicsBody3D
	if package == null:
		return
	_joint = PinJoint3D.new()
	add_child(_joint)
	_joint.global_position = _knot.global_position
	_joint.node_a = _joint.get_path_to(self)
	_joint.node_b = _joint.get_path_to(package)


func is_lifting() -> bool:
	return _lifting


## The point on the package the rope is tied to.
func anchor_point() -> Vector3:
	return _anchor.global_position + Vector3.UP * 0.14 if is_instance_valid(_anchor) else global_position


func _physics_process(delta: float) -> void:
	if _inflating:
		_inflate_left -= delta
		var t := clampf(1.0 - _inflate_left / inflate_time, 0.0, 1.0)
		_follow(t)
		if _inflate_left <= 0.0:
			_inflating = false
			inflated.emit()
	elif _lifting:
		_lift(delta)
	_update_rope()


## Pushes towards the rise and drift speeds, holding up its load.
func _lift(delta: float) -> void:
	_lift_time += delta
	var total := mass + _load_mass
	var drift := Vector3(drift_direction.x, 0.0, drift_direction.z).normalized() * drift_speed
	var wobble := Vector3(sin(_lift_time * 1.3), 0.0, cos(_lift_time * 0.9)) * sway
	var climb := rise_speed + launch_boost * exp(-_lift_time / launch_decay)
	var target := drift * minf(_lift_time * 0.5, 1.0) + wobble + Vector3.UP * climb
	var force := (target - linear_velocity) * response * total
	force.y += total * ThrowArc.default_gravity()
	apply_central_force(force)


## Grows and rises out of the package; [param t] is 0 to 1.
func _follow(t: float) -> void:
	# Overshoot a little, like a balloon popping out to full size.
	var size := ease_out_back(t)
	_visual.scale = Vector3.ONE * maxf(size, 0.05)
	var sway := Vector3(sin(t * 9.0), 0.0, cos(t * 7.0)) * 0.08 * t
	global_position = anchor_point() + Vector3.UP * (rope_length * t + 0.9 * size) + sway


## Stretches the rope from the knot down to the package.
func _update_rope() -> void:
	var top := _knot.global_position
	var bottom := anchor_point()
	var length := top.distance_to(bottom)
	_rope.visible = length > 0.05
	if not _rope.visible:
		return
	var up := (top - bottom) / length
	var side := up.cross(Vector3.FORWARD)
	if side.length_squared() < 0.001:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var basis := Basis(side, up, side.cross(up)).scaled_local(Vector3(1.0, length, 1.0))
	_rope.global_transform = Transform3D(basis, (top + bottom) * 0.5)


static func ease_out_back(t: float) -> float:
	var c := 1.70158
	return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)

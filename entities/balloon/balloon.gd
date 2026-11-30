class_name Balloon
extends RigidBody3D
## A Hollow Post delivery balloon that pops out of a package on a rope.
##
## inflate() grows it out of the top of the package it's tied to, following
## that package while it inflates (frozen, moved by script). The rope is a
## thin mesh stretched from the knot to the package every frame.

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

var _anchor: Node3D
var _inflate_left := 0.0
var _inflating := false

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
	_update_rope()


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

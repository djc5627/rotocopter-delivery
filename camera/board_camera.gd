class_name BoardCamera
extends Node3D
## Camera for the greybox board, looking down at a fixed three-quarter angle.
##
## Its own origin is the board's centre, and it stays put: only the Camera3D
## child moves. Two modes, switched with the camera_mode action:
## WHOLE_BOARD frames the whole board rectangle as tightly as the viewport's
## aspect ratio allows (worked out again when the window is resized);
## ZOOM_TO_FIT follows the middle of the elves (group "players") and moves
## in or out to keep them all on screen.

enum Mode { WHOLE_BOARD, ZOOM_TO_FIT }

## Size of the board's ground rectangle (x by z), centred on this node.
@export var board_size := Vector2(24, 18)

@export_group("Angle")
## Degrees down from horizontal.
@export_range(5.0, 90.0, 0.5) var pitch := 55.0
## Degrees; 0 looks along -Z, from the near side.
@export_range(-180.0, 180.0, 0.5) var yaw := 0.0
## Vertical field of view, in degrees.
@export_range(10.0, 120.0, 0.5) var fov := 40.0

@export_group("Whole board")
## Room left around the board rectangle, in metres.
@export_range(0.0, 10.0, 0.1) var margin := 1.0

@export_group("Zoom to fit")
## Room kept around each elf, in metres.
@export_range(0.0, 20.0, 0.1) var fit_margin := 3.0
## Closest the camera gets to its look-at point, in metres.
@export_range(1.0, 100.0, 0.5) var min_distance := 10.0
## How quickly it follows (higher is tighter).
@export_range(0.1, 40.0, 0.1) var follow_sharpness := 4.0

var mode := Mode.WHOLE_BOARD
## Whether the tilt-shift blur is on. The blur itself isn't built yet.
var tilt_shift_on := false

## Where the camera looks, in this node's local space.
var _look := Vector3.ZERO
## Camera's distance from _look.
var _distance := 0.0
var _has_snapped := false

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	# Run after the elves have moved this frame.
	process_priority = 10
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_update(0.0)


func _process(delta: float) -> void:
	_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_mode"):
		mode = Mode.ZOOM_TO_FIT if mode == Mode.WHOLE_BOARD else Mode.WHOLE_BOARD
		get_viewport().set_input_as_handled()


## Distance from the board's centre that fits the whole board rectangle
## (plus margin) on screen, at the viewport's current aspect ratio.
func whole_board_distance() -> float:
	var half := board_size * 0.5 + Vector2(margin, margin)
	var points: Array[Vector3] = [
		Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y),
		Vector3(-half.x, 0, half.y), Vector3(half.x, 0, half.y),
	]
	return _fit_distance(points)


## Where the camera looks, in world space.
func look_point() -> Vector3:
	return global_transform * _look


## The camera's current distance from its look-at point.
func view_distance() -> float:
	return _distance


func _update(delta: float) -> void:
	camera.fov = fov
	var whole := whole_board_distance()
	var want_look := Vector3.ZERO
	var want_distance := whole
	if mode == Mode.ZOOM_TO_FIT:
		var players := _player_points()
		if not players.is_empty():
			var middle := Vector3.ZERO
			for p in players:
				middle += p
			middle /= players.size()
			var half := board_size * 0.5
			want_look = Vector3(clampf(middle.x, -half.x, half.x), 0.0, clampf(middle.z, -half.y, half.y))
			var points: Array[Vector3] = []
			for p in players:
				for offset: Vector3 in [Vector3(-fit_margin, 0, -fit_margin), Vector3(fit_margin, 0, -fit_margin),
						Vector3(-fit_margin, 0, fit_margin), Vector3(fit_margin, 0, fit_margin)]:
					points.append(Vector3(p.x, 0.0, p.z) + offset - want_look)
			want_distance = clampf(_fit_distance(points), minf(min_distance, whole), whole)

	if not _has_snapped:
		_look = want_look
		_distance = want_distance
		_has_snapped = true
	elif mode == Mode.WHOLE_BOARD:
		# Fixed: jump straight to the framing (it only changes with the window).
		_look = want_look
		_distance = want_distance
	else:
		var t := 1.0 - exp(-follow_sharpness * delta)
		_look = _look.lerp(want_look, t)
		_distance = minf(lerpf(_distance, want_distance, t), whole)

	var view := _view_basis()
	camera.transform = Transform3D(view, _look + view.z * _distance)


## Rotation looking down at pitch, turned by yaw (its -Z is the view line).
func _view_basis() -> Basis:
	return Basis.from_euler(Vector3(-deg_to_rad(pitch), deg_to_rad(yaw), 0.0))


## Smallest distance back along the view line (from the look-at point) at
## which every point in [param points] (local, relative to the look-at point)
## is on screen.
func _fit_distance(points: Array[Vector3]) -> float:
	var view := _view_basis()
	var right := view.x
	var up := view.y
	var forward := -view.z
	var size := get_viewport().get_visible_rect().size
	var aspect := size.x / size.y if size.y > 0.0 else 16.0 / 9.0
	var tan_v := tan(deg_to_rad(fov) * 0.5)
	var tan_h := tan_v * aspect
	var distance := 0.0
	for p in points:
		var depth := p.dot(forward)
		distance = maxf(distance, absf(p.dot(right)) / tan_h - depth)
		distance = maxf(distance, absf(p.dot(up)) / tan_v - depth)
	return distance


## Positions of the elves in this node's local space.
func _player_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var inverse := global_transform.affine_inverse()
	for node in get_tree().get_nodes_in_group("players"):
		if node is Node3D:
			points.append(inverse * (node as Node3D).global_position)
	return points

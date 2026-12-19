class_name BoardCamera
extends Node3D
## Camera for the greybox board, looking down at a fixed three-quarter angle.
##
## Its own origin is the board's centre, and it stays put: only the Camera3D
## child moves. Two modes, switched with the camera_mode action:
## WHOLE_BOARD looks at focus, zoom times closer than the distance that frames
## the whole board_size rectangle at the viewport's aspect ratio (worked out
## again when the window is resized), so above 1 the board's edges are cropped;
## ZOOM_TO_FIT follows the middle of the elves (group "players") and moves
## in or out to keep them all on screen.
##
## The tilt_shift action toggles a depth-of-field blur (a
## CameraAttributesPractical on the Camera3D) that keeps a band either side of
## the look-at point sharp. The aim_assist action switches every elf's soft
## lock on or off (SoftLock.enabled). A label in the top-left shows the settings.
##
## Both sticks pressed in together (L3 + R3) is RunDebugSkip's chord, so it
## mustn't change either setting: a stick press (L3 or R3) while the other
## stick is already held on the same controller is ignored, and the first
## stick's toggle is undone.

enum Mode { WHOLE_BOARD, ZOOM_TO_FIT }

## Size of the board's ground rectangle (x by z), centred on this node.
@export var board_size := Vector2(24, 18)

@export_group("Angle")
## Degrees down from horizontal.
@export_range(5.0, 90.0, 0.5) var pitch := 65.0
## Degrees; 0 looks along -Z, from the near side.
@export_range(-180.0, 180.0, 0.5) var yaw := 0.0
## Vertical field of view, in degrees.
@export_range(10.0, 120.0, 0.5) var fov := 40.0

@export_group("Whole board")
## Room left around the board rectangle, in metres.
@export_range(0.0, 10.0, 0.1) var margin := 1.0
## How much closer than the whole-board framing it sits: 1 frames the whole
## board_size rectangle; above 1 everything is bigger and the edges are cropped.
@export_range(0.5, 3.0, 0.01) var zoom := 1.19
## Where on the board (x, z, in metres from its centre) the whole-board view
## looks; negative z moves the view up the board, towards the far side.
@export var focus := Vector2(0, -1.5)

@export_group("Zoom to fit")
## Room kept around each elf, in metres.
@export_range(0.0, 20.0, 0.1) var fit_margin := 3.0
## Closest the camera gets to its look-at point, in metres.
@export_range(1.0, 100.0, 0.5) var min_distance := 10.0
## How quickly it follows (higher is tighter).
@export_range(0.1, 40.0, 0.1) var follow_sharpness := 4.0

@export_group("Tilt-shift")
## How far either side of the look-at point stays sharp, in metres.
@export_range(0.5, 50.0, 0.1) var tilt_shift_band := 6.0
## Strength of the blur.
@export_range(0.0, 1.0, 0.01) var tilt_shift_amount := 0.12
## Distance over which the blur fades in past each edge of the sharp band,
## in metres.
@export_range(0.0, 50.0, 0.1) var tilt_shift_transition := 4.0

@export_group("")
## Shows the settings label in the top-left corner.
@export var show_label := true:
	set(value):
		show_label = value
		if is_node_ready():
			label.visible = value

var mode := Mode.WHOLE_BOARD
## Whether the tilt-shift blur is on.
var tilt_shift_on := false

## Where the camera looks, in this node's local space.
var _look := Vector3.ZERO
## Camera's distance from _look.
var _distance := 0.0
var _has_snapped := false
## Sticks held per controller: device -> {button index: the action its press
## toggled (&"" once undone or if it toggled nothing)}.
var _sticks_held := {}

@onready var camera: Camera3D = $Camera3D
@onready var label: Label = $Overlay/Label
## The camera's own attributes, holding the tilt-shift blur. Replaces any
## WorldEnvironment camera attributes for this camera.
var attributes: CameraAttributesPractical


func _ready() -> void:
	# Run after the elves have moved this frame.
	process_priority = 10
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	if camera.attributes is CameraAttributesPractical:
		attributes = camera.attributes.duplicate()
	else:
		attributes = CameraAttributesPractical.new()
	camera.attributes = attributes
	label.visible = show_label
	_update(0.0)
	_refresh_label()


func _process(delta: float) -> void:
	_update(delta)


func _unhandled_input(event: InputEvent) -> void:
	var stick := _stick_button(event)
	if stick >= 0:
		var joy := event as InputEventJoypadButton
		var held: Dictionary = _sticks_held.get_or_add(joy.device, {})
		if not joy.pressed:
			held.erase(stick)
		else:
			var other := JOY_BUTTON_RIGHT_STICK if stick == JOY_BUTTON_LEFT_STICK else JOY_BUTTON_LEFT_STICK
			if held.has(other):
				# The L3 + R3 chord: ignore this press, undo the first's toggle.
				held[stick] = &""
				_undo_toggle(held[other])
				held[other] = &""
				get_viewport().set_input_as_handled()
				return
			held[stick] = &""
			if event.is_action_pressed("aim_assist"):
				held[stick] = &"aim_assist"
			elif event.is_action_pressed("tilt_shift"):
				held[stick] = &"tilt_shift"
	if event.is_action_pressed("camera_mode"):
		mode = Mode.ZOOM_TO_FIT if mode == Mode.WHOLE_BOARD else Mode.WHOLE_BOARD
		_refresh_label()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("aim_assist"):
		SoftLock.enabled = not SoftLock.enabled
		_refresh_label()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("patience"):
		set_patience(not patience_on())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tilt_shift"):
		_toggle_tilt_shift()
		get_viewport().set_input_as_handled()


## The stick button (L3 or R3) of a joypad button [param event], or -1.
func _stick_button(event: InputEvent) -> int:
	var joy := event as InputEventJoypadButton
	if joy and (joy.button_index == JOY_BUTTON_LEFT_STICK or joy.button_index == JOY_BUTTON_RIGHT_STICK):
		return joy.button_index
	return -1


func _toggle_tilt_shift() -> void:
	tilt_shift_on = not tilt_shift_on
	_update_blur()
	_refresh_label()


## Toggles [param action]'s setting back (aim_assist or tilt_shift).
func _undo_toggle(action: StringName) -> void:
	if action == &"aim_assist":
		SoftLock.enabled = not SoftLock.enabled
		_refresh_label()
	elif action == &"tilt_shift":
		_toggle_tilt_shift()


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
	var want_look := Vector3(focus.x, 0.0, focus.y)
	var want_distance := whole / maxf(zoom, 0.01)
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
	_update_blur()


## Points the depth-of-field blur at the band around the look-at point.
func _update_blur() -> void:
	attributes.dof_blur_far_enabled = tilt_shift_on
	attributes.dof_blur_near_enabled = tilt_shift_on
	attributes.dof_blur_amount = tilt_shift_amount
	attributes.dof_blur_far_distance = _distance + tilt_shift_band
	attributes.dof_blur_far_transition = tilt_shift_transition
	var near := maxf(_distance - tilt_shift_band, 0.1)
	attributes.dof_blur_near_distance = near
	attributes.dof_blur_near_transition = minf(tilt_shift_transition, near)


func _refresh_label() -> void:
	var mode_name := "whole board" if mode == Mode.WHOLE_BOARD else "zoom to fit"
	label.text = "Camera: %s · Tilt-shift: %s · Aim assist: %s · Patience: %s\n(Select / C: camera, R3 / T: tilt-shift, L3 / L: aim assist, D-pad up / P: patience)" % [
			mode_name, "on" if tilt_shift_on else "off", "on" if SoftLock.enabled else "off",
			"on" if patience_on() else "off"]


## True if customers' patience counts down (the first CustomerSpawner's
## patience_enabled; true with no spawner).
func patience_on() -> bool:
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var spawner := node as CustomerSpawner
		if spawner:
			return spawner.patience_enabled
	return true


## Turns customers' patience on or off on every CustomerSpawner.
func set_patience(on: bool) -> void:
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var spawner := node as CustomerSpawner
		if spawner:
			spawner.patience_enabled = on
	_refresh_label()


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

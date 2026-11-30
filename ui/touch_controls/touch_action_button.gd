@tool
class_name TouchActionButton
extends Control
## A round on-screen button that holds an input action down while touched.
##
## It presses [member action] when a finger lands inside the circle and
## releases it when that same finger lifts, even if the finger has slid off
## the button in between (so hold-to-charge isn't cut short by a wobbly
## thumb). Works alongside other touches (multi-touch).

## Input action held while the button is touched.
@export var action: StringName = &""
## Which way the arrow on the button points: -1 left, 1 right.
@export_range(-1, 1, 2) var arrow_direction := -1:
	set(value):
		arrow_direction = value
		queue_redraw()
@export var fill_color := Color(1, 1, 1, 0.22)
@export var pressed_fill_color := Color(1, 0.85, 0.3, 0.55)
@export var outline_color := Color(1, 1, 1, 0.6)

## Index of the finger holding the button, or -1.
var _finger := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_held() -> bool:
	return _finger != -1


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed and _finger == -1 and _contains(touch.position):
		_finger = touch.index
		Input.action_press(action)
		queue_redraw()
	elif not touch.pressed and touch.index == _finger:
		_release()


func _notification(what: int) -> void:
	# Don't leave the action stuck down if the button is hidden or removed.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() and _finger != -1:
		_release()
	elif what == NOTIFICATION_EXIT_TREE and _finger != -1:
		_release()


func _release() -> void:
	_finger = -1
	if not Engine.is_editor_hint():
		Input.action_release(action)
	queue_redraw()


func _contains(screen_position: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_position
	return local.distance_to(size * 0.5) <= minf(size.x, size.y) * 0.5


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	draw_circle(center, radius, pressed_fill_color if is_held() else fill_color)
	draw_arc(center, radius - 2.0, 0.0, TAU, 48, outline_color, 4.0, true)
	# An arrow showing which side it throws to.
	var r := radius * 0.38
	var d := float(arrow_direction)
	var tip := center + Vector2(d * r, 0.0)
	draw_colored_polygon(PackedVector2Array([
		tip,
		center + Vector2(-d * r * 0.6, -r * 0.8),
		center + Vector2(-d * r * 0.6, r * 0.8),
	]), outline_color)

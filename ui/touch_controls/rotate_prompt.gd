@tool
class_name RotatePrompt
extends Control
## Full-screen "turn your phone sideways" message, shown by BoardTouchControls
## while a phone is held upright. Draws a phone outline that tips over to
## landscape and back, above the label child.

@export var background := Color(0.1, 0.09, 0.13, 0.94)
@export var icon_color := Color(1, 1, 1, 0.9)
## Phone outline size (portrait), in pixels. Upright the game is squeezed
## into a narrow screen, so this has to be big to read.
@export var phone_size := Vector2(190, 330)

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background)
	# Hold upright, tip over to sideways, hold, tip back: a 3 s loop.
	var t := fmod(_time, 3.0)
	var turn := smoothstep(0.6, 1.3, t) * (1.0 - smoothstep(2.3, 2.9, t))
	var center := size * Vector2(0.5, 0.42)
	draw_set_transform(center, -turn * PI * 0.5)
	var rect := Rect2(-phone_size * 0.5, phone_size)
	var line := phone_size.x * 0.08
	draw_rect(rect, icon_color, false, line)
	# Speaker slot and home bar, so it reads as a phone.
	var w := phone_size.x
	var h := phone_size.y
	draw_line(Vector2(-w * 0.18, -h * 0.5 + w * 0.2), Vector2(w * 0.18, -h * 0.5 + w * 0.2), icon_color, line * 0.7)
	draw_line(Vector2(-w * 0.24, h * 0.5 - w * 0.2), Vector2(w * 0.24, h * 0.5 - w * 0.2), icon_color, line * 0.7)
	draw_set_transform(Vector2.ZERO)

class_name CloudWipe
extends Control
## White clouds that close over the whole screen and clear again. [member amount] 0 is
## clear and 1 is all white.

const COLUMNS := 7
const CLOUDS := COLUMNS * 2
## The game's base size: the clouds are sized for it, and grow with a bigger screen.
const BASE := Vector2(1152.0, 648.0)
const PUFF := Vector2(190.0, 170.0)

var amount := 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		visible = value > 0.0
		if value != amount:
			amount = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func _draw() -> void:
	var fit := size / BASE
	var up := smoothstep(0.0, 1.0, amount)
	for i in CLOUDS:
		var back := i >= COLUMNS
		var uneven := 0.8 + 0.2 * fposmod(sin(i * 127.1) * 43758.5, 1.0)
		var at := Vector2((i % COLUMNS) * 200.0 + (90.0 if back else 0.0),
				BASE.y - BASE.y * 1.45 * up * uneven + (380.0 if back else 140.0))
		draw_set_transform(at * fit, 0.0, PUFF * fit * minf(1.0, amount * 3.0))
		draw_circle(Vector2.ZERO, 1.0, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if amount >= 0.99:
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

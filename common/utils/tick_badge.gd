class_name TickBadge
extends RefCounted
## Draws a white tick in a round badge: on the bubble of a box somebody wants, and on what
## the evening's shop has sold. Static only: never instanced.

## The tick's corners, as shares of the badge's radius from its middle.
const TICK: Array[Vector2] = [Vector2(-0.52, 0.04), Vector2(-0.14, 0.42), Vector2(0.54, -0.38)]


## Draws a tick in a round badge on [param canvas]: [param radius] from
## [param middle] in [param badge], with a border [param border] wide round it.
static func draw(canvas: CanvasItem, middle: Vector2, radius: float, badge: Color, tick: Color,
		line_width: float, border: float, border_tint: Color) -> void:
	if border > 0.0:
		canvas.draw_circle(middle, radius + border, border_tint, true, -1.0, true)
	canvas.draw_circle(middle, radius, badge, true, -1.0, true)
	var line := PackedVector2Array()
	for point: Vector2 in TICK:
		line.append(middle + point * radius)
	canvas.draw_polyline(line, tick, line_width, true)

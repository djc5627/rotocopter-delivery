class_name DayDial
extends Control
## The HUD's round clock: a disc that empties clockwise from the top as the day goes, with
## the day's name on it ("Wed"). While the clock stands still it's ice blue, with the seconds
## that lasts for instead (freeze_seconds). Drawn in code. It never catches mouse or touch input.

## The share of the day still to come: 1 is a full disc, 0 an empty one.
var left := 1.0:
	set(value):
		if value == left:
			return
		left = value
		queue_redraw()
## Whether the disc is in low_color: the day's nearly over.
var is_low := false:
	set(value):
		if value == is_low:
			return
		is_low = value
		queue_redraw()
## Whole seconds the clock still stands still for. 0: it goes on.
var freeze_seconds := 0:
	set(value):
		if value == freeze_seconds:
			return
		freeze_seconds = value
		queue_redraw()
var text := "":
	set(value):
		if value == text:
			return
		text = value
		queue_redraw()

@export var disc_color := Color(1.0, 0.8, 0.35)
@export var low_color := Color(0.95, 0.32, 0.27)
@export var ice_color := PatienceColors.ICE
## Where the disc has emptied.
@export var empty_color := Color(0.36, 0.32, 0.42)
@export var edge_color := Color(0.15, 0.12, 0.18)
## Thickness of the dark edge, in pixels.
@export_range(0.0, 20.0, 0.5) var edge_width := 5.0
@export var text_color := Color(1.0, 0.97, 0.9)
@export_range(8, 64, 1) var font_size := 19
## The size of the seconds while it stands still.
@export_range(8, 64, 1) var freeze_font_size := 32
@export_range(0, 32, 1) var outline_size := 7


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var middle := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	var inside := radius - edge_width
	draw_circle(middle, radius, edge_color, true, -1.0, true)
	draw_circle(middle, inside, empty_color, true, -1.0, true)
	var color := low_color if is_low else disc_color
	_draw_disc(middle, inside, ice_color if freeze_seconds > 0 else color)
	# Over the disc's rim, so that's smooth.
	draw_arc(middle, inside + edge_width * 0.5 - 0.5, 0.0, TAU, 64, edge_color, edge_width - 1.0, true)
	var words := shown_text()
	if words == "":
		return
	var big := freeze_font_size if freeze_seconds > 0 else font_size
	var font := get_theme_default_font()
	var width := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var at := middle + Vector2(-width * 0.5, (font.get_ascent(big) - font.get_descent(big)) * 0.5)
	draw_string_outline(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, outline_size, edge_color)
	draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, text_color)


## What's written on it now.
func shown_text() -> String:
	return str(freeze_seconds) if freeze_seconds > 0 else text


## What's left of the disc: from where the day has got to, round to the top again.
func _draw_disc(middle: Vector2, radius: float, color: Color) -> void:
	if left >= 1.0:
		draw_circle(middle, radius, color)
		return
	var from := TAU * (1.0 - clampf(left, 0.0, 1.0))
	# In pieces of a quarter at most: a slice of over half isn't convex.
	while TAU - from > 0.01:
		var to := minf(from + TAU * 0.25, TAU)
		var points := PackedVector2Array([middle])
		for i in 17:
			points.append(middle + Vector2.UP.rotated(lerpf(from, to, i / 16.0)) * radius)
		draw_colored_polygon(points, color)
		from = to

class_name FlightWords
extends CanvasLayer
## What the flight says: the miles so far at the top, a caption at the bottom, one big word
## at a time over the picture, and the clouds that open on it.
##
## Built in code. Sizes are in pixels at the 1152x648 base size. It never catches mouse or
## touch input.

@export_group("Miles")
@export_range(50.0, 1000.0, 1.0) var bar_width := 360.0
@export_range(4.0, 60.0, 1.0) var bar_height := 18.0
## The dark edge round the bar, and from the top of the screen to it.
@export_range(0.0, 20.0, 1.0) var bar_edge := 6.0
@export_range(0.0, 100.0, 1.0) var bar_top := 20.0
## How many miles fill it: the furthest a flight goes.
@export_range(1.0, 1000.0, 1.0) var full_miles := 100.0
@export_range(8, 96, 1) var miles_size := 32
@export var bar_color := Color("ffce6b")

@export_group("Words")
@export_range(8, 96, 1) var caption_size := 36
## From the bottom of the screen to the caption.
@export_range(0.0, 200.0, 1.0) var caption_bottom := 8.0
## The share of a moment the caption fades in over, and out.
@export_range(0.01, 0.5, 0.005) var caption_fade := 0.125
@export var text_color := Color("fff7e6")
@export var edge_color := Color("2a2030")
## How thick the dark edge is, as a share of the letters.
@export_range(0.0, 1.0, 0.01) var edge_share := 0.28
## How long a big word takes to pop up, as a share of its moment, and how far it overshoots.
@export_range(0.005, 0.5, 0.005) var pop_time := 0.05
@export_range(0.0, 1.0, 0.01) var pop_over := 0.3

var _bar: Panel
var _fill: Panel
var _miles: Label
var _caption: Label
var _word: Label
var _wipe: CloudWipe


func _ready() -> void:
	var middle := Control.new()
	middle.name = "Middle"
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	add_child(middle)
	var outside := Vector2(bar_width, bar_height) + Vector2.ONE * bar_edge * 2.0
	_bar = _add_bar(middle, edge_color, Rect2(-outside.x * 0.5, bar_top, outside.x, outside.y))
	_fill = _add_bar(_bar, bar_color, Rect2(bar_edge, bar_edge, bar_height, bar_height))
	_miles = _add_label("Miles", miles_size, middle)
	_caption = _add_label("Caption", caption_size, self)
	_word = _add_label("Word", 60, self)
	_word.hide()
	_wipe = CloudWipe.new()
	_wipe.name = "Wipe"
	add_child(_wipe)
	show_miles(0.0)


## Shows how far they've got: whole miles, and the bar as far as that.
func show_miles(miles: float) -> void:
	_fill.size.x = clampf(bar_width * miles / full_miles, bar_height, bar_width)
	# Just under a whole mile is one: the shares add up a hair short.
	_miles.text = "%d miles" % floori(miles + 0.001)
	_miles.reset_size()
	_miles.position = Vector2(-_miles.size.x * 0.5, bar_top + bar_height + bar_edge * 2.0)


## Shows [param text] at the bottom, with [param share] of its moment gone.
func show_caption(text: String, share: float) -> void:
	_caption.text = text
	_caption.modulate.a = clampf(minf(share, 1.0 - share) / caption_fade, 0.0, 1.0)
	_caption.visible = not text.is_empty() and _caption.modulate.a > 0.0
	_caption.reset_size()
	var screen := get_viewport().get_visible_rect().size
	_caption.position = Vector2((screen.x - _caption.size.x) * 0.5,
			screen.y - _caption.size.y - caption_bottom)


## Shows [param text] with its middle at [param at] (px), in letters [param size] px big.
## [param age] is how long ago it came, as a share of its moment. Empty shows none.
func show_word(text: String, at := Vector2.ZERO, size := 60, color := Color.WHITE, age := 1.0) -> void:
	_word.visible = not text.is_empty()
	if text.is_empty():
		return
	_word.text = text
	_word.label_settings.font_size = size
	_word.label_settings.outline_size = roundi(size * edge_share)
	_word.label_settings.font_color = color
	_word.reset_size()
	_word.pivot_offset = _word.size * 0.5
	_word.position = at - _word.pivot_offset
	var popped := clampf(age / pop_time, 0.0, 1.0)
	_word.scale = Vector2.ONE * (lerpf(0.6, 1.0, popped) + sin(PI * popped) * pop_over)


## Covers this much of the screen with clouds: 1 is all of it, and 0 none.
func cover(amount: float) -> void:
	_wipe.amount = amount


## Where the bar and the miles under it are on the screen (for tests).
func miles_rect() -> Rect2:
	return _bar.get_global_rect().merge(_miles.get_global_rect())


## The caption, empty while there's none to see (for tests).
func caption() -> String:
	return _caption.text if _caption.visible else ""


## The big word, empty while there's none (for tests).
func word() -> String:
	return _word.text if _word.visible else ""


## The miles as they read (for tests).
func miles_text() -> String:
	return _miles.text


func _add_bar(to: Control, color: Color, place: Rect2) -> Panel:
	var bar := Panel.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.position = place.position
	bar.size = place.size
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(place.size.y * 0.5))
	bar.add_theme_stylebox_override(&"panel", style)
	to.add_child(bar)
	return bar


func _add_label(label_name: String, size: int, to: Node) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.label_settings = LabelSettings.new()
	label.label_settings.font_size = size
	label.label_settings.font_color = text_color
	label.label_settings.outline_color = edge_color
	label.label_settings.outline_size = roundi(size * edge_share)
	to.add_child(label)
	return label

class_name FlightWords
extends CanvasLayer
## What the flight says, as a storybook would: the miles so far on a tag at the top, a caption
## on a torn strip of the page at the bottom (PaperStrip), one sound at a time in cut-out
## letters over the picture (CutOutWord), and the clouds that open on it.
##
## Built in code. Sizes are in pixels at the 1152x648 base size. It never catches mouse or
## touch input.

## Whether the miles are there at all.
@export var shows_miles := true

@export_group("Miles")
@export_range(50.0, 1000.0, 1.0) var bar_width := 360.0
@export_range(4.0, 60.0, 1.0) var bar_height := 18.0
## The dark edge round the bar, and from the top of the screen to it.
@export_range(0.0, 20.0, 1.0) var bar_edge := 6.0
@export_range(0.0, 100.0, 1.0) var bar_top := 20.0
## How many miles fill it: the furthest a flight goes.
@export_range(1.0, 1000.0, 1.0) var full_miles := 100.0
@export_range(8, 96, 1) var miles_size := 30
## How wide the tag is: room for "100 miles".
@export_range(50.0, 500.0, 1.0) var tag_width := 178.0
@export var bar_color := Color("ffce6b")
@export var bar_back := Color("5b3a26")
@export var bar_line := Color("f6e7c3")

@export_group("Words")
@export_range(8, 96, 1) var caption_size := 36
## From the bottom of the screen to the caption, and how it tilts (degrees).
@export_range(0.0, 200.0, 1.0) var caption_bottom := 14.0
@export_range(-10.0, 10.0, 0.1) var caption_tilt := -0.7
## The share of a moment the caption slides up in, and down again.
@export_range(0.01, 0.5, 0.005) var caption_slide := 0.09
## How long a big word takes to pop up, as a share of its moment, and how far it overshoots.
@export_range(0.005, 0.5, 0.005) var pop_time := 0.06
@export_range(0.0, 1.0, 0.01) var pop_over := 0.3

## The flash's colour, and how much of it there is at its brightest.
@export var flash_color := Color("fff7d6")
@export_range(0.0, 1.0, 0.01) var flash_most := 0.85

var _flash: ColorRect
var _bar: Panel
var _fill: Panel
var _miles: PaperStrip
var _caption: PaperStrip
var _word: CutOutWord
var _wipe: CloudWipe


func _ready() -> void:
	_flash = ColorRect.new()
	_flash.name = "Flash"
	_flash.color = flash_color
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.hide()
	add_child(_flash)
	var middle := Control.new()
	middle.name = "Middle"
	middle.visible = shows_miles
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	add_child(middle)
	var outside := Vector2(bar_width, bar_height) + Vector2.ONE * bar_edge * 2.0
	_bar = _add_bar(middle, bar_back, Rect2(-outside.x * 0.5, bar_top, outside.x, outside.y))
	_fill = _add_bar(_bar, bar_color, Rect2(bar_edge, bar_edge, bar_height, bar_height))
	var line := _bar.get_theme_stylebox(&"panel") as StyleBoxFlat
	line.set_border_width_all(3)
	line.border_color = bar_line
	line.set_expand_margin_all(3)
	_miles = PaperStrip.new()
	_miles.name = "Miles"
	_miles.font_size = miles_size
	_miles.padding = Vector2(20.0, 4.0)
	_miles.least_width = tag_width
	middle.add_child(_miles)
	_caption = PaperStrip.new()
	_caption.name = "Caption"
	_caption.font_size = caption_size
	_caption.big_first = true
	_caption.rotation_degrees = caption_tilt
	_caption.hide()
	add_child(_caption)
	_word = CutOutWord.new()
	_word.name = "Word"
	_word.hide()
	add_child(_word)
	_wipe = CloudWipe.new()
	_wipe.name = "Wipe"
	add_child(_wipe)
	show_miles(0.0)


## Shows how far they've got: whole miles, and the bar as far as that.
func show_miles(miles: float) -> void:
	_fill.size.x = clampf(bar_width * miles / full_miles, bar_height, bar_width)
	# Just under a whole mile is one: the shares add up a hair short.
	_miles.text = "%d miles" % floori(miles + 0.001)
	_miles.position = Vector2(-_miles.size.x * 0.5, bar_top + bar_height + bar_edge * 2.0 + 5.0)


## Shows [param text] at the bottom, with [param share] of its moment gone: it slides up from
## under the screen, and down again at the end.
func show_caption(text: String, share: float) -> void:
	var up := smoothstep(0.0, 1.0, minf(share, 1.0 - share) / caption_slide)
	_caption.visible = not text.is_empty() and up > 0.0
	if not _caption.visible:
		return
	_caption.text = text
	var screen := get_viewport().get_visible_rect().size
	_caption.position = Vector2((screen.x - _caption.size.x) * 0.5,
			screen.y + caption_bottom - (_caption.size.y + caption_bottom * 2.0) * up)


## Shows [param text] with its middle at [param at] (px), in letters [param letters] px big
## of [param colors] by turns. [param age] is how long ago it came, as a share of its moment.
## [param share] shrinks it: a new size of letters every frame would be slow. Empty shows none.
func show_word(text: String, at: Vector2, letters: int, colors: Array[Color], age: float,
		share := 1.0) -> void:
	_word.visible = not text.is_empty()
	if text.is_empty():
		return
	_word.show_text(text, letters, colors)
	_word.position = at - _word.pivot_offset
	var popped := clampf(age / pop_time, 0.0, 1.0)
	_word.scale = Vector2.ONE * (lerpf(0.4, 1.0, popped) + sin(PI * popped) * pop_over) * share


## Whites out the picture, but not the words, this much: 0 to 1.
func flash(amount: float) -> void:
	_flash.visible = amount > 0.0
	_flash.modulate.a = minf(amount, 1.0) * flash_most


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
	return _word.text() if _word.visible else ""


## Where the big word is on the screen at its full size, its edge and all (for tests).
func word_rect() -> Rect2:
	return Rect2(_word.position, _word.size).grow(_word.size.y * 0.15)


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

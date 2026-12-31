class_name CutOutWord
extends Control
## A sound as a word, in chunky letters cut out of coloured paper, each stuck down at its own
## angle on a cream edge, as in a pop-up book. It sizes itself to its text.

const FONT := preload("res://ui/flight/fonts/chango.ttf")
const EDGE := Color("fff3d6")
const SHADOW := Color("5e4656")
const SHADOW_AT := Vector2(4.0, 7.0)
## How thick the cream edge is, as a share of the letters' size.
const EDGE_SHARE := 0.3
## The least and most a letter turns, one way and then the other (degrees), and how far up or
## down it sits (a share of its size).
const TURN_LEAST := 3.0
const TURN_MOST := 10.0
const LIFT := 0.09

var _text := ""
var _letters := 60
var _colors: Array[Color] = [Color.WHITE]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param text] in letters [param letters] px big, in [param colors] by turns.
func show_text(text: String, letters: int, colors: Array[Color]) -> void:
	if text == _text and letters == _letters and colors == _colors:
		return
	_text = text
	_letters = letters
	_colors = colors
	size = Vector2(FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x,
			FONT.get_height(letters))
	pivot_offset = size * 0.5
	queue_redraw()


func text() -> String:
	return _text


func _draw() -> void:
	var edge := roundi(_letters * EDGE_SHARE)
	# Every shadow, then every edge, then the letters: no edge covers its neighbour.
	for layer in 3:
		var x := 0.0
		for i in _text.length():
			var letter := _text[i]
			var wide := FONT.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters).x
			var turn := (TURN_LEAST + _noise(i * 3 + _text.length()) * (TURN_MOST - TURN_LEAST)) \
					* (1.0 if i % 2 else -1.0)
			var lift := (_noise(i + _text.length()) - 0.5) * 2.0 * LIFT * _letters
			var middle := Vector2(x + wide * 0.5, size.y * 0.5 + lift)
			draw_set_transform(middle + (SHADOW_AT if layer == 0 else Vector2.ZERO), deg_to_rad(turn))
			var at := Vector2(-wide * 0.5, FONT.get_ascent(_letters) - size.y * 0.5)
			if layer < 2:
				draw_string_outline(FONT, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters, edge,
						SHADOW if layer == 0 else EDGE)
			else:
				draw_string(FONT, at, letter, HORIZONTAL_ALIGNMENT_LEFT, -1, _letters,
						_colors[i % _colors.size()])
			x += wide
	draw_set_transform(Vector2.ZERO)


static func _noise(i: int) -> float:
	return fposmod(sin(i * 91.7) * 4375.85, 1.0)

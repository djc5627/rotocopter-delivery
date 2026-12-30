class_name PaperStrip
extends Control
## A line of a storybook: a torn strip of paper with brown ink on it, the first letter big
## and red if [member big_first] says so. It sizes itself to its text.

const FONT := preload("res://ui/flight/fonts/berkshire_swash.ttf")
const INK := Color("4a2f22")
const RED := Color("c8452d")
const PAPER := Color("fbeecb")
## The torn edge's thickness showing round the paper, and the shadow under it.
const TORN := Color("d9b98a")
const SHADOW := Color(0.227, 0.165, 0.165, 0.35)
const SHADOW_AT := Vector2(3.0, 6.0)
## The first letter's size, as a share of the others'.
const FIRST_SIZE := 1.6
## About how far apart the tears are, and how far they go in or out (px).
const TEAR_APART := 16.0
const TEAR := 2.5

@export_range(8, 96, 1) var font_size := 36
@export var big_first := false
## From the text to the paper's edge, at the sides and at the top and bottom (px).
@export var padding := Vector2(44.0, 12.0)
## The narrowest it gets (px), so a number that counts up doesn't make it jump about.
@export_range(0.0, 1000.0, 1.0) var least_width := 0.0

var text := "":
	set(value):
		if value != text:
			text = value
			_fit()

var _shadow: PackedVector2Array
var _torn: PackedVector2Array
var _paper: PackedVector2Array


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _fit() -> void:
	var wide := maxf(_first_width() + _width(_rest(), font_size) + padding.x * 2.0, least_width)
	size = Vector2(wide, FONT.get_height(font_size) + padding.y * 2.0).round()
	pivot_offset = size * 0.5
	_torn = _tear(Vector2.ZERO, size, 0)
	_paper = _tear(Vector2(4.0, 3.0), size - Vector2(8.0, 8.0), 71)
	_shadow = Transform2D(0.0, SHADOW_AT) * _torn
	queue_redraw()


func _draw() -> void:
	if text.is_empty():
		return
	draw_colored_polygon(_shadow, SHADOW)
	draw_colored_polygon(_torn, TORN)
	draw_colored_polygon(_paper, PAPER)
	# A soft edge: a polygon's own is jagged.
	draw_polyline(_paper + PackedVector2Array([_paper[0]]), PAPER, 1.0, true)
	draw_polyline(_torn + PackedVector2Array([_torn[0]]), TORN, 1.0, true)
	var first := _first_width()
	var at := Vector2((size.x - first - _width(_rest(), font_size)) * 0.5,
			padding.y + FONT.get_ascent(font_size))
	if big_first:
		draw_string(FONT, at, text[0], HORIZONTAL_ALIGNMENT_LEFT, -1, _first_size(), RED)
	draw_string(FONT, at + Vector2(first, 0.0), _rest(), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _rest() -> String:
	return text.substr(1) if big_first else text


func _first_size() -> int:
	return roundi(font_size * FIRST_SIZE)


func _first_width() -> float:
	return _width(text.left(1), _first_size()) if big_first else 0.0


func _width(of: String, at_size: int) -> float:
	return FONT.get_string_size(of, HORIZONTAL_ALIGNMENT_LEFT, -1, at_size).x


## A rectangle with torn sides: always the same for the same size and [param seed_at].
func _tear(from: Vector2, extent: Vector2, seed_at: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var corners: Array[Vector2] = [Vector2.ZERO, Vector2(extent.x, 0.0), extent, Vector2(0.0, extent.y)]
	for side in 4:
		var start := corners[side]
		var end := corners[(side + 1) % 4]
		var tears := maxi(roundi(start.distance_to(end) / TEAR_APART), 1)
		for i in tears:
			var rough := Vector2(_noise(seed_at + points.size() * 2), _noise(seed_at + points.size() * 2 + 1))
			points.append(from + start.lerp(end, i / float(tears)) + (rough - Vector2.ONE * 0.5) * TEAR * 2.0)
	return points


static func _noise(i: int) -> float:
	return fposmod(sin(i * 91.7) * 4375.85, 1.0)

class_name StarRow
extends Control
## A day's stars in a row, one for each side job (SideJobs): chunky gold ones for those won, dark hollow
## ones for the rest. One that's won while the row shows pops. Drawn in code, by the HUD
## and the results screen. It never catches mouse or touch input.

## How many stars there are in all.
@export_range(0, 10) var count := 1:
	set(value):
		# Set every frame: a pop goes on while it's the same.
		if value == count:
			return
		count = value
		_won = mini(_won, count)
		if _tween:
			_tween.kill()
		_resize()
## Width and height of a star with its outline, in pixels.
@export_range(8.0, 256.0, 1.0) var star_size := 34.0:
	set(value):
		star_size = value
		_resize()
## Pixels between two stars.
@export_range(0.0, 64.0, 1.0) var gap := 4.0:
	set(value):
		gap = value
		_resize()
@export var won_color := CopterBook.GOLD
@export var outline_color := Color(0.15, 0.12, 0.18)
## The inside of a star that isn't won.
@export var hollow_color := Color(0.36, 0.32, 0.42)
## Thickness of the outline, as a share of star_size.
@export_range(0.0, 0.3, 0.01) var outline_share := 0.1
## Scale a star pops to as it's won, and how long that takes (s).
@export_range(1.0, 3.0, 0.05) var pop_scale := 1.7
@export_range(0.05, 2.0, 0.05) var pop_time := 0.45

## How far in the points' inner corners are, as a share of the points' reach.
const INNER := 0.56

## How many are won (see show_stars()).
var _won := 0
## Each star's scale now.
var _scales: Array[float] = []
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resize()


## Shows [param won] gold stars. With [param pop] the new ones pop.
func show_stars(won: int, pop := false) -> void:
	var before := _won
	_won = clampi(won, 0, count)
	if _won != before:
		queue_redraw()
	if not pop or _won <= before or not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	_scales.fill(1.0)
	_tween = create_tween().set_parallel()
	for i in range(before, _won):
		_tween.tween_method(_set_scale.bind(i), pop_scale, 1.0, pop_time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## How many gold stars it shows.
func won() -> int:
	return _won


## How big star [param index] is drawn: 1, or more during its pop (for tests).
func star_scale(index: int) -> float:
	return _scales[index]


func _set_scale(value: float, index: int) -> void:
	_scales[index] = value
	queue_redraw()


func _resize() -> void:
	_scales.resize(count)
	_scales.fill(1.0)
	custom_minimum_size = Vector2(count * star_size + maxi(count - 1, 0) * gap, star_size)
	queue_redraw()


func _draw() -> void:
	# Centred, whatever size a container gives it.
	var start := (size - custom_minimum_size) * 0.5
	for i in count:
		var middle := start + Vector2(i * (star_size + gap) + star_size * 0.5, star_size * 0.5)
		_draw_star(middle, star_size * _scales[i], i < _won)


func _draw_star(middle: Vector2, width: float, is_won: bool) -> void:
	# A star's middle is a little below the middle of its box.
	middle += Vector2.DOWN * width * 0.03
	_draw_shape(star_shape(width, outline_share, true), middle, outline_color)
	_draw_shape(star_shape(width, outline_share, false), middle, won_color if is_won else hollow_color)


## The corners of a star round the origin (y down) that's [param width] wide with its outline,
## which is [param share] of that thick: the outline's shape, or what's inside it.
static func star_shape(width: float, share: float, with_outline: bool) -> PackedVector2Array:
	var outline := width * share
	var rounding := width * 0.07
	var reach := width * 0.5 - outline - rounding
	var points := PackedVector2Array()
	for i in 10:
		points.append(Vector2.UP.rotated(i * TAU / 10.0) * (reach if i % 2 == 0 else reach * INNER))
	var grown := Geometry2D.offset_polygon(points, rounding + (outline if with_outline else 0.0), Geometry2D.JOIN_ROUND)
	return grown[0] if not grown.is_empty() else PackedVector2Array()


## [param shape] round [param middle], smooth at the edge.
func _draw_shape(shape: PackedVector2Array, middle: Vector2, color: Color) -> void:
	if shape.is_empty():
		return
	shape = Transform2D(0.0, middle) * shape
	draw_colored_polygon(shape, color)
	shape.append(shape[0])
	draw_polyline(shape, color, 1.0, true)

class_name Hud
extends CanvasLayer
## The top of the greybox board's screen: one dark strip, top centre, kept small so the
## board shows. In its middle is a round clock (DayDial) that empties as the day goes
## (day.day_progress()): full in the countdown, red for the last low_time, with the day's
## name on it in three letters ("Wed", from the Run). During a freeze (Day.is_frozen()) it's
## ice blue, with the seconds left of that on it. Left of it is the team's money
## ("$120", Deliveries.score). Right of it are the day's stars (StarRow), one for each of
## today's side jobs (SideJobs), lit and popping as they're won, and the count after a small
## customer's head: "3 / 5", customers served of the minimum, then "4 left" once that's
## reached. With nobody left to serve it reads "Ring the bell!" with no head, and "All done!"
## once the day is over. On a day with no minimum it's "4 customers left", and with no side
## jobs there are no stars.
##
## Under the count, just below the strip, is a row of the same heads, smaller: one for each
## customer who can go without their package today (Day.can_lose()). Each time one does, the
## last head left turns grey with a red cross and pops. The row goes once the minimum is met,
## and there's none with no minimum.
##
## The clock stays in the middle of the screen: both sides of the strip are as wide as the
## wider one needs.
##
## Without a day there's only the money, big and outlined, with "Missed N" smaller under it
## once a customer has given up (CustomerSpawner). Built in code. Sizes are in pixels at the
## 1152x648 base size.
##
## The money pops when it goes up and dips when it goes down.

## The count with nobody left to serve, until the day is over.
const RING_TEXT := "Ring the bell!"

@export var deliveries: Deliveries
@export var spawner: CustomerSpawner
## The day for the clock, stars and count; without one, only the money and "Missed N" show.
@export var day: Day
## The run whose day shows on the clock; without one, it has no name on it.
@export var run: Run

@export_group("Look")
@export var text_color := Color(1.0, 0.97, 0.9)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export var strip_color := Color(0.15, 0.12, 0.18, 0.78)
@export_range(8, 128, 1) var strip_height := 32
## Least pixels from the clock's middle to either end of the strip.
@export_range(0, 600, 1) var strip_reach := 142
## Pixels from the top of the screen to the clock.
@export_range(0.0, 200.0, 1.0) var top_margin := 6.0
## Pixels between the strip's round ends, or the clock, and what's beside them.
@export_range(0, 64, 1) var side_gap := 14

@export_group("Clock")
@export_range(16, 200, 1) var dial_size := 62
## The clock is red for this long at the end of the day (s).
@export_range(0.0, 300.0, 1.0) var low_time := 30.0

@export_group("Money")
@export var money_color := Color(1.0, 0.8, 0.35)
@export_range(8, 128, 1) var money_font_size := 20

@export_group("Count")
@export_range(8, 128, 1) var customers_font_size := 20
## Width of a star, of the customer's head, and pixels between them and the count.
@export_range(8.0, 128.0, 1.0) var star_size := 22.0
@export_range(8.0, 128.0, 1.0) var head_size := 20.0
@export_range(0, 64, 1) var count_gap := 7
@export var face_color := Color(0.86, 0.91, 1.0)
@export var cap_color := Color(0.88, 0.36, 0.34)
## Colour of RING_TEXT and "All done!".
@export var all_done_color := Color(1.0, 0.85, 0.4)

@export_group("Customers to lose")
## Width of a head in the row under the strip, and pixels between two.
@export_range(8.0, 128.0, 1.0) var lose_head_size := 16.0
@export_range(0.0, 64.0, 1.0) var lose_head_gap := 3.0
## Pixels from the strip down to the row, and from the row's edge to the heads.
@export_range(0.0, 64.0, 1.0) var lose_row_gap := 2.0
@export_range(0.0, 64.0, 1.0) var lose_row_padding := 4.0
## Least pixels from the clock's middle to the row's left end: past the bins' signs, which
## come up to the strip.
@export_range(0.0, 300.0, 1.0) var lose_row_from := 64.0
## The face and cap of one who has gone, and the cross over them.
@export var gone_face_color := Color(0.6, 0.6, 0.64)
@export var gone_cap_color := Color(0.42, 0.41, 0.47)
@export var cross_color := Color(0.96, 0.22, 0.2)

@export_group("Without a day")
@export var missed_color := Color(1.0, 0.55, 0.45)
@export_range(8, 128, 1) var score_font_size := 52
@export_range(8, 128, 1) var missed_font_size := 30
@export_range(0, 32, 1) var outline_size := 12

@export_group("Juice")
## Scale the score pops to when it goes up.
@export_range(1.0, 2.0, 0.05) var gain_pop := 1.3
## Scale it dips to when it goes down.
@export_range(0.5, 1.0, 0.05) var loss_dip := 0.85
## Scale a head under the strip pops to as it's crossed out, and how long that takes (s).
@export_range(1.0, 3.0, 0.05) var gone_pop := 1.7
@export_range(0.05, 2.0, 0.05) var gone_pop_time := 0.45

var _score_label: Label
## The money the label shows.
var _shown_score := 0
var _missed_label: Label
var _tween: Tween
var _shown_missed := -1
## The strip and what's on it (null with no day).
var _strip: Panel
var _dial: DayDial
## The stars, the head and the count, side by side.
var _count_row: HBoxContainer
var _stars: StarRow
var _head: Control
var _customers_label: Label
## The dark row under the strip and the heads on it, left to right. How many of them,
## from the right, are crossed out.
var _lose_row: Panel
var _lose_heads: Array[Control] = []
var _gone := 0


func _ready() -> void:
	if day:
		_make_strip()
		_make_lose_row()
	else:
		_make_plain()
	if deliveries:
		deliveries.score_changed.connect(_on_score_changed)
	_show_score(deliveries.score if deliveries else 0)
	_show_missed()
	_update_day()


func _process(_delta: float) -> void:
	if day:
		_update_day()
	elif spawner and spawner.missed != _shown_missed:
		_show_missed()


## The count for [param of]: "3 / 5" (served, and the minimum), "4 left" once
## that's reached, and with nobody left to serve RING_TEXT, then "All done!" once the day is
## over. With no minimum, "4 customers left".
static func count_text(of: Day) -> String:
	var left := of.customers_left()
	if left <= 0 and of.state != Day.State.OVER:
		return RING_TEXT
	if of.minimum() <= 0 or left <= 0:
		return customers_left_text(left)
	return "%d / %d" % [of.served, of.minimum()] if of.served < of.minimum() else "%d left" % left


## The customers-left text for [param left]: "4 customers left",
## "1 customer left", or "All done!" at 0 (some may have given up).
static func customers_left_text(left: int) -> String:
	if left <= 0:
		return "All done!"
	return "%d customer%s left" % [left, "" if left == 1 else "s"]


## The text the money label shows ("$120"), for tests.
func score_text() -> String:
	return _score_label.text if _score_label else ""


## The text the missed label shows (empty while hidden), for tests.
func missed_text() -> String:
	return _missed_label.text if _missed_label and _missed_label.visible else ""


## The count ("3 / 5", RING_TEXT; count_text()), for tests. Empty with no day.
func customers_text() -> String:
	return _customers_label.text if _customers_label else ""


## Whether the customer's head shows before the count, for tests.
func has_head() -> bool:
	return _head != null and _head.visible


## The gold stars, for tests (-1 with no side jobs today).
func stars_shown() -> int:
	return _stars.won() if _stars and _stars.visible else -1


## How many stars there are, won or not, for tests.
func stars_in_all() -> int:
	return _stars.count if _stars and _stars.visible else 0


## The share of the clock still full, 1 down to 0, for tests (-1 with no clock).
func dial_left() -> float:
	return _dial.left if _dial else -1.0


## Whether the clock is red, for tests.
func is_low() -> bool:
	return _dial != null and _dial.is_low


## The day on the clock ("Wed"), for tests. Empty with no day or no run.
func day_text() -> String:
	return _dial.text if _dial else ""


## What's written on the clock now, for tests: the day, or the seconds left of a freeze.
func dial_text() -> String:
	return _dial.shown_text() if _dial else ""


## The clock's screen rect, for tests (empty with no day).
func dial_rect() -> Rect2:
	return _dial.get_global_rect() if _dial else Rect2()


## The strip's screen rect, for the OrderTickets beside it (empty with no day). The clock sticks out of it.
func strip_rect() -> Rect2:
	return _strip.get_global_rect() if _strip else Rect2()


## The score label's screen rect, for tests.
func score_label_rect() -> Rect2:
	return _score_label.get_global_rect() if _score_label else Rect2()


## The screen rect of the stars and the count, for tests (empty with no day).
func customers_rect() -> Rect2:
	return _count_row.get_global_rect() if _count_row else Rect2()


## How many heads there are under the strip, crossed out or not, for tests (0 while the row
## is hidden).
func lose_heads() -> int:
	return _lose_heads.size() if _lose_row and _lose_row.visible else 0


## How many of them are crossed out, for tests.
func gone_heads() -> int:
	return _gone if lose_heads() > 0 else 0


## How big head [param index], from the left, is drawn: 1, or more during its pop (for tests).
func lose_head_scale(index: int) -> float:
	return _lose_heads[index].scale.x


## The screen rect of the row of heads, for the OrderTickets beside it (empty while it's hidden).
func lose_row_rect() -> Rect2:
	return _lose_row.get_global_rect() if lose_heads() > 0 else Rect2()


## The money alone, and "Missed N" under it.
func _make_plain() -> void:
	var box := VBoxContainer.new()
	box.name = "Box"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = top_margin
	box.add_theme_constant_override("separation", -4)
	add_child(box)
	_score_label = _make_label("Score", score_font_size, text_color, outline_size)
	_score_label.resized.connect(func() -> void: _score_label.pivot_offset = _score_label.size * 0.5)
	box.add_child(_score_label)
	_missed_label = _make_label("Missed", missed_font_size, missed_color, outline_size)
	box.add_child(_missed_label)


func _make_strip() -> void:
	_strip = Panel.new()
	_strip.name = "Strip"
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = strip_color
	style.set_corner_radius_all(roundi(strip_height * 0.5))
	_strip.add_theme_stylebox_override("panel", style)
	_strip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_strip.offset_top = top_margin + (dial_size - strip_height) * 0.5
	_strip.offset_bottom = _strip.offset_top + strip_height
	add_child(_strip)

	_score_label = _make_label("Score", money_font_size, money_color, 0)
	_strip.add_child(_score_label)

	_count_row = HBoxContainer.new()
	_count_row.name = "Count"
	_count_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_row.add_theme_constant_override("separation", count_gap)
	_strip.add_child(_count_row)
	_stars = StarRow.new()
	_stars.name = "Stars"
	_stars.star_size = star_size
	_stars.outline_color = outline_color
	_stars.visible = false
	_count_row.add_child(_stars)
	_head = Control.new()
	_head.name = "Head"
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head.custom_minimum_size = Vector2.ONE * head_size
	_head.draw.connect(func() -> void: _draw_head(_head, head_size, false))
	_count_row.add_child(_head)
	_customers_label = _make_label("CustomersLeft", customers_font_size, text_color, 0)
	_count_row.add_child(_customers_label)

	_dial = DayDial.new()
	_dial.name = "Dial"
	_dial.edge_color = outline_color
	_dial.text_color = text_color
	_dial.set_anchors_preset(Control.PRESET_CENTER)
	_dial.offset_left = -dial_size * 0.5
	_dial.offset_right = dial_size * 0.5
	_dial.offset_top = -dial_size * 0.5
	_dial.offset_bottom = dial_size * 0.5
	_strip.add_child(_dial)


func _make_lose_row() -> void:
	_lose_row = Panel.new()
	_lose_row.name = "CustomersToLose"
	_lose_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var height := lose_head_size + lose_row_padding * 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = strip_color
	style.set_corner_radius_all(roundi(height * 0.5))
	_lose_row.add_theme_stylebox_override("panel", style)
	_lose_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lose_row.offset_top = _strip.offset_bottom + lose_row_gap
	_lose_row.offset_bottom = _lose_row.offset_top + height
	_lose_row.visible = false
	add_child(_lose_row)


## Shows how many customers can still be lost.
func _update_lose_row() -> void:
	var count := day.can_lose() if not day.passed() else 0
	_lose_row.visible = count > 0
	if count <= 0:
		return
	var is_new := count != _lose_heads.size()
	if is_new:
		_fill_lose_row(count)
	var gone := clampi(count - day.can_still_lose(), 0, count)
	if gone == _gone and not is_new:
		return
	# Only those who go while the row shows.
	var before := gone if is_new else _gone
	_gone = gone
	for head in _lose_heads:
		head.queue_redraw()
	for i in range(before, gone):
		var head := _lose_heads[count - 1 - i]
		head.scale = Vector2.ONE * gone_pop
		head.create_tween().tween_property(head, "scale", Vector2.ONE, gone_pop_time) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Puts [param count] heads in the row, in place of those there.
func _fill_lose_row(count: int) -> void:
	for head in _lose_heads:
		head.queue_free()
	_lose_heads.clear()
	for i in count:
		var head := Control.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.size = Vector2.ONE * lose_head_size
		head.pivot_offset = head.size * 0.5
		# Its round ends need more room at the sides.
		head.position = Vector2(lose_row_padding * 2.0 + i * (lose_head_size + lose_head_gap), lose_row_padding)
		head.draw.connect(func() -> void: _draw_head(head, lose_head_size, i >= _lose_heads.size() - _gone))
		_lose_row.add_child(head)
		_lose_heads.append(head)


## Widens the strip to fit, and puts the money and the count each in the middle of its side.
func _lay_out() -> void:
	var money := _score_label.get_combined_minimum_size()
	var count := _count_row.get_combined_minimum_size()
	var from := dial_size * 0.5
	var reach := maxf(strip_reach, from + side_gap * 2.0 + maxf(money.x, count.x))
	_strip.offset_left = -reach
	_strip.offset_right = reach
	# A side's middle, from the clock's. The strip's round end is a little further off.
	var side := (from + reach) * 0.5
	_score_label.size = money
	_score_label.position = Vector2(reach - side - money.x * 0.5, (strip_height - money.y) * 0.5)
	_score_label.pivot_offset = money * 0.5
	_count_row.size = count
	_count_row.position = Vector2(reach + side - count.x * 0.5, (strip_height - count.y) * 0.5)
	# In the middle of the count's side too, if there's room.
	var width := _lose_heads.size() * (lose_head_size + lose_head_gap) - lose_head_gap + lose_row_padding * 4.0
	_lose_row.offset_left = maxf(side - width * 0.5, lose_row_from)
	_lose_row.offset_right = _lose_row.offset_left + width


func _update_day() -> void:
	if not day:
		return
	_dial.left = 1.0 - day.day_progress()
	_dial.is_low = day.state == Day.State.RUNNING and day.time_left() <= low_time
	_dial.freeze_seconds = ceili(day.freeze_left())
	# Read every frame: the Run's _ready may come after this one's.
	_dial.text = run.day_name().left(3) if run else ""
	var side_jobs := SideJobs.find(get_tree())
	var jobs := side_jobs.jobs().size() if side_jobs else 0
	_stars.visible = jobs > 0
	_stars.count = jobs
	_stars.show_stars(side_jobs.won().size() if side_jobs else 0, true)
	_head.visible = day.customers_left() > 0
	_customers_label.text = count_text(day)
	_customers_label.add_theme_color_override("font_color", text_color if _head.visible else all_done_color)
	_update_lose_row()
	_lay_out()


## A customer on [param on], [param width] wide: a pale round face under a mushroom cap, with
## a dark line round it all. One who's [param gone] is grey, with a red cross over them.
func _draw_head(on: Control, width: float, gone: bool) -> void:
	var unit := width / 20.0
	var face := Vector2(10.0, 13.0) * unit
	on.draw_circle(face, 7.2 * unit, outline_color, true, -1.0, true)
	on.draw_circle(face, 5.9 * unit, gone_face_color if gone else face_color, true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		on.draw_circle(face + Vector2(side * 2.1, 0.8) * unit, 0.95 * unit, outline_color, true, -1.0, true)
	_draw_cap(on, 9.9 * unit, 8.8 * unit, outline_color, Vector2(10.0, 11.0) * unit)
	_draw_cap(on, 8.5 * unit, 7.4 * unit, gone_cap_color if gone else cap_color, Vector2(10.0, 9.8) * unit)
	for spot: Vector2 in [Vector2(6.2, 7.2), Vector2(10.6, 5.0), Vector2(14.2, 7.8)]:
		on.draw_circle(spot * unit, 1.25 * unit, gone_face_color if gone else text_color, true, -1.0, true)
	if not gone:
		return
	for line: Array in [[outline_color, 7.0, 0.0], [cross_color, 4.0, 1.5]]:
		var from: float = 2.0 + line[2]
		var to: float = 18.0 - line[2]
		on.draw_line(Vector2(from, from) * unit, Vector2(to, to) * unit, line[0], line[1] * unit, true)
		on.draw_line(Vector2(to, from) * unit, Vector2(from, to) * unit, line[0], line[1] * unit, true)


## Half an oval on [param on], flat side down, whose flat side's middle is [param at].
func _draw_cap(on: Control, across: float, high: float, color: Color, at: Vector2) -> void:
	var points := PackedVector2Array()
	for i in 17:
		var way := Vector2.LEFT.rotated(PI * i / 16.0)
		points.append(at + Vector2(way.x * across, way.y * high))
	on.draw_colored_polygon(points, color)
	points.append(points[0])
	on.draw_polyline(points, color, 1.0, true)


func _make_label(label_name: String, font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline)
	return label


func _show_score(score: int) -> void:
	_shown_score = score
	_score_label.text = "$%d" % score


func _show_missed() -> void:
	# With a day, the customers left stand in for it.
	if day:
		return
	var missed := spawner.missed if spawner else 0
	_shown_missed = missed
	_missed_label.text = "Missed %d" % missed
	_missed_label.visible = missed > 0


func _on_score_changed(score: int) -> void:
	var went_up := score > _shown_score
	_show_score(score)
	if _tween:
		_tween.kill()
	_score_label.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(_score_label, "scale", Vector2.ONE * (gain_pop if went_up else loss_dip), 0.08)
	_tween.tween_property(_score_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)

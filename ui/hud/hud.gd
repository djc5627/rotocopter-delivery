class_name Hud
extends CanvasLayer
## The greybox board's money display, top centre, big and outlined so it reads
## from the couch: "$120" (the team's money, Deliveries.score). Without a day,
## "Missed N" shows smaller under it once a customer has given up
## (CustomerSpawner). Built in code.
##
## With a Day wired (day), a clock bar sits above the money: it fills left to
## right with the time gone (day.day_progress()), the time left shows on it
## as "m:ss" (day.time_left(), rounded up, so the full day during the
## countdown), and "Bell" sits at its right end. Centred right under the bar,
## the customers left ("4 customers left", day.customers_left()) read
## "All served!" at 0. The money moves off to the left, right-aligned to the
## bar's left end under the day, so the middle of the screen (the post office
## counter) stays clear. With a Run wired too (run), the day shows at the
## bar's left end, mirroring "Bell": "Wednesday · 3/5" (day name, day number /
## day count).
##
## The money pops when it goes up and dips when it goes down.

@export var deliveries: Deliveries
@export var spawner: CustomerSpawner
## The day for the clock bar and customers left; without one, "Missed N" shows.
@export var day: Day
## The run whose day shows left of the day bar; without one, it's hidden.
@export var run: Run

@export_group("Look")
@export var text_color := Color(1.0, 0.97, 0.9)
@export var missed_color := Color(1.0, 0.55, 0.45)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 128, 1) var score_font_size := 52
@export_range(8, 128, 1) var missed_font_size := 30
@export_range(0, 32, 1) var outline_size := 12
## Pixels from the top of the screen.
@export_range(0.0, 200.0, 1.0) var top_margin := 14.0

@export_group("Day bar")
## Width of the day bar in pixels.
@export_range(50, 2000, 1) var bar_width := 520
## Height of the day bar in pixels.
@export_range(4, 100, 1) var bar_height := 18
## Thickness of the bar's outline in pixels.
@export_range(0, 16, 1) var bar_outline := 4
@export var bar_color := Color(1.0, 0.8, 0.35)
@export var bar_back_color := Color(0.25, 0.22, 0.3, 0.7)
@export_range(8, 128, 1) var bell_font_size := 30
## Size of the time left ("3:42"), centred on the bar.
@export_range(8, 128, 1) var clock_font_size := 30
## Pixels between the bar's right end and "Bell".
@export_range(0, 64, 1) var bell_gap := 12
## Pixels between the bar's left end and the day ("Monday · 1/5").
@export_range(0, 64, 1) var day_gap := 12
## With a day bar: pixels between the bar's bottom and the score, which sits
## under the day, right-aligned to the bar's left end.
@export_range(0, 64, 1) var score_gap := 2

@export_group("Customers left")
@export_range(8, 128, 1) var customers_font_size := 30
## Colour of "All served!".
@export var all_served_color := Color(1.0, 0.85, 0.4)

@export_group("Juice")
## Scale the score pops to when it goes up.
@export_range(1.0, 2.0, 0.05) var gain_pop := 1.3
## Scale it dips to when it goes down.
@export_range(0.5, 1.0, 0.05) var loss_dip := 0.85

var _score_label: Label
## The money the label shows.
var _shown_score := 0
var _missed_label: Label
var _tween: Tween
var _shown_missed := -1
## The day bar's fill (null with no day).
var _bar_fill: ColorRect
## The day left of the bar (null with no day bar).
var _day_label: Label
## The time left, on the bar (null with no day bar).
var _clock_label: Label
## The customers left, under the bar (null with no day).
var _customers_label: Label


func _ready() -> void:
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = top_margin
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", -4)
	add_child(box)
	var bar: Control = null
	if day:
		bar = _make_bar()
		box.add_child(bar)
	_score_label = _make_label("Score", score_font_size, text_color)
	if bar:
		_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_score_label.resized.connect(_place_score_label)
		bar.add_child(_score_label)
	else:
		box.add_child(_score_label)
	_missed_label = _make_label("Missed", missed_font_size, missed_color)
	box.add_child(_missed_label)
	_score_label.resized.connect(func() -> void: _score_label.pivot_offset = _score_label.size * 0.5)
	if day:
		_customers_label = _make_label("CustomersLeft", customers_font_size, text_color)
		box.add_child(_customers_label)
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


## [param seconds] as "m:ss", rounded up to the whole second (59.5 s reads
## "1:00", 222 s "3:42"), so the clock reads 0:00 only once time is up.
@warning_ignore("integer_division")
static func clock_text(seconds: float) -> String:
	var whole := maxi(ceili(seconds), 0)
	return "%d:%02d" % [whole / 60, whole % 60]


## The customers-left text for [param left]: "4 customers left",
## "1 customer left", or "All served!" at 0.
static func customers_left_text(left: int) -> String:
	if left <= 0:
		return "All served!"
	return "%d customer%s left" % [left, "" if left == 1 else "s"]


## The text the money label shows ("$120"), for tests.
func score_text() -> String:
	return _score_label.text if _score_label else ""


## The text the missed label shows (empty while hidden), for tests.
func missed_text() -> String:
	return _missed_label.text if _missed_label and _missed_label.visible else ""


## The time left shown on the bar ("3:42"), for tests. Empty with no day.
func time_text() -> String:
	return _clock_label.text if _clock_label else ""


## The customers left under the bar ("4 customers left", "All served!"), for
## tests. Empty with no day.
func customers_text() -> String:
	return _customers_label.text if _customers_label else ""


## The share of the day bar shown filled, 0 to 1, for tests (-1 with no bar).
func bar_fill() -> float:
	if not _bar_fill:
		return -1.0
	return _bar_fill.size.x / bar_width


## The day left of the bar ("Monday · 1/5") while it shows, else "", for tests.
func day_text() -> String:
	return _day_label.text if _day_label and _day_label.visible else ""


## The day label's screen rect, for tests (empty with no day bar).
func day_label_rect() -> Rect2:
	return _day_label.get_global_rect() if _day_label else Rect2()


## The score label's screen rect, for tests.
func score_label_rect() -> Rect2:
	return _score_label.get_global_rect() if _score_label else Rect2()


## The customers-left label's screen rect, for tests (empty with no day).
func customers_rect() -> Rect2:
	return _customers_label.get_global_rect() if _customers_label else Rect2()


## The time label's screen rect, for tests (empty with no day bar).
func time_rect() -> Rect2:
	return _clock_label.get_global_rect() if _clock_label else Rect2()


## The day bar's screen rect, outline not included, for tests (empty with no
## day bar).
func bar_rect() -> Rect2:
	return _bar_fill.get_parent().get_global_rect() if _bar_fill else Rect2()


func _make_bar() -> Control:
	var bar := Control.new()
	bar.name = "DayBar"
	bar.custom_minimum_size = Vector2(bar_width, bar_height)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.name = "Back"
	back.color = bar_back_color
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(back)
	_bar_fill = ColorRect.new()
	_bar_fill.name = "Fill"
	_bar_fill.color = bar_color
	_bar_fill.position = Vector2.ZERO
	_bar_fill.size = Vector2(0.0, bar_height)
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_bar_fill)
	# The outline, drawn over the fill and grown outwards so it doesn't hide it.
	var frame := Panel.new()
	frame.name = "Outline"
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = outline_color
	style.set_border_width_all(bar_outline)
	style.set_corner_radius_all(bar_outline)
	style.set_expand_margin_all(bar_outline)
	frame.add_theme_stylebox_override("panel", style)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(frame)
	# The time left, centred on the bar and over its outline; taller than the
	# bar, it grows both ways so it stays centred.
	_clock_label = _make_label("Clock", clock_font_size, text_color)
	_clock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_clock_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clock_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	bar.add_child(_clock_label)
	var bell := _make_label("Bell", bell_font_size, text_color)
	bell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bell.resized.connect(func() -> void:
		bell.position = Vector2(bar_width + bar_outline + bell_gap, (bar_height - bell.size.y) * 0.5))
	bar.add_child(bell)
	bell.text = "Bell"
	# The day, mirroring "Bell": right-aligned to the bar's left end.
	_day_label = _make_label("Day", bell_font_size, text_color)
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_day_label.resized.connect(_place_day_label)
	_day_label.visible = false
	bar.add_child(_day_label)
	return bar


func _place_day_label() -> void:
	_day_label.position = Vector2(-(bar_outline + day_gap) - _day_label.size.x,
			(bar_height - _day_label.size.y) * 0.5)


## With a day bar: under the day, right-aligned to the bar's left end.
func _place_score_label() -> void:
	_score_label.position = Vector2(-(bar_outline + day_gap) - _score_label.size.x,
			bar_height + bar_outline + score_gap)
	_score_label.pivot_offset = _score_label.size * 0.5


func _update_day() -> void:
	if not day:
		return
	_bar_fill.size = Vector2(bar_width * day.day_progress(), bar_height)
	_clock_label.text = clock_text(day.time_left())
	var left := day.customers_left()
	var left_text := customers_left_text(left)
	if left_text != _customers_label.text:
		_customers_label.text = left_text
		_customers_label.add_theme_color_override("font_color",
				all_served_color if left <= 0 else text_color)
	# Read every frame: the Run's _ready may come after this one's.
	var label_text := ""
	if run and run.day_name() != "":
		label_text = "%s · %d/%d" % [run.day_name(), run.day_number(), run.day_count()]
	if label_text != _day_label.text:
		_day_label.text = label_text
		# A shorter text doesn't shrink the label by itself.
		_day_label.size = Vector2.ZERO
		_place_day_label()
	_day_label.visible = label_text != ""


func _make_label(label_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	return label


func _show_score(score: int) -> void:
	_shown_score = score
	_score_label.text = "$%d" % score
	if day:
		# A shorter text doesn't shrink the label by itself.
		_score_label.size = Vector2.ZERO
		_place_score_label()


func _show_missed() -> void:
	var missed := spawner.missed if spawner else 0
	_shown_missed = missed
	_missed_label.text = "Missed %d" % missed
	# With a day, the customers left stand in for it.
	_missed_label.visible = missed > 0 and not day


func _on_score_changed(score: int) -> void:
	var went_up := score > _shown_score
	_show_score(score)
	if _tween:
		_tween.kill()
	_score_label.scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(_score_label, "scale", Vector2.ONE * (gain_pop if went_up else loss_dip), 0.08)
	_tween.tween_property(_score_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)

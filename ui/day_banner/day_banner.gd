class_name DayBanner
extends CanvasLayer
## The big words in the middle of the screen for a Day: the countdown
## ("3", "2", "1", one a second), "Go!" for the day's go_time as it starts,
## then nothing until the day ends: "Day done!" (warm) at the bell or "Out of
## time!" (red) when the clock runs out, shown until results_due. Built in code,
## big and outlined so it reads from the couch.
##
## Each new word pops in.
##
## With a Run wired (run), the day's name ("Monday") shows on a smaller
## line above the count while counting down and during "Go!", and hides after.
## With no run it stays hidden.

@export var day: Day
## The run whose day name shows above the count; without one, no name.
@export var run: Run

@export_group("Look")
@export var count_color := Color(1.0, 0.97, 0.9)
@export var go_color := Color(0.55, 1.0, 0.5)
@export var done_color := Color(1.0, 0.85, 0.3)
## "Out of time!" (the name is kept so scene overrides still apply).
@export var strikes_color := Color(1.0, 0.35, 0.3)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
## Size of the day's name above the count.
@export_range(8, 256, 1) var day_name_font_size := 64
@export_range(0, 64, 1) var outline_size := 24
## Scale a new word pops in from.
@export_range(1.0, 3.0, 0.05) var pop_scale := 1.4
## Seconds the pop takes to settle.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.25

var _label: Label
## The day's name above the count.
var _name_label: Label
var _tween: Tween
## Seconds "Go!" still shows (negative: not showing).
var _go_left := -1.0
## The end words while they show ("" before the end and after results_due).
var _end_text := ""


func _ready() -> void:
	_label = Label.new()
	_label.name = "Banner"
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_outline_color", outline_color)
	_label.add_theme_constant_override("outline_size", outline_size)
	_label.visible = false
	_label.resized.connect(func() -> void: _label.pivot_offset = _label.size * 0.5)
	add_child(_label)
	# Not a child of _label, so the count's pop doesn't scale it. Its bottom
	# sits just above the count's top.
	_name_label = Label.new()
	_name_label.name = "DayName"
	_name_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name_label.offset_bottom = -font_size * 0.6
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", day_name_font_size)
	_name_label.add_theme_color_override("font_color", count_color)
	_name_label.add_theme_color_override("font_outline_color", outline_color)
	_name_label.add_theme_constant_override("outline_size", outline_size)
	_name_label.visible = false
	add_child(_name_label)
	if day:
		day.day_started.connect(_on_day_started)
		day.day_ended.connect(_on_day_ended)
		day.results_due.connect(_on_results_due)
	_refresh()


func _process(delta: float) -> void:
	if _go_left >= 0.0:
		_go_left -= delta
	_refresh()


## The banner's text while it shows, else "" (for tests).
func banner_text() -> String:
	return _label.text if _label and _label.visible else ""


## The day's name above the count while it shows, else "" (for tests).
func day_name_text() -> String:
	return _name_label.text if _name_label and _name_label.visible else ""


func _refresh() -> void:
	var text := ""
	var color := count_color
	var show_name := false
	if not day:
		pass
	elif _end_text != "":
		text = _end_text
		color = strikes_color if day.out_of_time else done_color
	elif day.state == Day.State.COUNTDOWN:
		show_name = true
		var left := ceili(day.countdown_left())
		if left > 0:
			text = str(left)
	elif day.state == Day.State.RUNNING and _go_left > 0.0:
		show_name = true
		text = "Go!"
		color = go_color
	_show(text, color)
	# Read every frame: the Run's _ready may come after this one's.
	var day_name := run.day_name() if run and show_name else ""
	_name_label.text = day_name
	_name_label.visible = day_name != ""


func _show(text: String, color: Color) -> void:
	if text == "":
		_label.visible = false
		_label.text = ""
		return
	var is_new := not _label.visible or _label.text != text
	_label.text = text
	_label.add_theme_color_override("font_color", color)
	_label.visible = true
	if is_new:
		_pop()


func _pop() -> void:
	if _tween:
		_tween.kill()
	_label.scale = Vector2.ONE * pop_scale
	_tween = create_tween()
	_tween.tween_property(_label, "scale", Vector2.ONE, pop_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_day_started() -> void:
	_go_left = day.go_time


func _on_day_ended(out_of_time: bool) -> void:
	_go_left = -1.0
	_end_text = "Out of time!" if out_of_time else "Day done!"
	_refresh()


func _on_results_due() -> void:
	_end_text = ""
	_refresh()

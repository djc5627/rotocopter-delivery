class_name DayBanner
extends CanvasLayer
## The big words in the middle of the screen for a BoardDay: the countdown
## ("3", "2", "1", one a second), "Go!" for the day's go_time as it starts,
## then nothing until the day ends: "Day done!" (warm) at the bell or "Three
## strikes!" (red) on the last strike, shown until results_due. Built in code,
## big and outlined so it reads from the couch.
##
## Each new word pops in.

@export var day: BoardDay

@export_group("Look")
@export var count_color := Color(1.0, 0.97, 0.9)
@export var go_color := Color(0.55, 1.0, 0.5)
@export var done_color := Color(1.0, 0.85, 0.3)
@export var strikes_color := Color(1.0, 0.35, 0.3)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
@export_range(0, 64, 1) var outline_size := 24
## Scale a new word pops in from.
@export_range(1.0, 3.0, 0.05) var pop_scale := 1.4
## Seconds the pop takes to settle.
@export_range(0.01, 1.0, 0.01) var pop_time := 0.25

var _label: Label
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


func _refresh() -> void:
	var text := ""
	var color := count_color
	if not day:
		pass
	elif _end_text != "":
		text = _end_text
		color = strikes_color if day.out_of_strikes else done_color
	elif day.state == BoardDay.State.COUNTDOWN:
		var left := ceili(day.countdown_left())
		if left > 0:
			text = str(left)
	elif day.state == BoardDay.State.RUNNING and _go_left > 0.0:
		text = "Go!"
		color = go_color
	_show(text, color)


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


func _on_day_ended(out_of_strikes: bool) -> void:
	_go_left = -1.0
	_end_text = "Three strikes!" if out_of_strikes else "Day done!"
	_refresh()


func _on_results_due() -> void:
	_end_text = ""
	_refresh()

class_name ResultsScreen
extends CanvasLayer
## Shown when the shift ends (the bell rings): "Shift over!", or "Fired!"
## with fewer deliveries than the route's minimum, how the shift went, and a
## big "Ride again" button.
##
## Ride again with the button (touch or mouse), ui_accept, or either throw
## button (so a controller or the on-screen throw buttons work). Input is
## ignored for arm_delay after it appears, so a throw still held at the
## bell doesn't skip past it.

@export var route: RouteRun
@export var tracker: DeliveryTracker
@export var thrower: Thrower
## Seconds after the bell before the screen appears (the cart rolls to a
## stop first).
@export_range(0.0, 5.0, 0.05) var show_delay := 1.0
## Seconds after appearing before input counts.
@export_range(0.0, 3.0, 0.05) var arm_delay := 0.6

@export_group("Look")
@export var label_color := Color(0.45, 0.38, 0.33)
@export var value_color := Color(0.2, 0.15, 0.12)
@export var title_color := Color(0.9, 0.42, 0.32)
@export var fired_color := Color(0.72, 0.13, 0.13)
@export_range(8, 96) var stat_font_size := 28

var _shown_for := -1.0
var _restarting := false

@onready var _title: Label = %Title
@onready var _stats: GridContainer = %Stats
@onready var _ride_again: Button = %RideAgain
@onready var _panel: Control = %Panel


func _ready() -> void:
	visible = false
	_ride_again.pressed.connect(_ride_again_now)
	if route:
		route.finished.connect(_on_route_finished)


func is_showing() -> bool:
	return visible


## The value shown for the stat named [param label], or "" (for tests).
func stat_text(label: String) -> String:
	for i in range(0, _stats.get_child_count() - 1, 2):
		if (_stats.get_child(i) as Label).text == label:
			return (_stats.get_child(i + 1) as Label).text
	return ""


func title_text() -> String:
	return _title.text


func _on_route_finished() -> void:
	await get_tree().create_timer(show_delay, false).timeout
	_show()


func _show() -> void:
	var fired := route != null and route.is_fired()
	_title.text = "Fired!" if fired else "Shift over!"
	_title.add_theme_color_override("font_color", fired_color if fired else title_color)
	for child in _stats.get_children():
		child.queue_free()
	for row: Array in _rows():
		_add_stat(row[0], row[1])
	visible = true
	_shown_for = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2.ONE * 0.6
	_panel.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	_ride_again.grab_focus()


## [label, value] pairs, in order.
func _rows() -> Array:
	var rows := []
	if tracker:
		var direct := tracker.deliveries
		var close := tracker.close_deliveries
		rows.append(["Delivered", "%d  (%d direct)" % [direct + close, direct]])
		var t := tracker.tally
		var mailboxes := t[Delivery.Tier.PERFECT] + t[Delivery.Tier.GOOD] + t[Delivery.Tier.SLOPPY]
		if mailboxes > 0:
			rows.append(["Mailboxes", str(mailboxes)])
		rows.append(["Mischief", str(tracker.mischief)])
		rows.append(["Best combo", "x%d" % tracker.best_combo])
	if thrower:
		rows.append(["Packages left", str(thrower.packages)])
	if route:
		rows.append(["Missed", str(route.missed)])
		rows.append(["Needed", str(route.minimum_deliveries)])
		rows.append(["Laps", str(route.lap)])
	return rows


func _add_stat(label: String, value: String) -> void:
	var name_label := Label.new()
	name_label.text = label
	name_label.add_theme_color_override("font_color", label_color)
	name_label.add_theme_font_size_override("font_size", stat_font_size)
	_stats.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", value_color)
	value_label.add_theme_font_size_override("font_size", stat_font_size)
	_stats.add_child(value_label)


func _process(delta: float) -> void:
	if not visible:
		return
	_shown_for += delta
	if _shown_for < arm_delay:
		return
	for action: StringName in [&"throw_left", &"throw_right", &"ui_accept"]:
		if Input.is_action_just_pressed(action):
			_ride_again_now()
			return


func _ride_again_now() -> void:
	if _restarting or _shown_for < arm_delay:
		return
	_restarting = true
	if route:
		route.restart()

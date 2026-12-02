class_name Hud
extends CanvasLayer
## The in-game HUD, at the top centre of the screen (clear of the touch
## controls at the bottom and the notch at the sides): the time left in the
## shift, how many packages are left, and the mischief scored.
##
## The clock turns red and pulses once a second in the route's warning time.
##
## The package count pops when it goes up, dips when one is thrown, and
## wiggles red when a throw is let go with nothing left. The mischief total
## pops when it goes up.

@export var thrower: Thrower
@export var tracker: DeliveryTracker
@export var route: RouteRun

@export_group("Look")
@export var text_color := Color(1.0, 0.97, 0.9)
## Count colour with no packages left.
@export var empty_color := Color(0.95, 0.35, 0.3)
## Flash colour when a package is picked up.
@export var gain_color := Color(0.98, 0.85, 0.4)
@export var mischief_color := Color(1.0, 0.62, 0.85)
## Flash colour when mischief is scored.
@export var mischief_flash := Color(1.0, 0.92, 0.98)
## Clock colour in the last seconds of the shift.
@export var warning_color := Color(0.95, 0.35, 0.3)

@export_group("Juice")
## Scale the count pops to when it goes up.
@export_range(1.0, 2.0, 0.05) var gain_pop := 1.35
## Scale it dips to when a package is thrown.
@export_range(0.5, 1.0, 0.05) var spend_dip := 0.85
## Degrees the count wiggles side to side on an empty throw.
@export_range(0.0, 45.0, 1.0) var shake_angle := 14.0
## Seconds the shake lasts.
@export_range(0.05, 1.0, 0.05) var shake_time := 0.35
## Scale the clock pulses to each second of the warning time.
@export_range(1.0, 2.0, 0.05) var warning_pulse := 1.3

var _tween: Tween
var _shake_tween: Tween
var _mischief_tween: Tween
var _clock_tween: Tween
var _shown_seconds := -1

@onready var _box: Control = $Top/Row/Packages
@onready var _count: Label = $Top/Row/Packages/Count
@onready var _mischief: Label = $Top/Row/Mischief
@onready var _clock: Label = $Top/Row/Clock


func _ready() -> void:
	_box.resized.connect(_center_pivot)
	_mischief.resized.connect(_center_pivot)
	_clock.resized.connect(_center_pivot)
	_clock.visible = route != null
	_center_pivot()
	if thrower:
		thrower.packages_changed.connect(_on_packages_changed)
		thrower.empty_throw.connect(_on_empty_throw)
	if tracker:
		tracker.mischief_scored.connect(_on_mischief_scored)
	_show_count()
	_show_mischief()
	_update_clock()


func _process(_delta: float) -> void:
	_update_clock()


## The time shown on the clock (for tests).
func clock_text() -> String:
	return _clock.text


## True while the clock shows the warning colour (for tests).
func clock_warning() -> bool:
	return _clock.modulate == warning_color


func _update_clock() -> void:
	if route == null:
		return
	var seconds := ceili(route.time_left)
	if seconds == _shown_seconds:
		return
	_shown_seconds = seconds
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	var warning := route.is_warning() or route.is_over()
	_clock.modulate = warning_color if warning else text_color
	if warning and not route.is_over():
		if _clock_tween:
			_clock_tween.kill()
		_clock.scale = Vector2.ONE * warning_pulse
		_clock_tween = create_tween()
		_clock_tween.tween_property(_clock, "scale", Vector2.ONE, 0.4) \
				.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The package count shown, as text (for tests).
func count_text() -> String:
	return _count.text


## The mischief total shown, as text (for tests).
func mischief_text() -> String:
	return _mischief.text


func _center_pivot() -> void:
	_box.pivot_offset = _box.size * 0.5
	_mischief.pivot_offset = _mischief.size * 0.5
	_clock.pivot_offset = _clock.size * 0.5


func _show_mischief() -> void:
	_mischief.text = "MISCHIEF %d" % (tracker.mischief if tracker else 0)
	_mischief.modulate = mischief_color


func _on_mischief_scored(_points: int, _total: int, _at: Vector3) -> void:
	_show_mischief()
	if _mischief_tween:
		_mischief_tween.kill()
	_mischief.scale = Vector2.ONE * gain_pop
	_mischief.modulate = mischief_flash
	_mischief_tween = create_tween().set_parallel()
	_mischief_tween.tween_property(_mischief, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_mischief_tween.tween_property(_mischief, "modulate", mischief_color, 0.35)


func _show_count() -> void:
	var count := thrower.packages if thrower else 0
	_count.text = "x%d" % count
	_count.modulate = text_color if count > 0 else empty_color


func _on_packages_changed(_count_now: int, change: int) -> void:
	_show_count()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if change > 0:
		_box.scale = Vector2.ONE * gain_pop
		_count.modulate = gain_color
		_tween.set_parallel()
		_tween.tween_property(_box, "scale", Vector2.ONE, 0.35) \
				.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_count, "modulate", text_color, 0.35)
	else:
		_box.scale = Vector2.ONE * spend_dip
		_tween.tween_property(_box, "scale", Vector2.ONE, 0.2) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_empty_throw(_side: int) -> void:
	if _shake_tween:
		_shake_tween.kill()
	_count.modulate = empty_color
	_shake_tween = create_tween()
	var steps := 6
	for i in steps:
		var side := 1.0 if i % 2 == 0 else -1.0
		var falloff := 1.0 - float(i) / steps
		_shake_tween.tween_property(_box, "rotation_degrees", side * shake_angle * falloff,
				shake_time / (steps + 1))
	_shake_tween.tween_property(_box, "rotation_degrees", 0.0, shake_time / (steps + 1))

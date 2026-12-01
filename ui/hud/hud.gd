class_name Hud
extends CanvasLayer
## The in-game HUD: how many packages are left, at the top centre of the
## screen (clear of the touch controls at the bottom and the notch at the
## sides).
##
## The count pops when it goes up, dips when one is thrown, and shakes red
## when a throw is let go with nothing left.

@export var thrower: Thrower

@export_group("Look")
@export var text_color := Color(1.0, 0.97, 0.9)
## Count colour with no packages left.
@export var empty_color := Color(0.95, 0.35, 0.3)
## Flash colour when a package is picked up.
@export var gain_color := Color(0.98, 0.85, 0.4)

@export_group("Juice")
## Scale the count pops to when it goes up.
@export_range(1.0, 2.0, 0.05) var gain_pop := 1.35
## Scale it dips to when a package is thrown.
@export_range(0.5, 1.0, 0.05) var spend_dip := 0.85
## Degrees the count wiggles side to side on an empty throw.
@export_range(0.0, 45.0, 1.0) var shake_angle := 14.0
## Seconds the shake lasts.
@export_range(0.05, 1.0, 0.05) var shake_time := 0.35

var _tween: Tween
var _shake_tween: Tween

@onready var _box: Control = $Top/Packages
@onready var _count: Label = $Top/Packages/Count


func _ready() -> void:
	_box.resized.connect(_center_pivot)
	_center_pivot()
	if thrower:
		thrower.packages_changed.connect(_on_packages_changed)
		thrower.empty_throw.connect(_on_empty_throw)
	_show_count()


## The number shown, as text (for tests).
func count_text() -> String:
	return _count.text


func _center_pivot() -> void:
	_box.pivot_offset = _box.size * 0.5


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

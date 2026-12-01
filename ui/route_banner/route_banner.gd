class_name RouteBanner
extends CanvasLayer
## Full-screen moments of a shift: the fade that hides the cart's jump from
## the end of a lap back to the start, a "Lap N" banner as the next lap
## begins, and "DING!" when the bell rings.
##
## Sits under the HUD, so the clock and counts stay visible through the fade.

@export var route: RouteRun

@export_group("Look")
@export var fade_color := Color(0.08, 0.06, 0.1)
@export var lap_color := Color(1.0, 0.97, 0.9)
@export var bell_color := Color(1.0, 0.85, 0.3)
## Seconds a banner stays up (after popping in, before fading out).
@export_range(0.1, 5.0, 0.05) var banner_time := 0.9
## Scale a banner pops in from.
@export_range(1.0, 3.0, 0.05) var banner_pop := 1.8

var _fade_tween: Tween
var _banner_tween: Tween

@onready var _fade: ColorRect = $Fade
@onready var _banner: Label = $Banner


func _ready() -> void:
	_fade.color = Color(fade_color, 0.0)
	_banner.modulate.a = 0.0
	_banner.resized.connect(_center_pivot)
	_center_pivot()
	if route:
		route.lap_ending.connect(_on_lap_ending)
		route.lap_started.connect(_on_lap_started)
		route.finished.connect(_on_finished)


## How dark the fade is, 0 to 1 (for tests).
func fade_amount() -> float:
	return _fade.color.a


## The banner's text while it's showing, else "" (for tests).
func banner_text() -> String:
	return _banner.text if _banner.modulate.a > 0.0 else ""


func _center_pivot() -> void:
	_banner.pivot_offset = _banner.size * 0.5


func _fade_to(amount: float) -> void:
	if _fade_tween:
		_fade_tween.kill()
	var seconds := route.fade_time if route else 0.3
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", amount, seconds)


func _on_lap_ending() -> void:
	_fade_to(1.0)


func _on_lap_started(lap: int) -> void:
	_fade_to(0.0)
	_show_banner("Lap %d" % lap, lap_color)


func _on_finished() -> void:
	_fade_to(0.0)
	_show_banner("DING!", bell_color)


func _show_banner(text: String, color: Color) -> void:
	if _banner_tween:
		_banner_tween.kill()
	_banner.text = text
	_banner.modulate = color
	_banner.scale = Vector2.ONE * banner_pop
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(banner_time)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.3)

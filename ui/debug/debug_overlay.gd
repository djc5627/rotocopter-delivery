extends CanvasLayer
## On-screen readout of the cart's movement numbers, for tuning.
## Debug builds only. F3 toggles it.

## The cart to read from.
@export var cart: CartController
## Whether the readout is showing when the scene starts.
@export var show_on_start := true

@onready var _label: Label = $Label


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	visible = show_on_start


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible or cart == null or cart.chunk == null:
		return
	_label.text = "\n".join([
		"speed     %5.1f m/s   (min %.0f / cruise %.0f / max %.0f)" % [cart.speed, cart.min_speed, cart.cruise_speed, cart.max_speed],
		"offset    %+5.2f m     (limit ±%.2f)" % [cart.lateral_offset, cart.max_offset()],
		"steer     %+5.1f m/s" % cart.lateral_velocity,
		"progress  %5.1f / %.1f m" % [cart.progress, cart.chunk.get_length()],
		_throw_line(),
		"fps       %d" % Engine.get_frames_per_second(),
		"[F3] hide",
	])


func _throw_line() -> String:
	var thrower := cart.get_node_or_null("Thrower") as Thrower
	if thrower == null:
		return "throw     (no thrower)"
	if not thrower.is_charging():
		return "throw     ready        (hold Q / E)"
	var bar_length := 10
	var filled := roundi(thrower.charge * bar_length)
	return "throw     %s %s %3d%%  %4.1f m" % [
		"L" if thrower.charging_side < 0 else "R",
		"#".repeat(filled) + ".".repeat(bar_length - filled),
		roundi(thrower.charge * 100.0),
		thrower.current_distance(),
	]

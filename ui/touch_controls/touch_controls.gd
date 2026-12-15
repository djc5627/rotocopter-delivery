class_name TouchControls
extends CanvasLayer
## On-screen controls for playing the web build on a phone.
##
## Left thumb: a joystick (steer left/right, which also aims while charging
## a throw; up accelerates, down brakes). Right thumb: two buttons that hold
## throw_left / throw_right (hold to charge, release to throw). They press
## the same input actions as the keyboard and gamepad.
##
## Only for the web build on a phone or tablet: on iOS/Android (the web_ios /
## web_android features), or once the screen is touched (iPadOS Safari
## passes itself off as a Mac). Adding ?touch to the page URL forces them on
## and lets the mouse drive them, for testing on a computer.
##
## On such a device:
## - Using a controller hides the touch controls; touching the screen brings
##   them back.
## - Holding it upright shows a "turn your phone sideways" prompt and pauses
##   the game until it's turned.
##
## BoardTouchControls extends this for the greybox board: a subclass
## overrides _touch_controls() and _layout() and keeps the rest.

## Treat this as a phone everywhere, even off the web (for trying layouts).
@export var always_show := false
## Gap kept from the screen edges, on top of the notch / home-bar insets.
@export_range(0.0, 200.0, 1.0) var edge_margin := 36.0
## How far a stick must be pushed to count as using the controller (ignores
## stick drift).
@export_range(0.1, 1.0, 0.05) var gamepad_stick_threshold := 0.5

## True on a touch device we're playing on: the controls and prompt apply.
var _phone := false
## True after controller input, until the screen is touched again.
var _using_gamepad := false
## True while this paused the game for the portrait prompt.
var _paused_for_portrait := false

## True while the touch controls themselves are showing.
var _controls_shown := false

@onready var _rotate_prompt: Control = $RotatePrompt


func _ready() -> void:
	# Keep running while the portrait prompt pauses the game, to unpause it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forced := always_show or _url_has_touch_flag()
	if forced:
		# Let the mouse act as a finger, for testing on a computer.
		Input.emulate_touch_from_mouse = true
	_phone = forced or OS.has_feature("web_ios") or OS.has_feature("web_android")
	print("Touch controls: ", "on" if _phone else "off", " (forced=%s ios=%s android=%s web=%s)" % [
			forced, OS.has_feature("web_ios"), OS.has_feature("web_android"), OS.has_feature("web")])
	# Off the web nothing can change, unless forced on.
	set_process_input(OS.has_feature("web") or forced)
	get_viewport().size_changed.connect(_refresh)
	_refresh()


func _exit_tree() -> void:
	_set_paused(false)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		# A touch on a web page we didn't recognise as a phone (e.g. iPad), or
		# the player putting the controller down.
		if not _phone or _using_gamepad:
			_phone = true
			_using_gamepad = false
			_refresh()
	elif _phone and not _using_gamepad and _is_gamepad_use(event):
		_using_gamepad = true
		_refresh()


## True when this is the player using a controller (not stick drift).
func _is_gamepad_use(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= gamepad_stick_threshold
	return false


func is_using_gamepad() -> bool:
	return _using_gamepad


func is_showing_rotate_prompt() -> bool:
	return _rotate_prompt.visible


## True while the touch controls are showing (a phone, held sideways, with
## no controller in use).
func are_controls_shown() -> bool:
	return _controls_shown


## The controls shown and hidden together (not the rotate prompt).
func _touch_controls() -> Array[Control]:
	return [$Joystick as Control, $ThrowLeft as Control, $ThrowRight as Control]


## Shows the touch controls, the rotate prompt or neither, and lays them out.
func _refresh() -> void:
	var screen := get_viewport().get_visible_rect().size
	var portrait := _phone and screen.y > screen.x
	visible = _phone
	_rotate_prompt.visible = portrait
	var show_controls := _phone and not portrait and not _using_gamepad
	_controls_shown = show_controls
	for control: Control in _touch_controls():
		control.visible = show_controls
	_set_paused(portrait)
	if show_controls:
		_layout(screen)


func _set_paused(on: bool) -> void:
	if on and not get_tree().paused:
		get_tree().paused = true
		_paused_for_portrait = true
	elif not on and _paused_for_portrait:
		get_tree().paused = false
		_paused_for_portrait = false


## Places the controls in the bottom corners, clear of the notch and home bar.
func _layout(screen: Vector2) -> void:
	var joystick := $Joystick as Control
	var throw_left := $ThrowLeft as Control
	var throw_right := $ThrowRight as Control
	var inset := _safe_insets(screen)
	var left := edge_margin + inset.x
	var right := edge_margin + inset.y
	var bottom := edge_margin + inset.z
	# The joystick appears wherever the left thumb lands in the lower-left area.
	joystick.position = Vector2(left, screen.y * 0.3)
	joystick.size = Vector2(screen.x * 0.42 - left, screen.y * 0.7 - bottom)
	var button := throw_right.size
	throw_right.position = Vector2(screen.x - right - button.x, screen.y - bottom - button.y)
	throw_left.position = throw_right.position + Vector2(-button.x - 28.0, -button.y * 0.35)


## Left, right and bottom safe-area insets of the page, in viewport units.
func _safe_insets(screen: Vector2) -> Vector3:
	if not OS.has_feature("web"):
		return Vector3.ZERO
	var js := """(() => {
		const d = document.createElement('div');
		d.style.cssText = 'position:fixed;visibility:hidden;padding:0 env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
		document.body.appendChild(d);
		const s = getComputedStyle(d);
		const r = [parseFloat(s.paddingLeft), parseFloat(s.paddingRight), parseFloat(s.paddingBottom), window.innerWidth].join(',');
		d.remove();
		return r;
	})()"""
	var parts := str(JavaScriptBridge.eval(js, true)).split(",")
	if parts.size() != 4 or parts[3].to_float() <= 0.0:
		return Vector3.ZERO
	var scale := screen.x / parts[3].to_float()
	return Vector3(parts[0].to_float(), parts[1].to_float(), parts[2].to_float()) * scale


func _url_has_touch_flag() -> bool:
	if not OS.has_feature("web"):
		return false
	var js := "new URLSearchParams(window.location.search).has('touch') ? 'yes' : 'no'"
	return str(JavaScriptBridge.eval(js, true)) == "yes"

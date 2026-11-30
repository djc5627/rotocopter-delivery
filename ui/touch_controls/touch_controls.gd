class_name TouchControls
extends CanvasLayer
## On-screen controls for playing the web build on a phone.
##
## Left thumb: a joystick (steer left/right, which also aims while charging
## a throw; up accelerates, down brakes). Right thumb: two buttons that hold
## throw_left / throw_right (hold to charge, release to throw). They press
## the same input actions as the keyboard and gamepad.
##
## Shown only in the web build on a phone or tablet: on iOS/Android (the
## web_ios / web_android features), or once the screen is touched (iPadOS
## Safari passes itself off as a Mac). Adding ?touch to the page URL forces
## them on and lets the mouse drive them, for testing on a computer.

## Show the controls everywhere, even off the web (for trying layouts).
@export var always_show := false
## Gap kept from the screen edges, on top of the notch / home-bar insets.
@export_range(0.0, 200.0, 1.0) var edge_margin := 36.0

@onready var _joystick: Control = $Joystick
@onready var _throw_left: Control = $ThrowLeft
@onready var _throw_right: Control = $ThrowRight


func _ready() -> void:
	var forced := always_show or _url_has_touch_flag()
	if forced:
		# Let the mouse act as a finger, for testing on a computer.
		Input.emulate_touch_from_mouse = true
	visible = forced or OS.has_feature("web_ios") or OS.has_feature("web_android")
	print("Touch controls: ", "shown" if visible else "hidden", " (forced=%s ios=%s android=%s web=%s)" % [
			forced, OS.has_feature("web_ios"), OS.has_feature("web_android"), OS.has_feature("web")])
	# Off the web, nothing can turn them on later.
	set_process_input(not visible and OS.has_feature("web"))
	get_viewport().size_changed.connect(_layout)
	_layout()


func _input(event: InputEvent) -> void:
	# First touch on a web page we didn't recognise as a phone (e.g. iPad).
	if event is InputEventScreenTouch and not Input.emulate_touch_from_mouse:
		visible = true
		set_process_input(false)
		_layout()


## Places the controls in the bottom corners, clear of the notch and home bar.
func _layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	var inset := _safe_insets(screen)
	var left := edge_margin + inset.x
	var right := edge_margin + inset.y
	var bottom := edge_margin + inset.z
	# The joystick appears wherever the left thumb lands in the lower-left area.
	_joystick.position = Vector2(left, screen.y * 0.3)
	_joystick.size = Vector2(screen.x * 0.42 - left, screen.y * 0.7 - bottom)
	var button := _throw_right.size
	_throw_right.position = Vector2(screen.x - right - button.x, screen.y - bottom - button.y)
	_throw_left.position = _throw_right.position + Vector2(-button.x - 28.0, -button.y * 0.35)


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

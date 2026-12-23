class_name TouchControls
extends CanvasLayer
## On-screen controls for player 1's elf on the greybox board (the Elf in
## group "players" with player_index 1), for playing the web build on a phone.
##
## Only for the web build on a phone or tablet: on iOS/Android (the web_ios /
## web_android features), or once the screen is touched (iPadOS Safari
## passes itself off as a Mac). Adding ?touch to the page URL forces them on
## and lets the mouse drive them, for testing on a computer.
##
## On such a device:
## - Using a controller hides the touch controls; touching the screen brings
##   them back.
## - Holding it upright shows a "turn your phone sideways" prompt
##   (RotatePrompt) and pauses the game until it's turned.
##
## Left half of the screen: a joystick that appears where the thumb lands (a
## ring of joystick_radius with a knob clamped inside it). Its vector (length
## 0 to 1, up is negative y, zero within joystick_deadzone) walks the elf
## through Elf.touch_move. Right half: two buttons side by side, split by
## grab_share. The outer part, by the screen's edge, is Grab (Elf.touch_grab);
## the inner part, by the middle, is Use (Elf.touch_use). A finger landing
## anywhere in a part holds that button until it lifts, even if it slides out
## of the part, so a tap is a press; a gold ring sits under it. One finger on
## the joystick and one on each button all work at once. They are set on the
## elf every physics frame (before the elves read them) and cleared when no
## finger is down or the controls hide.
##
## Idle, a faint joystick marks the left half, and a faint ring with its
## name ("Use", "Grab") marks each button.
## The fingers are read in _input without handling the events, so buttons
## underneath (the results screen's Play again) still take taps. A touch on a
## node in the group "touch_blockers" (QualityMenu) is left to it.
##
## Debug buttons: small round buttons in a row under the order tickets
## (OrderTickets), from the right edge leftwards, each shown only when what it drives is on the
## board:
## - skip (">>"): an enabled RunDebugSkip (group "run_debug_skips"); holding
##   it for skip_hold_time calls skip() once;
## - pause: a PauseMenu (group "pause_menus"); a tap pauses, and another (its
##   mark is then a play sign) resumes;
## - next map (">") and previous map ("<"): a LayoutLoader (group
##   "layout_loaders") with more than one layout; holding for
##   layout_hold_time calls next_layout() or previous_layout() once;
## - camera: a CameraRig (group "camera_rigs"); a tap switches to its next
##   camera option.
## While a hold button is held a gold ring fills clockwise; lifting early
## cancels. A finger on a button never moves or acts the elf.

## Treat this as a phone everywhere, even off the web (for trying layouts).
@export var always_show := false
## How far a stick must be pushed to count as using the controller (ignores
## stick drift).
@export_range(0.1, 1.0, 0.05) var gamepad_stick_threshold := 0.5
## Radius of the joystick's ring, in pixels: the knob at the ring is full tilt.
@export_range(10.0, 400.0, 1.0) var joystick_radius := 110.0
## Joystick tilt (0 to 1) below which the elf doesn't move.
@export_range(0.0, 0.9, 0.01) var joystick_deadzone := 0.15
## Radius of the Grab and Use rings, in pixels.
@export_range(10.0, 300.0, 1.0) var action_ring_radius := 70.0
## Size of the names in the Grab and Use rings, in pixels.
@export_range(8, 96, 1) var label_font_size := 32
## Gap from the screen's sides to the idle joystick (left) and Grab ring
## (right), in pixels.
@export_range(0.0, 300.0, 1.0) var side_margin := 24.0
## Gap between the idle Grab and Use rings, in pixels. The right half splits
## in the middle of it: Grab on the outside, Use from there to the middle.
@export_range(0.0, 200.0, 1.0) var action_gap := 20.0
## How far down the screen the joystick and both rings rest, as a share of its
## height.
@export_range(0.0, 1.0, 0.01) var rest_height := 0.7
@export var ring_color := Color(1, 1, 1, 0.25)
@export var knob_color := Color(1, 1, 1, 0.45)
@export var held_color := Color(1, 0.82, 0.3, 0.6)

@export_group("Debug buttons")
## Seconds a finger must hold the skip button to skip.
@export_range(0.1, 5.0, 0.05) var skip_hold_time := 1.0
## Seconds a finger must hold the next or previous map button to switch.
@export_range(0.1, 5.0, 0.05) var layout_hold_time := 1.0
## Radius of each debug button, in pixels.
@export_range(10.0, 120.0, 1.0) var skip_radius := 30.0
## Gap from the screen's right edge to the first button, in pixels.
@export_range(0.0, 200.0, 1.0) var skip_margin := 20.0
## Gap from the top of the screen to the buttons, in pixels: under the order
## tickets and their NEXT labels.
@export_range(0.0, 400.0, 1.0) var buttons_top := 104.0
## Gap between neighbouring buttons, in pixels.
@export_range(0.0, 200.0, 1.0) var button_gap := 24.0
## How much bigger than a button a touch still counts (a fingertip's slack;
## neighbours split the gap between them).
@export_range(1.0, 3.0, 0.05) var skip_touch_slack := 1.4

const SKIP := &"skip"
const PAUSE := &"pause"
const NEXT_MAP := &"next_map"
const PREVIOUS_MAP := &"previous_map"
const CAMERA := &"camera"

## True on a touch device we're playing on: the controls and prompt apply.
var _phone := false
## True after controller input, until the screen is touched again.
var _using_gamepad := false
## True while this paused the game for the portrait prompt.
var _paused_for_portrait := false
## True while the touch controls themselves are showing.
var _controls_shown := false
## Index of the finger on the joystick, or -1.
var _move_finger := -1
var _move_origin := Vector2.ZERO
var _move_at := Vector2.ZERO
## Index of the finger holding Grab, or -1.
var _grab_finger := -1
var _grab_at := Vector2.ZERO
## True from a touch on Grab until the next physics frame, so a tap that lifts
## before then still presses.
var _grab_tap_pending := false
## The same three for Use.
var _use_finger := -1
var _use_at := Vector2.ZERO
var _use_tap_pending := false
## Index of the finger on a debug button, or -1.
var _button_finger := -1
## Which button that finger is on.
var _button_id := &""
## Seconds the button finger has held.
var _button_held := 0.0
## Whether this hold has already fired.
var _button_fired := false
## Left and right edges of the touch area (inside the safe insets), in pixels.
var _left_edge := 0.0
var _right_edge := 0.0

@onready var _overlay: Control = $Overlay
@onready var _rotate_prompt: Control = $RotatePrompt


func _ready() -> void:
	# Run before the elves, so a touch reaches the elf on the frame it lands.
	process_physics_priority = -10
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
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


func is_using_gamepad() -> bool:
	return _using_gamepad


func is_showing_rotate_prompt() -> bool:
	return _rotate_prompt.visible


## True while the touch controls are showing (a phone, held sideways, with
## no controller in use).
func are_controls_shown() -> bool:
	return _controls_shown


## Shows the touch controls, the rotate prompt or neither, and lays them out.
func _refresh() -> void:
	var screen := get_viewport().get_visible_rect().size
	var portrait := _phone and screen.y > screen.x
	visible = _phone
	_rotate_prompt.visible = portrait
	var show_controls := _phone and not portrait and not _using_gamepad
	_controls_shown = show_controls
	_overlay.visible = show_controls
	_set_paused(portrait)
	# On a phone the graphics button goes to the top, clear of the thumbs, in
	# place of the camera's key hints, which are no use there.
	get_tree().call_group(&"touch_blockers", &"set_at_top", _phone and not portrait)
	get_tree().set_group(&"key_hints", &"visible", not _phone)
	if show_controls:
		_layout(screen)
	else:
		_lift_all()


func _set_paused(on: bool) -> void:
	if on and not get_tree().paused:
		get_tree().paused = true
		_paused_for_portrait = true
	elif not on and _paused_for_portrait:
		get_tree().paused = false
		_paused_for_portrait = false


## Keeps the touch area inside the notch and home-bar insets.
func _layout(screen: Vector2) -> void:
	var inset := safe_insets(screen)
	_left_edge = inset.x
	_right_edge = screen.x - inset.y
	_overlay.queue_redraw()


## Left, right and bottom safe-area insets of the page, in viewport units (none
## off the web).
static func safe_insets(screen: Vector2) -> Vector3:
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
	if not are_controls_shown():
		return
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed:
			_finger_down(touch.index, touch.position)
		elif touch.index == _button_finger:
			_button_finger = -1
			_button_id = &""
			_button_held = 0.0
			_overlay.queue_redraw()
		elif touch.index == _move_finger:
			_move_finger = -1
			_overlay.queue_redraw()
		elif touch.index == _grab_finger:
			_grab_finger = -1
			_overlay.queue_redraw()
		elif touch.index == _use_finger:
			_use_finger = -1
			_overlay.queue_redraw()
		return
	var drag := event as InputEventScreenDrag
	if drag:
		if drag.index == _move_finger:
			_move_at = drag.position
			_overlay.queue_redraw()
		elif drag.index == _grab_finger:
			_grab_at = drag.position
			_overlay.queue_redraw()
		elif drag.index == _use_finger:
			_use_at = drag.position
			_overlay.queue_redraw()


## True when this is the player using a controller (not stick drift).
func _is_gamepad_use(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) >= gamepad_stick_threshold
	return false


func _process(delta: float) -> void:
	if _button_finger == -1 or _button_fired:
		return
	_button_held += delta
	_overlay.queue_redraw()
	if _button_held >= _hold_time(_button_id):
		_button_fired = true
		_fire(_button_id)


## Seconds button [param id] must be held (0 for a tap button).
func _hold_time(id: StringName) -> float:
	match id:
		SKIP:
			return skip_hold_time
		NEXT_MAP, PREVIOUS_MAP:
			return layout_hold_time
	return 0.0


func _fire(id: StringName) -> void:
	match id:
		SKIP:
			var skip := debug_skip()
			if skip:
				skip.skip()
		PAUSE:
			var menu := pause_menu()
			if menu:
				menu.set_paused(not menu.is_paused(), "Tap the play button to resume")
		NEXT_MAP:
			var loader := layout_loader()
			if loader:
				loader.next_layout()
		PREVIOUS_MAP:
			var loader := layout_loader()
			if loader:
				loader.previous_layout()
		CAMERA:
			var rig := camera_rig()
			if rig:
				rig.next_option()
	_overlay.queue_redraw()


func _physics_process(_delta: float) -> void:
	var elf := player_elf()
	if elf == null:
		return
	elf.touch_move = joystick_vector()
	elf.touch_grab = is_grab_held() or _grab_tap_pending
	elf.touch_use = is_use_held() or _use_tap_pending
	_grab_tap_pending = false
	_use_tap_pending = false


## Player 1's elf (group "players", player_index 1), or null.
func player_elf() -> Elf:
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.player_index == 1:
			return elf
	return null


## The joystick's vector: length 0 to 1, up is negative y, zero within the
## deadzone or with no finger on it.
func joystick_vector() -> Vector2:
	if _move_finger == -1:
		return Vector2.ZERO
	var tilt := ((_move_at - _move_origin) / joystick_radius).limit_length(1.0)
	return tilt if tilt.length() >= joystick_deadzone else Vector2.ZERO


## True while a finger holds Grab.
func is_grab_held() -> bool:
	return _grab_finger != -1


## True while a finger holds Use.
func is_use_held() -> bool:
	return _use_finger != -1


## Where the right half splits, in pixels: Use to the left, Grab to the right.
func split_x() -> float:
	return grab_center().x - action_ring_radius - action_gap * 0.5


## Where the idle Grab ring rests, in pixels: by the right edge.
func grab_center() -> Vector2:
	return Vector2(_right_edge - side_margin - action_ring_radius, _rest_y())


## Where the idle Use ring rests, in pixels: just inside Grab.
func use_center() -> Vector2:
	return grab_center() + Vector2.LEFT * (action_ring_radius * 2.0 + action_gap)


## Where the idle joystick rests, in pixels: by the left edge.
func joystick_center() -> Vector2:
	return Vector2(_left_edge + side_margin + joystick_radius, _rest_y())


func _middle_x() -> float:
	return get_viewport().get_visible_rect().size.x * 0.5


func _rest_y() -> float:
	return get_viewport().get_visible_rect().size.y * rest_height


## The board's enabled RunDebugSkip, or null.
func debug_skip() -> RunDebugSkip:
	for node in get_tree().get_nodes_in_group(&"run_debug_skips"):
		var skip := node as RunDebugSkip
		if skip and skip.enabled:
			return skip
	return null


## The board's PauseMenu, or null.
func pause_menu() -> PauseMenu:
	return get_tree().get_first_node_in_group(&"pause_menus") as PauseMenu


## The board's CameraRig, or null.
func camera_rig() -> CameraRig:
	return get_tree().get_first_node_in_group(&"camera_rigs") as CameraRig


## The board's LayoutLoader when it has more than one layout, or null.
func layout_loader() -> LayoutLoader:
	for node in get_tree().get_nodes_in_group(&"layout_loaders"):
		var loader := node as LayoutLoader
		if loader and not loader.is_queued_for_deletion() and loader.layouts.size() > 1:
			return loader
	return null


## The debug buttons on show, from the top-right corner leftwards (empty
## while the controls hide).
func debug_buttons() -> Array[StringName]:
	var ids: Array[StringName] = []
	if not are_controls_shown():
		return ids
	if debug_skip():
		ids.append(SKIP)
	if pause_menu():
		ids.append(PAUSE)
	if layout_loader():
		ids.append(NEXT_MAP)
		ids.append(PREVIOUS_MAP)
	if camera_rig():
		ids.append(CAMERA)
	return ids


## Whether button [param id] shows.
func is_button_shown(id: StringName) -> bool:
	return debug_buttons().has(id)


## Button [param id]'s centre in pixels (where it would be first in the row
## when it isn't shown).
func button_center(id: StringName) -> Vector2:
	var slot := maxi(debug_buttons().find(id), 0)
	var screen := get_viewport().get_visible_rect().size
	var right := _right_edge if _right_edge > 0.0 else screen.x
	var x := right - skip_margin - skip_radius - slot * (skip_radius * 2.0 + button_gap)
	return Vector2(x, buttons_top + skip_radius)


## How far button [param id]'s hold has got (0 to 1; 0 when it isn't held).
func button_progress(id: StringName) -> float:
	if _button_finger == -1 or _button_id != id:
		return 0.0
	return clampf(_button_held / maxf(_hold_time(id), 0.001), 0.0, 1.0)


## Whether the skip button shows: the controls show and there's a skip.
func is_skip_button_shown() -> bool:
	return is_button_shown(SKIP)


## The skip button's centre, in pixels.
func skip_button_center() -> Vector2:
	return button_center(SKIP)


## How far the skip button's hold has got (0 to 1).
func skip_progress() -> float:
	return button_progress(SKIP)


## The shown button under [param at] (with skip_touch_slack, but never past
## half the gap to a neighbour), or &"".
func _button_at(at: Vector2) -> StringName:
	var reach := minf(skip_radius * skip_touch_slack, skip_radius + button_gap * 0.5)
	for id in debug_buttons():
		if at.distance_to(button_center(id)) <= reach:
			return id
	return &""


func _finger_down(index: int, at: Vector2) -> void:
	for blocker in get_tree().get_nodes_in_group(&"touch_blockers"):
		if blocker.blocks_touch(at):
			return
	if _button_finger == -1:
		var id := _button_at(at)
		if id != &"":
			_button_finger = index
			_button_id = id
			_button_held = 0.0
			_button_fired = false
			if _hold_time(id) <= 0.0:
				_button_fired = true
				_fire(id)
			_overlay.queue_redraw()
			return
	if at.x < _middle_x():
		if _move_finger == -1 and at.x >= _left_edge:
			_move_finger = index
			_move_origin = at
			_move_at = at
	elif at.x < split_x():
		if _use_finger == -1:
			_use_finger = index
			_use_tap_pending = true
			_use_at = at
	elif _grab_finger == -1 and at.x <= _right_edge:
		_grab_finger = index
		_grab_tap_pending = true
		_grab_at = at
	_overlay.queue_redraw()


## Forgets every finger and clears the elf's touch input.
func _lift_all() -> void:
	_move_finger = -1
	_grab_finger = -1
	_use_finger = -1
	_button_finger = -1
	_button_id = &""
	_button_held = 0.0
	_grab_tap_pending = false
	_use_tap_pending = false
	var elf := player_elf() if is_inside_tree() else null
	if elf:
		elf.touch_move = Vector2.ZERO
		elf.touch_grab = false
		elf.touch_use = false
	if _overlay:
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	# Joystick: where the thumb landed, or resting faintly in the left half.
	var center := _move_origin
	var knob := Vector2.ZERO
	if _move_finger == -1:
		center = joystick_center()
	else:
		knob = (_move_at - _move_origin).limit_length(joystick_radius)
	_overlay.draw_circle(center, joystick_radius, Color(ring_color, ring_color.a * 0.4))
	_overlay.draw_arc(center, joystick_radius, 0.0, TAU, 64, ring_color, 4.0, true)
	_overlay.draw_circle(center + knob, joystick_radius * 0.4, knob_color)
	_draw_action("Use", is_use_held(), _use_at if is_use_held() else use_center())
	_draw_action("Grab", is_grab_held(), _grab_at if is_grab_held() else grab_center())
	for id in debug_buttons():
		_draw_button(id)


## The Grab or Use ring with its name in it: gold while held, faint at rest.
func _draw_action(label: String, held: bool, at: Vector2) -> void:
	if held:
		_overlay.draw_circle(at, action_ring_radius, Color(held_color, held_color.a * 0.4))
		_overlay.draw_arc(at, action_ring_radius, 0.0, TAU, 48, held_color, 5.0, true)
	else:
		_overlay.draw_arc(at, action_ring_radius, 0.0, TAU, 48, ring_color, 4.0, true)
	var font := _overlay.get_theme_default_font()
	var baseline := (font.get_ascent(label_font_size) - font.get_descent(label_font_size)) * 0.5
	_overlay.draw_string(font, at + Vector2(-action_ring_radius, baseline), label,
			HORIZONTAL_ALIGNMENT_CENTER, action_ring_radius * 2.0, label_font_size, knob_color)


## A debug button: a faint ring with its mark (">>", two bars, ">", "<" or a camera); while
## a hold button is held, a gold ring fills clockwise from the top.
func _draw_button(id: StringName) -> void:
	var c := button_center(id)
	var r := skip_radius
	var held := _button_finger != -1 and _button_id == id
	_overlay.draw_circle(c, r, Color(ring_color, ring_color.a * (0.8 if held else 0.4)))
	_overlay.draw_arc(c, r, 0.0, TAU, 40, ring_color, 3.0, true)
	var h := r * 0.32
	match id:
		SKIP:
			for dx: float in [-h * 0.9, h * 0.5]:
				_draw_triangle(c + Vector2(dx + h, 0.0), h, 1.0)
		PAUSE:
			if pause_menu().is_paused():
				_draw_triangle(c + Vector2(h * 0.9, 0.0), h * 1.2, 1.0)
			else:
				for side: float in [-1.0, 1.0]:
					var bar := Vector2(h * 0.6, h * 2.2)
					_overlay.draw_rect(Rect2(c + Vector2(side * h * 0.65, 0.0) - bar * 0.5, bar), knob_color)
		NEXT_MAP:
			_draw_triangle(c + Vector2(h * 0.7, 0.0), h, 1.0)
		PREVIOUS_MAP:
			_draw_triangle(c - Vector2(h * 0.7, 0.0), h, -1.0)
		CAMERA:
			# A film camera: its body, and its lens as a triangle pointing in.
			var body := Vector2(h * 2.2, h * 1.8)
			_overlay.draw_rect(Rect2(c - Vector2(body.x * 0.5 + h * 0.5, body.y * 0.5), body), knob_color)
			_overlay.draw_colored_polygon(PackedVector2Array([c + Vector2(h * 0.7, 0.0),
				c + Vector2(h * 1.8, -h * 0.9), c + Vector2(h * 1.8, h * 0.9)]), knob_color)
	if held and _hold_time(id) > 0.0:
		var end := -PI * 0.5 + TAU * button_progress(id)
		_overlay.draw_arc(c, r + 4.0, -PI * 0.5, end, 40, held_color, 6.0, true)


## A small filled triangle with its tip at [param tip], pointing right
## ([param direction] 1) or left (-1).
func _draw_triangle(tip: Vector2, h: float, direction: float) -> void:
	_overlay.draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(-h * 1.4 * direction, -h), tip + Vector2(-h * 1.4 * direction, h)]), knob_color)

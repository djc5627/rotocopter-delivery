class_name BoardTouchControls
extends TouchControls
## On-screen controls for player 1's elf on the greybox board (the Elf in
## group "players" with player_index 1), for playing the web build on a phone.
##
## Left half of the screen: a joystick that appears where the thumb lands (a
## ring of joystick_radius with a knob clamped inside it). Its vector (length
## 0 to 1, up is negative y, zero within joystick_deadzone) walks the elf
## through Elf.touch_move. Right half: any finger there holds the elf's
## action button (Elf.touch_act) until it lifts, so a tap is a press and a
## hold covers hand-overs and mailbox posts; a faint ring sits under it, gold
## while held. One finger on each half works at once. Both are set on the elf
## every physics frame (before the elves read them) and cleared when no
## finger is down or the controls hide.
##
## When it shows, the controller hiding it and the portrait prompt all come
## from TouchControls. Idle, a faint joystick and action ring mark each half.
## The fingers are read in _input without handling the events, so buttons
## underneath (the results screen's Play again) still take taps.

## Radius of the joystick's ring, in pixels: the knob at the ring is full tilt.
@export_range(10.0, 400.0, 1.0) var joystick_radius := 110.0
## Joystick tilt (0 to 1) below which the elf doesn't move.
@export_range(0.0, 0.9, 0.01) var joystick_deadzone := 0.15
## Radius of the ring under the action finger, in pixels.
@export_range(10.0, 300.0, 1.0) var action_ring_radius := 70.0
## Where the idle joystick and action ring rest, as a share of each half
## (x across the half, y down the screen).
@export var rest_ratio := Vector2(0.35, 0.7)
@export var ring_color := Color(1, 1, 1, 0.25)
@export var knob_color := Color(1, 1, 1, 0.45)
@export var held_color := Color(1, 0.82, 0.3, 0.6)

## Index of the finger on the joystick, or -1.
var _move_finger := -1
var _move_origin := Vector2.ZERO
var _move_at := Vector2.ZERO
## Index of the finger holding the action, or -1.
var _act_finger := -1
var _act_at := Vector2.ZERO
## True from an action touch until the next physics frame, so a tap that lifts
## before then still presses.
var _tap_pending := false
## Left and right edges of the touch area (inside the safe insets), in pixels.
var _left_edge := 0.0
var _right_edge := 0.0

@onready var _overlay: Control = $Overlay


func _ready() -> void:
	# Run before the elves, so a touch reaches the elf on the frame it lands.
	process_physics_priority = -10
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	super()


func _touch_controls() -> Array[Control]:
	return [_overlay]


func _layout(screen: Vector2) -> void:
	var inset := _safe_insets(screen)
	_left_edge = inset.x
	_right_edge = screen.x - inset.y
	_overlay.queue_redraw()


func _refresh() -> void:
	super()
	if not are_controls_shown():
		_lift_all()


func _input(event: InputEvent) -> void:
	super(event)
	if not are_controls_shown():
		return
	var touch := event as InputEventScreenTouch
	if touch:
		if touch.pressed:
			_finger_down(touch.index, touch.position)
		elif touch.index == _move_finger:
			_move_finger = -1
			_overlay.queue_redraw()
		elif touch.index == _act_finger:
			_act_finger = -1
			_overlay.queue_redraw()
		return
	var drag := event as InputEventScreenDrag
	if drag:
		if drag.index == _move_finger:
			_move_at = drag.position
			_overlay.queue_redraw()
		elif drag.index == _act_finger:
			_act_at = drag.position
			_overlay.queue_redraw()


func _physics_process(_delta: float) -> void:
	var elf := player_elf()
	if elf == null:
		return
	elf.touch_move = joystick_vector()
	elf.touch_act = is_act_held() or _tap_pending
	_tap_pending = false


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


## True while a finger holds the action half.
func is_act_held() -> bool:
	return _act_finger != -1


func _finger_down(index: int, at: Vector2) -> void:
	var middle := get_viewport().get_visible_rect().size.x * 0.5
	if at.x < middle:
		if _move_finger == -1 and at.x >= _left_edge:
			_move_finger = index
			_move_origin = at
			_move_at = at
	elif _act_finger == -1 and at.x <= _right_edge:
		_act_finger = index
		_tap_pending = true
		_act_at = at
	_overlay.queue_redraw()


## Forgets both fingers and clears the elf's touch input.
func _lift_all() -> void:
	_move_finger = -1
	_act_finger = -1
	_tap_pending = false
	var elf := player_elf() if is_inside_tree() else null
	if elf:
		elf.touch_move = Vector2.ZERO
		elf.touch_act = false
	if _overlay:
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	var screen := get_viewport().get_visible_rect().size
	var middle := screen.x * 0.5
	# Joystick: where the thumb landed, or resting faintly in the left half.
	var center := _move_origin
	var knob := Vector2.ZERO
	if _move_finger == -1:
		center = Vector2(lerpf(_left_edge, middle, rest_ratio.x), screen.y * rest_ratio.y)
	else:
		knob = (_move_at - _move_origin).limit_length(joystick_radius)
	_overlay.draw_circle(center, joystick_radius, Color(ring_color, ring_color.a * 0.4))
	_overlay.draw_arc(center, joystick_radius, 0.0, TAU, 64, ring_color, 4.0, true)
	_overlay.draw_circle(center + knob, joystick_radius * 0.4, knob_color)
	# Action: under the finger (gold), or resting faintly in the right half.
	if _act_finger == -1:
		var rest := Vector2(lerpf(_right_edge, middle, rest_ratio.x), screen.y * rest_ratio.y)
		_overlay.draw_arc(rest, action_ring_radius, 0.0, TAU, 48, ring_color, 4.0, true)
	else:
		_overlay.draw_circle(_act_at, action_ring_radius, Color(held_color, held_color.a * 0.4))
		_overlay.draw_arc(_act_at, action_ring_radius, 0.0, TAU, 48, held_color, 5.0, true)

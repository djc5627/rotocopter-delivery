class_name FlightButtons
extends Node
## Grab, Use and skip for the flight of a won week, where there are no elves to read them.
##
## A player's buttons are the same as on the board: their p<index>_grab and p<index>_use
## actions, and A and X on the controller PlayerJoin remembers for them. The "pause" action
## skips: Start on any controller, or Escape.
##
## Only a press that starts now counts. It listens for the presses themselves, so a button
## held since the scene before does nothing until it's let go and pressed again.
##
## On a touch device (TouchControls.is_touch_device()) a tap on the right half is Grab and on
## the left half Use, for player 1 if they're aboard, or else the first of the crew. A small
## ">>" at the top right skips. A touch on a node in the group "touch_blockers" (QualityMenu)
## is left to it.
##
## While it's in the tree the web's Graphics button is put away: it would sit on the words.

## Somebody aboard pressed Grab, or Use (their player_index).
signal grabbed(player: int)
signal used(player: int)
## Somebody asked to skip.
signal skipped
## Any player pressed Grab or Use, aboard or not. Never a tap.
signal pressed(player: int)

## Everyone who has buttons, by player_index.
const PLAYERS: Array[int] = [1, 2]

## Treat this as a touch device everywhere, even off the web.
@export var always_touch := false
## The layer the ">>" is on: over the clouds, and under the fade to the map.
@export var skip_layer := 2

@export_group("Skip button")
## Its radius, and how far it is from the top and the right of the screen (px).
@export_range(10.0, 120.0, 1.0) var skip_radius := 28.0
@export_range(0.0, 200.0, 1.0) var skip_margin := 16.0
## How much bigger than it a touch still counts: a fingertip's slack.
@export_range(1.0, 3.0, 0.05) var skip_slack := 1.4
@export var skip_back := Color("5b3a26")
@export var skip_line := Color("f6e7c3")
@export var skip_mark := Color("ffce6b")

## Whether taps count, and the ">>" shows.
var takes_taps := true:
	set(value):
		takes_taps = value
		_refresh()

## What a phone's notch and home bar take of the screen: left, right and bottom (px).
var insets := Vector3.ZERO:
	set(value):
		insets = value
		_refresh()

var _crew: Array[int] = []
var _touch := false
var _skip: Control


func _ready() -> void:
	_touch = always_touch or TouchControls.is_touch_device()
	var layer := CanvasLayer.new()
	layer.name = "SkipLayer"
	layer.layer = skip_layer
	add_child(layer)
	_skip = Control.new()
	_skip.name = "Skip"
	_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip.draw.connect(_draw_skip)
	layer.add_child(_skip)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _enter_tree() -> void:
	get_tree().call_group(&"quality_menus", &"put_away", true)


func _exit_tree() -> void:
	get_tree().call_group(&"quality_menus", &"put_away", false)


## Who's aboard (each one's player_index).
func setup(crew: Array[int]) -> void:
	_crew = crew.duplicate()


## Not _unhandled_input: nothing on the screen may keep a press from the crew.
func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch:
		_on_touch(touch)
		return
	# Never a key's repeats: is_action_pressed() leaves them out.
	if event.is_action_pressed(&"pause"):
		skipped.emit()
		return
	for player in PLAYERS:
		var grab := _is_press(event, "p%d_grab" % player, player, JOY_BUTTON_A)
		if not grab and not _is_press(event, "p%d_use" % player, player, JOY_BUTTON_X):
			continue
		pressed.emit(player)
		if player in _crew:
			(grabbed if grab else used).emit(player)


## Whether the ">>" is there to tap.
func is_skip_shown() -> bool:
	return _touch and takes_taps


## The middle of the ">>" on the screen (px).
func skip_center() -> Vector2:
	var in_from := skip_margin + skip_radius
	return Vector2(_screen().x - insets.y - in_from, in_from)


## Whether [param event] is [param player] pressing [param action], or [param button] on
## their controller.
func _is_press(event: InputEvent, action: String, player: int, button: JoyButton) -> bool:
	var joy := event as InputEventJoypadButton
	if joy:
		return joy.pressed and joy.button_index == button and joy.device >= 0 \
				and joy.device == PlayerJoin.joypad_of(player)
	return event.is_action_pressed(action)


func _on_touch(touch: InputEventScreenTouch) -> void:
	# A web page we didn't recognise as a phone's (an iPad), as TouchControls does.
	if not _touch and OS.has_feature("web"):
		_touch = true
		_refresh()
	if not is_skip_shown() or not touch.pressed:
		return
	if touch.position.distance_to(skip_center()) <= skip_radius * skip_slack:
		skipped.emit()
		return
	for blocker in get_tree().get_nodes_in_group(&"touch_blockers"):
		if blocker.blocks_touch(touch.position):
			return
	if _crew.is_empty():
		return
	var player := 1 if 1 in _crew else _crew[0]
	(used if touch.position.x < _screen().x * 0.5 else grabbed).emit(player)


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func _fit() -> void:
	insets = TouchControls.safe_insets(_screen())


func _refresh() -> void:
	if _skip == null:
		return
	_skip.visible = is_skip_shown()
	_skip.position = skip_center()
	_skip.queue_redraw()


## In the colours of the miles' bar, to show on the white clouds and the pink sky alike.
func _draw_skip() -> void:
	_skip.draw_circle(Vector2.ZERO, skip_radius, skip_line, true, -1.0, true)
	_skip.draw_circle(Vector2.ZERO, skip_radius - 3.0, skip_back, true, -1.0, true)
	var h := skip_radius * 0.36
	for tip: float in [0.1, 1.4]:
		var at := Vector2(tip * h, 0.0)
		_skip.draw_colored_polygon(PackedVector2Array([at, at + Vector2(-h * 1.3, -h),
				at + Vector2(-h * 1.3, h)]), skip_mark)

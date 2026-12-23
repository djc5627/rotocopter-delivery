class_name PauseMenu
extends CanvasLayer
## Pauses the game: the "pause" action (Start on any controller, Escape on the
## keyboard) pauses the whole tree and shows "Paused" over a dimmed screen;
## pressing it again resumes. Built in code, big and outlined so it reads from
## the couch. It keeps processing while paused (PROCESS_MODE_ALWAYS), and
## unpauses the tree if it leaves it while paused (a reload).
##
## Its sound row sets the volume (SoundVolume): while paused, left and right
## (A / D, the arrows, or any controller's d-pad or left stick) step through the
## levels, stopping at the ends. A tap or click on the row goes to the next one,
## from the last back to the first, or down one on its left arrow. Each change is heard straight away and
## remembered. The menu is in the group "touch_blockers", so a tap on the row
## doesn't also act the elf (TouchControls).

## Where the volume is saved. On the web that's in the browser.
@export var sound_path := "user://sound.cfg"
## How far a stick must be pushed sideways to step the volume.
@export_range(0.1, 1.0, 0.05) var stick_threshold := 0.5
## How far back it must come before it can step again.
@export_range(0.0, 1.0, 0.05) var stick_release := 0.3

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.55)
@export var text_color := Color(1.0, 0.97, 0.9)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
@export_range(8, 256, 1) var hint_font_size := 40
@export_range(0, 64, 1) var outline_size := 24
## The sound row's smallest size, in pixels: tall enough for a fingertip on a
## phone, and wide enough that its arrows stay put as the text changes.
@export var row_size := Vector2(480, 84)
## Size of the sound row's arrows, in pixels.
@export var arrow_size := Vector2(22, 28)
## How much of the row's left end turns it down when tapped, in pixels.
@export_range(0, 240, 1) var left_tap_width := 100

## The hint for a pause from the keyboard or a controller.
const HINT := "Start / Esc to resume"

var _dim: ColorRect
var _hint: Label
var _sound: Button
## The volume in use, one of SoundVolume.LEVELS.
var _level := SoundVolume.DEFAULT
## Which way each controller's stick is pushed (-1, 0 or 1), by device.
var _stick_sides := {}
## Where on the sound row it was last pressed, in pixels from its left end.
var _pressed_x := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	add_to_group(&"pause_menus")
	add_to_group(&"touch_blockers")
	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.color = dim_color
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.add_child(box)
	box.add_child(_label("Title", "Paused", font_size))
	_hint = _label("Hint", HINT, hint_font_size)
	box.add_child(_hint)
	_sound = _sound_row()
	box.add_child(_sound)
	_set_level(SoundVolume.load_choice(sound_path))
	_show(false)


func _exit_tree() -> void:
	if is_paused():
		get_tree().paused = false


## Not _unhandled_input, so a focused button (the results screen's) can't take
## left and right first.
func _input(event: InputEvent) -> void:
	# Always read, so a stick already held when the game pauses doesn't step.
	var side := _side_pushed(event)
	if side != 0 and is_paused():
		step_sound(side)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


## Pauses if running, resumes if paused.
func toggle() -> void:
	set_paused(not is_paused())


## Pauses ([param paused] true) or resumes the game, showing or hiding the screen.
## [param hint] says how to resume.
func set_paused(paused: bool, hint := HINT) -> void:
	_hint.text = hint
	get_tree().paused = paused
	_show(paused)


## True while this menu has the game paused.
func is_paused() -> bool:
	return _dim != null and _dim.visible


## The volume in use, one of SoundVolume.LEVELS.
func sound_level() -> StringName:
	return _level


## Turns the volume [param by] levels up (or down, if negative), stopping at the
## ends.
func step_sound(by: int) -> void:
	var ids := SoundVolume.LEVELS.keys()
	_choose_level(ids[clampi(ids.find(_level) + by, 0, ids.size() - 1)])


## True when [param point] (in the viewport's pixels) is on the sound row.
func blocks_touch(point: Vector2) -> bool:
	return is_paused() and _sound.get_global_rect().has_point(point)


func _on_sound_pressed() -> void:
	if _pressed_x < left_tap_width:
		step_sound(-1)
		return
	var ids := SoundVolume.LEVELS.keys()
	_choose_level(ids[(ids.find(_level) + 1) % ids.size()])


## The player's change: heard and remembered.
func _choose_level(id: StringName) -> void:
	if id == _level:
		return
	_set_level(id)
	SoundVolume.save_choice(sound_path, id)
	Sfx.preview(&"item_moved")


func _set_level(id: StringName) -> void:
	_level = id
	SoundVolume.apply(id)
	_sound.text = "Sound: %s" % SoundVolume.LEVELS[id].name


## -1 or 1 when [param event] is a new push left or right, else 0. A held key,
## button or stick is one push.
func _side_pushed(event: InputEvent) -> int:
	if event is InputEventKey:
		if event.is_action_pressed(&"p1_left") or event.is_action_pressed(&"p2_left"):
			return -1
		if event.is_action_pressed(&"p1_right") or event.is_action_pressed(&"p2_right"):
			return 1
		return 0
	var button := event as InputEventJoypadButton
	if button:
		if button.pressed and button.button_index == JOY_BUTTON_DPAD_LEFT:
			return -1
		if button.pressed and button.button_index == JOY_BUTTON_DPAD_RIGHT:
			return 1
		return 0
	var motion := event as InputEventJoypadMotion
	if motion == null or motion.axis != JOY_AXIS_LEFT_X:
		return 0
	var before: int = _stick_sides.get(motion.device, 0)
	var side := before
	if absf(motion.axis_value) >= stick_threshold:
		side = int(signf(motion.axis_value))
	elif absf(motion.axis_value) < stick_release:
		side = 0
	_stick_sides[motion.device] = side
	return side if side != before else 0


func _show(shown: bool) -> void:
	_dim.visible = shown


func _label(label_name: String, text: String, size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", text_color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	return label


## The sound row: a button that looks like the hint, with an arrow either side.
func _sound_row() -> Button:
	var row := Button.new()
	row.name = "Sound"
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = row_size
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_font_size_override("font_size", hint_font_size)
	row.add_theme_constant_override("outline_size", outline_size)
	row.add_theme_color_override("font_outline_color", outline_color)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		row.add_theme_color_override(state, text_color)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			_pressed_x = (event as InputEventMouseButton).position.x)
	row.pressed.connect(_on_sound_pressed)
	row.draw.connect(_draw_arrows)
	return row


## Drawn, not text: the web build's font has no arrows.
func _draw_arrows() -> void:
	var middle := _sound.size * 0.5
	# As wide as the text's outline, which the font draws at a quarter of its size.
	var edge := outline_size * 0.25
	for side: float in [-1.0, 1.0]:
		var tip := middle + Vector2(side * (middle.x - edge), 0.0)
		var back := tip.x - side * arrow_size.x
		var points := PackedVector2Array([tip, Vector2(back, tip.y - arrow_size.y * 0.5),
				Vector2(back, tip.y + arrow_size.y * 0.5)])
		for i in points.size():
			_sound.draw_circle(points[i], edge, outline_color)
			_sound.draw_line(points[i], points[(i + 1) % points.size()], outline_color, edge * 2.0)
		_sound.draw_colored_polygon(points, text_color)

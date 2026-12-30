class_name PauseMenu
extends CanvasLayer
## Pauses the game: the "pause" action (Start on any controller, Escape on the
## keyboard) pauses the whole tree and shows "Paused" over a dimmed screen;
## pressing it again resumes. Built in code, big and outlined so it reads from
## the couch. It keeps processing while paused (PROCESS_MODE_ALWAYS), and
## unpauses the tree if it leaves it while paused (a reload).
##
## It has a row for the sound volume (SoundVolume) and, if there are any tracks,
## one for the background music and one for its own volume (Music). While paused,
## up and down choose a row and left and right change it (W, A, S, D, the arrows,
## or any controller's d-pad or left stick). A volume stops at its ends; the music
## goes round. A tap or
## click on a row goes to its next choice, or the one before on its left arrow.
## Each change is heard straight away and remembered.
##
## On a board with a Run (group "runs") the last row is "Start over". Left, right or
## a tap on it, or Enter, Space or any controller's A, only asks (SURE); the same again starts a
## new run (Run.start_over()).
## Going up or down, a tap anywhere else, or closing the menu cancels.
##
## For playtests, while the board's RunDebugSkip is on, the row above that gives the run
## DEBUG_MONEY dollars at each of the same presses (Run.add_debug_money()), and shows how much
## it has now.
##
## The menu is in the group
## "touch_blockers", so a tap on a row doesn't also act the elf (TouchControls).

## The menu has just come up, or gone. While it's up, PartTicket and CopterStrip show left of
## its rows, and CameraRig its keys.
signal paused_changed(paused: bool)

## Where the volume is saved. On the web that's in the browser.
@export var sound_path := "user://sound.cfg"
## Where the music choice and its volume are saved.
@export var music_path := "user://music.cfg"
## How far a stick must be pushed to count as a press.
@export_range(0.1, 1.0, 0.05) var stick_threshold := 0.5
## How far back it must come before it can count again.
@export_range(0.0, 1.0, 0.05) var stick_release := 0.3

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.55)
@export var text_color := Color(1.0, 0.97, 0.9)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
## The title's instead while there's a debug money row, so the menu still fits a short screen.
@export_range(8, 256, 1) var debug_font_size := 52
@export_range(8, 256, 1) var hint_font_size := 40
@export_range(8, 256, 1) var credit_font_size := 22
@export_range(0, 64, 1) var outline_size := 24
## A row's smallest size, in pixels: tall enough for a fingertip on a
## phone, and wide enough that its arrows stay put as the text changes.
@export var row_size := Vector2(600, 84)
## Size of the rows' arrows, in pixels.
@export var arrow_size := Vector2(22, 28)
## How much of a row's left end goes back one when tapped, in pixels.
@export_range(0, 240, 1) var left_tap_width := 100
## How see-through a row is while another one is chosen.
@export_range(0.0, 1.0, 0.05) var other_row_alpha := 0.55

## The hint for a pause from the keyboard or a controller.
const HINT := "Start / Esc to resume"
## The Start over row, before and after its first press.
const START_OVER := "Start over"
const SURE := "Sure? Press again"
## What a press on the debug money row gives, in dollars.
const DEBUG_MONEY := 1000

var _dim: ColorRect
var _hint: Label
var _sound: Button
var _music: Button
var _music_volume: Button
## Who made the music playing.
var _credit: Label
## Gives the run money; null on a board with no Run, or no RunDebugSkip that's on.
var _debug_money: Button
## Drops the run for a new one; null on a board with no Run.
var _start_over: Button
## Whether the next press on it does so.
var _sure := false
## The rows, top to bottom, what steps each one (given -1 or 1), and which one
## left and right change.
var _rows: Array[Button] = []
var _steps: Array[Callable] = []
var _row := 0
## The volume in use, one of SoundVolume.LEVELS.
var _level := SoundVolume.DEFAULT
var _push: MenuPush
## Where on a row it was last pressed, in pixels from its left end.
var _pressed_x := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_push = MenuPush.new(stick_threshold, stick_release)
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
	var has_debug := _run() != null and RunDebugSkip.is_on(get_tree())
	box.add_child(_label("Title", "Paused", debug_font_size if has_debug else font_size))
	_hint = _label("Hint", HINT, hint_font_size)
	box.add_child(_hint)
	_sound = _add_row(box, "Sound", step_sound, _next_level)
	_set_level(SoundVolume.load_choice(sound_path))
	if Music.choices().size() > 1:
		_music = _add_row(box, "Music", step_music, step_music.bind(1))
		_music_volume = _add_row(box, "MusicVolume", step_music_volume, _next_music_level)
		_credit = _label("Credit", "", credit_font_size)
		box.add_child(_credit)
		# Always there: the menu can't be opened while it plays.
		var flight_credit := Music.interlude_credit()
		if flight_credit != "":
			box.add_child(_label("FlightCredit", "Copter flight: " + flight_credit, credit_font_size))
		_set_music_level(Music.load_level(music_path))
		_set_track(Music.load_choice(music_path))
	if _run():
		if has_debug:
			_debug_money = _add_row(box, "DebugMoney", _press_debug_money.unbind(1), _press_debug_money)
		_start_over = _add_row(box, "StartOver", _press_start_over.unbind(1), _press_start_over)
		_set_sure(false)
	_choose_row(0)
	_show(false)


func _exit_tree() -> void:
	if is_paused():
		get_tree().paused = false


## Not _unhandled_input, so a focused button (the results screen's) can't take
## the arrows first.
func _input(event: InputEvent) -> void:
	if _sure and _is_tap_elsewhere(event):
		_set_sure(false)
	# The other rows have nothing to press.
	if is_paused() and _rows[_row] in [_debug_money, _start_over] and MenuPush.is_accept(event):
		get_viewport().set_input_as_handled()
		_steps[_row].call(1)
		return
	# Always read, so a stick already held when the game pauses doesn't count.
	var push := _push.read(event)
	if push == Vector2i.ZERO or not is_paused():
		return
	# First: starting over takes this menu out of the tree.
	get_viewport().set_input_as_handled()
	if push.y != 0:
		# Even at the last row, so a stick rolled right, down, right isn't two presses.
		_set_sure(false)
		_choose_row(clampi(_row + push.y, 0, _rows.size() - 1))
	else:
		_steps[_row].call(push.x)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and not event.is_echo():
		toggle()
		get_viewport().set_input_as_handled()


## The menu of the board in [param tree], or null.
static func find(tree: SceneTree) -> PauseMenu:
	return tree.get_first_node_in_group(&"pause_menus") as PauseMenu


## The middle of the space left of the rows of [param menu] (null: of a menu as made), clear
## of a phone's notch, in [param viewport]'s pixels.
static func beside_rows(menu: PauseMenu, viewport: Viewport) -> Vector2:
	var screen := viewport.get_visible_rect().size
	var rows := menu.row_size.x if menu else 600.0
	var notch := TouchControls.safe_insets(screen).x
	return Vector2((notch + (screen.x - rows) * 0.5) * 0.5, screen.y * 0.5)


## Pauses if running, resumes if paused.
func toggle() -> void:
	set_paused(not is_paused())


## Pauses ([param paused] true) or resumes the game, showing or hiding the screen.
## [param hint] says how to resume.
func set_paused(paused: bool, hint := HINT) -> void:
	_hint.text = hint
	get_tree().paused = paused
	_set_sure(false)
	_show_debug_money()
	_choose_row(0)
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


## Goes [param by] choices along the music (OFF and every track), round the ends.
func step_music(by: int) -> void:
	var ids := Music.choices()
	var id := ids[posmod(ids.find(Music.current()) + by, ids.size())]
	_set_track(id)
	Music.save_choice(music_path, id)


## Turns the music [param by] levels up (or down, if negative), stopping at the
## ends.
func step_music_volume(by: int) -> void:
	var ids := Music.LEVELS.keys()
	_choose_music_level(ids[clampi(ids.find(Music.level()) + by, 0, ids.size() - 1)])


## True when [param point] (in the viewport's pixels) is on a row.
func blocks_touch(point: Vector2) -> bool:
	return is_paused() and _rows.any(func(row: Button) -> bool: return row.get_global_rect().has_point(point))


## The board's Run, or null.
func _run() -> Run:
	return get_tree().get_first_node_in_group(&"runs") as Run


func _press_debug_money() -> void:
	var run := _run()
	if run:
		run.add_debug_money(DEBUG_MONEY)
	_show_debug_money()


func _show_debug_money() -> void:
	if not _debug_money:
		return
	var run := _run()
	var today := run.day_score() if run and not run.is_recorded() else 0
	_debug_money.text = "Debug: +$%d (now $%d)" % [DEBUG_MONEY, RunState.run_total + today]


## The first press asks, the second starts a new run.
func _press_start_over() -> void:
	if not _sure:
		_set_sure(true)
		return
	var run := _run()
	set_paused(false)
	if run:
		run.start_over()


func _set_sure(sure: bool) -> void:
	_sure = sure
	if _start_over:
		_start_over.text = SURE if sure else START_OVER


## True when [param event] is a click or a finger going down off the Start over row.
func _is_tap_elsewhere(event: InputEvent) -> bool:
	var click := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	if not (click and click.pressed) and not (touch and touch.pressed):
		return false
	return not _start_over.get_global_rect().has_point(click.position if click else touch.position)


## Makes row [param index] the one left and right change.
func _choose_row(index: int) -> void:
	_row = index
	for i in _rows.size():
		_rows[i].modulate.a = 1.0 if i == index else other_row_alpha


func _next_level() -> void:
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


func _next_music_level() -> void:
	var ids := Music.LEVELS.keys()
	_choose_music_level(ids[(ids.find(Music.level()) + 1) % ids.size()])


## The player's change: remembered, and heard on the music itself.
func _choose_music_level(id: StringName) -> void:
	if id == Music.level():
		return
	_set_music_level(id)
	Music.save_level(music_path, id)


func _set_music_level(id: StringName) -> void:
	Music.set_level(id)
	_music_volume.text = "Music volume: %s" % Music.LEVELS[id].name


func _set_track(id: StringName) -> void:
	Music.play(id)
	_music.text = "Music: %s" % Music.title(id)
	_credit.text = Music.credit(id)


func _show(shown: bool) -> void:
	if _dim.visible == shown:
		return
	_dim.visible = shown
	paused_changed.emit(shown)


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


## Adds a row to [param box]: a button that looks like the hint, with an arrow
## either side. [param step] takes -1 for its left arrow; a tap anywhere else
## calls [param next].
func _add_row(box: Control, row_name: String, step: Callable, next: Callable) -> Button:
	var row := Button.new()
	row.name = row_name
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = row_size
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_font_size_override("font_size", hint_font_size)
	row.add_theme_constant_override("outline_size", outline_size)
	row.add_theme_color_override("font_outline_color", outline_color)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		row.add_theme_color_override(state, text_color)
	# Room for the arrows, however long a track's name is.
	var style := StyleBoxEmpty.new()
	style.content_margin_left = arrow_size.x * 2.0 + outline_size
	style.content_margin_right = style.content_margin_left
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		row.add_theme_stylebox_override(state, style)
	row.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			_pressed_x = (event as InputEventMouseButton).position.x)
	row.pressed.connect(func() -> void:
		_choose_row(_rows.find(row))
		if _pressed_x < left_tap_width:
			step.call(-1)
		else:
			next.call())
	row.draw.connect(_draw_arrows.bind(row))
	_rows.append(row)
	_steps.append(step)
	box.add_child(row)
	return row


## Drawn, not text: the web build's font has no arrows.
func _draw_arrows(row: Button) -> void:
	var middle := row.size * 0.5
	# As wide as the text's outline, which the font draws at a quarter of its size.
	var edge := outline_size * 0.25
	for side: float in [-1.0, 1.0]:
		var tip := middle + Vector2(side * (middle.x - edge), 0.0)
		var back := tip.x - side * arrow_size.x
		var points := PackedVector2Array([tip, Vector2(back, tip.y - arrow_size.y * 0.5),
				Vector2(back, tip.y + arrow_size.y * 0.5)])
		for i in points.size():
			row.draw_circle(points[i], edge, outline_color)
			row.draw_line(points[i], points[(i + 1) % points.size()], outline_color, edge * 2.0)
		row.draw_colored_polygon(points, text_color)

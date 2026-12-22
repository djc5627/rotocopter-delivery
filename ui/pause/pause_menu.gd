class_name PauseMenu
extends CanvasLayer
## Pauses the game: the "pause" action (Start on any controller, Escape on the
## keyboard) pauses the whole tree and shows "Paused" over a dimmed screen;
## pressing it again resumes. Built in code, big and outlined so it reads from
## the couch. It keeps processing while paused (PROCESS_MODE_ALWAYS), and
## unpauses the tree if it leaves it while paused (a reload).

@export_group("Look")
@export var dim_color := Color(0.05, 0.04, 0.08, 0.55)
@export var text_color := Color(1.0, 0.97, 0.9)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(8, 256, 1) var font_size := 120
@export_range(8, 256, 1) var hint_font_size := 40
@export_range(0, 64, 1) var outline_size := 24

## The hint for a pause from the keyboard or a controller.
const HINT := "Start / Esc to resume"

var _dim: ColorRect
var _hint: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	add_to_group(&"pause_menus")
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
	_show(false)


func _exit_tree() -> void:
	if is_paused():
		get_tree().paused = false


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

class_name QualityMenu
extends CanvasLayer
## The web build's graphics menu: a small button in the bottom-left corner (the
## top-left on a phone, set by TouchControls, clear of the thumbs) that opens the presets (GraphicsQuality) and an FPS counter. Picking a preset
## applies it straight away and remembers it. The game carries on while it's
## open, so it can be left open to watch the FPS while playing.
##
## Autoloaded, so it outlives the board's reload between days. Off the web it
## does nothing: no button, no settings changed, no saved choice read.
## Its controls never take the keyboard's or a controller's focus. It's in the
## group "touch_blockers", so a touch on it doesn't also steer the elf
## (TouchControls).

## Use it off the web too (for trying it out, and for tests).
@export var show_everywhere := false
## The preset until the player picks one.
@export var default_preset := &"medium"
## Where the choice is saved. On the web that's in the browser.
@export var save_path := "user://graphics_quality.cfg"

@export_group("Look")
## Gap from the screen's corner, in pixels.
@export_range(0.0, 100.0, 1.0) var margin := 12.0
## The smallest a button is, in pixels: big enough for a fingertip.
@export var button_size := Vector2(96, 40)
@export_range(8, 64, 1) var font_size := 18
## Colour of the chosen preset's name.
@export var chosen_color := Color(1.0, 0.82, 0.3)
## Seconds between updates of the FPS counter.
@export_range(0.1, 5.0, 0.1) var fps_interval := 0.5

## The preset in use.
var preset := &""

var _corner: VBoxContainer
var _panel: PanelContainer
var _fps: Label
var _toggle: Button
var _choices := {}
var _fps_wait := 0.0
var _at_top := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = show_everywhere or OS.has_feature("web")
	set_process(false)
	if not visible:
		return
	add_to_group(&"touch_blockers")
	add_to_group(&"quality_menus")
	_build()
	_set_preset(GraphicsQuality.load_choice(save_path, default_preset))
	get_viewport().size_changed.connect(_place)
	_place()


func _process(delta: float) -> void:
	_fps_wait -= delta
	if _fps_wait <= 0.0:
		_fps_wait = fps_interval
		_fps.text = "%d FPS" % roundi(Engine.get_frames_per_second())


## Switches to preset [param id] and remembers it.
func choose(id: StringName) -> void:
	_set_preset(id)
	GraphicsQuality.save_choice(save_path, id)


## Moves the button to the top-left corner, opening downwards, or back to the
## bottom-left, opening upwards.
func set_at_top(at_top: bool) -> void:
	_at_top = at_top
	if _corner:
		_place()


## Hides the button and closes the menu (the flight's), or brings the button back.
func put_away(away: bool) -> void:
	set_open(false)
	visible = not away


func is_open() -> bool:
	return _panel != null and _panel.visible


func set_open(open: bool) -> void:
	_panel.visible = open
	_fps_wait = 0.0
	set_process(open)


## True when [param point] (in the viewport's pixels) is on the button or the
## open panel.
func blocks_touch(point: Vector2) -> bool:
	return visible and (_toggle.get_global_rect().has_point(point)
			or (is_open() and _panel.get_global_rect().has_point(point)))


func _set_preset(id: StringName) -> void:
	preset = id
	GraphicsQuality.apply(id, get_tree().root)
	for other: StringName in _choices:
		(_choices[other] as Button).set_pressed_no_signal(other == id)


func _build() -> void:
	_corner = VBoxContainer.new()
	_corner.name = "Corner"
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_corner)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.visible = false
	_corner.add_child(_panel)
	var rows := VBoxContainer.new()
	_panel.add_child(rows)
	_fps = Label.new()
	_fps.name = "Fps"
	_fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fps.add_theme_font_size_override("font_size", font_size)
	rows.add_child(_fps)
	var group := ButtonGroup.new()
	for id: StringName in GraphicsQuality.PRESETS:
		var choice := _button(GraphicsQuality.PRESETS[id].name)
		choice.toggle_mode = true
		choice.button_group = group
		for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
			choice.add_theme_color_override(state, chosen_color)
		choice.pressed.connect(choose.bind(id))
		rows.add_child(choice)
		_choices[id] = choice

	_toggle = _button("Graphics")
	_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_toggle.pressed.connect(func() -> void: set_open(not is_open()))
	_corner.add_child(_toggle)


func _button(text: String) -> Button:
	var button := Button.new()
	button.name = text
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = button_size
	button.add_theme_font_size_override("font_size", font_size)
	return button


## Keeps the corner clear of a phone's notch and home bar.
func _place() -> void:
	var inset := TouchControls.safe_insets(get_viewport().get_visible_rect().size)
	_corner.move_child(_toggle, 0 if _at_top else 1)
	_corner.set_anchors_preset(Control.PRESET_TOP_LEFT if _at_top else Control.PRESET_BOTTOM_LEFT)
	_corner.grow_vertical = Control.GROW_DIRECTION_END if _at_top else Control.GROW_DIRECTION_BEGIN
	_corner.offset_left = margin + inset.x
	_corner.offset_right = _corner.offset_left
	_corner.offset_top = margin if _at_top else -margin - inset.z
	_corner.offset_bottom = _corner.offset_top

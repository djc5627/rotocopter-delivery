class_name CopterCard
extends VBoxContainer
## The run's copter on the results screen (DayResults): a big picture of it, with each part
## as good as it is, and under that the part won today, if there was one: "Hold to lob!
## Throw a box anywhere." How it flies is the flight's to tell.
##
## Built in code. The picture is the board's own copter scene in a SubViewport with a
## world to itself.

const COPTER := preload("res://entities/copter/copter.tscn")

## Width and height of the picture, in pixels.
@export var picture_size := Vector2i(420, 390)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(0, 64, 1) var outline_size := 14

@export_group("The part won today")
## The colours of its title and of what it does, and their sizes.
@export var title_color := CopterBook.GOLD
@export var line_color := Color(1.0, 0.97, 0.9)
@export_range(8, 128, 1) var title_font_size := 52
@export_range(8, 128, 1) var line_font_size := 40

@export_group("Picture")
## How far the camera looks down, and how far the copter is turned (degrees).
@export_range(0.0, 90.0, 1.0) var pitch := 32.0
@export_range(-180.0, 180.0, 1.0) var turn := -14.0
## How much of the world the picture is tall, in m, and the height its middle looks at.
@export_range(0.5, 10.0, 0.05) var view_height := 3.8
@export_range(0.0, 3.0, 0.05) var look_height := 1.34

var _copter: Copter


## Shows the copter with the parts in [param levels] (RunState.parts), and names
## [param won], the version won today (null for none).
func show_copter(levels: Dictionary[StringName, int], won: PartVersion = null) -> void:
	_clear()
	var frame := SubViewportContainer.new()
	frame.name = "Picture"
	frame.custom_minimum_size = picture_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_picture(levels))
	add_child(frame)
	if won:
		add_child(_label("Title", won.title + "!", title_font_size, title_color))
		add_child(_label("Line", won.line + ".", line_font_size, line_color))


## What it says of the part won today, or "" for none (for tests).
func won_text() -> String:
	var words := PackedStringArray()
	for label: Label in find_children("*", "Label", true, false):
		words.append(label.text)
	return " ".join(words)


## The copter in the picture, or null (for tests).
func copter() -> Copter:
	return _copter


func _clear() -> void:
	_copter = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _label(label_name: String, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = label_name
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	return label


func _picture(levels: Dictionary[StringName, int]) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = picture_size
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	_copter = COPTER.instantiate() as Copter
	_copter.follows_run = false
	_copter.rotation_degrees.y = turn
	_copter.show_parts(levels, RunState.versions)
	viewport.add_child(_copter)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = view_height
	camera.basis = Basis.from_euler(Vector3(-deg_to_rad(pitch), 0.0, 0.0))
	camera.position = Vector3.UP * look_height + camera.basis.z * 10.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = ItemPicture.ambient_color
	environment.ambient_light_energy = ItemPicture.ambient_energy
	camera.environment = environment
	camera.current = true
	viewport.add_child(camera)

	var sun := DirectionalLight3D.new()
	sun.basis = Basis.from_euler(Vector3(deg_to_rad(-55.0), deg_to_rad(-35.0), 0.0))
	viewport.add_child(sun)
	return viewport

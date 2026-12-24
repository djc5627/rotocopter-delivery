class_name CopterCard
extends VBoxContainer
## How the run's copter is coming along, on the results screen (DayResults). Between
## days it's a small row of the four parts, the missing ones faded (show_row()). At the
## end of the week it's a big picture of the copter itself, with cut-outs for what's
## missing, and how it would fly (show_picture()).
##
## Built in code. The picture is the board's own copter scene in a SubViewport with a
## world to itself.

const COPTER := preload("res://entities/copter/copter.tscn")
## The points (RunState.copter_points()) each verdict starts at, best first.
const VERDICTS := {
	8: "It flies like a dream!",
	5: "It flies. Mostly.",
	2: "It hops.",
	0: "It's a lovely bench.",
}

## Width and height of the picture, in pixels.
@export var picture_size := Vector2i(560, 420)
## Width and height of a part in the row, in pixels.
@export_range(16, 256, 1) var row_part_size := 88
## Pixels between the row's parts.
@export_range(0, 100, 1) var row_gap := 20
@export_range(8, 128, 1) var verdict_font_size := 56
@export var verdict_color := Color(1.0, 0.85, 0.3)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(0, 64, 1) var outline_size := 14
## What a missing part in the row is drawn in.
@export var missing_color := Color(0.5, 0.47, 0.6, 0.45)
## What a scrap part in the row is drawn in.
@export var scrap_color := Color(0.75, 0.65, 0.55)

@export_group("Picture")
## How far the camera looks down, and how far the copter is turned (degrees).
@export_range(0.0, 90.0, 1.0) var pitch := 32.0
@export_range(-180.0, 180.0, 1.0) var turn := -14.0
## How much of the world the picture is tall, in m, and the height its middle looks at.
@export_range(0.5, 10.0, 0.05) var view_height := 2.6
@export_range(0.0, 3.0, 0.05) var look_height := 0.72

var _verdict := ""
var _copter: Copter


## How a copter worth [param points] would fly.
static func verdict(points: int) -> String:
	for from: int in VERDICTS:
		if points >= from:
			return VERDICTS[from]
	return VERDICTS[0]


## Shows the four parts in a row: each as good as it is in [param levels]
## (RunState.parts).
func show_row(levels: Dictionary[StringName, int]) -> void:
	_clear()
	var row := HBoxContainer.new()
	row.name = "Row"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", row_gap)
	add_child(row)
	for part in CopterBook.book().parts:
		var picture := TextureRect.new()
		picture.name = String(part.id)
		picture.texture = ItemPicture.sticker_for(part.model)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2.ONE * row_part_size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match levels.get(part.id, RunState.PART_NONE):
			RunState.PART_NONE:
				picture.modulate = missing_color
			RunState.PART_SCRAP:
				picture.modulate = scrap_color
		row.add_child(picture)


## Shows the copter with the parts in [param levels], and the verdict on its
## [param points].
func show_picture(levels: Dictionary[StringName, int], points: int) -> void:
	_clear()
	var frame := SubViewportContainer.new()
	frame.name = "Picture"
	frame.custom_minimum_size = picture_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_picture(levels))
	add_child(frame)
	_verdict = verdict(points)
	var label := Label.new()
	label.name = "Verdict"
	label.text = _verdict
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", verdict_font_size)
	label.add_theme_color_override("font_color", verdict_color)
	label.add_theme_color_override("font_outline_color", outline_color)
	label.add_theme_constant_override("outline_size", outline_size)
	add_child(label)


## The verdict it's showing, or "" (for tests).
func verdict_text() -> String:
	return _verdict


## The parts in the row that aren't missing (for tests).
func row_parts() -> Array[StringName]:
	var there: Array[StringName] = []
	var row := get_node_or_null("Row")
	if row:
		for picture: TextureRect in row.get_children():
			if picture.modulate != missing_color:
				there.append(StringName(picture.name))
	return there


## The copter in the picture, or null (for tests).
func copter() -> Copter:
	return _copter


func _clear() -> void:
	_verdict = ""
	_copter = null
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _picture(levels: Dictionary[StringName, int]) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = picture_size
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	_copter = COPTER.instantiate() as Copter
	# Not the one on the board.
	_copter.ready.connect(_copter.remove_from_group.bind(Copter.GROUP))
	_copter.rotation_degrees.y = turn
	_copter.show_parts(levels)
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

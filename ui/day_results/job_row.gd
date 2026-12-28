class_name JobRow
extends HBoxContainer
## The day's side jobs on the results: each one's picture (SideJobs.picture()) with its star
## on the corner. A job that was won is in colour with a gold star; one that wasn't is a
## dark shape with a hollow one, so you can see there was something to find. It never
## catches mouse or touch input.

## Width and height of a picture, and of the star on it, in pixels.
@export_range(16.0, 512.0, 1.0) var picture_size := 150.0
@export_range(8.0, 256.0, 1.0) var star_size := 62.0
@export var outline_color := Color(0.15, 0.12, 0.18)
## What a missed job's picture is filled with.
@export var missed_color := Color(0.5, 0.45, 0.62)

## Draws a picture as one flat shape, soft at its edge.
const SHAPE_CODE := "shader_type canvas_item;
uniform vec4 fill : source_color;
void fragment() { COLOR = vec4(fill.rgb, texture(TEXTURE, UV).a); }"

var _jobs: Array[StringName] = []
var _won: Array[StringName] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 26)


## Shows [param jobs], those in [param won] as won.
func show_jobs(jobs: Array[StringName], won: Array[StringName]) -> void:
	_jobs = jobs
	_won = won
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for id in jobs:
		add_child(_make_job(id, id in won))


## How many jobs it shows, and how many of them as won.
func count() -> int:
	return _jobs.size()


func won_count() -> int:
	return _won.size()


func _make_job(id: StringName, is_won: bool) -> Control:
	var cell := Control.new()
	cell.name = "Job_%s" % id
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.custom_minimum_size = Vector2(picture_size + star_size * 0.3, picture_size)
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.size = Vector2.ONE * picture_size
	picture.texture = ItemPicture.sticker_for(SideJobs.picture(id))
	if not is_won:
		var shape := Shader.new()
		shape.code = SHAPE_CODE
		var material := ShaderMaterial.new()
		material.shader = shape
		material.set_shader_parameter(&"fill", missed_color)
		picture.material = material
	cell.add_child(picture)
	var star := StarRow.new()
	star.name = "Star"
	star.star_size = star_size
	star.outline_color = outline_color
	star.show_stars(1 if is_won else 0)
	star.position = Vector2(picture_size - star_size * 0.75, picture_size - star_size * 0.95)
	star.size = Vector2.ONE * star_size
	cell.add_child(star)
	return cell

class_name PackageIcon
extends Control
## A little drawn parcel (brown box, red string), for the HUD.

@export var box_color := Color(0.85, 0.68, 0.45)
@export var string_color := Color(0.72, 0.25, 0.25)
@export var outline_color := Color(0.15, 0.12, 0.18)
@export_range(0.0, 10.0, 0.5) var outline_width := 4.0


func _draw() -> void:
	var pad := outline_width
	var box := Rect2(Vector2(pad, pad), size - Vector2(pad, pad) * 2.0)
	draw_rect(box.grow(outline_width * 0.5), outline_color)
	draw_rect(box, box_color)
	var band := box.size.x * 0.14
	draw_rect(Rect2(box.position.x + (box.size.x - band) * 0.5, box.position.y, band, box.size.y), string_color)
	draw_rect(Rect2(box.position.x, box.position.y + (box.size.y - band) * 0.5, box.size.x, band), string_color)

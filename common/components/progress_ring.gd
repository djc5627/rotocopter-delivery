class_name ProgressRing
extends Node3D
## A progress ring over a character's head: a dim full ring, filled clockwise
## (seen from above) by bright segments as progress goes from 0 to 1. The elf
## shows one over a customer while it holds its button to hand a package over;
## the CustomerSpawner shows one per waiting customer for their patience.
##
## top_level, so its owner can place it over whoever it's for. Built in code;
## hidden until set_progress() is above 0. set_color() recolours the fill.

## Ring radius, in m.
@export_range(0.1, 2.0, 0.05) var radius := 0.45
## Height above the customer's feet.
@export_range(0.0, 5.0, 0.05) var height := 2.3
## How many segments make up the full ring.
@export_range(4, 64) var segments := 24
@export var fill_color := Color(1.0, 0.95, 0.4)
@export var back_color := Color(0.15, 0.13, 0.2, 0.6)

var _progress := 0.0
var _segments: Array[MeshInstance3D] = []
var _fill_material: StandardMaterial3D


func _ready() -> void:
	top_level = true
	visible = false
	var back := MeshInstance3D.new()
	back.name = "Back"
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.8
	torus.outer_radius = radius * 1.1
	torus.rings = 32
	torus.ring_segments = 6
	back.mesh = torus
	back.material_override = _material(back_color)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(back)

	_fill_material = _material(fill_color)
	var length := TAU * radius / segments
	for i in segments:
		var segment := MeshInstance3D.new()
		segment.name = "Segment%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(length * 0.85, 0.06, radius * 0.3)
		segment.mesh = box
		segment.material_override = _fill_material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Starts at the far side (-Z) and goes clockwise seen from above.
		var angle := -TAU * (i + 0.5) / segments
		var at := Vector3(-sin(angle), 0.02, -cos(angle)) * Vector3(radius * 0.95, 1.0, radius * 0.95)
		segment.transform = Transform3D(Basis(Vector3.UP, angle), at)
		segment.visible = false
		add_child(segment)
		_segments.append(segment)


## Shows the ring at [param progress] (0 to 1) over [param character]'s head,
## or hides it at 0.
func set_progress(progress: float, character: Node3D = null) -> void:
	_progress = clampf(progress, 0.0, 1.0)
	visible = _progress > 0.0 and is_instance_valid(character)
	if not visible:
		return
	global_transform = Transform3D(Basis.IDENTITY, character.global_position + Vector3.UP * height)
	var lit := ceili(_progress * _segments.size())
	for i in _segments.size():
		_segments[i].visible = i < lit


## The progress last shown (0 to 1).
func get_progress() -> float:
	return _progress


## Sets the colour of the fill segments.
func set_color(color: Color) -> void:
	fill_color = color
	if _fill_material:
		_fill_material.albedo_color = color
		_fill_material.transparency = (BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0
				else BaseMaterial3D.TRANSPARENCY_DISABLED)


## The colour of the fill segments.
func get_color() -> Color:
	return fill_color


## How many fill segments are showing.
func lit_segments() -> int:
	var count := 0
	for segment in _segments:
		if segment.visible:
			count += 1
	return count


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

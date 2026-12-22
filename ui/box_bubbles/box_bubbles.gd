class_name BoxBubbles
extends CanvasLayer
## Speech bubbles over boxes, showing what's in them.
##
## Each frame it finds the elves (group "players") and shows one bubble over
## the box or package each one holds, and one over the box its Grab is for
## (Elf.target_marker_target(), what the cone is over: a waiting press's box,
## else what Grab would take, else what it would put its load in), or over the
## open box on a PackingTable that Grab is for. So walking up to a box shows
## what's in it and walking away hides it. Two elves at one box share its
## bubble.
##
## A bubble holds one picture per item (ItemPicture) side by side, at most
## max_pictures: an open box's items, or a sealed package's one. A loose item,
## an empty box and a plain package have no bubble.
##
## The tail's tip floats over the box: marker_clearance above the elf's cone
## over a box on the ground, a counter or a table (point_over()). Over one in
## an elf's arms it's held_box_height above the box, or level with hat_height
## over the elf if that's higher on screen, so it covers neither the box nor
## the hat whichever way the elf faces. Drawn like
## CustomerIcons' bubbles (flat, Node2Ds, under the HUD, after the camera has
## moved) but smaller and without the pulse. Sizes are in the base window's
## pixels (the canvas_items stretch scales them).

## Height of the bubble's round part, in pixels. With one picture it's a circle.
@export_range(8.0, 256.0, 1.0) var bubble_size := 28.0
## Sideways distance between neighbouring pictures, in pixels.
@export_range(4.0, 256.0, 1.0) var picture_spacing := 21.0
## Width and height of each picture (which has some margin of its own), in pixels.
@export_range(4.0, 256.0, 1.0) var picture_size := 26.0
## The most pictures one bubble shows.
@export_range(1, 20) var max_pictures := 3
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 6.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 10.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
@export var fill_color := Color(1.0, 1.0, 1.0)
@export var border_color := Color(0.12, 0.1, 0.14, 0.75)
## How far the tail's tip is above the middle of the elf's target marker, in
## m: over half the cone's height and its bob.
@export_range(0.0, 2.0, 0.05) var marker_clearance := 0.25
## The least the tail's tip is above the middle of a carried box, in m.
@export_range(0.0, 3.0, 0.05) var held_box_height := 0.45
## The least it's above the feet of the elf carrying it, in m (the hat's top
## is at 1.8).
@export_range(0.0, 4.0, 0.05) var hat_height := 1.9

## Bubbles by their box's instance id.
var _bubbles := {}


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var shown := {}
	var elves: Array[Elf] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and not elf.is_queued_for_deletion():
			elves.append(elf)
	for elf in elves:
		var held := elf.carried_package()
		if is_instance_valid(held):
			_show(held, [held.global_position + Vector3.UP * held_box_height,
					elf.global_position + Vector3.UP * hat_height], camera, shown)
	for elf in elves:
		var target := elf.target_marker_target()
		var box := box_at(target)
		if box:
			_show(box, [point_over(target, elf)], camera, shown)
	for id: int in _bubbles.keys():
		if not shown.has(id):
			var old := _bubbles[id] as Bubble
			_bubbles.erase(id)
			old.queue_free()


## The bubble showing over [param box], or null if it has none.
func bubble_for(box: Package) -> Bubble:
	if not is_instance_valid(box):
		return null
	var bubble := _bubbles.get(box.get_instance_id()) as Bubble
	return bubble if bubble and bubble.visible else null


## Every bubble showing now.
func bubbles() -> Array[Bubble]:
	var found: Array[Bubble] = []
	for bubble: Bubble in _bubbles.values():
		if bubble.visible:
			found.append(bubble)
	return found


## The box a bubble goes over when Grab is for [param target]: a Package
## itself, or the open box on a PackingTable. Null for anything else.
static func box_at(target: Node3D) -> Package:
	if target is PackingTable:
		var on_table := (target as PackingTable).current()
		return on_table if on_table and on_table.is_open_box() else null
	return target as Package


## The pictures for what's in [param box], one per item, at most max_pictures.
func pictures_for(box: Package) -> Array[Texture2D]:
	var pictures: Array[Texture2D] = []
	var inside := box.count if box.is_open_box() else int(box.is_sealed() and box.item != null)
	for i in mini(inside, max_pictures):
		pictures.append(ItemPicture.texture_for(box.item.model))
	return pictures


## Where (in the world) the tail's tip goes for [param elf]'s [param target]. For
## a box on a table it's over the table, as the markers are.
func point_over(target: Node3D, elf: Elf) -> Vector3:
	var table := elf.reach().table_of(target as Package)
	if table:
		target = table
	var marker := elf.target_marker_table_height if target is PackingTable \
			else elf.target_marker_package_height
	return target.global_position + Vector3.UP * (marker + marker_clearance)


## Puts [param box]'s bubble with its tip at the first of [param points] (in the
## world), raised on screen to the highest of them, and notes it in
## [param shown], unless it has one this frame or there's nothing to show.
func _show(box: Package, points: Array[Vector3], camera: Camera3D, shown: Dictionary) -> void:
	var id := box.get_instance_id()
	if shown.has(id) or box.is_queued_for_deletion():
		return
	var pictures := pictures_for(box)
	if pictures.is_empty():
		return
	shown[id] = true
	var bubble := _bubbles.get(id) as Bubble
	if bubble == null:
		bubble = Bubble.new()
		bubble.name = "Bubble"
		bubble.overlay = self
		_bubbles[id] = bubble
		add_child(bubble)
	bubble.visible = camera != null and not points.any(camera.is_position_behind)
	if not bubble.visible:
		return
	bubble.pictures = pictures
	var tip := camera.unproject_position(points[0])
	for point in points:
		tip.y = minf(tip.y, camera.unproject_position(point).y)
	bubble.position = tip
	# Picks up new contents, and colours and sizes tuned in the inspector.
	bubble.queue_redraw()


## One bubble, drawn from its overlay's colours and sizes. Its origin
## (position) is the tail's tip; the round part sits above it.
class Bubble:
	extends Node2D

	var overlay: BoxBubbles
	## The pictures drawn, left to right.
	var pictures: Array[Texture2D] = []

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	## The round part with its border, in the overlay's (screen) space.
	func rect() -> Rect2:
		var body := _body().grow(overlay.border_width)
		return Rect2(position + body.position, body.size)

	func _draw() -> void:
		var body := _body()
		var border := overlay.border_width
		if border > 0.0:
			_draw_part(body.grow(border), overlay.tail_length + border * 0.5,
					overlay.tail_width * 0.5 + border, overlay.border_color)
		_draw_part(body, overlay.tail_length, overlay.tail_width * 0.5, overlay.fill_color)
		var middle := body.get_center()
		var side := overlay.picture_size
		for i in pictures.size():
			var at := middle + Vector2.RIGHT * (i - (pictures.size() - 1) * 0.5) * overlay.picture_spacing
			draw_texture_rect(pictures[i], Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	## The round part without its border, from the tip.
	func _body() -> Rect2:
		var width := overlay.bubble_size + maxi(pictures.size() - 1, 0) * overlay.picture_spacing
		var bottom := overlay.tail_length + overlay.border_width * 1.5
		return Rect2(-width * 0.5, -bottom - overlay.bubble_size, width, overlay.bubble_size)

	## A pill filling [param pill], and a tail [param length] long under it.
	func _draw_part(pill: Rect2, length: float, half_width: float, color: Color) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.set_corner_radius_all(ceili(pill.size.y * 0.5))
		style.corner_detail = 12
		draw_style_box(style, pill)
		var radius := pill.size.y * 0.5
		draw_colored_polygon(CustomerIcons.Bubble._tail(pill.get_center(), radius, length, half_width), color)

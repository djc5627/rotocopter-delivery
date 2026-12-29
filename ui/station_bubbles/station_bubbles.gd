class_name StationBubbles
extends CanvasLayer
## Bubbles over the things that take a while (the net, the saw), to see from across
## the board how far they are.
##
## Each frame it shows one over every node in group "stations" whose station_mood() isn't
## HIDDEN. Such a node has:
## - station_item() -> DeliveryItem: what it gets, for the sticker (ItemPicture);
## - station_count() -> int and station_size() -> int: how many it has and can have, shown
##   as a row of pips, filled from the left;
## - station_progress() -> float: 0 to 1, how near the next one is, or how much is left of
##   the time it keeps once it's FULL;
## - station_mood() -> Mood;
## - station_at() -> Vector3: where the bubble's tip goes, in the world.
##
## The bubble is white with a ring round it that fills for the next one. FULL, the ring
## drains instead, slower towards the end (DrainCurve). On ALARM the bubble is red and shakes. STOPPED, it's grey with no ring.
## Drawn like CustomerIcons' bubbles: flat Node2Ds, under the HUD, after the camera has
## moved, as big as if they stood in the world. Sizes are in pixels for a round part
## bubble_size wide.

enum Mood { HIDDEN, WORKING, FULL, ALARM, STOPPED }

## Diameter of the round part in the world, in metres.
@export_range(0.1, 5.0, 0.01) var world_size := 1.0
@export_range(8.0, 256.0, 1.0) var bubble_size := 40.0
@export_range(0.0, 100.0, 1.0) var tail_length := 8.0
@export_range(0.0, 100.0, 1.0) var tail_width := 13.0
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
## Width of the ring, inside the border.
@export_range(0.5, 20.0, 0.5) var ring_width := 5.0
## Share of the round part inside the ring the sticker fills.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.92
## Diameter of a pip, and from one's middle to the next.
@export_range(1.0, 40.0, 0.5) var pip_size := 9.0
@export_range(1.0, 40.0, 0.5) var pip_spacing := 11.0

@export_group("Colours")
@export var fill_color := Color(1.0, 1.0, 1.0)
@export var alarm_color := Color(0.95, 0.3, 0.25)
@export var stopped_color := Color(0.62, 0.62, 0.65)
@export var border_color := Color(0.12, 0.1, 0.14, 0.75)
## The ring's empty part, while it fills, and while it drains.
@export var ring_back_color := Color(0.8, 0.8, 0.82)
@export var ring_color := Color(0.25, 0.62, 0.95)
@export var full_ring_color := Color(1.0, 0.62, 0.15)
@export var alarm_ring_color := Color(1.0, 0.95, 0.85)
@export var pip_color := Color(0.3, 0.75, 0.3)
@export var pip_empty_color := Color(0.93, 0.93, 0.9)
@export var pip_line_color := Color(0.16, 0.13, 0.18)

@export_group("Shake")
## How far an ALARM bubble shakes to each side, and how often a second.
@export_range(0.0, 20.0, 0.5) var shake_distance := 3.0
@export_range(0.0, 30.0, 0.5) var shake_rate := 9.0
@export_group("")

## Bubbles by their station's instance id.
var _bubbles: Dictionary[int, Bubble] = {}
var _time := 0.0


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	var shown := {}
	for station in get_tree().get_nodes_in_group(&"stations"):
		if camera == null or station.is_queued_for_deletion():
			continue
		var mood: Mood = station.call(&"station_mood")
		var at: Vector3 = station.call(&"station_at")
		if mood == Mood.HIDDEN or camera.is_position_behind(at):
			continue
		var id := station.get_instance_id()
		shown[id] = true
		if not _bubbles.has(id):
			var made := Bubble.new()
			made.name = "Bubble"
			made.overlay = self
			add_child(made)
			_bubbles[id] = made
		_place(_bubbles[id], station, mood, at, camera)
	for id: int in _bubbles.keys():
		if not shown.has(id):
			_bubbles[id].queue_free()
			_bubbles.erase(id)


## The bubble over [param station], or null if it has none.
func bubble_for(station: Node) -> Bubble:
	return _bubbles.get(station.get_instance_id())


func _place(bubble: Bubble, station: Node, mood: Mood, at: Vector3, camera: Camera3D) -> void:
	var item: DeliveryItem = station.call(&"station_item")
	bubble.mood = mood
	bubble.texture = ItemPicture.sticker_for(item.model) if item else null
	bubble.count = station.call(&"station_count")
	bubble.most = station.call(&"station_size")
	bubble.progress = clampf(station.call(&"station_progress"), 0.0, 1.0)
	var metre := camera.unproject_position(at + camera.global_basis.x.normalized()) - camera.unproject_position(at)
	var size := metre.length() * world_size / bubble_size
	bubble.scale = Vector2.ONE * size
	bubble.position = camera.unproject_position(at)
	if mood == Mood.ALARM:
		bubble.position.x += sin(_time * TAU * shake_rate) * shake_distance * size
	# Picks up its numbers, and colours and sizes tuned in the inspector.
	bubble.queue_redraw()


## One bubble. Its origin (position) is the tail's tip.
class Bubble:
	extends Node2D

	var overlay: StationBubbles
	var texture: Texture2D
	var mood := Mood.WORKING
	## How many pips are filled, and how many there are.
	var count := 0
	var most := 0
	var progress := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## The colour it's filled with.
	func fill() -> Color:
		match mood:
			Mood.ALARM:
				return overlay.alarm_color
			Mood.STOPPED:
				return overlay.stopped_color
		return overlay.fill_color

	func has_ring() -> bool:
		return mood != Mood.STOPPED

	func is_draining() -> bool:
		return mood == Mood.FULL or mood == Mood.ALARM

	## How much of the ring is drawn, 0 to 1.
	func ring_share() -> float:
		return DrainCurve.shown(progress) if is_draining() else progress

	func _draw() -> void:
		var radius := overlay.bubble_size * 0.5
		var border := overlay.border_width
		var middle := Vector2.UP * (radius + overlay.tail_length + border * 1.5)
		var half_tail := overlay.tail_width * 0.5
		draw_circle(middle, radius + border, overlay.border_color, true, -1.0, true)
		draw_colored_polygon(CustomerIcons.Bubble._tail(middle, radius, overlay.tail_length + border * 1.5,
				half_tail + border), overlay.border_color)
		draw_colored_polygon(CustomerIcons.Bubble._tail(middle, radius, overlay.tail_length, half_tail), fill())
		draw_circle(middle, radius, fill(), true, -1.0, true)
		if has_ring():
			_draw_ring(middle, radius - overlay.ring_width * 0.5)
		if texture:
			var side := (overlay.bubble_size - overlay.ring_width * 2.0) * overlay.picture_share
			draw_texture_rect(texture, Rect2(middle - Vector2(0.5, 0.56) * side, Vector2.ONE * side), false,
					Color(1, 1, 1, 0.65) if mood == Mood.STOPPED else Color.WHITE)
		for i in most:
			var at := middle + Vector2((i - (most - 1) * 0.5) * overlay.pip_spacing, radius - overlay.pip_size * 0.35)
			draw_circle(at, overlay.pip_size * 0.5 + 1.5, overlay.pip_line_color, true, -1.0, true)
			draw_circle(at, overlay.pip_size * 0.5, overlay.pip_color if i < count else overlay.pip_empty_color,
					true, -1.0, true)

	## From the top, clockwise.
	func _draw_ring(middle: Vector2, radius: float) -> void:
		var color := overlay.ring_color
		if mood == Mood.FULL:
			color = overlay.full_ring_color
		elif mood == Mood.ALARM:
			color = overlay.alarm_ring_color
		draw_arc(middle, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.25) if mood == Mood.ALARM else overlay.ring_back_color,
				overlay.ring_width, true)
		if progress > 0.0:
			# Draining, it empties clockwise and slower towards the end, as the customers' rings do.
			var length := TAU * ring_share()
			var from := -PI * 0.5 + (TAU - length if is_draining() else 0.0)
			draw_arc(middle, radius, from, from + length, 48, color, overlay.ring_width, true)

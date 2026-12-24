class_name CustomerIcons
extends CanvasLayer
## Speech bubbles over waiting customers, saying what each one wants.
##
## Each frame it finds the characters (group "characters") whose
## Character.shows_wanted_icon() is true and keeps one bubble for each: a
## round bubble in their wanted_item's colour, with a soft dark border and a
## small tail pointing down at the customer, and the item's sticker inside
## (ItemPicture). A customer who takes any package has a plain one in fill_color
## with a package's sticker. As a customer's wait runs down (Character.stay_share) the
## colour drains out of the bubble from the top, leaving it pale and grey, with the
## sticker as clear as ever. One who never leaves keeps a full bubble. The part
## customer (Character.offer) has a gold edge with a thin dark line round it instead of the
## border, and a smaller gold bubble at its side with the part's sticker: on the right,
## or on the left where that would be off the screen. The tail's
## tip stands head_gap straight up on screen from the top of the
## customer's head (Character.head_top() through the current Camera3D), and
## the bubble pulses gently about that tip (pulse_amount, pulse_period, each
## customer in its own phase), so the tip never leaves the head. When the customer
## shakes their head at a package (Character.shake_head) it swings side to side
## about the tip with them (shake_share). It hides
## while the head is behind the camera, and goes once the customer is served,
## gives up or is freed.
##
## Flat 2D UI, so it casts no shadow and reads the same anywhere on screen.
## Each bubble is a Node2D drawing itself (not a Control): Controls are
## snapped to whole pixels (gui/common/snap_controls_to_pixels), which made
## the pulse and the bubble's place step a pixel at a time. It runs after the
## CameraRig (process_priority), so bubbles use this frame's camera.
## Each is as big as if it stood in the world at the customer's head: its round
## part is world_size metres wide, so it shrinks as the camera zooms out. The
## other sizes are in pixels for a round part bubble_size wide, and scale with
## it. The bubbles never catch mouse or touch input.

## Diameter of the bubble's round part in the world, in metres.
@export_range(0.1, 5.0, 0.01) var world_size := 1.3
## The diameter the sizes below are drawn for, in pixels: it sets their
## proportions, not how big the bubble is.
@export_range(8.0, 256.0, 1.0) var bubble_size := 46.0
## Gap between the tail's tip and the top of the head, in pixels.
@export_range(0.0, 100.0, 0.5) var head_gap := 3.0
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 8.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 14.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
## The bubble of a customer who takes any package. The others' are in their
## item's colour.
@export var fill_color := Color(1.0, 1.0, 1.0)
## What the drained part of a bubble fades to, and how far it goes from the
## bubble's own colour (0 to 1).
@export var drained_color := Color(0.7, 0.7, 0.72)
@export_range(0.0, 1.0, 0.01) var drained_amount := 0.8
## A soft dark border, so the bubble shows on any ground.
@export var border_color := Color(0.12, 0.1, 0.14, 0.75)
## Share of the round part's inner diameter the sticker fills.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.86
## How much the bubble grows and shrinks (share of its size).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.05
## Seconds per pulse.
@export_range(0.1, 10.0, 0.05) var pulse_period := 1.4
## How far it swings with a head shake, as a share of how far the customer turns.
@export_range(0.0, 2.0, 0.05) var shake_share := 0.8

@export_group("Copter part")
## The part customer's edge and the bubble with their part.
@export var offer_color := CopterBook.GOLD
## Width of the gold edge, and of the dark line round it and round the part's bubble,
## in pixels.
@export_range(0.0, 20.0, 0.5) var offer_edge_width := 4.0
@export_range(0.0, 20.0, 0.5) var offer_line_width := 1.5
@export var offer_line_color := Color(0.12, 0.1, 0.14)
## Diameter of the part's bubble, as a share of the big one's.
@export_range(0.1, 1.5, 0.01) var offer_share := 0.74
## How far the part's bubble reaches over the big one's edge, in pixels, and how much
## higher its middle is.
@export_range(0.0, 50.0, 0.5) var offer_overlap := 5.0
@export_range(-50.0, 50.0, 0.5) var offer_rise := 6.0
## Share of its diameter the part's sticker fills.
@export_range(0.1, 1.5, 0.01) var offer_picture_share := 0.88
@export_group("")

## Bubbles by their customer's instance id.
var _bubbles := {}
## Seconds since this overlay started, for the pulse.
var _time := 0.0


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20


func _ready() -> void:
	# Deferred, so the layout has set what its customers order.
	_preload_stickers.call_deferred()


## Has the sticker of every item on this board, every recipe and every copter part drawn
## as it loads, not when a customer first wants it.
func _preload_stickers() -> void:
	if not is_inside_tree():
		return
	var items: Array[DeliveryItem] = []
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		if node is CustomerSpawner:
			items.append_array((node as CustomerSpawner).items)
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		if node is ItemBin:
			items.append((node as ItemBin).item)
	items.append_array(RecipeBook.book().recipes)
	ItemPicture.preload_stickers(items)
	for part in CopterBook.book().parts:
		ItemPicture.sticker_for(part.model)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	var shown := {}
	for node in get_tree().get_nodes_in_group(&"characters"):
		var customer := node as Character
		if customer == null or customer.is_queued_for_deletion() or not customer.shows_wanted_icon():
			continue
		var id := customer.get_instance_id()
		shown[id] = true
		var bubble := _bubbles.get(id) as Bubble
		if bubble == null:
			bubble = _make_bubble(customer)
			_bubbles[id] = bubble
		_place(bubble, customer, camera)
	for id: int in _bubbles.keys():
		if not shown.has(id):
			var old := _bubbles[id] as Bubble
			_bubbles.erase(id)
			if is_instance_valid(old):
				old.queue_free()


## The bubble over [param customer], or null if it has none.
func bubble_for(customer: Character) -> Bubble:
	if not is_instance_valid(customer):
		return null
	var bubble := _bubbles.get(customer.get_instance_id()) as Bubble
	return bubble if is_instance_valid(bubble) and not bubble.is_queued_for_deletion() else null


## Every bubble shown now.
func bubbles() -> Array[Bubble]:
	var found: Array[Bubble] = []
	for bubble: Bubble in _bubbles.values():
		if is_instance_valid(bubble) and not bubble.is_queued_for_deletion():
			found.append(bubble)
	return found


## Where the tail's tip goes for a head at [param head] on screen, for a bubble
## at [param size] (size_at()).
func tip_for(head: Vector2, size: float) -> Vector2:
	return head + Vector2.UP * head_gap * size


## How many times its pixel sizes a bubble at [param point] in the world is drawn,
## to be world_size across as [param camera] sees it.
func size_at(point: Vector3, camera: Camera3D) -> float:
	var metre := camera.unproject_position(point + camera.global_basis.x.normalized()) \
			- camera.unproject_position(point)
	return metre.length() * world_size / bubble_size


## The bubble's scale at [param time] seconds for a pulse phase [param phase]
## (in turns): a smooth sine.
func pulse_scale(time: float, phase: float) -> float:
	return 1.0 + pulse_amount * sin(TAU * (time / pulse_period + phase))


func _make_bubble(customer: Character) -> Bubble:
	var bubble := Bubble.new()
	bubble.name = "Bubble"
	bubble.overlay = self
	# Each customer its own phase (not random, so seeded rolls stay put).
	bubble.phase = fmod(float(absi(hash(customer.get_instance_id()))) * 0.618034, 1.0)
	add_child(bubble)
	return bubble


func _place(bubble: Bubble, customer: Character, camera: Camera3D) -> void:
	var head := customer.head_top()
	if camera == null or camera.is_position_behind(head):
		bubble.visible = false
		return
	bubble.visible = true
	var item := customer.wanted_item
	bubble.texture = ItemPicture.sticker_for(item.model if item else null)
	bubble.fill = item.color if item else fill_color
	bubble.share = customer.stay_share
	bubble.offer = ItemPicture.sticker_for(customer.offer.model) if customer.offer else null
	var size := size_at(head, camera)
	bubble.scale = Vector2.ONE * size
	bubble.position = tip_for(camera.unproject_position(head), size)
	bubble.pick_side(get_viewport().get_visible_rect())
	bubble.pulse = pulse_scale(_time, bubble.phase)
	bubble.rotation = customer.head_shake_turn() * shake_share
	# Picks up the pulse, and colours and sizes tuned in the inspector.
	bubble.queue_redraw()


## One speech bubble, drawn from its overlay's colours and sizes. Its origin
## (position) is the tail's tip; the round part sits above it, and the whole
## bubble is drawn scaled by pulse about the tip, on top of its scale (size_at()).
class Bubble:
	extends Node2D

	const CIRCLE_POINTS := 64

	var overlay: CustomerIcons
	## The item's sticker, drawn centred in the round part.
	var texture: Texture2D
	## The colour of the round part and its tail (set each frame by the overlay).
	var fill := Color.WHITE
	## The sticker of the part this customer offers, or null for an ordinary bubble.
	var offer: Texture2D
	## Which side the part's bubble is on: 1 right, -1 left.
	var offer_side := 1
	## Where in its pulse this bubble is (turns), so they don't pulse together.
	var phase := 0.0
	## The scale to draw at (set each frame by the overlay).
	var pulse := 1.0
	## How much of it still has its colour, from the bottom up (set each frame by the
	## overlay).
	var share := 1.0
	## The scale the last _draw used, and the share of colour it drew.
	var drawn_scale := 0.0
	var drawn_share := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		if overlay == null:
			return
		drawn_scale = pulse
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pulse)
		var radius := overlay.bubble_size * 0.5
		var border := overlay.border_width
		var centre := _centre()
		if edge_width() > 0.0:
			var outside := overlay.offer_line_color if offer else overlay.border_color
			draw_circle(centre, radius + edge_width(), outside, true, -1.0, true)
			draw_colored_polygon(_outer_tail(), outside)
		if offer:
			var gold := overlay.offer_edge_width
			draw_circle(centre, radius + gold, overlay.offer_color, true, -1.0, true)
			draw_colored_polygon(_edge_tail(gold), overlay.offer_color)
		var tail := _tail(centre, radius, overlay.tail_length, overlay.tail_width * 0.5)
		drawn_share = clampf(share, 0.0, 1.0)
		var base := fill
		if drawn_share < 1.0:
			base = fill.lerp(overlay.drained_color, overlay.drained_amount)
		draw_circle(centre, radius, base, true, -1.0, true)
		draw_colored_polygon(tail, base)
		if drawn_share > 0.0 and drawn_share < 1.0:
			_draw_left(centre, radius, tail)
		if texture:
			var inner := maxf(overlay.bubble_size - border * 2.0, 1.0) * overlay.picture_share
			draw_texture_rect(texture, Rect2(centre - Vector2.ONE * inner * 0.5, Vector2.ONE * inner), false)
		if offer:
			_draw_offer()
		draw_set_transform(Vector2.ZERO)

	## The part's bubble, over the big one's edge.
	func _draw_offer() -> void:
		var middle := _offer_centre(offer_side)
		var radius := _offer_radius()
		draw_circle(middle, radius, overlay.offer_line_color, true, -1.0, true)
		draw_circle(middle, radius - overlay.offer_line_width, overlay.offer_color, true, -1.0, true)
		var side := radius * 2.0 * overlay.offer_picture_share
		draw_texture_rect(offer, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	## Draws what's left of the colour over the drained bubble: everything below a
	## level that goes from the top of the round part (a share of 1) to its bottom. The
	## tail keeps its colour until nothing's left.
	func _draw_left(centre: Vector2, radius: float, tail: PackedVector2Array) -> void:
		var top := centre.y - radius
		var level := lerpf(centre.y + radius, top, drawn_share)
		var below := PackedVector2Array([Vector2(-radius * 2.0, level), Vector2(radius * 2.0, level),
				Vector2(radius * 2.0, 1.0), Vector2(-radius * 2.0, 1.0)])
		var circle := PackedVector2Array()
		for i in CIRCLE_POINTS:
			circle.append(centre + Vector2.from_angle(TAU * i / CIRCLE_POINTS) * radius)
		for whole: PackedVector2Array in [circle, tail]:
			for part in Geometry2D.intersect_polygons(whole, below):
				# A sliver has nothing to see, and can't be split into triangles.
				if _area(part) > 0.05:
					draw_colored_polygon(part, fill)

	## The area inside [param points].
	static func _area(points: PackedVector2Array) -> float:
		var twice := 0.0
		for i in points.size():
			twice += points[i].cross(points[(i + 1) % points.size()])
		return absf(twice) * 0.5

	## How wide the edge round the bubble is, unscaled: its border, or the gold and its
	## dark line.
	func edge_width() -> float:
		if offer:
			return overlay.offer_edge_width + overlay.offer_line_width
		return overlay.border_width

	## Puts the part's bubble on the right, or on the left if it only fits in
	## [param screen] there. Worked out at the pulse's biggest, so it doesn't jump
	## to and fro.
	func pick_side(screen: Rect2) -> void:
		var out := absf(_offer_centre(1).x) + _offer_radius()
		out *= scale.x * (1.0 + overlay.pulse_amount)
		offer_side = -1 if position.x + out > screen.end.x and position.x - out >= screen.position.x else 1

	## The part's bubble with its dark line, in the overlay's space, upright. Empty with
	## no part.
	func offer_rect() -> Rect2:
		if offer == null:
			return Rect2()
		var middle := position + _offer_centre(offer_side) * drawn_scale * scale
		return Rect2(middle, Vector2.ZERO).grow(_offer_radius() * drawn_scale * scale.x)

	## From the part's bubble's middle to the outside of its dark line, unscaled.
	func _offer_radius() -> float:
		return overlay.bubble_size * 0.5 * overlay.offer_share + overlay.offer_line_width

	## The part's bubble's middle on side [param side], unscaled, from the tip.
	func _offer_centre(side: int) -> Vector2:
		var apart := overlay.bubble_size * 0.5 + edge_width() + _offer_radius() - overlay.offer_overlap
		return _centre() + Vector2(side * apart, -overlay.offer_rise)

	## Where the tip of the drawn tail is, in the overlay's (screen) space.
	func tail_tip() -> Vector2:
		var tail := _outer_tail()
		return position + tail[2] * drawn_scale * scale

	## Where the drawn round part's centre is, in the overlay's space.
	func centre() -> Vector2:
		return position + _centre() * drawn_scale * scale

	## The round part's centre, unscaled, from the tip.
	func _centre() -> Vector2:
		return Vector2.UP * (overlay.bubble_size * 0.5 + overlay.tail_length + edge_width() * 1.5)

	## The outermost tail: the edge's if there is one, else the fill's.
	func _outer_tail() -> PackedVector2Array:
		return _edge_tail(edge_width())

	## The tail with an edge [param width] wide round it.
	func _edge_tail(width: float) -> PackedVector2Array:
		return _tail(_centre(), overlay.bubble_size * 0.5, overlay.tail_length + width * 1.5,
				overlay.tail_width * 0.5 + width)

	## A triangle from inside the round part's bottom down to a point
	## [param length] below it, [param half_width] either side at the top.
	static func _tail(centre: Vector2, radius: float, length: float, half_width: float) -> PackedVector2Array:
		var top := centre.y + radius * 0.6
		return PackedVector2Array([
			Vector2(centre.x - half_width, top),
			Vector2(centre.x + half_width, top),
			Vector2(centre.x, centre.y + radius + length),
		])

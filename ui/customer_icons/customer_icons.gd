class_name CustomerIcons
extends CanvasLayer
## Speech bubbles over waiting customers, saying what each one wants.
##
## Each frame it finds the characters (group "characters") whose
## Character.shows_wanted_icon() is true and keeps one bubble for each: a
## round bubble in their wanted_item's colour, with a soft dark border and a
## small tail pointing down at the customer, and the item's sticker inside
## (ItemPicture). A customer who takes any package has a plain one in fill_color
## with a package's sticker. The part
## customer (Character.offer) has a gold edge with a thin dark line round it instead of the
## border, and a smaller gold bubble at its side with the part's sticker: on the right,
## or on the left where that would be off the screen. A customer whose patience can run out
## (Character.has_patience) has a ring round all of that, on a dark track: it empties
## clockwise from the top as their time goes, in PatienceColors' colours, and in the last
## quarter the whole bubble shakes about the tail's tip. The tail's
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

@export_group("Patience")
## Width of the ring round the bubble of a customer whose patience can run out, and of the
## dark line round it, in pixels.
@export_range(0.0, 20.0, 0.5) var ring_width := 5.0
@export_range(0.0, 20.0, 0.5) var ring_line_width := 1.5
## The emptied part of the ring, and the line.
@export var ring_track_color := Color(0.12, 0.1, 0.14)
## How far the bubble shakes to each side in the last quarter, in degrees, and how many
## times a second.
@export_range(0.0, 45.0, 0.5) var cross_shake_degrees := 4.0
@export_range(0.0, 30.0, 0.5) var cross_shake_rate := 8.0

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
	items.append(load("res://data/items/surprise.tres") as DeliveryItem)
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


## How far the bubble of somebody about to leave is turned at [param time] seconds, in
## radians, for a phase [param phase] (in turns).
func cross_shake(time: float, phase: float) -> float:
	return deg_to_rad(cross_shake_degrees) * sin(TAU * (time * cross_shake_rate + phase))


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
	bubble.offer = ItemPicture.sticker_for(customer.offer.model) if customer.offer else null
	bubble.has_ring = customer.has_patience
	bubble.share = customer.patience_share
	var size := size_at(head, camera)
	bubble.scale = Vector2.ONE * size
	bubble.position = tip_for(camera.unproject_position(head), size)
	bubble.pick_side(get_viewport().get_visible_rect())
	bubble.pulse = pulse_scale(_time, bubble.phase)
	bubble.rotation = customer.head_shake_turn() * shake_share
	if bubble.has_ring and PatienceColors.is_cross(bubble.share):
		bubble.rotation += cross_shake(_time, bubble.phase)
	# Picks up the pulse, and colours and sizes tuned in the inspector.
	bubble.queue_redraw()


## One speech bubble, drawn from its overlay's colours and sizes. Its origin
## (position) is the tail's tip; the round part sits above it, and the whole
## bubble is drawn scaled by pulse about the tip, on top of its scale (size_at()).
class Bubble:
	extends Node2D

	var overlay: CustomerIcons
	## The item's sticker, drawn centred in the round part.
	var texture: Texture2D
	## The colour of the round part and its tail (set each frame by the overlay).
	var fill := Color.WHITE
	## The sticker of the part this customer offers, or null for an ordinary bubble.
	var offer: Texture2D
	## Which side the part's bubble is on: 1 right, -1 left.
	var offer_side := 1
	## Whether it has the ring, and how much of that is left, 1 to 0 (set each frame by the
	## overlay).
	var has_ring := false
	var share := 1.0
	## Where in its pulse this bubble is (turns), so they don't pulse together.
	var phase := 0.0
	## The scale to draw at (set each frame by the overlay).
	var pulse := 1.0
	## The scale the last _draw used.
	var drawn_scale := 0.0

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func _draw() -> void:
		if overlay == null:
			return
		drawn_scale = pulse
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pulse)
		var radius := overlay.bubble_size * 0.5
		var centre := _centre()
		# The bubble from the outside in: how far each colour reaches past the round part.
		var layers: Dictionary[float, Color] = {}
		if inner_edge_width() > 0.0:
			layers[inner_edge_width()] = overlay.offer_line_color if offer else overlay.border_color
		if offer:
			layers[overlay.offer_edge_width] = overlay.offer_color
		layers[0.0] = fill
		if has_ring:
			# The whole tail first, so the ring goes on unbroken over its root.
			for width: float in layers:
				draw_colored_polygon(_edge_tail(width), layers[width])
			_draw_ring(centre)
		for width: float in layers:
			draw_circle(centre, radius + width, layers[width], true, -1.0, true)
			if not has_ring:
				draw_colored_polygon(_edge_tail(width), layers[width])
		if texture:
			var inner := maxf(overlay.bubble_size - overlay.border_width * 2.0, 1.0) * overlay.picture_share
			draw_texture_rect(texture, Rect2(centre - Vector2.ONE * inner * 0.5, Vector2.ONE * inner), false)
		if offer:
			_draw_offer()
		draw_set_transform(Vector2.ZERO)

	## The ring on its dark track, whose middle the rest of the bubble covers.
	func _draw_ring(centre: Vector2) -> void:
		draw_circle(centre, overlay.bubble_size * 0.5 + edge_width(), overlay.ring_track_color, true, -1.0, true)
		var arc := ring_arc()
		if arc.y - arc.x > 0.001:
			draw_arc(centre, ring_radius(), arc.x, arc.y, 64, ring_color(), overlay.ring_width, true)

	## Where the part of the ring that's left starts and ends, in radians clockwise from the
	## right: it ends at the top, and starts further round the more is gone.
	func ring_arc() -> Vector2:
		var top := -PI * 0.5
		return Vector2(top + TAU * (1.0 - clampf(share, 0.0, 1.0)), top + TAU)

	## The colour of what's left of the ring.
	func ring_color() -> Color:
		return PatienceColors.color_for(share)

	## From the bubble's centre to the middle of the ring's width, unscaled.
	func ring_radius() -> float:
		return overlay.bubble_size * 0.5 + inner_edge_width() + overlay.ring_width * 0.5

	## The part's bubble, over the big one's edge.
	func _draw_offer() -> void:
		var middle := _offer_centre(offer_side)
		var radius := _offer_radius()
		draw_circle(middle, radius, overlay.offer_line_color, true, -1.0, true)
		draw_circle(middle, radius - overlay.offer_line_width, overlay.offer_color, true, -1.0, true)
		var side := radius * 2.0 * overlay.offer_picture_share
		draw_texture_rect(offer, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	## How wide the edge round the bubble is, unscaled, with the ring and its line if it has
	## them.
	func edge_width() -> float:
		return inner_edge_width() + _ring_edge_width()

	## How much of the edge the ring and its line are, unscaled.
	func _ring_edge_width() -> float:
		return overlay.ring_width + overlay.ring_line_width if has_ring else 0.0

	## How wide the edge inside the ring is, unscaled: the border, or the gold and its dark
	## line.
	func inner_edge_width() -> float:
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
		return Vector2.UP * (overlay.bubble_size * 0.5 + overlay.tail_length + _ring_edge_width()
				+ inner_edge_width() * 1.5)

	## The outermost tail: the edge's if there is one, else the fill's.
	func _outer_tail() -> PackedVector2Array:
		return _edge_tail(inner_edge_width())

	## The tail with an edge [param width] wide round it. It hangs from the ring if there
	## is one, and is no bigger for it.
	func _edge_tail(width: float) -> PackedVector2Array:
		return _tail(_centre(), overlay.bubble_size * 0.5 + _ring_edge_width(), overlay.tail_length + width * 1.5,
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

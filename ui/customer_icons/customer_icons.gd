class_name CustomerIcons
extends CanvasLayer
## Speech bubbles over waiting customers, saying what each one wants: one for each home.
##
## Each frame it finds the characters (group "characters") whose
## Character.shows_wanted_icon() is true and keeps one bubble for each Household of them; one
## with no household has a bubble of their own. For one person it's round, and each more
## makes it part_spacing wider. Every order has its own part, in the order the people stand:
## filled with their wanted_item's colour, with the item's sticker on it (ItemPicture) and a
## dark line between it and the next. A customer who takes any package has a part in
## fill_color with a package's sticker. A recipe of two or more ingredients has them on a
## small paper tag on top of its part. Tags side by side that wouldn't quite have room are a
## little smaller. Where that would be too small to read, every other one stands higher
## instead, on a stem.
##
## A household whose patience can run out (Character.has_patience) has a ring round all of
## that, on a dark track: it empties clockwise from the top middle as their time goes, slower
## towards the end (DrainCurve), in PatienceColors' colours, and in the last quarter the whole bubble shakes about the tail's
## tip. The part customer (Character.offer) has a small gold bubble beside theirs with the
## part's sticker: on the right, or on the left where that would be off the screen.
##
## The one tail points down at the middle of those still waiting: its tip stands head_gap
## straight up on screen from there, at the height of the highest head (Character.head_top()
## through the current Camera3D). The bubble pulses gently about that tip (pulse_amount,
## pulse_period, each in its own phase), so the tip never leaves it. When one of them is
## served their part goes, and the bubble closes up and slides to its new middle over
## slide_time. When one shakes their head at a package (Character.shake_head) it swings side
## to side about the tip with them (shake_share). It hides while the heads are behind the
## camera, and goes once nobody there wants a package any more.
##
## Flat 2D UI, so it casts no shadow and reads the same anywhere on screen.
## Each bubble is a Node2D drawing itself (not a Control): Controls are
## snapped to whole pixels (gui/common/snap_controls_to_pixels), which made
## the pulse and the bubble's place step a pixel at a time. It runs after the
## CameraRig (process_priority), so bubbles use this frame's camera.
## Each is as big as if it stood in the world at the customers' heads: for one person its
## round part is world_size metres wide, so it shrinks as the camera zooms out. The
## other sizes are in pixels for a round part bubble_size wide, and scale with
## it. The bubbles never catch mouse or touch input.

## Diameter of the round part of a bubble for one in the world, in metres: how high every
## bubble is.
@export_range(0.1, 5.0, 0.01) var world_size := 1.15
## How much wider each order past the first makes it, in metres: as far apart as the people
## stand (Home.customer_spacing), so each part is over its person.
@export_range(0.1, 5.0, 0.01) var part_spacing := 1.1
## The diameter the sizes below are drawn for, in pixels: it sets their
## proportions, not how big the bubble is.
@export_range(8.0, 256.0, 1.0) var bubble_size := 46.0
## Gap between the tail's tip and the top of the head, in pixels.
@export_range(0.0, 100.0, 0.5) var head_gap := 3.0
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 8.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 19.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
## Width of the line between two orders, in pixels.
@export_range(0.0, 20.0, 0.5) var divider_width := 2.5
## The part of a customer who takes any package. The others' are in their
## item's colour.
@export var fill_color := Color(1.0, 1.0, 1.0)
## The border, the tail, the lines and the emptied part of the ring: dark, so the bubble
## shows on any ground.
@export var border_color := Color(0.12, 0.1, 0.14)
## Share of the bubble's inner height a sticker fills.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.86
## How much the bubble grows and shrinks (share of its size).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.05
## Seconds per pulse.
@export_range(0.1, 10.0, 0.05) var pulse_period := 1.4
## How far it swings with a head shake, as a share of how far the customer turns.
@export_range(0.0, 2.0, 0.05) var shake_share := 0.8
## Seconds the bubble takes to close up and slide to its new middle when one of them is
## served.
@export_range(0.0, 2.0, 0.01) var slide_time := 0.2

@export_group("Patience")
## Width of the ring round the bubble of a customer whose patience can run out, and of the
## dark line round it, in pixels.
@export_range(0.0, 20.0, 0.5) var ring_width := 5.0
@export_range(0.0, 20.0, 0.5) var ring_line_width := 1.5
## How far the bubble shakes to each side in the last quarter, in degrees, and how many
## times a second.
@export_range(0.0, 45.0, 0.5) var cross_shake_degrees := 4.0
@export_range(0.0, 30.0, 0.5) var cross_shake_rate := 8.0

@export_group("Ingredients")
## Size of each ingredient's picture on a recipe's tag, and the paper and the dark line round
## them, in pixels.
@export_range(1.0, 100.0, 0.5) var tag_picture_size := 20.0
@export_range(0.0, 20.0, 0.5) var tag_padding := 2.0
@export_range(0.0, 20.0, 0.5) var tag_line_width := 2.0
@export_range(0.0, 50.0, 1.0) var tag_corner_radius := 7.0
@export var tag_color := Color(1.0, 0.97, 0.9)
## How far the tag reaches down over the bubble's edge, in pixels.
@export_range(0.0, 50.0, 0.5) var tag_overlap := 3.0
## Gap between two tags side by side that are made smaller to fit, in pixels.
@export_range(0.0, 20.0, 0.5) var tag_gap := 2.0
## The smallest they're made. Past that, every other tag stands higher.
@export_range(0.1, 1.0, 0.01) var tag_smallest := 0.85
## Width of a higher tag's stem, in pixels.
@export_range(0.0, 20.0, 0.5) var tag_stem_width := 5.0

@export_group("Copter part")
## The bubble with the part customer's part, and the width of the dark line round it, in
## pixels.
@export var offer_color := CopterBook.GOLD
@export_range(0.0, 20.0, 0.5) var offer_line_width := 1.5
## Diameter of the part's bubble, as a share of the big one's height.
@export_range(0.1, 1.5, 0.01) var offer_share := 0.74
## How far the part's bubble reaches over the big one's edge, in pixels, and how much
## higher its middle is.
@export_range(0.0, 50.0, 0.5) var offer_overlap := 5.0
@export_range(-50.0, 50.0, 0.5) var offer_rise := 6.0
## Share of its diameter the part's sticker fills.
@export_range(0.1, 1.5, 0.01) var offer_picture_share := 0.88
@export_group("")

## Bubbles by their household's instance id, or their customer's for one without.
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
	for recipe in RecipeBook.book().recipes:
		items.append_array(recipe.ingredients)
	ItemPicture.preload_stickers(items)
	for part in CopterBook.book().parts:
		ItemPicture.sticker_for(part.model)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	var shown := {}
	for node in get_tree().get_nodes_in_group(&"characters"):
		var customer := node as Character
		if customer == null or not _is_shown(customer):
			continue
		var id := _key_of(customer)
		if shown.has(id):
			continue
		shown[id] = true
		var bubble := _bubbles.get(id) as Bubble
		if bubble == null:
			bubble = _make_bubble(id)
			_bubbles[id] = bubble
		_place(bubble, _shown_with(customer), camera, delta)
	for id: int in _bubbles.keys():
		if not shown.has(id):
			var old := _bubbles[id] as Bubble
			_bubbles.erase(id)
			if is_instance_valid(old):
				old.queue_free()


## The bubble with [param customer]'s order in it, or null if there's none.
func bubble_for(customer: Character) -> Bubble:
	if not is_instance_valid(customer):
		return null
	var bubble := _bubbles.get(_key_of(customer)) as Bubble
	if not is_instance_valid(bubble) or bubble.is_queued_for_deletion() \
			or bubble.part_of(customer.get_instance_id()) == null:
		return null
	return bubble


## Every bubble shown now.
func bubbles() -> Array[Bubble]:
	var found: Array[Bubble] = []
	for bubble: Bubble in _bubbles.values():
		if is_instance_valid(bubble) and not bubble.is_queued_for_deletion():
			found.append(bubble)
	return found


## Where the tail's tip goes for heads with their middle at [param head] on screen, for a
## bubble at [param size] (size_at()).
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


## What [param customer]'s bubble is kept under: their household's, or their own.
func _key_of(customer: Character) -> int:
	return customer.household.get_instance_id() if customer.household else customer.get_instance_id()


func _is_shown(customer: Character) -> bool:
	return not customer.is_queued_for_deletion() and customer.shows_wanted_icon()


## Those who share a bubble with [param customer], in the order they stand.
func _shown_with(customer: Character) -> Array[Character]:
	if customer.household == null:
		return [customer]
	return customer.household.waiting().filter(_is_shown)


## The middle of [param customers], as high as the highest of their heads.
func _middle_of(customers: Array[Character]) -> Vector3:
	var middle := Vector3.ZERO
	var highest := -INF
	for customer in customers:
		var head := customer.head_top()
		middle += head / customers.size()
		highest = maxf(highest, head.y)
	return Vector3(middle.x, highest, middle.z)


func _make_bubble(id: int) -> Bubble:
	var bubble := Bubble.new()
	bubble.name = "Bubble"
	bubble.overlay = self
	# Each its own phase (not random, so seeded rolls stay put).
	bubble.phase = fmod(float(absi(hash(id))) * 0.618034, 1.0)
	add_child(bubble)
	return bubble


## Shows the orders of [param customers] on [param bubble], over their middle.
func _place(bubble: Bubble, customers: Array[Character], camera: Camera3D, delta: float) -> void:
	bubble.offer = null
	var turn := 0.0
	var parts: Array[Part] = []
	for customer in customers:
		parts.append(_part_for(customer))
		if customer.offer:
			bubble.offer = ItemPicture.sticker_for(customer.offer.model)
		var shake := customer.head_shake_turn()
		if absf(shake) > absf(turn):
			turn = shake
	bubble.update_parts(parts, _middle_of(customers), delta)
	# The same for all of them: the spawner gives each the household's.
	bubble.has_ring = customers[0].has_patience
	bubble.share = customers[0].patience_share
	if camera == null or camera.is_position_behind(bubble.at):
		bubble.visible = false
		return
	bubble.visible = true
	var size := size_at(bubble.at, camera)
	bubble.scale = Vector2.ONE * size
	bubble.position = tip_for(camera.unproject_position(bubble.at), size)
	bubble.pick_side(get_viewport().get_visible_rect())
	bubble.pulse = pulse_scale(_time, bubble.phase)
	bubble.rotation = turn * shake_share
	if bubble.has_ring and PatienceColors.is_cross(bubble.share):
		bubble.rotation += cross_shake(_time, bubble.phase)
	# Picks up the pulse, and colours and sizes tuned in the inspector.
	bubble.queue_redraw()


func _part_for(customer: Character) -> Part:
	var item := customer.wanted_item
	var part := Part.new()
	part.id = customer.get_instance_id()
	part.texture = ItemPicture.sticker_for(item.model if item else null)
	part.fill = item.color if item else fill_color
	if item and item.ingredients.size() > 1:
		for ingredient in item.ingredients:
			part.ingredients.append(ItemPicture.sticker_for(ingredient.model))
	return part


## One order's part of a bubble.
class Part:
	extends RefCounted

	## Its customer's instance id (they may be freed before the bubble hears of it).
	var id := 0
	## The item's sticker, and the colour behind it.
	var texture: Texture2D
	var fill := Color.WHITE
	## The stickers on its tag: empty for none.
	var ingredients: Array[Texture2D] = []
	## Where the sticker's middle is now, unscaled, right of the bubble's, and where it
	## slides from.
	var x := 0.0
	var from_x := 0.0


## One speech bubble, drawn from its overlay's colours and sizes. Its origin
## (position) is the tail's tip; the bubble sits above it, and is drawn scaled by pulse about
## the tip, on top of its scale (size_at()).
class Bubble:
	extends Node2D

	var overlay: CustomerIcons
	## The orders in it, from left to right.
	var parts: Array[Part] = []
	## Where in the world its tail points now, sliding to the middle of those waiting.
	var at := Vector3.ZERO
	## The first order's sticker and colour: the only one's, over one person.
	var texture: Texture2D:
		get:
			return parts[0].texture if parts else null
	var fill: Color:
		get:
			return parts[0].fill if parts else Color.WHITE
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

	## From its middle to the middle of each round end, unscaled: 0 for one person.
	var _reach := 0.0
	## Where it slides from: that, and how far at was from the new middle.
	var _from_reach := 0.0
	var _from_offset := Vector3.ZERO
	## Seconds since it began to slide.
	var _slide := INF

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Shows [param now], over [param middle] in the world. If they aren't the ones it
	## showed, it slides there from where it is.
	func update_parts(now: Array[Part], middle: Vector3, delta: float) -> void:
		var is_new := parts.is_empty()
		var step := overlay.part_spacing / overlay.world_size * overlay.bubble_size
		var changed := now.size() != parts.size()
		for i in now.size():
			var old := part_of(now[i].id)
			changed = changed or old == null
			now[i].x = old.x if old else _place_of(i, now.size(), step)
			now[i].from_x = old.from_x if old else now[i].x
		_slide += delta
		if is_new:
			_slide = INF
		elif changed:
			_slide = 0.0
			_from_reach = _reach
			_from_offset = at - middle
			for part in now:
				part.from_x = part.x
		var gone := 1.0
		if _slide < overlay.slide_time:
			gone = smoothstep(0.0, 1.0, _slide / overlay.slide_time)
		parts = now
		for i in parts.size():
			parts[i].x = lerpf(parts[i].from_x, _place_of(i, parts.size(), step), gone)
		_reach = lerpf(_from_reach, (parts.size() - 1) * 0.5 * step, gone)
		at = middle + _from_offset * (1.0 - gone)

	## Where order [param i] of [param count] belongs, right of the middle.
	func _place_of(i: int, count: int, step: float) -> float:
		return (i - (count - 1) * 0.5) * step

	## The part of the customer with instance id [param id], or null.
	func part_of(id: int) -> Part:
		for part in parts:
			if part.id == id:
				return part
		return null

	func _draw() -> void:
		if overlay == null or parts.is_empty():
			return
		drawn_scale = pulse
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pulse)
		draw_colored_polygon(_outer_tail(), overlay.border_color)
		_draw_box(_body().grow(edge_width()), overlay.border_color, true, true)
		if has_ring:
			var ring := ring_points()
			if ring.size() > 1:
				draw_polyline(ring, ring_color(), overlay.ring_width, true)
		_draw_parts()
		_draw_tags()
		if offer:
			_draw_offer()
		draw_set_transform(Vector2.ZERO)

	## Each order's colour and sticker, and the lines between them.
	func _draw_parts() -> void:
		var body := _body()
		var side := maxf(overlay.bubble_size - overlay.border_width * 2.0, 1.0) * overlay.picture_share
		for i in parts.size():
			var is_first := i == 0
			var is_last := i == parts.size() - 1
			var left := body.position.x if is_first else (parts[i - 1].x + parts[i].x) * 0.5
			var right := body.end.x if is_last else (parts[i].x + parts[i + 1].x) * 0.5
			_draw_box(Rect2(left, body.position.y, right - left, body.size.y), parts[i].fill, is_first, is_last)
		for i in range(1, parts.size()):
			var middle := (parts[i - 1].x + parts[i].x) * 0.5
			draw_line(Vector2(middle, body.position.y), Vector2(middle, body.end.y), overlay.border_color,
					overlay.divider_width, true)
		for part in parts:
			var spot := Vector2(part.x, _centre().y)
			draw_texture_rect(part.texture, Rect2(spot - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	func _draw_tags() -> void:
		for i in parts.size():
			var tag := _tag(i)
			if not tag.has_area():
				continue
			var part := parts[i]
			var size := tag.size.x / _tag_width(part)
			var corner := overlay.tag_corner_radius * size
			var line := overlay.tag_line_width * size
			if _is_raised(i):
				draw_line(Vector2(part.x, tag.get_center().y), Vector2(part.x, _tag_bottom()), overlay.border_color,
						overlay.tag_stem_width)
			_draw_rounded(tag, overlay.border_color, corner, corner)
			_draw_rounded(tag.grow(-line), overlay.tag_color, corner - line, corner - line)
			var side := overlay.tag_picture_size * size
			for j in part.ingredients.size():
				var spot := tag.get_center() + Vector2.RIGHT * (j - (part.ingredients.size() - 1) * 0.5) * side
				draw_texture_rect(part.ingredients[j], Rect2(spot - Vector2.ONE * side * 0.5, Vector2.ONE * side),
						false)

	## [param rect] in [param color], with its left and right ends round.
	func _draw_box(rect: Rect2, color: Color, round_left: bool, round_right: bool) -> void:
		var radius := rect.size.y * 0.5
		_draw_rounded(rect, color, radius if round_left else 0.0, radius if round_right else 0.0)

	func _draw_rounded(rect: Rect2, color: Color, left: float, right: float) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.corner_detail = 20
		# Rounded up: the style box makes corners that are too big fit.
		style.corner_radius_top_left = ceili(left)
		style.corner_radius_bottom_left = ceili(left)
		style.corner_radius_top_right = ceili(right)
		style.corner_radius_bottom_right = ceili(right)
		draw_style_box(style, rect)

	## The middle of what's left of the ring, unscaled, from the tip: clockwise, ending at
	## the top middle. It starts further round the more is gone. Empty with none left.
	func ring_points() -> PackedVector2Array:
		var whole := _outline(ring_radius())
		var length := 0.0
		for i in range(1, whole.size()):
			length += whole[i - 1].distance_to(whole[i])
		var gone := length * (1.0 - DrainCurve.shown(share))
		var left := PackedVector2Array()
		for i in range(1, whole.size()):
			var piece := whole[i - 1].distance_to(whole[i])
			if gone < piece:
				if left.is_empty():
					left.append(whole[i - 1].lerp(whole[i], gone / piece))
				left.append(whole[i])
			gone = maxf(gone - piece, 0.0)
		return left

	## Once round the bubble's middle [param radius] away, clockwise from the top middle and
	## back there.
	func _outline(radius: float) -> PackedVector2Array:
		var middle := _centre()
		var points := PackedVector2Array([middle + Vector2.UP * radius])
		for side: int in [1, -1]:
			for i in 33:
				var point := middle + Vector2(side * _reach, 0.0) \
						+ Vector2.UP.rotated((i / 32.0 + (0.0 if side > 0 else 1.0)) * PI) * radius
				# None twice, or the line would have a piece with no direction.
				if point.distance_to(points[-1]) > 0.01:
					points.append(point)
		if points[-1].distance_to(points[0]) > 0.01:
			points.append(points[0])
		return points

	## The colour of what's left of the ring.
	func ring_color() -> Color:
		return PatienceColors.color_for(share)

	## From the middle of the bubble's height to the middle of the ring's width, unscaled.
	func ring_radius() -> float:
		return overlay.bubble_size * 0.5 + overlay.border_width + overlay.ring_width * 0.5

	## The part's bubble, over the big one's edge.
	func _draw_offer() -> void:
		var middle := _offer_centre(offer_side)
		var radius := _offer_radius()
		draw_circle(middle, radius, overlay.border_color, true, -1.0, true)
		draw_circle(middle, radius - overlay.offer_line_width, overlay.offer_color, true, -1.0, true)
		var side := radius * 2.0 * overlay.offer_picture_share
		draw_texture_rect(offer, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	## How wide the edge round the bubble is, unscaled, with the ring and its line if it has
	## them.
	func edge_width() -> float:
		return overlay.border_width + _ring_edge_width()

	## How much of the edge the ring and its line are, unscaled.
	func _ring_edge_width() -> float:
		return overlay.ring_width + overlay.ring_line_width if has_ring else 0.0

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
		return _on_screen(Rect2(_offer_centre(offer_side), Vector2.ZERO).grow(_offer_radius()))

	## The bubble with its edge and ring, without its tail and tags, in the overlay's space,
	## upright.
	func body_rect() -> Rect2:
		return _on_screen(_body().grow(edge_width()))

	## The tag on order [param i], in the overlay's space, upright. Empty with none.
	func tag_rect(i: int) -> Rect2:
		return _on_screen(_tag(i))

	## Where the middle of order [param i]'s sticker is, in the overlay's space.
	func picture_centre(i: int) -> Vector2:
		return position + Vector2(parts[i].x, _centre().y) * drawn_scale * scale

	## [param rect], drawn from the tip, in the overlay's space.
	func _on_screen(rect: Rect2) -> Rect2:
		return Rect2(position + rect.position * drawn_scale * scale, rect.size * drawn_scale * scale)

	## From the part's bubble's middle to the outside of its dark line, unscaled.
	func _offer_radius() -> float:
		return overlay.bubble_size * 0.5 * overlay.offer_share + overlay.offer_line_width

	## The part's bubble's middle on side [param side], unscaled, from the tip.
	func _offer_centre(side: int) -> Vector2:
		var apart := _body().size.x * 0.5 + edge_width() + _offer_radius() - overlay.offer_overlap
		return _centre() + Vector2(side * apart, -overlay.offer_rise)

	## Where the orders are, without the edge, unscaled, from the tip.
	func _body() -> Rect2:
		return Rect2(_centre(), Vector2.ZERO).grow(overlay.bubble_size * 0.5).grow_individual(_reach, 0, _reach, 0)

	## The tag on order [param i], unscaled, from the tip. Empty with none.
	func _tag(i: int) -> Rect2:
		var part := parts[i]
		if part.ingredients.is_empty():
			return Rect2()
		var size := _tag_fit()
		var bottom := _tag_bottom()
		var full := overlay.tag_picture_size + overlay.tag_line_width * 2.0
		if size < overlay.tag_smallest:
			size = 1.0
			if _is_raised(i):
				bottom -= full + overlay.tag_gap
		var width := _tag_width(part) * size
		return Rect2(part.x - width * 0.5, bottom - full * size, width, full * size)

	## How big the tags can be for each to have room beside the next, all of them alike: 1 at
	## most.
	func _tag_fit() -> float:
		var size := 1.0
		for j in range(1, parts.size()):
			if parts[j - 1].ingredients.is_empty() or parts[j].ingredients.is_empty():
				continue
			var room := parts[j].x - parts[j - 1].x - overlay.tag_gap
			size = minf(size, room / ((_tag_width(parts[j - 1]) + _tag_width(parts[j])) * 0.5))
		return size

	## Whether the tag on order [param i] stands higher, to be clear of the ones beside it.
	func _is_raised(i: int) -> bool:
		return i % 2 == 1 and _tag_fit() < overlay.tag_smallest

	## Where the bottom of a tag that isn't raised is, unscaled, from the tip.
	func _tag_bottom() -> float:
		return _centre().y - overlay.bubble_size * 0.5 - edge_width() + overlay.tag_overlap

	## How wide the tag of [param part] is with room enough, unscaled.
	func _tag_width(part: Part) -> float:
		return part.ingredients.size() * overlay.tag_picture_size \
				+ (overlay.tag_padding + overlay.tag_line_width) * 2.0

	## Where the tip of the drawn tail is, in the overlay's (screen) space.
	func tail_tip() -> Vector2:
		var tail := _outer_tail()
		return position + tail[2] * drawn_scale * scale

	## Where the drawn bubble's middle is, in the overlay's space.
	func centre() -> Vector2:
		return position + _centre() * drawn_scale * scale

	## The bubble's middle, unscaled, from the tip.
	func _centre() -> Vector2:
		return Vector2.UP * (overlay.bubble_size * 0.5 + overlay.tail_length + _ring_edge_width()
				+ overlay.border_width * 1.5)

	## The tail with its edge. It hangs from the ring if there is one, and is no bigger for
	## it.
	func _outer_tail() -> PackedVector2Array:
		return _tail(_centre(), overlay.bubble_size * 0.5 + _ring_edge_width(),
				overlay.tail_length + overlay.border_width * 1.5, overlay.tail_width * 0.5 + overlay.border_width)

	## A triangle from inside the round part's bottom down to a point
	## [param length] below it, [param half_width] either side at the top.
	static func _tail(centre: Vector2, radius: float, length: float, half_width: float) -> PackedVector2Array:
		var top := centre.y + radius * 0.6
		return PackedVector2Array([
			Vector2(centre.x - half_width, top),
			Vector2(centre.x + half_width, top),
			Vector2(centre.x, centre.y + radius + length),
		])

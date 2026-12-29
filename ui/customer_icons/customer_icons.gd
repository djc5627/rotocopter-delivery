class_name CustomerIcons
extends CanvasLayer
## Speech bubbles over waiting customers, saying what each one wants: one for each person,
## with the bubbles of a home joined by their timer.
##
## Each frame it finds the characters (group "characters") whose
## Character.shows_wanted_icon() is true and keeps one Bubble for each Household of them; one
## with no household has one of their own. In it every person has their own round bubble with
## its own tail, filled with their wanted_item's colour, with the item's sticker on it
## (ItemPicture), so two who want a lamp each don't look like one order made of two lamps. A
## customer who takes any package has one in fill_color with a package's sticker.
##
## A household whose patience can run out (Character.has_patience) has one bar along the top
## that all its bubbles hang from: its time, which they share. It empties towards the left,
## slower towards the end (DrainCurve), in PatienceColors' colours, and in the last quarter
## all of it shakes. A recipe of two or more ingredients has them on a small paper tag on top,
## with a + between them. Tags side by side that wouldn't quite have room are a little
## smaller. Where that would be too small to read, every other one stands higher instead, on a
## stem. The part customer (Character.offer) has a small gold bubble beside theirs with the
## part's sticker: on the right, or on the left where that would be off the screen.
##
## Each tail points down at its own person: the tips stand head_gap straight up on screen from
## the heads, all at the height of the highest one (Character.head_top() through the current
## Camera3D). It all pulses gently about the middle between the tips (pulse_amount,
## pulse_period, each home in its own phase). When one of them is served their bubble goes, the
## others stay over their people, and the bar closes up over slide_time. When one shakes their
## head at a package (Character.shake_head) it swings side to side with them (shake_share).
## It hides while the heads are behind the camera, and goes once nobody there wants a package
## any more.
##
## Flat 2D UI, so it casts no shadow and reads the same anywhere on screen.
## Each is a Node2D drawing itself (not a Control): Controls are
## snapped to whole pixels (gui/common/snap_controls_to_pixels), which made
## the pulse and the bubble's place step a pixel at a time. It runs after the
## CameraRig (process_priority), so bubbles use this frame's camera.
## Each is as big as if it stood in the world at the customers' heads: a round part is
## world_size metres wide, so it shrinks as the camera zooms out. The
## other sizes are in pixels for a round part bubble_size wide, and scale with
## it. The bubbles never catch mouse or touch input.

## Diameter of one person's bubble in the world without its border, in metres. With it, two
## people side by side (Home.customer_spacing) just have room.
@export_range(0.1, 5.0, 0.01) var world_size := 0.95
## The diameter the sizes below are drawn for, in pixels: it sets their
## proportions, not how big the bubble is.
@export_range(8.0, 256.0, 1.0) var bubble_size := 38.0
## Gap between the tail's tip and the top of the head, in pixels.
@export_range(0.0, 100.0, 0.5) var head_gap := 3.0
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 6.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 17.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.5
## The bubble of a customer who takes any package. The others' are in their
## item's colour.
@export var fill_color := Color(1.0, 1.0, 1.0)
## The border, the tail and the emptied part of the bar: dark, so the bubble
## shows on any ground.
@export var border_color := Color(0.12, 0.1, 0.14)
## Share of the bubble's diameter a sticker fills.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.875
## How much the bubble grows and shrinks (share of its size).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.05
## Seconds per pulse.
@export_range(0.1, 10.0, 0.05) var pulse_period := 1.4
## How far it swings with a head shake, as a share of how far the customer turns.
@export_range(0.0, 2.0, 0.05) var shake_share := 0.8
## Seconds the bar takes to close up when one of them is served.
@export_range(0.0, 2.0, 0.01) var slide_time := 0.2

@export_group("Patience")
## Height of the bar without its border, in pixels, and the border's width.
@export_range(0.0, 40.0, 0.5) var bar_height := 9.0
@export_range(0.0, 20.0, 0.5) var bar_border_width := 2.0
@export_range(0.0, 20.0, 0.5) var bar_corner_radius := 4.0
## Gap between the bar's middle and the bubbles, without their border, in pixels.
@export_range(0.0, 50.0, 0.5) var bar_gap := 9.0
## Width of what each bubble hangs from the bar by, in pixels.
@export_range(0.0, 20.0, 0.5) var hanger_width := 5.0
## How far the bubble shakes to each side in the last quarter, in degrees, and how many
## times a second.
@export_range(0.0, 45.0, 0.5) var cross_shake_degrees := 4.0
@export_range(0.0, 30.0, 0.5) var cross_shake_rate := 8.0

@export_group("Ingredients")
## Size of each ingredient's picture on a recipe's tag, and the paper and the dark line round
## them, in pixels.
@export_range(1.0, 100.0, 0.5) var tag_picture_size := 18.5
@export_range(0.0, 20.0, 0.5) var tag_padding := 2.0
@export_range(0.0, 20.0, 0.5) var tag_line_width := 2.0
@export_range(0.0, 50.0, 1.0) var tag_corner_radius := 7.0
@export var tag_color := Color(1.0, 0.97, 0.9)
## Room for the + between two ingredients, and its size and thickness, in pixels.
@export_range(0.0, 50.0, 0.5) var plus_gap := 4.0
@export_range(0.0, 50.0, 0.5) var plus_size := 6.0
@export_range(0.0, 20.0, 0.1) var plus_width := 2.2
## How far the tag reaches down over what it stands on, in pixels.
@export_range(0.0, 50.0, 0.5) var tag_overlap := 1.0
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
## Diameter of the part's bubble, as a share of the big one's.
@export_range(0.1, 1.5, 0.01) var offer_share := 0.9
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


## The Bubble with [param customer]'s order in it, or null if there's none.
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


## Where the tails' tips go for heads with their middle at [param head] on screen, for a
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


## Shows the orders of [param customers] on [param bubble], each over their head.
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
	# The same for all of them: the spawner gives each the household's.
	bubble.has_bar = customers[0].has_patience
	bubble.share = customers[0].patience_share
	var middle := _middle_of(customers)
	if camera == null or camera.is_position_behind(middle):
		bubble.visible = false
		return
	bubble.visible = true
	var size := size_at(middle, camera)
	var tip := tip_for(camera.unproject_position(middle), size)
	for i in parts.size():
		parts[i].x = (camera.unproject_position(customers[i].head_top()).x - tip.x) / size
	bubble.place(parts, tip, size, delta)
	bubble.pick_side(get_viewport().get_visible_rect())
	bubble.pulse = pulse_scale(_time, bubble.phase)
	bubble.rotation = turn * shake_share
	if bubble.has_bar and PatienceColors.is_cross(bubble.share):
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


## One person's round bubble.
class Part:
	extends RefCounted

	## Its customer's instance id (they may be freed before the bubble hears of it).
	var id := 0
	## The item's sticker, and the colour behind it.
	var texture: Texture2D
	var fill := Color.WHITE
	## The stickers on its tag: empty for none.
	var ingredients: Array[Texture2D] = []
	## Where it is, unscaled, right of the Bubble's origin.
	var x := 0.0


## The bubbles of one home, or of one customer without, drawn from the overlay's colours and
## sizes. Its origin (position) is the middle between the tails' tips; the rest is above it,
## and is drawn scaled by pulse about it, on top of its scale (size_at()).
class Bubble:
	extends Node2D

	var overlay: CustomerIcons
	## Each person's, from left to right.
	var parts: Array[Part] = []
	## The first one's sticker and colour: the only one's, over one person.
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
	## Whether it has the bar, and how much time is left, 1 to 0 (set each frame by the
	## overlay).
	var has_bar := false
	var share := 1.0
	## Where in its pulse this bubble is (turns), so they don't pulse together.
	var phase := 0.0
	## The scale to draw at (set each frame by the overlay).
	var pulse := 1.0
	## The scale the last _draw used.
	var drawn_scale := 0.0

	## How far the bar's left (x) and right (y) ends still are from where they go, unscaled:
	## now, and when it began to close up.
	var _lag := Vector2.ZERO
	var _from_lag := Vector2.ZERO
	## Seconds since it began to.
	var _slide := INF

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	## Shows [param now], with its origin at [param tip] and its scale [param size]. If they
	## aren't the ones it showed, the bar goes from where it is to over the new ones.
	func place(now: Array[Part], tip: Vector2, size: float, delta: float) -> void:
		var changed := now.size() != parts.size() or now.any(func(part: Part) -> bool: return part_of(part.id) == null)
		_slide += delta
		if parts.is_empty():
			_slide = INF
		elif changed:
			var moved := (position.x - tip.x) / size
			_from_lag = Vector2(parts[0].x - now[0].x, parts[-1].x - now[-1].x) + Vector2.ONE * moved + _lag
			_slide = 0.0
		var left := 0.0
		if _slide < overlay.slide_time:
			left = 1.0 - smoothstep(0.0, 1.0, _slide / overlay.slide_time)
		_lag = _from_lag * left
		parts = now
		position = tip
		scale = Vector2.ONE * size

	## The one of the customer with instance id [param id], or null.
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
		var bar := _bar()
		for i in parts.size():
			var middle := _centre(i)
			if has_bar:
				draw_line(middle, Vector2(middle.x, bar.get_center().y), overlay.border_color, overlay.hanger_width)
			draw_colored_polygon(_outer_tail(i), overlay.border_color)
			draw_circle(middle, _radius(), overlay.border_color, true, -1.0, true)
		for i in parts.size():
			var middle := _centre(i)
			draw_circle(middle, overlay.bubble_size * 0.5, parts[i].fill, true, -1.0, true)
			var side := overlay.bubble_size * overlay.picture_share
			draw_texture_rect(parts[i].texture, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
		if has_bar:
			_draw_rounded(bar, overlay.border_color, overlay.bar_corner_radius + overlay.bar_border_width)
			var time := _bar_time()
			if time.size.x > 0.0:
				_draw_rounded(time, bar_color(), minf(overlay.bar_corner_radius, time.size.x * 0.5))
		_draw_tags()
		if offer:
			_draw_offer()
		draw_set_transform(Vector2.ZERO)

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
			_draw_rounded(tag, overlay.border_color, corner)
			_draw_rounded(tag.grow(-line), overlay.tag_color, corner - line)
			var side := overlay.tag_picture_size * size
			var step := side + overlay.plus_gap * size
			for j in part.ingredients.size():
				var spot := tag.get_center() + Vector2.RIGHT * (j - (part.ingredients.size() - 1) * 0.5) * step
				draw_texture_rect(part.ingredients[j], Rect2(spot - Vector2.ONE * side * 0.5, Vector2.ONE * side),
						false)
			for j in range(1, part.ingredients.size()):
				var spot := tag.get_center() + Vector2.RIGHT * (j - part.ingredients.size() * 0.5) * step
				for arm: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
					arm *= overlay.plus_size * 0.5 * size
					draw_line(spot - arm, spot + arm, overlay.border_color, overlay.plus_width * size)

	func _draw_rounded(rect: Rect2, color: Color, corner: float) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.corner_detail = 20
		style.set_corner_radius_all(ceili(corner))
		draw_style_box(style, rect)

	## The part's bubble, over the last one's edge.
	func _draw_offer() -> void:
		var middle := _offer_centre(offer_side)
		var radius := _offer_radius()
		draw_circle(middle, radius, overlay.border_color, true, -1.0, true)
		draw_circle(middle, radius - overlay.offer_line_width, overlay.offer_color, true, -1.0, true)
		var side := radius * 2.0 * overlay.offer_picture_share
		draw_texture_rect(offer, Rect2(middle - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)

	## The colour of what's left of the bar.
	func bar_color() -> Color:
		return PatienceColors.color_for(share)

	## The bar with its border, and the part of it that's left, in the overlay's space,
	## upright. Empty with none.
	func bar_rect() -> Rect2:
		return _on_screen(_bar()) if has_bar else Rect2()

	func time_rect() -> Rect2:
		return _on_screen(_bar_time()) if has_bar else Rect2()

	## Puts the part's bubble on the right, or on the left if it only fits in
	## [param screen] there. Worked out at the pulse's biggest, so it doesn't jump
	## to and fro.
	func pick_side(screen: Rect2) -> void:
		var out := maxf(_offer_centre(1).x, -_offer_centre(-1).x) + _offer_radius()
		out *= scale.x * (1.0 + overlay.pulse_amount)
		offer_side = -1 if position.x + out > screen.end.x and position.x - out >= screen.position.x else 1

	## The part's bubble with its dark line, in the overlay's space, upright. Empty with
	## no part.
	func offer_rect() -> Rect2:
		if offer == null:
			return Rect2()
		return _on_screen(Rect2(_offer_centre(offer_side), Vector2.ZERO).grow(_offer_radius()))

	## All the round parts with their borders, without the tails, bar and tags, in the
	## overlay's space, upright.
	func body_rect() -> Rect2:
		return _on_screen(Rect2(_centre(0), Vector2.ZERO).expand(_centre(-1)).grow(_radius()))

	## The tag of person [param i], in the overlay's space, upright. Empty with none.
	func tag_rect(i: int) -> Rect2:
		return _on_screen(_tag(i))

	## Where the middle of person [param i]'s round part is, in the overlay's space, upright.
	func centre(i := 0) -> Vector2:
		return position + _centre(i) * drawn_scale * scale

	## Where the tip of person [param i]'s tail is, in the overlay's space, upright.
	func tail_tip(i := 0) -> Vector2:
		return position + _outer_tail(i)[2] * drawn_scale * scale

	## [param rect], drawn from the origin, in the overlay's space.
	func _on_screen(rect: Rect2) -> Rect2:
		return Rect2(position + rect.position * drawn_scale * scale, rect.size * drawn_scale * scale)

	## A round part's radius with its border, unscaled.
	func _radius() -> float:
		return overlay.bubble_size * 0.5 + overlay.border_width

	## The middle of person [param i]'s round part, unscaled.
	func _centre(i: int) -> Vector2:
		return Vector2(parts[i].x, -_radius() - overlay.tail_length - overlay.border_width * 0.5)

	## The bar with its border, over all of them, unscaled.
	func _bar() -> Rect2:
		var half := overlay.bubble_size * 0.5
		var left := parts[0].x + _lag.x - half
		var right := parts[-1].x + _lag.y + half
		var middle := _centre(0).y - half - overlay.bar_gap
		return Rect2(left, middle - overlay.bar_height * 0.5, right - left, overlay.bar_height).grow(
				overlay.bar_border_width)

	## The part of the bar that's left, unscaled.
	func _bar_time() -> Rect2:
		var inside := _bar().grow(-overlay.bar_border_width)
		inside.size.x *= DrainCurve.shown(share)
		return inside

	## From the part's bubble's middle to the outside of its dark line, unscaled.
	func _offer_radius() -> float:
		return overlay.bubble_size * 0.5 * overlay.offer_share + overlay.offer_line_width

	## The part's bubble's middle on side [param side], unscaled.
	func _offer_centre(side: int) -> Vector2:
		var beside := _centre(-1 if side > 0 else 0)
		return beside + Vector2(side * (_radius() + _offer_radius() - overlay.offer_overlap), -overlay.offer_rise)

	## The tag of person [param i], unscaled. Empty with none.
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

	## Whether the tag of person [param i] stands higher, to be clear of the ones beside it.
	func _is_raised(i: int) -> bool:
		return i % 2 == 1 and _tag_fit() < overlay.tag_smallest

	## Where the bottom of a tag that isn't raised is, unscaled: on the bar, or with none, on the
	## round part.
	func _tag_bottom() -> float:
		return (_bar().position.y if has_bar else _centre(0).y - _radius()) + overlay.tag_overlap

	## How wide the tag of [param part] is with room enough, unscaled.
	func _tag_width(part: Part) -> float:
		var count := part.ingredients.size()
		return count * overlay.tag_picture_size + (count - 1) * overlay.plus_gap \
				+ (overlay.tag_padding + overlay.tag_line_width) * 2.0

	## Person [param i]'s tail with its edge.
	func _outer_tail(i: int) -> PackedVector2Array:
		return _tail(_centre(i), _radius(), overlay.tail_length + overlay.border_width * 0.5,
				overlay.tail_width * 0.5)

	## A triangle from inside the round part's bottom down to a point
	## [param length] below it, [param half_width] either side at the top.
	static func _tail(centre: Vector2, radius: float, length: float, half_width: float) -> PackedVector2Array:
		var top := centre.y + radius * 0.6
		return PackedVector2Array([
			Vector2(centre.x - half_width, top),
			Vector2(centre.x + half_width, top),
			Vector2(centre.x, centre.y + radius + length),
		])

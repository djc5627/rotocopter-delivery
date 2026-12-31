class_name BoxBubbles
extends CanvasLayer
## Speech bubbles over packages and piles of items, showing what's in them.
##
## Each frame it finds the elves (group "players") and shows one bubble over
## the package each one holds (not while it's ringing the bell or boxing up), one over the package or pile its Grab is for
## (Elf.shown_grab_target(), what's outlined: what Grab would take, else what it
## would put its load on), and one over the pile it's boxing up. So walking up to one shows
## what's in it and walking
## away hides it. Two elves at one share its bubble.
##
## A bubble holds one sticker per item (ItemPicture) side by side, at most
## max_pictures: a pile's items, or a sealed package's one. Once a pile's
## items make a recipe (RecipeBook.product_of()), it shows the recipe's sticker
## instead. A loose item, or a stack of them, and a plain package have no bubble. A stack of
## packages in an elf's arms has one bubble, over the top package, or the middle of both when it
## holds two piles, with a sticker for each, the bottom one first. More than row_pictures go in
## two rows, the upper one read first.
##
## When somebody wants what the pile makes or the package holds (is_wanted()), its
## bubble turns wanted_color, with a white tick in a badge at its top right corner (for a
## stack, when somebody wants any of them).
## The part customer's order counts from the countdown on, before they come out. A
## "Surprise me!" (DeliveryItem.takes_any) doesn't count: everything would have a tick.
##
## The tail's tip floats over the box: box_height above it on the ground or a
## counter, higher (sealing_box_height) while the ring of its sealing shows. Over one in an elf's arms it's held_box_height above the box, or
## level with hat_height over the elf or its hat_tip if that's higher on screen,
## so it covers neither the box nor the hat whichever way the elf faces. Drawn like
## CustomerIcons' bubbles (flat, Node2Ds, under the HUD, after the camera has
## moved) but smaller and without the pulse. Sizes are in the base window's
## pixels (the canvas_items stretch scales them).

## Height of the bubble's round part, in pixels. With one picture it's a circle.
@export_range(8.0, 256.0, 1.0) var bubble_size := 28.0
## Sideways distance between neighbouring pictures, in pixels.
@export_range(4.0, 256.0, 1.0) var picture_spacing := 22.0
## Width and height of each picture, in pixels.
@export_range(4.0, 256.0, 1.0) var picture_size := 23.0
## The most pictures one bubble shows for a pile. (A stack in the arms shows all of it.)
@export_range(1, 20) var max_pictures := 3
## The most pictures side by side. With more there are two rows, this far apart in pixels.
@export_range(1, 20) var row_pictures := 3
@export_range(4.0, 256.0, 1.0) var row_spacing := 22.0
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 6.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 10.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
@export var fill_color := Color(1.0, 1.0, 1.0)
@export var border_color := Color(0.12, 0.1, 0.14, 0.75)

@export_group("Tick")
## The bubble's fill when somebody wants what's in it.
@export var wanted_color := Color(0.45, 0.8, 0.42)
## Width of the round badge the tick is in, without its border, in pixels.
@export_range(4.0, 64.0, 0.5) var badge_size := 14.0
## How far the badge's middle is in from the corner of the round part, both ways,
## in pixels. Less covers less of the picture.
@export_range(0.0, 64.0, 0.5) var badge_inset := 2.0
@export var badge_color := Color(0.1, 0.45, 0.18)
@export var tick_color := Color(1.0, 1.0, 1.0)
## How thick the tick's line is, in pixels.
@export_range(0.5, 16.0, 0.25) var tick_width := 2.5
@export_group("")

## How far the tail's tip is above the middle of a box that isn't carried, in m:
## clear of it, what stands in it and its outline.
@export_range(0.0, 3.0, 0.05) var box_height := 0.8
## The same for a box that's partly sealed: clear of the ring over it
## (Package.seal_ring_rise).
@export_range(0.0, 3.0, 0.05) var sealing_box_height := 1.4
## The least the tail's tip is above the middle of a carried box, in m.
@export_range(0.0, 3.0, 0.05) var held_box_height := 0.55
## The least it's above the feet of the elf carrying it, in m.
@export_range(0.0, 4.0, 0.05) var hat_height := 1.9
## Just over the tip of the carrying elf's hat, from its feet, in m. The hat leans
## back (+Z), so when the elf faces the camera its tip is higher on screen.
@export var hat_tip := Vector3(0.0, 1.75, 0.52)

## Bubbles by their box's instance id.
var _bubbles := {}
## What waiting customers, the next orders and a part customer still to come want this
## frame (null: anything).
var _wanted: Array[DeliveryItem] = []


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After the CameraRig (10) has moved the camera this frame.
	process_priority = 20
	# HeartRows stay clear of the bubbles.
	add_to_group(&"box_bubbles")


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var shown := {}
	_wanted = _find_wanted()
	var elves: Array[Elf] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and not elf.is_queued_for_deletion():
			elves.append(elf)
	for elf in elves:
		var held := elf.carried_package()
		# While it works at something its own would cover the ring that shows how far it is.
		if held and elf.pack().target() == null:
			_show(held, _points_over(elf), camera, shown, elf.carried_packages())
	for elf in elves:
		for box: Package in [elf.shown_grab_target() as Package, elf.pack().target() as Package]:
			if box == null:
				continue
			var height := sealing_box_height if box.seal_progress() > 0.0 else box_height
			_show(box, [box.global_position + Vector3.UP * height], camera, shown)
	for id: int in _bubbles.keys():
		if not shown.has(id):
			var old := _bubbles[id] as Bubble
			_bubbles.erase(id)
			old.queue_free()


## Where the bubble over what [param elf] holds has to be above, for _show(): the middle of its
## load first, then the top of each pile and its hat.
func _points_over(elf: Elf) -> Array[Vector3]:
	var up := Vector3.UP * held_box_height
	var points: Array[Vector3] = []
	var middle := Vector3.ZERO
	var tops := elf.tops_of_load()
	for top in tops:
		middle += top.global_position / tops.size()
		points.append(top.global_position + up)
	points.push_front(middle + up)
	points.append(elf.global_position + Vector3.UP * hat_height)
	points.append(elf.global_transform * hat_tip)
	return points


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


## What [param box] is or would seal into: a package's item, or what a pile makes. Null for a
## pile that makes nothing, a plain package or a loose item.
static func product_in(box: Package) -> DeliveryItem:
	if box.is_pile():
		return RecipeBook.product_of(box.contents())
	return box.item if box.is_sealed() else null


## Whether a waiting customer, one of the next orders or a part customer still to come
## wants what's in [param box] (product_in()). An addressed one only counts for the customer
## waiting at its own home.
func is_wanted(box: Package) -> bool:
	var product := product_in(box)
	if product == null:
		return false
	if box.address != null:
		return is_instance_valid(box.address.customer) and box.address.customer.wants_package()
	return _wanted.any(func(wanted: DeliveryItem) -> bool:
		return wanted == null or DeliveryRules.same_item(product, wanted))


## The orders of every spawner's waiting customers and of the next ones to come, the
## part customer too, but no surprise.
func _find_wanted() -> Array[DeliveryItem]:
	var found: Array[DeliveryItem] = []
	for node in get_tree().get_nodes_in_group(&"customer_spawners"):
		var spawner := node as CustomerSpawner
		if spawner == null:
			continue
		for customer in spawner.waiting_customers():
			# One just served is still in the list until the next physics frame.
			if customer.wants_package():
				found.append(customer.wanted_item)
		found.append_array(spawner.upcoming_orders())
		# Once they're out they're one of the waiting customers. Never a null, which
		# would mean anything.
		var part_order := spawner.part_order()
		if part_order and spawner.part_customer() == null:
			found.append(part_order)
	return found.filter(func(wanted: DeliveryItem) -> bool: return wanted == null or not wanted.takes_any)


## The pictures for what's in [param box]: its recipe's if it makes one, else one
## per item, at most max_pictures.
func pictures_for(box: Package) -> Array[Texture2D]:
	var pictures: Array[Texture2D] = []
	var product := product_in(box)
	if product and not product.ingredients.is_empty():
		pictures.append(ItemPicture.sticker_for(product.model))
		return pictures
	var inside := box.contents()
	if box.is_sealed() and box.item != null:
		inside.append(box.item)
	for each in inside.slice(0, max_pictures):
		pictures.append(ItemPicture.sticker_for(each.model))
	return pictures


## Puts [param box]'s bubble with its tip at the first of [param points] (in the
## world), raised on screen to the highest of them, and notes it in
## [param shown], unless it has one this frame or there's nothing to show. For the top of
## a stack, [param stack] is all of it, bottom first.
func _show(box: Package, points: Array[Vector3], camera: Camera3D, shown: Dictionary,
		stack: Array[Package] = []) -> void:
	var id := box.get_instance_id()
	if shown.has(id) or box.is_queued_for_deletion():
		return
	if stack.is_empty():
		stack = [box]
	var pictures: Array[Texture2D] = []
	for each in stack:
		pictures.append_array(pictures_for(each))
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
	bubble.wanted = stack.any(is_wanted)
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
	## The pictures drawn, left to right, the upper row first.
	var pictures: Array[Texture2D] = []
	## Somebody wants what's in the box: green, with a tick.
	var wanted := false

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	func has_tick() -> bool:
		return wanted

	## The colour it's filled with.
	func fill() -> Color:
		return overlay.wanted_color if wanted else overlay.fill_color

	## The round part and the tick's badge with their borders, in the overlay's
	## (screen) space.
	func rect() -> Rect2:
		var all := _body().grow(overlay.border_width)
		if wanted:
			all = all.merge(Rect2(_badge_middle(), Vector2.ZERO).grow(_badge_radius() + overlay.border_width))
		return Rect2(position + all.position, all.size)

	func _draw() -> void:
		var body := _body()
		var border := overlay.border_width
		if border > 0.0:
			_draw_part(body.grow(border), overlay.tail_length + border * 0.5,
					overlay.tail_width * 0.5 + border, overlay.border_color)
		_draw_part(body, overlay.tail_length, overlay.tail_width * 0.5, fill())
		var middle := body.get_center()
		var side := overlay.picture_size
		var rows := _rows()
		for i in pictures.size():
			var row := i / _in_row()
			var row_size := mini(_in_row(), pictures.size() - row * _in_row())
			var at := middle + Vector2((i % _in_row() - (row_size - 1) * 0.5) * overlay.picture_spacing,
					(row - (rows - 1) * 0.5) * overlay.row_spacing)
			draw_texture_rect(pictures[i], Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)
		if wanted:
			_draw_badge()

	## How many rows the pictures are in: 1 or 2.
	func _rows() -> int:
		return 2 if pictures.size() > overlay.row_pictures else 1

	## How many are in the first row, the longer one.
	func _in_row() -> int:
		return maxi(ceili(pictures.size() / float(_rows())), 1)

	func _draw_badge() -> void:
		TickBadge.draw(self, _badge_middle(), _badge_radius(), overlay.badge_color,
				overlay.tick_color, overlay.tick_width, overlay.border_width, overlay.border_color)

	func _badge_radius() -> float:
		return overlay.badge_size * 0.5

	## The middle of the badge, from the tip.
	func _badge_middle() -> Vector2:
		var body := _body()
		return Vector2(body.end.x - overlay.badge_inset, body.position.y + overlay.badge_inset)

	## The round part without its border, from the tip.
	func _body() -> Rect2:
		var width := overlay.bubble_size + (_in_row() - 1) * overlay.picture_spacing
		var height := overlay.bubble_size + (_rows() - 1) * overlay.row_spacing
		var bottom := overlay.tail_length + overlay.border_width * 1.5
		return Rect2(-width * 0.5, -bottom - height, width, height)

	## A pill filling [param pill], as round as one row is, and a tail [param length] long
	## under it.
	func _draw_part(pill: Rect2, length: float, half_width: float, color: Color) -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = color
		var radius := (pill.size.y - (_rows() - 1) * overlay.row_spacing) * 0.5
		style.set_corner_radius_all(ceili(radius))
		style.corner_detail = 12
		draw_style_box(style, pill)
		var over_tail := Vector2(pill.get_center().x, pill.end.y - radius)
		draw_colored_polygon(CustomerIcons.Bubble._tail(over_tail, radius, length, half_width), color)

class_name CustomerIcons
extends CanvasLayer
## Speech bubbles over waiting customers, saying what each one wants.
##
## Each frame it finds the characters (group "characters") whose
## Character.shows_wanted_icon() is true and keeps one bubble for each: a
## round white bubble with a soft dark border and a small tail pointing down
## at the customer, with a picture of their wanted_item inside (ItemPicture,
## or a package's picture for a customer who takes any package). The bubble's
## centre stands lift pixels straight up on screen from the customer's head
## (Character.head_top() through the current Camera3D), and it pulses gently
## (pulse_amount, pulse_period, each customer in its own phase). It hides
## while the head is behind the camera, and goes once the customer is served,
## gives up or is freed.
##
## Flat 2D UI, so it casts no shadow and reads the same anywhere on screen.
## Sizes are in the base window's pixels (the canvas_items stretch scales
## them). The bubbles never catch mouse or touch input.

## Diameter of the bubble's round part, in pixels.
@export_range(8.0, 256.0, 1.0) var bubble_size := 40.0
## How far the bubble's centre stands above the top of the head, in pixels.
@export_range(0.0, 300.0, 1.0) var lift := 34.0
## How far the tail reaches below the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_length := 8.0
## Width of the tail where it meets the round part, in pixels.
@export_range(0.0, 100.0, 1.0) var tail_width := 14.0
## Width of the border round the bubble and its tail, in pixels.
@export_range(0.0, 20.0, 0.5) var border_width := 2.0
@export var fill_color := Color(1.0, 1.0, 1.0)
## A soft dark border, so the white bubble shows on light ground too.
@export var border_color := Color(0.12, 0.1, 0.14, 0.75)
## Share of the round part's inner diameter the picture fills.
@export_range(0.1, 1.5, 0.01) var picture_share := 0.95
## How much the bubble grows and shrinks (share of its size).
@export_range(0.0, 0.5, 0.01) var pulse_amount := 0.06
## Seconds per pulse.
@export_range(0.1, 10.0, 0.05) var pulse_period := 1.1

## Bubbles by their customer's instance id.
var _bubbles := {}
## Seconds since this overlay started, for the pulse.
var _time := 0.0


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0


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


## Where the bubble's centre goes for a head at [param head] on screen.
func bubble_centre(head: Vector2) -> Vector2:
	return head + Vector2.UP * lift


## The bubble's scale at [param time] seconds for a pulse phase [param phase]
## (in turns).
func pulse_scale(time: float, phase: float) -> float:
	return 1.0 + pulse_amount * sin(TAU * (time / pulse_period + phase))


func _make_bubble(customer: Character) -> Bubble:
	var bubble := Bubble.new()
	bubble.name = "Bubble"
	bubble.overlay = self
	# Each customer its own phase (not random, so seeded rolls stay put).
	bubble.phase = fmod(float(absi(hash(customer.get_instance_id()))) * 0.618034, 1.0)
	bubble.size = Vector2.ONE * bubble_size
	bubble.pivot_offset = bubble.size * 0.5
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var inner := maxf(bubble_size - border_width * 2.0, 1.0) * picture_share
	picture.size = Vector2.ONE * inner
	picture.position = (bubble.size - picture.size) * 0.5
	var item := customer.wanted_item
	picture.texture = ItemPicture.texture_for(item.model if item else null)
	bubble.picture = picture
	bubble.add_child(picture)
	add_child(bubble)
	return bubble


func _place(bubble: Bubble, customer: Character, camera: Camera3D) -> void:
	var head := customer.head_top()
	if camera == null or camera.is_position_behind(head):
		bubble.visible = false
		return
	bubble.visible = true
	var item := customer.wanted_item
	var texture := ItemPicture.texture_for(item.model if item else null)
	if bubble.picture.texture != texture:
		bubble.picture.texture = texture
	bubble.position = bubble_centre(camera.unproject_position(head)) - bubble.size * 0.5
	bubble.scale = Vector2.ONE * pulse_scale(_time, bubble.phase)
	# Picks up colours and widths tuned in the inspector while running.
	bubble.queue_redraw()


## One speech bubble: the round part fills the Control's rect, the tail
## hangs below it. Drawn from its overlay's colours and sizes.
class Bubble:
	extends Control

	var overlay: CustomerIcons
	## The item's picture, centred in the round part.
	var picture: TextureRect
	## Where in its pulse this bubble is (turns), so they don't pulse together.
	var phase := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if overlay == null:
			return
		var centre := size * 0.5
		var radius := minf(size.x, size.y) * 0.5
		var border := overlay.border_width
		var tail := _tail(radius, overlay.tail_length, overlay.tail_width * 0.5)
		if border > 0.0:
			draw_circle(centre, radius + border, overlay.border_color, true, -1.0, true)
			draw_colored_polygon(_tail(radius, overlay.tail_length + border * 1.5,
					overlay.tail_width * 0.5 + border), overlay.border_color)
		draw_circle(centre, radius, overlay.fill_color, true, -1.0, true)
		draw_colored_polygon(tail, overlay.fill_color)

	## A triangle from inside the round part's bottom down to a point
	## [param length] below it, [param half_width] either side at the top.
	func _tail(radius: float, length: float, half_width: float) -> PackedVector2Array:
		var centre := size * 0.5
		var top := centre.y + radius * 0.6
		return PackedVector2Array([
			Vector2(centre.x - half_width, top),
			Vector2(centre.x + half_width, top),
			Vector2(centre.x, centre.y + radius + length),
		])

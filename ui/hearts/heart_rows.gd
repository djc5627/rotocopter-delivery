class_name HeartRows
extends CanvasLayer
## Rows of hearts over elves in danger and over hurt beetles.
##
## An elf (group "players") has a row of its ElfHearts.max_hearts while it's
## outside every safe zone (SafeZones), and for a while after a hit or coming back
## (ElfHearts.shown_for). Knocked out it has none, or an empty row would hang over
## the spot where it comes back. A beetle (Pest, group "pests") has a smaller,
## violet row of its max_health while it's active and has lost some.
##
## A row sits gap over the highest on screen of what's under it. For an elf that's
## its hat and what it holds: the box's bubble if it has one (BoxBubbles, group
## "box_bubbles", if there is one), else the box or item itself. For a beetle it's
## its model, whatever its size, measured when its row first shows.
##
## Drawn like BoxBubbles' bubbles (flat, Node2Ds, under the HUD) and after them.
## Hearts are plain polygons with soft edges of their own, as the project has no
## 2D antialiasing. Sizes are in the base window's pixels (the canvas_items
## stretch scales them).

## Width of an elf's heart with its edge, in pixels.
@export_range(4.0, 128.0, 0.5) var elf_heart_size := 18.0
## Width of a beetle's heart with its edge, in pixels.
@export_range(4.0, 128.0, 0.5) var pest_heart_size := 14.0
## Space between neighbouring hearts, in pixels.
@export_range(0.0, 32.0, 0.5) var spacing := 1.0
## Width of the dark edge round each heart, in pixels.
@export_range(0.5, 10.0, 0.25) var edge_width := 1.5
## Space between a row and what's under it, in pixels.
@export_range(0.0, 50.0, 0.5) var gap := 3.0
@export var elf_color := Color(0.95, 0.16, 0.2)
@export var pest_color := Color(0.8, 0.66, 1.0)
@export var edge_color := Color(0.15, 0.06, 0.1)
## The inside of a lost heart.
@export var lost_color := Color(0.15, 0.06, 0.1, 0.45)
## The least a row is above an elf's feet, in m (as BoxBubbles.hat_height).
@export_range(0.0, 4.0, 0.05) var hat_height := 1.9
## Just over the tip of the elf's hat, from its feet, in m (as BoxBubbles.hat_tip):
## it leans back (+Z), so it's higher on screen when the elf faces the camera.
@export var hat_tip := Vector3(0.0, 1.75, 0.52)

## Rows by their elf's or beetle's instance id.
var _rows := {}


func _init() -> void:
	# Over the 3D view, under the HUD (layer 1) and every menu.
	layer = 0
	# After BoxBubbles (20) has placed this frame's bubbles.
	process_priority = 21


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var bubbles := get_tree().get_first_node_in_group(&"box_bubbles") as BoxBubbles
	var shown := {}
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and _shows_elf(elf):
			var row := _row(elf, shown)
			row.show_hearts(elf.hearts().count(), elf.hearts().max_hearts, elf_heart_size, elf_color)
			_place_over_elf(row, elf, bubbles, camera)
	for node in get_tree().get_nodes_in_group(&"pests"):
		var pest := node as Pest
		if pest and _shows_pest(pest):
			var row := _row(pest, shown)
			row.show_hearts(pest.health(), pest.max_health, pest_heart_size, pest_color)
			_place_over_pest(row, pest, camera)
	for id: int in _rows.keys():
		if not shown.has(id):
			var old := _rows[id] as Row
			_rows.erase(id)
			old.queue_free()


## The row showing over [param node] (an Elf or a Pest), or null if it has none.
func row_for(node: Node3D) -> Row:
	if not is_instance_valid(node):
		return null
	var row := _rows.get(node.get_instance_id()) as Row
	return row if row and row.visible else null


## Every row showing now.
func rows() -> Array[Row]:
	var found: Array[Row] = []
	for row: Row in _rows.values():
		if row.visible:
			found.append(row)
	return found


func _shows_elf(elf: Elf) -> bool:
	if elf.is_queued_for_deletion() or elf.hearts().is_knocked_out():
		return false
	return elf.hearts().shown_for() > 0.0 or not SafeZones.contains(get_tree(), elf.global_position)


func _shows_pest(pest: Pest) -> bool:
	return not pest.is_queued_for_deletion() and pest.is_active() and pest.health() < pest.max_health


## [param node]'s row, made if it has none yet, and noted in [param shown].
func _row(node: Node3D, shown: Dictionary) -> Row:
	var id := node.get_instance_id()
	shown[id] = true
	var row := _rows.get(id) as Row
	if row == null:
		row = Row.new()
		row.name = "Row"
		row.overlay = self
		_rows[id] = row
		add_child(row)
	return row


func _place_over_elf(row: Row, elf: Elf, bubbles: BoxBubbles, camera: Camera3D) -> void:
	var feet := elf.global_position
	row.visible = camera != null and not camera.is_position_behind(feet)
	if not row.visible:
		return
	var over_hat := camera.unproject_position(feet + Vector3.UP * hat_height)
	var top := minf(over_hat.y, camera.unproject_position(elf.global_transform * hat_tip).y)
	var held := elf.carried_package()
	if is_instance_valid(held):
		var bubble := bubbles.bubble_for(held) if bubbles else null
		if bubble:
			top = minf(top, bubble.rect().position.y)
		else:
			top = minf(top, _top_of_held(row, held, camera))
	row.position = Vector2(over_hat.x, top - gap)


func _place_over_pest(row: Row, pest: Pest, camera: Camera3D) -> void:
	var feet := pest.global_position
	row.visible = camera != null and not camera.is_position_behind(feet)
	if not row.visible:
		return
	# Its model's own size, so not the squash, shake or tilt of its Visual.
	var model := pest.get_node(^"Visual/Model") as Node3D
	var top := _top_on_screen(row.bounds_of(model), pest.global_transform, camera)
	row.position = Vector2(camera.unproject_position(feet).x, top - gap)


## How high on screen [param held] reaches: its box, with an open one's flaps, or
## the loose item.
func _top_of_held(row: Row, held: Package, camera: Camera3D) -> float:
	var mesh := held.get_node(^"Mesh") as Node3D
	if held.is_sealed():
		return _top_on_screen(AABB(-held.box_size() * 0.5, held.box_size()), mesh.global_transform, camera)
	var part := mesh.get_node(^"Item" if held.is_item() else ^"OpenBox") as Node3D
	return _top_on_screen(row.bounds_of(part), mesh.global_transform, camera)


## The screen y of the highest corner of [param bounds], placed at [param at].
static func _top_on_screen(bounds: AABB, at: Transform3D, camera: Camera3D) -> float:
	var top := INF
	for i in 8:
		top = minf(top, camera.unproject_position(at * bounds.get_endpoint(i)).y)
	return top


## One row, drawn from its overlay's sizes and colours. Its origin (position) is
## the middle of its bottom edge.
class Row:
	extends Node2D

	## A heart's shape, as shares of its width without the edge: two round lobes
	## side by side, and a rounded tip under them.
	const LOBE_RADIUS := 0.255
	const LOBE_AT := 0.245
	const TIP_RADIUS := 0.1
	const TIP_AT := 0.52
	## Points along each lobe, and along the tip.
	const LOBE_POINTS := 14
	const TIP_POINTS := 6
	## Width of the soft line that smooths a polygon's rim, in pixels.
	const RIM := 1.0

	var overlay: HeartRows
	## Hearts left, and hearts in all.
	var full := 0
	var total := 0
	var _size := 0.0
	var _color := Color.WHITE
	## What bounds_of measured last, and its bounds.
	var _measured := 0
	var _bounds := AABB()

	func show_hearts(left: int, out_of: int, size: float, color: Color) -> void:
		full = left
		total = out_of
		_size = size
		_color = color
		# Picks up colours and sizes tuned in the inspector too.
		queue_redraw()

	## The whole row with its edges, in the overlay's (screen) space.
	func rect() -> Rect2:
		var size := Vector2(total * _size + maxi(total - 1, 0) * overlay.spacing, _height())
		return Rect2(position - Vector2(size.x * 0.5, size.y), size)

	## The bounds of [param part] in its parent's space, measured only when it
	## isn't the part asked for last.
	func bounds_of(part: Node3D) -> AABB:
		if _measured != part.get_instance_id():
			_measured = part.get_instance_id()
			_bounds = ItemPicture._bounds(part, Transform3D.IDENTITY)
		return _bounds

	func _draw() -> void:
		var edge := overlay.edge_width
		var inside := heart(_inner(), 0.0)
		var outside := heart(_inner(), edge - RIM * 0.5)
		var ring := heart(_inner(), edge * 0.5)
		var left := rect().position - position
		for i in total:
			var middle := left + Vector2(_size * 0.5 + i * (_size + overlay.spacing),
					edge + LOBE_RADIUS * _inner())
			draw_set_transform(middle)
			if i < full:
				_fill(outside, overlay.edge_color)
				_fill(inside, _color)
			else:
				# Only a rim, so what's behind shows through the middle.
				draw_colored_polygon(inside, overlay.lost_color)
				_draw_rim(ring, overlay.edge_color, edge)

	## Width of a heart without its edge.
	func _inner() -> float:
		return maxf(_size - overlay.edge_width * 2.0, 1.0)

	func _height() -> float:
		return (LOBE_RADIUS + TIP_AT + TIP_RADIUS) * _inner() + overlay.edge_width * 2.0

	func _fill(points: PackedVector2Array, color: Color) -> void:
		draw_colored_polygon(points, color)
		_draw_rim(points, color, RIM)

	func _draw_rim(points: PackedVector2Array, color: Color, width: float) -> void:
		var closed := points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, color, width, true)

	## The outline of a heart [param width] wide, grown by [param grow] on
	## every side. The origin is midway between its lobes' middles.
	static func heart(width: float, grow: float) -> PackedVector2Array:
		var lobe := Vector2(LOBE_AT * width, 0.0)
		var tip := Vector2(0.0, TIP_AT * width)
		var lobe_radius := LOBE_RADIUS * width + grow
		var tip_radius := TIP_RADIUS * width + grow
		# Where the straight side touches both circles, as an angle from +x (y down).
		var down := tip - lobe
		var side := down.angle() - acos((lobe_radius - tip_radius) / down.length())
		# Where the lobes meet, on the middle line.
		var notch := -PI + acos(minf(lobe.x / lobe_radius, 1.0))
		var right := PackedVector2Array()
		for i in LOBE_POINTS:
			right.append(lobe + Vector2.from_angle(lerpf(notch, side, i / (LOBE_POINTS - 1.0))) * lobe_radius)
		for i in TIP_POINTS:
			right.append(tip + Vector2.from_angle(lerpf(side, PI * 0.5, i / (TIP_POINTS - 1.0))) * tip_radius)
		var points := right.duplicate()
		# The left half mirrors it, back up from the tip to just short of the notch.
		for i in range(right.size() - 2, 0, -1):
			points.append(Vector2(-right[i].x, right[i].y))
		return points

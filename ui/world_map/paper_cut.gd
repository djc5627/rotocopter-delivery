class_name PaperCut
extends Node2D
## A shape cut out of coloured paper: its sheet, a sliver of the edge's thickness, and the
## shadow it throws on whatever is behind. It's drawn once. Move it, or set [member turn],
## and it isn't drawn again.

const SHADOW_AT := Vector2(4.0, 8.0)
const EDGE_AT := Vector2(0.0, 2.5)

## How far the shape is turned about its middle (radians): its shadow stays under it.
var turn := 0.0:
	set(value):
		turn = value
		for sheet in _sheets:
			sheet.rotation = value

var _sheets: Array[Sheet] = []


## One colour of it: every polygon drawn in one go.
class Sheet:
	extends Node2D
	var color := Color.WHITE
	var corners := PackedVector2Array()
	var triangles := PackedInt32Array()
	var outline := PackedVector2Array()


	func _draw() -> void:
		if triangles.is_empty():
			return
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, corners, PackedColorArray([color]))
		# Triangles have jagged sides: this softens them.
		draw_multiline(outline, color, 1.0, true)


## Made of [param shapes] together, in [param color] on a [param shadow].
func _init(shapes: Array[PackedVector2Array], color: Color, shadow: Color, edge := color.darkened(0.25),
		shadow_at := SHADOW_AT, edge_at := EDGE_AT) -> void:
	var corners := PackedVector2Array()
	var triangles := PackedInt32Array()
	var outline := PackedVector2Array()
	for shape in shapes:
		for corner in Geometry2D.triangulate_polygon(shape):
			triangles.append(corners.size() + corner)
		corners.append_array(shape)
		for i in shape.size():
			outline.append(shape[i])
			outline.append(shape[(i + 1) % shape.size()])
	for layer: Array in [[shadow, shadow_at], [edge, edge_at], [color, Vector2.ZERO]]:
		var sheet := Sheet.new()
		sheet.color = layer[0]
		sheet.position = layer[1]
		sheet.corners = corners
		sheet.triangles = triangles
		sheet.outline = outline
		add_child(sheet)
		_sheets.append(sheet)


## The box round it before it's turned, in its own space (for tests).
func bounds() -> Rect2:
	var box := Rect2(_sheets[-1].corners[0], Vector2.ZERO)
	for corner in _sheets[-1].corners:
		box = box.expand(corner)
	return box


## A cog [param radius] big (px, to the middle of its teeth) round its own middle, open
## between its spokes.
static func cog(radius: float, teeth: int, spokes: int) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	var step := TAU / teeth
	for i in teeth:
		var from := i * step
		# A tooth and the rim under it, up to the next one.
		var rim := PackedVector2Array()
		for corner: Vector2 in [Vector2(0.0, 0.94), Vector2(0.17, 0.94), Vector2(0.3, 1.13), Vector2(0.7, 1.13),
				Vector2(0.83, 0.94), Vector2(1.0, 0.94), Vector2(1.0, 0.69), Vector2(0.5, 0.69), Vector2(0.0, 0.69)]:
			rim.append(Vector2.from_angle(from + corner.x * step) * radius * corner.y)
		shapes.append(rim)
	for i in spokes:
		var along := Vector2.from_angle(i * TAU / spokes) * radius
		var across := along.orthogonal() * 0.065
		shapes.append(PackedVector2Array([along * 0.15 - across, along * 0.72 - across, along * 0.72 + across,
				along * 0.15 + across]))
	var hub := PackedVector2Array()
	for i in 24:
		hub.append(Vector2.from_angle(i * TAU / 24.0) * radius * 0.25)
	shapes.append(hub)
	return shapes


## A pine [param tall] px high, standing at [param at].
static func pine(at: Vector2, tall: float) -> PackedVector2Array:
	var half: Array[Vector2] = [Vector2(0.06, 0.0), Vector2(0.06, 0.14), Vector2(0.36, 0.12), Vector2(0.16, 0.42),
			Vector2(0.27, 0.41), Vector2(0.1, 0.7), Vector2(0.18, 0.69)]
	var shape := PackedVector2Array()
	for point in half:
		shape.append(at + Vector2(-point.x, -point.y) * tall)
	shape.append(at + Vector2(0.0, -tall))
	for i in range(half.size() - 1, -1, -1):
		shape.append(at + Vector2(half[i].x, -half[i].y) * tall)
	return shape


## A star [param radius] px big round its own middle.
static func star(radius: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in 10:
		shape.append(Vector2.from_angle(i * PI / 5.0 - PI * 0.5) * radius * (0.5 if i % 2 else 1.0))
	return shape

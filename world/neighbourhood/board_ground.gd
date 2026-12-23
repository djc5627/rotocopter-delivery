@tool
class_name BoardGround
extends MeshInstance3D
## The board's ground, drawn as one surface (board_ground.gdshader): grass, the
## forest floor round it, and the layout's paths, coloured zones and banks, with
## soft wobbly edges, and soft dark patches under homes and trees. Looks only,
## no collision.
##
## It reads where things are from the PathStrip, GroundPatch, Creek, Pond, Home
## and ChoppableTree nodes under layout_root (see GroundPlan), and hides the
## strips and patches it draws, since they'd lie on top. One it can't draw
## (turned by something other than a quarter turn, or past the shader's limits)
## keeps its own flat mesh. It refreshes when it loads and whenever a child
## enters layout_root (LayoutLoader swapping the layout). After moving a piece
## in play, call refresh().
##
## Sizes and positions are in world space: only the surface's height comes from
## where this node is. In the editor it shows plain grass and hides nothing, so
## the pieces stay easy to see and the hiding is never saved.

## The plan has just been read again, and is drawn.
signal refreshed

const SHADER := preload("res://world/neighbourhood/board_ground.gdshader")
## The most of each it draws: the sizes of the shader's arrays.
const MAX_PATHS := 16
const MAX_ZONES := 8
const MAX_CREEKS := 16
const MAX_PONDS := 1
const MAX_DARK_PATCHES := 32
## Room left round everything drawn, on top of the bank or dark patch, in m: the
## most an edge wobbles, and its rim.
const EDGE_ROOM := 0.5

## Holds the layout.
@export var layout_root: Node3D:
	set(value):
		if is_instance_valid(layout_root) and layout_root.child_entered_tree.is_connected(_on_layout_entered):
			layout_root.child_entered_tree.disconnect(_on_layout_entered)
		layout_root = value
		if layout_root and not Engine.is_editor_hint():
			layout_root.child_entered_tree.connect(_on_layout_entered)
		_queue_refresh()

@export_group("Size")
## The grass (x by z), in m.
@export var board_size := Vector2(28, 16.5):
	set(value):
		board_size = value
		_apply_look()
## The middle of the grass (x and z).
@export var board_center := Vector2(0, -1.65):
	set(value):
		board_center = value
		_apply_look()
## The whole surface (x by z), centred on this node, in m.
@export var outskirts_size := Vector2(80, 70):
	set(value):
		outskirts_size = value
		_apply_look()

@export_group("Colours")
@export var grass_color := Color(0.47, 0.71, 0.36):
	set(value):
		grass_color = value
		_apply_look()
@export var outskirts_color := Color(0.36, 0.57, 0.33):
	set(value):
		outskirts_color = value
		_apply_look()
@export var path_color := Color(0.87, 0.74, 0.53):
	set(value):
		path_color = value
		_apply_look()
@export var bank_color := Color(0.72, 0.62, 0.42):
	set(value):
		bank_color = value
		_apply_look()

@export_group("Edges")
## The furthest the edges of the grass and the zones wobble, in m.
@export_range(0.0, 0.25, 0.01) var zone_wobble := 0.25:
	set(value):
		zone_wobble = value
		_apply_look()
## The furthest a path's edge wobbles, in m.
@export_range(0.0, 0.25, 0.01) var path_wobble := 0.14:
	set(value):
		path_wobble = value
		_apply_look()
## The furthest a bank wobbles, in m.
@export_range(0.0, 0.25, 0.01) var water_wobble := 0.07:
	set(value):
		water_wobble = value
		_apply_look()
## How wide the banks of the creek and pond are, in m.
@export_range(0.05, 2.0, 0.01) var bank_width := 0.27:
	set(value):
		bank_width = value
		_apply_look()

@export_group("Dark patches")
## How dark the ground is at the foot of a home or tree: 0 is no darker.
@export_range(0.0, 1.0, 0.01) var dark_strength := 0.45:
	set(value):
		dark_strength = value
		_apply_look()
## How far out from a home it fades away, in m. Slim things like trees have less.
@export_range(0.1, 5.0, 0.05) var dark_reach := 1.0:
	set(value):
		dark_reach = value
		_apply_look()

## Where everything on the layout is, as of the last refresh. Never null.
var plan := GroundPlan.new()

var _material: ShaderMaterial
var _refresh_queued := false


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	# Nothing lies under it to cast a shadow on.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_look()
	_queue_refresh()


## The generated mesh isn't stored: it's rebuilt from the exports on load.
func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


## Reads the layout again and draws it, hiding the strips and patches it draws.
## Does nothing in the editor, or before it's ready.
func refresh() -> void:
	_refresh_queued = false
	if Engine.is_editor_hint() or not is_node_ready() or not is_inside_tree():
		return
	var root: Node = layout_root if is_instance_valid(layout_root) else null
	plan = GroundPlan.of(root)
	_hide_drawn(root)

	_set_rects(&"paths", &"path_count", plan.paths, MAX_PATHS)
	_set_rects(&"zones", &"zone_count", plan.zones, MAX_ZONES)
	_set_rects(&"creeks", &"creek_count", plan.creeks, MAX_CREEKS)
	_set_rects(&"dark_patches", &"dark_patch_count", plan.solids, MAX_DARK_PATCHES)
	var colors := plan.zone_colors.duplicate()
	colors.resize(MAX_ZONES)
	_material.set_shader_parameter(&"zone_colors", colors)
	_material.set_shader_parameter(&"pond_count", _drawn(&"ponds", plan.ponds.size(), MAX_PONDS))
	_material.set_shader_parameter(&"pond", plan.ponds[0] if plan.ponds else Vector3.ZERO)
	_update_drawn_area()
	refreshed.emit()


## How many of [param count] get drawn, with a warning if that isn't all.
func _drawn(what: StringName, count: int, most: int) -> int:
	if count > most:
		push_warning("BoardGround: %d %s, but only the first %d are drawn" % [count, what, most])
	return mini(count, most)


func _set_rects(uniform: StringName, count_uniform: StringName, rects: Array[Vector4], most: int) -> void:
	_material.set_shader_parameter(count_uniform, _drawn(uniform, rects.size(), most))
	var padded := PackedVector4Array(rects)
	padded.resize(most)
	_material.set_shader_parameter(uniform, padded)


## Hides the strips and patches being drawn and shows the others. Counts them in
## the plan's order, so the ones past the limits are the ones left showing.
func _hide_drawn(root: Node) -> void:
	var paths := 0
	var zones := 0
	for piece in GroundPlan.pieces(root):
		if piece is PathStrip:
			var draws := GroundPlan.is_square_on(piece) and paths < MAX_PATHS
			paths += int(draws)
			piece.visible = not draws
		elif piece is GroundPatch:
			var draws := GroundPlan.is_square_on(piece) and zones < MAX_ZONES
			zones += int(draws)
			piece.visible = not draws


## The rectangle round everything drawn: the shader skips all its shapes outside
## it.
func _update_drawn_area() -> void:
	var low := Vector2.INF
	var high := -Vector2.INF
	var rects: Array[Vector4] = plan.paths + plan.zones + plan.creeks + plan.solids
	for pond in plan.ponds:
		rects.append(Vector4(pond.x, pond.y, pond.z, pond.z))
	for rect in rects:
		var middle := Vector2(rect.x, rect.y)
		var half := Vector2(rect.z, rect.w)
		low = low.min(middle - half)
		high = high.max(middle + half)
	var area := Vector4.ZERO
	if rects:
		var centre := (low + high) * 0.5
		var half := (high - low) * 0.5 + Vector2.ONE * (EDGE_ROOM + maxf(bank_width, dark_reach))
		area = Vector4(centre.x, centre.y, half.x, half.y)
	_material.set_shader_parameter(&"drawn_area", area)


## Everything that doesn't come from the layout: the surface, colours and edges.
func _apply_look() -> void:
	# Exports are set before _ready when the scene loads; _ready does it then.
	if _material == null:
		return
	var plane := PlaneMesh.new()
	plane.size = outskirts_size
	plane.material = _material
	mesh = plane
	_material.set_shader_parameter(&"board_center", board_center)
	_material.set_shader_parameter(&"board_half", board_size * 0.5)
	for setting: StringName in [&"grass_color", &"outskirts_color", &"path_color", &"bank_color",
			&"zone_wobble", &"path_wobble", &"water_wobble", &"bank_width", &"dark_strength", &"dark_reach"]:
		_material.set_shader_parameter(setting, get(setting))
	_update_drawn_area()


func _on_layout_entered(_child: Node) -> void:
	_queue_refresh()


## Deferred, so a layout that's just entering is ready, and one swapped in the
## same frame is only read once.
func _queue_refresh() -> void:
	if _refresh_queued or not is_node_ready():
		return
	_refresh_queued = true
	_refresh_if_queued.call_deferred()


func _refresh_if_queued() -> void:
	if _refresh_queued:
		refresh()

@tool
class_name BoardWater
extends MeshInstance3D
## The board's creek and pond, drawn as one surface (board_water.gdshader): foam
## along the banks, strokes that drift the way each piece of creek pushes, at its
## push_speed, and a few lily pads on the pond. Looks only, no collision.
##
## It reads where the water is from the Creek and Pond nodes under layout_root
## (see GroundPlan) and hides them while it draws them. One it can't draw (turned
## by something other than a quarter turn, or past BoardGround's limits) keeps
## its own mesh. It refreshes when it loads and whenever a child enters
## layout_root (LayoutLoader swapping the layout). After changing a piece in
## play, call refresh(). Freed or taken out of the tree, it shows them again.
##
## BoardGround draws the banks. Everything is in world space: only the surface's
## height comes from where this node is, so don't turn or scale it. In the editor
## it draws and hides nothing, so the pieces stay easy to see.

const SHADER := preload("res://world/neighbourhood/board_water.gdshader")
## Height of the surface above this node, in m: a creek's own, so an elf's ring
## still shows in the water.
const LIFT := Creek.LIFT
## Room left round the water, in m: more than an edge can wobble or lap over.
const EDGE_ROOM := 0.35
## The most places tried for each lily pad, so a small pond can't hang it.
const LILY_TRIES := 100
## Pads stay at least this share of the way out from the pond's middle to where
## they'd be too close to the bank.
const LILY_BAND := 0.85
## How far apart the two pads of a pair are, in m between their edges.
const LILY_GAP := 0.08

## Holds the layout.
@export var layout_root: Node3D:
	set(value):
		if is_instance_valid(layout_root) and layout_root.child_entered_tree.is_connected(_on_layout_entered):
			layout_root.child_entered_tree.disconnect(_on_layout_entered)
		layout_root = value
		if layout_root and not Engine.is_editor_hint():
			layout_root.child_entered_tree.connect(_on_layout_entered)
		_queue_refresh()

@export_group("Colours")
## Along the banks.
@export var shallow_color := Color(0.42, 0.78, 0.82):
	set(value):
		shallow_color = value
		_apply_look()
@export var water_color := Color(0.24, 0.58, 0.78):
	set(value):
		water_color = value
		_apply_look()
## In the middle of the pond.
@export var deep_color := Color(0.17, 0.45, 0.7):
	set(value):
		deep_color = value
		_apply_look()
## The foam, the strokes and the rings.
@export var foam_color := Color(0.9, 0.97, 0.98):
	set(value):
		foam_color = value
		_apply_look()

@export_group("Marks")
## The furthest the edge wobbles, in m. Keep it the same as BoardGround's
## water_wobble, or the water won't follow its bank.
@export_range(0.0, 0.25, 0.01) var water_wobble := 0.07:
	set(value):
		water_wobble = value
		_apply_look()
## How wide the foam along the banks is, in m.
@export_range(0.0, 0.5, 0.005) var foam_width := 0.055:
	set(value):
		foam_width = value
		_apply_look()
## How strong the strokes on the creek are: 0 hides them.
@export_range(0.0, 1.0, 0.05) var stroke_strength := 0.75:
	set(value):
		stroke_strength = value
		_apply_look()
## How strong the rings on the pond are: 0 hides them.
@export_range(0.0, 1.0, 0.05) var ring_strength := 0.45:
	set(value):
		ring_strength = value
		_apply_look()

@export_group("Lily pads")
## How many there are, in pairs. Every other pad has a flower.
@export_range(0, 20) var lily_count := 4:
	set(value):
		lily_count = value
		_queue_refresh()
## Any other seed gives other places.
@export var lily_seed := 19:
	set(value):
		lily_seed = value
		_queue_refresh()
## The smallest and largest pad's radius, in m.
@export var lily_radius := Vector2(0.22, 0.32):
	set(value):
		lily_radius = value
		_queue_refresh()
## The least room between a pad and the bank, in m.
@export_range(0.0, 2.0, 0.01) var lily_bank_gap := 0.2:
	set(value):
		lily_bank_gap = value
		_queue_refresh()
## The least room between a pad and a creek's mouth, or the line from a fishing
## spot out to its bobber (the jetty is 0.64 either side of it, with its posts), in m.
@export_range(0.0, 2.0, 0.05) var lily_clearance := 0.75:
	set(value):
		lily_clearance = value
		_queue_refresh()

## Where the water is, as of the last refresh. Never null.
var plan := GroundPlan.new()

## The pads' and flowers' meshes, 1 m in radius and life size.
static var _pad_mesh: ArrayMesh
static var _flower_mesh: ArrayMesh

var _material: ShaderMaterial
var _refresh_queued := false
## The pieces it has hidden. Some may have been freed since.
var _hidden: Array[Node3D] = []
## Kept here because a headless run's dummy renderer doesn't store MultiMesh
## instance transforms.
var _lily_pads: Array[Transform3D] = []
var _lilies: Node3D


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apply_look()
	_queue_refresh()


func _enter_tree() -> void:
	# Back in the tree after being taken out (the first time, _ready does it).
	_queue_refresh()


func _exit_tree() -> void:
	_show_hidden()


## The generated mesh isn't stored: it's made again from the layout on load.
func _validate_property(property: Dictionary) -> void:
	if property.name == "mesh":
		property.usage &= ~PROPERTY_USAGE_STORAGE


## Reads the layout again and draws its water, hiding the pieces it draws. Does
## nothing in the editor, or before it's ready.
func refresh() -> void:
	_refresh_queued = false
	if Engine.is_editor_hint() or not is_node_ready() or not is_inside_tree():
		return
	var root: Node = layout_root if is_instance_valid(layout_root) else null
	plan = GroundPlan.of(root)
	_show_hidden()
	_hide_drawn(root)

	var creek_count := mini(plan.creeks.size(), BoardGround.MAX_CREEKS)
	var rects := PackedVector4Array(plan.creeks)
	rects.resize(BoardGround.MAX_CREEKS)
	var flows := PackedVector3Array(plan.creek_flows)
	flows.resize(BoardGround.MAX_CREEKS)
	_material.set_shader_parameter(&"creek_count", creek_count)
	_material.set_shader_parameter(&"creeks", rects)
	_material.set_shader_parameter(&"flows", flows)
	_material.set_shader_parameter(&"pond_count", mini(plan.ponds.size(), BoardGround.MAX_PONDS))
	_material.set_shader_parameter(&"pond", plan.ponds[0] if plan.ponds else Vector3.ZERO)
	_fit_surface(plan.creeks.slice(0, creek_count))
	_place_lilies(root)


## Every lily pad, in world space: its middle, and its radius as the scale. The
## first of each pair has a flower.
func lily_pads() -> Array[Transform3D]:
	return _lily_pads.duplicate()


## Hides the pieces being drawn. Counts them in the plan's order, so the ones
## past the limits are the ones left showing.
func _hide_drawn(root: Node) -> void:
	var creeks := 0
	var ponds := 0
	for piece in GroundPlan.pieces(root):
		var draws := false
		if piece is Creek:
			draws = GroundPlan.is_square_on(piece) and creeks < BoardGround.MAX_CREEKS
			creeks += int(draws)
		elif piece is Pond:
			draws = ponds < BoardGround.MAX_PONDS
			ponds += int(draws)
		if draws and piece.visible:
			# The whole piece: its own mesh is a new one whenever it rebuilds.
			piece.visible = false
			_hidden.append(piece)


func _show_hidden() -> void:
	# By index: a freed piece can't go in a typed loop variable.
	for i in _hidden.size():
		if is_instance_valid(_hidden[i]):
			_hidden[i].visible = true
	_hidden.clear()


## Makes the surface just big enough for the water, wherever this node is.
func _fit_surface(creeks: Array[Vector4]) -> void:
	var area := Rect2()
	var is_first := true
	var rects := creeks.duplicate()
	if plan.ponds:
		var pond := plan.ponds[0]
		rects.append(Vector4(pond.x, pond.y, pond.z, pond.z))
	for rect: Vector4 in rects:
		var half := Vector2(rect.z, rect.w)
		var covers := Rect2(Vector2(rect.x, rect.y) - half, half * 2.0)
		area = covers if is_first else area.merge(covers)
		is_first = false
	if is_first:
		mesh = null
		return
	area = area.grow(EDGE_ROOM)
	var middle := area.get_center()
	var plane := PlaneMesh.new()
	plane.size = area.size
	plane.center_offset = to_local(Vector3(middle.x, global_position.y + LIFT, middle.y))
	plane.material = _material
	mesh = plane


## Everything that doesn't come from the layout: the colours and marks.
func _apply_look() -> void:
	# Exports are set before _ready when the scene loads; _ready does it then.
	if _material == null:
		return
	for setting: StringName in [&"shallow_color", &"water_color", &"deep_color", &"foam_color",
			&"water_wobble", &"foam_width", &"stroke_strength", &"ring_strength"]:
		_material.set_shader_parameter(setting, get(setting))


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


## Puts pairs of lily pads round the pond, off the creek's mouth and the fishing
## spots. Leaves out any there's no room for.
func _place_lilies(root: Node) -> void:
	_lily_pads.clear()
	if _lilies:
		remove_child(_lilies)
		_lilies.queue_free()
		_lilies = null
	if plan.ponds.is_empty():
		return
	# Its own generator: the level's other random rolls never shift.
	var rng := RandomNumberGenerator.new()
	rng.seed = lily_seed
	var lines: Array[PackedVector2Array] = []
	if root:
		_find_fishing_lines(root, lines)
	var pond := plan.ponds[0]
	var middle := Vector2(pond.x, pond.y)
	var flowers: Array[Transform3D] = []
	for i in lily_count:
		var size := rng.randf_range(lily_radius.x, lily_radius.y)
		for attempt in LILY_TRIES:
			var out := pond.z - lily_bank_gap - size
			if out <= 0.0:
				break
			var at := middle + Vector2.from_angle(rng.randf() * TAU) * out * rng.randf_range(LILY_BAND, 1.0)
			if i % 2 == 1 and _lily_pads.size() == i and attempt * 2 < LILY_TRIES:
				# Beside the other one of its pair, if there's room.
				var other := _lily_pads[-1]
				var apart := other.basis.get_scale().x + size + LILY_GAP
				at = Vector2(other.origin.x, other.origin.z) + Vector2.from_angle(rng.randf() * TAU) * apart
				if at.distance_to(middle) < out * LILY_BAND:
					continue
			if not _lily_fits(at, size, lines):
				continue
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			var origin := Vector3(at.x, global_position.y + LIFT, at.y)
			_lily_pads.append(Transform3D(turn.scaled(Vector3(size, 1.0, size)), origin))
			if i % 2 == 0:
				flowers.append(Transform3D(turn, origin))
			break
	if _lily_pads.is_empty():
		return
	_make_lily_meshes()
	_lilies = Node3D.new()
	_lilies.name = "LilyPads"
	_lilies.top_level = true
	# Internal and ownerless: never saved.
	add_child(_lilies, false, Node.INTERNAL_MODE_FRONT)
	_add_multimesh("Pads", _pad_mesh, _lily_pads)
	_add_multimesh("Flowers", _flower_mesh, flowers)


func _lily_fits(at: Vector2, size: float, lines: Array[PackedVector2Array]) -> bool:
	var pond := plan.ponds[0]
	if at.distance_to(Vector2(pond.x, pond.y)) + size > pond.z - lily_bank_gap:
		return false
	for creek in plan.creeks:
		var past := (at - Vector2(creek.x, creek.y)).abs() - Vector2(creek.z, creek.w)
		if past.max(Vector2.ZERO).length() < size + lily_clearance:
			return false
	for line in lines:
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[0], line[1])) < size + lily_clearance:
			return false
	for pad in _lily_pads:
		if at.distance_to(Vector2(pad.origin.x, pad.origin.z)) < size + pad.basis.get_scale().x + LILY_GAP * 0.9:
			return false
	return true


## The line on the ground from each fishing spot under [param node] to its bobber.
static func _find_fishing_lines(node: Node, found: Array[PackedVector2Array]) -> void:
	if node.is_queued_for_deletion():
		return
	if node is FishingSpot:
		var spot := node as FishingSpot
		var bobber := spot.bobber().global_position
		found.append(PackedVector2Array([Vector2(spot.global_position.x, spot.global_position.z),
				Vector2(bobber.x, bobber.z)]))
		return
	for child in node.get_children():
		_find_fishing_lines(child, found)


func _add_multimesh(node_name: String, of: Mesh, places: Array[Transform3D]) -> void:
	if places.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = of
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lilies.add_child(instance)


static func _make_lily_meshes() -> void:
	if _pad_mesh:
		return
	_pad_mesh = ArrayMesh.new()
	_add_part(_pad_mesh, ToyMesh.lathe(PackedVector2Array([
		Vector2(1.0, 0.0), Vector2(1.04, 0.02), Vector2(0.95, 0.035),
	]), 24, 0.04, 5), [Transform3D.IDENTITY], Color(0.36, 0.66, 0.38), 0.1)
	# A lighter middle, lying on it.
	_add_part(_pad_mesh, ToyMesh.lathe(PackedVector2Array([
		Vector2(0.62, 0.034), Vector2(0.62, 0.042),
	]), 24, 0.04, 5), [Transform3D.IDENTITY], Color(0.46, 0.75, 0.44), 0.0)

	_flower_mesh = ArrayMesh.new()
	var petals: Array[Transform3D] = []
	for i in 6:
		petals.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0) + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 6.0) * 0.09))
	_add_part(_flower_mesh, _bead(0.075, 0.7), petals, Color(1.0, 0.86, 0.9), 0.1)
	_add_part(_flower_mesh, _bead(0.055, 1.0), [Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0))],
			Color(1.0, 0.82, 0.35), 0.0)


## A small ball, [param squash] times as tall as it's wide.
static func _bead(radius: float, squash: float) -> ArrayMesh:
	var profile := PackedVector2Array()
	for i in 7:
		var angle := PI * i / 6.0
		profile.append(Vector2(sin(angle) * radius if i % 6 else 0.0, -cos(angle) * radius * squash))
	return ToyMesh.lathe(profile, 12)


## Adds [param shape] at each of [param places] to [param to], as one surface in
## the toy material.
static func _add_part(to: ArrayMesh, shape: Mesh, places: Array[Transform3D], color: Color, shade: float) -> void:
	var part := SurfaceTool.new()
	for place in places:
		part.append_from(shape, 0, place)
	part.commit(to)
	var bounds := places[0] * shape.get_aabb()
	to.surface_set_material(to.get_surface_count() - 1,
			ToyMaterial.make(color, bounds.position.y, bounds.end.y, shade, false))

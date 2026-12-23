@tool
class_name BoardEdge
extends Node3D
## The edge of a board: a ring of pine trees just outside a rectangle centred
## on this node's origin, and four invisible walls along the rectangle's edge
## that keep things on it.
##
## Trees and walls are generated when the scene loads (in the editor too) and
## whenever an export changes. Generated nodes have no owner and are never
## saved into the scene file. Trees have no collision:
## the walls do the job.

## The board's ground rectangle (x by z), in metres, centred on the origin.
@export var size := Vector2(24, 18):
	set(value):
		size = value
		_queue_rebuild()
## Loose rows of trees around the rectangle.
@export_range(0, 6) var tree_rows := 3:
	set(value):
		tree_rows = value
		_queue_rebuild()
## Distance between trees along a row, and between rows.
@export_range(0.5, 10.0, 0.1) var tree_spacing := 2.2:
	set(value):
		tree_spacing = value
		_queue_rebuild()
## How much further out the front (+Z) trees start, in metres, so they don't
## hide the board's front edge from the camera. The walls stay on the edge.
@export_range(0.0, 10.0, 0.1) var front_gap := 2.0:
	set(value):
		front_gap = value
		_queue_rebuild()
## Fixed seed so the trees look the same every time.
@export var tree_seed := 7:
	set(value):
		tree_seed = value
		_queue_rebuild()
## Height of the invisible walls.
@export_range(0.5, 20.0, 0.1) var wall_height := 3.0:
	set(value):
		wall_height = value
		_queue_rebuild()
@export var trunk_color := Color(0.55, 0.28, 0.22):
	set(value):
		trunk_color = value
		_queue_rebuild()
@export var canopy_color := Color(0.25, 0.54, 0.35):
	set(value):
		canopy_color = value
		_queue_rebuild()

## Sizes of a tree before its random scale, in m. The trunk ends inside the
## canopy, which starts CANOPY_START up.
const TRUNK_HEIGHT := 1.0
const TRUNK_RADIUS := 0.3
const CANOPY_START := 0.7
const CANOPY_HEIGHT := 2.8
const CANOPY_RADIUS := 1.02
## How much darker the canopies are at the bottom (ToyMaterial).
const CANOPY_SHADE := 0.45
const WALL_THICKNESS := 1.0
const WORLD_LAYER := 1  # physics layer 1, named "world" in Project Settings
## The first row sits this many tree_spacings out from the edge; each further
## row one more.
const FIRST_ROW := 0.6
## Random shift out or in from a tree's row, as a fraction of tree_spacing.
const ROW_JITTER := 0.3
## Random shift along a row, as a fraction of tree_spacing.
const ALONG_JITTER := 0.4

## The generated trunks and canopies (one MultiMesh each) and the four walls
## (-X, +X, -Z, +Z). Rebuilt with everything else.
var trunks: MultiMeshInstance3D
var canopies: MultiMeshInstance3D
var walls: Array[StaticBody3D] = []

## Ground transform of every tree (local), kept here because a headless run's
## dummy renderer doesn't store MultiMesh instance transforms.
var _tree_transforms: Array[Transform3D] = []
var _generated: Node3D
var _rebuild_queued := false


func _ready() -> void:
	_queue_rebuild()


## Ground position (local, y = 0) of every tree, in placement order.
func tree_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for t: Transform3D in _tree_transforms:
		result.append(t.origin)
	return result


func _queue_rebuild() -> void:
	if _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	if not is_inside_tree():
		return
	if _generated:
		remove_child(_generated)
		_generated.queue_free()
		_generated = null
	trunks = null
	canopies = null
	walls.clear()
	_tree_transforms.clear()

	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)
	_add_walls()
	_add_trees()


## Four boxes whose inner faces lie on the rectangle's edge, long enough to
## overlap at the corners.
func _add_walls() -> void:
	var half := size * 0.5
	var t := WALL_THICKNESS
	var specs := [
		["WallLeft", Vector3(-half.x - t * 0.5, 0, 0), Vector3(t, wall_height, size.y + 2.0 * t)],
		["WallRight", Vector3(half.x + t * 0.5, 0, 0), Vector3(t, wall_height, size.y + 2.0 * t)],
		["WallBack", Vector3(0, 0, -half.y - t * 0.5), Vector3(size.x + 2.0 * t, wall_height, t)],
		["WallFront", Vector3(0, 0, half.y + t * 0.5), Vector3(size.x + 2.0 * t, wall_height, t)],
	]
	for spec: Array in specs:
		var body := StaticBody3D.new()
		body.name = spec[0]
		body.collision_layer = WORLD_LAYER
		body.collision_mask = 0
		body.position = spec[1] + Vector3.UP * wall_height * 0.5
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec[2]
		shape.shape = box
		body.add_child(shape)
		_generated.add_child(body)
		walls.append(body)


## Rows of trees on rounded rectangles around the board, grown by front_gap at
## the front: row r runs
## (FIRST_ROW + r) * tree_spacing out from the edge, every point on it that
## far from the rectangle, so jitter keeps each tree within its row's band.
func _add_trees() -> void:
	if tree_rows <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var transforms: Array[Transform3D] = []
	for row: int in tree_rows:
		var out := (FIRST_ROW + row) * tree_spacing
		var length := 2.0 * (size.x + size.y + front_gap) + TAU * out
		var count := maxi(1, floori(length / tree_spacing))
		var step := length / count
		# Stagger the rows so trees don't line up radially.
		var start := step * 0.5 * (row % 2)
		for i: int in count:
			var s := start + i * step + rng.randf_range(-ALONG_JITTER, ALONG_JITTER) * step
			var offset := out + rng.randf_range(-ROW_JITTER, ROW_JITTER) * tree_spacing
			var base := _ring_point(fposmod(s, length), out, offset)
			var tree_scale := rng.randf_range(0.75, 1.35)
			var tree_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * tree_scale)
			transforms.append(Transform3D(tree_basis, base))

	_tree_transforms = transforms
	trunks = _make_multimesh("Trunks", ToyMesh.trunk(TRUNK_HEIGHT, TRUNK_RADIUS),
			ToyMaterial.make(trunk_color, 0.0, TRUNK_HEIGHT), transforms, 0.0)
	canopies = _make_multimesh("Canopies", ToyMesh.pine(CANOPY_HEIGHT, CANOPY_RADIUS),
			ToyMaterial.make(canopy_color, 0.0, CANOPY_HEIGHT, CANOPY_SHADE), transforms, CANOPY_START)
	_generated.add_child(trunks)
	_generated.add_child(canopies)


## The point [param s] metres along a rounded rectangle [param out] metres
## outside the board (straight sides, quarter circles at the corners), pushed
## to [param offset] metres from the board instead. Starts at the left end of
## the back (-Z) side and runs clockwise seen from above.
func _ring_point(s: float, out: float, offset: float) -> Vector3:
	var half := size * 0.5
	var arc := PI * 0.5 * out
	# Each side runs from its corner along along_dirs, facing out along
	# out_dirs (Vector2.UP is (0, -1): -Z, the back side), then a quarter
	# circle turns round the next corner to the next side's outward direction.
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y + front_gap), Vector2(-half.x, half.y + front_gap)]
	var sides := [size.x, size.y + front_gap, size.x, size.y + front_gap]
	var along_dirs := [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]
	var out_dirs := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	for i: int in 4:
		var corner: Vector2 = corners[i]
		var side_len: float = sides[i]
		var along: Vector2 = along_dirs[i]
		var normal: Vector2 = out_dirs[i]
		if s <= side_len:
			var p := corner + along * s + normal * offset
			return Vector3(p.x, 0.0, p.y)
		s -= side_len
		if s <= arc:
			# Each turn is +90 degrees in (x, z) (UP -> RIGHT -> DOWN -> LEFT).
			var angle := s / arc * PI * 0.5 if arc > 0.0 else 0.0
			var dir := normal.rotated(angle)
			var p := (corner + along * side_len) + dir * offset
			return Vector3(p.x, 0.0, p.y)
		s -= arc
	var last: Vector2 = corners[0] + out_dirs[0] * offset
	return Vector3(last.x, 0.0, last.y)


## One MultiMesh for every tree part, lifted by [param lift] (before scaling).
func _make_multimesh(node_name: String, mesh: Mesh, material: Material, transforms: Array[Transform3D], lift: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		mm.set_instance_transform(i, transforms[i].translated_local(Vector3.UP * lift))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = material
	return mmi

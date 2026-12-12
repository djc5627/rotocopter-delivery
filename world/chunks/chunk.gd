@tool
class_name Chunk
extends Node3D
## A stretch of road built around a center Path3D.
##
## The ground ribbon and the tree rows are generated from the path when the
## scene loads (in the editor too), so editing the curve reshapes the chunk.
## Generated nodes have no owner and are never saved into the scene file.
##
## frame_at() is the one source of truth for "where is the road at this
## distance". The cart uses it too, so it always matches the visible road.

@export_group("Road")
## Width of the drivable road, in metres. The cart is clamped inside it.
@export_range(1.0, 30.0, 0.1) var path_width := 6.0:
	set(value):
		path_width = value
		_queue_rebuild()
## Grass strip on each side of the road, under the trees.
@export_range(0.0, 50.0, 0.5) var verge_width := 14.0:
	set(value):
		verge_width = value
		_queue_rebuild()
## Distance between ground cross-sections. Smaller means smoother curves.
@export_range(0.25, 10.0, 0.25) var sample_step := 1.0:
	set(value):
		sample_step = value
		_queue_rebuild()
@export var road_color := Color(0.78, 0.66, 0.5):
	set(value):
		road_color = value
		_queue_rebuild()
@export var verge_color := Color(0.55, 0.74, 0.5):
	set(value):
		verge_color = value
		_queue_rebuild()

@export_group("Trees")
## Gap between the road edge and the first tree row.
@export_range(0.0, 10.0, 0.1) var tree_edge_margin := 1.0:
	set(value):
		tree_edge_margin = value
		_queue_rebuild()
@export_range(0, 6) var tree_rows := 3:
	set(value):
		tree_rows = value
		_queue_rebuild()
@export_range(0.5, 10.0, 0.1) var tree_row_gap := 3.0:
	set(value):
		tree_row_gap = value
		_queue_rebuild()
## Distance between trees along the road.
@export_range(0.5, 20.0, 0.1) var tree_spacing := 3.5:
	set(value):
		tree_spacing = value
		_queue_rebuild()
## Random extra distance away from the road (never towards it).
@export_range(0.0, 5.0, 0.1) var tree_jitter := 1.5:
	set(value):
		tree_jitter = value
		_queue_rebuild()
## Fixed seed so trees don't reshuffle on every rebuild.
@export var tree_seed := 1:
	set(value):
		tree_seed = value
		_queue_rebuild()
@export var trunk_color := Color(0.5, 0.36, 0.28):
	set(value):
		trunk_color = value
		_queue_rebuild()
@export var canopy_color := Color(0.36, 0.6, 0.45):
	set(value):
		canopy_color = value
		_queue_rebuild()

const TRUNK_HEIGHT := 1.6
const CANOPY_HEIGHT := 3.0
const VERGE_DROP := 0.02  # keeps the verge just under the road, no z-fighting
const WORLD_LAYER := 1  # physics layer 1, named "world" in Project Settings
const LOT_TREE_MARGIN := 1.5  # trees kept this far off a home's lot

var _path: Path3D
var _generated: Node3D
var _rebuild_queued := false


func _ready() -> void:
	_path = get_node_or_null("Path3D") as Path3D
	if _path:
		_path.curve_changed.connect(_queue_rebuild)
	# In the editor, adding or removing a home, character or troublemaker
	# re-places them
	# (and re-clears trees). Not in game: things come and go there (balloons,
	# dropped caps, customers leaving) and must not reset everyone's spot.
	if Engine.is_editor_hint():
		for group_name: String in ["Homes", "Characters", "Pickups", "Troublemakers"]:
			var group := get_node_or_null(group_name)
			if group:
				group.child_entered_tree.connect(_queue_rebuild.unbind(1))
				group.child_exiting_tree.connect(_queue_rebuild.unbind(1))
	# Characters are placed now rather than in the deferred rebuild: until
	# then they all sit at the chunk's origin, right where the cart starts,
	# and the cart would run into every one of them on the first frame.
	if _has_curve():
		_place_characters()
		place_troublemakers()
		_place_pickups()
	_queue_rebuild()


## Length of the road along the path, in metres.
func get_length() -> float:
	if not _has_curve():
		return 0.0
	return _path.curve.get_baked_length()


## Half the road width: the furthest the cart's center may sit from the path.
func half_width() -> float:
	return path_width * 0.5


## Road frame at a distance along the path, in this chunk's local space.
## -Z (basis.z negated) points forward, +X points to the road's right, and
## +Y is world up, so the road stays level from side to side on curves and hills.
func frame_at(distance: float) -> Transform3D:
	if not _has_curve():
		return Transform3D.IDENTITY
	var curve := _path.curve
	var length := curve.get_baked_length()
	var d := clampf(distance, 0.0, length)
	var ahead := curve.sample_baked(minf(d + 0.1, length), true)
	var behind := curve.sample_baked(maxf(d - 0.1, 0.0), true)
	var forward := (ahead - behind).normalized()
	var right := forward.cross(Vector3.UP).normalized()
	var up := right.cross(forward).normalized()
	var origin := curve.sample_baked(d, true)
	return _path.transform * Transform3D(Basis(right, up, -forward), origin)


func _has_curve() -> bool:
	return _path != null and _path.curve != null and _path.curve.point_count >= 2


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
		_generated.queue_free()
		_generated = null
	if not _has_curve():
		return

	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)

	var verge := _make_ribbon("Verge", half_width() + verge_width, -VERGE_DROP, verge_color)
	var road := _make_ribbon("Road", half_width(), 0.0, road_color)
	_generated.add_child(verge)
	_generated.add_child(road)
	_add_ground_collision([road, verge])
	_place_homes()
	_place_characters()
	place_troublemakers()
	_place_pickups()
	_add_trees()
	_place_sockets()


## Sets each PackageBundle under the "Pickups" node on the road at its
## road_distance, lateral metres right of the path's centre.
func _place_pickups() -> void:
	var group := get_node_or_null("Pickups")
	if group == null:
		return
	for child: Node in group.get_children():
		var bundle := child as PackageBundle
		if bundle == null:
			continue
		if not bundle.placement_changed.is_connected(_queue_rebuild):
			bundle.placement_changed.connect(_queue_rebuild)
		var frame := frame_at(bundle.road_distance)
		frame.origin += frame.basis.x * bundle.lateral
		bundle.global_transform = global_transform * frame


## A flat strip following the path, half_extent wide on each side.
func _make_ribbon(node_name: String, half_extent: float, drop: float, color: Color) -> MeshInstance3D:
	var length := get_length()
	var steps := maxi(1, ceili(length / sample_step))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in steps:
		var a := frame_at(length * i / steps)
		var b := frame_at(length * (i + 1) / steps)
		var a_left := a.origin - a.basis.x * half_extent + Vector3.UP * drop
		var a_right := a.origin + a.basis.x * half_extent + Vector3.UP * drop
		var b_left := b.origin - b.basis.x * half_extent + Vector3.UP * drop
		var b_right := b.origin + b.basis.x * half_extent + Vector3.UP * drop
		# Clockwise seen from above, which is Godot's front face.
		for v: Vector3 in [a_left, b_left, b_right, a_left, b_right, a_right]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = _flat_material(color)
	return mi


## One static body with a trimesh shape per ribbon, on the "world" physics
## layer, so thrown packages land on the road and verges (hills included).
func _add_ground_collision(ribbons: Array[MeshInstance3D]) -> void:
	var body := StaticBody3D.new()
	body.name = "GroundCollision"
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	for ribbon: MeshInstance3D in ribbons:
		var shape := CollisionShape3D.new()
		shape.name = ribbon.name
		shape.shape = ribbon.mesh.create_trimesh_shape()
		body.add_child(shape)
	_generated.add_child(body)


## Every Home under the "Homes" node.
func _homes() -> Array[Home]:
	var result: Array[Home] = []
	var homes := get_node_or_null("Homes")
	if homes:
		for child: Node in homes.get_children():
			if child is Home:
				result.append(child)
	return result


## Stands each home beside the road at its road_distance and side, with the
## front of its lot setback metres from the road edge, facing the road.
func _place_homes() -> void:
	for home: Home in _homes():
		if not home.placement_changed.is_connected(_queue_rebuild):
			home.placement_changed.connect(_queue_rebuild)
		var frame := frame_at(home.road_distance)
		var away := frame.basis.x * float(home.side)
		away = Vector3(away.x, 0.0, away.z).normalized()
		var front := frame.origin + away * (half_width() + home.setback)
		var toward_road := -away
		var along := Vector3.UP.cross(toward_road)
		var placed := Transform3D(Basis(along, Vector3.UP, toward_road), front)
		# Homes may sit under a moved "Homes" node, so convert from chunk space.
		home.global_transform = global_transform * placed


## Stands each Character under the "Characters" node at its road_distance and
## side, edge_offset metres out from the road edge, and sets its beat: along
## the road (forward) or across it (towards the far side).
func _place_characters() -> void:
	var group := get_node_or_null("Characters")
	if group == null:
		return
	for character: Node in group.get_children():
		if not character is Character:
			continue
		var c := character as Character
		if not c.placement_changed.is_connected(_queue_rebuild):
			c.placement_changed.connect(_queue_rebuild)
		var frame := frame_at(c.road_distance)
		var away := frame.basis.x * float(c.side)
		away = Vector3(away.x, 0.0, away.z).normalized()
		var forward := Vector3(-frame.basis.z.x, 0.0, -frame.basis.z.z).normalized()
		var start := frame.origin + away * (half_width() + c.edge_offset)
		# Face the road to begin with.
		var facing := Basis.looking_at(-away, Vector3.UP)
		var walk := forward if c.routine == Character.Routine.PACE_ALONG else -away
		c.set_beat(global_transform * Transform3D(facing, start), global_basis * walk, global_basis * forward)


## Places each MushroomBird under the "Troublemakers" node at its
## road_distance and side, edge_offset metres out from the road edge, with its
## beat running across the road to the same distance out from the other edge.
## Hides each Thief there the same way, its spot in the road frame, able to
## dash across to the same distance out from the other edge.
func place_troublemakers() -> void:
	var group := get_node_or_null("Troublemakers")
	if group == null:
		return
	for child: Node in group.get_children():
		if child is Thief:
			_place_thief(child as Thief)
			continue
		var bird := child as MushroomBird
		if bird == null:
			continue
		if not bird.placement_changed.is_connected(_queue_rebuild):
			bird.placement_changed.connect(_queue_rebuild)
		var frame := frame_at(bird.road_distance)
		var away := frame.basis.x * float(bird.side)
		away = Vector3(away.x, 0.0, away.z).normalized()
		var reach := half_width() + bird.edge_offset
		var start := frame.origin + away * reach
		var end := frame.origin - away * reach
		bird.set_beat(global_transform * start, global_transform * end)


## Hides [param thief] at its road_distance and side, edge_offset metres out
## from the road edge. Its spot keeps the road frame (basis.x road right) and
## its reach spans the road plus edge_offset on both sides, so it can dash
## from one side to the same distance out from the other edge.
func _place_thief(thief: Thief) -> void:
	if not thief.placement_changed.is_connected(_queue_rebuild):
		thief.placement_changed.connect(_queue_rebuild)
	var frame := frame_at(thief.road_distance)
	var away := frame.basis.x * float(thief.side)
	away = Vector3(away.x, 0.0, away.z).normalized()
	var origin := frame.origin + away * (half_width() + thief.edge_offset)
	thief.set_spot(global_transform * Transform3D(frame.basis, origin), path_width + 2.0 * thief.edge_offset)


func _add_trees() -> void:
	if tree_rows <= 0:
		return
	var homes := _homes()
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var length := get_length()
	var transforms: Array[Transform3D] = []
	var d := tree_spacing * 0.5
	while d < length:
		for side: float in [-1.0, 1.0]:
			for row: int in tree_rows:
				var along := clampf(d + rng.randf_range(-0.4, 0.4) * tree_spacing, 0.0, length)
				var frame := frame_at(along)
				var lateral := half_width() + tree_edge_margin + row * tree_row_gap + rng.randf() * tree_jitter
				var base := frame.origin + frame.basis.x * side * lateral
				var tree_scale := rng.randf_range(0.8, 1.3)
				var tree_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * tree_scale)
				# Random numbers are drawn either way, so clearing one lot
				# doesn't reshuffle the trees elsewhere.
				if not _on_any_lot(homes, to_global(base)):
					transforms.append(Transform3D(tree_basis, base))
		d += tree_spacing

	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.15
	trunk.bottom_radius = 0.2
	trunk.height = TRUNK_HEIGHT
	trunk.radial_segments = 8
	var canopy := CylinderMesh.new()
	canopy.top_radius = 0.0
	canopy.bottom_radius = 1.2
	canopy.height = CANOPY_HEIGHT
	canopy.radial_segments = 10

	_generated.add_child(_make_multimesh("Trunks", trunk, trunk_color, transforms, TRUNK_HEIGHT * 0.5))
	_generated.add_child(_make_multimesh("Canopies", canopy, canopy_color, transforms, TRUNK_HEIGHT + CANOPY_HEIGHT * 0.5))


func _on_any_lot(homes: Array[Home], global_point: Vector3) -> bool:
	for home: Home in homes:
		if home.lot_contains(global_point, LOT_TREE_MARGIN):
			return true
	return false


## One MultiMesh for every tree part, lifted by `lift` (before scaling).
func _make_multimesh(node_name: String, mesh: Mesh, color: Color, transforms: Array[Transform3D], lift: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in transforms.size():
		var t := transforms[i]
		mm.set_instance_transform(i, t.translated_local(Vector3.UP * lift))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = _flat_material(color)
	return mmi


## Entry and Exit sockets sit on the path ends, facing forward,
## so the next chunk's Entry can be snapped onto this chunk's Exit.
func _place_sockets() -> void:
	var entry := get_node_or_null("Entry") as Node3D
	var exit := get_node_or_null("Exit") as Node3D
	if entry:
		entry.transform = frame_at(0.0)
	if exit:
		exit.transform = frame_at(get_length())


func _flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat

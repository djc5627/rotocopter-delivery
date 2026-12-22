class_name GroundScatter
extends Node3D
## Small decoration on the board's ground: grass tufts, flowers and pebbles, in
## clumps beside homes, trees, paths and the board's edge, so the open grass
## stays open. Looks only: no collision and no shadows.
##
## It's placed by the plan of a BoardGround, and again whenever that refreshes.
## Nothing stands on a path or water, in keep_clear, near a spot where an elf or
## a character stands, or in another prop of the layout (a bridge, the jetty,
## the post office).
##
## It has its own RandomNumberGenerator: the same scatter_seed and layout give
## the same places, and the level's other random rolls never shift. Everything
## generated has no owner and stands in world space, wherever this node is.

enum Kind { TUFT, FLOWER, PEBBLE }

## Each piece's random size, as a share of its mesh's.
const SCALE_MIN := 0.75
const SCALE_MAX := 1.25
## The most places it tries in one go, so a board with no room can't hang it.
const MAX_TRIES := 6000
## How many tries a piece gets in its clump before it's left for another one.
const PIECE_TRIES := 8
## How many places beside a home or tree are tried before the next one's turn.
const SOLID_TRIES := 12
## How many of each kind a clump that has any gets (least and most).
const CLUMP_TUFTS := Vector2i(3, 6)
const CLUMP_FLOWERS := Vector2i(2, 4)
const CLUMP_PEBBLES := Vector2i(1, 3)
## How likely a clump is to be by a home or tree, and by the board's edge. The
## rest are by paths.
const BY_SOLID := 0.45
const BY_BOARD_EDGE := 0.3

## The ground it stands on, and whose plan it's placed by.
@export var ground: BoardGround:
	set(value):
		if is_instance_valid(ground) and ground.refreshed.is_connected(rebuild):
			ground.refreshed.disconnect(rebuild)
		ground = value
		if ground:
			ground.refreshed.connect(rebuild)
		_queue_rebuild()
## Any other seed gives other places.
@export var scatter_seed := 5:
	set(value):
		scatter_seed = value
		_queue_rebuild()

@export_group("Amounts")
@export_range(0, 500) var tufts := 85:
	set(value):
		tufts = value
		_queue_rebuild()
@export_range(0, 500) var flowers := 25:
	set(value):
		flowers = value
		_queue_rebuild()
@export_range(0, 500) var pebbles := 18:
	set(value):
		pebbles = value
		_queue_rebuild()

@export_group("Clumps")
## How far a clump reaches from its middle, in m.
@export_range(0.1, 3.0, 0.05) var clump_radius := 0.5:
	set(value):
		clump_radius = value
		_queue_rebuild()
## The least room between the middles of two clumps, in m.
@export_range(0.0, 5.0, 0.05) var clump_spacing := 1.2:
	set(value):
		clump_spacing = value
		_queue_rebuild()
## The least room between two pieces' middles, in m.
@export_range(0.0, 1.0, 0.01) var piece_spacing := 0.17:
	set(value):
		piece_spacing = value
		_queue_rebuild()
## The share of the clumps by paths and the board's edge that stay when they'd
## land in a coloured zone (the woods, the danger zone), which are barer than
## the grass.
@export_range(0.0, 1.0, 0.05) var zone_share := 0.35:
	set(value):
		zone_share = value
		_queue_rebuild()

@export_group("Clearances")
## Where nothing may stand (the post office): rectangles in world x and z.
## Assign a new array to change it in play; editing it in place isn't noticed.
@export var keep_clear: Array[Rect2] = [Rect2(-3.5, -5.6, 7.0, 4.6)]:
	set(value):
		keep_clear = value
		_queue_rebuild()
## How far everything is from where an elf starts or fishes, a customer waits or
## a bystander stands, in m.
@export_range(0.0, 5.0, 0.05) var spot_clearance := 0.8:
	set(value):
		spot_clearance = value
		_queue_rebuild()
## How far a piece's middle is from anything it mustn't touch, in m: about half
## its width. Paths and water add their wobble, and water its bank.
@export_range(0.0, 1.0, 0.01) var edge_gap := 0.2:
	set(value):
		edge_gap = value
		_queue_rebuild()
## How far a piece's middle is from a home's walls or a tree's trunk, in m.
## Closer in, a mushroom's cap or a pine's crown hides it.
@export_range(0.0, 3.0, 0.05) var solid_gap := 0.5:
	set(value):
		solid_gap = value
		_queue_rebuild()

@export_group("Colours")
@export var tuft_color := Color(0.4, 0.65, 0.31):
	set(value):
		tuft_color = value
		_queue_rebuild()
@export var pebble_color := Color(0.62, 0.61, 0.58):
	set(value):
		pebble_color = value
		_queue_rebuild()
## Each clump's flowers are one of these, in turn.
@export var flower_colors: Array[Color] = [
	Color(0.97, 0.95, 0.88), Color(0.92, 0.74, 0.5), Color(0.8, 0.6, 0.78),
]:
	set(value):
		flower_colors = value
		_queue_rebuild()

## Shared by every GroundScatter, by Kind.
static var _meshes: Dictionary[Kind, Mesh] = {}

## What's been placed, by Kind. Kept here because a headless run's dummy
## renderer doesn't store MultiMesh instance transforms.
var _placed: Dictionary[Kind, Array] = {}
## Which of flower_colors each flower is, in the same order.
var _flower_color_of := PackedInt32Array()
## While placing: every piece's middle, the clumps', and what to keep off.
var _taken := PackedVector2Array()
var _clumps := PackedVector2Array()
var _spots := PackedVector2Array()
var _props: Array[Rect2] = []
var _tries_left := 0
## Whose turn it is among the plan's homes and trees to get a clump.
var _next_solid := 0

var _generated: Node3D
var _rebuild_queued := false


func _ready() -> void:
	# The ground may have refreshed already.
	_queue_rebuild()


## Where everything stands, in world space.
func positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for kind: Kind in Kind.values():
		for piece in transforms(kind):
			result.append(piece.origin)
	return result


## Every piece of [param kind], in world space.
func transforms(kind: Kind) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	result.assign(_placed.get(kind, []))
	return result


## Places everything again, now. Does nothing before it's ready.
func rebuild() -> void:
	_rebuild_queued = false
	if not is_node_ready() or not is_inside_tree():
		return
	if _generated:
		remove_child(_generated)
		_generated.queue_free()
		_generated = null
	for kind: Kind in Kind.values():
		_placed[kind] = [] as Array[Transform3D]
	_flower_color_of.clear()
	if not is_instance_valid(ground):
		return
	_place_all()

	_generated = Node3D.new()
	_generated.name = "Generated"
	_generated.top_level = true
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)
	_add_multimesh("Tufts", Kind.TUFT, tuft_color, transforms(Kind.TUFT))
	_add_multimesh("Pebbles", Kind.PEBBLE, pebble_color, transforms(Kind.PEBBLE))
	var all_flowers := transforms(Kind.FLOWER)
	for i in flower_colors.size():
		var same: Array[Transform3D] = []
		for flower in all_flowers.size():
			if _flower_color_of[flower] == i:
				same.append(all_flowers[flower])
		_add_multimesh("Flowers%d" % i, Kind.FLOWER, flower_colors[i], same)


func _queue_rebuild() -> void:
	# Exports are set before _ready when the scene loads; _ready queues it then.
	if _rebuild_queued or not is_node_ready():
		return
	_rebuild_queued = true
	_rebuild_if_queued.call_deferred()


func _rebuild_if_queued() -> void:
	if _rebuild_queued:
		rebuild()


## Adds clumps until everything has a place or it's out of tries.
func _place_all() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = scatter_seed
	_taken.clear()
	_clumps.clear()
	_spots.clear()
	_props.clear()
	if is_instance_valid(ground.layout_root):
		_find_obstacles(ground.layout_root)
	_tries_left = MAX_TRIES
	_next_solid = 0

	var left_tufts := tufts
	var left_flowers := flowers if flower_colors else 0
	var left_pebbles := pebbles
	var next_color := 0
	while left_tufts + left_flowers + left_pebbles > 0:
		var middle := _find_clump(rng)
		if not middle.is_finite():
			return
		_clumps.append(middle)
		# Flowers and pebbles go in some of the clumps, spread over all of them.
		var clumps_left := maxf(left_tufts / _average(CLUMP_TUFTS), 1.0)
		var with_flowers := rng.randf() < left_flowers / _average(CLUMP_FLOWERS) / clumps_left
		var with_pebbles := rng.randf() < left_pebbles / _average(CLUMP_PEBBLES) / clumps_left
		left_tufts -= _place(rng, Kind.TUFT, middle, mini(left_tufts, _roll(rng, CLUMP_TUFTS)))
		if with_flowers:
			var placed := _place(rng, Kind.FLOWER, middle, mini(left_flowers, _roll(rng, CLUMP_FLOWERS)))
			for i in placed:
				_flower_color_of.append(next_color)
			if placed > 0:
				next_color = (next_color + 1) % flower_colors.size()
			left_flowers -= placed
		if with_pebbles:
			left_pebbles -= _place(rng, Kind.PEBBLE, middle, mini(left_pebbles, _roll(rng, CLUMP_PEBBLES)))


## The middle of a new clump, beside something, or Vector2.INF when it's out of
## tries.
func _find_clump(rng: RandomNumberGenerator) -> Vector2:
	var plan := ground.plan
	while _tries_left > 0:
		var beside := rng.randf()
		if beside < BY_SOLID and plan.solids:
			# In turn, so none is left bare while another gets several.
			var solid := plan.solids[_next_solid % plan.solids.size()]
			_next_solid += 1
			for attempt in SOLID_TRIES:
				var by_solid := _beside(rng, solid, solid_gap + clump_radius * 0.5)
				# The camera looks from +Z, so what's behind a home or tree is hidden.
				if by_solid.y < solid.y - solid.w:
					by_solid.y = 2.0 * solid.y - by_solid.y
				if _has_room(by_solid):
					return by_solid
			continue
		var at: Vector2
		if beside < BY_SOLID + BY_BOARD_EDGE or plan.paths.is_empty():
			var half := ground.board_size * 0.5
			at = _beside(rng, Vector4(ground.board_center.x, ground.board_center.y, half.x, half.y), -clump_radius)
		else:
			var path := plan.paths[rng.randi_range(0, plan.paths.size() - 1)]
			at = _beside(rng, path, edge_gap + ground.path_wobble + clump_radius * 0.3)
		if _has_room(at) and (not _in_zone(at) or rng.randf() < zone_share):
			return at
	return Vector2.INF


## True if a clump can go at [param at]. Uses up a try.
func _has_room(at: Vector2) -> bool:
	return _fits(at) and _is_apart(at, _clumps, clump_spacing)


## Puts up to [param count] of [param kind] round [param middle], and returns
## how many there was room for.
func _place(rng: RandomNumberGenerator, kind: Kind, middle: Vector2, count: int) -> int:
	var placed := 0
	for i in count:
		for attempt in PIECE_TRIES:
			# Closer together towards the middle.
			var at := middle + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * clump_radius
			if not _fits(at) or not _is_apart(at, _taken, piece_spacing):
				continue
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			_placed[kind].append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(SCALE_MIN, SCALE_MAX)),
					Vector3(at.x, ground.global_position.y, at.y)))
			_taken.append(at)
			placed += 1
			break
	return placed


## True if a piece can stand at [param at] (world x and z). Uses up a try.
func _fits(at: Vector2) -> bool:
	if _tries_left <= 0:
		return false
	_tries_left -= 1
	var from_middle := (at - ground.board_center).abs()
	if from_middle.x > ground.board_size.x * 0.5 or from_middle.y > ground.board_size.y * 0.5:
		return false
	var point := Vector3(at.x, 0, at.y)
	var plan := ground.plan
	if plan.path_distance(point) < edge_gap + ground.path_wobble \
			or plan.water_distance(point) < edge_gap + ground.bank_width + ground.water_wobble \
			or plan.solid_distance(point) < solid_gap \
			or not _is_apart(at, _spots, spot_clearance):
		return false
	for rect: Rect2 in keep_clear + _props:
		if rect.grow(edge_gap).has_point(at):
			return false
	return true


func _in_zone(at: Vector2) -> bool:
	for zone in ground.plan.zones:
		if absf(at.x - zone.x) < zone.z and absf(at.y - zone.y) < zone.w:
			return true
	return false


## Finds the spots and props under [param node] to keep off. The plan already
## has the paths, water, homes and trees.
func _find_obstacles(node: Node) -> void:
	if node.is_queued_for_deletion():
		return
	if node is Home:
		_add_spot((node as Home).customer_spot().origin)
		return
	if node is Character:
		_add_spot((node as Character).global_position)
		return
	if node is PathStrip or node is GroundPatch or node is Creek or node is Pond or node is ChoppableTree:
		return
	if node is BoardLayout:
		for spawn in (node as BoardLayout).elf_spawns():
			_add_spot(spawn.global_position)
	else:
		if node is FishingSpot:
			_add_spot((node as FishingSpot).global_position)
		# Each prop is a scene of its own: one rectangle round all its meshes.
		if node.scene_file_path != "" or node is MeshInstance3D:
			var meshes: Array[MeshInstance3D] = []
			_find_meshes(node, meshes)
			if meshes:
				var bounds := meshes[0].global_transform * meshes[0].get_aabb()
				for mesh in meshes:
					bounds = bounds.merge(mesh.global_transform * mesh.get_aabb())
				_props.append(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z))
			return
	for child in node.get_children():
		_find_obstacles(child)


func _add_spot(at: Vector3) -> void:
	_spots.append(Vector2(at.x, at.z))


## Every mesh in [param node], with generated (internal) ones.
static func _find_meshes(node: Node, found: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		found.append(node as MeshInstance3D)
	for child in node.get_children(true):
		_find_meshes(child, found)


## A random point [param out] m outside the edge of [param rect] (as in
## GroundPlan), or inside it when negative.
static func _beside(rng: RandomNumberGenerator, rect: Vector4, out: float) -> Vector2:
	var half := (Vector2(rect.z, rect.w) + Vector2.ONE * out).max(Vector2.ZERO)
	var along := rng.randf_range(-1.0, 1.0)
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var offset := Vector2(along, side) if rng.randf() * (half.x + half.y) < half.x else Vector2(side, along)
	return Vector2(rect.x, rect.y) + offset * half


static func _is_apart(at: Vector2, others: PackedVector2Array, distance: float) -> bool:
	for other in others:
		if at.distance_to(other) < distance:
			return false
	return true


static func _roll(rng: RandomNumberGenerator, amount: Vector2i) -> int:
	return rng.randi_range(amount.x, amount.y)


static func _average(amount: Vector2i) -> float:
	return (amount.x + amount.y) * 0.5


func _add_multimesh(node_name: String, kind: Kind, color: Color, pieces: Array[Transform3D]) -> void:
	if pieces.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _mesh_of(kind)
	multimesh.instance_count = pieces.size()
	for i in pieces.size():
		multimesh.set_instance_transform(i, pieces[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.material_override = ToyMaterial.make(color, 0.0, multimesh.mesh.get_aabb().end.y, 0.2)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_generated.add_child(instance)


static func _mesh_of(kind: Kind) -> Mesh:
	if not _meshes.has(kind):
		match kind:
			Kind.TUFT:
				_meshes[kind] = _make_tuft()
			Kind.FLOWER:
				# A flat head with five petals, on a thin stem.
				_meshes[kind] = ToyMesh.lathe(PackedVector2Array([
					Vector2(0.012, 0.0), Vector2(0.012, 0.1), Vector2(0.075, 0.115),
					Vector2(0.085, 0.13), Vector2(0.05, 0.145), Vector2(0.0, 0.135),
				]), 20, 0.35, 5)
			Kind.PEBBLE:
				_meshes[kind] = ToyMesh.lathe(PackedVector2Array([
					Vector2(0.095, 0.0), Vector2(0.115, 0.03), Vector2(0.095, 0.065),
					Vector2(0.05, 0.085), Vector2(0.0, 0.09),
				]), 12, 0.09, 2)
	return _meshes[kind]


## Five blades leaning out from the middle.
static func _make_tuft() -> Mesh:
	var blade := ToyMesh.lathe(PackedVector2Array([
		Vector2(0.045, 0.0), Vector2(0.035, 0.11), Vector2(0.0, 0.24),
	]), 5)
	var tuft := SurfaceTool.new()
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		tuft.append_from(blade, 0, Transform3D(Basis(Vector3.UP.cross(out), 0.42), out * 0.05))
	return tuft.commit()

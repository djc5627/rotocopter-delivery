@tool
class_name ToyPart
extends MeshInstance3D
## One solid shape in the handmade toy look, set up in the inspector. Fixed
## models are scenes of these; models whose shape follows numbers make them in
## code with lathe(), box(), ball(), ring() and tube().
##
## The mesh and material are made when the part enters the tree, and again (at
## the end of the frame) after an export changes. They're never saved in a scene.
## [b]Before the part is in the tree, call ensure_built() before asking for its
## mesh or get_aabb()[/b], and again after changing an export.
##
## Both are shared by every part that asks for the same ones, so don't edit them:
## set [member color] instead. They're also kept for good, so move or stretch a
## part with its transform, and don't animate its exports.

enum Shape {
	## [member profile] spun about the Y axis.
	LATHE,
	## [member size], centred on the origin, with rounded edges.
	BOX,
	## Centred on the origin. Squash it with the node's scale.
	BALL,
	## Lying flat, centred on the origin.
	RING,
	## A tube with round ends, bending through [member path].
	CURVE,
}

## How many steps a BOX's edges are rounded in.
const BOX_DETAIL := 4
## A limb's joints, as a share of how thick it is there.
const JOINT_SIZE := 0.95

## The materials made so far, by their arguments.
static var _materials: Dictionary[Array, ShaderMaterial] = {}

@export var shape := Shape.LATHE:
	set(value):
		if value != shape:
			shape = value
			notify_property_list_changed()
			_changed()
## LATHE: the outline as (radius, height) points (m), from the bottom to the top.
## An end that isn't on the axis (radius 0) is closed. To change a point from
## code, set the whole array.
@export var profile := PackedVector2Array([Vector2(0.25, 0.0), Vector2(0.25, 0.5)]):
	set(value):
		# Its own copy: the caller may change the array afterwards.
		profile = value.duplicate()
		_changed()
## BOX: its size, in m.
@export var size := Vector3(0.5, 0.5, 0.5):
	set(value):
		if value != size:
			size = value
			_changed()
## BALL: its radius. RING: from the middle to the middle of the tube. BOX: how
## round its edges are, at most half its shortest side. In m.
@export_range(0.0, 2.0, 0.001, "or_greater") var radius := 0.03:
	set(value):
		if value != radius:
			radius = value
			_changed()
## RING: the radius of the tube itself, in m.
@export_range(0.001, 0.5, 0.001, "or_greater") var tube_radius := 0.03:
	set(value):
		if value != tube_radius:
			tube_radius = value
			_changed()
## CURVE: the points it goes through, in m.
@export var path := PackedVector3Array([Vector3.ZERO, Vector3(0.0, 0.5, 0.0)]):
	set(value):
		path = value.duplicate()
		_changed()
## CURVE: how thick it is at each point of [member path], in m.
@export var path_radii := PackedFloat32Array([0.05, 0.05]):
	set(value):
		path_radii = value.duplicate()
		_changed()
## LATHE, BALL, RING, CURVE: how many sides it has, going round.
@export_range(3, 80) var segments := 24:
	set(value):
		if value != segments:
			segments = value
			_changed()
## LATHE: how far the sides are pushed out and in, as a share of the radius.
@export_range(0.0, 0.5, 0.005) var lump := 0.0:
	set(value):
		if value != lump:
			lump = value
			_changed()
## LATHE: how many lumps go round it.
@export_range(1, 24) var lobes := 5:
	set(value):
		if value != lobes:
			lobes = value
			_changed()

@export_group("Look")
## The colour it's drawn in.
@export var color := Color(0.72, 0.52, 0.34):
	set(value):
		if value != color:
			color = value
			_changed()
## How much darker the bottom is than the top (ToyMaterial). In the approved
## look, a LATHE has about 0.3, a BOX 0.2, a BALL 0.25 and a RING 0.15.
@export_range(0.0, 1.0, 0.01) var shade := 0.3:
	set(value):
		if value != shade:
			shade = value
			_changed()
## Slightly brighter or darker for where it stands. Off for a colour that means
## something, and for a model of several parts, which would vary separately.
@export var vary := false:
	set(value):
		if value != vary:
			vary = value
			_changed()
## Its colour is set from outside, by tint().
@export var takes_color := false
## How tint() changes the colour it gives this part: -1 is black, 0 as it is and
## 1 white.
@export_range(-1.0, 1.0, 0.01) var tint_shift := 0.0

## The mesh and material are out of date.
var _dirty := true
## A rebuild is coming at the end of the frame.
var _queued := false
## ToyJoin draws it as part of a bigger mesh.
var _joined := false


## A new LATHE part: see [member profile]. Turn it by [param turn] (degrees).
static func lathe(points: PackedVector2Array, paint: Color, at := Vector3.ZERO, turn := Vector3.ZERO,
		shading := 0.3, sides := 24, lumps := 0.0, lumps_round := 5) -> ToyPart:
	var part := _make(Shape.LATHE, paint, at, turn, shading)
	part.profile = points
	part.segments = sides
	part.lump = lumps
	part.lobes = lumps_round
	return part


## A new BOX part, with its edges rounded to [param edge] (m).
static func box(dimensions: Vector3, paint: Color, at := Vector3.ZERO, turn := Vector3.ZERO,
		edge := 0.03, shading := 0.2) -> ToyPart:
	var part := _make(Shape.BOX, paint, at, turn, shading)
	part.size = dimensions
	part.radius = edge
	return part


## A new BALL part, squashed or stretched by [param stretch].
static func ball(ball_radius: float, paint: Color, at := Vector3.ZERO, stretch := Vector3.ONE,
		shading := 0.25) -> ToyPart:
	var part := _make(Shape.BALL, paint, at, Vector3.ZERO, shading)
	part.radius = ball_radius
	part.scale = stretch
	return part


## A new RING part: [param middle] is the radius to the middle of its tube, and
## [param thickness] the tube's own radius (m).
static func ring(middle: float, thickness: float, paint: Color, at := Vector3.ZERO,
		stretch := Vector3.ONE, shading := 0.15) -> ToyPart:
	var part := _make(Shape.RING, paint, at, Vector3.ZERO, shading)
	part.radius = middle
	part.tube_radius = thickness
	part.segments = 32
	part.scale = stretch
	return part


## A new LATHE part running straight from [param from] to [param to], with a
## radius at each end (m).
static func tube(from: Vector3, to: Vector3, from_radius: float, to_radius: float, paint: Color,
		shading := 0.1, sides := 12) -> ToyPart:
	var along := to - from
	var points := PackedVector2Array([Vector2(from_radius, 0.0), Vector2(to_radius, along.length())])
	var part := lathe(points, paint, from, Vector3.ZERO, shading, sides)
	if not along.is_zero_approx():
		var axis := Vector3.UP.cross(along)
		# Straight up or down, any level axis will do.
		axis = Vector3.RIGHT if axis.is_zero_approx() else axis.normalized()
		part.basis = Basis(axis, Vector3.UP.angle_to(along))
	return part


## Adds a bending limb to [param to]: tubes through [param points] with a ball at
## each, [param radii] thick there (m, one for each point).
static func add_limb(to: Node3D, points: PackedVector3Array, radii: PackedFloat32Array, paint: Color,
		shading := 0.0) -> void:
	for i in points.size():
		# Just inside the tubes, or it shows through them as specks.
		var inside := 1.0 if i == 0 or i == points.size() - 1 else JOINT_SIZE
		var joint := ball(radii[i] * inside, paint, points[i], Vector3.ONE, shading)
		joint.segments = 12
		to.add_child(joint)
		if i > 0:
			to.add_child(tube(points[i - 1], points[i], radii[i - 1], radii[i], paint, shading))


## Adds a smooth curved limb to [param to], from [param from] to
## [param to_point] and pulled towards [param bend], in [param steps] pieces.
static func add_curve(to: Node3D, from: Vector3, bend: Vector3, to_point: Vector3, from_radius: float,
		to_radius: float, paint: Color, steps := 10) -> void:
	var points := PackedVector3Array()
	var thickness := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		points.append(from.lerp(bend, t).lerp(bend.lerp(to_point, t), t))
		thickness.append(lerpf(from_radius, to_radius, t))
	var part := _make(Shape.CURVE, paint, Vector3.ZERO, Vector3.ZERO, 0.0)
	part.path = points
	part.path_radii = thickness
	part.segments = 12
	to.add_child(part)


## Sets the colour of [param root] and every part under it that has
## [member takes_color], each changed by its [member tint_shift].
static func tint(root: Node, to_color: Color) -> void:
	var part := root as ToyPart
	if part and part.takes_color:
		part.color = to_color.lightened(part.tint_shift) if part.tint_shift > 0.0 \
				else to_color.darkened(-part.tint_shift)
	for child in root.get_children(true):
		tint(child, to_color)


## Makes the mesh and material now if the exports have changed since they were
## last made. Works outside the tree.
func ensure_built() -> void:
	_queued = false
	if not _dirty:
		return
	_dirty = false
	mesh = _shape_mesh()
	if mesh == null:
		material_override = null
		return
	var bounds := mesh.get_aabb()
	material_override = _shared_material(color, bounds.position.y, bounds.end.y, shade, vary)


## Stops drawing itself for good: a joined mesh does it now (ToyJoin).
func leave_to_joined() -> void:
	_joined = true
	_dirty = false
	mesh = null
	material_override = null


func _enter_tree() -> void:
	ensure_built()


func _validate_property(property: Dictionary) -> void:
	match property.name:
		"mesh", "material_override":
			# Made from the exports, so neither saved nor set by hand.
			property.usage = PROPERTY_USAGE_NONE
		"profile", "lump", "lobes":
			_show_if(property, shape == Shape.LATHE)
		"size":
			_show_if(property, shape == Shape.BOX)
		"radius":
			_show_if(property, shape != Shape.LATHE and shape != Shape.CURVE)
		"tube_radius":
			_show_if(property, shape == Shape.RING)
		"path", "path_radii":
			_show_if(property, shape == Shape.CURVE)
		"segments":
			_show_if(property, shape != Shape.BOX)


## Hides a property the shape doesn't use from the inspector. It's still saved.
func _show_if(property: Dictionary, used: bool) -> void:
	if not used:
		property.usage &= ~PROPERTY_USAGE_EDITOR


func _changed() -> void:
	if _joined:
		return
	_dirty = true
	if is_inside_tree() and not _queued:
		_queued = true
		ensure_built.call_deferred()


## Null while the exports don't make a solid shape, as while a profile is being
## typed in.
func _shape_mesh() -> Mesh:
	match shape:
		Shape.BOX:
			return ToyMesh.rounded_box(size, radius, BOX_DETAIL) if size[size.min_axis_index()] > ToyMesh.TINY else null
		Shape.BALL:
			return ToyMesh.ball(radius, segments) if radius > ToyMesh.TINY else null
		Shape.RING:
			return ToyMesh.ring(radius, tube_radius, segments) if minf(radius, tube_radius) > ToyMesh.TINY else null
		Shape.CURVE:
			return ToyMesh.bent_tube(path, path_radii, segments) if _is_curve() else null
	return ToyMesh.lathe(profile, segments, lump, lobes) if _is_solid(profile) else null


## Whether [member path] and [member path_radii] make a tube.
func _is_curve() -> bool:
	if path.size() < 2 or path.size() != path_radii.size():
		return false
	for i in path.size():
		if path_radii[i] <= ToyMesh.TINY or (i > 0 and path[i].distance_to(path[i - 1]) <= ToyMesh.TINY):
			return false
	return true


## Whether spinning [param points] gives a mesh with anything in it.
static func _is_solid(points: PackedVector2Array) -> bool:
	var has_width := false
	var has_length := false
	for point in points:
		has_width = has_width or point.x > ToyMesh.TINY
		has_length = has_length or point.distance_to(points[0]) > ToyMesh.TINY
	return has_width and has_length


static func _make(kind: Shape, paint: Color, at: Vector3, turn: Vector3, shading: float) -> ToyPart:
	var part := ToyPart.new()
	part.shape = kind
	part.color = paint
	part.shade = shading
	part.position = at
	part.rotation_degrees = turn
	return part


static func _shared_material(paint: Color, bottom: float, top: float, shading: float, varies: bool) -> ShaderMaterial:
	var key := [paint, bottom, top, shading, varies]
	if not _materials.has(key):
		_materials[key] = ToyMaterial.make(paint, bottom, top, shading, varies)
	return _materials[key]

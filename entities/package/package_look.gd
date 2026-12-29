class_name PackageLook
extends Node3D
## What a sealed package with an item in it looks like: a cardboard box whose two
## closed flaps and the band round its sides are painted in the item's colour, with the
## item's sticker flat on top. A fragile one has red tape round it, and a white label with a
## cracked-glass mark on both long sides.
##
## A child of the Package's Mesh, sitting where the middle of the box is. The box
## is one mesh, drawn by Mesh itself (dress() returns it), and packages that look
## the same share it. This node carries the sticker and turns it, so it stays the
## right way up on screen while the box is upright. In flight, or while it
## tumbles, the sticker turns with the box. Thrown boxes mostly come to rest on
## another side: the sticker then moves to the side that's up.
##
## To change the box, change _add_parts().

## The cardboard of a box with no address.
@export var cardboard := Color(0.97, 0.89, 0.73)
## Width and height of the sticker on a small box, in m.
@export_range(0.05, 1.0, 0.01) var sticker_size := 0.7
## Seconds the sticker takes to turn the right way up once a tumbled box settles,
## or to grow on the side that's up if that's another one.
@export_range(0.0, 1.0, 0.01) var turn_time := 0.15

## How far the box's body stops below the top of the space it fills, for the
## flaps to lie in, in m.
const FLAPS_ROOM := 0.04
## How far the sticker lies above the flaps, in m.
const STICKER_GAP := 0.006
## The most of a side the sticker covers. The box's sides are lower than its top is
## deep.
const STICKER_SHARE := 0.95
## A box leaning less than the first of these (degrees) off one of its sides and spinning slower than
## STEADY_SPIN (radians per second) has settled; it's tumbling again past the second.
const UPRIGHT_LEAN := 8.0
const TUMBLING_LEAN := 20.0
const STEADY_SPIN := 2.0
## What the parts are built in, to be painted per package (see _painted()).
const CARD_KEY := Color(1, 0, 0)
const FLAP_KEY := Color(0, 1, 0)
const BAND_KEY := Color(0, 0, 1)
## The band round the sides: its height as a share of the box's, how far below the middle it
## is as a share too, how far it sticks out (m), and how much darker than the flaps it is.
const BAND_SHARE := 0.36
const BAND_BELOW := 0.1
const BAND_OUT := 0.0125
const BAND_DARKER := 0.08
const GAP_COLOR := Color(0.296, 0.226, 0.19)
## The fragile tape and its label, as on the card's picture (data/cards/models/fragile.tscn).
const TAPE_COLOR := Color(0.88, 0.24, 0.2)
const LABEL_COLOR := Color(1.0, 0.97, 0.92)
const CRACK_COLOR := Color(0.12, 0.09, 0.12)
## The cracks on the label, from its middle, in m.
const CRACKS := [
	[Vector2(-0.09, 0.1), Vector2(-0.03, 0.04), Vector2(-0.06, -0.01), Vector2(0.02, -0.1)],
	[Vector2(-0.03, 0.04), Vector2(0.07, 0.08)],
	[Vector2(-0.06, -0.01), Vector2(-0.11, -0.06)],
	[Vector2(-0.02, -0.05), Vector2(0.09, -0.03)],
]
## The bits a broken box bursts into: which way each goes (turns), how far (m), and whether
## it's a bit of tape.
const BITS := [[0.03, 0.9, false], [0.2, 0.7, true], [0.36, 1.0, false], [0.55, 0.8, false],
		[0.7, 0.95, true], [0.86, 0.75, false]]
const BIT_SIZE := Vector3(0.26, 0.03, 0.18)
const BIT_RISE := 0.7

## The box of each size before it's painted, the painted ones, and the stickers'
## materials, made so far.
static var _shapes: Dictionary[Array, ArrayMesh] = {}
static var _boxes: Dictionary[Array, ArrayMesh] = {}
static var _materials: Dictionary[Texture2D, StandardMaterial3D] = {}

## The colours the box is painted in, and the sticker on it (null with no item).
var card_color: Color:
	get:
		return _card_color
var flap_color: Color:
	get:
		return _flap_color
var sticker_texture: Texture2D:
	get:
		return _sticker_texture

var _card_color := Color.WHITE
var _flap_color := Color.WHITE
var _sticker_texture: Texture2D
var _sticker: MeshInstance3D
## Which way the side with the sticker on faces, in the box.
var _side := Vector3.UP
## How far the sticker is turned round on that side (radians).
var _angle := 0.0
## The box from its middle to just past each side, and all of it (m).
var _low := Vector3.ZERO
var _high := Vector3.ZERO
var _size := Vector3.ZERO
## Seconds until the sticker has grown on a new side.
var _growing := 0.0
## The sticker is being kept the right way up.
var _following := false
## Turn it the right way up at once, not over turn_time.
var _snap := true
## How far off it was (radians) when it began to turn, and the seconds left.
var _off := 0.0
var _turning := 0.0
## What it was last turned for.
var _last_turn := Basis.IDENTITY
var _last_ahead := Vector3.ZERO

@onready var _box := get_parent() as Node3D
@onready var _package := _box.get_parent() as Package


func _ready() -> void:
	# After the elves and the camera have moved this frame.
	process_priority = 15
	set_process(_sticker != null and visible)


## Puts [param item]'s sticker on, and returns the mesh of its box: it fills
## [param size] (m) and is [param grown] times the small one. Its cardboard is
## [param card], and it's [param taped] if it's fragile.
func dress(item: DeliveryItem, size: Vector3, grown: float, card: Color, taped := false) -> Mesh:
	_card_color = card
	_flap_color = item.color
	_sticker_texture = ItemPicture.sticker_for(item.model)
	var mesh := _box_mesh(size, grown, card, item.color, taped)
	if _sticker == null:
		_sticker = MeshInstance3D.new()
		_sticker.name = "Sticker"
		_sticker.mesh = QuadMesh.new()
		_sticker.rotation_degrees.x = -90.0
		_sticker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Internal, so the elves' outline doesn't go round its square.
		add_child(_sticker, false, Node.INTERNAL_MODE_BACK)
	_sticker.material_override = sticker_material(_sticker_texture)
	(_sticker.mesh as QuadMesh).size = Vector2.ONE * sticker_size * grown
	_size = size
	_low = mesh.get_aabb().position
	_high = mesh.get_aabb().end
	_place()
	if not visible or not is_processing():
		_snap = true
	visible = true
	set_process(true)
	return mesh


## Takes the sticker off: the package isn't a sealed box with an item in it.
func undress() -> void:
	_sticker_texture = null
	visible = false
	_following = false
	set_process(false)


## Bits of the box and its tape fly out from [param at] (world) under [param parent], and are
## gone after [param time] s. Nothing about it is random, so no other roll moves.
func burst(parent: Node, at: Vector3, time: float) -> void:
	# Not a ToyModel, which would join the bits into one mesh: each moves by itself.
	var bits := Node3D.new()
	bits.name = "BoxBits"
	parent.add_child(bits)
	bits.global_position = at
	for bit: Array in BITS:
		var part := ToyPart.box(BIT_SIZE, TAPE_COLOR if bit[2] else _card_color)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.add_child(part)
	var fly := func(share: float) -> void:
		for i in BITS.size():
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * float(BITS[i][0]))
			var part := bits.get_child(i) as Node3D
			part.position = out * float(BITS[i][1]) * sqrt(share) + Vector3.UP * BIT_RISE * sin(share * PI)
			part.basis = Basis(out.cross(Vector3.UP), TAU * share).scaled(Vector3.ONE * maxf(1.0 - share * share, 0.01))
	fly.call(0.0)
	var tween := bits.create_tween()
	tween.tween_method(fly, 0.0, 1.0, time)
	tween.tween_callback(bits.queue_free)


## What [param texture] is drawn with wherever it's stuck on a box (shared).
static func sticker_material(texture: Texture2D) -> StandardMaterial3D:
	if not _materials.has(texture):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		material.albedo_texture = texture
		_materials[texture] = material
	return _materials[texture]


func _process(delta: float) -> void:
	var turn := _box.global_basis
	if not _can_follow(turn):
		_following = false
		_snap = false
		if _growing > 0.0:
			_growing = 0.0
			_place()
		return
	var ahead := _screen_up()
	if _following and _turning <= 0.0 and _growing <= 0.0 and turn == _last_turn and ahead == _last_ahead:
		return
	_last_turn = turn
	_last_ahead = ahead
	var side := _side if _following else _side_up(turn)
	var lying := turn.orthonormalized() * _side_basis(side)
	var upright := atan2(-lying.x.dot(ahead), -lying.z.dot(ahead))
	if not _following:
		_following = true
		# On another side it grows there instead of turning.
		_growing = turn_time if side != _side and not _snap else 0.0
		_turning = turn_time if side == _side and not _snap else 0.0
		_off = wrapf(_angle - upright, -PI, PI)
		_side = side
		_snap = false
	# Only what it was off by is eased, so it doesn't trail behind a turning elf.
	_turning = maxf(_turning - delta, 0.0)
	_growing = maxf(_growing - delta, 0.0)
	_angle = upright + (_off * smoothstep(0.0, turn_time, _turning) if _turning > 0.0 else 0.0)
	_place()


## Puts the sticker on its side, turned round by _angle.
func _place() -> void:
	basis = _side_basis(_side) * Basis(Vector3.UP, _angle)
	var axis := _side.abs().max_axis_index()
	_sticker.position.y = (_high[axis] if _side[axis] > 0.0 else -_low[axis]) + STICKER_GAP
	var fit := 1.0
	if axis != Vector3.AXIS_Y:
		var room := minf(_size.y, _size.z if axis == Vector3.AXIS_X else _size.x)
		fit = minf(room * STICKER_SHARE / (_sticker.mesh as QuadMesh).size.x, 1.0)
	var grown := smoothstep(0.0, turn_time, turn_time - _growing) if _growing > 0.0 else 1.0
	_sticker.scale = Vector3.ONE * maxf(fit * grown, 0.001)


## Which of the box's sides is up, with the box turned by [param turn].
static func _side_up(turn: Basis) -> Vector3:
	var up := turn.orthonormalized().inverse() * Vector3.UP
	var axis := up.abs().max_axis_index()
	var side := Vector3.ZERO
	side[axis] = signf(up[axis])
	return side


## What turns the top of the box to face [param side].
static func _side_basis(side: Vector3) -> Basis:
	if side.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, side))


## Whether the box, turned by [param turn], is lying still enough on one of its
## sides for the sticker to be kept the right way up.
func _can_follow(turn: Basis) -> bool:
	if _package.is_flying():
		return false
	var side := _side if _following else _side_up(turn)
	var up := turn.orthonormalized() * side
	if _following:
		return up.y > cos(deg_to_rad(TUMBLING_LEAN))
	return up.y > cos(deg_to_rad(UPRIGHT_LEAN)) \
			and (_package.freeze or _package.angular_velocity.length() < STEADY_SPIN)


## The way along the ground that's up on screen.
func _screen_up() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.FORWARD
	var ahead := -camera.global_basis.z
	if absf(ahead.y) > 0.999:
		# Looking straight down.
		ahead = camera.global_basis.y
	return Vector3(ahead.x, 0.0, ahead.z).normalized()


## The whole box as one mesh, drawn with ToyJoin.material().
static func _box_mesh(size: Vector3, grown: float, card: Color, flaps: Color, taped: bool) -> ArrayMesh:
	var key := [size, grown, card, flaps, taped]
	if not _boxes.has(key):
		var shape_key := [size, grown, taped]
		if not _shapes.has(shape_key):
			var model := Node3D.new()
			_add_parts(model, size, grown)
			if taped:
				_add_tape(model, size, grown)
			_shapes[shape_key] = ToyJoin.join(model).mesh as ArrayMesh
			model.free()
		_boxes[key] = _painted(_shapes[shape_key], card, flaps)
	return _boxes[key]


static func _add_parts(to: Node3D, size: Vector3, grown: float) -> void:
	var tall := size.y - FLAPS_ROOM
	var top := size.y * 0.5 - FLAPS_ROOM
	to.add_child(ToyPart.box(Vector3(size.x, tall, size.z), CARD_KEY, Vector3(0, top - tall * 0.5, 0),
			Vector3.ZERO, 0.03, 0.3))
	# Dark, seen between the flaps.
	to.add_child(ToyPart.box(Vector3(size.x - 0.02, 0.02, size.z - 0.02), GAP_COLOR, Vector3(0, top, 0),
			Vector3.ZERO, 0.008, 0.0))
	# Two flaps that don't quite meet, one a bit lifted.
	for side: int in [-1, 1]:
		var lift := 0.034 if side > 0 else 0.022
		to.add_child(ToyPart.box(Vector3(size.x + 0.015, 0.03, size.z * 0.485), FLAP_KEY,
				Vector3(0, top + lift, side * size.z * 0.258), Vector3(3.5 * side, 0, 0), 0.012, 0.0))
	to.add_child(ToyPart.box(Vector3(size.x + BAND_OUT * 2.0, size.y * BAND_SHARE, size.z + BAND_OUT * 2.0), BAND_KEY,
			Vector3(0, -size.y * BAND_BELOW, 0), Vector3.ZERO, 0.012, 0.1))


## The fragile tape round the box and over it, and the labels.
static func _add_tape(to: Node3D, size: Vector3, grown: float) -> void:
	# Over the band, and as much larger than the card picture as the box is.
	grown *= size.y / (Package.ITEM_SIZE.y * grown)
	var wide := 0.13 * grown
	to.add_child(ToyPart.box(Vector3(size.x + 0.05, wide, size.z + 0.05), TAPE_COLOR, Vector3(0, 0.02 * grown, 0),
			Vector3.ZERO, 0.01, 0.0))
	to.add_child(ToyPart.box(Vector3(wide, size.y + 0.05, size.z + 0.06), TAPE_COLOR, Vector3.ZERO,
			Vector3.ZERO, 0.01, 0.0))
	for side: int in [-1, 1]:
		var front := size.z * 0.5 + 0.035
		to.add_child(ToyPart.box(Vector3(0.3 * grown, 0.3 * grown, 0.02), LABEL_COLOR,
				Vector3(0, 0.02 * grown, side * front), Vector3.ZERO, 0.008, 0.0))
		for crack: Array in CRACKS:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for point: Vector2 in crack:
				points.append(Vector3(point.x * side * grown, (point.y + 0.02) * grown, side * (front + 0.01)))
				radii.append(0.014 * grown)
			ToyPart.add_limb(to, points, radii, CRACK_COLOR)


## A copy of [param shape] in these colours. Painting is much quicker than
## building, and there's a new pair of colours for every item and address.
static func _painted(shape: ArrayMesh, card: Color, flaps: Color) -> ArrayMesh:
	var arrays := shape.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var paints := {CARD_KEY: card, FLAP_KEY: flaps, BAND_KEY: flaps.darkened(BAND_DARKER)}
	for i in colors.size():
		colors[i] = paints.get(colors[i], colors[i])
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# The outline only follows the shape, so every colour can share it.
	mesh.set_meta(OutlineMesh.CACHE, OutlineMesh.of(shape))
	return mesh

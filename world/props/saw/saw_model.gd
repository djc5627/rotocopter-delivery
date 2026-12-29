class_name SawModel
extends Node3D
## The look of the TreeSaw it's in: a chunky bow saw, a bent wooden bow with a handle at
## each end of a pale blade with big teeth.
##
## At rest it leans on a chopping block, which stays where it is when the saw goes. On a
## tree it lies across the trunk, the bow towards the camera, sliding to and fro with
## puffs of sawdust. Stopped, it lies still beside the stump. When its TreeSaw moves, it hops
## over there. While that's off, none of it shows, the block neither.

const BLADE_COLOR := Color(0.93, 0.94, 0.9)
const TOOTH_COLOR := Color(0.8, 0.82, 0.8)
const BOW_COLOR := Color(0.9, 0.36, 0.26)
const HANDLE_COLOR := Color(0.99, 0.82, 0.4)
const DUST_COLOR := Color(1.0, 0.9, 0.66)
## Half the blade's length, in m, how far the bow reaches from it, and how many teeth.
const HALF_BLADE := 0.5
const BOW_REACH := 0.5
const TEETH := 7
const PUFFS := 6
## Where the saw is, leaning on the block, from the block's foot.
const LEANING := Vector3(0.0, 0.17, 0.56)

## How far it slides to each side as it cuts, in m, and how often a second.
@export_range(0.0, 1.0, 0.01) var slide := 0.17
@export_range(0.0, 10.0, 0.1) var strokes := 1.7
## Seconds a hop to another place takes, and its height in m.
@export_range(0.05, 3.0, 0.05) var hop_time := 0.4
@export_range(0.0, 4.0, 0.05) var hop_height := 1.3

var _saw: Node3D
var _block: Node3D
var _dust: Array[ToyPart] = []
var _time := 0.0
## Where it was, in the world, when the TreeSaw last moved, and seconds since (below 0: not
## hopping).
var _from := Vector3.ZERO
var _hopped := -1.0
var _was_at := Vector3.ZERO


func _ready() -> void:
	_block = Node3D.new()
	_block.name = "Block"
	add_child(_block)
	_add_block()
	_saw = Node3D.new()
	_saw.name = "Saw"
	add_child(_saw)
	_add_saw()
	for i in PUFFS:
		var puff := ToyPart.ball(0.09, DUST_COLOR)
		puff.name = "Dust%d" % (i + 1)
		puff.shade = 0.0
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.visible = false
		add_child(puff)
		_dust.append(puff)
	_saw.transform = _leaning()
	_was_at = global_position
	# The saw goes off without it.
	var at := _block.global_transform
	_block.top_level = true
	_block.global_transform = at


func _process(delta: float) -> void:
	var owner_saw := get_parent() as TreeSaw
	if owner_saw == null:
		return
	_time += delta
	if not global_position.is_equal_approx(_was_at):
		_from = _saw.global_position
		_was_at = global_position
		_hopped = 0.0
	var cutting := owner_saw.is_cutting()
	var pose := _leaning() if owner_saw.tree() == null else _lying(cutting)
	if _hopped >= 0.0:
		_hopped += delta
		var done := clampf(_hopped / hop_time, 0.0, 1.0)
		pose.origin = to_local(_from.lerp(to_global(pose.origin), smoothstep(0.0, 1.0, done)))
		pose.origin.y += hop_height * 4.0 * done * (1.0 - done)
		if done >= 1.0:
			_hopped = -1.0
	_saw.transform = pose
	_show_dust(cutting and _hopped < 0.0)


## True while it slides to and fro, for tests.
func is_sliding() -> bool:
	return _dust[0].visible


## Where the saw itself is seen (world).
func saw_place() -> Vector3:
	return _saw.global_position


func _leaning() -> Transform3D:
	# The blade on the ground in front, the bow up over the block.
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(40.0)) * Basis(Vector3.UP, PI), LEANING)


func _lying(cutting: bool) -> Transform3D:
	var along := sin(_time * TAU * strokes) * slide if cutting else 0.0
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(along, 0.12, 0.0))


## Puffs from where the blade meets the trunk, out to the camera's side and down.
func _show_dust(on: bool) -> void:
	for i in _dust.size():
		var puff := _dust[i]
		puff.visible = on
		if not on:
			continue
		var fly := fposmod(_time * 1.6 + float(i) / PUFFS, 1.0)
		var side := RoughWood.crooked(i, 3)
		puff.position = Vector3(side * (0.15 + 0.4 * fly), 0.15 + 0.9 * fly * (1.0 - fly) - 0.2 * fly, 0.05 + 0.55 * fly)
		puff.scale = Vector3.ONE * (1.1 - 0.8 * fly)


## The blade along X at the middle, its teeth to -Z and the bow to +Z.
func _add_saw() -> void:
	_saw.add_child(ToyPart.box(Vector3(HALF_BLADE * 2.0, 0.06, 0.13), BLADE_COLOR, Vector3.ZERO, Vector3.ZERO, 0.02))
	for i in TEETH:
		var x := lerpf(-HALF_BLADE + 0.09, HALF_BLADE - 0.09, float(i) / (TEETH - 1))
		_saw.add_child(ToyPart.box(Vector3(0.1, 0.055, 0.1), TOOTH_COLOR, Vector3(x, 0, -0.065),
				Vector3(0, 45, 0), 0.01))
	ToyPart.add_limb(_saw, PackedVector3Array([Vector3(-HALF_BLADE, 0, 0), Vector3(-HALF_BLADE * 0.96, 0, BOW_REACH * 0.55),
			Vector3(-HALF_BLADE * 0.55, 0, BOW_REACH * 0.95), Vector3(0, 0, BOW_REACH * 1.05),
			Vector3(HALF_BLADE * 0.55, 0, BOW_REACH * 0.95), Vector3(HALF_BLADE * 0.96, 0, BOW_REACH * 0.55),
			Vector3(HALF_BLADE, 0, 0)]), PackedFloat32Array([0.06, 0.06, 0.065, 0.07, 0.065, 0.06, 0.06]), BOW_COLOR)
	for side: int in [-1, 1]:
		_saw.add_child(ToyPart.tube(Vector3(side * HALF_BLADE, 0, -0.13), Vector3(side * HALF_BLADE, 0, 0.1),
				0.085, 0.075, HANDLE_COLOR))
	ToyJoin.join(_saw)


## A stump of a log to lean on.
func _add_block() -> void:
	_block.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.33, 0), Vector2(0.29, 0.08), Vector2(0.28, 0.4),
			Vector2(0.25, 0.44), Vector2(0, 0.44)], Color(0.56, 0.37, 0.25)))
	_block.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(0.23, 0), Vector2(0, 0.02)], Color(0.95, 0.8, 0.56),
			Vector3(0, 0.44, 0)))
	_block.add_child(ToyPart.ring(0.12, 0.025, Color(0.84, 0.64, 0.42), Vector3(0, 0.45, 0)))
	ToyJoin.join(_block)

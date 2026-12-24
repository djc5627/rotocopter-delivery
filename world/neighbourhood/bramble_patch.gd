@tool
class_name BramblePatch
extends Node3D
## A patch of ground overgrown with brambles: low, fat, dark green mounds with thick
## thorny canes looping over them and a few pale flowers. Looks only, no collision.
##
## The mounds fill size (x by z), centred on the origin, which is on the ground, in
## crooked rows. There are a few kinds, each drawn as one mesh that its copies share, and
## where each stands comes from its number, not a random roll, so nothing else's rolls
## shift. Generated nodes are internal and ownerless, so they're never saved into the
## scene; they're rebuilt when an export changes.

## How much ground the mounds stand on (x by z), in m.
@export var size := Vector2(9.0, 6.0):
	set(value):
		size = value
		_queue_rebuild()
## About how far apart the mounds stand, in m.
@export_range(0.5, 5.0, 0.05) var spacing := 1.45:
	set(value):
		spacing = value
		_queue_rebuild()

const KINDS := 4
const LEAF := Color(0.17, 0.36, 0.25)
const CANE := Color(0.36, 0.2, 0.27)
const THORN := Color(0.93, 0.84, 0.68)
const FLOWER := Color(0.97, 0.87, 0.92)
const FLOWER_MIDDLE := Color(0.95, 0.76, 0.34)
## Each mound's lumps: where its middle is (as a share of the mound) and how big (m).
const LUMPS := [
	[Vector3(0, 0.22, 0), 0.68], [Vector3(0.55, 0.12, 0.2), 0.5], [Vector3(-0.5, 0.14, 0.26), 0.52],
	[Vector3(0.1, 0.1, -0.55), 0.5], [Vector3(-0.12, 0.08, 0.62), 0.42],
]

var _generated: Node3D
var _rebuild_queued := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	# Exports are set before _ready when the scene loads; _ready builds then.
	if _rebuild_queued or not is_node_ready():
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
	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)
	var columns := maxi(1, roundi(size.x / spacing))
	var rows := maxi(1, roundi(size.y / spacing))
	var step := Vector2(size.x / columns, size.y / rows)
	for i in columns * rows:
		var row := floori(float(i) / columns)
		var mound := _mound(posmod(i * 7 + row, KINDS))
		# Every other row is half a step along.
		var shift := 0.25 if row % 2 == 1 else -0.25
		mound.position = Vector3((i % columns + 0.5 + shift + RoughWood.crooked(i, 1) * 0.12) * step.x - size.x * 0.5,
				0, (row + 0.5 + RoughWood.crooked(i, 2) * 0.16) * step.y - size.y * 0.5)
		mound.rotation.y = RoughWood.crooked(i, 3) * PI
		mound.scale = Vector3.ONE * (1.0 + RoughWood.crooked(i, 4) * 0.16)
		_generated.add_child(mound)


## A mound of kind [param kind] (0 to KINDS - 1), about 1.7 m across and 1 m tall.
func _mound(kind: int) -> Node3D:
	var mound := Node3D.new()
	for i in LUMPS.size():
		var lump: Array = LUMPS[i]
		var tone := RoughWood.crooked(kind * 11 + i, 5)
		var ball := ToyPart.ball(lump[1], LEAF.lightened(maxf(tone, 0.0) * 0.1).darkened(maxf(-tone, 0.0) * 0.12),
				lump[0], Vector3(1, 0.86 + tone * 0.1, 1), 0.4)
		ball.segments = 14
		mound.add_child(ball)
	for i in 3:
		_add_cane(mound, kind * 5 + i, TAU * (i + 0.4 * RoughWood.crooked(kind, i)) / 3.0)
	# Not on every kind: a few flowers in all.
	if kind % 2 == 0:
		for i in 2:
			_add_flower(mound, Vector3(0.34 - 0.75 * i, 0.72 - 0.16 * i, 0.34 + 0.16 * i))
	if not Engine.is_editor_hint():
		ToyJoin.join(mound)
	return mound


## A thick cane looping over the mound the way [param turn] (rad) points, with thorns.
func _add_cane(mound: Node3D, i: int, turn: float) -> void:
	var holder := Node3D.new()
	holder.rotation.y = turn
	mound.add_child(holder)
	var from := Vector3(-0.55, 0.3, 0.12)
	var bend := Vector3(0.1, 1.75 + RoughWood.crooked(i, 6) * 0.2, 0.2)
	var to := Vector3(1.0, 0.0, 0.3)
	ToyPart.add_curve(holder, from, bend, to, 0.075, 0.05, CANE, 8)
	for n in 4:
		var t := 0.24 + n * 0.19
		var at := from.lerp(bend, t).lerp(bend.lerp(to, t), t)
		var side := 1.0 if n % 2 == 0 else -1.0
		var out := Vector3(0.05, 0.16, side * 0.12)
		holder.add_child(ToyPart.tube(at, at + out, 0.05, 0.004, THORN, 0.0, 6))


func _add_flower(mound: Node3D, at: Vector3) -> void:
	for i in 5:
		var petal := ToyPart.ball(0.085, FLOWER, at + Vector3(cos(TAU * i / 5.0), 0.1, sin(TAU * i / 5.0)) * 0.1,
				Vector3(1, 0.5, 1), 0.0)
		petal.segments = 8
		mound.add_child(petal)
	var middle := ToyPart.ball(0.06, FLOWER_MIDDLE, at + Vector3.UP * 0.04, Vector3.ONE, 0.0)
	middle.segments = 8
	mound.add_child(middle)

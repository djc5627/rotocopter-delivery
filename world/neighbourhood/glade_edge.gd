@tool
class_name GladeEdge
extends Node3D
## What grows round the firefly glade: tall round ferns and tree stumps with glowing
## mushrooms, along the edge of size (x by z, centred on the origin, which is on the
## ground), so the middle stays open. Looks only, no collision.
##
## Those at the back are full size and the ones along the front low, so they hide
## nothing. There are a few kinds, each drawn as one mesh that its copies share, and
## where each stands comes from its number, not a random roll, as BramblePatch's do.
## Generated nodes are internal and ownerless, so they're never saved into the scene;
## they're rebuilt when an export changes.

## The ground they stand round (x by z), in m.
@export var size := Vector2(9.0, 6.5):
	set(value):
		size = value
		_queue_rebuild()
## About how far apart they stand, in m.
@export_range(0.5, 5.0, 0.05) var spacing := 1.25:
	set(value):
		spacing = value
		_queue_rebuild()
## Where nothing grows, on the ground from the origin (x, z), and how far round that (m):
## the ways in from the bridges.
@export var gaps: Array[Vector2] = []:
	set(value):
		gaps = value
		_queue_rebuild()
@export_range(0.0, 5.0, 0.05) var gap_radius := 1.5:
	set(value):
		gap_radius = value
		_queue_rebuild()
## How big the front row is, as a share of the back one.
@export_range(0.1, 1.0, 0.01) var front_scale := 0.6:
	set(value):
		front_scale = value
		_queue_rebuild()

const FERN_KINDS := 2
const FROND := Color(0.2, 0.55, 0.42)
const FROND_TIP := Color(0.42, 0.74, 0.5)
const BARK := Color(0.36, 0.27, 0.28)
const CUT := Color(0.72, 0.58, 0.46)
const STEM := Color(0.86, 0.96, 0.88)
const GLOW := Color(0.45, 0.98, 0.88)
const GLOW_SPOT := Color(0.88, 1.0, 0.94)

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
	var around := (size.x + size.y) * 2.0
	var count := maxi(4, roundi(around / spacing))
	for i in count:
		var at := _on_edge((i + RoughWood.crooked(i, 1) * 0.2) * around / count)
		if gaps.any(func(gap: Vector2) -> bool: return gap.distance_to(at) < gap_radius):
			continue
		# Every third is a stump.
		var plant := _stump(floori(i / 3.0) % 2) if i % 3 == 1 else _fern(i % FERN_KINDS)
		plant.position = Vector3(at.x + RoughWood.crooked(i, 2) * 0.2, 0, at.y + RoughWood.crooked(i, 3) * 0.2)
		plant.rotation.y = RoughWood.crooked(i, 4) * (0.6 if i % 3 == 1 else PI)
		var near := inverse_lerp(-size.y * 0.5, size.y * 0.5, at.y)
		plant.scale = Vector3.ONE * (1.25 if i % 3 == 1 else 1.0) * lerpf(1.0, front_scale, near) * (1.0 + RoughWood.crooked(i, 5) * 0.14)
		_generated.add_child(plant)


## The point [param along] (m) round the edge, from its back left corner.
func _on_edge(along: float) -> Vector2:
	var half := size * 0.5
	along = fposmod(along, (size.x + size.y) * 2.0)
	if along < size.x:
		return Vector2(along - half.x, -half.y)
	along -= size.x
	if along < size.y:
		return Vector2(half.x, along - half.y)
	along -= size.y
	if along < size.x:
		return Vector2(half.x - along, half.y)
	return Vector2(-half.x, half.y - (along - size.x))


## A fern about 1.3 m tall: fat fronds curling over at the top, out of one middle.
func _fern(kind: int) -> Node3D:
	var fern := Node3D.new()
	var fronds := 7 + kind
	for i in fronds:
		var turn := TAU * (i + 0.3 * RoughWood.crooked(i, 6 + kind)) / fronds
		var out := Vector3(sin(turn), 0, cos(turn))
		var tall := 1.0 + RoughWood.crooked(i, 8 + kind) * 0.22
		var from := Vector3(0, 0.05, 0) + out * 0.05
		var bend := out * 0.3 + Vector3.UP * 1.55 * tall
		var to := out * 0.86 + Vector3.UP * 0.62 * tall
		ToyPart.add_curve(fern, from, bend, to, 0.075, 0.05, FROND, 7)
		# The curled tip, and round leaves down both sides.
		var tip := ToyPart.ball(0.13, FROND_TIP, to, Vector3(1, 0.9, 1), 0.1)
		tip.segments = 10
		fern.add_child(tip)
		var across := out.cross(Vector3.UP)
		for n in 3:
			var t := 0.45 + 0.2 * n
			var at := from.lerp(bend, t).lerp(bend.lerp(to, t), t)
			for way: int in [-1, 1]:
				var leaf := ToyPart.ball(0.12 - 0.012 * n, FROND.lightened(0.08 * n), at + across * way * 0.11,
						Vector3(1, 0.6, 1), 0.1)
				leaf.segments = 8
				fern.add_child(leaf)
	if not Engine.is_editor_hint():
		ToyJoin.join(fern)
	return fern


## A stump with a clump of glowing mushrooms on top and one at its foot.
func _stump(kind: int) -> Node3D:
	var stump := Node3D.new()
	var tall := 0.5 + 0.16 * kind
	stump.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.42, 0.0), Vector2(0.33, 0.1), Vector2(0.3, tall - 0.03),
			Vector2(0.28, tall)]), BARK, Vector3.ZERO, Vector3.ZERO, 0.25, 16, 0.07, 6))
	stump.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.25, tall - 0.02), Vector2(0.25, tall + 0.012)]), CUT,
			Vector3.ZERO, Vector3.ZERO, 0.0, 16))
	_add_mushroom(stump, Vector3(-0.08, tall, 0.0), 1.0)
	_add_mushroom(stump, Vector3(0.17, tall, 0.1), 0.62)
	_add_mushroom(stump, Vector3(0.36 - 0.8 * kind, 0.0, 0.32), 0.8)
	if not Engine.is_editor_hint():
		ToyJoin.join(stump)
	return stump


func _add_mushroom(to: Node3D, at: Vector3, share: float) -> void:
	to.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.07, -0.02) * share, Vector2(0.055, 0.24) * share]), STEM,
			at, Vector3.ZERO, 0.0, 10))
	to.add_child(ToyPart.lathe(PackedVector2Array([Vector2(0.05, 0.2) * share, Vector2(0.2, 0.19) * share,
			Vector2(0.21, 0.24) * share, Vector2(0.15, 0.35) * share, Vector2(0.0, 0.41) * share]), GLOW,
			at, Vector3.ZERO, 0.0, 16))
	for i in 4:
		var turn := TAU * i / 4.0 + 0.5
		var spot := ToyPart.ball(0.035 * share, GLOW_SPOT, at + Vector3(sin(turn) * 0.13, 0.33, cos(turn) * 0.13) * share,
				Vector3(1, 0.6, 1), 0.0)
		spot.segments = 8
		to.add_child(spot)

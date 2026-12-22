@tool
class_name Bridge
extends Node3D
## A rough plank bridge for board layouts: a deck across a creek, flush with the
## ground, with a post at each corner, no collision and no ramps. Elves and the board thief on it get
## no push from the water (Creek asks covers()); loose packages under it still
## drift.
##
## Local space: the deck spans along X (length), so with no rotation it
## crosses a Creek that has none (a creek flows along its Z); it's width wide
## along Z, centred on the origin, which is on the ground. The planks run
## across the span, from side to side. Generated nodes are internal and
## ownerless, so they're never saved into the scene; they're rebuilt when an
## export changes. In group "bridges" (not in the editor).

## How far the deck spans, across the creek, in m.
@export_range(0.2, 20.0, 0.05) var length := 2.4:
	set(value):
		length = value
		_queue_rebuild()
## How wide the deck is, along the creek, in m.
@export_range(0.2, 10.0, 0.05) var width := 1.4:
	set(value):
		width = value
		_queue_rebuild()

## The middle of the planks above the origin, and how thick they are, in m. Their
## top is just above the creek's water.
const DECK_HEIGHT := 0.025
const PLANK_THICKNESS := 0.07
## About how much of the span each plank takes, and the gap between them (m).
const PLANK_PITCH := 0.3
const PLANK_GAP := 0.035
## The logs along the deck's sides: how thick, and how far in from the edge (m).
const LOG_RADIUS := 0.07
const LOG_INSET := 0.14
## The corner posts: how tall and thick, and how far out from the deck's sides, so
## nothing stands where elves walk (m).
const POST_HEIGHT := 0.4
const POST_RADIUS := 0.125
const POST_OUT := 0.08

var _generated: Node3D
var _rebuild_queued := false


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"bridges")


## True if [param point] (world) is over the deck (flat; height ignored).
func covers(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= length * 0.5 and absf(local.z) <= width * 0.5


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
		_generated = null

	_generated = Node3D.new()
	_generated.name = "Generated"
	# Internal and ownerless: hidden from the scene dock, never saved.
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)

	for side: int in [-1, 1]:
		var z := side * (width * 0.5 - LOG_INSET)
		_generated.add_child(ToyPart.tube(Vector3(-length * 0.5 - 0.06, 0, z), Vector3(length * 0.5 + 0.06, 0, z),
				LOG_RADIUS, LOG_RADIUS, RoughWood.BARK))
	var count := maxi(1, roundi(length / PLANK_PITCH))
	var pitch := length / count
	for i in count:
		RoughWood.add_plank(_generated, i, Vector3(maxf(pitch - PLANK_GAP, 0.02), PLANK_THICKNESS, width),
				Vector3(-length * 0.5 + pitch * (i + 0.5), DECK_HEIGHT, 0), LOG_INSET)
	# A hole mended with a new board.
	_generated.add_child(ToyPart.box(Vector3(pitch * 2.0, 0.035, 0.24), RoughWood.PALE,
			Vector3(length * 0.13, 0.07, width * 0.12), Vector3(0, 14, 0), 0.016, 0.1))
	for end: int in [-1, 1]:
		for side: int in [-1, 1]:
			RoughWood.add_post(_generated, Vector3(end * (length * 0.5 - 0.1), 0, side * (width * 0.5 + POST_OUT)),
					POST_HEIGHT + 0.06 * RoughWood.crooked(end + 2 * side, 5), POST_RADIUS,
					Vector3(side * 2.4, 0, end * -2.2), true)
	if not Engine.is_editor_hint():
		ToyJoin.join(_generated)

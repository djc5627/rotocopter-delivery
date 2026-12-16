@tool
class_name Bridge
extends Node3D
## A plank bridge for board layouts: a deck across a creek, flush with the
## ground, with no collision and no ramps. Elves and the board thief on it get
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

## Top of the deck above the origin, in m (above the creek's water).
const DECK_TOP := 0.05
const PLANK_THICKNESS := 0.04
## Planks per metre of span, and the gap between them (m).
const PLANKS_PER_METRE := 5.0
const PLANK_GAP := 0.03
const PLANK_COLOR := Color(0.58, 0.42, 0.28)
const BEAM_COLOR := Color(0.42, 0.3, 0.2)
const BEAM_WIDTH := 0.1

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

	var plank_material := _material(PLANK_COLOR)
	var count := maxi(1, roundi(length * PLANKS_PER_METRE))
	var pitch := length / count
	var plank := BoxMesh.new()
	plank.size = Vector3(maxf(pitch - PLANK_GAP, 0.02), PLANK_THICKNESS, width)
	for i in count:
		var mi := MeshInstance3D.new()
		mi.name = "Plank%d" % i
		mi.mesh = plank
		mi.material_override = plank_material
		mi.position = Vector3(-length * 0.5 + pitch * (i + 0.5), DECK_TOP - PLANK_THICKNESS * 0.5, 0)
		_generated.add_child(mi)

	# Two beams along the span, at the deck's edges.
	var beam := BoxMesh.new()
	beam.size = Vector3(length, PLANK_THICKNESS, BEAM_WIDTH)
	var beam_material := _material(BEAM_COLOR)
	for sign_z: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.name = "Beam" + ("Back" if sign_z < 0 else "Front")
		mi.mesh = beam
		mi.material_override = beam_material
		mi.position = Vector3(0, DECK_TOP + PLANK_THICKNESS * 0.5 - 0.01, sign_z * (width * 0.5 - BEAM_WIDTH * 0.5))
		_generated.add_child(mi)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material

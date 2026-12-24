@tool
class_name Barricade
extends Node3D
## Rough planks nailed crooked across two posts, to shut a bridge. Looks only, no
## collision. It stands along X, width wide, centred on the origin, which is on the
## ground. Generated nodes are internal and ownerless, so they're never saved into the scene.

## How wide the way it shuts is, in m.
@export_range(0.5, 10.0, 0.05) var width := 1.5:
	set(value):
		width = value
		if is_node_ready():
			_rebuild()

const POST_HEIGHT := 0.95
const POST_RADIUS := 0.1
const PLANK_SIZE := Vector2(0.25, 0.07)
## Each plank's height (m) and tilt (degrees).
const PLANKS := [[0.3, 5.0], [0.62, -7.0], [0.5, 24.0]]

var _generated: Node3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if _generated:
		remove_child(_generated)
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated, false, Node.INTERNAL_MODE_FRONT)
	for side: int in [-1, 1]:
		RoughWood.add_post(_generated, Vector3(side * width * 0.5, 0, 0), POST_HEIGHT, POST_RADIUS,
				Vector3(0, 0, side * -3.0), true)
	for i in PLANKS.size():
		# Its flat side faces along Z.
		var plank := Node3D.new()
		plank.position = Vector3(0, PLANKS[i][0], POST_RADIUS + PLANK_SIZE.y * (0.5 + i))
		plank.basis = Basis(Vector3.BACK, deg_to_rad(PLANKS[i][1])) * Basis(Vector3.RIGHT, PI * 0.5)
		RoughWood.add_plank(plank, i, Vector3(width + 0.35, PLANK_SIZE.y, PLANK_SIZE.x), Vector3.ZERO, 0.16)
		_generated.add_child(plank)
	if not Engine.is_editor_hint():
		ToyJoin.join(_generated)

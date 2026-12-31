class_name PassingStrip
extends Node3D
## Scenery that repeats along X without end: one stretch of it, [member period] m long, drawn
## as many times as it takes to cover the widest screen. slide() moves the copies along as
## the view passes, each jumping to the front once it's well behind.

## How many copies. The view is always in the third, so there are two stretches behind its
## middle and at least one ahead.
const COPIES := 4

## How long the stretch is (m).
var period := 20.0
## How fast it passes: 1 is as fast as the ground, and 0 never does.
var speed := 1.0
## Every instance in one copy, from its start: a headless run's renderer doesn't keep a
## MultiMesh's own. One list for each add().
var placed: Array[Array] = []

var _copies: Array[Node3D] = []


func _init(new_period: float, new_speed: float) -> void:
	period = new_period
	speed = new_speed
	for i in COPIES:
		var copy := Node3D.new()
		add_child(copy)
		_copies.append(copy)


## Adds [param mesh] at each of [param places], with X from 0 to the period.
func add(mesh: Mesh, material: Material, places: Array[Transform3D]) -> void:
	placed.append(places)
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
	for copy in _copies:
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = all
		drawn.material_override = material
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.add_child(drawn)


## Moves the scenery to [param shift] (m along X), with the copies round [param middle],
## where the view is.
func slide(shift: float, middle: float) -> void:
	var here := floorf((middle - shift) / period)
	for i in COPIES:
		_copies[i].position.x = shift + (here + i - 2) * period


## From where to where along X the copies reach (m), in this node's space.
func reach() -> Vector2:
	return Vector2(_copies[0].position.x, _copies[-1].position.x + period)

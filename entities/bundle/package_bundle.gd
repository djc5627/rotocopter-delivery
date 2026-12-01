@tool
class_name PackageBundle
extends Area3D
## A stack of packages lying on the road. Riding the cart through it adds
## [member count] packages to the cart's supply.
##
## Placed by the Chunk like characters: road_distance metres along the path,
## lateral metres to the right of its centre (negative is left). Once
## collected it's hidden until respawn() (each new lap). Put them
## where they're worth going for: out at the road's edge, or just past a
## bystander you'd have to dodge or ram.

## Emitted when the in-editor placement changes, so the chunk re-places it.
signal placement_changed
## Emitted when the cart collects the bundle.
signal collected(count: int)

## Packages it holds.
@export_range(1, 20) var count := 3
## Metres along the chunk's path.
@export_range(0.0, 1000.0, 0.5) var road_distance := 20.0:
	set(value):
		road_distance = value
		placement_changed.emit()
## Metres to the right of the path's centre (negative is left). The cart
## reaches about half the road width minus its edge margin.
@export_range(-10.0, 10.0, 0.05) var lateral := 0.0:
	set(value):
		lateral = value
		placement_changed.emit()

@export_group("Look")
## Height it floats at above the road, in metres.
@export_range(0.0, 3.0, 0.05) var hover := 0.45
## How far it bobs up and down, in metres.
@export_range(0.0, 1.0, 0.01) var bob_height := 0.12
## Bobs per second.
@export_range(0.0, 5.0, 0.05) var bob_speed := 0.8
## Turns per second.
@export_range(0.0, 2.0, 0.05) var spin_speed := 0.25
## Seconds it takes to pop and vanish when collected.
@export_range(0.05, 1.0, 0.05) var collect_time := 0.25

var _phase := 0.0
var _taken := false
var _tween: Tween

@onready var _visual: Node3D = $Visual


func _ready() -> void:
	_phase = randf() * TAU
	if not Engine.is_editor_hint():
		area_entered.connect(_on_area_entered)


func is_taken() -> bool:
	return _taken


func _process(delta: float) -> void:
	_phase += delta * TAU * bob_speed
	_visual.position.y = hover + sin(_phase) * bob_height
	_visual.rotate_y(TAU * spin_speed * delta)


func _on_area_entered(area: Area3D) -> void:
	if _taken:
		return
	var cart := area.get_parent() as CartController
	var thrower := cart.get_node_or_null("Thrower") as Thrower if cart else null
	if thrower == null:
		return
	_taken = true
	set_deferred(&"monitoring", false)
	thrower.collect(count, _visual.global_position)
	collected.emit(count)
	_tween = create_tween()
	_tween.tween_property(_visual, "scale", Vector3.ONE * 1.4, collect_time * 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_visual, "scale", Vector3.ONE * 0.01, collect_time * 0.65) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_visual.hide)


## Puts a collected bundle back on the road, ready to collect again.
func respawn() -> void:
	if not _taken:
		return
	if _tween:
		_tween.kill()
	_taken = false
	_visual.scale = Vector3.ONE
	_visual.show()
	set_deferred(&"monitoring", true)

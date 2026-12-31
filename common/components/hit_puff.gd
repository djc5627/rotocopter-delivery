class_name HitPuff
extends Node3D
## The dust knocked up where a pest was hit, or a crate or a copter's part comes down: a
## few small round puffs, low to the
## ground, that spread out from round its body, swell, shrink away and are gone.
## It frees itself.
##
## Not a ToyModel, which would join the puffs into one mesh: each moves by itself.
## Nothing about it is random, so it never shifts the game's random numbers.

## Each puff's way out from the middle, in turns from the way of the hit. Uneven, so
## it doesn't look like a pattern.
const TURNS: Array[float] = [0.07, 0.25, 0.46, 0.64, 0.86]
## Each puff's size, as a share of the biggest.
const SIZES: Array[float] = [0.7, 1.0, 0.65, 0.9, 0.8]
## How far out each puff gets, as a share of the farthest.
const REACHES: Array[float] = [0.9, 1.0, 0.85, 1.0, 0.92]
## How far out the puffs start and end, as a share of the body's radius.
const START := 0.8
const END := 1.55
## The share of its time a puff swells for. It shrinks for the rest.
const SWELL := 0.35
## How high a puff's middle is, as a share of its radius: it sits in the ground a bit.
const SIT := 0.7

var _puffs: Array[ToyPart] = []
var _body_radius := 0.0
var _time := 0.0
var _age := 0.0


## Adds one to [param parent] at [param at] (world, on the ground), for a body
## [param body_radius] m round hit along [param way] (flat). Its puffs are
## [param color], up to [param size] m in radius, and gone after [param time] s.
static func spawn(parent: Node, at: Vector3, way: Vector3, body_radius: float, size: float,
		time: float, color: Color) -> HitPuff:
	var puff := HitPuff.new()
	puff._body_radius = body_radius
	puff._time = maxf(time, 0.001)
	for share in SIZES:
		var ball := ToyPart.ball(size * share, color, Vector3.ZERO, Vector3.ONE, 0.05)
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.add_child(ball)
		puff._puffs.append(ball)
	parent.add_child(puff)
	puff.global_transform = Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), at)
	puff._pose()
	return puff


func _process(delta: float) -> void:
	_age += delta
	if _age >= _time:
		queue_free()
		return
	_pose()


## Puts each puff where it is by now: quickly out, then slowing.
func _pose() -> void:
	var t := _age / _time
	var out := _body_radius * lerpf(START, END, 1.0 - (1.0 - t) * (1.0 - t))
	var share := t / SWELL if t < SWELL else 1.0 - (t - SWELL) / (1.0 - SWELL)
	# Round at the top, and never quite nothing: a node can't be scaled to 0.
	share = maxf(1.0 - (1.0 - share) * (1.0 - share), 0.01)
	for i in _puffs.size():
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * TURNS[i])
		_puffs[i].position = way * out * REACHES[i] + Vector3.UP * _puffs[i].radius * share * SIT
		_puffs[i].scale = Vector3.ONE * share

class_name SmokeBurst
extends Node3D
## The burst of smoke a beaten pest goes up in: a pile of round puffs, taller than
## the pest, that swells at once, spreads and rises a little, then shrinks away. It
## frees itself. Much bigger than a hit's dust (HitPuff), so the two never look alike.
##
## Like HitPuff, it isn't a ToyModel, since each puff moves by itself, and nothing
## about it is random.

## Each puff's middle once it has spread, as a share of the body's radius: one in the
## middle, a ring round it and a few on top. Uneven, so it doesn't look like a pattern.
const PLACES: Array[Vector3] = [
	Vector3(0.0, 0.75, 0.0),
	Vector3(0.95, 0.4, 0.1), Vector3(0.4, 0.5, 0.85), Vector3(-0.55, 0.35, 0.8),
	Vector3(-1.0, 0.5, -0.05), Vector3(-0.45, 0.4, -0.85), Vector3(0.55, 0.5, -0.75),
	Vector3(0.4, 1.3, 0.15), Vector3(-0.4, 1.2, 0.25), Vector3(0.0, 1.45, -0.35),
]
## Each puff's radius at its biggest, as a share of the body's.
const SIZES: Array[float] = [0.85, 0.55, 0.65, 0.5, 0.62, 0.52, 0.6, 0.55, 0.48, 0.42]
## How far towards its place each puff starts, and how big, so the pile covers the
## body from the first frame.
const START := 0.6
const START_SIZE := 0.75
## The share of its time it swells for. The puffs shrink for the rest, the last
## starting LAG of its time after the first.
const SWELL := 0.18
const LAG := 0.2
## How far it rises in all, as a share of the body's radius.
const RISE := 0.5

var _puffs: Array[ToyPart] = []
var _body_radius := 0.0
var _time := 0.0
var _age := 0.0


## Adds one to [param parent] at [param at] (world, on the ground), for a body
## [param body_radius] m round. Its puffs are [param color], and gone after
## [param time] s.
static func spawn(parent: Node, at: Vector3, body_radius: float, time: float, color: Color) -> SmokeBurst:
	var burst := SmokeBurst.new()
	burst._body_radius = body_radius
	burst._time = maxf(time, 0.001)
	for share in SIZES:
		var ball := ToyPart.ball(body_radius * share, color, Vector3.ZERO, Vector3.ONE, 0.12)
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		burst.add_child(ball)
		burst._puffs.append(ball)
	parent.add_child(burst)
	burst.global_position = at
	burst._pose()
	return burst


func _process(delta: float) -> void:
	_age += delta
	if _age >= _time:
		queue_free()
		return
	_pose()


## Puts each puff where it is by now: quickly out, then slowing.
func _pose() -> void:
	var t := _age / _time
	var out := lerpf(START, 1.0, 1.0 - pow(1.0 - t, 3.0))
	for i in _puffs.size():
		var shrink_from := SWELL + LAG * i / _puffs.size()
		var share := lerpf(START_SIZE, 1.0, minf(t / SWELL, 1.0))
		if t > shrink_from:
			var left := 1.0 - (t - shrink_from) / (1.0 - shrink_from)
			share = 1.0 - (1.0 - left) * (1.0 - left)
		_puffs[i].position = (PLACES[i] * out + Vector3.UP * RISE * t) * _body_radius
		# Never quite nothing: a node can't be scaled to 0.
		_puffs[i].scale = Vector3.ONE * maxf(share, 0.01)

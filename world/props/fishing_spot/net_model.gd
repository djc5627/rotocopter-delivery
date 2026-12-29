class_name NetModel
extends Node3D
## The net out in the pond: a ring of chunky floats, red and cream in turn, on a rope, with
## fat orange fish going round inside it, their backs out of the water. show_fish() says how
## many and how they move: thrashing, they leap, the ring bounces and water splashes up
## round it. The origin is on the
## water, in the middle of the ring.
##
## Its parts are built when it loads, and have no owner. Nothing here is random.

const FLOATS := 8
## From the middle to the middle of a float, and how fat one is, in m.
const RING_RADIUS := 0.62
const FLOAT_RADIUS := 0.15
const FLOAT_COLORS: Array[Color] = [Color(0.9, 0.22, 0.17), Color(0.98, 0.94, 0.84)]
const WEB_COLOR := Color(0.13, 0.42, 0.6)
const FOAM_COLOR := Color(1.0, 1.0, 1.0)
const FISH_COLOR := Color(0.97, 0.47, 0.13)
const FIN_COLOR := Color(0.86, 0.33, 0.1)
## The deepest a fish's middle sits, and how far from the ring's middle it swims, in m.
const FISH_DEPTH := 0.02
const FISH_CIRCLE := 0.29
## The drops of a splash: how many, and how far out they fly, in m.
const DROPS := 9
const DROPS_FROM := 0.72
const DROPS_TO := 1.12

## How many fish it can show.
@export_range(1, 10) var most_fish := 3
## Radians per second the fish go round, swimming and thrashing.
@export_range(0.0, 20.0, 0.1) var swim_speed := 1.6
@export_range(0.0, 20.0, 0.1) var thrash_speed := 3.4
## How high a thrashing fish leaps, in m, and leaps per second.
@export_range(0.0, 2.0, 0.01) var leap_height := 0.42
@export_range(0.0, 10.0, 0.1) var leap_rate := 1.7
## How high the ring bounces, in m, and how far it tips, in degrees.
@export_range(0.0, 1.0, 0.01) var bounce_height := 0.09
@export_range(0.0, 45.0, 0.5) var bounce_tip := 7.0

var _ring := Node3D.new()
var _fish: Array[Node3D] = []
var _drops: Array[ToyPart] = []
var _count := 0
var _thrashing := false
var _angle := 0.0
var _time := 0.0


func _ready() -> void:
	_ring.name = "Ring"
	add_child(_ring)
	_add_ring()
	for i in most_fish:
		var fish := Node3D.new()
		fish.name = "Fish%d" % (i + 1)
		fish.visible = false
		add_child(fish)
		_add_fish(fish)
		_fish.append(fish)
	for i in DROPS:
		var drop := ToyPart.ball(0.1, FOAM_COLOR)
		drop.name = "Drop%d" % (i + 1)
		drop.shade = 0.0
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drop)
		_drops.append(drop)
	_pose()


## Shows [param count] fish, leaping about if they're [param thrashing].
func show_fish(count: int, thrashing: bool) -> void:
	_count = count
	_thrashing = thrashing
	for i in _fish.size():
		_fish[i].visible = i < _count
	for drop in _drops:
		drop.visible = thrashing


## How many fish can be seen.
func fish_shown() -> int:
	return _fish.filter(func(fish: Node3D) -> bool: return fish.visible).size()


## Where the rope to the jetty is tied (world): the side of the ring towards +Z.
func tied_at() -> Vector3:
	return _ring.to_global(Vector3(0, 0.08, RING_RADIUS))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_angle = fposmod(_angle + delta * (thrash_speed if _thrashing else swim_speed), TAU)
	_pose()


func _pose() -> void:
	var bounce := absf(sin(_time * PI * leap_rate * 1.5)) if _thrashing else 0.0
	_ring.position.y = bounce * bounce_height
	var tip := deg_to_rad(bounce_tip) if _thrashing else 0.0
	_ring.rotation = Vector3(sin(_time * 11.0) * tip, 0.0, cos(_time * 8.3) * tip)
	for i in _fish.size():
		var fish := _fish[i]
		var at := _angle + TAU * i / _fish.size()
		var height := -FISH_DEPTH
		var pitch := 0.0
		if _thrashing:
			# One after the other, up out of the water and back in, nose first.
			var leap := fposmod(_time * leap_rate + float(i) / _fish.size(), 1.0)
			height += leap_height * 4.0 * leap * (1.0 - leap)
			pitch = lerpf(0.8, -0.8, leap)
		else:
			height += sin(_time * 3.0 + i * 2.1) * 0.02
		# Its nose is towards +X, and it goes round anticlockwise from above.
		var wag := sin(_time * (22.0 if _thrashing else 8.0) + i) * 0.16
		fish.transform = Transform3D(Basis(Vector3.UP, at + PI * 0.5 + wag) * Basis(Vector3.BACK, pitch),
				Vector3(cos(at), 0.0, -sin(at)) * FISH_CIRCLE + Vector3.UP * height)

	if not _thrashing:
		return
	for i in _drops.size():
		# Each flies out and down again, at its own time.
		var fly := fposmod(_time * leap_rate * 1.3 + i * 0.37, 1.0)
		var way := TAU * (i + RoughWood.crooked(i, 7) * 0.3) / DROPS
		_drops[i].position = Vector3(cos(way), 0.0, sin(way)) * lerpf(DROPS_FROM, DROPS_TO, fly) \
				+ Vector3.UP * (0.05 + 1.4 * fly * (1.0 - fly))
		_drops[i].scale = Vector3.ONE * (1.15 - 0.75 * fly)


func _add_ring() -> void:
	# Foam where it sits in the water, and the darker net under the fish.
	_ring.add_child(ToyPart.lathe([Vector2(0, 0), Vector2(RING_RADIUS, 0), Vector2(0, 0.012)], WEB_COLOR,
			Vector3(0, 0.02, 0), Vector3.ZERO, 0.0, 32))
	var foam := ToyPart.ring(RING_RADIUS + FLOAT_RADIUS * 0.75, 0.03, FOAM_COLOR, Vector3(0, 0.02, 0))
	foam.shade = 0.0
	_ring.add_child(foam)
	_ring.add_child(ToyPart.ring(RING_RADIUS, 0.05, RoughWood.ROPE, Vector3(0, 0.08, 0)))
	for i in FLOATS:
		var turn := TAU * (i + 0.5) / FLOATS
		var crooked := RoughWood.crooked(i, 1)
		_ring.add_child(ToyPart.ball(FLOAT_RADIUS * (1.0 + crooked * 0.07), FLOAT_COLORS[i % 2],
				Vector3(cos(turn), 0.0, sin(turn)) * RING_RADIUS + Vector3(0, 0.09 + crooked * 0.012, 0),
				Vector3(1.0, 0.85, 1.0)))
	ToyJoin.join(_ring)


func _add_fish(to: Node3D) -> void:
	to.add_child(ToyPart.ball(0.15, FISH_COLOR, Vector3(0.02, 0.03, 0), Vector3(1.45, 1.0, 0.95)))
	to.add_child(ToyPart.ball(0.1, FIN_COLOR, Vector3(-0.26, 0.05, 0), Vector3(0.85, 0.5, 1.25)))
	to.add_child(ToyPart.ball(0.075, FIN_COLOR, Vector3(-0.02, 0.17, 0), Vector3(1.4, 0.9, 0.5)))
	for side: int in [-1, 1]:
		var eye := ToyPart.ball(0.045, Color(1.0, 0.98, 0.9), Vector3(0.14, 0.11, side * 0.085))
		eye.shade = 0.0
		to.add_child(eye)
		var pupil := ToyPart.ball(0.026, Color(0.16, 0.1, 0.08), Vector3(0.165, 0.135, side * 0.098))
		pupil.shade = 0.0
		to.add_child(pupil)
	ToyJoin.join(to)

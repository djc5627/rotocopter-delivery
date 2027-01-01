class_name ReadyBurst
extends Node3D
## What a honk of "Everything's ready" looks like at each place it has made ready, all at the
## same moment: a ring in the horn's gold that spreads over the ground, and round drops that
## hop up out of the place and fall, every other one gold and the rest in the place's own
## colour (spores, foam). It frees itself.
##
## Like HitPuff, it isn't a ToyModel, since each drop moves by itself, and nothing about it is
## random.

## Seconds until it's gone.
const TIME := 0.9
## How thick the ring is, as a share of its radius, and how high over the ground it is, in m.
const RING_WIDTH := 0.16
const RING_HEIGHT := 0.12
## How big the ring starts, as a share of its radius at the end.
const RING_FROM := 0.25
## How big a drop is, in m, and how much smaller the smallest is.
const DROP_RADIUS := 0.13
const SMALLEST := 0.6
## How far out the drops get, as a share of the ring's radius, and how high, in m: the least
## and the most.
const DROP_REACH := Vector2(0.45, 0.95)
const DROP_RISE := Vector2(0.9, 1.7)
## The share of its time a drop shrinks for, at the end.
const SHRINK := 0.35

var _radius := 0.0
var _age := 0.0
var _ring := MeshInstance3D.new()
var _look := StandardMaterial3D.new()
var _drops: Array[ToyPart] = []


## Adds one to [param parent] at [param at] (world), its ring [param radius] m wide at the end,
## with [param count] drops, half of them [param color]. Not under what it's for: that may have
## an elf's outline.
static func spawn(parent: Node, at: Vector3, radius: float, color: Color, count := 10) -> ReadyBurst:
	var burst := ReadyBurst.new()
	burst.name = "ReadyBurst"
	burst._radius = radius
	burst._make(color, count)
	parent.add_child(burst, true)
	burst.global_position = at
	burst._pose()
	return burst


## The horn's own colour for it.
static func gold() -> Color:
	return CopterHorn.COLORS[&"ready"]


func _process(delta: float) -> void:
	_age += delta
	if _age >= TIME:
		queue_free()
		return
	_pose()


func _make(color: Color, count: int) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 1.0 - RING_WIDTH
	torus.outer_radius = 1.0
	torus.ring_segments = 8
	torus.rings = 36
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = _look
	add_child(_ring)
	for i in count:
		var size := DROP_RADIUS * lerpf(SMALLEST, 1.0, fposmod(i * 0.271 + 0.5, 1.0))
		var drop := ToyPart.ball(size, gold() if i % 2 == 0 else color)
		drop.shade = 0.0
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(drop)
		_drops.append(drop)


func _pose() -> void:
	var t := _age / TIME
	var out := 1.0 - (1.0 - t) * (1.0 - t)
	_ring.position.y = RING_HEIGHT
	_ring.scale = Vector3.ONE * _radius * lerpf(RING_FROM, 1.0, out)
	_look.albedo_color = Color(gold(), 1.0 - t * t)
	var size := clampf((1.0 - t) / SHRINK, 0.01, 1.0)
	for i in _drops.size():
		# Evenly round it, and unevenly far and high, in steps that don't line up.
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / _drops.size())
		var far := _radius * lerpf(DROP_REACH.x, DROP_REACH.y, fposmod(i * 0.618, 1.0))
		var high := lerpf(DROP_RISE.x, DROP_RISE.y, fposmod(i * 0.382 + 0.3, 1.0))
		_drops[i].position = way * far * t + Vector3.UP * (RING_HEIGHT + high * 4.0 * t * (1.0 - t))
		_drops[i].scale = Vector3.ONE * size

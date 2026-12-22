class_name ElfWhack
extends Node
## The elf's recharge: after a whack that hurts a pest or stops a thief (Elf.knock
## calls start()), its whacks on them do nothing until recharge_time has passed.
## A press before then is only a swing, and pulses the ring to say why (pulse()).
## Trees, misses and throws neither start it nor wait for it.
##
## A ProgressRing in the elf's colour lies flat on the ground round its feet while
## it refills, outside the elf's own ring. It isn't under the Visual, so it
## doesn't lean with it.
##
## A child of the Elf (node "Whack"). It runs by itself, after the elf has moved,
## so the ring is where the elf is now.

## How far the fill lies above the ground, in m.
const RING_HEIGHT := 0.03
## How flat the ring's dim back is, as a share of its own height, so the fill lies
## on top of it.
const BACK_FLATNESS := 0.2

## Seconds after a whack that hurt an enemy before the next one can.
@export_range(0.0, 10.0, 0.05) var recharge_time := 1.2

@export_group("Ring")
## The ring's radius, in m. Its inside edge is at 0.8 of this, clear of the elf's
## own ring (0.55 m).
@export_range(0.1, 2.0, 0.05) var ring_radius := 0.7
## How much a press that's too early makes it grow, as a share of its size.
@export_range(0.0, 1.0, 0.01) var pulse_grow := 0.15
## Seconds that takes, there and back.
@export_range(0.01, 2.0, 0.01) var pulse_time := 0.15

## Seconds left until it's full, and of the pulse.
var _left := 0.0
var _pulse_left := 0.0
var _ring: ProgressRing


func _ready() -> void:
	_ring = ProgressRing.new()
	_ring.name = "RechargeRing"
	_ring.radius = ring_radius
	_ring.height = RING_HEIGHT
	add_child(_ring)
	(_ring.get_node(^"Back") as Node3D).scale.y = BACK_FLATNESS


func _physics_process(delta: float) -> void:
	if is_ready():
		return
	_left = maxf(_left - delta, 0.0)
	_pulse_left = maxf(_pulse_left - delta, 0.0)
	_show()


## True while a whack would hurt an enemy.
func is_ready() -> bool:
	return _left <= 0.0


## How full it is (0 to 1), 1 when it's ready.
func progress() -> float:
	return 1.0 if is_ready() else clampf(1.0 - _left / maxf(recharge_time, 0.001), 0.0, 1.0)


## Empties it, to refill over recharge_time.
func start() -> void:
	_left = recharge_time
	_pulse_left = 0.0
	_ring.set_color(_elf().color)
	_show()


## Makes it ready at once, with no ring.
func clear() -> void:
	_left = 0.0
	_pulse_left = 0.0
	_show()


## Makes the ring grow and shrink back once. Nothing if it's ready.
func pulse() -> void:
	if not is_ready():
		_pulse_left = pulse_time


## The ring round the elf's feet, hidden when it's ready.
func ring() -> ProgressRing:
	return _ring


func _show() -> void:
	if is_ready():
		_ring.set_progress(0.0)
		return
	_ring.set_progress(progress(), _elf())
	# set_progress puts it back to its own size each time.
	var grown := 1.0 + pulse_grow * sin(PI * _pulse_left / maxf(pulse_time, 0.001))
	_ring.scale = Vector3(grown, 1.0, grown)


func _elf() -> Elf:
	return get_parent() as Elf

class_name DayBell
extends Node3D
## The bell at the post office that ends the day, once every customer has been served.
##
## The Day says how many are left (left) every frame, and ends when rung is emitted.
## Without one, before it has said anything and once it's over, the bell is out of use
## (is_in_use()): no elf's button is for it.
##
## Empty-handed elves in reach holding Use ring it (ElfPack), when there's nothing
## better to do there (ElfReach.bell_in_reach): each one calls work(delta) every physics
## frame it holds, so one elf takes ring_time and two take half as long. It swings harder
## and harder meanwhile. Once a frame passes with nobody at it, the progress is lost.
## While customers are left it can't be rung: a press shakes it and pops up how many
## (say_left()).
##
## In group "day_bells", so elves and the Day can find it. Must never refer to Elf, nor to
## anything that does: Elf refers to this class, and with this one referring back Godot
## often crashes while quitting. That's why the Day comes to the bell.

## It's been rung: the day is to end.
signal rung

## Seconds one elf takes to ring it. Each extra elf holding adds the same rate again.
@export_range(0.1, 10.0, 0.05) var ring_time := 2.0

@export_group("Look")
## How far it swings to each side, in degrees, just after a hold starts and just before
## it's rung.
@export_range(0.0, 90.0, 1.0) var swing_start := 5.0
@export_range(0.0, 90.0, 1.0) var swing_end := 30.0
## Swings there and back in a second.
@export_range(0.1, 10.0, 0.1) var swings_per_second := 2.0
## How far a press that can't ring it shakes it, in degrees.
@export_range(0.0, 90.0, 1.0) var shake_degrees := 14.0
## Seconds it takes to hang still again after a shake, a ring or a hold let go.
@export_range(0.05, 5.0, 0.05) var settle_time := 0.6
## How high over the bell's foot (m) the number left pops up, and how big.
@export_range(0.0, 4.0, 0.05) var left_height := 2.6
@export_range(8, 256) var left_font_size := 64

## How many customers are still to be served today, or -1 while the bell is out of use.
var left := -1

## How far the ringing has got, 0 to 1.
var _progress := 0.0
## Whether an elf has worked at it since its last physics frame.
var _worked := false
## How far it swings to each side now (degrees), and where it is in its swing (rad).
var _swing := 0.0
var _phase := 0.0

@onready var _bell: Node3D = $Swing


func _ready() -> void:
	# After the elves, whose holds it counts, and before the Day.
	process_physics_priority = 50
	add_to_group(&"day_bells")


## Whether a day is on that it could end, now or later.
func is_in_use() -> bool:
	return left >= 0


## Whether it can be rung: everyone has been served.
func can_ring() -> bool:
	return left == 0


## How far the ringing has got (0 to 1).
func progress() -> float:
	return _progress


## How far it swings to each side now, in degrees.
func swing() -> float:
	return _swing


## One elf's ringing for [param delta] seconds. True on the call that rings it. Nothing
## happens while it can't be rung.
func work(delta: float) -> bool:
	if not can_ring():
		return false
	_worked = true
	_progress += delta / ring_time
	if _progress < 1.0:
		return false
	_progress = 0.0
	_swing = swing_end
	rung.emit()
	return true


## Shakes it and pops up how many customers are left: "3 to go!".
func say_left() -> void:
	_swing = maxf(_swing, shake_degrees)
	FloatingText.spawn(self, "%d to go!" % left, global_position + Vector3.UP * left_height,
			Color.WHITE, left_font_size)


func _physics_process(_delta: float) -> void:
	if not _worked:
		_progress = 0.0
	_worked = false


func _process(delta: float) -> void:
	if _progress > 0.0:
		_swing = maxf(lerpf(swing_start, swing_end, _progress), _swing - swing_end * delta / settle_time)
	else:
		_swing = move_toward(_swing, 0.0, swing_end * delta / settle_time)
	if _swing <= 0.0:
		_phase = 0.0
	else:
		_phase = fposmod(_phase + TAU * swings_per_second * delta, TAU)
	_bell.rotation.z = deg_to_rad(_swing) * sin(_phase)

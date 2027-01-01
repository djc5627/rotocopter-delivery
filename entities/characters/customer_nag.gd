class_name CustomerNag
extends Node
## Makes a waiting customer nag: every so often it jumps with its arms flung up
## and calls out (Sfx customer_nag), sooner and higher the longer it has waited.
##
## A Character makes one for itself when it's a customer, and works it: each frame
## it stands waiting it calls advance(), then adds offset(), size() and arms_up()
## to its pose.
##
## Urgency is the share of its patience that's gone (Character.patience_share). In the last
## quarter (PatienceColors.is_cross()) it nags every interval_cross.
##
## For one who waits forever (no Character.has_patience) urgency runs from 0 to 1 over
## full_after seconds of waiting instead, and is 1 at once when frantic (the day's last
## minute). Frantic does nothing to one with a patience, or nobody could tell who's about
## to leave.
##
## The first nag comes first_wait after the
## customer has come out, or later with others already waiting (start()), so
## neighbours don't jump together. Of a Household only the first still waiting nags. The
## others stay quiet, and the next one's wait starts when it takes over.
##
## While its Household is_frozen the wait stands still. A jump under way finishes.
##
## Nothing here is random: it would shift the level's seeded rolls.

## A nag starts.
signal nagged

## Seconds from one nag to the next, at urgency 0 and at 1.
@export_range(0.1, 60.0, 0.1) var interval := 20.0
@export_range(0.1, 60.0, 0.1) var interval_min := 8.0
## Seconds from one nag to the next in the last quarter of its patience.
@export_range(0.1, 60.0, 0.1) var interval_cross := 3.0
## Height of the jump in metres, at urgency 0 and at 1.
@export_range(0.0, 3.0, 0.05) var jump := 0.6
@export_range(0.0, 3.0, 0.05) var jump_max := 1.0
## Seconds of waiting until urgency is 1, for one who waits forever.
@export_range(1.0, 600.0, 1.0) var full_after := 90.0
## Seconds before the first nag, and how much later it is for each customer
## already waiting.
@export_range(0.0, 60.0, 0.1) var first_wait := 8.0
@export_range(0.0, 10.0, 0.1) var stagger := 0.7

@export_group("Jump")
## Seconds spent crouching before the jump, in the air, and squashed after it.
@export_range(0.01, 2.0, 0.01) var crouch_time := 0.1
@export_range(0.05, 2.0, 0.01) var air_time := 0.45
@export_range(0.01, 2.0, 0.01) var land_time := 0.15
## How much it squashes on the ground and stretches in the air (share of its height).
@export_range(0.0, 0.6, 0.01) var squash := 0.2
@export_range(0.0, 0.6, 0.01) var stretch := 0.08
## How far the right hand is flung from where it waves, in metres (the left mirrors it).
@export var arm_fling := Vector3(0.12, 0.32, 0.0)

## Seconds this customer has waited.
var waited := 0.0
## The day is nearly over: urgency is 1 however long it has waited, unless it has a patience.
var frantic := false

## Seconds until the next nag.
var _left := 0.0
## Seconds since the jump started (below 0: not jumping), and its height.
var _jump_elapsed := -1.0
var _jump_height := 0.0
var _stopped := false
## Somebody else of its household has been nagging for it.
var _was_quiet := false


func _ready() -> void:
	start(0)


func _physics_process(delta: float) -> void:
	if not _is_frozen():
		waited += delta


## Starts over, for a customer who comes out with [param already_waiting] others there.
func start(already_waiting: int) -> void:
	waited = 0.0
	_left = first_wait + stagger * already_waiting


## No more nags. A jump under way finishes.
func stop() -> void:
	_stopped = true


## Turns frantic, with the next nag in [param next_in] seconds. With a patience its nags
## go on as they were.
func go_frantic(next_in: float) -> void:
	frantic = true
	if not _has_patience():
		_left = next_in


## How badly it wants its package, 0 to 1.
func urgency() -> float:
	if _has_patience():
		return clampf(1.0 - (get_parent() as Character).patience_share, 0.0, 1.0)
	return 1.0 if frantic else clampf(waited / full_after, 0.0, 1.0)


## Whether it's in the last quarter of its patience.
func is_cross() -> bool:
	return _has_patience() and PatienceColors.is_cross((get_parent() as Character).patience_share)


## Seconds until the next nag (while nothing holds it up).
func time_left() -> float:
	return _left


func is_jumping() -> bool:
	return _jump_elapsed >= 0.0


## Whether somebody else of its household nags: the first of them still waiting.
func is_quiet() -> bool:
	var customer := get_parent() as Character
	if customer == null or customer.household == null:
		return false
	var waiting := customer.household.waiting()
	return not waiting.is_empty() and waiting[0] != customer


## Moves on by [param delta]. While [param held], or quiet, the wait for the next nag
## stands still, but a jump under way finishes.
func advance(delta: float, held: bool) -> void:
	if is_jumping():
		_jump_elapsed += delta
		if _jump_elapsed >= crouch_time + air_time + land_time:
			_jump_elapsed = -1.0
	if is_quiet():
		_was_quiet = true
		return
	if held or _stopped or _is_frozen():
		return
	var cross := is_cross()
	if _was_quiet:
		# Not at once: the one before may only just have jumped.
		_was_quiet = false
		_left = interval_cross if cross else maxf(_left, first_wait)
	if cross and _left > interval_cross:
		# Just turned cross. Not simply interval_cross: a wave turns on the same frame, and
		# would jump together from then on.
		_left = fmod(_left, interval_cross)
	_left -= delta
	if _left > 0.0 or is_jumping():
		return
	_left = interval_cross if cross else lerpf(interval, interval_min, urgency())
	_jump_height = lerpf(jump, jump_max, urgency())
	_jump_elapsed = 0.0
	Sfx.play(&"customer_nag")
	nagged.emit()


## Ends the jump at once.
func cancel() -> void:
	_jump_elapsed = -1.0


## Where the jump has moved the body to.
func offset() -> Vector3:
	var share := _air_share()
	return Vector3.UP * _jump_height * 4.0 * share * (1.0 - share)


## The body's squash or stretch: none at the top of the jump.
func size() -> Vector3:
	var tall := 1.0
	var landed := _jump_elapsed - crouch_time - air_time
	if not is_jumping():
		pass
	elif _jump_elapsed < crouch_time:
		tall -= squash * sin(_jump_elapsed / crouch_time * PI)
	elif landed < 0.0:
		tall += stretch * pow(sin(_air_share() * TAU), 2.0)
	else:
		tall -= squash * sin(landed / land_time * PI)
	var wide := 1.0 / sqrt(tall)
	return Vector3(wide, tall, wide)


## How far the right hand is from where it waves.
func arms_up() -> Vector3:
	return arm_fling * minf(3.0 * sin(_air_share() * PI), 1.0)


## Whether it's a customer whose patience can run out.
func _has_patience() -> bool:
	var customer := get_parent() as Character
	return customer != null and customer.has_patience


func _is_frozen() -> bool:
	var customer := get_parent() as Character
	return customer != null and customer.household != null and customer.household.is_frozen


## How far through the air it is, 0 to 1 (0 or 1 on the ground).
func _air_share() -> float:
	return clampf((_jump_elapsed - crouch_time) / air_time, 0.0, 1.0)

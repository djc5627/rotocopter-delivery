class_name ElfHearts
extends Node
## The elf's hearts, and being knocked out when they're gone.
##
## They're full when the board loads and nothing heals them during a day. The
## board reloads between days, which is what brings them back.
##
## hit() is what an attack calls. One that leaves any hearts pushes the elf
## along it (Elf.push_back), stops its gathering, chopping and packing until a new press
## (Elf.stop_work), and for invulnerable_time nothing hurts it again while its
## Visual blinks. It keeps a single thing it carries, and a stack of two or more
## scatters (Elf.scatter).
##
## The one that takes the last heart knocks it out: it drops its load
## (Elf.go_down), tips over along the attack with stars round its head, and
## vanishes after lie_time. The hidden elf moves to its spawn at once, so nothing
## reacts to it where it fell, and a ProgressRing in its colour fills there.
## respawn_time after the hit it stands there with respawn_hearts
## (Elf.stand_up), or beside_distance to one side if another elf is on the spot.
##
## A child of the Elf (node "Hearts"), whose _physics_process calls update() once
## a frame, knocked out or not. The stars are the elf's "Stars" child.

## A hit took hearts: [param left] of them are left.
signal hurt(left: int)
## The last heart went, just after hurt(0).
signal knocked_out
## It's standing at its spawn again.
signal came_back

## Another elf this close (flat, in m) is on the spot: a bit over two elves' radii.
const SPOT_TAKEN_RANGE := 0.7
## The middle of the elf's head, in the Visual's space (m).
const HEAD_AT := Vector3(0.0, 1.12, 0.0)

## Hearts at the start of a day.
@export_range(1, 10) var max_hearts := 3
## Seconds the hearts row shows for after a hit or coming back (shown_for).
@export_range(0.0, 20.0, 0.1) var show_time := 3.0

@export_group("Hit")
## How far (flat, in m) a hit pushes the elf along the attack, over
## knockback_time.
@export_range(0.0, 5.0, 0.05) var knockback_distance := 1.2
## Seconds the push takes.
@export_range(0.01, 2.0, 0.01) var knockback_time := 0.15
## Seconds after a hit during which nothing hurts it.
@export_range(0.0, 10.0, 0.05) var invulnerable_time := 1.0
## How many times a second it blinks meanwhile.
@export_range(0.5, 30.0, 0.5) var blink_rate := 10.0

@export_group("Knocked out")
## How far away (flat, in m) its load lands, along the attack. A stack knocked out of
## its arms by a hit lands as far.
@export_range(0.0, 5.0, 0.05) var drop_distance := 1.5
## Seconds it lies there before it vanishes.
@export_range(0.0, 10.0, 0.05) var lie_time := 1.5
## Seconds from the hit until it's back.
@export_range(0.0, 60.0, 0.1) var respawn_time := 8.0
## Hearts it comes back with.
@export_range(1, 10) var respawn_hearts := 1
## How far (in m) to one side of its spawn it comes back if that's taken.
@export_range(0.0, 3.0, 0.05) var beside_distance := 0.8
## How high (in m) the ring fills over its spawn.
@export_range(0.0, 5.0, 0.05) var ring_height := 0.5

@export_group("Falling over")
## Seconds it takes to tip over.
@export_range(0.01, 2.0, 0.01) var fall_time := 0.25
## How far over it ends up, in degrees.
@export_range(0.0, 120.0, 1.0) var fall_degrees := 85.0
## How far (in m) it's raised by then, so it lies on the ground, not in it.
@export_range(0.0, 1.0, 0.01) var fall_lift := 0.45
## How high (in m) the stars circle over the fallen head.
@export_range(0.0, 2.0, 0.05) var stars_height := 0.4
## How fast they go round, in turns a second.
@export_range(0.0, 5.0, 0.05) var stars_speed := 0.6

var _count := 0
## Seconds left during which nothing hurts it.
var _invulnerable_left := 0.0
var _shown_left := 0.0
var _out := false
## Knocked out, and no longer lying where it fell.
var _vanished := false
## Vanished, and standing where it comes back next frame.
var _placed := false
## Seconds since it was knocked out.
var _out_for := 0.0
## What it tips over about, in the elf's space.
var _fall_axis := Vector3.RIGHT
## Where it started the day (world).
var _spawn := Vector3.ZERO
var _ring: ProgressRing


func _ready() -> void:
	_count = max_hearts
	# LayoutLoader has put the elf on its marker by now.
	_spawn = _elf().global_position
	_ring = ProgressRing.new()
	_ring.name = "RespawnRing"
	add_child(_ring)


## How many hearts it has left.
func count() -> int:
	return _count


## Gives it [param hearts] hearts at most (max_hearts), full ones for those it gains.
func set_max_hearts(hearts: int) -> void:
	var more := hearts - max_hearts
	max_hearts = hearts
	if not _out:
		_count = clampi(_count + maxi(more, 0), 1, max_hearts)


## True while a hit would hurt it.
func can_be_hit() -> bool:
	return not _out and _invulnerable_left <= 0.0


## True from losing its last heart until it's back at its spawn.
func is_knocked_out() -> bool:
	return _out


## Seconds the hearts row still has to show after a hit or coming back.
func shown_for() -> float:
	return _shown_left


## The ring that fills over its spawn while it's out.
func ring() -> ProgressRing:
	return _ring


## Takes [param damage] hearts for an attack going along [param direction]
## (world; flattened). False, and nothing happens, if it can't be hurt now.
func hit(damage: int, direction: Vector3) -> bool:
	if damage <= 0 or not can_be_hit():
		return false
	var elf := _elf()
	var along := Vector3(direction.x, 0.0, direction.z).normalized()
	if along == Vector3.ZERO:
		# From right on top of it: backwards.
		along = Vector3(elf.global_basis.z.x, 0.0, elf.global_basis.z.z).normalized()
	_count = maxi(_count - damage, 0)
	_shown_left = show_time
	if _count > 0:
		_invulnerable_left = invulnerable_time
		elf.stop_work()
		elf.scatter(along, drop_distance)
		elf.push_back(along * knockback_distance, knockback_time)
		Sfx.play(&"elf_hurt")
		hurt.emit(_count)
		return true
	_go_down(along)
	Sfx.play(&"knocked_out")
	hurt.emit(0)
	knocked_out.emit()
	return true


## One frame of blinking, or of being knocked out (called by the elf).
func update(delta: float) -> void:
	_shown_left = maxf(_shown_left - delta, 0.0)
	if _out:
		_update_out(delta)
	elif _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
		_elf().visual().visible = _invulnerable_left <= 0.0 \
				or fmod((invulnerable_time - _invulnerable_left) * blink_rate, 1.0) >= 0.5


func _go_down(along: Vector3) -> void:
	var elf := _elf()
	_out = true
	_vanished = false
	_placed = false
	_out_for = 0.0
	_invulnerable_left = 0.0
	elf.go_down(along, drop_distance)
	_fall_axis = Vector3.UP.cross(elf.global_basis.inverse() * along).normalized()
	elf.visual().visible = true
	# Flat on the ground, it would stand on its edge.
	_ground_ring().visible = false
	elf.stars().visible = true
	_pose_fall()


func _update_out(delta: float) -> void:
	_out_for += delta
	if not _vanished:
		if _out_for < minf(lie_time, respawn_time):
			_pose_fall()
			return
		_vanish()
	if _placed:
		_come_back()
		return
	_ring.set_progress((_out_for - lie_time) / maxf(respawn_time - lie_time, 0.001), _elf())
	if _out_for + delta >= respawn_time:
		# A frame early: see Elf.stand_up.
		_elf().global_position = _free_spot()
		_placed = true


## Tips the Visual over as far as it is by now, with the stars over its head.
func _pose_fall() -> void:
	var elf := _elf()
	var left := 1.0 - clampf(_out_for / maxf(fall_time, 0.001), 0.0, 1.0)
	var tipped := 1.0 - left * left
	elf.pose_visual(Quaternion(_fall_axis, deg_to_rad(fall_degrees) * tipped), fall_lift * tipped)
	elf.stars().position = elf.visual().transform * HEAD_AT + Vector3.UP * stars_height
	elf.stars().rotation.y = TAU * stars_speed * _out_for


## Hides it and moves it to its spawn, upright again. The elf itself stays
## visible, or the ring would be hidden too.
func _vanish() -> void:
	var elf := _elf()
	_vanished = true
	elf.visual().visible = false
	elf.pose_visual(Quaternion.IDENTITY, 0.0)
	_ground_ring().visible = true
	elf.stars().visible = false
	elf.global_position = _spawn
	_ring.height = ring_height
	_ring.set_color(elf.color)


func _come_back() -> void:
	var elf := _elf()
	_out = false
	_count = clampi(respawn_hearts, 1, max_hearts)
	_shown_left = show_time
	_ring.set_progress(0.0)
	elf.visual().visible = true
	elf.stand_up()
	came_back.emit()


## Its spawn, or beside_distance to one side of it if another elf is there, or to
## the other side if that's taken too.
func _free_spot() -> Vector3:
	for side: float in [0.0, 1.0, -1.0]:
		var spot := _spawn + Vector3.RIGHT * side * beside_distance
		if not _is_taken(spot):
			return spot
	return _spawn


## True if another elf, not knocked out itself, stands on [param spot].
func _is_taken(spot: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group(&"players"):
		var other := node as Elf
		if other == null or other == _elf() or other.hearts().is_knocked_out():
			continue
		var offset := other.global_position - spot
		if Vector2(offset.x, offset.z).length() < SPOT_TAKEN_RANGE:
			return true
	return false


func _ground_ring() -> Node3D:
	return _elf().visual().get_node(^"Ring") as Node3D


func _elf() -> Elf:
	return get_parent() as Elf

class_name ElfPack
extends Node
## The work an elf does by holding Use at a pile or the bell: boxing up a pile that makes
## something, on its slot (Package.work_seal), and ringing the bell that calls the next
## customers or ends the day (DayBell.work).
##
## A child of the Elf (node "Pack"). Elf._handle_use calls start() with
## ElfReach.use_target() when that's one of those, and Elf._physics_process
## calls update() each frame after it, so the press frame already counts.
##
## While Use stays held, the elf stays within pickup_range (flat), whatever is in its arms,
## and there's still the same thing to do there (seal_job()), it adds its
## share each frame. Two elves at one thing take half as long. A wound-up elf's
## share of a pile is bigger (ElfWound.work_scale()), but not of the bell. Once it's done,
## whoever finished it, holding on does nothing: a new press is needed for the next
## job. Letting go keeps the progress, which belongs to the pile. Only the
## bell loses it.

## What this elf is working at (a Package or a DayBell), or null. It may have
## been freed since.
var _target: Node3D
## The job there that the hold was started on.
var _job := 0


## Starts work at [param target], a pile or a DayBell. A bell that can't
## be rung only says how many customers are left.
func start(target: Node3D) -> void:
	if target is DayBell and not (target as DayBell).can_ring():
		stop()
		(target as DayBell).say_left()
		return
	_target = target
	_job = _job_at(target)


## Stops working: a new press is needed to go on.
func stop() -> void:
	_target = null


## What this elf is working at, or null.
func target() -> Node3D:
	return _target if is_instance_valid(_target) else null


## One frame of work, or the end of it if it can't go on.
func update(delta: float) -> void:
	var at := target()
	if at == null or not _can_go_on(at):
		stop()
		return
	var done := false
	if at is DayBell:
		done = (at as DayBell).work(delta)
	else:
		var pile := at as Package
		done = pile.work_seal(delta * _elf().wound().work_scale(), _elf().reach().slots_of(pile).seal_time)
	if done:
		stop()


func _can_go_on(at: Node3D) -> bool:
	var elf := _elf()
	var offset := at.global_position - elf.global_position
	return elf.use_held() and _job_at(at) == _job \
			and Vector2(offset.x, offset.z).length() <= elf.pickup_range \
			and not (at is Package and elf.reach().slots_of(at as Package) == null)


static func _job_at(at: Node3D) -> int:
	if at is DayBell:
		# Out of use, or no longer for what the hold was started on: another job.
		return int((at as DayBell).job())
	return (at as Package).seal_job()


func _elf() -> Elf:
	return get_parent() as Elf

class_name ElfPack
extends Node
## The work an elf does by holding Use at a box, the packing table or the bell: sealing a
## box that makes something, on the ground or on a slot (Package.work_seal), making
## a box at a table (PackingTable.work), and ringing the bell that ends the day
## (DayBell.work).
##
## A child of the Elf (node "Pack"). Elf._handle_use calls start() with
## ElfReach.use_target() when that's one of those, and Elf._physics_process
## calls update() each frame after it, so the press frame already counts.
##
## While Use stays held, the elf stays empty-handed and within pickup_range (flat),
## and there's still the same thing to do there (seal_job(), job()), it adds its
## share each frame. Two elves at one thing take half as long. Once it's done,
## whoever finished it, holding on does nothing: a new press is needed for the next
## job. Letting go keeps the progress, which belongs to the box or the table. Only the
## bell loses it.

## What this elf is working at (a Package, a PackingTable or a DayBell), or null. It may have
## been freed since.
var _target: Node3D
## The job there that the hold was started on.
var _job := 0


## Starts work at [param target], an open box, a PackingTable or a DayBell. A table with
## no wood for it says so. A bell with customers left only says how many.
func start(target: Node3D) -> void:
	if target is DayBell and not (target as DayBell).can_ring():
		stop()
		(target as DayBell).say_left()
		return
	_target = target
	_job = _job_at(target)
	if target is PackingTable and not (target as PackingTable).has_wood():
		(target as PackingTable).ask_for_wood()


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
	if at is PackingTable:
		done = (at as PackingTable).work(delta)
	elif at is DayBell:
		done = (at as DayBell).work(delta)
	else:
		var box := at as Package
		var slots := _elf().reach().slots_of(box)
		done = box.work_seal(delta, slots.seal_time if slots else box.field_seal_time)
	if done:
		stop()


func _can_go_on(at: Node3D) -> bool:
	var elf := _elf()
	var offset := at.global_position - elf.global_position
	return elf.use_held() and not elf.is_carrying() and _job_at(at) == _job \
			and Vector2(offset.x, offset.z).length() <= elf.pickup_range \
			and not (at is Package and (at as Package).is_being_eaten())


static func _job_at(at: Node3D) -> int:
	if at is DayBell:
		# Out of use or not to be rung any more: another job.
		return int((at as DayBell).can_ring())
	return (at as PackingTable).job() if at is PackingTable else (at as Package).seal_job()


func _elf() -> Elf:
	return get_parent() as Elf

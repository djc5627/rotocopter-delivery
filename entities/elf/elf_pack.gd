class_name ElfPack
extends Node
## The work an elf does by holding Use at a box or the packing table: sealing a box
## that makes something, on the ground or on a slot (Package.work_seal), and making
## a box at a table (PackingTable.work).
##
## A child of the Elf (node "Pack"). Elf._handle_use calls start() with
## ElfReach.use_target() when that's a box or a table, and Elf._physics_process
## calls update() each frame after it, so the press frame already counts.
##
## While Use stays held, the elf stays empty-handed and within pickup_range (flat),
## and there's still the same thing to do there (seal_job(), job()), it adds its
## share each frame. Two elves at one thing take half as long. Once it's done,
## whoever finished it, holding on does nothing: a new press is needed for the next
## job. Letting go keeps the progress, which belongs to the box or the table.

## What this elf is working at (a Package or a PackingTable), or null. It may have
## been freed since.
var _target: Node3D
## The job there that the hold was started on.
var _job := 0


## Starts work at [param target], an open box or a PackingTable. A table with no
## wood for it says so.
func start(target: Node3D) -> void:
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
	return (at as PackingTable).job() if at is PackingTable else (at as Package).seal_job()


func _elf() -> Elf:
	return get_parent() as Elf

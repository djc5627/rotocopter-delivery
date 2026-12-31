class_name ElfChop
extends Node
## The beat an elf chops a tree by. Each hit starts a dial, which goes round once in
## dial_time(). Its slice is the last beat_window of that, with beat_time in the middle:
## - a new press of Use in the slice is a strong hit at once, worth strong_hits whacks;
## - a new press before it spoils the dial: presses do nothing until it ends, and then it
##   lands a normal hit, held or not. So mashing is as fast as holding;
## - with neither, a dial that ends lands a normal hit if Use is held, and else the chopping
##   is over.
## Each hit starts the dial again. A press on the very frame the dial ends still counts for
## it, as a strong hit.
##
## A wound-up elf's hits count for more (ElfWound.work_scale()), and the beat stays the same.
##
## A child of the Elf (node "Chop"). Elf._handle_use calls start() with the tree a first
## press is for, and press() with any other while a dial is up, whichever way the elf faces.
## Elf._physics_process calls update() each frame after that. The first press hits at once,
## with a hop, and the later hits have none: facing past the trunk, they'd add up and take
## the elf round it. If a swing's whack_cooldown isn't over yet, the first hit waits for it,
## if Use stays held. It's only ever the first that waits.
##
## It ends early, and going on takes a new first press, when the tree is a stump or past
## chop_range, the elf has something in its arms, a pest or thief is there to whack, or
## Elf.stop_work() is called (it's hit, knocked out or has its controls off).
##
## ChopDials draws the dial from tree(), dial_share(), slice_from(), is_in_slice() and
## is_spoiled(). Two elves at one tree each have their own.

## A press in the slice has just hit [param tree]. That may have felled it.
signal strong_hit(tree: ChoppableTree)

## Seconds from a hit to the middle of the slice.
@export_range(0.1, 5.0, 0.01) var beat_time := 1.1
## Seconds the slice lasts.
@export_range(0.02, 2.0, 0.01) var beat_window := 0.25
## Whacks a strong hit counts as.
@export_range(1, 20) var strong_hits := 3

## The tree being chopped, or null. It may have been freed since.
var _tree: ChoppableTree
## True until the first hit, which waits for the elf's whack_cooldown.
var _waiting := false
## Seconds since the last hit.
var _age := 0.0
var _spoiled := false


## The first press at [param target]: a normal hit, now or once whack_cooldown is over.
func start(target: ChoppableTree) -> void:
	_tree = target
	_waiting = _elf()._whack_cooldown_left > 0.0
	if not _waiting:
		_hit(1, _elf()._hop_ahead())


## A new press of Use. True if it was for the dial, even if it did nothing; false if there's
## none, or it has just ended (the elf or the tree is no longer as it should be).
func press() -> bool:
	if not _can_go_on():
		stop()
		return false
	if is_in_slice():
		var target := _tree
		_hit(strong_hits, Vector3.ZERO)
		strong_hit.emit(target)
	elif not _waiting:
		_spoiled = true
	return true


## Ends the chopping, and its dial.
func stop() -> void:
	_tree = null
	_waiting = false
	_spoiled = false
	_age = 0.0


## One frame of it, after the frame's press: a normal hit or the end of it when the dial has
## gone round, or the end if it can't go on.
func update(delta: float) -> void:
	if not _can_go_on():
		stop()
		return
	if _waiting:
		if not _elf().use_held():
			stop()
		elif _elf()._whack_cooldown_left <= 0.0:
			_hit(1, Vector3.ZERO)
	elif _age >= dial_time():
		if _spoiled or _elf().use_held():
			_hit(1, Vector3.ZERO)
		else:
			stop()
	# Felled, it's over at once, with no dial for a frame.
	if not _can_go_on():
		stop()
	elif not _waiting:
		_age += delta


## The tree this elf has a dial up over, or null: none while its first hit waits.
func tree() -> ChoppableTree:
	return _tree if is_instance_valid(_tree) and not _waiting else null


## Seconds the dial takes to go round: to the end of the slice.
func dial_time() -> float:
	return beat_time + beat_window * 0.5


## How far round the dial is, 0 at the hit to 1 at its end. 0 with no dial.
func dial_share() -> float:
	return clampf(_age / dial_time(), 0.0, 1.0) if tree() else 0.0


## How far round the slice opens, as a share of the dial. It goes on to the end, 1.
func slice_from() -> float:
	return clampf((beat_time - beat_window * 0.5) / dial_time(), 0.0, 1.0)


## True while a new press would be a strong hit. Never on a spoiled dial.
func is_in_slice() -> bool:
	return tree() != null and not _spoiled and dial_share() >= slice_from()


## True from a press before the slice until the dial ends.
func is_spoiled() -> bool:
	return tree() != null and _spoiled


## Hits the tree for [param strength] whacks, more while wound up, and starts the dial again,
## with a swing that hops [param hop] (world, flat, m).
func _hit(strength: int, hop: Vector3) -> void:
	var elf := _elf()
	_waiting = false
	_spoiled = false
	_age = 0.0
	_tree.chop(elf.global_position, elf, strength)
	_hit_more(strength * (elf.wound().work_scale() - 1.0))
	elf._lean(elf._way_to(_tree))
	elf._swing(hop)


## Counts [param extra] whacks more for the hit it has just landed. Apart from it, so a normal
## hit still looks and sounds like one, and each part can drop a log.
func _hit_more(extra: float) -> void:
	if extra <= 0.0 or not is_instance_valid(_tree) or not _tree.is_choppable():
		return
	var elf := _elf()
	if _tree.old_tree():
		# work() isn't for that one.
		_tree.chop(elf.global_position, elf, extra)
	else:
		_tree.work(extra, elf.global_position, elf)


func _can_go_on() -> bool:
	var elf := _elf()
	return is_instance_valid(_tree) and _tree.is_choppable() and not elf.is_carrying() \
			and elf._flat_distance(_tree) <= elf.chop_range and elf.whack_target() == null


func _elf() -> Elf:
	return get_parent() as Elf

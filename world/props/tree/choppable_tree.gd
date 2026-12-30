class_name ChoppableTree
extends Node3D
## A tree elves whack for logs (its pine is a PineModel).
##
## An empty-handed elf's press whacks it, and holding on goes on (ElfReach.chop_target,
## then chop() from ElfChop). Each whack shakes it, and a strong one (worth more than one
## whack) shakes it harder, sounds lower and sends WoodChips flying. The TreeSaw,
## once the team has it, cuts it too (work()), and both count towards the same log: every
## hits_per_log whacks' worth knocks one out, loose on the ground log_toss from the trunk
## (Gathered), where it never ages.
## After logs_per_tree logs it's a stump, which
## can't be chopped and grows back to a full tree regrow_time later. reset()
## (which Day calls on group "choppable_trees" at day_started) makes it full
## again at once, and says so (refilled), which growing back doesn't.
##
## Its body (world layer) is solid as a stump too, only lower: packages fly over
## it, but nobody can stand where the tree grows back. The crown starts
## 0.8 m up and is wider than the body, so an elf can stand partly under it.
##
## On the day of the old tree's side job, one of the board's trees is it: that one has an
## OldTree child, which takes its whacks and shows and blocks in its place (old_tree()).
## regrow_time after that has fallen, this grows back in its place as an ordinary tree.
##
## In group "choppable_trees", so elves can find it, and SideJob.PLACES, for today's jobs.

## reset() made it full again: "Go!", not growing back.
signal refilled

## How high up the trunk a log comes out, in m.
const LOG_HEIGHT := 0.5
## How many times a shake swings there and back.
const SHAKE_SWINGS := 2.0
## How far short of a whole whack still counts as one: sawing adds up many small amounts.
const ROUNDING := 0.001

## What it drops (a log).
@export var item: DeliveryItem
## Whacks for one log.
@export_range(1, 20) var hits_per_log := 4
## Logs it gives before it's a stump.
@export_range(1, 20) var logs_per_tree := 3
## Seconds a stump takes to grow back.
@export_range(0.1, 300.0, 0.1) var regrow_time := 90.0
## How far from the trunk (flat, in m) a log lands, away from the elf (or the
## nearest free spot to that).
@export_range(0.3, 5.0, 0.05) var log_toss := 1.1
## Seconds the shake from a whack lasts.
@export_range(0.0, 2.0, 0.01) var shake_time := 0.2
## How far a whack tips the tree, in degrees.
@export_range(0.0, 45.0, 0.5) var shake_degrees := 6.0
## The same for a strong whack.
@export_range(0.0, 2.0, 0.01) var strong_shake_time := 0.32
@export_range(0.0, 45.0, 0.5) var strong_shake_degrees := 15.0
## How high its top is, in m: where the ChopDials' dial stands.
@export_range(0.0, 10.0, 0.05) var top_height := 2.55

## Whacks' worth of work since the last log.
var _hits := 0.0
## Logs given since it was last full.
var _logs := 0
## Seconds until a stump is a tree again (0 while it's a tree).
var _regrow_left := 0.0
## Seconds left of the shake, and the axis (local) it tips round.
var _shake_left := 0.0
## How long that one lasts in all, and how far it tips.
var _shake_length := 0.0
var _shake_size := 0.0
var _shake_axis := Vector3.RIGHT
## Takes over from this one, on its day. Else null.
var _old_tree: OldTree

@onready var _full: Node3D = $Full
@onready var _stump: Node3D = $Stump
@onready var _trunk_shape: CollisionShape3D = $Body/TrunkShape
@onready var _stump_shape: CollisionShape3D = $Body/StumpShape


func _ready() -> void:
	add_to_group(&"choppable_trees")
	add_to_group(SideJob.PLACES)
	reset()


## Today's side jobs, from SideJobs: with the old tree's among them, one of the trees
## becomes it (OldTree.pick()).
func set_todays_jobs(jobs: Array[StringName]) -> void:
	if _old_tree:
		_old_tree.free()
		_old_tree = null
	if SideJob.OLD_TREE in jobs and OldTree.pick(get_tree()) == self:
		_old_tree = (load(OldTree.SCENE_PATH) as PackedScene).instantiate() as OldTree
		add_child(_old_tree)
	reset()


## The old tree this one is today, or null.
func old_tree() -> OldTree:
	return _old_tree


func _physics_process(delta: float) -> void:
	if _old_tree:
		_wait_for_old_tree(delta)
		return
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		_show_shake()
	if not is_choppable():
		_regrow_left -= delta
		if _regrow_left <= 0.0:
			_fill()


## Counts regrow_time from when the old tree is down, then grows back without it.
func _wait_for_old_tree(delta: float) -> void:
	if not _old_tree.is_felled():
		_regrow_left = regrow_time
		return
	_regrow_left -= delta
	if _regrow_left <= 0.0:
		_old_tree.queue_free()
		_old_tree = null
		_fill()


## True while it's a tree, false as a stump.
func is_choppable() -> bool:
	if _old_tree:
		return _old_tree.is_standing()
	return _logs < logs_per_tree


## Whole whacks' worth since the last log (0 to hits_per_log - 1), or all of them on the
## old tree.
func hits() -> int:
	return _old_tree.taken() if _old_tree else floori(_hits + ROUNDING)


## How far it is to the next log, 0 to 1 (0 as a stump and on the old tree).
func log_progress() -> float:
	return clampf(_hits / hits_per_log, 0.0, 1.0)


## Logs it has given since it was last full, up to logs_per_tree.
func logs_out() -> int:
	return _logs


## One hit from [param from] (world): sounds, shakes the tree away from there and
## counts as [param strength] whacks, but never gives more than one log. The log lands on
## the ground ([param elf], if given, chopped it: Gathered.give). Returns the log it
## dropped, or null (every other whack, any on the old tree, and any on a stump, which
## does nothing).
func chop(from: Vector3, elf: Elf = null, strength := 1.0) -> Package:
	if not is_choppable():
		return null
	var strong := strength > 1.0
	Sfx.play(&"whack_strong" if strong else &"whack")
	var away := _away_from(from)
	if strong:
		WoodChips.spawn(get_parent(), global_position + Vector3.UP * LOG_HEIGHT, -away)
	if _old_tree:
		_old_tree.whack(away, roundi(strength))
		return null
	_shake_axis = (global_basis.inverse() * Vector3.UP.cross(away)).normalized()
	_shake_length = strong_shake_time if strong else shake_time
	_shake_size = strong_shake_degrees if strong else shake_degrees
	_shake_left = _shake_length
	return work(strength, from, elf)


## Counts [param amount] whacks' worth of work from [param from] (world), with no sound or
## shake: a chop()'s, or a bit of sawing. A log lands on the far side from there, as
## in chop(). Returns the log it dropped, or null. Nothing on a stump or the old tree.
func work(amount: float, from: Vector3, elf: Elf = null) -> Package:
	if _old_tree or not is_choppable():
		return null
	_hits += amount
	if _hits < hits_per_log - ROUNDING:
		return null
	# What's over counts towards the next log.
	_hits = maxf(_hits - hits_per_log, 0.0)
	_logs += 1
	if not is_choppable():
		_hits = 0.0
		_regrow_left = regrow_time
		_show_state()
	var away := _away_from(from)
	var out := global_position + Vector3.UP * LOG_HEIGHT
	var land := global_position + away * log_toss
	if elf:
		return Gathered.give(elf, item, out, 0.0, land)
	return Gathered.drop(get_parent(), item, out, land)


## Where its top is (world), or the old tree's.
func top() -> Vector3:
	return global_position + Vector3.UP * (_old_tree.top_height if _old_tree else top_height)


## Which way (world, flat, 1 long) the trunk is from [param from].
func _away_from(from: Vector3) -> Vector3:
	var away := global_position - from
	away.y = 0.0
	return away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK


## A full tree again at once, for the day's start (_fill()). Emits refilled.
func reset() -> void:
	_fill()
	refilled.emit()


## A full tree again, upright: no whacks or logs counted, no regrow or shake
## under way.
func _fill() -> void:
	_hits = 0.0
	_logs = 0
	_regrow_left = 0.0
	_shake_left = 0.0
	if _old_tree:
		_old_tree.reset()
	_show_shake()
	_show_state()


## Shows the tree or the stump, with the trunk solid only for the tree (the
## stump's low shape always is). None of them on the old tree, which has its own.
func _show_state() -> void:
	_full.visible = is_choppable() and not _old_tree
	_stump.visible = not is_choppable() and not _old_tree
	_trunk_shape.set_deferred(&"disabled", not is_choppable() or _old_tree != null)
	_stump_shape.set_deferred(&"disabled", _old_tree != null)


## Tips the tree for where the shake is: away from the whack first, swinging
## and dying down to upright.
func _show_shake() -> void:
	var left := _shake_left / _shake_length if _shake_length > 0.0 else 0.0
	var angle := deg_to_rad(_shake_size) * left * sin((1.0 - left) * TAU * SHAKE_SWINGS)
	_full.basis = Basis(_shake_axis, angle)

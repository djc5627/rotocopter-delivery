class_name ElfGather
extends Node
## Gathering by holding the action button: harvesting a harvest bin
## (ItemBin.harvest, the spore patch) into the elf's bag (ElfBag).
##
## A child of the Elf (node "Gather"). Elf._handle_act calls start() with
## ElfReach.gather_target() when a press has nothing to whack (it then
## doesn't swing or pick up), and Elf._physics_process calls update() each
## frame after it, so the press frame already counts.
##
## Harvesting: while the button stays held, the elf stays empty-handed and
## within pickup_range (flat) of the bin, the bag has a free slot and the bin
## can_take(), the bin's harvest ring (ItemBin.harvest_ring) fills over its
## harvest_time. When full, one take() goes into the bag and the ring starts
## again. It stops (and a new press is needed) when any of those fails: the
## ring empties, since unlike packing the progress isn't kept.
##
## Built so another kind of gather target (a fishing spot) can join start()
## and update() alongside the harvest bin.

## The harvest bin being harvested, or null.
var _bin: ItemBin
## Harvest progress towards the next item, 0 to 1.
var _progress := 0.0


## Starts gathering from [param target] (from ElfReach.gather_target): a
## harvest ItemBin starts a harvest hold at 0. Anything else is ignored.
func start(target: Node3D) -> void:
	stop()
	if target is ItemBin and (target as ItemBin).harvest:
		_bin = target as ItemBin
		_progress = 0.0


## One frame of gathering: adds delta / harvest_time while the hold still
## counts, bagging an item each time it fills; otherwise stops.
func update(delta: float) -> void:
	if _bin == null:
		return
	if not _can_harvest():
		stop()
		return
	_progress += delta / _bin.harvest_time
	if _progress >= 1.0:
		var package := _bin.take()
		if package:
			_elf().bag().add(package.item)
			package.free()
		_progress = 0.0
		if not _can_harvest():
			stop()
			return
	_bin.harvest_ring().set_progress(_progress, _bin)


## Stops any gathering: the ring empties and the progress is dropped.
func stop() -> void:
	if is_instance_valid(_bin):
		_bin.harvest_ring().set_progress(0.0)
	_bin = null
	_progress = 0.0


## The harvest bin being harvested now, or null.
func harvest_bin() -> ItemBin:
	return _bin if is_instance_valid(_bin) else null


## How far towards the next harvested item (0 to 1), 0 when not harvesting.
func progress() -> float:
	return _progress if harvest_bin() else 0.0


## True while the harvest hold still counts: the button held, empty-handed,
## in reach, a free bag slot and something to take.
func _can_harvest() -> bool:
	var elf := _elf()
	if not is_instance_valid(_bin) or not _bin.harvest or not _bin.can_take():
		return false
	if not elf.act_held() or elf.is_carrying() or not elf.bag().has_room():
		return false
	var offset := _bin.global_position - elf.global_position
	return Vector2(offset.x, offset.z).length() <= elf.pickup_range


func _elf() -> Elf:
	return get_parent() as Elf

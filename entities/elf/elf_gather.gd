class_name ElfGather
extends Node
## Gathering by holding Use: harvesting a harvest bin
## (ItemBin.harvest, the spore patch) and fishing at a FishingSpot. What it
## gathers goes into a box nearby or on the ground (Gathered.give).
##
## A child of the Elf (node "Gather"). Elf._handle_use calls start() with
## ElfReach.gather_target() when a press has nothing to whack (it then
## doesn't swing or pack), and Elf._physics_process calls update() each
## frame after it, so the press frame already counts.
##
## Harvesting: while Use stays held, the elf stays empty-handed and
## within pickup_range (flat) of the bin and the bin can_take(), the bin's
## harvest ring (ItemBin.harvest_ring) fills over its harvest_time. When full, one item is gathered and the ring starts
## again. It stops (and a new press is needed) when any of those fails: the
## ring empties, since unlike packing the progress isn't kept.
##
## Fishing (FishingSpot): a press at a free spot in reach starts the cast,
## which fills while Use stays held (FishingSpot.cast_tick); letting
## go mid-cast cancels it. Once the bobber is out, the elf's Use presses go to
## the spot (FishingSpot.reel_in): ElfReach.whack_target is null and
## gather_target is the elf's own spot while it fishes, so Elf._handle_use
## sends the press here (start() with the spot already being fished) instead
## of whacking, swinging or packing. Walking out of the spot's reach
## or picking something up cancels it with no popup.

## How high over the bin's origin (m) a harvested item starts its hop.
const GATHER_HEIGHT := 0.3

## The harvest bin being harvested, or null.
var _bin: ItemBin
## Harvest progress towards the next item, 0 to 1.
var _progress := 0.0
## The fishing spot this elf is fishing at, or null.
var _spot: FishingSpot


## Starts gathering from [param target] (from ElfReach.gather_target): a
## harvest ItemBin starts a harvest hold at 0, and a FishingSpot starts a
## cast. A press on the spot this elf is already fishing at reels in
## (FishingSpot.reel_in). Anything else is ignored.
func start(target: Node3D) -> void:
	if target is FishingSpot and target == fishing_spot():
		_spot.reel_in()
		if _spot.fisher() != _elf():
			_spot = null
		return
	stop()
	if target is ItemBin and (target as ItemBin).harvest:
		_bin = target as ItemBin
		_progress = 0.0
	elif target is FishingSpot and (target as FishingSpot).begin(_elf()):
		_spot = target as FishingSpot


## One frame of gathering: adds delta / harvest_time while the hold still
## counts, gathering an item each time it fills; otherwise stops. Fishing:
## feeds the cast hold, or cancels the round if the elf can't go on.
func update(delta: float) -> void:
	if _spot != null:
		_update_fishing(delta)
	if _bin == null:
		return
	if not _can_harvest():
		stop()
		return
	_progress += delta / _bin.harvest_time
	if _progress >= 1.0:
		var package := _bin.take()
		if package:
			Gathered.give(_elf(), package.item, _bin.global_position + Vector3.UP * GATHER_HEIGHT,
					package.lifetime)
			package.free()
		_progress = 0.0
		if not _can_harvest():
			stop()
			return
	_bin.harvest_ring().set_progress(_progress, _bin)


## Stops any gathering: the ring empties and the progress is dropped, and a
## fishing round is cancelled (no popup).
func stop() -> void:
	if is_instance_valid(_bin):
		_bin.harvest_ring().set_progress(0.0)
	_bin = null
	_progress = 0.0
	if fishing_spot():
		_spot.cancel()
	_spot = null


## The fishing spot this elf is fishing at now (from the start of its cast to
## the end of the round), or null.
func fishing_spot() -> FishingSpot:
	if is_instance_valid(_spot) and _spot.fisher() == _elf():
		return _spot
	return null


## True once this elf's bobber is out (waiting or in the bite window): its
## presses then reel in rather than whack or swing.
func is_fishing() -> bool:
	var spot := fishing_spot()
	return spot != null and spot.phase() != FishingSpot.Phase.CASTING


## One frame of fishing: lets go of a spot whose round ended; cancels it when
## the elf is out of reach or carrying, or lets go mid-cast; otherwise feeds the
## cast hold.
func _update_fishing(delta: float) -> void:
	if fishing_spot() == null:
		_spot = null
		return
	var elf := _elf()
	var casting := _spot.phase() == FishingSpot.Phase.CASTING
	if not _spot.in_reach(elf) or elf.is_carrying() or (casting and not elf.use_held()):
		_spot.cancel()
		_spot = null
		return
	if casting:
		_spot.cast_tick(delta)


## The harvest bin being harvested now, or null.
func harvest_bin() -> ItemBin:
	return _bin if is_instance_valid(_bin) else null


## How far towards the next harvested item (0 to 1), 0 when not harvesting.
func progress() -> float:
	return _progress if harvest_bin() else 0.0


## True while the harvest hold still counts: the button held, empty-handed,
## in reach and something to take.
func _can_harvest() -> bool:
	var elf := _elf()
	if not is_instance_valid(_bin) or not _bin.harvest or not _bin.can_take():
		return false
	if not elf.use_held() or elf.is_carrying():
		return false
	var offset := _bin.global_position - elf.global_position
	return Vector2(offset.x, offset.z).length() <= elf.pickup_range


func _elf() -> Elf:
	return get_parent() as Elf

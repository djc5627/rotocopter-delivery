class_name ElfGather
extends Node
## Gathering by holding Use: harvesting a harvest bin
## (ItemBin.harvest, the spore patch) and hauling the net at a FishingSpot. What it
## harvests lands on the ground (Gathered.give).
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
## Fishing (FishingSpot): a press throws the net in, or is one for the big fish
## (FishingSpot.press). While Use stays held after a press at a net that's out, the elf
## hauls (FishingSpot.haul). That stops, and needs a new press, when the elf lets go,
## walks out of the spot's reach or picks something up, and when the net is full. While the
## big fish is on it only waits, and goes on once that's over; holding is never a press at
## the fish. The net keeps its fish and its progress, but only fills on without an
## elf with FishingSpot.fills_itself.
##
## A wound-up elf does both faster (ElfWound.work_scale()).

## How high over the bin's origin (m) a harvested item starts its hop.
const GATHER_HEIGHT := 0.3

## The harvest bin being harvested, or null.
var _bin: ItemBin
## Harvest progress towards the next item, 0 to 1.
var _progress := 0.0
## The fishing spot this elf holds Use at, to haul its net, or null.
var _spot: FishingSpot


## Starts gathering from [param target] (from ElfReach.gather_target): a
## harvest ItemBin starts a harvest hold at 0, and a FishingSpot gets a press
## (FishingSpot.press) and starts hauling. Anything else is ignored.
func start(target: Node3D) -> void:
	stop()
	if target is ItemBin and (target as ItemBin).harvest:
		_bin = target as ItemBin
		_progress = 0.0
	elif target is FishingSpot:
		var spot := target as FishingSpot
		spot.press(_elf())
		_spot = spot


## One frame of gathering, or more than one's worth while wound up: adds delta /
## harvest_time while the hold still counts, gathering an item each time it fills;
## otherwise stops. With the net it hauls, or stops if the elf can't go on.
func update(delta: float) -> void:
	delta *= _elf().wound().work_scale()
	if hauling_spot():
		_spot.haul(delta)
	elif not _is_holding_spot():
		_spot = null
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


## Stops any gathering: the ring empties and the progress is dropped. The net stays out.
func stop() -> void:
	if is_instance_valid(_bin):
		_bin.harvest_ring().set_progress(0.0)
	_bin = null
	_progress = 0.0
	_spot = null


## The fishing spot whose net this elf is hauling now, or null.
func hauling_spot() -> FishingSpot:
	return _spot if _is_holding_spot() and _spot.state() == FishingSpot.State.OUT else null


## The harvest bin being harvested now, or null.
func harvest_bin() -> ItemBin:
	return _bin if is_instance_valid(_bin) else null


## How far towards the next harvested item (0 to 1), 0 when not harvesting.
func progress() -> float:
	return _progress if harvest_bin() else 0.0


## True while the hold at the net still counts, also with the big fish on.
func _is_holding_spot() -> bool:
	return is_instance_valid(_spot) and _elf().use_held() and _spot.can_use(_elf())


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

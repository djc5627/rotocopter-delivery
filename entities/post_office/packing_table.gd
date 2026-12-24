class_name PackingTable
extends ItemSlots
## The post office's packing table (a sawn stump with tools on it), where boxes are
## made out of the wood in the post office's wood bin (wood()).
##
## One slot (ItemSlots), where any item, open box or package can stand, put there
## and taken off with Grab (ElfGrab). A box standing on it is sealed as on any other
## slot (Package.work_seal).
##
## With nothing on it, or a loose item, a box can be made (can_make()). Empty-handed
## elves in reach holding Use work at it (ElfPack): each one calls work(delta) every
## physics frame it holds, so one elf fills the ProgressRing over the table in
## craft_time and each extra elf adds the same rate again. Finishing takes one
## wood, and the new open box stands on the table, with the item that was there in
## it.
##
## Letting go pauses the ring and keeps the progress, and so does running out of
## wood; putting something on or taking it off loses it. Either of those, and
## finishing, also starts a new job(): an elf's hold only counts for the job it
## was started on, so each needs a new press for the next.
##
## In group "packing_tables", so elves can find it.

## Seconds one elf takes to make a box. Each extra elf holding adds the same rate
## again.
@export_range(0.1, 10.0, 0.05) var craft_time := 1.0
## The bin the wood comes from. Null uses the nearest stored one of something that
## isn't packable (logs) in the same post office (under this table's parent).
@export var wood_bin: ItemBin
## Height of the table top (where things rest), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8
## What pops up over the table when there's no wood to work with.
@export var needs_wood_text := "Needs wood!"
## How high over the table (m) that starts.
@export_range(0.0, 4.0, 0.05) var needs_wood_height := 1.5

## Work done so far, 0 to 1.
var _progress := 0.0
var _job := 0

@onready var _ring: ProgressRing = $Ring


func _ready() -> void:
	super()
	add_to_group(&"packing_tables")


## Where (global) what's on the table stands: the middle of its top.
func slot_position(_i: int) -> Vector3:
	return to_global(Vector3(0.0, table_height, 0.0))


## The table itself: it's all one slot.
func slot_node(_i: int) -> Node3D:
	return $Table


## What's on the table, or null.
func current() -> Package:
	return thing_at(0)


## True if nothing is on the table.
func is_empty() -> bool:
	return current() == null


## How far the work on it has got (0 to 1).
func progress() -> float:
	return _progress


## A number for the box there is to make now: it changes when something goes on or
## comes off, and when a box is finished.
func job() -> int:
	return _job


## The bin the wood comes from (see wood_bin), or null.
func wood() -> ItemBin:
	if is_instance_valid(wood_bin):
		return wood_bin
	var best: ItemBin = null
	var best_distance := INF
	for node in get_parent().find_children("*", "ItemBin", true, false):
		var bin := node as ItemBin
		if not bin.stored or not bin.active or bin.item == null or bin.item.packable:
			continue
		var distance := global_position.distance_squared_to(bin.global_position)
		if distance < best_distance:
			best = bin
			best_distance = distance
	return best


## True if there's wood for a box.
func has_wood() -> bool:
	var bin := wood()
	return bin != null and bin.can_take()


## True if [param thing] could go on the table now. It has only slot 0.
func can_place(thing: Package, i := 0) -> bool:
	return super(thing, i)


## Puts [param thing] on the table. Returns false (and leaves it alone) if it can't
## go on (can_place()).
func place(thing: Package, i := 0) -> bool:
	return super(thing, i)


## True if a box can be made here: there's nothing on the table, or a loose item to
## make it round.
func can_make() -> bool:
	return is_empty() or current().is_item()


## One elf's work for [param delta] seconds on a new box. True on the call that
## finishes it: it then stands on the table. With no wood nothing happens, and the
## progress stays. Nor does anything with a box or a package there.
func work(delta: float) -> bool:
	if not can_make() or not has_wood():
		return false
	_progress += delta / craft_time
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return false
	# It's used up: only its count matters.
	wood().take().free()
	var box := package_scene.instantiate() as Package
	box.open = true
	if is_empty():
		place(box)
	else:
		plate(box, 0)
	return true


## Pops up needs_wood_text over the table.
func ask_for_wood() -> void:
	FloatingText.spawn(self, needs_wood_text, global_position + Vector3.UP * needs_wood_height,
			Color.WHITE, 48)


func _slots_changed() -> void:
	_next_job()


## There's something else to do now: no progress, and every hold is over.
func _next_job() -> void:
	_job += 1
	_progress = 0.0
	_ring.set_progress(0.0)

class_name PackingTable
extends ItemSlots
## The post office's packing table (a sawn stump with tools on it), where there's always a
## box to pack while there's wood in the post office's wood bin (wood()).
##
## One slot (ItemSlots), where any item, open box or package can stand, put there
## and taken off with Grab (ElfGrab). A box standing on it is sealed as on any other
## slot (Package.work_seal).
##
## With nothing on it, a new open box pops up there after refill_time, for one wood. A loose
## item left there (there was no box to put it in) gets the box round it instead. With no wood
## it pops up needs_wood_text, once, and again when an elf presses Use at it
## (ask_for_wood()); the first wood to reach the bin becomes a box straight away.
##
## In group "packing_tables", so elves can find it.

## Seconds the table is without a box before the next one is there.
@export_range(0.0, 10.0, 0.05) var refill_time := 0.4
## Seconds a new box takes to pop up to its full size.
@export_range(0.01, 2.0, 0.01) var pop_time := 0.2
## The bin the wood comes from. Null uses the nearest stored one of something that
## isn't packable (logs) in the same post office (under this table's parent).
@export var wood_bin: ItemBin
## Height of the table top (where things rest), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8
## What pops up over the table when there's no wood to work with.
@export var needs_wood_text := "Needs wood!"
## How high over the table (m) that starts.
@export_range(0.0, 4.0, 0.05) var needs_wood_height := 1.5

## How long it has been without a box or a package (s).
var _without_box := 0.0
## Whether it has said it needs wood since something was last taken off it.
var _has_asked := false


func _ready() -> void:
	super()
	add_to_group(&"packing_tables")


func _physics_process(delta: float) -> void:
	if not wants_box():
		return
	_without_box += delta
	if _without_box < refill_time:
		return
	if has_wood():
		_make_box()
	elif not _has_asked and is_empty() and wood():
		ask_for_wood()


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


## True if there's no box here: nothing on the table, or only a loose item.
func wants_box() -> bool:
	return is_empty() or current().is_item()


## Pops up needs_wood_text over the table.
func ask_for_wood() -> void:
	_has_asked = true
	FloatingText.spawn(self, needs_wood_text, global_position + Vector3.UP * needs_wood_height,
			Color.WHITE, 48)


func _slots_changed() -> void:
	_without_box = 0.0
	_has_asked = false


## Stands a new open box on the table for one wood, round the item there if there's one.
func _make_box() -> void:
	# It's used up: only its count matters.
	wood().take().free()
	var box := package_scene.instantiate() as Package
	box.open = true
	if is_empty():
		place(box)
	else:
		plate(box, 0)
	box.pop_up(pop_time)

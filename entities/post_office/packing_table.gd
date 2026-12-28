class_name PackingTable
extends ItemSlots
## The post office's packing table (a sawn stump with tools on it), where there's always a
## box to pack.
##
## One slot (ItemSlots), where any item, open box or package can stand, put there
## and taken off with Grab (ElfGrab). A box standing on it is sealed as on any other
## slot (Package.work_seal).
##
## With nothing on it, a new open box pops up there after refill_time, for free. A loose
## item left there (there was no box to put it in) gets the box round it instead.
##
## In group "packing_tables".

## Seconds the table is without a box before the next one is there.
@export_range(0.0, 10.0, 0.05) var refill_time := 0.4
## Seconds a new box takes to pop up to its full size.
@export_range(0.01, 2.0, 0.01) var pop_time := 0.2
## Height of the table top (where things rest), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8

## How long it has been without a box or a package (s).
var _without_box := 0.0


func _ready() -> void:
	super()
	add_to_group(&"packing_tables")


func _physics_process(delta: float) -> void:
	if not wants_box():
		return
	_without_box += delta
	if _without_box >= refill_time:
		_make_box()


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


func _slots_changed() -> void:
	_without_box = 0.0


## Stands a new open box on the table, round the item there if there's one.
func _make_box() -> void:
	var box := package_scene.instantiate() as Package
	box.open = true
	if is_empty():
		place(box)
	else:
		plate(box, 0)
	box.pop_up(pop_time)

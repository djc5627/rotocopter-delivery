class_name PackingTable
extends ItemSlots
## The post office's packing table (a sawn stump with tools on it): one more slot (ItemSlots),
## for a pile of items or a package, put there and taken off with Grab (ElfGrab). It's the only
## place in the post office where a pile is boxed up (Package.work_seal), and the package stays
## on it until somebody takes it.
##
## In group "packing_tables".

## Height of the table top (where things rest), in m.
@export_range(0.1, 3.0, 0.05) var table_height := 0.8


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


## True if [param thing] could go on the table now. It has only slot 0.
func can_place(thing: Package, i := 0) -> bool:
	return super(thing, i)


## Puts [param thing] on the table. Returns false (and leaves it alone) if it can't
## go on (can_place()).
func place(thing: Package, i := 0) -> bool:
	return super(thing, i)

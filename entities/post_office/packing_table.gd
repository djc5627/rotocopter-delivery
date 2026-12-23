class_name PackingTable
extends ItemSlots
## The post office's packing table (a sawn stump with tools on it), where items
## are sealed into packages and boxes are made, both out of the wood in the
## post office's wood bin (wood()).
##
## One slot (ItemSlots). From an elf it only takes a loose packable item: one
## carrying that puts it on top with its Grab button, and an empty-handed one takes
## it back (ElfGrab). Boxes, packages and logs only go on when the slot is named
## (can_place()), and there's nothing to work at while one is there (work()).
##
## Empty-handed elves in reach holding Use work at it: each one calls
## work(delta, its _pick_up) every physics frame it holds, so one elf fills the
## ProgressRing over the table in pack_time (an item on it) or craft_time (an
## empty table) and each extra elf adds the same rate again. Finishing takes one
## wood. The item then becomes a package: it goes into the first free slot of the
## counter (or the nearest PackageCounter with room), or with none free drops
## loose drop_offset in front of the table. At an empty table it's an empty open
## box, in the arms of the elf whose work finished it.
##
## Letting go pauses the ring and keeps the progress, and so does running out of
## wood; putting an item on or taking it off loses it. Any of those two, and
## finishing, also starts a new job(): an elf's hold only counts for the job it
## was started on, so each needs a new press for the next.
##
## In group "packing_tables", so elves can find it.

## Emitted when an item is sealed: [param package] is now a package, on the
## counter or loose in front of the table. Not for a box that's made.
signal item_packed(package: Package)

## Seconds one elf takes to make a box at the empty table. Each extra elf holding
## adds the same rate again.
@export_range(0.1, 10.0, 0.05) var craft_time := 1.5
## Seconds one elf takes to seal the item on it. Each extra elf holding adds the
## same rate again.
@export_range(0.1, 10.0, 0.05) var pack_time := 1.5
## Where (local, +Z is the front) the package drops when the counter is full.
@export var drop_offset := Vector3(0.0, 0.0, 0.9)
## The counter packages go to. Null uses the nearest PackageCounter with room.
@export var counter: PackageCounter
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


## A number for what there is to do now: it changes when an item goes on or comes
## off, and when a package or a box is finished.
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


## True if there's wood for a package or a box.
func has_wood() -> bool:
	var bin := wood()
	return bin != null and bin.can_take()


## True if [param thing] could go on the table now. With no slot named it's what an
## elf may put there: only a loose packable item. On slot 0, anything.
func can_place(thing: Package, i := -1) -> bool:
	if i < 0:
		return is_instance_valid(thing) and _is_packable(thing) and super(thing, 0)
	return super(thing, i)


## Puts [param thing] on the table. Returns false (and leaves it alone) if it can't
## go on (can_place(), with no slot named too).
func place(thing: Package, i := -1) -> bool:
	return can_place(thing, i) and super(thing, maxi(i, 0))


## One elf's work for [param delta] seconds: on the item on the table, or on a box
## at the empty table. Returns true on the call that finishes it. A finished box
## goes to [param give_box] (called with the Package), which puts it in that elf's
## arms. With no wood nothing happens, and the progress stays. Nor does anything
## with something on the table that isn't a packable item.
##
## Not the Elf itself: Elf refers to this class, and with this one referring back
## Godot often crashes while quitting.
func work(delta: float, give_box: Callable) -> bool:
	if not (is_empty() or _is_packable(current())) or not has_wood():
		return false
	_progress += delta / (craft_time if is_empty() else pack_time)
	if _progress < 1.0:
		_ring.set_progress(_progress, self)
		return false
	# It's used up: only its count matters.
	wood().take().free()
	if is_empty():
		_make_box(give_box)
	else:
		_seal()
	return true


## Pops up needs_wood_text over the table.
func ask_for_wood() -> void:
	FloatingText.spawn(self, needs_wood_text, global_position + Vector3.UP * needs_wood_height,
			Color.WHITE, 48)


## Makes a new empty box and hands it to [param give_box].
func _make_box(give_box: Callable) -> void:
	_next_job()
	var box := package_scene.instantiate() as Package
	box.open = true
	box.lifetime = 0.0
	give_box.call(box)


## The item becomes a package: onto the counter, or loose in front.
func _seal() -> void:
	var package := current()
	_slots[0] = null
	_next_job()
	package.seal()
	Sfx.play(&"box_packed")
	var to := _counter_with_room()
	if to == null or not to.add_package(package):
		_drop_loose(package, to_global(drop_offset))
	item_packed.emit(package)


## True for a loose item that can be sealed here.
func _is_packable(thing: Package) -> bool:
	return thing.is_item() and thing.item.packable


func _slots_changed() -> void:
	_next_job()


## There's something else to do now: no progress, and every hold is over.
func _next_job() -> void:
	_job += 1
	_progress = 0.0
	_ring.set_progress(0.0)


## The counter export if it has room, else the nearest PackageCounter with
## room, or null.
func _counter_with_room() -> PackageCounter:
	if is_instance_valid(counter):
		return counter if counter.has_room() else null
	var best: PackageCounter = null
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var candidate := node as PackageCounter
		if candidate == null or not candidate.has_room():
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best

class_name LostPackages
extends Node
## The safety net for packages no one can reach: a loose package that rests
## more than max_height above the ground (on a roof, on the kiosk) or outside
## board_area for return_delay seconds is sent back:
## - an unpacked item (an item with no box yet) just vanishes: the bins never
##   run out;
## - anything else goes back on the counter (PackageCounter.return_package: a
##   free slot, or loose in front of it when it's full);
## - with no counter (older boards and the handcart), back to the shelf
##   (PackageShelf.return_order): it vanishes, and its order is put back on
##   the shelf (or in its queue) if that customer is still waiting;
## - with neither, it just vanishes.
##
## Watches group "packages" each physics frame. Only loose ones count:
## loose_time() >= 0 (not flying, held, claimed or spent) and not in an elf's
## arms (an elf's package stays in the group, with its loose_time paused).
## Counter, table, shelf, handcart and board-thief packages are out of the
## group already.
## A package that comes back within reach (or gets picked up) starts over.
##
## Works in global coordinates with the ground at y = 0, so the board is
## expected at the world origin.

## Emitted when a lost package is sent back, just before it goes back on the
## counter (or vanishes).
signal package_returned(package: Package)

## The counter lost boxes go back to. Left empty (the counter is in a layout
## scene), the first in group "package_counters" once the board is ready.
@export var counter: PackageCounter
## Used only with no counter: the shelf lost packages' orders go back to. Left
## empty, the first in group "package_shelves" once the board is ready.
@export var shelf: PackageShelf
## The board's area on the ground (x, z), in m. A package outside it is lost.
@export var board_area := Rect2(-12, -9, 24, 15.2)
## A package resting more than this above the ground (m) is lost.
@export_range(0.2, 10.0, 0.1) var max_height := 1.0
## Seconds a package has to be out of reach before it's sent back.
@export_range(0.0, 30.0, 0.1) var return_delay := 3.0

## Package → seconds it has been out of reach in a row.
var _lost_for := {}


func _ready() -> void:
	# The counter and shelf join their groups in their own _ready, which may
	# come later.
	if not is_instance_valid(counter):
		_find_counter.call_deferred()
	if not is_instance_valid(shelf):
		_find_shelf.call_deferred()


func _physics_process(delta: float) -> void:
	var in_arms: Array[Package] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			in_arms.append(elf.carried_package())
	var still := {}
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.is_queued_for_deletion() or package.loose_time() < 0.0 \
				or in_arms.has(package) or not is_out_of_reach(package.global_position):
			continue
		var time: float = _lost_for.get(package, 0.0) + delta
		if time >= return_delay:
			_return(package)
			continue
		still[package] = time
	# Anything not lost this frame (back in reach, picked up, gone) starts over.
	_lost_for = still


## True if a package resting at [param point] (global) can't be reached: too
## high above the ground or off the board.
func is_out_of_reach(point: Vector3) -> bool:
	return point.y > max_height or not board_area.has_point(Vector2(point.x, point.z))


## With no counter set, takes the first PackageCounter in group
## "package_counters".
func _find_counter() -> void:
	if is_instance_valid(counter) or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		var found := node as PackageCounter
		if found and not found.is_queued_for_deletion():
			counter = found
			return


## With no shelf set, takes the first PackageShelf in group "package_shelves".
func _find_shelf() -> void:
	if is_instance_valid(shelf) or not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"package_shelves"):
		var found := node as PackageShelf
		if found and not found.is_queued_for_deletion():
			shelf = found
			return


func _return(package: Package) -> void:
	package_returned.emit(package)
	if package.item != null and not package.packed:
		package.vanish()
		return
	_find_counter()
	if is_instance_valid(counter):
		counter.return_package(package)
		return
	_find_shelf()
	if is_instance_valid(shelf):
		shelf.return_order(package)
	else:
		package.vanish()

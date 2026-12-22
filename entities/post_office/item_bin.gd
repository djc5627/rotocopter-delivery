class_name ItemBin
extends Node3D
## A bin of one DeliveryItem (placeholder: a greybox crate with a copy of its
## item's model on top). By default it never runs out: take() makes a new
## unpacked item each time. With max_stock set it holds that many, starts
## full, and regrows one every regrow_time while below full (the spore patch).
## A layout can switch a bin off (active = false): hidden, not solid, and
## nothing to take.
##
## In group "item_bins" while active, so elves can find it. An empty-handed
## elf within its pickup_range of the bin takes an unpacked item with its
## Grab button (ElfGrab), facing first, then nearest, against
## counters and tables; bins that can't can_take() are skipped.
##
## If it has a child node "Stock", its first stock() children are shown and
## the rest hidden (all shown while bottomless).
##
## A stored bin (stored = true) only holds what was deposited: deposit()
## raises its count and take() lowers it, with no cap and no regrow
## (max_stock and regrow_time are ignored). It starts each day at start_stock:
## the board is loaded afresh every morning. reset_stock() leaves it alone,
## since elves can already deposit during the countdown before day_started. Its
## child Label3D "Count" shows the count, greyed at 0; other bins hide it.
## The post office's bins are stored ones, filled by its DepositZone.
##
## With hand_out off (the wood bin) an elf's Grab never takes from it; take()
## and deposit() still work.
##
## A harvest bin (harvest = true, the spore patch) can't be taken from by a
## press: ElfReach skips it in bin_in_reach and grab_target. An empty-handed
## elf holds its Use button at it instead (ElfGather): a
## ProgressRing over the bin (harvest_ring(), added in code the first time
## it's asked for) fills over harvest_time, then one item goes into a box
## nearby or on the ground (Gathered).

## Emitted when the stock changes (a take, a regrow, a deposit or a reset),
## with the new stock.
signal stock_changed(stock: int)

## The item this bin hands out (and shows on top).
@export var item: DeliveryItem:
	set(value):
		item = value
		if is_node_ready():
			_show_model()
## The package scene take() makes.
@export var package_scene: PackedScene = preload("res://entities/package/package.tscn")
## Lifetime (Package.lifetime) of the items it makes: 0 keeps one lying loose
## until someone picks it up.
@export_range(0.0, 60.0, 0.5) var package_lifetime := 0.0
## Off: hidden, its body collides with nothing, out of group "item_bins", and
## take() gives nothing.
@export var active := true:
	set(value):
		active = value
		if is_node_ready():
			_apply_active()
## How many items it holds: -1 is bottomless. 0 or more: it starts full,
## each take() takes one, and with none left take() gives nothing.
@export var max_stock := -1:
	set(value):
		max_stock = value
		if is_node_ready() and not stored:
			_reset_count()
## Seconds for one item to come back while below max_stock. The clock starts
## when the bin drops below full and doesn't run while full.
@export_range(0.1, 120.0, 0.1) var regrow_time := 10.0
## Holds only what was deposited (deposit() adds, take() removes), with no
## cap and no regrow; max_stock and regrow_time are ignored. Shows its count.
@export var stored := false:
	set(value):
		stored = value
		if is_node_ready():
			_reset_count()
## What a stored bin holds at the start of each day (when the board loads).
@export_range(0, 99) var start_stock := 0:
	set(value):
		start_stock = value
		if is_node_ready() and stored:
			_reset_count()
## Colour of the Count label at 0 (greyed); above 0 it's white.
@export var empty_count_color := Color(0.55, 0.55, 0.55, 0.8)
## Whether an elf's Grab takes from it (ElfReach.bin_in_reach). Off, only code
## calling take() does.
@export var hand_out := true
## Taken from by holding Use (ElfGather), one item per harvest_time into a box
## nearby or onto the ground, never by a press into the hands.
@export var harvest := false
## Seconds of holding for one harvested item.
@export_range(0.05, 10.0, 0.05) var harvest_time := 0.8
## Height of the harvest ring over the bin's origin, in m.
@export_range(0.0, 5.0, 0.05) var harvest_ring_height := 0.9
## How much larger than the model itself the copy on top shows.
@export_range(0.5, 3.0, 0.05) var model_scale := 1.5:
	set(value):
		model_scale = value
		if is_node_ready():
			_show_model()
## Shows a copy of the item's model on top. Off for bins that show their
## stock instead (the spore patch's caps).
@export var show_model := true:
	set(value):
		show_model = value
		if is_node_ready():
			_show_model()

## How many items have been taken (tests count them).
var taken := 0

var _stock := -1
## Seconds until the next item regrows (only counted while below full).
var _regrow_left := 0.0
var _harvest_ring: ProgressRing

@onready var _model_holder: Node3D = $Model


func _ready() -> void:
	_apply_active()
	_show_model()
	_reset_count()


func _physics_process(delta: float) -> void:
	if stored or max_stock < 0 or _stock >= max_stock:
		return
	_regrow_left -= delta
	if _regrow_left > 0.0:
		return
	_stock += 1
	if _stock < max_stock:
		_regrow_left += regrow_time
	_show_stock()
	stock_changed.emit(_stock)


## Whether take() would give an item now: active, with an item, and
## bottomless or with one left.
func can_take() -> bool:
	return active and item != null and package_scene != null \
			and (stock() < 0 or _stock > 0)


## How many items are left: -1 when bottomless.
func stock() -> int:
	return -1 if not stored and max_stock < 0 else _stock


## The ProgressRing shown while an elf harvests this bin, made (as the child
## "HarvestRing", hidden) the first time it's asked for.
func harvest_ring() -> ProgressRing:
	if not is_instance_valid(_harvest_ring):
		_harvest_ring = ProgressRing.new()
		_harvest_ring.name = "HarvestRing"
		_harvest_ring.height = harvest_ring_height
		add_child(_harvest_ring)
	return _harvest_ring


## Adds [param count] items to a stored bin. Does nothing on a bin that
## isn't stored.
func deposit(count := 1) -> void:
	if not stored or count <= 0:
		return
	_stock += count
	_show_stock()
	stock_changed.emit(_stock)


## Where a deposited item goes in (world): the bin's top, where its model sits.
func top_position() -> Vector3:
	return _model_holder.global_position


## Fills a max_stock bin and stops its regrow clock (Day calls it on group
## "item_bins" at day_started). A bottomless bin is unchanged, and so is a
## stored one: what went in before "Go!" stays.
func reset_stock() -> void:
	if stored or max_stock < 0:
		return
	_reset_count()
	stock_changed.emit(_stock)


## A new unpacked Package of the bin's item, not yet in the tree: the caller
## adds it where it wants it. Null if can_take() is false.
func take() -> Package:
	if not can_take():
		return null
	taken += 1
	if stored:
		_stock -= 1
		_show_stock()
		stock_changed.emit(_stock)
	elif max_stock >= 0:
		if _stock >= max_stock:
			_regrow_left = regrow_time
		_stock -= 1
		_show_stock()
		stock_changed.emit(_stock)
	return make_item(item, package_scene, package_lifetime)


## A new unpacked Package of [param item] made from [param scene], with
## Package.lifetime [param lifetime] (0: it lies loose until picked up), not
## yet in the tree. Null with no item or scene, or if the scene isn't a
## Package. Bins (take()) and pests' drops (Pest.drop_item) use it.
static func make_item(item: DeliveryItem, scene: PackedScene, lifetime: float) -> Package:
	if item == null or scene == null:
		return null
	var node := scene.instantiate()
	var package := node as Package
	if package == null:
		node.free()
		return null
	package.lifetime = lifetime
	package.item = item
	package.packed = false
	return package


## Shows or hides the bin, turns its body's collision on or off, and puts it
## in or out of group "item_bins".
func _apply_active() -> void:
	visible = active
	for shape in find_children("*", "CollisionShape3D", true, false):
		(shape as CollisionShape3D).set_deferred(&"disabled", not active)
	if active:
		add_to_group(&"item_bins")
	elif is_in_group(&"item_bins"):
		remove_from_group(&"item_bins")


## Puts one copy of the item's model on top of the bin (none with no item,
## or with show_model off).
func _show_model() -> void:
	for child in _model_holder.get_children():
		_model_holder.remove_child(child)
		child.queue_free()
	_model_holder.visible = show_model
	_model_holder.scale = Vector3.ONE * model_scale
	if show_model and item and item.model:
		_model_holder.add_child(item.model.instantiate())


## Sets the count to where a bin starts (start_stock when stored, else
## max_stock), stops the regrow clock and shows it.
func _reset_count() -> void:
	_stock = start_stock if stored else max_stock
	_regrow_left = 0.0
	_show_stock()


## Shows the first stock() children of the "Stock" node (all while
## bottomless) and hides the rest, and the count on the "Count" label (shown
## only while stored).
func _show_stock() -> void:
	var label := get_node_or_null(^"Count") as Label3D
	if label:
		label.visible = stored
		label.text = str(_stock)
		label.modulate = empty_count_color if _stock <= 0 else Color.WHITE
	var holder := get_node_or_null(^"Stock")
	if holder == null:
		return
	var bottomless := stock() < 0
	var index := 0
	for child in holder.get_children():
		if child is Node3D:
			(child as Node3D).visible = bottomless or index < _stock
			index += 1

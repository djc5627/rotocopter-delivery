class_name ItemBin
extends Node3D
## A bin of one DeliveryItem: an ItemHolder that fills up with the item's own
## model, and a BinSign behind it with the item's sticker and the count. With no
## holder it's a greybox crate with a copy of the model on top.
##
## By default it never runs out: take() makes a new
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
## child Label3D "Count" shows the count, greyed at 0; other bins hide it, as
## does one with a holder, whose sign has the number.
## The post office's bins are stored ones, filled by its DepositZone.
##
## A shut bin (shut) has a lid on its holder, takes nothing and gives nothing: Run shuts
## the stored ones of an item the week doesn't have (shut_for_day()).
##
## With hand_out off an elf's Grab never takes from it; take()
## and deposit() still work.
##
## A harvest bin (harvest = true, the spore patch) can't be taken from by a
## press: ElfReach skips it in bin_in_reach and grab_target. An empty-handed
## elf holds its Use button at it instead (ElfGather): a
## ProgressRing over the bin (harvest_ring(), added in code the first time
## it's asked for) fills over harvest_time, then one item lands on the
## ground (Gathered). The copter's horn can have it ready (make_ready(), from Day): full.
##
## size_scale makes the whole bin bigger or smaller, in the running game only.
## Its body's shape is resized (a box or a cylinder), since a physics body
## shouldn't be scaled.

## Emitted when the stock changes (a take, a regrow, a deposit or a reset),
## with the new stock.
signal stock_changed(stock: int)

## The item this bin hands out (and shows on top).
@export var item: DeliveryItem:
	set(value):
		item = value
		if is_node_ready():
			_show_model()
			_show_holder()
## What it looks like: an ItemHolder scene (holders/), coloured for the item.
## Empty is the plain crate. What it collides with is the same either way.
@export var holder: PackedScene:
	set(value):
		holder = value
		if is_node_ready():
			_show_model()
			_show_holder()
## How far its sign hangs crooked, in degrees (only with a holder).
@export_range(-15.0, 15.0, 0.1) var sign_crooked := 2.0:
	set(value):
		sign_crooked = value
		if is_node_ready():
			_show_holder()
## How big the whole bin is, 1 being as built: its holder, sign, crate, model,
## count and any other parts, how high its harvest ring is, and what it
## collides with.
@export_range(0.25, 4.0, 0.05) var size_scale := 1.0:
	set(value):
		size_scale = value
		if is_node_ready():
			_apply_size()
## The package scene take() makes.
## (Loaded, not preloaded: its script leads back to this one.)
@export var package_scene: PackedScene = load("res://entities/package/package.tscn")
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
## Under a lid: take() gives nothing and deposit() does nothing. What's in it stays.
@export var shut := false:
	set(value):
		shut = value
		if is_node_ready():
			_show_lid()
			_show_stock()
## Colour of the Count label at 0 (greyed); above 0 it's white.
@export var empty_count_color := Color(0.55, 0.55, 0.55, 0.8)
## Whether an elf's Grab takes from it (ElfReach.bin_in_reach). Off, only code
## calling take() does.
@export var hand_out := true
## Taken from by holding Use (ElfGather), one item per harvest_time onto the
## ground, never by a press into the hands.
@export var harvest := false
## Seconds of holding for one harvested item.
@export_range(0.05, 10.0, 0.05) var harvest_time := 0.8
## Height of the harvest ring over the bin's origin, in m. With a holder it's
## higher if it has to be, to clear what's in it and the sign. Times size_scale.
@export_range(0.0, 5.0, 0.05) var harvest_ring_height := 0.9
## How much larger than the model itself the copy on top shows.
@export_range(0.5, 3.0, 0.05) var model_scale := 1.5:
	set(value):
		model_scale = value
		if is_node_ready():
			_show_model()
## Shows a copy of the item's model on top. Off for bins that show their
## stock instead (the spore patch's caps). A bin with a holder never does.
@export var show_model := true:
	set(value):
		show_model = value
		if is_node_ready():
			_show_model()

const SIGN := preload("res://entities/post_office/bin_sign.tscn")
## How far over a full holder the harvest ring is, in m, and the lowest that
## keeps it in front of the sign.
const RING_CLEARANCE := 0.12
const RING_OVER_SIGN := 1.1
## The lid's planks across the holder, and how thick they are, in m.
const LID_PLANKS := 4
const LID_THICKNESS := 0.07
## As the horn makes it ready: how wide the burst is (m, at size_scale 1), its colour beside
## the gold (the spores'), and how small its stock starts as it pops up, and for how long (s).
const READY_RADIUS := 1.5
const READY_COLOR := Color(0.8, 1.0, 0.5)
const POP_FROM := 0.45
const POP_TIME := 0.6

## How many items have been taken (tests count them).
var taken := 0

var _stock := -1
## Seconds until the next item regrows (only counted while below full).
var _regrow_left := 0.0
var _harvest_ring: ProgressRing
## What the holder export made: null without one.
var _holder: ItemHolder
var _sign: BinSign
## On the holder while shut.
var _lid: Node3D
## The scene's own parts (not the Body) and their transforms at size_scale 1.
var _part_places: Dictionary[Node3D, Transform3D] = {}
## The body's shape at size_scale 1, which other bins share, and its middle.
var _full_shape: Shape3D
var _shape_at := Vector3.ZERO
## Its stock popping up.
var _pop: Tween

@onready var _model_holder: Node3D = $Model
@onready var _body_shape: CollisionShape3D = $Body/Shape


func _ready() -> void:
	_note_size()
	_apply_size()
	_apply_active()
	_show_model()
	_show_holder()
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


## Whether take() would give an item now: active and not shut, with an item, and
## bottomless or with one left.
func can_take() -> bool:
	return active and not shut and item != null and package_scene != null \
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
		add_child(_harvest_ring)
		_place_harvest_ring()
	return _harvest_ring


## Adds [param count] items to a stored bin. Does nothing on a bin that
## isn't stored, or is shut.
func deposit(count := 1) -> void:
	if not stored or shut or count <= 0:
		return
	_stock += count
	_show_stock()
	stock_changed.emit(_stock)


## Where a deposited item goes in (world): the bin's top, where its model sits, or
## the top of what's in its holder.
func top_position() -> Vector3:
	if _holder:
		return to_global(Vector3.UP * _holder.top() * size_scale)
	return _model_holder.global_position


## Fills a max_stock bin and stops its regrow clock (Day calls it on group
## "item_bins" at day_started). A bottomless bin is unchanged, and so is a
## stored one: what went in before "Go!" stays.
func reset_stock() -> void:
	if stored or max_stock < 0:
		return
	_reset_count()
	stock_changed.emit(_stock)


## The horn's "Everything's ready": a harvest bin that grows back is full, and its stock pops
## up. Nothing on any other bin, or on one that's off.
func make_ready() -> void:
	if not active or not harvest or stored or max_stock < 0:
		return
	reset_stock()
	var shown := get_node_or_null(^"Stock") as Node3D
	if shown:
		if _pop:
			_pop.kill()
		shown.scale = Vector3.ONE * size_scale * POP_FROM
		_pop = create_tween()
		_pop.tween_property(shown, ^"scale", Vector3.ONE * size_scale, POP_TIME) \
				.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	ReadyBurst.spawn(get_parent(), global_position, READY_RADIUS * size_scale, READY_COLOR)


## Shuts a stored bin of an item the week doesn't have today (RunState.is_open()), and
## opens any other. Run calls it on group "item_bins" as the day starts, and nothing does
## after that: a card picked in the evening counts from the next morning.
func shut_for_day() -> void:
	shut = stored and item != null and not RunState.is_open(item)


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


## Remembers how the scene is laid out at size_scale 1, before anything is
## scaled or added in code.
func _note_size() -> void:
	for child in get_children():
		var part := child as Node3D
		if part and not part is PhysicsBody3D and not part.top_level:
			_part_places[part] = part.transform
	_full_shape = _body_shape.shape
	_shape_at = _body_shape.position


## Sizes everything for size_scale, always from how it is at 1.
func _apply_size() -> void:
	for part in _part_places:
		part.transform = _part_places[part].scaled(Vector3.ONE * size_scale)
	_model_holder.scale = Vector3.ONE * model_scale * size_scale
	for made: Node3D in [_holder, _sign]:
		if made:
			made.scale = Vector3.ONE * size_scale
	_body_shape.shape = _sized_shape()
	_body_shape.position = _shape_at * size_scale
	_place_harvest_ring()


## The body's shape at size_scale: its own copy, or the scene's shared one at 1.
func _sized_shape() -> Shape3D:
	if is_equal_approx(size_scale, 1.0):
		return _full_shape
	var sized := _full_shape.duplicate() as Shape3D
	if sized is BoxShape3D:
		(sized as BoxShape3D).size *= size_scale
	elif sized is CylinderShape3D:
		(sized as CylinderShape3D).radius *= size_scale
		(sized as CylinderShape3D).height *= size_scale
	else:
		push_warning("%s: size_scale can't resize a %s" % [name, sized.get_class()])
	return sized


## Makes the holder and its sign anew for the item, showing the stock, in place
## of the plain crate; or shows the crate if there's no holder.
func _show_holder() -> void:
	for old: Node3D in [_holder, _sign]:
		if old:
			remove_child(old)
			old.queue_free()
	# It went with the old holder.
	_lid = null
	_holder = holder.instantiate() as ItemHolder if holder else null
	_sign = null
	($Crate as Node3D).visible = _holder == null
	if _holder:
		_holder.name = "Holder"
		_holder.scale = Vector3.ONE * size_scale
		_holder.hold(item)
		add_child(_holder)
		_sign = SIGN.instantiate()
		_sign.crooked = sign_crooked
		_sign.scale = Vector3.ONE * size_scale
		_sign.show_item(item)
		add_child(_sign)
	_show_lid()
	_place_harvest_ring()
	_show_stock()


## Puts a rough plank lid on the holder while shut, as wide as it is, and takes it off
## otherwise. A bin with no holder has none.
func _show_lid() -> void:
	if _lid:
		_lid.queue_free()
		_lid = null
	if not shut or _holder == null:
		return
	_lid = Node3D.new()
	_lid.name = "Lid"
	var rim := _holder.bounds()
	var middle := rim.get_center()
	var deep := rim.size.z / LID_PLANKS
	for i in LID_PLANKS:
		RoughWood.add_plank(_lid, i, Vector3(rim.size.x, LID_THICKNESS, deep - 0.01),
				Vector3(middle.x, rim.end.y + LID_THICKNESS * 0.5, rim.position.z + (i + 0.5) * deep), 0.1)
	# The board that holds them together.
	RoughWood.add_plank(_lid, LID_PLANKS, Vector3(0.13, LID_THICKNESS, rim.size.z * 0.85),
			Vector3(middle.x, rim.end.y + LID_THICKNESS * 1.4, middle.z), 0.1)
	ToyJoin.join(_lid)
	_holder.add_child(_lid)


## Puts the harvest ring, if there is one, clear of the holder and its sign.
func _place_harvest_ring() -> void:
	if not is_instance_valid(_harvest_ring):
		return
	_harvest_ring.height = harvest_ring_height
	if _holder:
		_harvest_ring.height = maxf(harvest_ring_height,
				maxf(_holder.full_top() + RING_CLEARANCE, RING_OVER_SIGN))
	_harvest_ring.height *= size_scale


## Puts one copy of the item's model on top of the bin (none with no item,
## with show_model off or with a holder).
func _show_model() -> void:
	for child in _model_holder.get_children():
		_model_holder.remove_child(child)
		child.queue_free()
	_model_holder.visible = show_model and holder == null
	_model_holder.scale = Vector3.ONE * model_scale * size_scale
	if _model_holder.visible and item and item.model:
		_model_holder.add_child(item.model.instantiate())


## Sets the count to where a bin starts (start_stock when stored, else
## max_stock), stops the regrow clock and shows it.
func _reset_count() -> void:
	_stock = start_stock if stored else max_stock
	_regrow_left = 0.0
	_show_stock()


## Shows the first stock() children of the "Stock" node (all while
## bottomless) and hides the rest, and the count on the "Count" label (shown
## only while stored). With a holder, that and its sign show it instead: nothing and no
## number while shut.
func _show_stock() -> void:
	var label := get_node_or_null(^"Count") as Label3D
	if label:
		label.visible = stored and _holder == null
		label.text = str(_stock)
		label.modulate = empty_count_color if _stock <= 0 else Color.WHITE
	if _holder:
		_holder.show_stock(0 if shut else stock())
		_sign.show_stock(-1 if shut else stock())
	var shown := get_node_or_null(^"Stock")
	if shown == null:
		return
	var bottomless := stock() < 0
	var index := 0
	for child in shown.get_children():
		if child is Node3D:
			(child as Node3D).visible = bottomless or index < _stock
			index += 1

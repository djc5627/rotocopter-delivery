class_name Package
extends RigidBody3D
## A thrown package.
##
## In flight it follows ThrowArc exactly (frozen, moved by script), so it
## lands where the landing marker said. When the arc hits something it
## switches to normal physics for a short tumble, then removes itself. A
## character it hits gets bonked, and the package bounces back off them. A
## customer waiting for a package catches one that's for them instead: the package is held
## (jointed to their ragdoll) and doesn't age while they hold it. A
## Thief it hits gets knocked over and the package bounces off it, loose,
## not spent, to be picked up and delivered.
##
## A customer with catches_throws off doesn't catch it: it drops at their
## feet (no bonk) and lands loose there. So does an item or an open box
## thrown at any waiting customer, and a package that isn't for them.
##
## A fragile package (every one sealed in a week with the fragile card: seal_fragile) has red
## tape on it. A thrown one breaks (break_open()) where it first hits anything but a customer
## it's for, and what's in it lands loose on the ground. A customer it's for who catches throws
## reaches for it: they catch it as it passes within catch_reach. Only a throw breaks it or is
## caught: set down, knocked loose or dropped, it's like any other.
##
## A package that lands loose can be picked back up with Grab; one a customer
## or mailbox has taken is spent and never can. Every package is in group "packages".
##
## A package can be addressed to one Home: its box takes that home's
## address colour, and only that home's customer takes it. Unaddressed
## (address null) packages keep the cardboard's own colour and go to anyone.
##
## A package can also carry a DeliveryItem. Unpacked (packed false), it's just
## the item's model, with no box. Packed, it's a cardboard box with flaps in the
## item's colour and the item's sticker on top (PackageLook); a big item's box is
## big_box_scale times as large (mesh and collision shape, never the node's
## scale). With no item it's a plain package: a paper box tied with string.
##
## Exactly one of these is true at any time:
## - is_item(): one loose thing with no box. seal() makes it a package. A gathered
##   or tipped-out one hops to where it lies on the ground (Gathered,
##   tip_out_from()).
## - is_open_box(): a box with no lid (open), holding count items of any
##   mix of kinds, up to box_capacity. contents() lists them; item is the first
##   (null while empty). take_in() and empty_out() change what's in it. The
##   contents are only a list, never child packages. Its items stand in a row
##   sticking out of the top, and its two long flaps, folded down over the
##   sides, are stamped with the item's sticker while they're all one kind. It never tumbles: it flies, lands and lies upright. No customer
##   catches it, and nothing counts it as a package. Only what a player puts in
##   (ElfGrab) or throws at it (box_pull_range, hop_in_from()) goes in: nothing
##   lying near it does. seal() makes it a package of what its contents make
##   (RecipeBook.product_of()), if they make anything.
## - is_sealed(): a package to deliver (a plain one too).
##
## Elves seal an open box by hand (ElfPack), wherever it stands: each calls
## work_seal() every frame it works, and the ProgressRing over the box fills. The
## box keeps its own progress until what's in it changes or it's picked up
## (lose_sealing()), and seal_job() then changes, so a hold only counts for what it
## was started on. The sealed package stays where the box was. shake() is for a box
## that makes nothing.
##
## A Pest can eat a loose package: start_eating() settles one eater on it (only
## one at a time), eat() drains it over the eater's eat_time, and a health bar
## (HealthBar, two billboarded quads built in code: green above half, yellow
## above a quarter, red below) floats over it meanwhile. A box being eaten
## doesn't age away and can't be picked up. stop_eating()
## makes it whole again and hides the bar. Fully eaten, it emits eaten, an
## addressed package's customer gives up at once (as when a Thief gets
## away with it), and it vanishes. A thrown package hitting a Pest's BonkZone
## hurts it (Pest.take_hit), knocking it over if that beats it, and bounces off
## either way, still loose.

## See came_from.
enum From { GROUND, BIN, SLOT }

## Emitted once, where the package first hits something.
signal landed(position: Vector3, collider: Object)
## Emitted when a pest has finished eating it, just before it vanishes.
signal eaten

## Physics layers the package hits: "world" (1), mailbox "targets" (4) and
## "characters" (5).
@export_flags_3d_physics var landing_mask := 1 | 8 | 16
## Seconds the package stays around after landing; 0 keeps it until picked up.
@export_range(0.0, 30.0, 0.1) var lifetime := 4.0
## Seconds spent shrinking away at the end of its lifetime.
@export_range(0.0, 2.0, 0.05) var shrink_time := 0.4
## Share of the flight speed kept for the tumble after landing.
@export_range(0.0, 1.0, 0.01) var bounce_keep := 0.35
## Speed the package bounces back off a character it hits, in m/s.
@export_range(0.0, 10.0, 0.1) var bonk_rebound := 2.0
## Upward speed of that bounce, in m/s.
@export_range(0.0, 10.0, 0.1) var bonk_pop := 3.0
## Visual spin while flying, in turns per second.
@export_range(0.0, 5.0, 0.1) var flight_spin := 1.2
## Removed if it never hits anything for this long.
@export_range(0.5, 20.0, 0.5) var max_flight_time := 6.0
## How many times larger a big item's box is than a small one.
@export_range(1.0, 3.0, 0.05) var big_box_scale := 1.6
## How much larger an unpacked item's model shows than the model itself, so a
## loose or carried item reads about as big as a package.
@export_range(0.5, 3.0, 0.05) var unpacked_scale := 1.5
## How many items an open box holds.
@export_range(1, 20) var box_capacity := 3
## The widest an item standing in an open box shows, in m: a wider model is
## shrunk to this.
@export_range(0.05, 0.6, 0.01) var open_item_width := 0.24
## Seconds an item takes to hop onto the ground from what it was gathered from or
## the box it was tipped out of, for show.
@export_range(0.0, 1.0, 0.01) var tip_out_time := 0.2
## How high that hop goes, in m.
@export_range(0.0, 2.0, 0.05) var tip_out_height := 0.3
## Seconds a thrown item takes to arc into an open box, for show, and how high
## the arc goes, in m.
@export_range(0.0, 2.0, 0.01) var hop_time := 0.25
@export_range(0.0, 2.0, 0.05) var hop_height := 0.6
## How close (flat, in m) a thrown item (seeks_box) must pass or land for an open
## box to pull it in. Never while the item is in the post office's zone (group
## "deposit_zones"): there it goes to its bin (DepositZone).
@export_range(0.0, 5.0, 0.05) var box_pull_range := 0.8

@export_group("Fragile")
## How close (flat, in m) a thrown fragile package must pass a waiting customer it's for to
## be caught, and how high over their feet it may be.
@export_range(0.0, 5.0, 0.05) var catch_reach := 1.0
@export_range(0.0, 5.0, 0.05) var catch_height := 2.0
## Seconds the bits of a broken box fly about for.
@export_range(0.05, 3.0, 0.05) var burst_time := 0.5

@export_group("Sealing")
## Seconds one elf takes to seal a box on the ground (on a slot it's
## ItemSlots.seal_time). Each extra elf holding adds the same rate again.
@export_range(0.1, 10.0, 0.05) var field_seal_time := 2.5
## How high over the box's middle the ring floats, in m.
@export_range(0.0, 3.0, 0.05) var seal_ring_rise := 0.5
## How high over it a sealed recipe's name pops up, in m, how big, and the colour of
## its edge (the name is in the recipe's own colour).
@export_range(0.0, 4.0, 0.05) var recipe_name_rise := 0.8
@export_range(8, 256) var recipe_name_size := 64
@export var recipe_name_outline := Color(0.99, 0.96, 0.88)
## How long a box that can't be sealed shakes, in s, and how far, in degrees.
@export_range(0.05, 2.0, 0.05) var shake_time := 0.3
@export_range(0.0, 45.0, 1.0) var shake_degrees := 12.0

@export_group("Health bar")
## Width of the health bar shown while a pest eats it, in m.
@export_range(0.05, 3.0, 0.01) var health_bar_width := 0.7
## Height of the health bar, in m.
@export_range(0.01, 1.0, 0.01) var health_bar_height := 0.1
## How high over the box's centre the health bar floats, in m.
@export_range(0.0, 3.0, 0.05) var health_bar_rise := 0.7
## The bar's colour above half health, above a quarter, and below.
@export var health_green := Color(0.35, 0.85, 0.3)
@export var health_yellow := Color(0.95, 0.8, 0.2)
@export var health_red := Color(0.95, 0.25, 0.2)
## The colour of the empty part of the bar.
@export var health_back := Color(0.08, 0.06, 0.1, 0.85)
@export_group("")

## Every package sealed from now on is fragile. Run sets it each morning, from the week's cards.
static var seal_fragile := false

## Whether it breaks when it's thrown (see the class docs). Set as it's sealed.
var fragile := false:
	set(value):
		if value == fragile:
			return
		fragile = value
		if is_node_ready():
			_apply_look()

## The home this package is for, or null for one any customer takes. Tints
## the box to the home's address colour (null restores its own colour).
var address: Home:
	set(value):
		address = value
		if is_node_ready():
			_apply_look()

## What's inside, or null for a plain package or an empty open box. Changes
## the look (see the class docs). For an open box it's the first thing in it;
## setting it fills the box with that kind (one, if it was empty).
var item: DeliveryItem:
	get:
		return _item
	set(value):
		var held := _count
		if _open:
			held = maxi(_count, 1) if value else 0
		_set_state(value, held, _open, _packed)

## False for an open box, and while the item is still unpacked: just the item,
## no box. With no item and not open it's always true (a plain package).
## Setting it true closes an open box.
var packed: bool:
	get:
		return not _open and (_packed or _item == null)
	set(value):
		_set_state(_item, 0 if value and _open else _count, _open and not value, value)

## True for an open box. Opening something with an item in it leaves one of the
## item in the box; setting it false closes the lid.
## item, count and open can be set in any order, before the tree too.
var open: bool:
	get:
		return _open
	set(value):
		if value == _open:
			return
		if value:
			_set_state(_item, maxi(_count, 1) if _item else _count, true, false)
		else:
			_set_state(_item, 0, false, true)

## How many items an open box holds, 0 to box_capacity (always 0 for anything
## else). Setting it lower takes out the last ones in, higher adds more of item,
## and to 0 clears its item.
var count: int:
	get:
		return _count if _open and _item else 0
	set(value):
		var held := clampi(value, 0, box_capacity)
		var kept := contents().slice(0, held)
		while not kept.is_empty() and kept.size() < held:
			kept.append(_item)
		_set_state(null if _open and held == 0 else _item, held, _open, _packed, kept)

## A model this many times wider than it's tall (a log) is stood on end in an
## open box.
const STAND_ON_END_RATIO := 1.5
## How far in front of and behind the row's middle every other item in an open
## box stands, in m, so neighbours don't run into each other.
const OPEN_ITEM_STAGGER := 0.05
## How far behind the launch point the thrower stands, roughly, in m.
const THROWER_BACK := 0.5
## How far back from what it hit a broken package spills, and the steps back from there to
## open ground, in m.
const SPILL_BACK := 0.3
const SPILL_STEP := 0.1

## Set for a throw by an elf: an open box close to where an item passes or lands
## pulls it in (box_pull_range). Off again once it lands.
var seeks_box := false
## True while an elf carries it (set by the Elf).
var in_arms := false
## Where an elf last got a loose item: off the ground or out of the net (gathered), out of
## a bin, or off a shelf or table slot. In the post office only a gathered one goes to its bin
## out of an elf's arms (DepositZone).
var came_from := From.GROUND
## Set after launch() when it was knocked out of an elf's arms rather than
## thrown (Elf.knock_carried_loose): its next flight then doesn't hit a pest or
## board thief it starts inside of (the one that knocked it loose). Cleared on
## that flight's first frame.
var knocked_loose := false
## Whether this flight is a throw, not one that was knocked_loose. A throw also hits a hazard
## it's already inside (one knocked loose starts in the pest that did it), and only a throw is
## caught or breaks a fragile package.
var _thrown := true
## True once it has broken (break_open()).
var _broken := false

## Behind item, count, open and packed: only _set_state() changes them.
var _item: DeliveryItem
var _count := 0
## Everything in the open box, in the order it went in (empty: _count of _item).
var _mix: Array[DeliveryItem] = []
var _open := false
var _packed := true
## What the open box's models show now.
var _shown: Array[DeliveryItem] = []

var _origin := Vector3.ZERO
var _velocity := Vector3.ZERO
var _gravity := 9.8
var _flight_time := 0.0
var _flying := false
var _age_after_landing := 0.0
var _spin_axis := Vector3.RIGHT
## True while a customer is holding the package.
var _held := false
## True once a customer or a mailbox has taken it.
var _spent := false
## True if it knocked a character down (not one already down), a thief or a
## pest over.
var _knocked_down := false
## The pest eating it (untyped: it may have been freed), and how far it's been
## eaten, 0 (whole) to 1 (eaten).
var _eater: Variant = null
var _eaten := 0.0
## The health bar over it (built the first time it's eaten), and its fill.
var _health_bar: Node3D
var _health_fill: MeshInstance3D
var _health_fill_mesh: QuadMesh
var _health_fill_material: StandardMaterial3D
## How far its sealing has got, 0 to 1, a number for the current go at it, and the
## ring that shows it (built the first time).
var _seal_progress := 0.0
var _seal_job := 0
var _seal_ring: ProgressRing
var _shake_tween: Tween
## An unpacked item's held_bounds(), once asked for.
var _item_bounds := AABB()

@onready var _mesh: Node3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape
@onready var _look: PackageLook = $Mesh/Look
@onready var _item_holder: Node3D = $Mesh/Item
@onready var _open_box: Node3D = $Mesh/OpenBox
@onready var _open_items: Node3D = $Mesh/OpenBox/Items
@onready var _padding: Node3D = $Mesh/OpenBox/Padding
@onready var _stamps: Array[MeshInstance3D] = [
	$Mesh/OpenBox/FlapFront/Stamp, $Mesh/OpenBox/FlapBack/Stamp]
## The scene's (shared) plain box mesh and small box shape, and a per-package big
## copy of the shape.
@onready var _box_mesh: Mesh = (_mesh as MeshInstance3D).mesh
@onready var _box_shape := _shape.shape as BoxShape3D
var _big_box_shape: BoxShape3D


func _ready() -> void:
	add_to_group(&"packages")
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	_apply_look()


## True for a loose item with no box.
func is_item() -> bool:
	return item != null and not packed and not open


## True for a box with no lid, empty or not.
func is_open_box() -> bool:
	return open


## True for a package ready to deliver, or a plain one.
func is_sealed() -> bool:
	return packed and not open


## Whether take_in([param new_item]) would work: an open box with
## room left, whatever is in it.
func can_take_in(new_item: DeliveryItem) -> bool:
	return open and new_item != null and count < box_capacity


## Everything in the open box, in the order it went in (empty for anything else).
func contents() -> Array[DeliveryItem]:
	if count == 0:
		return []
	if not _mix.is_empty():
		return _mix.duplicate()
	var all: Array[DeliveryItem] = []
	all.resize(count)
	all.fill(item)
	return all


## Puts one [param new_item] in the open box. False, and nothing happens, if
## it doesn't fit (can_take_in()).
func take_in(new_item: DeliveryItem) -> bool:
	if not can_take_in(new_item):
		return false
	var all := contents()
	all.append(new_item)
	_set_state(all[0], all.size(), true, false, all)
	return true


## Empties the open box: its items are gone. Does nothing to anything else.
func empty_out() -> void:
	if open:
		count = 0


## Boxes up a loose item: it's now a package of that item (a big box for a big
## one). An open box becomes a package of what its contents make
## (RecipeBook.product_of()): its one item, or a recipe. False, and nothing
## happens, for a box that makes nothing and for anything else.
func seal() -> bool:
	if open:
		var product := RecipeBook.product_of(contents())
		if product == null:
			return false
		# Not through packed or open: they keep the first item in the box.
		_set_state(product, 0, false, true)
		return true
	if not is_item():
		return false
	packed = true
	return true


## True for an open box whose contents make something (RecipeBook.product_of()).
func can_seal() -> bool:
	return open and RecipeBook.product_of(contents()) != null


## One elf's work for [param delta] seconds at sealing the box, which takes
## [param seconds] in all. True on the call that finishes it: it's then a package,
## where it stands. Nothing happens to one that can't be sealed.
func work_seal(delta: float, seconds: float) -> bool:
	if not can_seal():
		return false
	_seal_progress += delta / maxf(seconds, 0.001)
	if _seal_progress < 1.0:
		_show_sealing()
		return false
	seal()
	Sfx.play(&"box_packed")
	if not item.ingredients.is_empty():
		FloatingText.spawn(get_parent(), item.display_name + "!", global_position + Vector3.UP * recipe_name_rise,
				item.color, recipe_name_size, recipe_name_outline)
	return true


## How far its sealing has got, 0 to 1.
func seal_progress() -> float:
	return _seal_progress


## A number for the current go at sealing it: it changes when what's in it does,
## when it's picked up and when it's sealed.
func seal_job() -> int:
	return _seal_job


## Any sealing done so far is lost.
func lose_sealing() -> void:
	_seal_job += 1
	_seal_progress = 0.0
	if _seal_ring:
		_seal_ring.set_progress(0.0)


## The open box rocks from side to side: it can't be sealed as it is.
func shake() -> void:
	if _shake_tween:
		_shake_tween.kill()
	var rock := func(share: float) -> void:
		_open_box.rotation.z = deg_to_rad(shake_degrees) * sin(share * TAU * 2.0) * (1.0 - share)
	_shake_tween = create_tween()
	_shake_tween.tween_method(rock, 0.0, 1.0, shake_time)


## True while it's shaking.
func is_shaking() -> bool:
	return _shake_tween != null and _shake_tween.is_running()


## Grows from nothing to its full size over [param time] (s), as a new box does.
func pop_up(time: float) -> void:
	_mesh.scale = Vector3.ONE * 0.01
	create_tween().tween_property(_mesh, "scale", Vector3.ONE, time) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_sealing() -> void:
	if _seal_ring == null:
		_seal_ring = ProgressRing.new()
		_seal_ring.name = "SealRing"
		_seal_ring.height = seal_ring_rise
		add_child(_seal_ring)
	_seal_ring.set_progress(_seal_progress, self)


## Changes what it is and holds in one go, then the look. [param mix] is what's
## in an open box, or empty for new_count of new_item.
func _set_state(new_item: DeliveryItem, new_count: int, new_open: bool, new_packed: bool,
		mix: Array[DeliveryItem] = []) -> void:
	var was_open := _open
	_item = new_item
	_count = new_count
	_mix = mix
	_open = new_open
	_packed = new_packed
	fragile = is_sealed() and (fragile or seal_fragile)
	lose_sealing()
	if is_node_ready():
		if _open and not was_open:
			_stand_upright()
		_apply_look()


## True for a packed box of a big item.
func is_big() -> bool:
	return item != null and item.big and packed


## True while it shows a box, open or not (not for an unpacked item).
func shows_box() -> bool:
	return not is_item()


## The box's size, the same as its collision shape's (zero while unpacked). An
## open box's is the small box's, without its flaps or what sticks out of it.
func box_size() -> Vector3:
	if is_item():
		return Vector3.ZERO
	return _box_shape.size * (big_box_scale if is_big() else 1.0)


## The room it takes up in an elf's arms, round its own middle: its box, or an unpacked
## item's model at the size it shows.
func held_bounds() -> AABB:
	if shows_box():
		return AABB(-box_size() * 0.5, box_size())
	if _item_bounds.size == Vector3.ZERO:
		_item_bounds = ItemPicture._bounds(_item_holder, Transform3D.IDENTITY)
	return _item_bounds


## Starts the flight. Call right after adding the package to the tree.
func launch(origin: Vector3, velocity: Vector3) -> void:
	_origin = origin
	_velocity = velocity
	_gravity = ThrowArc.default_gravity()
	_flight_time = 0.0
	_flying = true
	_age_after_landing = 0.0
	_mesh.scale = Vector3.ONE
	global_position = origin
	_stand_upright()
	_spin_axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()


## Pulls a thrown item into the nearest open box it fits, on the ground
## or in a teammate's arms, within box_pull_range (flat): one ahead of where it was thrown from that it's
## just passing, or with [param at_rest] any. Freed if it goes in. Nothing happens
## while it's in the post office's zone: it's for its bin there.
func _seek_box(at_rest: bool) -> void:
	for node in get_tree().get_nodes_in_group(&"deposit_zones"):
		if (node as SafeZone).contains(global_position):
			return
	var way := Vector2(_velocity.x, _velocity.z)
	var here := Vector2(global_position.x, global_position.z)
	var best: Package = null
	var best_distance := box_pull_range
	for node in get_tree().get_nodes_in_group(&"packages"):
		var box := node as Package
		if box == null or not box.can_take_in(item) or box.is_queued_for_deletion():
			continue
		# In a teammate's arms (the thrower's are empty), or lying loose.
		if not box.in_arms and (box.loose_time() < 0.0 or box.freeze):
			continue
		var at := Vector2(box.global_position.x, box.global_position.z)
		if not at_rest and ((at - Vector2(_origin.x, _origin.z)).dot(way) <= 0.0 or (at - here).dot(way) > 0.0):
			continue
		var distance := at.distance_to(here)
		if distance <= best_distance:
			best = box
			best_distance = distance
	if best == null:
		return
	best.take_in(item)
	best.hop_in_from(item, global_position)
	_flying = false
	# Out of its group at once, so nothing else goes for it this frame.
	remove_from_group(&"packages")
	queue_free()


func is_flying() -> bool:
	return _flying


func is_held() -> bool:
	return _held


## True once a customer or a mailbox has taken the package: it can
## no longer be picked up.
func is_spent() -> bool:
	return _spent


## True once it has broken: what was in it lies on the ground, and it's about to be freed.
func is_broken() -> bool:
	return _broken


## True if the package knocked a standing character down (hitting one who
## was already down doesn't count), or a thief or a pest over (one it only hurt
## doesn't count).
func knocked_someone_down() -> bool:
	return _knocked_down


## Seconds since the package landed loose, or -1 while it's flying or held.
func loose_time() -> float:
	if _flying or _held or _spent:
		return -1.0
	return _age_after_landing


## How far a pest has eaten it: 0 (whole) to 1 (eaten).
func eat_progress() -> float:
	return _eaten


## True while a pest (still in the tree) is eating it.
func is_being_eaten() -> bool:
	return is_instance_valid(_eater) and (_eater as Node).is_inside_tree()


## [param by] (a Pest) settles on it to eat it, and its health bar shows.
## False, and nothing happens, if another pest is already eating it.
func start_eating(by: Node) -> bool:
	if is_being_eaten() and _eater != by:
		return false
	_eater = by
	_show_health()
	return true


## Eats [param delta] seconds' worth of it, all of it taking
## [param eat_time] seconds. Fully eaten, it's gone (see _get_eaten) and this
## returns true.
func eat(delta: float, eat_time: float) -> bool:
	if not is_being_eaten():
		return false
	_eaten = 1.0 if eat_time <= 0.0 else minf(_eaten + delta / eat_time, 1.0)
	_show_health()
	if _eaten < 1.0:
		return false
	_get_eaten()
	return true


## Its eater is off it: whole again, the bar hidden.
func stop_eating() -> void:
	_eater = null
	_eaten = 0.0
	if _health_bar:
		_health_bar.visible = false


## Fully eaten: emits eaten, vanishes, and makes an addressed package's
## customer give up at once (CustomerSpawner.lose_customer on every spawner in
## group "customer_spawners", as when a Thief gets away with it).
func _get_eaten() -> void:
	_eater = null
	if _health_bar:
		_health_bar.visible = false
	eaten.emit()
	vanish()
	# Untyped: the home may have been freed.
	var home: Variant = address
	if is_instance_valid(home):
		for node in get_tree().get_nodes_in_group(&"customer_spawners"):
			var spawner := node as CustomerSpawner
			if spawner:
				spawner.lose_customer(home as Home)


## Shows the health bar over the box, filled to the health left and coloured
## by it.
func _show_health() -> void:
	if _health_bar == null:
		_make_health_bar()
	var health := 1.0 - _eaten
	_health_bar.visible = true
	_health_bar.global_position = global_position + Vector3.UP * health_bar_rise
	# Left-anchored: the fill shrinks towards the bar's left end.
	_health_fill_mesh.size = Vector2(maxf(health_bar_width * health, 0.001), health_bar_height)
	_health_fill_mesh.center_offset = Vector3(-health_bar_width * (1.0 - health) * 0.5, 0.0, 0.0)
	var color := health_green
	if health <= 0.25:
		color = health_red
	elif health <= 0.5:
		color = health_yellow
	_health_fill_material.albedo_color = color


## Builds the health bar: a top-level node (so it stays upright over a
## tumbled box) with two billboarded quads, the back and the fill drawn over it.
func _make_health_bar() -> void:
	_health_bar = Node3D.new()
	_health_bar.name = "HealthBar"
	_health_bar.top_level = true
	add_child(_health_bar)
	var back := MeshInstance3D.new()
	back.name = "Back"
	var back_mesh := QuadMesh.new()
	back_mesh.size = Vector2(health_bar_width, health_bar_height) + Vector2.ONE * 0.03
	back.mesh = back_mesh
	back.material_override = _bar_material(health_back, 0)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar.add_child(back)
	_health_fill = MeshInstance3D.new()
	_health_fill.name = "Fill"
	_health_fill_mesh = QuadMesh.new()
	_health_fill.mesh = _health_fill_mesh
	_health_fill_material = _bar_material(health_green, 1)
	_health_fill.material_override = _health_fill_material
	_health_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar.add_child(_health_fill)


## An unshaded, billboarded, always-on-top material in [param color], drawn in
## [param priority] order.
func _bar_material(color: Color, priority: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.no_depth_test = true
	material.albedo_color = color
	material.render_priority = priority
	return material


## Taken by a customer: becomes a free body (the customer joints it to
## themselves) that only collides with the world, and stops ageing.
func hold() -> void:
	_flying = false
	_held = true
	_spent = true
	_mesh.basis = Basis.IDENTITY
	freeze = false
	collision_layer = 0
	collision_mask = 1


## Carried by a customer on their feet: frozen and touching nothing (the
## customer moves it as part of their visual).
func carry() -> void:
	_flying = false
	_held = true
	_spent = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Vanishes wherever it is (its customer gave up): out of group "packages"
## at once, frozen and touching nothing, shrinks away over shrink_time and is
## freed. Whoever carries it should let go first.
func vanish() -> void:
	if is_in_group(&"packages"):
		remove_from_group(&"packages")
	_flying = false
	_held = true
	_spent = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3.ONE * 0.01, shrink_time)
	tween.tween_callback(queue_free)


## Shows the box or the item, sized and dressed for the item and the address.
func _apply_look() -> void:
	var box := _mesh as MeshInstance3D
	var plain := item == null and not open
	lock_rotation = open
	_shape.shape = _big_shape() if is_big() else _box_shape
	box.material_override = null
	if is_sealed() and item:
		var card := address.address_color() if address else _look.cardboard
		box.mesh = _look.dress(item, box_size(), big_box_scale if is_big() else 1.0, card, fragile)
		box.material_override = ToyJoin.material()
	else:
		_look.undress()
		box.mesh = _box_mesh if plain else null
		if plain and address:
			var tinted := _box_mesh.surface_get_material(0).duplicate() as StandardMaterial3D
			tinted.albedo_color = address.address_color()
			box.material_override = tinted
	$Mesh/StringA.visible = plain
	$Mesh/StringB.visible = plain
	_set_model(_item_holder, item.model if is_item() else null)
	_item_holder.scale = Vector3.ONE * unpacked_scale
	_item_bounds = AABB()
	_apply_open_look()


## Shows the open box, with one model per item in it and, while they're all one
## kind, its sticker stamped on both long sides, or hides it.
func _apply_open_look() -> void:
	_open_box.visible = open
	var inside := contents()
	_padding.visible = not inside.is_empty()
	if inside == _shown:
		return
	_shown = inside
	for child in _open_items.get_children():
		_open_items.remove_child(child)
		child.queue_free()
	var stamp: StandardMaterial3D = null
	for i in inside.size():
		if inside[i].model:
			_open_items.add_child(_standing_model(inside[i].model, i))
	var one_kind := inside.all(func(each: DeliveryItem) -> bool: return DeliveryRules.same_item(each, inside[0]))
	if not inside.is_empty() and one_kind and inside[0].model:
		stamp = PackageLook.sticker_material(ItemPicture.sticker_for(inside[0].model))
	for node in _stamps:
		node.visible = stamp != null
		node.material_override = stamp


## A copy of [param model] for place [param i] in the open box's row: stood on
## end if it's long, shrunk to open_item_width if it's wider.
func _standing_model(model: PackedScene, i: int) -> Node3D:
	var node := model.instantiate() as Node3D
	var bounds := ItemPicture._bounds(node, Transform3D.IDENTITY)
	var turn := Basis.IDENTITY
	if bounds.size.x > bounds.size.y * STAND_ON_END_RATIO:
		turn = Basis(Vector3.BACK, PI * 0.5)
		bounds = Transform3D(turn, Vector3.ZERO) * bounds
	var fit := minf(1.0, open_item_width / maxf(maxf(bounds.size.x, bounds.size.z), 0.01))
	var at := Vector3.ZERO
	if count > 1:
		# The row fills the box, but two don't stand further apart than they're wide.
		var gap := minf((box_size().x - open_item_width) / (count - 1), open_item_width)
		at.x = (i - (count - 1) * 0.5) * gap
		at.z = OPEN_ITEM_STAGGER * (1.0 if i % 2 == 0 else -1.0)
	var foot := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	node.transform = Transform3D(turn.scaled(Vector3.ONE * fit), at - foot * fit)
	return node


## Turns an open box upright, keeping the way it faces, so it lies flat. (It
## can't turn by itself while loose: lock_rotation.) Does nothing to anything
## else.
func _stand_upright() -> void:
	if not open or not is_inside_tree():
		return
	_mesh.basis = Basis.IDENTITY.scaled(_mesh.scale)
	global_basis = _upright(global_basis)
	angular_velocity = Vector3.ZERO


## [param from] turned upright, facing the same way.
static func _upright(from: Basis) -> Basis:
	var facing := Vector3(from.z.x, 0.0, from.z.z)
	if facing.length_squared() < 0.0001:
		return Basis.IDENTITY
	return Basis(Vector3.UP, atan2(facing.x, facing.z))


## Puts one copy of [param model] under [param holder], or none for null.
## Keeps the copy that's there if it's already that model.
func _set_model(holder: Node3D, model: PackedScene) -> void:
	for child in holder.get_children():
		if model and child.scene_file_path == model.resource_path:
			return
		holder.remove_child(child)
		child.queue_free()
	if model:
		holder.add_child(model.instantiate())


func _big_shape() -> BoxShape3D:
	if _big_box_shape == null:
		_big_box_shape = _box_shape.duplicate() as BoxShape3D
		_big_box_shape.size *= big_box_scale
	return _big_box_shape


## Let go by whoever held it: tumbles and ages away as if it had landed.
func release() -> void:
	_held = false
	_age_after_landing = 0.0
	_stand_upright()
	freeze = false
	collision_layer = 2
	collision_mask = 1


func _physics_process(delta: float) -> void:
	if _seal_progress > 0.0:
		# It may have been pushed along.
		_show_sealing()
	if _eater != null and not is_being_eaten():
		# Its eater was freed or left the tree without letting go.
		stop_eating()
	if is_being_eaten():
		# Doesn't age away while eaten; the bar follows the box.
		_health_bar.global_position = global_position + Vector3.UP * health_bar_rise
		return
	if _flying:
		_fly(delta)
	elif not _held:
		_age(delta)


func _fly(delta: float) -> void:
	var from := global_position
	if _flight_time == 0.0:
		_thrown = not knocked_loose
		knocked_loose = false
	if _thrown:
		# Every frame, not just the first: one walking at it can step over it
		# between two frames, and the ray would then start inside it too.
		var hazard := _hazard_thrown_into(from)
		if hazard:
			_bonk_hazard(from, hazard)
			return
	_flight_time += delta
	var to := ThrowArc.position_at(_origin, _velocity, _flight_time, _gravity)
	var hit := _first_hit(from, to)
	if fragile and _thrown:
		var catcher := _find_catcher(from, to, hit)
		if catcher:
			_get_caught(to if hit.is_empty() else hit.position, catcher, catcher)
			return
	if not hit.is_empty():
		if hit.collider is DeliveryZone:
			_catch(hit.position, hit.collider)
		elif Hazard.from_collider(hit.collider):
			_bonk_hazard(hit.position, hit.collider)
		elif Character.from_collider(hit.collider):
			var character := Character.from_collider(hit.collider)
			if _thrown and _would_catch(character):
				_get_caught(hit.position, hit.collider, character)
			elif character.wants_package():
				_drop_at(hit.position, hit.collider)
			else:
				_bonk(hit.position, hit.collider)
		else:
			_land(hit.position, hit.collider)
		if seeks_box and is_item():
			_seek_box(true)
		seeks_box = false
		return
	global_position = to
	if seeks_box and is_item():
		_seek_box(false)
		if is_queued_for_deletion():
			return
	if not open:
		_mesh.rotate(_spin_axis, TAU * flight_spin * delta)
	if _flight_time >= max_flight_time:
		queue_free()


## What it hits first between [param from] and [param to] (a ray's result, empty for
## nothing). A thrown fragile one goes through the customers who'd catch it: they do by
## catch_reach instead.
func _first_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query := ThrowArc.ray_query(landing_mask, [get_rid()])
	query.from = from
	query.to = to
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	while fragile and _thrown and not hit.is_empty() and _would_catch(Character.from_collider(hit.collider)):
		query.exclude = query.exclude + ([hit.rid] as Array[RID])
		hit = space.intersect_ray(query)
	return hit


## Whether [param character] (or null) catches it if it's thrown at them: a waiting customer
## it's for, who catches throws.
func _would_catch(character: Character) -> bool:
	return character != null and character.wants_package() and character.catches_throws \
			and is_sealed() and DeliveryRules.goes_to(self, Home.of_customer(character), character)


## The customer who catches the fragile package between [param from] and [param to], where it
## hits [param hit] (empty: nothing), or null. Of all those it will pass within catch_reach of
## that's the one it passes nearest, and one who ordered a surprise only if there's nobody
## else: it flies on past anyone else, to them.
func _find_catcher(from: Vector3, to: Vector3, hit: Dictionary) -> Character:
	var nearest: Dictionary[Character, float] = {}
	var stop: Vector3 = to if hit.is_empty() else hit.position
	for node in get_tree().get_nodes_in_group(&"characters"):
		var customer := node as Character
		if _would_catch(customer) and _passes(customer, from, stop) <= catch_reach:
			nearest[customer] = _passes(customer, from, stop)
	if nearest.is_empty():
		return null
	var here := nearest.keys()
	# The rest of its way.
	var time := _flight_time
	var step := get_physics_process_delta_time()
	while hit.is_empty() and time < max_flight_time:
		time += step
		from = to
		to = ThrowArc.position_at(_origin, _velocity, time, _gravity)
		hit = _first_hit(from, to)
		stop = to if hit.is_empty() else hit.position
		for node in get_tree().get_nodes_in_group(&"characters"):
			var customer := node as Character
			if _would_catch(customer):
				var distance := _passes(customer, from, stop)
				if distance <= catch_reach:
					nearest[customer] = minf(distance, nearest.get(customer, INF))
	var best: Character = null
	for customer: Character in nearest:
		if best == null:
			best = customer
			continue
		var surprise := DeliveryRules.wants_surprise(customer)
		var best_surprise := DeliveryRules.wants_surprise(best)
		if (best_surprise and not surprise) or (surprise == best_surprise and nearest[customer] < nearest[best]):
			best = customer
	return best if here.has(best) else null


## How near (flat, in m) it comes to [param customer] on its way from [param from] to
## [param to], where it's no more than catch_height over their feet. INF if it's nowhere so low.
func _passes(customer: Character, from: Vector3, to: Vector3) -> float:
	var at := customer.global_position
	var top := at.y + catch_height
	if from.y > top and to.y > top:
		return INF
	if from.y > top:
		from = from.lerp(to, inverse_lerp(from.y, to.y, top))
	elif to.y > top:
		to = from.lerp(to, inverse_lerp(from.y, to.y, top))
	var spot := Vector2(at.x, at.z)
	return Geometry2D.get_closest_point_to_segment(spot, Vector2(from.x, from.z), Vector2(to.x, to.z)) \
			.distance_to(spot)


## It hit [param collider] at [param point]: breaks if that breaks it, then reports the landing.
func _touch_down(point: Vector3, collider: Object) -> void:
	if fragile and _thrown and not _is_for(Character.from_collider(collider)):
		break_open(point)
	landed.emit(point, collider)


## Whether [param character] (or null) is a waiting customer it's for, catching throws or not.
func _is_for(character: Character) -> bool:
	return character != null and character.wants_package() \
			and DeliveryRules.goes_to(self, Home.of_customer(character), character)


## The sealed box bursts at [param point] (world) and is gone, and each thing in it lands loose
## on open ground there, on the side it was thrown from: not in a creek, and inside the post
## office's zone if it broke in there. The ground is at y = 0, as LostPackages has it.
func break_open(point: Vector3) -> void:
	if _broken or not is_sealed():
		return
	_broken = true
	vanish()
	visible = false
	queue_free()
	Sfx.play(&"item_moved")
	if item == null:
		return
	_look.burst(get_parent(), point, burst_time)
	var things := item.ingredients.duplicate()
	if things.is_empty():
		things.append(item)
	var land := _spill_spot(point)
	var office: SafeZone = null
	for node in get_tree().get_nodes_in_group(&"deposit_zones"):
		if (node as SafeZone).contains(land):
			office = node
	for thing in things:
		Gathered.drop(get_parent(), thing, point, land, 0.0, land, office)


## The first spot on the ground with nothing solid there, going back from [param point] the way
## it was thrown.
func _spill_spot(point: Vector3) -> Vector3:
	var land := Vector3(point.x, 0.0, point.z)
	var way_back := Vector3(_origin.x, 0.0, _origin.z) - land
	if _flight_time <= 0.0 or way_back.length() < SPILL_BACK:
		return land
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = Gathered.SOLID_LAYERS
	var back := SPILL_BACK
	while back < way_back.length():
		var spot := land + way_back.normalized() * back
		query.position = spot + Vector3.UP * Gathered.SOLID_CHECK_HEIGHT
		if get_world_3d().direct_space_state.intersect_point(query, 1).is_empty():
			return spot
		back += SPILL_STEP
	return land + way_back


func _land(point: Vector3, collider: Object) -> void:
	_flying = false
	# Hand the visual spin over to the body, so the collider matches what you see.
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	# Sit just above the hit point so the tumble doesn't start inside the ground.
	global_transform = Transform3D(spun, point + Vector3.UP * 0.25)
	freeze = false
	linear_velocity = ThrowArc.velocity_at(_velocity, _flight_time, _gravity) * bounce_keep
	linear_velocity.y = absf(linear_velocity.y) * 0.5
	angular_velocity = _spin_axis * TAU * flight_spin
	_stand_upright()
	_touch_down(point, collider)


## Hit a character: bonk them and bounce back off.
func _bonk(point: Vector3, collider: Object) -> void:
	var character := Character.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = character.bonk(self, point, hit_velocity, collider)
	_bounce_off(point, collider, hit_velocity)


## Hit a waiting customer who doesn't catch throws, or any waiting one with
## something that isn't a sealed package for them: drops at their feet, no bonk, and
## reports the landing (on them).
func _drop_at(point: Vector3, collider: Object) -> void:
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z).normalized()
	_flying = false
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	global_transform = Transform3D(spun, point - flat * 0.3)
	freeze = false
	linear_velocity = -flat * 0.5
	angular_velocity = _spin_axis * TAU * flight_spin
	_stand_upright()
	_squash()
	_touch_down(point, collider)


## The hazard (a Pest or the board's Thief) whose BonkZone [param from] is inside
## (a ray from in there wouldn't hit it), or null: thrown at it from that close, or
## it stepped over this in the air. Not one that's behind it.
func _hazard_thrown_into(from: Vector3) -> Hazard:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = from
	query.collision_mask = landing_mask
	query.collide_with_areas = true
	# A thief wins over a pest when the throw starts inside both.
	var found: Hazard = null
	for hit in get_world_3d().direct_space_state.intersect_point(query):
		var hazard := Hazard.from_collider(hit.collider)
		if hazard == null:
			continue
		# From about where the thrower stands, half a metre back along the throw.
		var flat := Vector3(_velocity.x, 0.0, _velocity.z).normalized()
		var towards := hazard.global_position - (from - flat * THROWER_BACK)
		if towards.dot(flat) < 0.0:
			continue
		if hazard is Thief:
			return hazard
		if found == null:
			found = hazard
	return found


## Hit a hazard (a Pest or the board's Thief): hit it (Hazard.take_hit: a thief
## goes over, a pest loses health) and bounce back off, still loose, whether that
## beat it or only hurt it. The landing is reported
## on its BonkZone (see Hazard.from_collider()).
func _bonk_hazard(point: Vector3, collider: Object) -> void:
	var hazard := Hazard.from_collider(collider)
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	_knocked_down = hazard.take_hit(hit_velocity, true) and not hazard.is_active()
	_bounce_off(point, collider, hit_velocity)


## Bounces back off whatever it hit at [param point] (flying at
## [param hit_velocity]) and reports the landing.
func _bounce_off(point: Vector3, collider: Object, hit_velocity: Vector3) -> void:
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z).normalized()
	_flying = false
	var spun := _mesh.global_basis.orthonormalized()
	_mesh.basis = Basis.IDENTITY
	# Start just outside the character so the bounce doesn't begin inside them.
	global_transform = Transform3D(spun, point - flat * 0.3)
	freeze = false
	linear_velocity = -flat * bonk_rebound + Vector3.UP * bonk_pop
	angular_velocity = _spin_axis * TAU * flight_spin * 2.0
	_stand_upright()
	_squash()
	_touch_down(point, collider)


## Hit a customer waiting for a package: they catch it and fly off holding it.
func _get_caught(point: Vector3, collider: Object, character: Character) -> void:
	var hit_velocity := ThrowArc.velocity_at(_velocity, _flight_time, _gravity)
	hold()
	character.catch(self, point, hit_velocity)
	_squash()
	landed.emit(point, collider)


## Shows it hopping from [param from] (world: what it was
## gathered from or tipped out of) to where it is. Only the mesh hops: the body is already
## there, loose or in an elf's arms.
func tip_out_from(from: Vector3) -> void:
	if tip_out_time <= 0.0:
		return
	var hop := func(share: float) -> void:
		_mesh.global_position = from.lerp(global_position, share) \
				+ Vector3.UP * tip_out_height * sin(share * PI)
	hop.call(0.0)
	var tween := create_tween()
	tween.tween_method(hop, 0.0, 1.0, tip_out_time)
	tween.tween_property(_mesh, "position", Vector3.ZERO, 0.0)


## Shows a copy of [param new_item] arcing from [param from] (world) into the
## open box, wherever that is by then. Only for show: take_in() counts it.
func hop_in_from(new_item: DeliveryItem, from: Vector3) -> void:
	Sfx.play(&"item_moved")
	if hop_time <= 0.0 or new_item == null or new_item.model == null:
		return
	var copy := new_item.model.instantiate() as Node3D
	copy.name = "HoppingIn"
	copy.top_level = true
	add_child(copy, true)
	copy.scale = Vector3.ONE * unpacked_scale
	var hop := func(share: float) -> void:
		copy.global_position = from.lerp(global_position, share) + Vector3.UP * hop_height * sin(share * PI)
	hop.call(0.0)
	var tween := copy.create_tween()
	tween.tween_method(hop, 0.0, 1.0, hop_time)
	tween.tween_callback(copy.queue_free)


## A quick squash and stretch, like the box crumpling on impact.
func _squash() -> void:
	_mesh.scale = Vector3(1.5, 0.55, 1.5)
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3.ONE, 0.2) 			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Caught by a mailbox: shrink into it and disappear.
func _catch(point: Vector3, zone: DeliveryZone) -> void:
	_flying = false
	_spent = true
	global_position = point
	landed.emit(point, zone)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "global_position", zone.global_position, 0.15)
	tween.tween_property(_mesh, "scale", Vector3.ONE * 0.01, 0.15)
	tween.chain().tween_callback(queue_free)


func _age(delta: float) -> void:
	_age_after_landing += delta
	if lifetime <= 0.0:
		return
	var left := lifetime - _age_after_landing
	if left <= 0.0:
		queue_free()
	elif left < shrink_time:
		_mesh.scale = Vector3.ONE * (left / shrink_time)

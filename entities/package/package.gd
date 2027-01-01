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
## feet (no bonk) and lands loose there. So does an item
## thrown at any waiting customer, and a package that isn't for them.
##
## A fragile package (every one sealed in a week with the fragile card: seal_fragile) has red
## tape on it. A thrown one breaks (break_open()) where it first hits anything but a customer
## it's for, or one of their household, and what's in it lands loose on the ground. A customer
## it's for who catches throws
## reaches for it: they catch it as it passes within catch_reach. Only a throw breaks it or is
## caught: set down, knocked loose or dropped, it's like any other.
##
## A lobbed one (ElfThrow.lob_to) flies over homes, trees and everybody: it touches nothing
## until it's coming down below lob_hits_below. From there it's any thrown package. If it's
## inside a home or the like by then, it goes on until it's out; if it would come down in
## there, it lands on the nearest open ground instead.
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
## - is_item(): one loose thing with no box. A gathered one hops to where it lies on the
##   ground (Gathered, hop_from()).
## - is_pile(): one to pile_size loose items of any mix (contents()) standing together on a
##   shelf or table slot, and only there (ItemSlots.put_item() makes it, take_pile() makes it
##   loose items again). They're only a list, never child packages. seal() makes it a package
##   of what they make (RecipeBook.product_of()), if they make anything.
## - is_sealed(): a package to deliver (a plain one too).
##
## Elves box up a pile by hand (ElfPack): each calls work_seal() every frame it works, and
## the ProgressRing over the pile fills. It keeps its progress until what's in it changes
## (lose_sealing()), and seal_job() then changes, so a hold only counts for what it
## was started on. The package pops up where the pile was (show_sealed()). shake() is for
## what makes nothing: a pile, or a loose item in an elf's arms.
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
##
## A loose item can be rolled along by script (start_rolling(), roll(), and what does it:
## RollHome). It's frozen then, so nothing pushes it and no creek or pond takes it, and it
## doesn't age away, but it still counts as lying loose: it can be picked up, eaten and
## counted by the DepositZone. Whatever else happens to it ends the roll (stop_rolling()).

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
## How high over the ground (y = 0) a lobbed package is, coming down, when it starts to touch
## things, in m.
@export_range(0.1, 5.0, 0.05) var lob_hits_below := 1.2
## How many times larger a big item's box is than a small one.
@export_range(1.0, 3.0, 0.05) var big_box_scale := 1.25
## How much larger an unpacked item's model shows than the model itself, so a
## loose or carried item reads about as big as a package.
@export_range(0.5, 3.0, 0.05) var unpacked_scale := 1.5
## How many items a pile holds.
@export_range(1, 3) var pile_size := 3
## The room a pile takes up on its slot at most, across and from front to back, in m: its
## models shrink to stay within it.
@export var pile_room := Vector2(0.8, 0.8)
## Seconds an item takes to hop onto the ground, or into an elf's arms, from what it was
## gathered from, for show.
@export_range(0.0, 1.0, 0.01) var hop_time := 0.2
## How high that hop goes, in m.
@export_range(0.0, 2.0, 0.05) var hop_height := 0.3

@export_group("Fragile")
## How close (flat, in m) a thrown fragile package must pass a waiting customer it's for to
## be caught, and how high over their feet it may be.
@export_range(0.0, 5.0, 0.05) var catch_reach := 1.0
@export_range(0.0, 5.0, 0.05) var catch_height := 2.0
## Seconds the bits of a broken box fly about for.
@export_range(0.05, 3.0, 0.05) var burst_time := 0.5

@export_group("Sealing")
## Seconds a new package takes to pop up to its full size.
@export_range(0.01, 2.0, 0.01) var pop_time := 0.2
## How high over the pile's middle the ring floats, in m.
@export_range(0.0, 3.0, 0.05) var seal_ring_rise := 0.5
## How high over it a sealed recipe's name pops up, in m, how big, and the colour of
## its edge (the name is in the recipe's own colour).
@export_range(0.0, 4.0, 0.05) var recipe_name_rise := 0.8
@export_range(8, 256) var recipe_name_size := 64
@export var recipe_name_outline := Color(0.99, 0.96, 0.88)
## How long a pile that makes nothing shakes, in s, and how far, in degrees.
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

## What's inside, or null for a plain package or a pile. Changes
## the look (see the class docs). Setting it makes a pile one thing again.
var item: DeliveryItem:
	get:
		return _item
	set(value):
		_set_state(value, _packed)

## False for a pile, and while the item is still unpacked: just the item,
## no box. With no item and no pile it's always true (a plain package).
var packed: bool:
	get:
		return _pile.is_empty() and (_packed or _item == null)
	set(value):
		_set_state(_item, value)

## How many items a pile has (0 for anything else).
var count: int:
	get:
		return _pile.size()

## A model this many times wider than it's deep (a log) lies pointing to the front in a pile.
const LONG_RATIO := 1.5
## The collision of a loose item or a pile, in m. (A box has the scene's.)
const ITEM_SIZE := Vector3(0.6, 0.42, 0.48)
## The space between two things in a pile, in m, before it shrinks.
const PILE_GAP := 0.02
## How far behind the launch point the thrower stands, roughly, in m.
const THROWER_BACK := 0.5
## How far over the ground an item lies, in m, and how far it rolls before its model is turned
## the way it goes.
const LYING_GAP := 0.02
const ROLL_TURN := 0.5
## How far back from what it hit a broken package spills, and the steps back from there to
## open ground, in m.
const SPILL_BACK := 0.3
const SPILL_STEP := 0.1
## A lobbed package still inside something solid this low (m) would come down in there. Whether
## it's inside is looked at this many times a frame.
const LOB_GROUND := 0.05
const LOB_LOOKS := 8
## How the search for open ground there goes: rings this far apart (m), out to this far
## (m), with this many spots on each.
const BESIDE_STEP := 0.1
const BESIDE_RADIUS := 4.0
const BESIDE_SPOTS := 24

## True while an elf carries it (set by the Elf).
var in_arms := false:
	set(value):
		in_arms = value
		if value:
			stop_rolling()
## Where an elf last got a loose item: off the ground or out of the net (gathered), out of
## a bin, or off a shelf or table slot. In the post office only a gathered one goes to its bin
## out of an elf's arms (DepositZone).
var came_from := From.GROUND
## Set after launch() when it was knocked out of an elf's arms rather than
## thrown (Elf.knock_carried_loose): its next flight then doesn't hit a pest or
## board thief it starts inside of (the one that knocked it loose). Cleared on
## that flight's first frame.
var knocked_loose := false
## Set after launch() for a lob over everything (see the class docs): true until it has landed,
## been caught or been launched again.
var lobbed := false
## True while a lobbed one still touches nothing.
var _over_all := true
## Whether this flight is a throw, not one that was knocked_loose. A throw also hits a hazard
## it's already inside (one knocked loose starts in the pest that did it), and only a throw is
## caught or breaks a fragile package.
var _thrown := true
## True once it has broken (break_open()).
var _broken := false

## Behind item, packed and contents(): only _set_state() changes them.
var _item: DeliveryItem
var _packed := true
## Everything in the pile, in the order it was put down.
var _pile: Array[DeliveryItem] = []
## What the pile's models show now.
var _shown: Array[DeliveryItem] = []

var _origin := Vector3.ZERO
var _velocity := Vector3.ZERO
var _gravity := 9.8
var _flight_time := 0.0
var _flying := false:
	set(value):
		_flying = value
		if not value:
			lobbed = false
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
## True while it's being rolled along, and whether it's hopping too high for
## anybody to reach.
var _rolling := false
var _roll_out_of_reach := false
## How its model was turned as the roll began and how it's turned once it goes straight, both
## next to the way it goes, and how far it has rolled, in m.
var _roll_from := Quaternion.IDENTITY
var _roll_straight := Quaternion.IDENTITY
var _rolled := 0.0

@onready var _mesh: Node3D = $Mesh
@onready var _shape: CollisionShape3D = $Shape
@onready var _look: PackageLook = $Mesh/Look
@onready var _item_holder: Node3D = $Mesh/Item
@onready var _pile_holder: Node3D = $Mesh/Pile
## The scene's (shared) plain box mesh and small box shape, and a per-package big
## copy of the shape.
@onready var _box_mesh: Mesh = (_mesh as MeshInstance3D).mesh
@onready var _box_shape := _shape.shape as BoxShape3D
var _big_box_shape: BoxShape3D
var _item_shape: BoxShape3D


func _ready() -> void:
	add_to_group(&"packages")
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	_apply_look()


## True for a loose item with no box.
func is_item() -> bool:
	return item != null and not packed


## True for loose items standing together on a slot.
func is_pile() -> bool:
	return not _pile.is_empty()


## True for a package ready to deliver, or a plain one.
func is_sealed() -> bool:
	return packed


## Everything in the pile, in the order it was put down (empty for anything else).
func contents() -> Array[DeliveryItem]:
	return _pile.duplicate()


## Makes it a pile of [param items], up to pile_size of them, whatever it was. In the tree or
## not.
func pile_up(items: Array[DeliveryItem]) -> void:
	_set_state(null, false, items.slice(0, pile_size))


## Puts one more item, [param new_item], on the pile. False, and nothing happens, if it's full or
## isn't one.
func add_to_pile(new_item: DeliveryItem) -> bool:
	if new_item == null or not is_pile() or count >= pile_size:
		return false
	var items := contents()
	items.append(new_item)
	pile_up(items)
	return true


## True for a pile that makes something (RecipeBook.product_of()).
func can_seal() -> bool:
	return is_pile() and RecipeBook.product_of(_pile) != null


## A pile becomes a package of what it makes. False, and nothing happens, for one that makes
## nothing and for anything else.
func seal() -> bool:
	if not can_seal():
		return false
	var was_tall := body_size().y
	_set_state(RecipeBook.product_of(_pile), true)
	# Its foot stays where it is.
	position += basis.y.normalized() * (body_size().y - was_tall) * 0.5
	return true


## One elf's work for [param delta] seconds at boxing up the pile, which takes
## [param seconds] in all. True on the call that finishes it: it's then a package, popping up
## where it stands. Nothing happens to one that can't be sealed.
func work_seal(delta: float, seconds: float) -> bool:
	if not can_seal():
		return false
	_seal_progress += delta / maxf(seconds, 0.001)
	if _seal_progress < 1.0:
		_show_sealing()
		return false
	seal()
	show_sealed()
	return true


## Just sealed, in the tree: it pops up with a sound, and a recipe's name over it unless
## [param with_name] is false.
func show_sealed(with_name := true) -> void:
	pop_up(pop_time)
	Sfx.play(&"box_packed")
	if with_name and not item.ingredients.is_empty():
		FloatingText.spawn(get_parent(), item.display_name + "!", global_position + Vector3.UP * recipe_name_rise,
				item.color, recipe_name_size, recipe_name_outline)


## How far its sealing has got, 0 to 1.
func seal_progress() -> float:
	return _seal_progress


## A number for the current go at sealing it: it changes when what's in it does
## and when it's sealed.
func seal_job() -> int:
	return _seal_job


## Any sealing done so far is lost.
func lose_sealing() -> void:
	_seal_job += 1
	_seal_progress = 0.0
	if _seal_ring:
		_seal_ring.set_progress(0.0)


## The pile, or the loose item, rocks from side to side: it makes nothing as it is.
func shake() -> void:
	if _shake_tween:
		_shake_tween.kill()
	var holder := _item_holder if is_item() else _pile_holder
	var rock := func(share: float) -> void:
		holder.rotation.z = deg_to_rad(shake_degrees) * sin(share * TAU * 2.0) * (1.0 - share)
	_shake_tween = create_tween()
	_shake_tween.tween_method(rock, 0.0, 1.0, shake_time)


## True while it's shaking.
func is_shaking() -> bool:
	return _shake_tween != null and _shake_tween.is_running()


## Grows from nothing to its full size over [param time] (s), as a new package does.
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


## Changes what it is and holds in one go, then the look. With [param pile] it's a pile of that.
func _set_state(new_item: DeliveryItem, new_packed: bool, pile: Array[DeliveryItem] = []) -> void:
	_item = new_item
	_packed = new_packed
	_pile = pile
	fragile = is_sealed() and (fragile or seal_fragile)
	lose_sealing()
	if is_node_ready():
		_apply_look()


## True for a packed box of a big item.
func is_big() -> bool:
	return item != null and item.big and packed


## True while it shows a box (not for an unpacked item or a pile).
func shows_box() -> bool:
	return is_sealed()


## The box's size, the same as its collision shape's (zero for an unpacked item or a pile).
func box_size() -> Vector3:
	if not is_sealed():
		return Vector3.ZERO
	return _box_shape.size * (big_box_scale if is_big() else 1.0)


## The size of its collision shape, in the tree or not: its box's, or ITEM_SIZE.
func body_size() -> Vector3:
	if not is_sealed():
		return ITEM_SIZE
	var box := _box_shape if _box_shape else ($Shape as CollisionShape3D).shape as BoxShape3D
	return box.size * (big_box_scale if is_big() else 1.0)


## The room it takes up in an elf's arms, round its own middle: its box, or an unpacked
## item's model at the size it shows. (A pile is never in anybody's arms.)
func held_bounds() -> AABB:
	if not is_item():
		return AABB(-box_size() * 0.5, box_size())
	if _item_bounds.size == Vector3.ZERO:
		_item_bounds = ItemPicture._bounds(_item_holder, Transform3D.IDENTITY)
	return _item_bounds


## Starts the flight. Call right after adding the package to the tree.
func launch(origin: Vector3, velocity: Vector3) -> void:
	stop_rolling()
	_origin = origin
	_velocity = velocity
	_gravity = ThrowArc.default_gravity()
	_flight_time = 0.0
	_flying = true
	lobbed = false
	_over_all = true
	_age_after_landing = 0.0
	_mesh.scale = Vector3.ONE
	global_position = origin
	_spin_axis = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()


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


## Seconds since the package landed loose, or -1 while it's flying or held, or rolling along
## where nobody can reach it (roll()).
func loose_time() -> float:
	if _flying or _held or _spent or _roll_out_of_reach:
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
	stop_rolling()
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


## Its eater is off it: whole again, the bar hidden. An item's loose_time() starts over.
func stop_eating() -> void:
	if _eater != null and is_item():
		_age_after_landing = 0.0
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
	stop_rolling()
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
	stop_rolling()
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
	stop_rolling()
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


## Shows the box, the item or the pile, sized and dressed for the item and the address.
func _apply_look() -> void:
	var box := _mesh as MeshInstance3D
	var plain := is_sealed() and item == null
	if not is_sealed():
		_shape.shape = _loose_shape()
	else:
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
	_apply_pile_look()


## Shows one model per item in the pile, side by side: one in the middle, two in a row, and a
## third in front of them. Long ones (LONG_RATIO) point to the front and are always in the
## row, three of them too. They shrink together to stay within pile_room.
func _apply_pile_look() -> void:
	if _pile == _shown:
		return
	_shown = _pile
	for child in _pile_holder.get_children():
		_pile_holder.remove_child(child)
		child.queue_free()
	var models: Array[Node3D] = []
	# Each one's own turn, and the room it then takes up, across (x) and from front to back.
	var turns: Array[Basis] = []
	var rooms: Array[AABB] = []
	var row: Array[int] = []
	for i in _pile.size():
		var model := (_pile[i].model.instantiate() if _pile[i].model else Node3D.new()) as Node3D
		var bounds := ItemPicture._bounds(model, Transform3D.IDENTITY)
		var turn := Basis.IDENTITY
		if bounds.size.x > bounds.size.z * LONG_RATIO:
			turn = Basis(Vector3.UP, PI * 0.5)
		turn = turn.scaled(Vector3.ONE * unpacked_scale)
		models.append(model)
		turns.append(turn)
		rooms.append(Transform3D(turn, Vector3.ZERO) * bounds)
		row.append(i)
	if models.is_empty():
		return
	# With three, the last one that isn't long stands in front.
	var front := -1
	if models.size() > 2:
		for i in models.size():
			if not _is_long(rooms[i]):
				front = i
		row.erase(front)
	# The middle of each one's foot, the row's around x = 0 and z = 0.
	var spots: Array[Vector3] = []
	spots.resize(models.size())
	var across := PILE_GAP * (row.size() - 1)
	for i in row:
		across += rooms[i].size.x
	var x := -across * 0.5
	var back := 0.0
	for i in row:
		spots[i] = Vector3(x + rooms[i].size.x * 0.5, 0.0, 0.0)
		x += rooms[i].size.x + PILE_GAP
		back = minf(back, -rooms[i].size.z * 0.5)
	var ahead := -back
	if front >= 0:
		for i in row:
			spots[front].z = maxf(spots[front].z, _clear_of(rooms[i], spots[i].x, rooms[front]))
		across = maxf(across, rooms[front].size.x)
		ahead = maxf(ahead, spots[front].z + rooms[front].size.z * 0.5)
	var middle := Vector3(0.0, 0.0, (back + ahead) * 0.5)
	var fit := minf(1.0, minf(pile_room.x / maxf(across, 0.01), pile_room.y / maxf(ahead - back, 0.01)))
	for i in models.size():
		var foot := Vector3(rooms[i].get_center().x, rooms[i].position.y, rooms[i].get_center().z)
		models[i].transform = Transform3D(turns[i].scaled(Vector3.ONE * fit), (spots[i] - middle - foot) * fit)
		_pile_holder.add_child(models[i])


## Whether something taking up [param room] in a pile is long, pointing to the front.
static func _is_long(room: AABB) -> bool:
	return room.size.z > room.size.x * LONG_RATIO


## How far in front of the row something round taking up [param front] stands in the middle, to
## be PILE_GAP clear of one in it taking up [param room], [param x] to the side.
static func _clear_of(room: AABB, x: float, front: AABB) -> float:
	var radius := maxf(front.size.x, front.size.z) * 0.5
	if _is_long(room):
		return (room.size.z * 0.5 + radius + PILE_GAP) if absf(x) < room.size.x * 0.5 + radius else 0.0
	var apart := maxf(room.size.x, room.size.z) * 0.5 + radius + PILE_GAP
	return sqrt(maxf(apart * apart - x * x, 0.0))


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


func _loose_shape() -> BoxShape3D:
	if _item_shape == null:
		_item_shape = BoxShape3D.new()
		_item_shape.size = ITEM_SIZE
	return _item_shape


func _big_shape() -> BoxShape3D:
	if _big_box_shape == null:
		_big_box_shape = _box_shape.duplicate() as BoxShape3D
		_big_box_shape.size *= big_box_scale
	return _big_box_shape


## Let go by whoever held it: tumbles and ages away as if it had landed.
func release() -> void:
	stop_rolling()
	_held = false
	_age_after_landing = 0.0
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
	elif not _held and not _rolling:
		_age(delta)


## True while it's being rolled along.
func is_rolling() -> bool:
	return _rolling


## How high over the ground (y = 0) the underside of an item lying loose is, in m.
func lying_height() -> float:
	return maxf(global_position.y - ITEM_SIZE.y * 0.5 - LYING_GAP, 0.0)


## A loose item starts to roll, from just as it lies: roll() moves it from now on. False, and
## nothing happens, for anything else.
func start_rolling() -> bool:
	if _rolling or not is_item() or in_arms or loose_time() < 0.0 or is_being_eaten():
		return false
	_rolling = true
	_rolled = 0.0
	# A beetle's drop may have started shrinking away.
	_mesh.scale = Vector3.ONE
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_roll_from = Quaternion.IDENTITY
	return true


## Rolls it on to [param spot] (world, flat), its underside [param height] m over the ground,
## [param step] m further along [param way] (flat, length 1). Its model turns as far as
## something its size does over that much ground, and a long one (a log) lies across the way.
## With [param out_of_reach] nobody can get at it there, and it doesn't count as lying loose.
func roll(spot: Vector3, height: float, way: Vector3, step: float, out_of_reach := false) -> void:
	if not _rolling:
		return
	_roll_out_of_reach = out_of_reach
	var facing := Basis.looking_at(way)
	if _rolled == 0.0:
		_roll_from = (facing.inverse() * _mesh.global_basis.orthonormalized()).get_rotation_quaternion()
		# A log is the same from both ends: the nearer way round.
		var about := Quaternion(Vector3.UP, PI)
		_roll_straight = about if _roll_from.angle_to(about) < _roll_from.angle_to(Quaternion.IDENTITY) \
				else Quaternion.IDENTITY
	_rolled += step
	global_transform = Transform3D(facing, Vector3(spot.x, height + ITEM_SIZE.y * 0.5 + LYING_GAP, spot.z))
	var bounds := held_bounds()
	var half := bounds.size * 0.5
	var turned := Quaternion(Vector3.LEFT, _rolled / maxf((half.y + half.z) * 0.5, 0.05)) \
			* _roll_from.slerp(_roll_straight, smoothstep(0.0, ROLL_TURN, _rolled))
	_mesh.basis = Basis(turned)
	# Its middle is as high as an egg its size, turned like that, would have it.
	var up := turned.inverse() * Vector3.UP
	var rests := Vector3.UP * ((half * up).length() - ITEM_SIZE.y * 0.5 - LYING_GAP)
	_mesh.position = rests - turned * bounds.get_center()


## The roll is over: it's an ordinary loose item again, turned the way its model was, and
## falls or settles from where it is. Its loose_time() starts over. Nothing happens to one that
## isn't rolling.
func stop_rolling() -> void:
	if not _rolling:
		return
	_rolling = false
	_roll_out_of_reach = false
	_age_after_landing = 0.0
	# The body takes over the turn, as when it lands.
	var turn := _mesh.basis.orthonormalized()
	var turned := global_basis * turn
	var under := global_position.y - ITEM_SIZE.y * 0.5
	var reach := Vector3(turned.x.y, turned.y.y, turned.z.y).abs() * ITEM_SIZE * 0.5
	# Right where it shows, but not in the ground.
	var at := _mesh.global_position
	at.y = maxf(at.y, under + reach.x + reach.y + reach.z)
	global_transform = Transform3D(turned, at)
	_mesh.transform = Transform3D.IDENTITY
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _fly(delta: float) -> void:
	var from := global_position
	if _flight_time == 0.0:
		_thrown = not knocked_loose
		knocked_loose = false
	var coming_down := lobbed and _over_all
	if coming_down:
		var time := _touching_from(_flight_time + delta)
		if time < 0.0:
			_flight_time += delta
			_move_to(ThrowArc.position_at(_origin, _velocity, _flight_time, _gravity), delta)
			return
		_over_all = false
		# Not from where it was a frame ago, which is higher up.
		from = ThrowArc.position_at(_origin, _velocity, time, _gravity)
		var solid := _solid_at(from)
		if solid:
			_flight_time = time
			_land_beside(from, solid)
			return
	if _thrown:
		# Every frame, not just the first: one walking at it can step over it
		# between two frames, and the ray would then start inside it too.
		var hazard := _hazard_thrown_into(from)
		if hazard:
			_bonk_hazard(from, hazard)
			return
	_flight_time += delta
	var to := ThrowArc.position_at(_origin, _velocity, _flight_time, _gravity)
	var hit := _character_at(from) if coming_down else {}
	if hit.is_empty():
		hit = _first_hit(from, to)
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
		return
	_move_to(to, delta)


## One frame of flying on to [param to], spinning, with nothing hit.
func _move_to(to: Vector3, delta: float) -> void:
	global_position = to
	_mesh.rotate(_spin_axis, TAU * flight_spin * delta)
	if _flight_time >= max_flight_time:
		queue_free()


## When, in seconds after launch, a lobbed one starts to touch things, or -1 if not by
## [param until]: as it comes down through lob_hits_below, or if it's inside something solid
## there, as it comes out or gets to the ground.
func _touching_from(until: float) -> float:
	var time := maxf(_flight_time, ThrowArc.time_down_to(_origin, _velocity, _gravity, lob_hits_below))
	while time <= until:
		var at := ThrowArc.position_at(_origin, _velocity, time, _gravity)
		if at.y <= LOB_GROUND or _solid_at(at) == null:
			return time
		time += get_physics_process_delta_time() / LOB_LOOKS
	return -1.0


## The solid thing [param point] is inside of, or null.
func _solid_at(point: Vector3) -> Object:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point
	query.collision_mask = Gathered.SOLID_LAYERS & landing_mask
	var hits := get_world_3d().direct_space_state.intersect_point(query, 1)
	return hits[0].collider if not hits.is_empty() else null


## The nearest character whose BonkZone [param point] is inside of, as a ray's result: a ray
## from in there wouldn't hit it. Empty for nobody, or for one who catches it by catch_reach.
func _character_at(point: Vector3) -> Dictionary:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = point
	query.collision_mask = landing_mask
	query.collide_with_areas = true
	var found := {}
	var nearest := INF
	for hit in get_world_3d().direct_space_state.intersect_point(query):
		var character := Character.from_collider(hit.collider)
		if character == null or (fragile and _thrown and _would_catch(character)):
			continue
		var away := character.global_position - point
		var distance := Vector2(away.x, away.z).length()
		if distance < nearest:
			nearest = distance
			found = {position = point, collider = hit.collider}
	return found


## It came down at [param point], inside [param solid]: lands on the nearest open ground
## instead, on the thrower's side if two are as near, and doesn't tumble on into it.
func _land_beside(point: Vector3, solid: Object) -> void:
	var foot := Vector3(point.x, 0.0, point.z)
	var back := Vector3(_origin.x, 0.0, _origin.z) - foot
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var slab := BoxShape3D.new()
	# Room for it whichever way it's turned.
	var size := body_size()
	var across := Vector2(size.x, size.z).length()
	slab.size = Vector3(across, Gathered.SOLID_CHECK_THICKNESS, across)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab
	query.collision_mask = Gathered.SOLID_LAYERS
	var space := get_world_3d().direct_space_state
	var land := foot
	for i in roundi(BESIDE_RADIUS / BESIDE_STEP) * BESIDE_SPOTS:
		# 0, 1, -1, 2, -2, ...: from the thrower's side round to the far one.
		var turn := ceili((i % BESIDE_SPOTS) * 0.5) * (1 if i % 2 else -1)
		@warning_ignore("integer_division")
		var ring := i / BESIDE_SPOTS
		var spot := foot + back.rotated(Vector3.UP, TAU * turn / BESIDE_SPOTS) * ring * BESIDE_STEP
		query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * Gathered.SOLID_CHECK_HEIGHT)
		if space.intersect_shape(query, 1).is_empty():
			land = spot
			break
	_velocity = Vector3(0.0, _velocity.y, 0.0)
	_land(land, solid)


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
## One that would break where a crate by the copter takes it (PartCrate.catch_thrown) goes in
## that instead, and there's no landing to report.
func _touch_down(point: Vector3, collider: Object) -> void:
	if fragile and _thrown and not _is_for(Character.from_collider(collider)):
		# Not by its class, which refers to this one.
		for crate in get_tree().get_nodes_in_group(&"part_crates"):
			if crate.has_method(&"catch_thrown") and crate.call(&"catch_thrown", self, point):
				return
		break_open(point)
	landed.emit(point, collider)


## Whether [param character] (or null) is a waiting customer, and it's for them or one of their
## household (DeliveryRules.recipient), catching throws or not.
func _is_for(character: Character) -> bool:
	return character != null and character.wants_package() \
			and DeliveryRules.recipient(self, character) != null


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
## gathered from) to where it is. Only the mesh hops: the body is already
## there, loose or in an elf's arms.
func hop_from(from: Vector3) -> void:
	if hop_time <= 0.0:
		return
	var hop := func(share: float) -> void:
		_mesh.global_position = from.lerp(global_position, share) \
				+ Vector3.UP * hop_height * sin(share * PI)
	hop.call(0.0)
	var tween := create_tween()
	tween.tween_method(hop, 0.0, 1.0, hop_time)
	tween.tween_property(_mesh, "position", Vector3.ZERO, 0.0)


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

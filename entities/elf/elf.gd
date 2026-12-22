class_name Elf
extends CharacterBody3D
## A player's elf on the greybox board (placeholder body: a capsule with a
## pointy hat and a flat ring on the ground, both in the player's colour).
##
## It walks where its keys or its controller's left stick point, relative to
## the screen: up is away from the active camera (its flat forward). With no
## current Camera3D it falls back to world axes (up is -Z). It speeds up and
## slows down at acceleration, and turns to face the way it's walking (its
## front is -Z), keeping that facing when it stops.
##
## Keyboard: the "p<player_index>_left/right/up/down" actions. Controller:
## joypad_id (-1 for none, given out by PlayerJoin), read directly so no
## device number is baked into the input map. On a phone, TouchControls
## drives player 1's elf through touch_move (added to the move input),
## touch_grab and touch_use (each holds its button).
##
## Two buttons. Grab is for hands (take, put down, put on the table, hand
## over): the "p<player_index>_grab" key, A on its own controller, or
## touch_grab. Use is for work and throwing (whack, chop, gather, pack, swing,
## throw): the "p<player_index>_use" key, X, or touch_use. grab_pressed() and
## use_pressed() are true on the physics frame their button goes down,
## grab_held() and use_held() while it's down. The press that joins a
## controller counts as neither: each button is ignored until it's been up
## once. When both go down on the same frame only Grab acts.
##
## Empty-handed, walking over a loose package (group "packages": landed,
## not held, spent or flying, loose for walk_pickup_delay, and not being eaten
## by a Pest) within walk_pickup_range picks it up, no button needed. A
## gathered one (Package.gathered, a beetle's drop) never goes into the hands:
## walking over it puts its item in the elf's bag (ElfBag, the "Bag" child,
## bag_size slots) and frees it, hands full or not, as long as a slot is free.
##
## Empty-handed, Grab (_handle_grab) takes a PackageCounter box or a new
## unpacked item from an ItemBin, within pickup_range (flat), picked by facing:
## anything inside facing_cone_degrees ahead beats anything outside it, and the
## nearest wins within each (ElfReach.grab_target, the "Reach" child). With
## nothing to take it does nothing. Counter boxes aren't picked up by walking
## past.
##
## Empty-handed, Use (_handle_use) first whacks a hazard, then a tree (see
## Whacking below). With neither, a harvest bin (ItemBin.harvest, the spore
## patch) in pickup_range, with a free bag slot, starts a harvest hold: held,
## it bags one item per harvest_time, and letting go loses the progress
## (ElfGather, the "Gather" child). Otherwise a PackingTable with an item on it
## within pickup_range starts packing that item. While Use stays held, the elf
## stays empty-handed and in reach, and that same item is still on the table,
## it adds its share each frame (PackingTable.pack). Once the item is packed,
## holding on does nothing: a new press is needed for the next one. With
## nothing to work on, Use swings at nothing.
##
## A small cone in the elf's colour floats over what Use would act on, or else
## what Grab would take or put its item on (ElfReach.marker_target).
##
## Carrying an unpacked item (Package.item set, packed false), Grab puts it on
## an empty PackingTable within pickup_range (flat; facing first); with none,
## or an item that isn't packable (DeliveryItem.packable, a log), it sets it
## down loose set_down_distance ahead, at the elf's feet. Use does nothing: an
## unpacked item is never thrown, handed over or posted. The elf doesn't walk
## what it set down back up until it has stepped out of walk_pickup_range of
## it once.
##
## Carrying,
## within hand_over_range of a waiting customer, Grab only starts a hold:
## held for hand_over_time it hands the package over (Character.catch, no
## flight), with a ProgressRing filling over the customer, who greets the
## elf meanwhile (Character.greet); letting go or walking out of range
## cancels, and the customer stops greeting (ElfHandOver, the "HandOver"
## child). Carrying, within mailbox_range of a waiting customer's mailbox
## (and no customer in reach), Grab starts a shorter hold the same way:
## held for mailbox_hold_time it posts the package (package_mailed), with
## the ring over the mailbox. Throws
## pass through mailboxes, so a mailbox is only ever a hold.
## A package addressed to a home (Package.address) only starts a hold on that
## home's customer or mailbox; a box of an item only on a customer who ordered
## that item (Character.wanted_item) or anything; a plain unaddressed one on
## anyone's (see DeliveryRules.goes_to). Grab in reach of another waiting
## customer (or their mailbox) starts nothing: that customer shouts one of
## wrong_shouts (at most once per wrong_shout_cooldown). With no customer or
## mailbox in reach, Grab sets the package down like an item.
## A carried package never counts as loose, so no other elf walks it out of
## its arms.
## Carrying a package, Use throws it straight ahead, wherever the elf stands,
## free_throw_distance, where it lands loose and is graded where it lands
## (ElfThrow, the "Throw" child). No carried velocity is added. While
## carrying, the package sits frozen in its arms (CarryPoint), touching
## nothing, and the elf walks at carry_speed_scale of walk_speed.
##
## A big box (Package.is_big) is held a little further out and lower, slows
## the elf to big_carry_speed_scale, is thrown only big_lob_distance, and
## doesn't fit mailboxes: no mailbox hold. Hand-overs work as usual.
##
## Whacking: an empty-handed Use whacks the nearest active Pest (group
## "pests") or Thief (group "thieves") within whack_range (flat) and inside
## whack_cone_degrees around the way the elf faces (ElfReach.whack_target),
## knocking it over away from the elf and leaning into it (knock()). A target
## to whack beats anything to gather or pack, and the target marker shows
## over it. Walking into one does nothing. With no hazard to whack, Use
## chops the nearest ChoppableTree in the same reach and cone
## (ElfReach.chop_target) the same way: one whack on it (ChoppableTree.chop),
## leaning into it. Every whack, and an empty-handed
## Use with nothing to work on, is a swing: the elf leans forward
## and hops whack_hop ahead over WHACK_HOP_TIME, through its normal movement
## (so walls stop it). For whack_cooldown after a swing a press that would
## whack or swing does nothing (one that gathers or packs still works). A
## carrier never whacks: Use throws the box (which bonks what it hits). A pest that touches a carrier (its
## lunge, or just being within its hit_range) knocks the box loose
## (knock_carried_loose), whichever way the elf faces.
##
## In a Creek, the water pushes it along (add_push) on top of its own walking,
## for that frame's move only, so the push never builds up in its velocity.
##
## Sits on the "players" physics layer (7) and collides with the world,
## fences (layer 8), characters and other elves. Characters don't collide with it, so they block
## it without being pushed.

## Physics layer 7, named "players".
const PLAYERS_LAYER := 1 << 6
## Physics layer 1, the world (ground, homes, walls).
const WORLD_LAYER := 1
## Physics layer 8, named "fences": yard fences block walkers, not packages.
const FENCES_LAYER := 1 << 7
## Seconds a swing's hop (whack_hop) takes.
const WHACK_HOP_TIME := 0.1

## Thrown straight ahead. [param target] is {aim}: where it should land on
## flat ground. Emitted right after launch, so the package's landed signal
## can still be connected.
signal package_thrown(package: Package, target: Dictionary)
## A hold at a waiting customer completed: they caught [param package].
signal package_handed_over(package: Package, customer: Character)
## A hold at a waiting customer's mailbox completed: [param package] was
## posted (and is gone).
signal package_mailed(package: Package, customer: Character)

## Which player this is (1 or 2): picks the keyboard actions.
@export_range(1, 2) var player_index := 1
## The player's colour, for the hat and the ring.
@export var color := Color(1.0, 0.55, 0.1)
## Top walking speed, in m/s.
@export_range(0.0, 20.0, 0.1) var walk_speed := 3.0
## How quickly it reaches walk_speed and stops again, in m/s².
@export_range(0.1, 200.0, 0.5) var acceleration := 30.0
## How quickly it turns to face the way it's walking, in rad/s.
@export_range(0.1, 50.0, 0.1) var turn_speed := 12.0
## Stick tilt (0 to 1) below which the controller's stick is ignored.
@export_range(0.0, 0.9, 0.01) var stick_deadzone := 0.2

@export_group("Carrying")
## How close (flat, in m) an empty-handed elf must be to a counter box, an
## item bin or a packing table to use it.
@export_range(0.0, 5.0, 0.05) var pickup_range := 1.4
## Width of the cone in front of the elf, in degrees, inside which the action
## picks things: in reach, anything in it beats anything outside it (behind or
## to the side), and the nearest wins among each. Outside it only counts when
## nothing in it is in reach.
@export_range(0.0, 360.0, 1.0) var facing_cone_degrees := 120.0
## Height of the target marker over a picked package, and over anything else
## (bins), in m above its origin; over a packing table it floats
## target_marker_table_height up, clear of the packing ring.
@export_range(0.0, 3.0, 0.05) var target_marker_package_height := 0.6
@export_range(0.0, 3.0, 0.05) var target_marker_height := 1.4
@export_range(0.0, 4.0, 0.05) var target_marker_table_height := 2.1
## The same over a tree it would chop, clear of the crown.
@export_range(0.0, 5.0, 0.05) var target_marker_tree_height := 2.8
## How close (flat, in m) an empty-handed elf picks up a loose package by walking over it.
@export_range(0.0, 3.0, 0.05) var walk_pickup_range := 0.8
## Seconds a package must have lain loose before walking over it picks it up.
@export_range(0.0, 5.0, 0.05) var walk_pickup_delay := 0.4
## How many gathered items the elf's bag (ElfBag) holds, one slot each.
@export_range(0, 10) var bag_size := 3
## Share of walk_speed it walks at while carrying a package.
@export_range(0.1, 1.0, 0.01) var carry_speed_scale := 0.75
## Share of walk_speed it walks at while carrying a big box (Package.is_big).
@export_range(0.1, 1.0, 0.01) var big_carry_speed_scale := 0.5
## How far ahead (flat, in m, from the elf) a big box's throw lands on flat
## ground.
@export_range(0.1, 10.0, 0.1) var big_lob_distance := 1.0
## How far ahead (flat, in m, from the elf) an item or package is set down.
@export_range(0.0, 3.0, 0.05) var set_down_distance := 0.6
## How far ahead (flat, in m, from the elf) a throw lands on flat ground.
@export_range(0.1, 15.0, 0.1) var free_throw_distance := 3.5
## Launch angle above horizontal for throws, in degrees.
@export_range(5.0, 85.0, 1.0) var throw_angle := 50.0

@export_group("Whacking")
## How close (flat, in m) a pest or thief must be for an empty-handed press to
## whack it.
@export_range(0.0, 5.0, 0.05) var whack_range := 1.5
## Full width of the cone in front of the elf, in degrees, a pest or thief
## must be inside to be whacked.
@export_range(0.0, 360.0, 1.0) var whack_cone_degrees := 140.0
## How far (in m) a swing hops the elf forward, over WHACK_HOP_TIME.
@export_range(0.0, 2.0, 0.05) var whack_hop := 0.3
## Seconds after a swing during which a press can't whack or swing again.
@export_range(0.0, 3.0, 0.05) var whack_cooldown := 0.4
## How far the elf leans into a whack (or a swing at nothing), in degrees.
@export_range(0.0, 60.0, 1.0) var knock_lean_degrees := 22.0
## Seconds the lean takes, there and back.
@export_range(0.02, 2.0, 0.01) var knock_lean_time := 0.25

@export_group("Handing over")
## How close (flat, in m, elf to customer) a hold hands the package over.
@export_range(0.1, 5.0, 0.05) var hand_over_range := 1.3
## Seconds the button must be held to hand over.
@export_range(0.05, 10.0, 0.05) var hand_over_time := 2.5
## How close (flat, in m, elf to mailbox post) a hold posts the package.
@export_range(0.1, 5.0, 0.05) var mailbox_range := 1.2
## Seconds the button must be held to post it in a mailbox.
@export_range(0.05, 10.0, 0.05) var mailbox_hold_time := 1.0

@export_group("Wrong house")
## What a waiting customer shouts when pressed at with a package for another home.
@export var wrong_shouts: Array[String] = ["Not mine!"]
## Seconds before the same customer shouts "Not mine!" again.
@export_range(0.0, 10.0, 0.05) var wrong_shout_cooldown := 1.0
@export_group("")

## The controller driving this elf, or -1 for none. Setting it ignores that
## controller's buttons until each is released, so the join press doesn't act.
var joypad_id := -1:
	set(value):
		joypad_id = value
		_grab_swallowed = value >= 0
		_use_swallowed = value >= 0
## How many times each button has gone down (tests count presses).
var grab_presses := 0
var use_presses := 0
## Move input from the on-screen joystick (TouchControls), length 0 to
## 1, up is negative y. Added to the keyboard and stick before the length limit.
var touch_move := Vector2.ZERO
## True while a finger holds the on-screen Grab or Use button (TouchControls).
var touch_grab := false
var touch_use := false

var _grab_held := false
var _grab_pressed := false
var _use_held := false
var _use_pressed := false
## True from joining until that controller button has been up once.
var _grab_swallowed := false
var _use_swallowed := false
var _carried: Package
## The carried package's own collision layers, put back when it's let go.
var _carried_layer := 0
var _carried_mask := 0
var _lean_tween: Tween
## Seconds left before a press can whack or swing again (whack_cooldown).
var _whack_cooldown_left := 0.0
## Seconds left of the current swing's hop, and its velocity (flat, m/s).
var _hop_left := 0.0
var _hop_velocity := Vector3.ZERO
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO
## The table this elf is packing at (while the button stays held), or null.
var _packing_table: PackingTable
## The item it started packing: the hold only counts while it's on the table.
var _packing_item: Package

@onready var _visual: Node3D = $Visual
## The Visual's upright pose, which a lean starts from and goes back to.
@onready var _visual_rest := _visual.quaternion
@onready var _hat: MeshInstance3D = $Visual/Hat
@onready var _ring: MeshInstance3D = $Visual/Ring
@onready var _carry_point: Marker3D = $CarryPoint
@onready var _reach: ElfReach = $Reach
@onready var _hand_over: ElfHandOver = $HandOver
@onready var _throw: ElfThrow = $Throw
@onready var _bag: ElfBag = $Bag
@onready var _gather: ElfGather = $Gather


func _ready() -> void:
	add_to_group("players")
	collision_layer = PLAYERS_LAYER
	collision_mask = WORLD_LAYER | FENCES_LAYER | Character.CHARACTER_LAYER | PLAYERS_LAYER
	_apply_color()


func _physics_process(delta: float) -> void:
	_update_buttons()
	_whack_cooldown_left = maxf(_whack_cooldown_left - delta, 0.0)
	_bag_gathered()
	if not is_carrying():
		var loose := _reach.loose_package_in_reach()
		if loose:
			_pick_up(loose)
	_hand_over.find_target()
	if _grab_pressed:
		_handle_grab()
	elif _use_pressed:
		_handle_use()
	_hand_over.update(delta)
	_update_packing(delta)
	_gather.update(delta)
	_reach.update_target_marker()
	var dir := move_direction()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(dir * top_speed(), acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= get_gravity().length() * delta
	if dir.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), turn_speed * delta)
	var extra := _push + _hop_step(delta)
	_push = Vector3.ZERO
	if extra == Vector3.ZERO:
		move_and_slide()
		return
	# The push and the hop move it this frame only: the walking velocity is
	# put back after the slide, so they never build up.
	var walk := Vector2(velocity.x, velocity.z)
	velocity += extra
	move_and_slide()
	velocity.x = walk.x
	velocity.z = walk.y


## The elf's bag of gathered items.
func bag() -> ElfBag:
	return _bag


## The elf's gathering by holding (harvesting).
func gather() -> ElfGather:
	return _gather


## Walking over a loose gathered package with a free bag slot puts its item in
## the bag and frees the package (hands full or not).
func _bag_gathered() -> void:
	if not _bag.has_room():
		return
	var gathered := _reach.loose_package_in_reach(true)
	if gathered and _bag.add(gathered.item):
		gathered.remove_from_group(&"packages")
		gathered.queue_free()


## Pushes the elf by [param push] (world, flat, m/s) on top of its walking,
## for this physics frame only (a Creek calls it each frame the elf is in the
## water). Of several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


## The current top walking speed: slower while carrying.
func top_speed() -> float:
	if not is_carrying():
		return walk_speed
	return walk_speed * (big_carry_speed_scale if _carried.is_big() else carry_speed_scale)


## True while the elf carries a big box (Package.is_big).
func is_carrying_big() -> bool:
	return is_carrying() and _carried.is_big()


## True while the elf has a package in its arms.
func is_carrying() -> bool:
	return is_instance_valid(_carried)


## The package in the elf's arms, or null.
func carried_package() -> Package:
	return _carried if is_instance_valid(_carried) else null


## The move input: the keyboard vector plus the controller's stick (if it has
## one) and touch_move, clamped to length 1. Up is negative y.
func move_input() -> Vector2:
	var p := "p%d_" % player_index
	var input := Input.get_vector(p + "left", p + "right", p + "up", p + "down")
	if joypad_id >= 0:
		var stick := _read_stick()
		if stick.length() >= stick_deadzone:
			input += stick
	input += touch_move
	return input.limit_length(1.0)


## The move input turned into a flat world direction (length 0 to 1) using the
## active camera's yaw, so up is away from the camera.
func move_direction() -> Vector3:
	var input := move_input()
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	var camera := get_viewport().get_camera_3d()
	if camera:
		var basis := camera.global_basis
		forward = Vector3(-basis.z.x, 0.0, -basis.z.z)
		if forward.length_squared() < 0.0001:
			# Looking straight down: the camera's up is the screen's up.
			forward = Vector3(basis.y.x, 0.0, basis.y.z)
		forward = forward.normalized()
		right = forward.cross(Vector3.UP)
	return right * input.x - forward * input.y


## True on the physics frame Grab went down.
func grab_pressed() -> bool:
	return _grab_pressed


## True while Grab is held.
func grab_held() -> bool:
	return _grab_held


## True on the physics frame Use went down.
func use_pressed() -> bool:
	return _use_pressed


## True while Use is held.
func use_held() -> bool:
	return _use_held


func _update_buttons() -> void:
	var grab := Input.is_action_pressed("p%d_grab" % player_index) or touch_grab
	var use := Input.is_action_pressed("p%d_use" % player_index) or touch_use
	if joypad_id >= 0:
		var joy_grab := Input.is_joy_button_pressed(joypad_id, JOY_BUTTON_A)
		var joy_use := Input.is_joy_button_pressed(joypad_id, JOY_BUTTON_X)
		_grab_swallowed = _grab_swallowed and joy_grab
		_use_swallowed = _use_swallowed and joy_use
		grab = grab or (joy_grab and not _grab_swallowed)
		use = use or (joy_use and not _use_swallowed)
	_grab_pressed = grab and not _grab_held
	_grab_held = grab
	_use_pressed = use and not _use_held
	_use_held = use
	if _grab_pressed:
		grab_presses += 1
	if _use_pressed:
		use_presses += 1


## What a Grab press does. Empty-handed: take a box from a counter or an item
## from a bin (ElfReach.grab_target, facing first), else nothing. Carrying an
## unpacked item: put it on an empty table in reach (ElfReach.put_target), or
## set it down. Carrying a package: start a hand-over or mailbox hold, shout
## "Not mine!", or set it down.
func _handle_grab() -> void:
	if not is_carrying():
		var target := _reach.grab_target()
		if target is ItemBin:
			_pick_up((target as ItemBin).take())
		elif target and target.get_parent() is PackageCounter:
			_pick_up((target.get_parent() as PackageCounter).take(target as Package))
		return
	if is_carrying_unpacked():
		var free_table := _reach.put_target()
		if free_table and free_table.place(_let_go()):
			return
		_set_down_carried()
		return
	if _hand_over.has_target():
		# The hold is timed by ElfHandOver.
		_hand_over.arm()
		return
	var wrong := _hand_over.wrong_customer_in_reach()
	if wrong:
		# The package is for another home: no hold, just a complaint.
		DeliveryRules.shout_not_mine(wrong, wrong_shouts, wrong_shout_cooldown)
		return
	_set_down_carried()


## What a Use press does. Empty-handed, checked in order: whack a pest or
## thief in reach (ElfReach.whack_target); chop a tree (ElfReach.chop_target);
## start a harvest hold, cast or reel in (ElfReach.gather_target, ElfGather);
## start packing at a table with an item (ElfReach.table_in_reach); or swing
## at nothing. During whack_cooldown the whack, the chop and the swing do
## nothing (gathering and packing still work). Carrying a package: throw it
## straight ahead. Carrying an unpacked item: nothing.
func _handle_use() -> void:
	if is_carrying():
		if not is_carrying_unpacked():
			_throw.lob()
		return
	var hazard := _reach.whack_target()
	if hazard and _whack_cooldown_left <= 0.0:
		if not knock(hazard):
			_lean(_flat(-global_basis.z))
		_swing()
		return
	var tree := _reach.chop_target()
	if tree and _whack_cooldown_left <= 0.0:
		tree.chop(global_position)
		var towards := _flat(tree.global_position - global_position)
		_lean(towards if towards.length_squared() > 0.0001 else _flat(-global_basis.z))
		_swing()
		return
	var gather_target := _reach.gather_target()
	if gather_target:
		# Starts a harvest hold: timed by ElfGather.update.
		_gather.start(gather_target)
		return
	var table := _reach.table_in_reach(true)
	if table:
		# Starts packing: the hold is counted in _update_packing.
		_packing_table = table
		_packing_item = table.current()
		return
	if _whack_cooldown_left > 0.0:
		return
	_lean(_flat(-global_basis.z))
	_swing()


## How far through the current hand-over or mailbox hold (0 to 1), 0 when
## not holding (ElfHandOver.progress).
func hand_over_progress() -> float:
	return _hand_over.progress()


## True when the hold in reach is at a mailbox (ElfHandOver.is_at_mailbox).
func is_at_mailbox() -> bool:
	return _hand_over.is_at_mailbox()


## The customer of the hand-over (or mailbox) hold in progress, or null when
## not holding (ElfHandOver.target).
func hand_over_target() -> Character:
	return _hand_over.target()


## The hand-over progress ring (ElfHandOver.ring).
func get_hand_over_ring() -> ProgressRing:
	return _hand_over.ring()


## The waiting customer whose mailbox is in reach (ElfHandOver; tests call it).
func _mailbox_customer_in_reach(wrong: bool = false) -> Character:
	return _hand_over.mailbox_customer_in_reach(wrong)


## The waiting customer in hold reach the package isn't for (ElfHandOver;
## tests call it).
func _wrong_customer_in_reach() -> Character:
	return _hand_over.wrong_customer_in_reach()


## Knocks [param target] (a Hazard: a Pest or a Thief) over, away from the
## elf (the way the elf faces if they're on the same spot), by_throw false,
## and leans into it. True if it went over; false, and nothing happens, if
## it's gone or isn't active. Used by a whack (_handle_use).
func knock(target: Hazard) -> bool:
	if not is_instance_valid(target):
		return false
	var direction := _flat(target.global_position - global_position)
	if direction.length_squared() < 0.0001:
		direction = _flat(-global_basis.z)
	direction = direction.normalized()
	var knocked := target.knock_down(direction, false)
	if knocked:
		_lean(direction)
	return knocked


## True if [param point] (world) is inside facing_cone_degrees around the way
## the elf faces (flat). A point right under the elf counts as in front.
func faces(point: Vector3) -> bool:
	var offset := _flat(point - global_position)
	var forward := _flat(-global_basis.z)
	if offset.length() < 0.05 or forward.length_squared() < 0.0001:
		return true
	return forward.normalized().angle_to(offset.normalized()) <= deg_to_rad(facing_cone_degrees) * 0.5


## The pest or thief an empty-handed Use would whack now, or null
## (ElfReach.whack_target; ignores whack_cooldown).
func whack_target() -> Hazard:
	return _reach.whack_target()


## Starts a swing: whack_cooldown, and a hop of whack_hop the way the elf
## faces over WHACK_HOP_TIME (_hop_step). The caller leans.
func _swing() -> void:
	_whack_cooldown_left = whack_cooldown
	var forward := _flat(-global_basis.z).normalized()
	if forward == Vector3.ZERO:
		forward = Vector3.FORWARD
	_hop_velocity = forward * (whack_hop / WHACK_HOP_TIME)
	_hop_left = WHACK_HOP_TIME


## The hop's velocity for this frame (scaled down on its last, partial
## frame so it covers whack_hop exactly), counting it down; zero when not
## hopping.
func _hop_step(delta: float) -> Vector3:
	if _hop_left <= 0.0 or delta <= 0.0:
		return Vector3.ZERO
	var share := minf(_hop_left, delta) / delta
	_hop_left = maxf(_hop_left - delta, 0.0)
	return _hop_velocity * share


## Knocks the carried package out of the elf's arms (a pest's lunge): any hold
## is cancelled and it's tossed along [param direction] (flat) so it lands
## loose about [param distance] (flat, in m) from the elf on flat ground. It
## isn't a throw: package_thrown isn't emitted. Returns it, or null when
## empty-handed.
func knock_carried_loose(direction: Vector3, distance: float) -> Package:
	if not is_carrying():
		return null
	var forward := _flat(direction).normalized()
	if forward == Vector3.ZERO:
		forward = _flat(-global_basis.z).normalized()
	_hand_over.cancel()
	var origin := _carry_point.global_position
	var offset := origin - global_position
	var ahead := _flat(offset).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, maxf(distance - ahead, 0.1), throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := _let_go()
	package.landing_mask &= ~ElfThrow.MAILBOX_TARGETS_LAYER
	package.launch(origin, velocity)
	package.knocked_loose = true
	return package


## Tips the Visual towards [param direction] (flat, world) and back upright.
func _lean(direction: Vector3) -> void:
	if _lean_tween:
		_lean_tween.kill()
	_visual.quaternion = _visual_rest
	var axis := Vector3.UP.cross((global_basis.inverse() * direction).normalized()).normalized()
	var leaning := Quaternion(axis, deg_to_rad(knock_lean_degrees)) * _visual_rest
	_lean_tween = create_tween()
	_lean_tween.tween_property(_visual, "quaternion", leaning, knock_lean_time * 0.4) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_lean_tween.tween_property(_visual, "quaternion", _visual_rest, knock_lean_time * 0.6) \
			.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)


## What Grab would take now, or null (ElfReach.grab_target).
func grab_target() -> Node3D:
	return _reach.grab_target()


## What Grab would put the carried item on now, or null (ElfReach.put_target).
func put_target() -> Node3D:
	return _reach.put_target()


## What Use would act on now, or null (ElfReach.use_target).
func use_target() -> Node3D:
	return _reach.use_target()


## The node the target marker is over now, or null if hidden
## (ElfReach.target_marker_target).
func target_marker_target() -> Node3D:
	return _reach.target_marker_target()


## The counter box Grab would take, or null (ElfReach; tests call it).
func _counter_package_in_reach() -> Package:
	return _reach.counter_package_in_reach()


## The table this elf is packing at this frame, or null.
func packing_table() -> PackingTable:
	return _packing_table if is_instance_valid(_packing_table) else null


## Adds this elf's share to the packing it started, while Use stays
## held, it's empty-handed and in reach, and the same item is on the table.
## Otherwise (or once the item is packed) it stops until a new press.
func _update_packing(delta: float) -> void:
	if _packing_table == null:
		return
	if not (is_instance_valid(_packing_table) and use_held() and not is_carrying()
			and is_instance_valid(_packing_item) and _packing_table.current() == _packing_item
			and _flat_distance(_packing_table) <= pickup_range):
		_packing_table = null
		_packing_item = null
		return
	if _packing_table.pack(delta):
		_packing_table = null
		_packing_item = null


## True while the elf carries something that isn't a sealed package: an
## unpacked item or an open box.
func is_carrying_unpacked() -> bool:
	var package := carried_package()
	return package != null and not package.is_sealed()


## Sets the carried package down loose on the ground set_down_distance ahead
## (flat), with no throw: it drops from just above the elf's feet and lies
## there. The elf won't walk it back up until it has stepped away once.
func _set_down_carried() -> void:
	var forward := _flat(-global_basis.z).normalized()
	if forward == Vector3.ZERO:
		forward = Vector3.FORWARD
	var package := _let_go()
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	# Its collision shape's bottom just clears the ground.
	var lift := 0.25
	var shape := package.get_node_or_null("Shape") as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		lift = (shape.shape as BoxShape3D).size.y * 0.5 + 0.02
	package.global_transform = Transform3D(Basis(Vector3.UP, rotation.y),
			global_position + forward * set_down_distance + Vector3.UP * lift)
	# Loose from now (release() starts its loose time), with its own collisions.
	package.release()
	package.collision_layer = _carried_layer
	package.collision_mask = _carried_mask
	_reach.note_set_down(package)


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - global_position).length()


## Takes [param package] into the elf's arms: frozen, touching nothing and not
## ageing away (its own physics is paused until it's let go).
func _pick_up(package: Package) -> void:
	if package == null:
		return
	_carried = package
	if package.get_parent():
		package.get_parent().remove_child(package)
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	_carry_point.add_child(package)
	package.transform = Transform3D.IDENTITY
	if package.is_big():
		# Held further out and lower, so its back and top sit where a small
		# box's do: clear of the body and the face.
		var grown := package.box_size() * (1.0 - 1.0 / package.big_box_scale) * 0.5
		package.position = Vector3(0.0, -grown.y, -grown.z)
	package.freeze = true
	_carried_layer = package.collision_layer
	_carried_mask = package.collision_mask
	package.collision_layer = 0
	package.collision_mask = 0
	package.set_physics_process(false)


## Lets go of the carried package into the world, ready to fly, and returns it.
func _let_go() -> Package:
	var package := _carried
	_carried = null
	package.reparent(get_parent())
	package.collision_layer = _carried_layer
	package.collision_mask = _carried_mask
	package.set_physics_process(true)
	return package


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The controller's left stick, raw (up is negative y).
func _read_stick() -> Vector2:
	return Vector2(Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_Y))


func _apply_color() -> void:
	for mesh: MeshInstance3D in [_hat, _ring]:
		if mesh == null:
			continue
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		mesh.material_override = material

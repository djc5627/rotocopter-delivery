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
## device number is baked into the input map. On a phone, BoardTouchControls
## drives player 1's elf through touch_move (added to the move input) and
## touch_act (holds the action button).
##
## One action button: the "p<player_index>_act" key, A on its own
## controller, or touch_act. act_pressed() is true on the physics frame it
## goes down, act_held() while it's down. The press that joins a controller doesn't
## count: the button is ignored until it's been released once.
##
## Empty-handed, walking over a loose package (group "packages": landed,
## not held, spent or flying, loose for walk_pickup_delay, and not being eaten
## by a Pest) within walk_pickup_range picks it up, no button needed.
##
## The button does one thing a frame, picked by _handle_act(): empty-handed
## with a BoardThief or an active Pest within shove_range (whichever way the
## elf faces; the nearer of the two), it knocks it over, away from the elf,
## which leans into it. Otherwise
## it takes a PackageShelf package or PackageCounter box, a package from a
## PackagePile or a new unpacked item from an ItemBin, within pickup_range
## (flat), picked by facing: anything inside facing_cone_degrees ahead beats
## anything outside it, and the nearest wins within each (_reach_score). A
## small cone in the elf's colour floats over what a press would take
## (action_target()). Shelf and counter packages aren't picked up by walking
## past.
##
## Carrying an unpacked item (Package.item set, packed false), the button puts
## it on an empty PackingTable within pickup_range (flat; facing first); with none,
## it sets it down loose set_down_distance ahead, at the elf's feet: it's never
## thrown, lobbed, handed over or posted, and starts no hold. The elf doesn't
## walk it back up until it has stepped out of walk_pickup_range of it once.
##
## Empty-handed, a PackingTable with an item on it within pickup_range joins
## the facing-first pick-up above (an empty table never does): winning, the
## press starts packing that item instead of taking anything. While the button
## stays held, the elf stays empty-handed and in reach, and that same item is
## still on the table, it adds its share each frame (PackingTable.pack).
## Placing an item never starts packing, and once the item is packed, holding
## on does nothing: a new press is needed for the next one.
##
## Carrying,
## within hand_over_range of a waiting customer, a press only starts a hold:
## held for hand_over_time it hands the package over (Character.catch, no
## flight), with a ProgressRing filling over the customer, who greets the
## elf meanwhile (Character.greet); letting go or walking out of range
## cancels, and the customer stops greeting. Carrying, within mailbox_range
## of a waiting customer's mailbox (and no customer in reach), a press starts
## a shorter hold the same way: held for mailbox_hold_time it posts the
## package (package_mailed), with the ring over the mailbox. Lobs and free
## throws pass through mailboxes, so a mailbox is only ever a hold.
## A package addressed to a home (Package.address) only starts a hold on that
## home's customer or mailbox; a box of an item only on a customer who ordered
## that item (Character.wanted_item) or anything; a plain unaddressed one on
## anyone's (see goes_to). Pressing in reach of another waiting customer (or
## their mailbox) starts nothing: that customer shouts one of wrong_shouts (at
## most once per wrong_shout_cooldown).
## A carried package never counts as loose, so no other elf walks it out of
## its arms.
## Carrying, with a SoftLock target, a tap
## throws at it; with none, it lobs the package lob_distance ahead, where it
## lands loose. With the soft lock switched off (SoftLock.enabled), every
## throw goes straight ahead, free_throw_distance, and is graded where it lands. While carrying, the package sits frozen in its arms
## (CarryPoint), touching nothing, and the elf walks at carry_speed_scale of
## walk_speed.
##
## A big box (Package.is_big) is held a little further out and lower, slows
## the elf to big_carry_speed_scale, lobs (or free-throws) only
## big_lob_distance, never locks a mailbox or anything past
## SoftLock.big_throw_range, and doesn't fit mailboxes: no mailbox hold, and
## every throw of it falls through mailbox zones. Hand-overs work as usual.
##
## A throw rolls the elf's own RandomNumberGenerator (or uses forced_roll)
## against the target's odds: below them it's a hit, aimed at the customer's
## chest, the mailbox zone or the bystander; otherwise a miss, aimed at a
## window of the customer's home, the lawn miss_scatter in from the mailbox,
## or the ground miss_scatter beside the bystander. The flight only shows the
## result: each throw is traced first, and the angle raised (and for a window,
## the other window tried) until the first thing it hits is the intended one.
## No carried velocity is added (moving already lowers the odds).
##
## Handcarts (group "handcarts"): empty-handed within handle_range (flat) of a
## parked cart's grip, a press grabs it (after shoving a thief, before taking
## anything). While pushing, the elf walks at push_speed_scale of walk_speed,
## turns at push_turn_speed, picks nothing up by walking over it, and a press
## only parks the cart where it is. The cart's body shape rides on the elf
## (Handcart.grab), so whatever blocks the elf blocks the cart. Carrying, with
## a free slot of a parked cart within pickup_range (flat), a press puts the
## package in the free slot nearest the elf (after a hold in reach, before
## "Not mine!" and throwing). Empty-handed, a press takes the nearest package
## (flat) across shelves, parked carts and piles. A lob or free throw whose
## landing point is within cart_throw_assist (flat) of a parked cart's bed
## centre (with a free slot) is aimed at the bed centre instead, and the cart's
## catch zone takes it.
##
## Pests (group "pests"): an elf, carrying or not, with a Pest within
## bump_range (flat) that it faces (faces(): inside facing_cone_degrees) and its
## bump ready bumps it back (Pest.bump_back), and the bump cools down for
## bump_cooldown (bump(), _update_bumps()). A pest's lunge that reaches a
## carrier who doesn't win that way knocks the box loose (knock_carried_loose).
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
## How far (in m) a traced throw may first hit from its aim and still count
## as landing there.
const AIM_TOLERANCE := 0.4
## Steps (in degrees) the throw angle is raised by when the traced arc would
## first hit something else, up to MAX_THROW_ANGLE.
const ANGLE_STEP := 8.0
const MAX_THROW_ANGLE := 82.0
## Physics layer 4 ("targets"), where mailbox zones catch packages.
const MAILBOX_TARGETS_LAYER := 1 << 3
## How far (in m) a window miss may aim off the window's middle, outward, when
## the customer is in the way of the middle.
const WINDOW_EDGE_SHIFT := 0.25
## Metadata on a customer: when (game seconds) it last shouted "Not mine!".
const NOT_MINE_META := &"not_mine_at"
## Added to the pick score of anything outside the facing cone, so anything in
## front always beats anything behind (see _reach_score).
const BEHIND_PENALTY := 100.0

## Thrown at a soft-lock target (or lobbed). [param target] is the soft-lock
## target ({kind, node, point, odds}) plus hit (bool), aim (Vector3) and, for
## a doorstep miss, window (the index of the window it's aimed at). A lob
## sends just {aim}. Emitted right after launch, so the package's landed
## signal can still be connected.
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
## How close (flat, in m) an empty-handed elf must be to a package pile, or a
## package on a shelf, to pick up.
@export_range(0.0, 5.0, 0.05) var pickup_range := 1.4
## Width of the cone in front of the elf, in degrees, inside which the action
## picks things: in reach, anything in it beats anything outside it (behind or
## to the side), and the nearest wins among each. Outside it only counts when
## nothing in it is in reach.
@export_range(0.0, 360.0, 1.0) var facing_cone_degrees := 120.0
## Height of the target marker over a picked package, and over anything else
## (bins, piles), in m above its origin; over a packing table it floats
## target_marker_table_height up, clear of the packing ring.
@export_range(0.0, 3.0, 0.05) var target_marker_package_height := 0.6
@export_range(0.0, 3.0, 0.05) var target_marker_height := 1.4
@export_range(0.0, 4.0, 0.05) var target_marker_table_height := 2.1
## How close (flat, in m) an empty-handed elf picks up a loose package by walking over it.
@export_range(0.0, 3.0, 0.05) var walk_pickup_range := 0.8
## Seconds a package must have lain loose before walking over it picks it up.
@export_range(0.0, 5.0, 0.05) var walk_pickup_delay := 0.4
## Share of walk_speed it walks at while carrying a package.
@export_range(0.1, 1.0, 0.01) var carry_speed_scale := 0.75
## Share of walk_speed it walks at while carrying a big box (Package.is_big).
@export_range(0.1, 1.0, 0.01) var big_carry_speed_scale := 0.5
## How far ahead (flat, in m, from the elf) a lob lands on flat ground.
@export_range(0.1, 10.0, 0.1) var lob_distance := 2.0
## How far ahead (flat, in m, from the elf) a big box's lob (or free throw)
## lands on flat ground.
@export_range(0.1, 10.0, 0.1) var big_lob_distance := 1.0
## How far ahead (flat, in m, from the elf) an unpacked item is set down.
@export_range(0.0, 3.0, 0.05) var set_down_distance := 0.6
## How far ahead (flat, in m, from the elf) a throw lands with the soft lock
## switched off.
@export_range(0.1, 15.0, 0.1) var free_throw_distance := 3.5
## Launch angle above horizontal for throws and lobs, in degrees.
@export_range(5.0, 85.0, 1.0) var throw_angle := 50.0
## How far (in m) a missed mailbox or bystander throw lands from them.
@export_range(0.0, 5.0, 0.05) var miss_scatter := 1.2
## Seed for the throw rolls; 0 picks a random one.
@export var throw_seed := 0

@export_group("Shoving")
## How close (flat, in m) an empty-handed elf must be to a thief to shove it over.
@export_range(0.0, 5.0, 0.05) var shove_range := 1.5
## How far the elf leans into a shove, in degrees.
@export_range(0.0, 60.0, 1.0) var shove_lean_degrees := 22.0
## Seconds the lean takes, there and back.
@export_range(0.02, 2.0, 0.01) var shove_lean_time := 0.25
## How close (flat, in m) a pest the elf faces must be to be bumped back.
@export_range(0.0, 5.0, 0.05) var bump_range := 0.9
## Seconds after a bump before the elf can bump again.
@export_range(0.0, 10.0, 0.05) var bump_cooldown := 2.0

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

@export_group("Handcart")
## How close (flat, in m, elf to grip) an empty-handed elf grabs a parked cart.
@export_range(0.0, 3.0, 0.05) var handle_range := 0.6
## Share of walk_speed it walks at while pushing a cart.
@export_range(0.1, 1.0, 0.01) var push_speed_scale := 0.7
## How quickly it turns while pushing a cart, in rad/s.
@export_range(0.1, 50.0, 0.1) var push_turn_speed := 5.0
## How close (flat, in m) a lob's or free throw's landing point must be to a
## parked cart's bed centre to be aimed at the bed instead.
@export_range(0.0, 5.0, 0.05) var cart_throw_assist := 1.0
@export_group("")

## Tests only: when 0 or above, used instead of the throw's random roll.
var forced_roll := -1.0

## The controller driving this elf, or -1 for none. Setting it ignores that
## controller's action button until it's released, so the join press doesn't act.
var joypad_id := -1:
	set(value):
		joypad_id = value
		_joy_swallowed = value >= 0
## How many times the action button has gone down (tests count presses).
var act_presses := 0
## Move input from the on-screen joystick (BoardTouchControls), length 0 to
## 1, up is negative y. Added to the keyboard and stick before the length limit.
var touch_move := Vector2.ZERO
## True while a finger holds the on-screen action button (BoardTouchControls).
var touch_act := false

var _act_held := false
var _act_pressed := false
var _joy_swallowed := false
var _carried: Package
## The carried package's own collision layers, put back when it's let go.
var _carried_layer := 0
var _carried_mask := 0
var _rng := RandomNumberGenerator.new()
## The waiting customer in hand-over range this frame, or null.
var _hand_over_customer: Character
## True when the hold in reach is at _hand_over_customer's mailbox, not them.
var _at_mailbox := false
## Whether the hold in progress started at a mailbox; switching cancels it.
var _armed_at_mailbox := false
## Seconds the current hold has lasted.
var _hand_over_held := 0.0
## True while a hold that started with a press in hand-over range goes on.
var _hand_over_armed := false
var _hand_over_ring: ProgressRing
## The customer greeting this elf during its hold, or null.
var _greeted: Character
var _lean_tween: Tween
## The cart this elf grabbed (check is_pushing(): the cart may have parked itself).
var _pushed: Handcart
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO
## The item this elf just set down: not walked back up until the elf has
## been out of walk_pickup_range of it once.
var _set_down: Package
## The table this elf is packing at (while the button stays held), or null.
var _packing_table: PackingTable
## The item it started packing: the hold only counts while it's on the table.
var _packing_item: Package
## Seconds until the elf can bump a pest again (0 when ready).
var _bump_left := 0.0

@onready var _visual: Node3D = $Visual
## The Visual's upright pose, which a lean starts from and goes back to.
@onready var _visual_rest := _visual.quaternion
@onready var _hat: MeshInstance3D = $Visual/Hat
@onready var _ring: MeshInstance3D = $Visual/Ring
@onready var _carry_point: Marker3D = $CarryPoint
@onready var _soft_lock: SoftLock = get_node_or_null("SoftLock") as SoftLock
var _target_marker: MeshInstance3D


func _ready() -> void:
	add_to_group("players")
	collision_layer = PLAYERS_LAYER
	collision_mask = WORLD_LAYER | FENCES_LAYER | Character.CHARACTER_LAYER | PLAYERS_LAYER
	if throw_seed != 0:
		_rng.seed = throw_seed
	else:
		_rng.randomize()
	_hand_over_ring = ProgressRing.new()
	_hand_over_ring.name = "HandOverRing"
	add_child(_hand_over_ring)
	_make_target_marker()
	_apply_color()


func _exit_tree() -> void:
	_stop_greeting()


func _physics_process(delta: float) -> void:
	_update_act()
	_update_bumps(delta)
	if not is_carrying() and not is_pushing():
		var loose := _loose_package_in_reach()
		if loose:
			_pick_up(loose)
	_find_hold_target()
	if _act_pressed:
		_handle_act()
	_update_hand_over(delta)
	_update_packing(delta)
	_update_target_marker()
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
		var turn := push_turn_speed if is_pushing() else turn_speed
		rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), turn * delta)
	if _push == Vector3.ZERO:
		move_and_slide()
		return
	# The push moves it this frame only: the walking velocity is put back
	# after the slide, so it never builds up.
	var walk := Vector2(velocity.x, velocity.z)
	velocity += _push
	move_and_slide()
	velocity.x = walk.x
	velocity.z = walk.y
	_push = Vector3.ZERO


## Pushes the elf by [param push] (world, flat, m/s) on top of its walking,
## for this physics frame only (a Creek calls it each frame the elf is in the
## water). Of several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


## The current top walking speed: slower while pushing a cart or carrying.
func top_speed() -> float:
	if is_pushing():
		return walk_speed * push_speed_scale
	if not is_carrying():
		return walk_speed
	return walk_speed * (big_carry_speed_scale if _carried.is_big() else carry_speed_scale)


## True while the elf carries a big box (Package.is_big).
func is_carrying_big() -> bool:
	return is_carrying() and _carried.is_big()


## True while the elf is pushing a handcart.
func is_pushing() -> bool:
	return is_instance_valid(_pushed) and _pushed.pusher() == self


## The handcart the elf is pushing, or null.
func pushed_cart() -> Handcart:
	return _pushed if is_pushing() else null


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


## True on the physics frame the action button went down.
func act_pressed() -> bool:
	return _act_pressed


## True while the action button is held.
func act_held() -> bool:
	return _act_held


func _update_act() -> void:
	var held := Input.is_action_pressed("p%d_act" % player_index)
	if joypad_id >= 0:
		var joy := Input.is_joy_button_pressed(joypad_id, JOY_BUTTON_A)
		if not joy:
			_joy_swallowed = false
		held = held or (joy and not _joy_swallowed)
	held = held or touch_act
	_act_pressed = held and not _act_held
	_act_held = held
	if _act_pressed:
		act_presses += 1


## What the action button does this press, checked in order: park the cart
## being pushed; empty-handed, shove the nearer of a thief and a pest, grab a
## cart's handle, or pick up
## a package from a shelf, a counter, a parked cart, a pile or an item bin, or
## start packing at a table with an item (the _pick_target, facing first);
## carrying an unpacked item, put it on an empty table in reach or set it
## down; carrying a package, start
## a hand-over hold, load a parked cart, shout "Not mine!", throw at the
## soft-lock target, or lob.
func _handle_act() -> void:
	if is_pushing():
		# While pushing the button only parks.
		_pushed.park()
		_pushed = null
		return
	if not is_carrying():
		var thief := _thief_in_reach()
		var pest := _pest_in_reach()
		if pest and (thief == null or _flat_distance(pest) < _flat_distance(thief)):
			_shove_pest(pest)
			return
		if thief:
			_shove(thief)
			return
		var handle := _handle_in_reach()
		if handle and handle.grab(self):
			_pushed = handle
			return
		var target := _pick_target()
		if target == null:
			return
		if target is PackingTable:
			# Starts packing: the hold is counted in _update_packing.
			_packing_table = target as PackingTable
			_packing_item = _packing_table.current()
		elif target is PackagePile:
			_pick_up((target as PackagePile).take())
		elif target is ItemBin:
			_pick_up((target as ItemBin).take())
		elif target.get_parent() is PackageShelf:
			_pick_up((target.get_parent() as PackageShelf).take(target as Package))
		elif target.get_parent() is PackageCounter:
			_pick_up((target.get_parent() as PackageCounter).take(target as Package))
		else:
			_pick_up(_cart_of(target as Package).take(target as Package))
		return
	if _carrying_unpacked():
		# An unpacked item is never thrown, handed over or posted.
		var free_table := _table_in_reach(false)
		if free_table and free_table.place(_let_go()):
			return
		_set_down_carried()
		return
	if _hand_over_customer:
		# Up close the button only hands over: the hold is timed in _update_hand_over.
		_hand_over_armed = true
		_armed_at_mailbox = is_at_mailbox()
		_hand_over_held = 0.0
		return
	if _load_cart():
		return
	var wrong := _wrong_customer_in_reach()
	if wrong:
		# The package is for another home: no hold, no throw, just a complaint.
		shout_not_mine(wrong, wrong_shouts, wrong_shout_cooldown)
		return
	var target := _soft_lock.target() if _soft_lock else {}
	if not target.is_empty():
		_throw_at(target)
		return
	_lob()


## How far through the current hand-over or mailbox hold (0 to 1), 0 when
## not holding.
func hand_over_progress() -> float:
	var needed := _hold_time()
	return clampf(_hand_over_held / needed, 0.0, 1.0) if needed > 0.0 else 0.0


## True when the hold in reach is at a mailbox (see mailbox_hold_time).
func is_at_mailbox() -> bool:
	return _at_mailbox and _hand_over_customer != null


func _hold_time() -> float:
	return mailbox_hold_time if is_at_mailbox() else hand_over_time


## Picks what a hold would be for: a waiting customer in reach, else a
## waiting customer's mailbox in reach, else nothing.
func _find_hold_target() -> void:
	_hand_over_customer = null
	_at_mailbox = false
	if not is_carrying() or _carrying_unpacked():
		return
	_hand_over_customer = _customer_in_reach()
	if _hand_over_customer:
		return
	_hand_over_customer = _mailbox_customer_in_reach()
	_at_mailbox = _hand_over_customer != null


## The customer of the hand-over (or mailbox) hold in progress, or null when
## not holding.
func hand_over_target() -> Character:
	if _hand_over_armed and act_held() and is_carrying() and is_instance_valid(_hand_over_customer):
		return _hand_over_customer
	return null


## The hand-over progress ring (top_level, hidden when not holding).
func get_hand_over_ring() -> ProgressRing:
	return _hand_over_ring


## Times a hold at the customer (or their mailbox) in reach; hands over when
## it lasts hand_over_time (posts it after mailbox_hold_time). Letting go, or
## leaving range, cancels it.
func _update_hand_over(delta: float) -> void:
	if not (_hand_over_armed and act_held() and _hand_over_customer and is_carrying()
			and is_at_mailbox() == _armed_at_mailbox):
		_hand_over_armed = false
		_hand_over_held = 0.0
		_hand_over_ring.set_progress(0.0)
		_stop_greeting()
		return
	_hand_over_held += delta
	if _hand_over_held >= _hold_time():
		var customer := _hand_over_customer
		var mailbox := is_at_mailbox()
		_hand_over_armed = false
		_hand_over_held = 0.0
		_hand_over_ring.set_progress(0.0)
		_stop_greeting()
		if mailbox:
			_post(customer)
		else:
			_hand_over(customer)
		return
	if is_at_mailbox():
		_hand_over_ring.set_progress(hand_over_progress(), SoftLock.home_of(_hand_over_customer).get_mailbox())
		_stop_greeting()
		return
	_hand_over_ring.set_progress(hand_over_progress(), _hand_over_customer)
	if _greeted != _hand_over_customer:
		_stop_greeting()
		_greeted = _hand_over_customer
	_greeted.greet(global_position)


## Tells the customer greeting this elf's hold, if any, to stop.
func _stop_greeting() -> void:
	if is_instance_valid(_greeted):
		_greeted.stop_greeting()
	_greeted = null


## The nearest waiting customer within hand_over_range (flat) that the
## carried package is for, or null. With [param wrong], the nearest it isn't
## for instead.
func _customer_in_reach(wrong: bool = false) -> Character:
	var best: Character = null
	var best_distance := hand_over_range
	var package := carried_package()
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package() or not SoftLock.is_standing(character):
			continue
		var distance := _flat(character.global_position - global_position).length()
		if distance > best_distance:
			continue
		if goes_to(package, SoftLock.home_of(character), character) == wrong:
			continue
		best = character
		best_distance = distance
	return best


## The waiting customer whose mailbox is nearest, within mailbox_range
## (flat, elf to post), that the carried package is for, or null. With
## [param wrong], the nearest it isn't for instead.
func _mailbox_customer_in_reach(wrong: bool = false) -> Character:
	var best: Character = null
	var best_distance := mailbox_range
	var package := carried_package()
	if package and package.is_big():
		# A big box doesn't fit any mailbox: no hold, and no "Not mine!" there.
		return null
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.wants_package():
			continue
		var home := SoftLock.home_of(character)
		var mailbox := home.get_mailbox() if home else null
		if mailbox == null or goes_to(package, home, character) == wrong:
			continue
		var distance := _flat(mailbox.global_position - global_position).length()
		if distance <= best_distance:
			best = character
			best_distance = distance
	return best


## The waiting customer (or customer whose mailbox is) in hold reach that the
## carried package is not for (another home's, or another item), or null.
func _wrong_customer_in_reach() -> Character:
	var package := carried_package()
	if package == null:
		return null
	var wrong := _customer_in_reach(true)
	return wrong if wrong else _mailbox_customer_in_reach(true)


## True if [param package] may be delivered to [param home]'s customer. An
## addressed package (Package.address) goes only to that home. Otherwise an
## unpacked item never goes; a box goes to a customer who ordered its item
## (Character.wanted_item), and any packed package to one who ordered nothing.
## A gone package counts as going anywhere. [param customer] is who it's
## for, when known; else the home's customer.
static func goes_to(package: Package, home: GreyboxHome, customer: Character = null) -> bool:
	if not is_instance_valid(package):
		return true
	if package.address != null:
		return package.address == home
	if package.item != null and not package.packed:
		return false
	if not is_instance_valid(customer) and is_instance_valid(home) and is_instance_valid(home.customer):
		customer = home.customer
	var wanted := customer.wanted_item if is_instance_valid(customer) else null
	return wanted == null or _same_item(package.item, wanted)


## True if [param a] and [param b] are the same item (the same resource, or
## the same id).
static func _same_item(a: DeliveryItem, b: DeliveryItem) -> bool:
	if a == null or b == null:
		return a == b
	return a == b or (a.id != &"" and a.id == b.id)


## Makes [param customer] shout one of [param shouts] ("Not mine!"), unless it
## already did within [param cooldown] seconds (game time, physics frames).
## Returns true if it shouted.
static func shout_not_mine(customer: Character, shouts: Array[String], cooldown: float) -> bool:
	if not is_instance_valid(customer):
		return false
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	if customer.has_meta(NOT_MINE_META) and now - float(customer.get_meta(NOT_MINE_META)) < cooldown:
		return false
	customer.set_meta(NOT_MINE_META, now)
	customer.shout_angrily(shouts.pick_random() if not shouts.is_empty() else "Not mine!")
	return true


## Posts the carried package in [param customer]'s mailbox: it shrinks into
## the box and is gone.
func _post(customer: Character) -> void:
	var package := _let_go()
	var home := SoftLock.home_of(customer)
	var mailbox := home.get_mailbox() if home else null
	package.freeze = true
	package.set_physics_process(false)
	package.collision_layer = 0
	package.collision_mask = 0
	package.remove_from_group(&"packages")
	var into := mailbox.global_position + Vector3.UP * 1.1 if mailbox else package.global_position
	var tween := package.create_tween().set_parallel()
	tween.tween_property(package, "global_position", into, 0.15)
	var mesh := package.get_node_or_null("Mesh") as Node3D
	if mesh:
		tween.tween_property(mesh, "scale", Vector3.ONE * 0.01, 0.15)
	tween.chain().tween_callback(package.queue_free)
	package_mailed.emit(package, customer)


## Gives the carried package straight to [param customer]: they catch it
## where it is, facing the elf, with no flight.
func _hand_over(customer: Character) -> void:
	var package := _let_go()
	var toward := _flat(customer.global_position - global_position)
	if toward.length_squared() < 0.0001:
		toward = -global_basis.z
	customer.catch(package, package.global_position, toward.normalized())
	package_handed_over.emit(package, customer)


## Throws the carried package at [param target] (a SoftLock target): rolls
## against its odds, aims at the hit or miss point, and launches along an
## arc traced to land there first.
func _throw_at(target: Dictionary) -> void:
	var roll := forced_roll if forced_roll >= 0.0 else _rng.randf()
	var odds: float = target.odds
	var hit := roll < odds
	var origin := _carry_point.global_position
	var aim := Vector3.ZERO
	var plan := {}
	var window := -1
	match target.kind:
		SoftLock.Kind.DOORSTEP:
			var customer := target.node as Character
			if hit:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool:
					return Character.from_collider(c) == customer)
			else:
				var home := SoftLock.home_of(customer)
				var points: Array[Vector3] = []
				if home:
					points = home.get_window_points()
				# The nearer window first; the other if a customer or post is in the way.
				var order := range(points.size())
				order.sort_custom(func(a: int, b: int) -> bool:
					return origin.distance_squared_to(points[a]) < origin.distance_squared_to(points[b]))
				for i: int in order:
					# The window's middle, then its outer side (further from the door).
					var outward := _flat(points[i] - home.global_position).normalized()
					for point: Vector3 in [points[i], points[i] + outward * WINDOW_EDGE_SHIFT]:
						plan = _plan_throw(origin, point, _lands_at(point), false)
						if not plan.is_empty():
							window = i
							aim = point
							break
					if not plan.is_empty():
						break
				if plan.is_empty() and not order.is_empty():
					window = order[0]
					aim = points[window]
				elif order.is_empty():
					aim = target.point
		SoftLock.Kind.MAILBOX:
			var home := target.node as GreyboxHome
			var zone := home.get_mailbox_zone()
			if hit:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool: return c == zone)
			else:
				var inward := _flat(-home.global_basis.z).normalized()
				aim = home.get_mailbox().global_position + inward * miss_scatter
				plan = _plan_throw(origin, aim, _lands_at(aim))
		_:
			var bystander := target.node as Character
			if hit:
				aim = target.point
				plan = _plan_throw(origin, aim, func(c: Object, _at: Vector3) -> bool:
					return Character.from_collider(c) == bystander)
			else:
				var away := _flat(bystander.global_position - origin).normalized()
				var beside := away.cross(Vector3.UP).normalized()
				if beside == Vector3.ZERO:
					beside = global_basis.x
				if _rng.randf() < 0.5:
					beside = -beside
				aim = bystander.global_position + beside * miss_scatter
				plan = _plan_throw(origin, aim, _lands_at(aim))
	var launch: Vector3 = plan.get("velocity", _launch_velocity(origin, aim, throw_angle))
	var package := _let_go()
	if target.kind == SoftLock.Kind.MAILBOX and not goes_to(package, target.node as GreyboxHome):
		# Another home's mailbox doesn't take it: it lands loose (wrong_house).
		package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	if package.is_big():
		# A big box doesn't fit a mailbox: it falls through the zone and lands.
		package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, launch)
	var thrown := target.duplicate()
	thrown.hit = hit
	thrown.aim = aim
	thrown.roll = roll
	if window >= 0:
		thrown.window = window
	package_thrown.emit(package, thrown)


## A miss's check: the first thing hit is no character, no delivery zone,
## and within AIM_TOLERANCE of [param aim].
func _lands_at(aim: Vector3) -> Callable:
	return func(c: Object, at: Vector3) -> bool:
		return Character.from_collider(c) == null and not c is DeliveryZone \
				and at.distance_to(aim) <= AIM_TOLERANCE


## Finds a launch from [param origin] to [param aim] whose traced arc first
## hits something [param accepts] (collider, hit point) takes, starting at
## throw_angle and raising it by ANGLE_STEP. Returns {velocity, angle}, or
## with [param fallback] the throw_angle launch if none works ({} without).
func _plan_throw(origin: Vector3, aim: Vector3, accepts: Callable, fallback: bool = true) -> Dictionary:
	var mask := 0
	var flight_time := 6.0
	var package := carried_package()
	if package:
		mask = package.landing_mask
		flight_time = package.max_flight_time
	var space := get_world_3d().direct_space_state
	var step := 1.0 / Engine.physics_ticks_per_second
	var angle := throw_angle
	while angle <= MAX_THROW_ANGLE + 0.01:
		var launch := _launch_velocity(origin, aim, angle)
		var hit := ThrowArc.trace(space, origin, launch, ThrowArc.default_gravity(), mask, [],
				flight_time, step)
		if not hit.is_empty() and accepts.call(hit.collider, hit.position):
			return {velocity = launch, angle = angle}
		angle += ANGLE_STEP
	return {velocity = _launch_velocity(origin, aim, throw_angle), angle = throw_angle} if fallback else {}


## The launch velocity from [param origin] that comes down through [param aim]
## at [param angle] degrees, with no carried velocity.
func _launch_velocity(origin: Vector3, aim: Vector3, angle: float) -> Vector3:
	var offset := aim - origin
	var flat := _flat(offset)
	var side := flat.normalized() if flat.length_squared() > 0.0001 else _flat(-global_basis.z).normalized()
	return ThrowArc.launch_velocity(side, flat.length(), angle, Vector3.ZERO,
			ThrowArc.default_gravity(), -offset.y)


## The nearest thief that can be knocked over within shove_range (flat), or null.
func _thief_in_reach() -> BoardThief:
	var best: BoardThief = null
	var best_distance := shove_range
	for node in get_tree().get_nodes_in_group(&"board_thieves"):
		var thief := node as BoardThief
		if thief == null or not thief.is_active():
			continue
		var distance := _flat_distance(thief)
		if distance <= best_distance:
			best = thief
			best_distance = distance
	return best


## Knocks [param thief] over, away from the elf (the way the elf faces if
## they're on the same spot), and leans into it.
func _shove(thief: BoardThief) -> void:
	var direction := _flat(thief.global_position - global_position)
	if direction.length_squared() < 0.0001:
		direction = _flat(-global_basis.z)
	direction = direction.normalized()
	if thief.knock_down(direction):
		_lean(direction)


## The nearest active pest within shove_range (flat), or null.
func _pest_in_reach() -> Pest:
	var best: Pest = null
	var best_distance := shove_range
	for node in get_tree().get_nodes_in_group(&"pests"):
		var pest := node as Pest
		if pest == null or not pest.is_active():
			continue
		var distance := _flat_distance(pest)
		if distance <= best_distance:
			best = pest
			best_distance = distance
	return best


## Knocks [param pest] over, away from the elf (the way the elf faces if
## they're on the same spot), and leans into it.
func _shove_pest(pest: Pest) -> void:
	var direction := _flat(pest.global_position - global_position)
	if direction.length_squared() < 0.0001:
		direction = _flat(-global_basis.z)
	direction = direction.normalized()
	if pest.knock_down(direction):
		_lean(direction)


## True when the elf's bump is ready (not cooling down after the last one).
func bump_ready() -> bool:
	return _bump_left <= 0.0


## True if [param point] (world) is inside facing_cone_degrees around the way
## the elf faces (flat). A point right under the elf counts as in front.
func faces(point: Vector3) -> bool:
	var offset := _flat(point - global_position)
	var forward := _flat(-global_basis.z)
	if offset.length() < 0.05 or forward.length_squared() < 0.0001:
		return true
	return forward.normalized().angle_to(offset.normalized()) <= deg_to_rad(facing_cone_degrees) * 0.5


## Bumps [param pest] back away from the elf (Pest.bump_back), leaning into
## it, and puts the bump on cooldown. False, and nothing happens, if the bump
## isn't ready or the pest can't be bumped.
func bump(pest: Pest) -> bool:
	if not bump_ready() or not is_instance_valid(pest) or not pest.bump_back(global_position):
		return false
	_bump_left = bump_cooldown
	var toward := _flat(pest.global_position - global_position)
	if toward.length_squared() > 0.0001:
		_lean(toward.normalized())
	return true


## Cools the bump down, then, when it's ready, bumps the nearest active pest
## within bump_range (flat) that the elf faces.
func _update_bumps(delta: float) -> void:
	_bump_left = maxf(_bump_left - delta, 0.0)
	if not bump_ready():
		return
	var best: Pest = null
	var best_distance := bump_range
	for node in get_tree().get_nodes_in_group(&"pests"):
		var pest := node as Pest
		if pest == null or not pest.is_active() or not faces(pest.global_position):
			continue
		var distance := _flat_distance(pest)
		if distance <= best_distance:
			best = pest
			best_distance = distance
	if best:
		bump(best)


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
	_hand_over_armed = false
	_hand_over_held = 0.0
	_hand_over_ring.set_progress(0.0)
	_stop_greeting()
	var origin := _carry_point.global_position
	var offset := origin - global_position
	var ahead := _flat(offset).dot(forward)
	var velocity := ThrowArc.launch_velocity(forward, maxf(distance - ahead, 0.1), throw_angle,
			Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := _let_go()
	package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, velocity)
	return package


## Tips the Visual towards [param direction] (flat, world) and back upright.
func _lean(direction: Vector3) -> void:
	if _lean_tween:
		_lean_tween.kill()
	_visual.quaternion = _visual_rest
	var axis := Vector3.UP.cross((global_basis.inverse() * direction).normalized()).normalized()
	var leaning := Quaternion(axis, deg_to_rad(shove_lean_degrees)) * _visual_rest
	_lean_tween = create_tween()
	_lean_tween.tween_property(_visual, "quaternion", leaning, shove_lean_time * 0.4) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_lean_tween.tween_property(_visual, "quaternion", _visual_rest, shove_lean_time * 0.6) \
			.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)


## The package pile within pickup_range (flat) that the elf would pick
## (_reach_score), or null.
func _pile_in_reach() -> PackagePile:
	return _best_in_reach(get_tree().get_nodes_in_group(&"package_piles"), pickup_range) as PackagePile


## The package on a PackageShelf within pickup_range (flat) that the elf would
## pick, or null.
func _shelf_package_in_reach() -> Package:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"package_shelves"):
		if node is PackageShelf:
			found.append_array((node as PackageShelf).packages())
	return _best_in_reach(found, pickup_range) as Package


## The box on a PackageCounter within pickup_range (flat) that the elf would
## pick, or null.
func _counter_package_in_reach() -> Package:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"package_counters"):
		if node is PackageCounter:
			found.append_array((node as PackageCounter).packages())
	return _best_in_reach(found, pickup_range) as Package


## The ItemBin (with an item) within pickup_range (flat) that the elf would
## pick, or null.
func _bin_in_reach() -> ItemBin:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"item_bins"):
		if node is ItemBin and (node as ItemBin).item != null:
			found.append(node)
	return _best_in_reach(found, pickup_range) as ItemBin


## The PackingTable within pickup_range (flat) that the elf would pick: with
## [param with_item], one with an item on it; without, an empty one. Or null.
func _table_in_reach(with_item: bool) -> PackingTable:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"packing_tables"):
		if node is PackingTable and (node as PackingTable).is_empty() != with_item:
			found.append(node)
	return _best_in_reach(found, pickup_range) as PackingTable


## What an empty-handed press would take: a package on a shelf, counter or
## parked cart, a pile, an item bin, or a table with an item to pack. The one
## with the lowest _reach_score in pickup_range: in front first, then nearest.
## Null if none.
func _pick_target() -> Node3D:
	return _best_in_reach([_shelf_package_in_reach(), _counter_package_in_reach(),
			_cart_package_in_reach(), _pile_in_reach(), _bin_in_reach(),
			_table_in_reach(true)], pickup_range)


## What a press now would pick up, pack at or put an item on (see
## _pick_target; carrying an unpacked item, the empty table in reach), shown by
## the target marker. Null while pushing, carrying a packed box, or with
## nothing in reach.
func action_target() -> Node3D:
	if is_pushing():
		return null
	if not is_carrying():
		return _pick_target()
	if _carrying_unpacked():
		return _table_in_reach(false)
	return null


## The node among [param nodes] (nulls and freed ones skipped) within
## [param reach] (flat) with the lowest _reach_score, or null. A package a pest
## is eating is never picked.
func _best_in_reach(nodes: Array, reach: float) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for node: Variant in nodes:
		if not is_instance_valid(node) or not node is Node3D:
			continue
		if node is Package and (node as Package).is_being_eaten():
			continue
		var each := node as Node3D
		if _flat_distance(each) > reach:
			continue
		var score := _reach_score(each)
		if score < best_score:
			best = each
			best_score = score
	return best


## How the action ranks [param node] (lower wins): its flat distance, plus
## BEHIND_PENALTY when it's outside facing_cone_degrees around the way the elf
## faces. Something right under the elf counts as in front.
func _reach_score(node: Node3D) -> float:
	var offset := _flat(node.global_position - global_position)
	var distance := offset.length()
	var forward := _flat(-global_basis.z)
	if distance < 0.05 or forward.length_squared() < 0.0001:
		return distance
	var angle := forward.normalized().angle_to(offset / distance)
	if angle > deg_to_rad(facing_cone_degrees) * 0.5:
		return distance + BEHIND_PENALTY
	return distance


## The marker over the action_target: a small downward cone in the elf's
## colour, top_level, hidden until there's a target.
func _make_target_marker() -> void:
	_target_marker = MeshInstance3D.new()
	_target_marker.name = "TargetMarker"
	var cone := CylinderMesh.new()
	cone.top_radius = 0.14
	cone.bottom_radius = 0.0
	cone.height = 0.28
	cone.radial_segments = 12
	_target_marker.mesh = cone
	_target_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker.top_level = true
	_target_marker.visible = false
	add_child(_target_marker)


## Puts the target marker over this frame's action_target, bobbing, or hides it.
func _update_target_marker() -> void:
	var target := action_target()
	_target_marker.visible = target != null
	if target == null:
		return
	var height := target_marker_height
	if target is Package:
		height = target_marker_package_height
	elif target is PackingTable:
		height = target_marker_table_height
	var bob := sin(Time.get_ticks_msec() * 0.006) * 0.06
	_target_marker.global_transform = Transform3D(Basis.IDENTITY,
			target.global_position + Vector3.UP * (height + bob))


## The node the target marker is over now, or null if hidden.
func target_marker_target() -> Node3D:
	return action_target() if _target_marker and _target_marker.visible else null


## The table this elf is packing at this frame, or null.
func packing_table() -> PackingTable:
	return _packing_table if is_instance_valid(_packing_table) else null


## Adds this elf's share to the packing it started, while the button stays
## held, it's empty-handed and in reach, and the same item is on the table.
## Otherwise (or once the item is packed) it stops until a new press.
func _update_packing(delta: float) -> void:
	if _packing_table == null:
		return
	if not (is_instance_valid(_packing_table) and act_held() and not is_carrying()
			and is_instance_valid(_packing_item) and _packing_table.current() == _packing_item
			and _flat_distance(_packing_table) <= pickup_range):
		_packing_table = null
		_packing_item = null
		return
	if _packing_table.pack(delta):
		_packing_table = null
		_packing_item = null


## True while the elf carries an item that isn't packed yet.
func _carrying_unpacked() -> bool:
	var package := carried_package()
	return package != null and package.item != null and not package.packed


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
	_set_down = package


## The parked handcart whose grip is nearest, within handle_range (flat), or null.
func _handle_in_reach() -> Handcart:
	var best: Handcart = null
	var best_distance := handle_range
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart == null or not cart.is_parked():
			continue
		var distance := _flat(cart.grip_position() - global_position).length()
		if distance <= best_distance:
			best = cart
			best_distance = distance
	return best


## The package in a parked handcart within pickup_range (flat) that the elf
## would pick, or null.
func _cart_package_in_reach() -> Package:
	var found: Array = []
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart and cart.is_parked():
			found.append_array(cart.packages())
	return _best_in_reach(found, pickup_range) as Package


## The handcart [param package] sits in, or null.
func _cart_of(package: Package) -> Handcart:
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart and cart.packages().has(package):
			return cart
	return null


## Puts the carried package in the free slot nearest the elf of a parked
## handcart, within pickup_range (flat). False if there's none in reach.
func _load_cart() -> bool:
	var best: Handcart = null
	var best_slot := -1
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart == null or not cart.is_parked():
			continue
		var slot := cart.free_slot_in_reach(global_position, pickup_range)
		if slot < 0:
			continue
		var distance := _flat(cart.slot_position(slot) - global_position).length()
		if distance < best_distance:
			best = cart
			best_slot = slot
			best_distance = distance
	if best == null:
		return false
	# Let go first, so the cart keeps the package's own collisions for take().
	var package := _let_go()
	if not best.load_package(package, best_slot):
		_pick_up(package)
		return false
	return true


## The parked handcart with a free slot whose bed centre is nearest
## [param point] (flat), within cart_throw_assist, or null.
func _assist_cart(point: Vector3) -> Handcart:
	var best: Handcart = null
	var best_distance := cart_throw_assist
	for node in get_tree().get_nodes_in_group(&"handcarts"):
		var cart := node as Handcart
		if cart == null or not cart.is_parked() or not cart.has_room():
			continue
		var distance := _flat(cart.bed_center() - point).length()
		if distance <= best_distance:
			best = cart
			best_distance = distance
	return best


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - global_position).length()


## The nearest loose package within walk_pickup_range (flat, and not far
## above or below), or null. A package in any elf's arms isn't loose: it
## keeps the loose_time it had when picked up, so it's skipped by name.
func _loose_package_in_reach() -> Package:
	var best: Package = null
	var best_distance := walk_pickup_range
	var carried := []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			carried.append(elf.carried_package())
	if not is_instance_valid(_set_down) or _flat_distance(_set_down) > walk_pickup_range:
		_set_down = null
	for node in get_tree().get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.loose_time() < walk_pickup_delay or carried.has(package) \
				or package.is_being_eaten():
			continue
		if package == _set_down:
			continue
		var offset := package.global_position - global_position
		if absf(offset.y) > 1.5:
			continue
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= best_distance:
			best = package
			best_distance = distance
	return best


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


## Lets the carried package leave the elf's hands with no throw and no
## delivery (its customer gave up and it's about to vanish): it stays where it
## is in the world, frozen and touching nothing, and any hold is cancelled.
## Returns it, or null when empty-handed.
func drop_carried_silently() -> Package:
	var package := carried_package()
	_carried = null
	_hand_over_armed = false
	_hand_over_held = 0.0
	_hand_over_ring.set_progress(0.0)
	_stop_greeting()
	if package and get_parent():
		package.reparent(get_parent())
	return package


## Lobs the carried package so it lands lob_distance ahead of the elf on flat
## ground (free_throw_distance with the soft lock off; big_lob_distance either
## way for a big box), with no carried
## velocity, where it lies loose. Landing within cart_throw_assist of a parked
## handcart's bed centre (with a free slot), it's aimed at the bed centre
## instead and goes into the cart.
func _lob() -> void:
	var distance := lob_distance if SoftLock.enabled else free_throw_distance
	if is_carrying_big():
		distance = big_lob_distance
	var origin := _carry_point.global_position
	var forward := -global_basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var aim := global_position + forward * distance
	var cart := _assist_cart(aim)
	var velocity := Vector3.ZERO
	if cart:
		aim = cart.bed_center()
		velocity = _launch_velocity(origin, aim, throw_angle)
	else:
		var offset := origin - global_position
		var ahead := Vector3(offset.x, 0.0, offset.z).dot(forward)
		velocity = ThrowArc.launch_velocity(forward, distance - ahead, throw_angle,
				Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
	var package := _let_go()
	# Mailboxes don't catch it: posting is a hold at the mailbox. A cart's
	# catch zone is on its own layer, so it still takes the package in.
	package.landing_mask &= ~MAILBOX_TARGETS_LAYER
	package.launch(origin, velocity)
	var thrown := {aim = aim}
	if cart:
		thrown.cart = cart
	package_thrown.emit(package, thrown)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The controller's left stick, raw (up is negative y).
func _read_stick() -> Vector2:
	return Vector2(Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_Y))


func _apply_color() -> void:
	for mesh: MeshInstance3D in [_hat, _ring, _target_marker]:
		if mesh == null:
			continue
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		mesh.material_override = material

class_name Elf
extends CharacterBody3D
## A player's elf on the greybox board: a big bearded head under a pointy hat,
## with a flat ring on the ground, both in the player's colour. Its parts are
## ToyParts under Visual, and its face is toy_face.gdshader.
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
## Two buttons. Grab is for hands (take, put in, put down, hand over): the
## "p<player_index>_grab" key, A on its own controller, or touch_grab. Use
## is for work and getting rid of things (whack, chop, catch, gather, pack, ring the bell, swing, throw): the
## "p<player_index>_use" key, X, or touch_use. grab_pressed() and
## use_pressed() are true on the physics frame their button goes down (a tap of Use so short
## it's up again by then still counts),
## grab_held() and use_held() while it's down. The press that joins a
## controller counts as neither: each button is ignored until it's been up
## once. When both go down on the same frame only Grab acts.
##
## Grab is ElfGrab (the "Grab" child), acting on what ElfReach (the "Reach"
## child) picks. Empty-handed it takes the best
## thing within pickup_range (flat): a loose item or a
## package, on the ground, a package or a whole pile of items on a slot (ItemSlots: the
## shelf's and the table's), or a new item from an ItemBin. Anything inside
## facing_cone_degrees ahead beats anything outside it, and the nearest wins
## within each.
## Holding something, a package is handed
## over (below) if its customer is there. Otherwise the best counts, the same way: more to
## stack on it, or, only inside that cone, a slot that's free or has a pile with room, where it
## all goes. With none of those it's all set
## down, loose and upright, set_down_distance ahead,
## at least set_down_spacing from anything else lying there.
##
## It carries up to stack_size sealed packages, one on another (carried_packages()):
## holding one, Grab takes another in reach off a slot, or all that fit off the ground, on
## top. Loose items stack the same way, of any mix, but never with packages. Big boxes don't stack. A hit scatters a
## stack of two or more (scatter()).
## A stack is held a little lower than one thing, each a little crooked on the one
## under it, and it sways as the elf walks (_arrange_load), for show only. One of more than
## max_pile_height stands in two piles side by side, filled row by row, so the last one is
## always in the top row.
##
## In the post office's zone, items it gathered (Package.came_from) go to their bins out of
## its arms by themselves (DepositZone); those from a bin or a slot stay.
## With a pile it lifted off a slot, Grab at any bin puts it all back (DepositZone.put_back).
##
## Nothing goes into the hands by walking over it. What the elf gathers (a harvested spore, a
## chopped log, a caught firefly's lamp) always lands on the ground (Gathered). Only the
## net's fish come straight into the arms, with Grab (FishingSpot.pull_in).
##
## Empty-handed, Use (_handle_use) first whacks a hazard (see Whacking below). Else
## it goes for the best thing in reach, in front first, then nearest
## (ElfReach.use_target):
## - a tree is chopped, on a beat (ElfChop, the "Chop" child; see Whacking). The first
##   press also puts the team's TreeSaw on it, if they have it and it's free;
## - a firefly is caught, and drops its lamp (Firefly.catch_by);
## - a harvest bin (ItemBin.harvest, the spore patch) or the net at a fishing spot starts
##   gathering (ElfGather, the "Gather" child): held, a harvest gives one item per
##   harvest_time, and letting go loses the progress;
## - a pile on the packing table that makes something is boxed up (ElfPack, the
##   "Pack" child) by a hold, and letting go keeps the progress.
## With none of those, in front or behind, the bell in front of it (DayBell, also ElfPack)
## is rung by a hold, which calls the next customers or ends the day; letting go loses the
## progress. While it can't be rung a press only shakes it and pops up how many are left.
## Then, anywhere beside the copter, its horn once the team has a good one (CopterHorn, also
## ElfPack): a hold honks it, and while it recharges a press pops up the seconds left.
## With none of those, a pile in reach that makes nothing shakes,
## and with none of those either Use swings at nothing.
##
## A thick outline in the elf's colour goes round what Grab would take, or put
## its load in or on, and what Use would act on, except enemies (ElfOutline).
##
## Carrying a package and facing a waiting customer within hand_over_range,
## a press of Grab hands everyone at that home what's for them at once (Character.catch, no
## flight; the others needn't be in reach). Facing a
## waiting customer's mailbox within mailbox_range (and no customer), Grab
## starts a hold instead: held for mailbox_hold_time it posts the package
## (package_mailed), with a ProgressRing filling over the mailbox; letting go,
## turning away or walking out of range cancels it (ElfHandOver, the "HandOver"
## child). Throws pass through mailboxes, so a mailbox is only ever a hold.
## A package addressed to a home (Package.address) only goes to that
## home's customer or mailbox; a box of an item only on a customer who ordered
## that item (Character.wanted_item) or anything; a plain unaddressed one on
## anyone's (see DeliveryRules.goes_to). Grab facing a waiting customer in reach at whose home
## nobody wants any of it (or another's mailbox) starts nothing: that customer shakes their
## head (Character.shake_head). With nobody in reach to hand to, a press facing a PartCrate
## within hand_over_range puts in every box the crate needs (boxes_put_in), before any mailbox;
## one that needs none of them only refuses (PartCrate.refuse), and nothing is set down. An item
## is never handed over or posted. Of a stack, a customer gets the
## topmost package that's for them (ElfHandOver).
##
## Carrying anything, Use boxes up a pile in front, rings a bell there that can be rung, or
## honks the copter's horn there if it's ready
## (ElfReach.use_target), and goes on holding its load.
## Anywhere else it throws it straight ahead,
## free_throw_distance, where it lands loose (ElfThrow, the "Throw" child).
## Of a stack of items it throws the top one. Of packages it throws the one for the nearest customer in front, else the top one.
## With the copter's part "Hold to lob" (can_lob) that's a quick press, and it throws as the
## button comes up. Held for longer it aims instead (ElfLob, the "Lob" child): the elf stands
## still, what would walk it moves a marker anywhere on the board, and letting go throws there,
## over everything. Grab, a hit and the like call it off. What a press is for is settled as it
## goes down.
## With "Pack anywhere" (packs_anywhere) and loose items in the arms, holding it that long
## boxes them all up in its arms instead (ElfPack.start_load), while it stands still.
## Only a package is graded where it lands. No
## carried velocity is added. While carrying, the package sits frozen in its arms
## (CarryPoint), touching nothing, and the elf walks at carry_speed_scale of
## walk_speed (top_speed(), which also has what the copter's parts change). Its hands move forward to the sides of what it carries, and back
## down once it has let go (_move_hands), for show only.
##
## A big box (Package.is_big) is held a little further out and lower, slows
## the elf to big_carry_speed_scale, is thrown only big_lob_distance, and
## doesn't fit mailboxes: no mailbox hold. Hand-overs work as usual.
##
## Whacking: an empty-handed Use whacks the nearest active Pest (group
## "pests") or Thief (group "thieves") within whack_range (flat) and inside
## whack_cone_degrees around the way the elf faces (ElfReach.whack_target),
## hitting it away from the elf and leaning into it (knock()). A hit knocks a
## thief over; a pest it hurts, and the last of its health knocks it over
## (Pest.take_hit). A target
## to whack beats anything to gather or pack, and is never outlined.
## A whack that counts starts the elf's recharge (ElfWhack, the "Whack" child):
## until it's full, a press with a pest or thief in reach only swings at it and
## pulses the ring round the elf's feet.
## Walking into one does nothing. With no hazard to whack, Use can
## chop the nearest ChoppableTree within chop_range and the same cone
## (ElfReach.chop_target) the same way: one whack on it (ChoppableTree.chop),
## leaning into it. That starts a dial (ElfChop): holding Use lands another each time it
## has gone round, and a new press just before then lands a strong one. While it's up every
## press of Use is for it, whichever way the elf faces, unless a pest or thief is there to
## whack, which ends the chopping: a held Use never whacks one. Every first whack, and an empty-handed
## Use with nothing to work on, is a swing: the elf leans
## and hops over WHACK_HOP_TIME, through its normal movement (so walls stop
## it): towards a hazard by whack_step at most, stopping WHACK_STOP_SHORT from
## it, or else whack_hop ahead. For whack_cooldown after a swing a press that would
## whack or swing does nothing (a first one at a tree, held on, chops once that's over, and
## the dial's hits never wait; one
## that gathers or packs still works, but not
## with a pest or thief in reach: the press is always for that). A
## carrier never whacks: Use throws its load (which bonks what it hits). A pest's
## lunge takes hearts, carrying or not (see Hearts below).
##
## In a Creek, the water pushes it along (add_push) on top of its own walking,
## for that frame's move only, so the push never builds up in its velocity.
##
## Hearts (ElfHearts, the "Hearts" child): a hit takes some, pushes the elf back
## (push_back) and stops its gathering, chopping, packing and aiming (stop_work). With none left
## it's knocked out: it drops its load and lies there touching nothing
## (go_down), then comes back at its spawn (stand_up). Until then only its
## buttons and its hearts update.
##
## With the copter's part "Wind up" (winds_up), a hand-over by hand winds it up for a while
## (ElfWound, the "Wound" child): it walks and works faster, with a gold key turning in its back.
##
## With controls_off (the evening's screens are up) it ignores walking, Grab and Use, and
## outlines nothing. Its presses are still read, for the screens.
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
## Seconds a swing's hop (whack_hop or whack_step) takes.
const WHACK_HOP_TIME := 0.1
## How far (flat, in m) from the pest or thief it whacks a hop stops.
const WHACK_STOP_SHORT := 1.0

## Something (a package or an item) was thrown straight ahead.
## [param target] is {aim}: where it should land on
## flat ground. Emitted right after launch, so the package's landed signal
## can still be connected.
signal package_thrown(package: Package, target: Dictionary)
## A package was set down on the ground with Grab.
signal package_set_down(package: Package)
## [param package] was given to a waiting customer: they caught it.
signal package_handed_over(package: Package, customer: Character)
## A hold at a waiting customer's mailbox completed: [param package] was
## posted (and is gone).
signal package_mailed(package: Package, customer: Character)
## A press of Grab put one or more packages in [param crate]. Once for each press, when all
## are in.
signal boxes_put_in(crate: PartCrate)

## Which player this is (1 or 2): picks the keyboard actions.
@export_range(1, 2) var player_index := 1
## The player's colour, for the hat and the ring.
@export var color := Color(1.0, 0.55, 0.1):
	set(value):
		color = value
		if is_node_ready():
			_apply_color()
## Top walking speed, in m/s.
@export_range(0.0, 20.0, 0.1) var walk_speed := 3.0
## How quickly it reaches walk_speed and stops again, in m/s².
@export_range(0.1, 200.0, 0.5) var acceleration := 30.0
## How quickly it turns to face the way it's walking, in rad/s.
@export_range(0.1, 50.0, 0.1) var turn_speed := 12.0
## Stick tilt (0 to 1) below which the controller's stick is ignored.
@export_range(0.0, 0.9, 0.01) var stick_deadzone := 0.2

@export_group("Carrying")
## How close (flat, in m) the elf must be to something on the ground, a slot of
## the shelf or the table, or an item bin to take it, put its load there or work
## at it.
@export_range(0.0, 5.0, 0.05) var pickup_range := 1.4
## Width of the cone in front of the elf, in degrees, inside which the action
## picks things: in reach, anything in it beats anything outside it (behind or
## to the side), and the nearest wins among each. Outside it only counts when
## nothing in it is in reach, and never for where Grab puts a load.
@export_range(0.0, 360.0, 1.0) var facing_cone_degrees := 120.0
## The most sealed packages, or loose items, it carries, one on another. The part "Carry six"
## raises it (RunBoosts).
@export_range(1, 6) var stack_size := 3
## The most in one pile in its arms. With more it holds two piles, side by side, this far
## apart (m).
@export_range(1, 6) var max_pile_height := 3
@export_range(0.0, 0.5, 0.01) var pile_gap := 0.08
## Share of walk_speed it walks at while carrying a package, or a stack of them.
@export_range(0.1, 1.0, 0.01) var carry_speed_scale := 0.75
## Share of walk_speed it walks at while carrying a big box (Package.is_big).
@export_range(0.1, 1.0, 0.01) var big_carry_speed_scale := 0.5
## How many times walk_speed it goes with one thing in its arms, big or not, or none, while it
## runs_light.
@export_range(1.0, 3.0, 0.05) var light_speed_scale := 1.4
## The fastest it ever goes by itself, in m/s, whatever makes it faster.
@export_range(0.1, 20.0, 0.1) var fastest_speed := 5.4
## How far ahead (flat, in m, from the elf) a big box's throw lands on flat
## ground.
@export_range(0.1, 10.0, 0.1) var big_lob_distance := 1.0
## How far ahead (flat, in m, from the elf) an item or package is set down.
@export_range(0.0, 3.0, 0.05) var set_down_distance := 0.6
## How far (flat, in m) something is set down from anything else lying there:
## it goes to the nearest spot that's free.
@export_range(0.0, 3.0, 0.05) var set_down_spacing := 0.7
## The same between two boxes, which are bigger. Between a box and an item it's halfway.
@export_range(0.0, 3.0, 0.05) var box_set_down_spacing := 1.0
## Seconds after Grab took something during which it puts nothing down, for a second tap.
@export_range(0.0, 2.0, 0.05) var double_tap_time := 0.25
## How far ahead (flat, in m, from the elf) a throw lands on flat ground.
@export_range(0.1, 15.0, 0.1) var free_throw_distance := 3.5
## Launch angle above horizontal for throws, in degrees.
@export_range(5.0, 85.0, 1.0) var throw_angle := 50.0
## How much lower (m) the bottom one is held for each one on top of it.
@export_range(0.0, 0.5, 0.01) var stack_dip := 0.08
## How far each is turned (degrees) and moved to the side (m) from the one under it, one
## way and then the other.
@export_range(0.0, 45.0, 0.5) var stack_crooked_degrees := 7.0
@export_range(0.0, 0.2, 0.005) var stack_crooked_shift := 0.025
## How far (degrees) each leans on the one under it at most as the elf walks at full
## speed, and how many times a second a stack sways there and back.
@export_range(0.0, 20.0, 0.5) var stack_sway_degrees := 3.0
@export_range(0.0, 10.0, 0.1) var stack_sway_rate := 1.8
## Degrees between neighbours when a stack is knocked out of its arms.
@export_range(0.0, 120.0, 1.0) var scatter_degrees := 40.0
## Where its hands go while carrying (m, in the Visual's space): how far outside
## the load's sides their middles are, how high, and how far ahead (-z).
@export var hands_carrying := Vector3(0.03, 0.72, -0.42)
## How fast they move there and back, in m/s.
@export_range(0.1, 50.0, 0.1) var hand_speed := 5.0

@export_group("Whacking")
## How close (flat, in m) a pest or thief must be for an empty-handed press to
## whack it.
@export_range(0.0, 5.0, 0.05) var whack_range := 2.0
## How close (flat, in m) a tree must be for an empty-handed press to chop it.
@export_range(0.0, 5.0, 0.05) var chop_range := 1.5
## Full width of the cone in front of the elf, in degrees, a pest, thief or tree
## must be inside to be whacked.
@export_range(0.0, 360.0, 1.0) var whack_cone_degrees := 140.0
## How far (in m) a swing at nothing, or a press at a tree, hops the elf forward, over
## WHACK_HOP_TIME.
@export_range(0.0, 2.0, 0.05) var whack_hop := 0.3
## The most (in m) a whack hops the elf towards the pest or thief it's for, over
## WHACK_HOP_TIME.
@export_range(0.0, 2.0, 0.05) var whack_step := 0.7
## Seconds after a swing during which a press can't whack or swing again.
@export_range(0.0, 3.0, 0.05) var whack_cooldown := 0.4
## How far the elf leans into a whack (or a swing at nothing), in degrees.
@export_range(0.0, 60.0, 1.0) var knock_lean_degrees := 22.0
## Seconds the lean takes, there and back.
@export_range(0.02, 2.0, 0.01) var knock_lean_time := 0.25

@export_group("Handing over")
## How close (flat, in m, elf to customer or to the middle of a crate) a press of Grab hands
## the package over.
@export_range(0.1, 5.0, 0.05) var hand_over_range := 2.0
## How close (flat, in m, elf to mailbox post) a hold posts the package.
@export_range(0.1, 5.0, 0.05) var mailbox_range := 1.2
## Seconds the button must be held to post it in a mailbox.
@export_range(0.05, 10.0, 0.05) var mailbox_hold_time := 1.0

@export_group("Cheering")
## How long a cheer() lasts (s), how high its two hops are (m), and how gold it glows (0 to 1).
@export_range(0.05, 5.0, 0.05) var cheer_time := 0.65
@export_range(0.0, 3.0, 0.05) var cheer_hop := 0.55
@export_range(0.0, 1.0, 0.05) var cheer_glow := 0.75
@export var cheer_color := Color(1.0, 0.76, 0.18)

@export_group("")

## The controller driving this elf, or -1 for none. Setting it ignores that
## controller's buttons until each is released, so the join press doesn't act.
var joypad_id := -1:
	set(value):
		joypad_id = value
		_grab_swallowed = value >= 0
		_use_swallowed = value >= 0
		# Whoever was aiming, or boxing up its load, doesn't have it any more.
		if is_node_ready():
			_lob.stop()
			_pack.stop_load()
## What the copter's parts let the whole team do (RunBoosts sets them): go faster with one
## thing in the arms or none ("Travel light"), hold Use to aim a throw ("Hold to lob"),
## be wound up by a hand-over ("Wind up"), and hold Use to box up the loose items in its arms
## ("Pack anywhere").
var runs_light := false
var can_lob := false
var winds_up := false
var packs_anywhere := false
## How many times each button has gone down (tests count presses).
var grab_presses := 0
var use_presses := 0
## Move input from the on-screen joystick (TouchControls), length 0 to
## 1, up is negative y. Added to the keyboard and stick before the length limit.
var touch_move := Vector2.ZERO
## True while a finger holds the on-screen Grab or Use button (TouchControls).
var touch_grab := false
var touch_use := false
## While true the elf only stands there: it coasts to a stop, whatever it was doing ends, and
## its buttons do nothing to the world. It keeps what it holds, still gets up when it's
## knocked out, and grab_pressed() and the rest still tell what its buttons do.
var controls_off := false:
	set(value):
		if value and not controls_off and is_node_ready():
			_stop_acting()
		controls_off = value

var _grab_held := false
var _grab_pressed := false
var _use_held := false
var _use_pressed := false
## True from joining until that controller button has been up once.
var _grab_swallowed := false
var _use_swallowed := false
## Use went down since the last physics frame, though it may be up again by now.
var _use_tapped := false
## What's in its arms, the bottom one first: one thing, or a stack of packages or items. Any may
## have been freed since.
var _arms: Array[Package] = []
## The collision layer (x) and mask (y) each had, by its instance id, put back when it's
## let go.
var _own_layers := {}
## How far through its sway a stack is (radians), and how strongly it sways, 0 to 1.
var _sway_phase := 0.0
var _sway := 0.0
var _lean_tween: Tween
var _cheer_tween: Tween
## What it glows with during a cheer.
var _cheer_look: StandardMaterial3D
## Seconds left before a press can whack or swing again (whack_cooldown).
var _whack_cooldown_left := 0.0
## Seconds left of the current swing's hop, and its velocity (flat, m/s).
var _hop_left := 0.0
var _hop_velocity := Vector3.ZERO
## Seconds left of a hit's push (push_back), and its velocity (flat, m/s).
var _knockback_left := 0.0
var _knockback_velocity := Vector3.ZERO
## Its own collision layers, put back when it stands up after being knocked out.
var _standing_layer := 0
var _standing_mask := 0
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO
## Half the width of what it carries, for its hands (m).
var _load_reach := 0.0

@onready var _visual: Node3D = $Visual
## The Visual's upright pose, which a lean starts from and goes back to.
@onready var _visual_rest := _visual.quaternion
@onready var _visual_rest_at := _visual.position
@onready var _hands: Array[Node3D] = [$Visual/HandL, $Visual/HandR]
## Where the hands are with nothing in them.
@onready var _hands_rest: Array[Vector3] = [_hands[0].position, _hands[1].position]
@onready var _carry_point: Marker3D = $CarryPoint
@onready var _reach: ElfReach = $Reach
@onready var _outline: ElfOutline = $Outline
@onready var _grab: ElfGrab = $Grab
@onready var _hand_over: ElfHandOver = $HandOver
@onready var _throw: ElfThrow = $Throw
@onready var _gather: ElfGather = $Gather
@onready var _pack: ElfPack = $Pack
@onready var _chop: ElfChop = $Chop
@onready var _hearts: ElfHearts = $Hearts
@onready var _whack: ElfWhack = $Whack
@onready var _wound: ElfWound = $Wound
@onready var _lob: ElfLob = $Lob
@onready var _stars: Node3D = $Stars


func _ready() -> void:
	add_to_group("players")
	collision_layer = PLAYERS_LAYER
	collision_mask = WORLD_LAYER | FENCES_LAYER | Character.CHARACTER_LAYER | PLAYERS_LAYER
	_apply_color()


## Notes a press of Use, for _update_buttons: polled, a tap that's over between two physics
## frames would be missed.
func _input(event: InputEvent) -> void:
	var button := event as InputEventJoypadButton
	if button and joypad_id >= 0 and button.device == joypad_id and button.button_index == JOY_BUTTON_X \
			and button.pressed and not _use_swallowed:
		_use_tapped = true
	elif event.is_action_pressed("p%d_use" % player_index):
		_use_tapped = true


func _physics_process(delta: float) -> void:
	_update_buttons()
	if _hearts.is_knocked_out():
		_hearts.update(delta)
		return
	_hearts.update(delta)
	_reach.update_memory()
	_whack_cooldown_left = maxf(_whack_cooldown_left - delta, 0.0)
	_wound.update(delta)
	_hand_over.find_target()
	if controls_off:
		pass
	elif _grab_pressed:
		# While the elf aims or boxes up its load it only calls that off.
		var was_busy := _is_busy_with_load()
		_lob.stop()
		_pack.stop_load()
		if not was_busy:
			_grab.press()
	elif _use_pressed:
		_handle_use()
	_lob.update(delta)
	_chop.update(delta)
	_hand_over.update(delta)
	_pack.update(delta)
	_gather.update(delta)
	if not controls_off:
		_reach.update_outline()
	_move_hands(delta)
	_sway_load(delta)
	# Aiming, that moves the marker instead.
	var dir := Vector3.ZERO if controls_off or _is_busy_with_load() else move_direction()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.move_toward(dir * top_speed(), _acceleration_now() * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= get_gravity().length() * delta
	var facing := _lob.facing() if _lob.is_aiming() else dir
	if facing.length_squared() > 0.0001:
		rotation.y = rotate_toward(rotation.y, atan2(-facing.x, -facing.z), turn_speed * delta)
	var extra := _push + _hop_step(delta) + _knockback_step(delta)
	_push = Vector3.ZERO
	if extra == Vector3.ZERO:
		move_and_slide()
		return
	# The pushes and the hop move it this frame only: the walking velocity is
	# put back after the slide, so they never build up.
	var walk := Vector2(velocity.x, velocity.z)
	velocity += extra
	move_and_slide()
	velocity.x = walk.x
	velocity.z = walk.y


## Whether holding Use has it stand still, aiming or boxing up what's in its arms.
func _is_busy_with_load() -> bool:
	return _lob.is_aiming() or _pack.is_packing_load()


## Whether holding Use boxes up what's in its arms: loose items only, with the part for it.
func can_pack_load() -> bool:
	return packs_anywhere and is_carrying() \
			and carried_packages().all(func(each: Package) -> bool: return each.is_item())


## Whether holding Use with what's in its arms does something else than a press, so a throw has
## to wait for the button to come up.
func can_hold_use() -> bool:
	return can_lob or can_pack_load()


## The elf's gathering by holding (harvesting).
func gather() -> ElfGather:
	return _gather


## The elf's work at piles, the bell, the copter's horn and its own load by holding.
func pack() -> ElfPack:
	return _pack


## The elf's chopping, and its dial.
func chop() -> ElfChop:
	return _chop


## The elf's hearts, and whether it's knocked out.
func hearts() -> ElfHearts:
	return _hearts


## The elf's recharge after a whack that hurt an enemy, and its ring.
func whack() -> ElfWhack:
	return _whack


## Whether the elf is wound up, for how much longer, and its key.
func wound() -> ElfWound:
	return _wound


## Whether the elf is aiming a lob, where, and at whom.
func lob() -> ElfLob:
	return _lob


## Its body, which a lean and a fall tip over and a hit makes blink.
func visual() -> Node3D:
	return _visual


## The stars that circle its head while it lies knocked out.
func stars() -> Node3D:
	return _stars


## What the elf can reach.
func reach() -> ElfReach:
	return _reach


## The outline round what the elf's buttons are for.
func outline() -> ElfOutline:
	return _outline


## The elf's Grab button.
func grab() -> ElfGrab:
	return _grab


## The elf's hand-overs and mailbox holds.
func hand_over() -> ElfHandOver:
	return _hand_over


## Pushes the elf by [param push] (world, flat, m/s) on top of its walking,
## for this physics frame only (a Creek calls it each frame the elf is in the
## water). Of several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


## The current top walking speed: walk_speed, times what its load and being wound up do to it,
## and never more than fastest_speed.
func top_speed() -> float:
	var speed := walk_speed * _load_speed_scale() * _wound.speed_scale()
	return minf(speed, fastest_speed)


## What the load does to its speed: slower while carrying, but faster with one thing or none
## if it runs_light.
func _load_speed_scale() -> float:
	if runs_light and carried_packages().size() <= 1:
		return light_speed_scale
	if not is_carrying():
		return 1.0
	return big_carry_speed_scale if is_carrying_big() else carry_speed_scale


## acceleration, and as much more as it goes faster than walk_speed, so it takes no longer to
## get going or to stop.
func _acceleration_now() -> float:
	return acceleration * maxf(top_speed() / maxf(walk_speed, 0.001), 1.0)


## True while the elf carries a big box (Package.is_big).
func is_carrying_big() -> bool:
	return is_carrying() and carried_package().is_big()


## True while the elf has something in its arms.
func is_carrying() -> bool:
	return carried_package() != null


## What's in the elf's arms (the top one of a stack), or null.
func carried_package() -> Package:
	for i in range(_arms.size() - 1, -1, -1):
		if is_instance_valid(_arms[i]):
			return _arms[i]
	return null


## Everything in the elf's arms, the bottom one first.
func carried_packages() -> Array[Package]:
	return _arms.filter(func(each: Variant) -> bool: return is_instance_valid(each))


## The top one of each pile in its arms: one, or two with more than max_pile_height, the left
## pile's first.
func tops_of_load() -> Array[Package]:
	var stack := carried_packages()
	if stack.size() <= max_pile_height:
		return stack.slice(-1)
	var tops := stack.slice(-2)
	if stack.size() % 2 == 1:
		tops.reverse()
	return tops


## True if [param package] could go on top of what the elf holds: both are loose items, or
## both sealed and neither big, and there's room (stack_size).
func can_stack(package: Package) -> bool:
	if package == null or not is_carrying():
		return false
	if package.is_item():
		return can_stack_item()
	var top := carried_package()
	return top.is_sealed() and not top.is_big() and package.is_sealed() and not package.is_big() \
			and carried_packages().size() < stack_size


## True if one more loose item could go on top of those the elf holds.
func can_stack_item() -> bool:
	return is_carrying() and carried_package().is_item() and carried_packages().size() < stack_size


## Moves [param package], one of those in its arms, to the top of the stack.
func bring_up(package: Package) -> void:
	if _arms.has(package):
		_arms.erase(package)
		_arms.append(package)
		_arrange_load()


## Lets go of [param package], wherever it is among what the elf holds, for whoever takes it
## over (the post office's DepositZone), and returns it. Null if the elf doesn't hold it.
func give_up(package: Package) -> Package:
	return _let_go(package) if carried_packages().has(package) else null


## Puts a new loose [param item] in the elf's arms, hopping there from [param from] (world).
## False, and nothing happens, if there's no room for it.
func take_new_item(item: DeliveryItem, from: Vector3) -> bool:
	if item == null or (is_carrying() and not can_stack_item()):
		return false
	var package := ItemBin.make_item(item, load(Gathered.PACKAGE_SCENE) as PackedScene, 0.0)
	_pick_up(package)
	package.hop_from(from)
	return true


## Everything in its arms is gone for good, and it holds [param packages] instead, which aren't
## in the tree yet, the first at the bottom (ElfPack boxed up its load).
func swap_load(packages: Array[Package]) -> void:
	for old in carried_packages():
		_own_layers.erase(old.get_instance_id())
		# Out of its group at once, so nothing else goes for it this frame.
		if old.is_in_group(&"packages"):
			old.remove_from_group(&"packages")
		_carry_point.remove_child(old)
		old.queue_free()
	_arms.clear()
	for package in packages:
		_pick_up(package)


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
	_use_pressed = _use_tapped or (use and not _use_held)
	_use_tapped = false
	_use_held = use
	if _grab_pressed:
		grab_presses += 1
	if _use_pressed:
		use_presses += 1


## What a Use press does. Empty-handed: whack a pest or thief in reach
## (ElfReach.whack_target), or only swing at it and pulse the ring while the
## recharge isn't full (ElfWhack); else, while a dial is up over a tree, time a hit by it
## (ElfChop.press); else what ElfReach.use_target picks: chop a tree (ElfChop.start), catch a firefly, start a harvest
## hold, throw in or haul the net (ElfGather), or start boxing up a pile
## or ringing the bell or honking the horn (ElfPack); else shake a pile that makes nothing; else swing at
## nothing. During whack_cooldown the whack, a first chop and the swing do nothing
## (catching, gathering and packing still work, unless there's a pest or thief in reach).
## Carrying anything: box up a pile, ring a bell that can be rung or honk a ready horn in front, else throw it straight ahead (ElfThrow.press),
## or if holding Use does something too (can_hold_use) leave it to ElfLob, which throws as the
## button comes up.
func _handle_use() -> void:
	# The button came up and went down again between two frames: that was the end of this.
	_lob.let_go()
	_pack.stop_load()
	if is_carrying():
		var work := _reach.use_target()
		if work:
			_pack.start(work)
		elif can_hold_use():
			_lob.press()
		else:
			_throw.press()
		return
	var hazard := _reach.whack_target()
	if hazard:
		# Never on to a tree, a bin or a table with an enemy in reach, even if this beats it.
		_chop.stop()
		if _whack_cooldown_left > 0.0:
			return
		# Worked out before the hit, which may move it.
		var hop := _hop_towards(hazard.global_position)
		if not _whack.is_ready():
			_lean(_way_to(hazard))
			_whack.pulse()
			Sfx.play(&"whack_early")
		elif not knock(hazard):
			_lean(_flat(-global_basis.z))
		_swing(hop)
		return
	if _chop.press():
		return
	var target := _reach.use_target()
	if target is ChoppableTree:
		_chop.start(target as ChoppableTree)
		# After the whack, which may have felled it.
		TreeSaw.send_to(target as ChoppableTree)
		return
	if target is Firefly:
		if (target as Firefly).catch_by(self):
			_lean(_way_to(target))
		return
	if target is Package or target is DayBell or target is CopterHorn:
		# Starts the work: the hold is counted in ElfPack.update.
		_pack.start(target)
		return
	if target:
		# Starts a harvest hold: timed by ElfGather.update.
		_gather.start(target)
		return
	var useless := _reach.useless_pile_in_reach()
	if useless:
		useless.shake()
		return
	if _whack_cooldown_left > 0.0:
		return
	Sfx.play(&"whack_miss")
	_lean(_flat(-global_basis.z))
	_swing(_hop_ahead())


## How far through the current mailbox hold (0 to 1), 0 when
## not holding (ElfHandOver.progress).
func hand_over_progress() -> float:
	return _hand_over.progress()


## True when the hold in reach is at a mailbox (ElfHandOver.is_at_mailbox).
func is_at_mailbox() -> bool:
	return _hand_over.is_at_mailbox()


## The customer of the mailbox hold in progress, or null when
## not holding (ElfHandOver.target).
func hand_over_target() -> Character:
	return _hand_over.target()


## The mailbox hold's progress ring (ElfHandOver.ring).
func get_hand_over_ring() -> ProgressRing:
	return _hand_over.ring()


## The waiting customer whose mailbox is in reach (ElfHandOver; tests call it).
func _mailbox_customer_in_reach(wrong: bool = false) -> Character:
	return _hand_over.mailbox_customer_in_reach(wrong)


## The waiting customer in hold reach the package isn't for (ElfHandOver;
## tests call it).
func _wrong_customer_in_reach() -> Character:
	return _hand_over.wrong_customer_in_reach()


## Hits [param target] (a Hazard: a Pest or a Thief) away from the elf (the way
## the elf faces if they're on the same spot), by_throw false, and leans into it
## (Hazard.take_hit). A thief goes over; a pest loses health, and when it's beaten
## its drop goes to this elf. True if the hit counted, which starts the recharge
## (ElfWhack.start); false, and the elf doesn't lean, if it's gone or isn't
## active. Used by a whack (_handle_use), which checks the recharge first.
func knock(target: Hazard) -> bool:
	if not is_instance_valid(target):
		return false
	var direction := _way_to(target)
	var counted := target.take_hit(direction, false, self)
	if counted:
		_whack.start()
		_lean(direction)
	return counted


## The way (flat, unit) from the elf to [param node], or the way it faces if
## they're on the same spot.
func _way_to(node: Node3D) -> Vector3:
	var direction := _flat(node.global_position - global_position)
	if direction.length_squared() < 0.0001:
		direction = _flat(-global_basis.z)
	return direction.normalized()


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


## Starts a swing: whack_cooldown, and a hop of [param hop] (world, flat, m)
## over WHACK_HOP_TIME (_hop_step). The caller leans.
func _swing(hop: Vector3) -> void:
	_whack_cooldown_left = whack_cooldown
	_hop_velocity = hop / WHACK_HOP_TIME
	_hop_left = WHACK_HOP_TIME


## The hop of a swing at nothing, or of a press at a tree: whack_hop the way the elf faces.
func _hop_ahead() -> Vector3:
	var forward := _flat(-global_basis.z).normalized()
	if forward == Vector3.ZERO:
		forward = Vector3.FORWARD
	return forward * whack_hop


## The hop of a whack on a hazard at [param point] (world): towards it, whack_step
## at most, stopping WHACK_STOP_SHORT from it. Zero if it's nearer than that.
func _hop_towards(point: Vector3) -> Vector3:
	var offset := _flat(point - global_position)
	return offset.normalized() * clampf(offset.length() - WHACK_STOP_SHORT, 0.0, whack_step)


## The hop's velocity for this frame (scaled down on its last, partial
## frame so it covers the whole hop exactly), counting it down; zero when not
## hopping.
func _hop_step(delta: float) -> Vector3:
	if _hop_left <= 0.0 or delta <= 0.0:
		return Vector3.ZERO
	var share := minf(_hop_left, delta) / delta
	_hop_left = maxf(_hop_left - delta, 0.0)
	return _hop_velocity * share


## Pushes the elf by [param offset] (world, flat, m) over [param time] seconds,
## through its normal movement (so walls stop it) and on top of its walking.
func push_back(offset: Vector3, time: float) -> void:
	_knockback_left = maxf(time, 0.001)
	_knockback_velocity = _flat(offset) / _knockback_left


## The push_back velocity for this frame, counting it down, as _hop_step does.
func _knockback_step(delta: float) -> Vector3:
	if _knockback_left <= 0.0 or delta <= 0.0:
		return Vector3.ZERO
	var share := minf(_knockback_left, delta) / delta
	_knockback_left = maxf(_knockback_left - delta, 0.0)
	return _knockback_velocity * share


## Stops gathering, chopping, packing and aiming: each needs a new press to go on.
func stop_work() -> void:
	_lob.stop()
	_chop.stop()
	_gather.stop()
	_pack.stop()


## Ends every hold and a hop, and outlines nothing (controls_off).
func _stop_acting() -> void:
	_hand_over.cancel()
	stop_work()
	_hop_left = 0.0
	_reach.clear_shown()


## Knocked out: drops its load [param drop_distance] (m) along
## [param direction], stops everything it was doing and touches nothing until
## stand_up(). ElfHearts shows the fall.
func go_down(direction: Vector3, drop_distance: float) -> void:
	knock_carried_loose(direction, drop_distance)
	_hand_over.cancel()
	# Empty-handed now, so this forgets the customer it was at.
	_hand_over.find_target()
	stop_work()
	_reach.clear_shown()
	_stop_moving()
	_whack_cooldown_left = 0.0
	_whack.clear()
	_wound.stop()
	if _lean_tween:
		_lean_tween.kill()
	_end_cheer()
	pose_visual(Quaternion.IDENTITY, 0.0)
	for i in _hands.size():
		_hands[i].position = _hands_rest[i]
	_standing_layer = collision_layer
	_standing_mask = collision_mask
	collision_layer = 0
	collision_mask = 0


## Back on its feet, wherever it is, after go_down(). If it's just been moved, give
## the physics a frame first: until then it would bump things at the old place.
func stand_up() -> void:
	# A Creek went on pushing it where it lay.
	_stop_moving()
	collision_layer = _standing_layer
	collision_mask = _standing_mask


## Turns the Visual by [param tip] (in the elf's space) from upright, and
## raises it by [param lift] (m).
func pose_visual(tip: Quaternion, lift: float) -> void:
	_visual.quaternion = tip * _visual_rest
	_visual.position = _visual_rest_at + Vector3.UP * lift


## Hops on the spot twice, glowing gold. Only its Visual does: it goes on with whatever it
## was doing, holding what it held. Nothing while it's knocked out.
func cheer() -> void:
	if _hearts.is_knocked_out():
		return
	_end_cheer()
	_cheer_look = StandardMaterial3D.new()
	_cheer_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cheer_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_with(_cheer_look)
	_cheer_tween = create_tween()
	_cheer_tween.tween_method(_pose_cheer, 0.0, 1.0, cheer_time)
	_cheer_tween.tween_callback(_end_cheer)


func _pose_cheer(share: float) -> void:
	_visual.position = _visual_rest_at + Vector3.UP * cheer_hop * absf(sin(share * TAU)) * (1.0 - share * 0.5)
	_cheer_look.albedo_color = Color(cheer_color, cheer_glow * (1.0 - share * share))


func _end_cheer() -> void:
	if _cheer_tween == null:
		return
	_cheer_tween.kill()
	_cheer_tween = null
	_visual.position = _visual_rest_at
	_glow_with(null)


## Draws [param look] over all of it but the ring on the ground, or nothing (null).
func _glow_with(look: Material) -> void:
	for node: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
		if node.name != &"Ring":
			node.material_overlay = look


func _stop_moving() -> void:
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	_hop_left = 0.0
	_knockback_left = 0.0


## Knocks everything out of the elf's arms (it's knocked out, or a stack is hit): any
## hold is cancelled and it's tossed along [param direction] (flat) so it lands
## loose about [param distance] (flat, in m) from the elf on flat ground, a stack fanned
## out, scatter_degrees between neighbours. It isn't a throw: package_thrown isn't
## emitted. Returns the one that was on top, or null when empty-handed.
func knock_carried_loose(direction: Vector3, distance: float) -> Package:
	if not is_carrying():
		return null
	var forward := _flat(direction).normalized()
	if forward == Vector3.ZERO:
		forward = _flat(-global_basis.z).normalized()
	_hand_over.cancel()
	var top := carried_package()
	var count := carried_packages().size()
	for i in count:
		var turn := deg_to_rad(scatter_degrees) * (i - (count - 1) * 0.5)
		var way := forward.rotated(Vector3.UP, turn)
		# Each from its own height in the stack.
		var origin := _carry_point.global_position
		origin.y = maxf(origin.y, carried_package().global_position.y)
		var offset := origin - global_position
		var ahead := _flat(offset).dot(way)
		var velocity := ThrowArc.launch_velocity(way, maxf(distance - ahead, 0.1), throw_angle,
				Vector3.ZERO, ThrowArc.default_gravity(), offset.y)
		var package := _let_go()
		package.landing_mask &= ~ElfThrow.MAILBOX_TARGETS_LAYER
		package.launch(origin, velocity)
		package.knocked_loose = true
	return top


## A hit that leaves it standing: a stack of two or more is knocked loose
## (knock_carried_loose). A single thing stays in its arms.
func scatter(direction: Vector3, distance: float) -> void:
	if carried_packages().size() > 1:
		knock_carried_loose(direction, distance)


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


## What Grab would put the carried thing in or on now, or null (ElfReach.put_target).
func put_target() -> Node3D:
	return _reach.put_target()


## What Use would act on now, or null (ElfReach.use_target).
func use_target() -> Node3D:
	return _reach.use_target()


## What Grab was for on the last frame (ElfReach.shown_grab_target), or null.
func shown_grab_target() -> Node3D:
	return _reach.shown_grab_target()


## What Use was for on the last frame (ElfReach.shown_use_target), or null.
func shown_use_target() -> Node3D:
	return _reach.shown_use_target()


## The counter box Grab would take, or null (ElfReach; tests call it).
func _counter_package_in_reach() -> Package:
	return _reach.counter_package_in_reach()


## Flat distance from the elf to [param node].
func _flat_distance(node: Node3D) -> float:
	return _flat(node.global_position - global_position).length()


## Takes [param package] into the elf's arms, on top of what's there: frozen, touching
## nothing and not ageing away (its own physics is paused until it's let go).
func _pick_up(package: Package) -> void:
	if package == null:
		return
	_arms = carried_packages()
	_arms.append(package)
	package.in_arms = true
	if package.is_item():
		# A beetle's drop only ages until someone picks it up.
		package.lifetime = 0.0
	if package.get_parent():
		package.get_parent().remove_child(package)
	package.linear_velocity = Vector3.ZERO
	package.angular_velocity = Vector3.ZERO
	_carry_point.add_child(package)
	package.freeze = true
	_own_layers[package.get_instance_id()] = Vector2i(package.collision_layer, package.collision_mask)
	package.collision_layer = 0
	package.collision_mask = 0
	package.set_physics_process(false)
	# It may have started shrinking away at the end of its lifetime.
	(package.get_node(^"Mesh") as Node3D).scale = Vector3.ONE
	_arrange_load()


## Lets go of [param package] (the top one, left out) into the world, ready to fly, and
## returns it.
func _let_go(package := carried_package()) -> Package:
	_arms.erase(package)
	_arms = carried_packages()
	package.in_arms = false
	package.reparent(get_parent())
	var layers: Vector2i = _own_layers[package.get_instance_id()]
	_own_layers.erase(package.get_instance_id())
	package.collision_layer = layers.x
	package.collision_mask = layers.y
	package.set_physics_process(true)
	_arrange_load()
	return package


## One frame of a stack's sway: stronger the faster the elf walks, and dying down as it
## stands.
func _sway_load(delta: float) -> void:
	if _arms.size() < 2:
		_sway = 0.0
		return
	var speed := _flat(velocity).length() / maxf(top_speed(), 0.001)
	_sway = move_toward(_sway, clampf(speed, 0.0, 1.0), delta * 4.0)
	_sway_phase = fmod(_sway_phase + TAU * stack_sway_rate * delta, TAU)
	_arrange_load()


## Puts what's in its arms in place at the CarryPoint, each on the one under it: in one pile,
## or in two with more than max_pile_height, the first on the left, the next on the right and
## so on, with the middle of both at the hands.
func _arrange_load() -> void:
	var stack := carried_packages()
	if stack.is_empty():
		return
	if stack.size() <= max_pile_height:
		_load_reach = stack[0].held_bounds().size.x * 0.5
		_arrange_pile(stack, 0.0, stack.size())
		return
	var piles: Array[Array] = [[], []]
	var widths := [0.0, 0.0]
	for i in stack.size():
		piles[i % 2].append(stack[i])
		widths[i % 2] = maxf(widths[i % 2], stack[i].held_bounds().size.x)
	_load_reach = (widths[0] + widths[1] + pile_gap) * 0.5
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_arrange_pile(piles[i], side * (_load_reach - widths[i] * 0.5), piles[0].size())


## Puts [param pile] in place, bottom first, [param aside] (m) to the right of the CarryPoint,
## as low as a pile of [param rows] is held.
func _arrange_pile(pile: Array, aside: float, rows: int) -> void:
	var lean := deg_to_rad(stack_sway_degrees) * _sway * sin(_sway_phase)
	# The top middle of the one under, and which way is up there.
	var at := Vector3(aside, -stack_dip * (rows - 1), 0.0)
	var up := Basis.IDENTITY
	for i in pile.size():
		var package := pile[i] as Package
		var bounds := package.held_bounds()
		if i == 0:
			package.transform = Transform3D(Basis.IDENTITY, at)
			at.y += bounds.end.y
		else:
			var side := 1.0 if i % 2 == 1 else -1.0
			up = up * Basis(Vector3.BACK, lean)
			package.transform = Transform3D(up * Basis(Vector3.UP, deg_to_rad(stack_crooked_degrees) * side),
					at - up.y * bounds.position.y + up.x * stack_crooked_shift * side)
			at += up.y * bounds.size.y
		if package.is_sealed():
			# Further out, so its back is where an item's would be, clear of the face.
			package.position.z -= (package.box_size().z - Package.ITEM_SIZE.z) * 0.5
		if package.is_big():
			# Lower too, so its top sits where a small box's does.
			package.position.y = -package.box_size().y * (1.0 - 1.0 / package.big_box_scale) * 0.5


## Moves the hands towards the sides of what it carries, or back to rest.
func _move_hands(delta: float) -> void:
	for i in _hands.size():
		var to := _hands_rest[i]
		if is_carrying():
			to = hands_carrying
			to.x = signf(_hands_rest[i].x) * (_load_reach + hands_carrying.x)
		_hands[i].position = _hands[i].position.move_toward(to, hand_speed * delta)


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The controller's left stick, raw (up is negative y).
func _read_stick() -> Vector2:
	return Vector2(Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_Y))


func _apply_color() -> void:
	ToyPart.tint(_visual, color)

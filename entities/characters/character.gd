@tool
class_name Character
extends CharacterBody3D
## A placeholder townsperson (a mushroom folk) who walks a short beat.
##
## Its beat (set_beat) starts where it stands; it paces back and forth along
## it, pausing at each end, or stands still (routine).
##
## A package hit knocks it into a ragdoll (CharacterRagdoll). Once the
## ragdoll settles it pops back up where it landed, turns to where the
## package came from, shouts and shakes a fist, then goes to grab its cap and
## walks back to its beat.
##
## A customer (is_customer) waves both fists over its head until it gets its
## package. While it waits, the CustomerIcons overlay shows a speech bubble
## above its head (head_top()) with a picture of its wanted_item, or of a
## package when it takes any (see shows_wanted_icon()); the post office's
## order tickets list it too. Customers wear no cap (customer_wears_cap off).
## Hitting a waiting
## customer delivers it: unlike anyone else they aren't knocked back. They
## stand their ground, catch the package with a squash, turn to the thrower
## as a Hollow Post balloon (Balloon) pops
## straight out of the box. From then on packages pass through
## them. After a short strain on tiptoe the balloon shoots them off, legs
## dangling (as a ragdoll), towards the Old Clock. Their cap falls off and
## stays behind; the rest is removed once they're high up.
##
## A customer comes out of its home (come_out): its body is at its spot at once,
## and only its visual hops there from the door. The bubble waits until it lands.
##
## While it waits it nags (CustomerNag, made in game only): it jumps with its arms
## flung up and calls out, more often the longer it waits. Not while it's coming
## out, shaking its head or knocked down, and never again once it's served.
##
## A customer who has waited long enough goes back inside, without a word. For its
## last seconds its visual shuffles towards the door and glances back at it
## (show_leaving), while its body stays put. Then the visual hops in and it's freed
## (go_in). From the hop on, nothing can hit or serve it.
##
## Offered a package that isn't for it, a waiting customer drops its hands and
## shakes its head (shake_head).
##
## A package landing close to a waiting customer is claimed (claim): they
## walk over and pick it up, and then the balloon takes them too.
##
## Sits on the "characters" physics layer (5) so thrown packages can hit it,
## along with a taller invisible bonk zone so lobs can't fly over its head.

## Emitted when a package hits this character (standing or down).
signal bonked(package: Package, point: Vector3, velocity: Vector3)
## Emitted when a waiting customer catches its package.
signal caught(package: Package, point: Vector3)

enum Routine {
	STAND,        ## Stays put.
	PACE_ALONG,   ## Walks back and forth along its beat.
}
## Hat shapes. Customers wear the mushroom cap so they read at a glance.
enum HatStyle {
	AUTO,      ## Mushroom for customers; one of the others for bystanders.
	MUSHROOM,  ## The round spotted cap.
	GNOME,     ## Tall and pointy, tipped back.
	BERET,     ## Flat and wide, worn at an angle.
	TOP_HAT,   ## Brim and a tall crown.
	ACORN,     ## A squat dome with a stem.
}
## Body shapes.
enum Build {
	AUTO,    ## Normal for customers; any of them for bystanders.
	NORMAL,
	TALL,    ## Taller and thinner.
	ROUND,   ## Shorter and rounder.
}
## What a customer looks like (CustomerLook).
enum Look {
	AUTO,     ## One of the others, by its node's name.
	SPROUTS,  ## Little mushrooms growing out of its head.
	HAIR,     ## Tall and thin, with lank hair.
	BOWLER,   ## Short and wide, in a hat that's too small.
}
## Body capsule [radius, height] for each Build.
const BUILD_SIZES := {
	Build.NORMAL: [0.3, 0.85],
	Build.TALL: [0.25, 1.15],
	Build.ROUND: [0.37, 0.8],
}

enum State {
	WALKING,     ## Pacing its beat.
	DOWN,        ## Ragdolled.
	GETTING_UP,  ## Popping back upright.
	ANGRY,       ## Shouting and shaking a fist.
	INFLATING,   ## A balloon is popping out of its package.
	LIFTING,     ## Carried off by the balloon (a ragdoll), then removed.
	COLLECTING,  ## Walking over to pick up a package that landed nearby.
	FETCHING,    ## Hurrying to its cap.
	RETURNING,   ## Walking back to its beat.
}

## Things a character shouts after being bonked.
const SHOUTS: Array[String] = ["Hey!", "Oi!", "Rude!", "My cap!", "Hmph!", "Really?!"]
## Things a customer shouts when the shift ends without its package.
const MISSED: Array[String] = ["Where's my parcel?!", "Unbelievable!", "I'm complaining!", "Typical.", "Still waiting..."]
const ANGRY_COLOR := Color(1.0, 0.97, 0.9)
## Where a carried package's back is, in the Visual's space (hugged to the chest,
## low enough to see the face over it).
const CARRY_AT := Vector3(0.0, 0.87, -0.32)

const CHARACTER_LAYER := 1 << 4  # physics layer 5, named "characters"

@export_group("Customer")
## Waiting for a package: waves for it, with a bubble overhead showing what
## it wants (CustomerIcons).
@export var is_customer := false:
	set(value):
		is_customer = value
		_update_wanted()
		_update_hat()
		_update_cap()
## Waves per second while waiting for a package.
@export_range(0.0, 10.0, 0.1) var wave_rate := 2.2
## How far the waving fists swing side to side, in metres.
@export_range(0.0, 1.0, 0.01) var wave_swing := 0.14
## How hard the catch squashes the customer (share of its height).
@export_range(0.0, 0.6, 0.01) var catch_squash := 0.3
## The balloon that pops out of a delivered package.
@export var balloon_scene: PackedScene
## Seconds spent on tiptoe once the balloon is full, before it shoots off.
@export_range(0.0, 3.0, 0.05) var lift_delay := 0.5
## Seconds after lift-off before the customer, package and balloon are
## removed (they're high up and far off by then).
@export_range(1.0, 30.0, 0.5) var lift_time := 4.5
## Shows the bubble (a package picture) over a waiting customer who wants any
## package (no wanted_item). The CustomerSpawner turns it off; a customer with
## a wanted_item shows that item's picture either way (shows_wanted_icon()).
@export var show_wanted_icon := true
## Height of the top of a bystander's head above the feet, in m, for a normal
## build: the top of the Body capsule (Visual/Body at 1.0 m, 0.85 m tall, so
## 1.425) and a hair over (head_top()). Taller and shorter builds shift it, and
## a customer's look has its own.
@export_range(0.0, 5.0, 0.01) var head_top_height := 1.45

## The item this customer ordered (set by the CustomerSpawner), or null for
## one who takes any package. With one, the bubble overhead shows the item's
## picture instead of a package's, even with show_wanted_icon off. The post
## office's order tickets list it too.
var wanted_item: DeliveryItem
## The copter part this customer gives for their package (set by the CustomerSpawner,
## on the day's part customer only), or null.
var offer: CopterPart

## A waiting customer catches a package thrown at them. Off (the greybox
## board), it drops at their feet instead and they pick it up (Package and
## Deliveries handle that); only a hand-over puts it in their arms.
@export var catches_throws := true
## Keeps the cap on when the balloon lifts them away, instead of popping it
## off to stay behind on the ground.
@export var balloon_keeps_hat := false
## Seconds a "not for me" head shake takes (shake_head), how many times it goes
## side to side, and how far it turns each way, in degrees.
@export_range(0.05, 5.0, 0.05) var head_shake_time := 0.8
@export_range(1.0, 10.0, 0.5) var head_shakes := 2.5
@export_range(0.0, 90.0, 1.0) var head_shake_degrees := 38.0

@export_group("Coming out")
## Seconds the visual takes to hop from the door to the body's spot (come_out).
@export_range(0.05, 5.0, 0.05) var come_out_time := 0.7
## Height of each of the two hops, in metres.
@export_range(0.0, 3.0, 0.05) var come_out_hop := 0.5
## Its size at the door, as a share of full size.
@export_range(0.05, 1.0, 0.05) var come_out_scale := 0.3
## Seconds it takes to grow to full size.
@export_range(0.0, 5.0, 0.05) var come_out_grow_time := 0.2
## How much the landing squashes it (share of its height), and for how long (s).
@export_range(0.0, 0.6, 0.01) var come_out_squash := 0.2
@export_range(0.0, 2.0, 0.01) var come_out_squash_time := 0.18

@export_group("Going back inside")
## How far the visual shuffles towards the door before it goes in, in metres (never
## past the door), and how far it rocks from side to side doing it, in degrees.
@export_range(0.0, 3.0, 0.05) var leaving_shuffle := 0.6
@export_range(0.0, 30.0, 0.5) var leaving_sway_degrees := 4.0
## Rocks per second.
@export_range(0.0, 10.0, 0.1) var leaving_sway_rate := 1.2
## Seconds the whole shuffle takes at its fastest: when it's put back because there's
## more time after all, or has to catch up.
@export_range(0.05, 5.0, 0.05) var leaving_ease_time := 0.8
## It glances at the door once every this many seconds, for glance_time.
@export_range(0.1, 20.0, 0.1) var glance_every := 2.5
@export_range(0.1, 5.0, 0.05) var glance_time := 0.9
## How far round it looks, as a share of the way to face the door.
@export_range(0.0, 1.0, 0.05) var glance_share := 0.7

@export_group("Look")
## A customer's looks. The CustomerSpawner hands them out in turn. Shown in game
## only.
@export var look := Look.AUTO
## Hat shape. AUTO gives customers the mushroom cap and each bystander one of
## the others, picked by node name (the same every run). Shown in game only.
@export var hat_style := HatStyle.AUTO
## Body shape for bystanders. AUTO picks one by node name. Customers have their
## look's own shape. Shown in game only.
@export var build := Build.AUTO
## Cap colour for customers. The CustomerSpawner sets it to their home's
## roof colour (Home.address_color(), their ticket's colour on the order
## board) as it puts them out; the classic red is the default.
@export var customer_cap_color := Color(0.85, 0.25, 0.25):
	set(value):
		customer_cap_color = value
		_update_cap()
## Whether customers wear a cap. Off: their cap is hidden, so the bubble
## over them stands out (bystanders always wear theirs).
@export var customer_wears_cap := false:
	set(value):
		customer_wears_cap = value
		_update_hat()
## Cap colours for everyone else. Each bystander gets one, picked from its
## node name, so it stays the same every run and in the editor.
@export var bystander_cap_colors: Array[Color] = [
	Color(0.55, 0.4, 0.8),   # violet
	Color(0.3, 0.55, 0.85),  # blue
	Color(0.95, 0.6, 0.2),   # orange
	Color(0.3, 0.7, 0.6),    # teal
	Color(0.95, 0.8, 0.3),   # yellow
	Color(0.9, 0.5, 0.7),    # pink
]:
	set(value):
		bystander_cap_colors = value
		_update_cap()

@export_group("Walking")
@export var routine := Routine.PACE_ALONG
## Length of the beat, in metres.
@export_range(0.0, 30.0, 0.25) var walk_range := 4.0
@export_range(0.0, 10.0, 0.1) var walk_speed := 1.4
## Seconds spent standing at each end of the beat.
@export_range(0.0, 10.0, 0.1) var pause_time := 1.2
## How quickly it turns to face where it's walking (higher is snappier).
@export_range(0.5, 30.0, 0.5) var turn_rate := 8.0
## Height of each little hop while walking.
@export_range(0.0, 0.5, 0.01) var bob_height := 0.08
## Hops per second while walking.
@export_range(0.0, 10.0, 0.1) var bob_rate := 4.0

@export_group("Ragdoll")
## Speed a hit sends the character flying, in m/s.
@export_range(0.0, 30.0, 0.1) var knock_speed := 5.0
## Upward speed a hit adds, in m/s.
@export_range(0.0, 20.0, 0.1) var knock_lift := 3.5
## How fast a hit spins the character head over heels, in radians per second.
@export_range(0.0, 40.0, 0.5) var knock_spin := 9.0
## How much faster the cap flies than the body.
@export_range(0.0, 3.0, 0.05) var hat_fling := 1.3
## Extra upward speed for the cap, in m/s.
@export_range(0.0, 20.0, 0.1) var hat_pop := 2.5
## Share of the knock a character already down gets from another hit.
@export_range(0.0, 2.0, 0.05) var rebonk_share := 0.7
## Shortest time spent down, in seconds.
@export_range(0.0, 10.0, 0.1) var min_down_time := 0.5
## Longest time spent down, even if the ragdoll is still rolling.
@export_range(0.5, 20.0, 0.1) var max_down_time := 1.6
## The ragdoll counts as settled below this speed (m/s) ...
@export_range(0.0, 5.0, 0.05) var settle_speed := 0.9
## ... and this spin (radians per second).
@export_range(0.0, 10.0, 0.1) var settle_spin := 3.0

@export_group("Getting up")
## Seconds to pop back upright.
@export_range(0.05, 3.0, 0.05) var get_up_time := 0.22
## Seconds spent shouting and shaking a fist.
@export_range(0.0, 5.0, 0.05) var angry_time := 1.0
## Fist shakes per second.
@export_range(0.0, 20.0, 0.5) var fist_shake_rate := 7.0
## How much faster than walking it hurries to its cap.
@export_range(0.5, 5.0, 0.05) var fetch_speed_scale := 1.8
## Caps further away than this (or not reached in fetch_timeout) just pop
## back on its head.
@export_range(1.0, 50.0, 0.5) var fetch_max_distance := 15.0
@export_range(1.0, 30.0, 0.5) var fetch_timeout := 8.0
## Size of the shout text.
@export_range(8, 512) var shout_font_size := 64

@export_group("Bonk zone")
## Height of the invisible zone thrown packages hit, from the feet up. Taller
## than the body so a lob can't sail over someone's head.
@export_range(0.5, 10.0, 0.1) var bonk_zone_height := 3.5
## Radius of that zone. A little wider than the body makes hits forgiving.
@export_range(0.1, 3.0, 0.05) var bonk_zone_radius := 0.6

## Where the beat starts and ends, in world space (see set_beat).
var beat_start := Vector3.ZERO
var beat_end := Vector3.ZERO
var state := State.WALKING
## True once this customer has been given its package.
var has_package := false
## True once this customer has stopped waiting without its package: it gave up
## (give_up) or went back inside (go_in).
var gave_up := false
## How much of its wait this customer has left, from 1 down to 0 (set by the
## CustomerSpawner every physics frame). 1 when it never leaves.
var stay_share := 1.0

var _heading_to_end := true
var _pause_left := 0.0
var _bob_phase := 0.0
var _down_time := 0.0
## Horizontal direction of the last hit.
var _hit_direction := Vector3.FORWARD
var _ragdoll: CharacterRagdoll
## Seconds spent in the current state.
var _state_time := 0.0
var _wave_phase := randf() * TAU
## The package being carried on foot, and where it lived before.
var _carried: Package
var _carried_parent: Node
## The balloon tied to its package, once deployed.
var balloon: Balloon
## A package that landed nearby, to be picked up.
var _claimed: Package
## The tall zone packages hit (see bonk_zone_height). Follows the body's
## collision layer, so it's off whenever the body is (down, served...).
var _bonk_zone: Area3D
## Seconds left of a head shake (see shake_head), 0 when it isn't.
var _head_shake_left := 0.0
## Where the visual is coming out from (world space), and the seconds since it
## started: below 0 when it isn't (see come_out).
var _come_out_from := Vector3.ZERO
var _come_out_elapsed := -1.0
## The door it's about to go back in through (world space), how far through its last
## seconds it is (show_leaving), how much of that the visual shows now, and the seconds
## since the visual left the body.
var _leaving_door := Vector3.ZERO
var _leaving_target := 0.0
var _leaving_shown := 0.0
var _leaving_time := 0.0
## Seconds since it started hopping in (below 0: it isn't), the visual's pose then,
## and the door's place, all in the body's space (see go_in).
var _go_in_elapsed := -1.0
var _go_in_from := Vector3.ZERO
var _go_in_turn := Quaternion.IDENTITY
var _go_in_size := Vector3.ONE
var _go_in_to := Vector3.ZERO
## Makes a waiting customer jump and call out. Null for a bystander, and in the editor.
var nag: CustomerNag

@onready var _visual: Node3D = $Visual
@onready var _fist: Node3D = $Visual/Fist
@onready var _fist_rest: Vector3 = _fist.position
@onready var _fist_left: Node3D = $Visual/FistL
@onready var _fist_left_rest: Vector3 = _fist_left.position
@onready var _cap: MeshInstance3D = $Visual/Cap
## The cap's own mushroom mesh, kept for switching back to it.
var _mushroom_mesh: Mesh
## How much higher than head_top_height the top of the head is for this
## character's build (set by _apply_build), in m.
var _head_top_shift := 0.0
## What a customer is dressed in. Null for a bystander, and in the editor.
var _customer_look: CustomerLook


## The character a collider belongs to: the character itself, or one of its
## ragdoll bodies. Null for anything else.
static func from_collider(collider: Object) -> Character:
	if collider is Character:
		return collider
	if collider is Node and (collider as Node).has_meta("character"):
		return (collider as Node).get_meta("character") as Character
	return null


func _ready() -> void:
	collision_layer = CHARACTER_LAYER
	collision_mask = 1
	if not Engine.is_editor_hint():
		add_to_group(&"characters")
		_make_bonk_zone()
	if beat_start == Vector3.ZERO and beat_end == Vector3.ZERO:
		set_beat(global_transform, Vector3.ZERO)
	_pause_left = randf() * pause_time
	if is_customer and not Engine.is_editor_hint():
		_dress_customer()
		nag = CustomerNag.new()
		nag.name = "CustomerNag"
		add_child(nag)
	else:
		_apply_build()
	_update_wanted()
	_update_hat()
	_update_cap()


## Adds the tall invisible zone thrown packages hit, on the same layer as
## the body. Packages and the aim marker trace areas too, so a lob passing
## over the head still counts; Character.from_collider maps it back here.
func _make_bonk_zone() -> void:
	_bonk_zone = Area3D.new()
	_bonk_zone.name = "BonkZone"
	_bonk_zone.collision_layer = collision_layer
	_bonk_zone.collision_mask = 0
	_bonk_zone.monitoring = false
	_bonk_zone.set_meta("character", self)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.height = bonk_zone_height
	cylinder.radius = bonk_zone_radius
	shape.shape = cylinder
	shape.position = Vector3.UP * bonk_zone_height * 0.5
	_bonk_zone.add_child(shape)
	add_child(_bonk_zone)


## True for a customer still waiting for its package.
func wants_package() -> bool:
	return is_customer and not has_package and not gave_up


## The shift ended before its package came: stops waving and complains.
func give_up() -> void:
	if not wants_package():
		return
	gave_up = true
	_update_wanted()
	_shout(MISSED.pick_random())


## Offered a package that isn't for them: while waiting, they drop their hands and
## shake their head for head_shake_time. Nothing if they already are.
func shake_head() -> void:
	if wants_package() and not is_shaking_head():
		_head_shake_left = head_shake_time


## True while shaking its head (see shake_head).
func is_shaking_head() -> bool:
	return _head_shake_left > 0.0 and wants_package()


## How far a head shake has turned it now, in radians, left or right: less and less,
## and 0 when it isn't shaking.
func head_shake_turn() -> float:
	if not is_shaking_head():
		return 0.0
	var left := _head_shake_left / head_shake_time
	return deg_to_rad(head_shake_degrees) * sin((1.0 - left) * TAU * head_shakes) * sqrt(left)


## Comes out of a door at [param from] (world position): the visual starts there,
## small, and hops to the body over come_out_time. The body doesn't move, so
## packages can be handed over or thrown to it meanwhile. Being knocked down or
## served cuts it short. Only from standing or walking, and not in the editor.
func come_out(from: Vector3) -> void:
	if Engine.is_editor_hint() or not is_node_ready() or state != State.WALKING:
		return
	_come_out_from = from
	_come_out_elapsed = 0.0
	# At the door from the first picture, not only from the next physics frame.
	_visual.transform = Transform3D.IDENTITY
	_pose_come_out()


## True while the visual is on its way from the door (see come_out).
func is_coming_out() -> bool:
	return _come_out_elapsed >= 0.0 and _come_out_elapsed < come_out_time


## Whether go_in() would work now: waiting for a package, on its feet (at its spot, or
## walking back to it: something can be in the way there), and not still coming out.
func can_go_in() -> bool:
	return wants_package() and state in [State.WALKING, State.RETURNING] and not is_coming_out()


## Its time is nearly up: the visual shuffles towards the door at [param door] (world
## position) and glances back at it, further the higher [param share] (0 to 1) is. The
## body stays. Call it every frame; a lower share brings the visual back gently. It
## shows only while it stands waiting.
func show_leaving(share: float, door: Vector3) -> void:
	_leaving_target = clampf(share, 0.0, 1.0)
	_leaving_door = door


## Stops waiting and goes back in through the door at [param door] (world position),
## saying nothing: the visual hops there from where it is over come_out_time, turning
## to the door and shrinking at the end, and then it's freed. False, and nothing
## happens, unless can_go_in().
func go_in(door: Vector3) -> bool:
	if not can_go_in():
		return false
	# Before the cancels below put the visual back on the body.
	_go_in_from = _visual.position
	_go_in_turn = _visual.basis.get_rotation_quaternion()
	_go_in_size = _visual.basis.get_scale()
	_go_in_to = to_local(door)
	gave_up = true
	_update_wanted()
	_cancel_come_out()
	_cancel_nag()
	_cancel_leaving()
	# Nothing hits it any more.
	velocity = Vector3.ZERO
	collision_layer = 0
	if _bonk_zone:
		_bonk_zone.collision_layer = 0
	_go_in_elapsed = 0.0
	_pose_go_in()
	return true


## True while the visual is on its way in through the door (see go_in).
func is_going_in() -> bool:
	return _go_in_elapsed >= 0.0


## Moves the visual on along its way in. Through the door it's freed, which frees its
## home for the next customer.
func _update_go_in(delta: float) -> void:
	_go_in_elapsed += delta
	_pose_go_in()
	if _go_in_elapsed >= come_out_time:
		queue_free()


## come_out backwards: two hops from where the visual was to the door, shrinking as it
## gets there. It turns to the door in the first hop.
func _pose_go_in() -> void:
	var share := clampf(_go_in_elapsed / come_out_time, 0.0, 1.0)
	var early := clampf(share * 2.0, 0.0, 1.0)
	var at := _go_in_from.lerp(_go_in_to, share)
	at.y += absf(sin(share * TAU)) * come_out_hop
	var turn := _go_in_turn.slerp(Quaternion(Vector3.UP, _turn_to(_go_in_to - _go_in_from)), smoothstep(0.0, 1.0, early))
	var left := clampf((come_out_time - _go_in_elapsed) / maxf(come_out_grow_time, 0.001), 0.0, 1.0)
	var size := _go_in_size.lerp(Vector3.ONE, early) * lerpf(come_out_scale, 1.0, left)
	_visual.transform = Transform3D(Basis(turn) * Basis.from_scale(size), at)


## How far the visual turns to face along [param way] (the body's space), in radians.
## Straight behind is always the same way round.
static func _turn_to(way: Vector3) -> float:
	if Vector2(way.x, way.z).length_squared() < 0.000001:
		return 0.0
	return wrapf(atan2(-way.x, -way.z), -PI + 0.5, PI + 0.5)


## Sets the beat from a starting transform and the direction it walks (world
## space), and puts the character there.
func set_beat(start: Transform3D, direction: Vector3) -> void:
	beat_start = start.origin
	var step := direction.normalized() * walk_range if routine != Routine.STAND else Vector3.ZERO
	beat_end = beat_start + step
	global_transform = start
	_heading_to_end = true


## Called by a package that hit this character or one of its ragdoll bodies.
## Returns true if it knocked them down, false if they were already down, or on their
## way back inside (which nothing stops).
func bonk(package: Package, point: Vector3, hit_velocity: Vector3, collider: Object = null) -> bool:
	if is_going_in():
		return false
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	_hit_direction = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	var velocity_change := _hit_direction * knock_speed + Vector3.UP * knock_lift
	var knocked_down := state != State.DOWN
	Sfx.play(&"whack")
	if knocked_down:
		_knock_down(velocity_change)
	else:
		_ragdoll.shove(collider, velocity_change * rebonk_share)
		_down_time = 0.0
	bonked.emit(package, point, hit_velocity)
	return knocked_down


## Called by a package hitting this customer while it waits for one: it
## catches it standing (no knock-back), hugs it and says thanks.
func catch(package: Package, point: Vector3, hit_velocity: Vector3) -> void:
	has_package = true
	_update_wanted()
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	_hit_direction = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	# Face the thrower.
	rotation.y = atan2(_hit_direction.x, _hit_direction.z)
	velocity = Vector3.ZERO
	# Served: packages pass through from now on.
	collision_layer = 0
	_carry(package)
	_deploy_balloon()
	_update_inflating()
	caught.emit(package, point)


## A package landed close enough: this waiting customer takes it as theirs
## and walks over to pick it up.
func claim(package: Package) -> void:
	has_package = true
	_update_wanted()
	_claimed = package
	package.hold()
	if state == State.WALKING or state == State.RETURNING:
		_set_state(State.COLLECTING)


## Their mailbox caught a package: this waiting customer takes
## [param package] (a fresh one, as the caught one shrinks into the mailbox)
## into their arms on the doorstep, cheers and floats off on the balloon.
func serve_by_mailbox(package: Package) -> void:
	if not wants_package():
		return
	has_package = true
	_update_wanted()
	velocity = Vector3.ZERO
	# Served: packages pass through from now on.
	collision_layer = 0
	if is_instance_valid(package) and package.get_parent() == null:
		get_parent().add_child(package)
	_carry(package)
	_deploy_balloon()
	if state == State.INFLATING:
		_update_inflating()


func _knock_down(velocity_change: Vector3) -> void:
	_set_state(State.DOWN)
	_down_time = 0.0
	# A carried package goes back into the world, to be clung to while down.
	var carried := _carried if is_instance_valid(_carried) else null
	if carried:
		carried.reparent(_carried_parent if is_instance_valid(_carried_parent) else get_parent(), true)
	_carried = null
	velocity = Vector3.ZERO
	_rest_fists()
	_visual.transform = Transform3D.IDENTITY
	# Hand the body over to the ragdoll; packages hit the ragdoll from now on.
	collision_layer = 0
	if _ragdoll == null:
		_ragdoll = CharacterRagdoll.new(self)
		add_child(_ragdoll)
	# Head over heels: spin around the axis across the flight.
	var flight := Vector3(velocity_change.x, 0.0, velocity_change.z).normalized()
	var spin := Vector3.UP.cross(flight).normalized() * knock_spin
	spin += Vector3.UP * randf_range(-3.0, 3.0)
	var hat_velocity := velocity_change * hat_fling + Vector3.UP * hat_pop
	var hat_spin := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 12.0
	_ragdoll.knock_down(_visual, velocity_change, spin, hat_velocity, hat_spin)
	if carried:
		carried.hold()
		_ragdoll.hold(carried)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _bonk_zone:
		_bonk_zone.collision_layer = collision_layer
	if is_going_in():
		_update_go_in(delta)
		return
	_state_time += delta
	if state == State.COLLECTING:
		_update_collecting(delta)
		return
	match state:
		State.DOWN:
			_update_down(delta)
		State.WALKING:
			_update_walking(delta)
		State.GETTING_UP:
			_update_getting_up()
		State.ANGRY:
			_update_angry()
		State.INFLATING:
			_update_inflating()
		State.LIFTING:
			_update_lifting()
		State.FETCHING:
			_update_fetching(delta)
		State.RETURNING:
			_update_returning(delta)


func _set_state(new_state: State) -> void:
	_cancel_come_out()
	_cancel_nag()
	_cancel_leaving()
	state = new_state
	_state_time = 0.0


func _update_down(delta: float) -> void:
	_down_time += delta
	var settled := _ragdoll.is_settled(settle_speed, settle_spin)
	if (_down_time >= min_down_time and settled) or _down_time >= max_down_time:
		_get_up()


## Stands back up where the ragdoll's torso ended up.
func _get_up() -> void:
	var landed_at := _ragdoll.torso.global_position
	var query := PhysicsRayQueryParameters3D.create(landed_at + Vector3.UP * 2.0, landed_at + Vector3.DOWN * 4.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var ground: Vector3 = hit.position if hit else Vector3(landed_at.x, global_position.y, landed_at.z)
	var held := _ragdoll.let_go() as Package
	_ragdoll.stand_up()
	if held:
		_carry(held)
	global_position = ground
	# Face back the way the package came from.
	rotation.y = atan2(_hit_direction.x, _hit_direction.z)
	collision_layer = CHARACTER_LAYER
	_set_state(State.GETTING_UP)
	_update_getting_up()


## Pops from lying down to upright, overshoots a little and wobbles.
func _update_getting_up() -> void:
	var t := _state_time / get_up_time
	var tilt := 0.0
	if t < 1.0:
		tilt = lerpf(85.0, -12.0, 1.0 - pow(1.0 - t, 3.0))
	else:
		var after := _state_time - get_up_time
		tilt = -12.0 * exp(-6.0 * after) * cos(18.0 * after)
	# Tip around the character's own left-right axis (lying on its back).
	_visual.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)), Vector3.ZERO)
	if t >= 1.0 and absf(tilt) < 1.0:
		_visual.transform = Transform3D.IDENTITY
		_shout(SHOUTS.pick_random())
		_set_state(State.ANGRY)


## Shakes a fist and hops on the spot.
func _update_angry() -> void:
	_fist.visible = true
	var shake := sin(_state_time * TAU * fist_shake_rate)
	var up := _customer_look.hand_up() if _customer_look else _fist_rest
	_fist.position = up + Vector3(0.0, shake * 0.12, 0.0)
	var hop := absf(sin(_state_time * TAU * fist_shake_rate * 0.5)) * 0.06
	_visual.transform = Transform3D(Basis.IDENTITY, Vector3.UP * hop)
	if _state_time >= angry_time:
		_rest_fists()
		_visual.transform = Transform3D.IDENTITY
		_set_state(State.FETCHING)


## Pops a balloon out of the package it's holding.
func _deploy_balloon() -> void:
	var package := carried_package()
	if balloon_scene == null or package == null:
		_set_state(State.RETURNING)
		return
	balloon = balloon_scene.instantiate() as Balloon
	get_parent().add_child(balloon)
	balloon.inflate(package)
	_set_state(State.INFLATING)


## Squashes from the catch, then up on tiptoe staring at the balloon,
## trembling harder as it strains to go.
func _update_inflating() -> void:
	var squash := catch_squash * exp(-9.0 * _state_time) * cos(22.0 * _state_time)
	var strain := clampf((_state_time - balloon.inflate_time) / maxf(lift_delay, 0.01), 0.0, 1.0) if is_instance_valid(balloon) else 0.0
	var stretch := 1.0 - squash + 0.07 * minf(_state_time * 4.0, 1.0) + sin(_state_time * 40.0) * (0.015 + 0.04 * strain)
	_visual.transform = Transform3D(Basis.from_scale(Vector3(1.0 / sqrt(stretch), stretch, 1.0 / sqrt(stretch))), Vector3.ZERO)
	if is_instance_valid(balloon) and _state_time >= balloon.inflate_time + lift_delay:
		_lift_off()


## The balloon takes off with the customer hanging from the package.
func _lift_off() -> void:
	var package := carried_package()
	_visual.transform = Transform3D.IDENTITY
	if package == null:
		_set_state(State.RETURNING)
		return
	# The package becomes a free body again, tied to the balloon above and
	# hugged by the ragdoll below.
	package.reparent(_carried_parent if is_instance_valid(_carried_parent) else get_parent(), true)
	_carried = null
	package.hold()
	package.collision_mask = 0
	_rest_fists()
	if _ragdoll == null:
		_ragdoll = CharacterRagdoll.new(self)
		add_child(_ragdoll)
	# Yanked up behind the balloon; the cap pops off to stay behind.
	var load_velocity := Vector3.UP * balloon.launch_speed * balloon.launch_load_share
	var hat_velocity := Vector3(randf_range(-1.5, 1.5), 4.0, randf_range(-1.5, 1.5))
	var hat_spin := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 10.0
	_ragdoll.knock_down(_visual, load_velocity, Vector3.ZERO, hat_velocity, hat_spin, balloon_keeps_hat)
	_ragdoll.hold(package)
	# Nothing to bonk on the way up (it still rests on the ground until lifted).
	_ragdoll.set_body_collision(0, 1)
	balloon.lift_off(package.mass + _ragdoll.body_mass())
	_set_state(State.LIFTING)


## Rides the balloon up and away, then cleans up (leaving the cap behind).
func _update_lifting() -> void:
	if _state_time < lift_time:
		return
	if _ragdoll and _ragdoll.hat:
		_ragdoll.hat.reparent(get_parent(), true)
		_ragdoll.hat = null
	var held: RigidBody3D = _ragdoll.let_go() if _ragdoll else null
	if is_instance_valid(held):
		held.queue_free()
	if is_instance_valid(balloon):
		balloon.queue_free()
	queue_free()


## Takes the package into its arms on foot.
func _carry(package: Package) -> void:
	if not is_instance_valid(package):
		return
	# The package goes on the visual, so that has to be on the body.
	_cancel_come_out()
	_cancel_nag()
	_cancel_leaving()
	_carried = package
	_carried_parent = package.get_parent()
	package.carry()
	package.reparent(_visual, false)
	package.transform = Transform3D(Basis.IDENTITY, carry_offset(package))
	_rest_fists()


## Where the middle of [param package] goes to be hugged, in the Visual's space.
static func carry_offset(package: Package) -> Vector3:
	return CARRY_AT + Vector3.FORWARD * package.box_size().z * 0.5


## How far a hand holding [param package] is from its middle, to the right.
static func hug_reach(package: Package) -> Vector3:
	return Vector3.RIGHT * (package.box_size().x * 0.5 + 0.05)


## The package this character is carrying on foot, or null.
func carried_package() -> Package:
	return _carried if is_instance_valid(_carried) else null


## Hurries to the cap and puts it back on.
func _update_fetching(delta: float) -> void:
	if not _ragdoll.has_loose_hat():
		_set_state(State.COLLECTING if _claimed else State.RETURNING)
		return
	var hat := _ragdoll.hat.global_position
	var to_hat := Vector3(hat.x - global_position.x, 0.0, hat.z - global_position.z)
	var too_far := to_hat.length() > fetch_max_distance or hat.y < global_position.y - 5.0
	if to_hat.length() < 0.6 or too_far or _state_time > fetch_timeout:
		_ragdoll.pick_up_hat()
		_set_state(State.COLLECTING if _claimed else State.RETURNING)
		_move(delta, Vector3.ZERO)
		return
	var direction := to_hat.normalized()
	_face(direction, delta)
	_move(delta, direction * walk_speed * fetch_speed_scale)


## Walks over to the claimed package and picks it up.
func _update_collecting(delta: float) -> void:
	if not is_instance_valid(_claimed):
		_claimed = null
		_set_state(State.RETURNING)
		return
	var at := _claimed.global_position
	var to_package := Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	if to_package.length() < 0.7 or _state_time > fetch_timeout:
		var package := _claimed
		_claimed = null
		_carry(package)
		# Served all the same: straight off on the balloon.
		collision_layer = 0
		velocity = Vector3.ZERO
		_deploy_balloon()
		return
	var direction := to_package.normalized()
	_face(direction, delta)
	_move(delta, direction * walk_speed * fetch_speed_scale)


## Walks back to the nearest point of its beat, then carries on pacing.
func _update_returning(delta: float) -> void:
	var target := _nearest_on_beat(global_position)
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if to_target.length() < walk_speed * delta + 0.05:
		_pause_left = pause_time
		_set_state(State.WALKING)
		_move(delta, Vector3.ZERO)
		return
	var direction := to_target.normalized()
	_face(direction, delta)
	_move(delta, direction * walk_speed)


func _nearest_on_beat(point: Vector3) -> Vector3:
	var span := beat_end - beat_start
	if span.length_squared() < 0.0001:
		return beat_start
	var t := clampf((point - beat_start).dot(span) / span.length_squared(), 0.0, 1.0)
	return beat_start + span * t


## Floats a rising line of text over the character's head.
func _shout(text: String) -> void:
	FloatingText.spawn(self, text, global_position + Vector3.UP * 2.2, ANGRY_COLOR, shout_font_size)


func _update_walking(delta: float) -> void:
	var move := Vector3.ZERO
	if _pause_left > 0.0:
		_pause_left -= delta
	elif routine != Routine.STAND:
		move = _walk_step(delta)
	_move(delta, move)
	if is_shaking_head():
		_update_head_shake(delta)
	elif wants_package():
		_wave(delta)
	_update_come_out(delta)
	_update_nag(delta)
	_update_leaving(delta)


## Hands down, turns the visual side to side on top of what _animate just set,
## less and less.
func _update_head_shake(delta: float) -> void:
	_head_shake_left = maxf(_head_shake_left - delta, 0.0)
	_rest_fists()
	_visual.basis = _visual.basis * Basis(Vector3.UP, head_shake_turn())


## Moves the visual on along its way out of the door, on top of what _animate
## just set.
func _update_come_out(delta: float) -> void:
	if _come_out_elapsed < 0.0:
		return
	_come_out_elapsed += delta
	if _come_out_elapsed >= come_out_time + come_out_squash_time:
		_come_out_elapsed = -1.0
		return
	_pose_come_out()


## Two hops from the door to the body, growing, then a squash where it lands.
func _pose_come_out() -> void:
	if is_coming_out():
		var share := _come_out_elapsed / come_out_time
		# Worked out every time: the body can turn on the way.
		var offset := to_local(_come_out_from) * (1.0 - share)
		offset.y += absf(sin(share * TAU)) * come_out_hop
		var grown := clampf(_come_out_elapsed / maxf(come_out_grow_time, 0.001), 0.0, 1.0)
		_offset_visual(offset, Vector3.ONE * lerpf(come_out_scale, 1.0, grown))
		return
	var landed := (_come_out_elapsed - come_out_time) / maxf(come_out_squash_time, 0.001)
	var stretch := 1.0 - come_out_squash * sin(clampf(landed, 0.0, 1.0) * PI)
	var widen := 1.0 / sqrt(stretch)
	_offset_visual(Vector3.ZERO, Vector3(widen, stretch, widen))


## Puts the visual straight back on the body if it was coming out.
func _cancel_come_out() -> void:
	if _come_out_elapsed < 0.0:
		return
	_come_out_elapsed = -1.0
	_visual.transform = Transform3D.IDENTITY


## Counts down to the next nag and adds its jump to the pose _animate and _wave
## just set. The wait stands still while it's coming out or shaking its head.
func _update_nag(delta: float) -> void:
	if nag == null:
		return
	if not wants_package():
		nag.cancel()
		return
	nag.advance(delta, is_shaking_head() or _come_out_elapsed >= 0.0)
	if not nag.is_jumping():
		return
	_offset_visual(nag.offset(), nag.size())
	var fling := nag.arms_up()
	_fist.position += fling
	_fist_left.position += fling * Vector3(-1, 1, 1)


## Puts the visual straight back on the body if it was jumping.
func _cancel_nag() -> void:
	if nag == null or not nag.is_jumping():
		return
	nag.cancel()
	_visual.transform = Transform3D.IDENTITY


## Eases the shuffle towards what show_leaving() asked for (back to nothing once it
## has stopped waiting), and adds it to the pose the others just set. Not until it has
## landed when it's coming out.
func _update_leaving(delta: float) -> void:
	var target := _leaving_target if wants_package() and _come_out_elapsed < 0.0 else 0.0
	_leaving_shown = move_toward(_leaving_shown, target, delta / leaving_ease_time)
	if _leaving_shown <= 0.0:
		_leaving_time = 0.0
		return
	_leaving_time += delta
	# Worked out every time: the body can turn.
	var way := to_local(_leaving_door) * Vector3(1, 0, 1)
	_offset_visual(way.limit_length(leaving_shuffle) * _leaving_shown, Vector3.ONE)
	# The turns come in quickly, but from nothing, so they never jump.
	var strength := minf(_leaving_shown * 5.0, 1.0)
	var sway := sin(_leaving_time * TAU * leaving_sway_rate) * deg_to_rad(leaving_sway_degrees)
	_visual.basis = Basis(Vector3.UP, _turn_to(way) * glance_share * _glance() * strength) \
			* Basis(Vector3.FORWARD, sway * strength) * _visual.basis


## How much of a glance at the door it's giving now, 0 to 1. Each comes at the end of
## its glance_every seconds.
func _glance() -> float:
	var since := fmod(_leaving_time, glance_every) - maxf(glance_every - glance_time, 0.0)
	var edge := glance_time * 0.25
	return smoothstep(0.0, 1.0, clampf(minf(since, glance_time - since) / edge, 0.0, 1.0))


## Puts the visual straight back on the body if it was shuffling to the door.
func _cancel_leaving() -> void:
	if _leaving_shown <= 0.0:
		return
	_leaving_shown = 0.0
	_leaving_time = 0.0
	_visual.transform = Transform3D.IDENTITY


## Moves the visual by [param offset] (the body's space) and scales it by
## [param size], on top of the pose it has. _animate clears it every physics
## frame, so several can add up.
func _offset_visual(offset: Vector3, size: Vector3) -> void:
	_visual.position += offset
	_visual.basis = _visual.basis * Basis.from_scale(size)


## Both hands up beside the head, swinging side to side.
func _wave(delta: float) -> void:
	_wave_phase = fmod(_wave_phase + TAU * wave_rate * delta, TAU)
	var swing := sin(_wave_phase) * wave_swing
	var pump := absf(cos(_wave_phase)) * 0.08
	_fist.visible = true
	_fist_left.visible = true
	var up := _customer_look.hand_up() if _customer_look else Vector3(0.66, 1.95, -0.05)
	_fist.position = up + Vector3(swing, pump, 0.0)
	_fist_left.position = Vector3(-up.x + swing, up.y + pump, up.z)


## Puts both fists back at the character's sides, or wraps them round the
## package it's carrying. A bystander's are hidden at its sides.
func _rest_fists() -> void:
	var package := carried_package()
	if package:
		_fist.visible = true
		_fist_left.visible = true
		_fist.position = carry_offset(package) + hug_reach(package)
		_fist_left.position = carry_offset(package) - hug_reach(package)
		return
	_fist.visible = _customer_look != null
	_fist.position = _fist_rest
	_fist_left.visible = _customer_look != null
	_fist_left.position = _fist_left_rest


## The colour this character's cap should be.
func cap_color() -> Color:
	if is_customer or bystander_cap_colors.is_empty():
		return customer_cap_color
	return bystander_cap_colors[absi(hash(String(name))) % bystander_cap_colors.size()]


## Whether this character's cap shows: always for bystanders, and for
## customers only with customer_wears_cap.
func wears_cap() -> bool:
	return not is_customer or customer_wears_cap


## The hat shape this character wears (AUTO resolved).
func resolved_hat() -> HatStyle:
	if hat_style != HatStyle.AUTO:
		return hat_style
	if is_customer:
		return HatStyle.MUSHROOM
	var choices := [HatStyle.GNOME, HatStyle.BERET, HatStyle.TOP_HAT, HatStyle.ACORN]
	return choices[absi(hash(String(name) + ":hat")) % choices.size()]


## Which customer look this is (AUTO resolved).
func resolved_look() -> Look:
	if look != Look.AUTO:
		return look
	var choices := [Look.SPROUTS, Look.HAIR, Look.BOWLER]
	return choices[absi(hash(String(name) + ":look")) % choices.size()]


## The body shape this character has (AUTO resolved).
func resolved_build() -> Build:
	if build != Build.AUTO:
		return build
	if is_customer:
		return Build.NORMAL
	var choices := [Build.NORMAL, Build.TALL, Build.ROUND]
	return choices[absi(hash(String(name) + ":build")) % choices.size()]


## Paints the cap (its own copy of the material, which the ragdoll's hat
## keeps when it flies off). Only in game: in the editor the copy would be
## saved into whatever scene the character is placed in.
func _update_cap() -> void:
	if Engine.is_editor_hint() or not is_node_ready() or _cap == null:
		return
	var material := _cap.material_override as StandardMaterial3D
	if material == null:
		# From the scene's own mushroom cap (other hats have no material).
		var source := _mushroom_mesh if _mushroom_mesh else _cap.mesh
		material = source.surface_get_material(0).duplicate() as StandardMaterial3D
		_cap.material_override = material
	material.albedo_color = cap_color()


## Swaps the cap's mesh for the hat shape (the node stays, so the ragdoll
## knocks any hat off the same way). Game only, like the colour.
func _update_hat() -> void:
	if Engine.is_editor_hint() or not is_node_ready() or _cap == null:
		return
	if _mushroom_mesh == null:
		_mushroom_mesh = _cap.mesh
	_cap.visible = wears_cap()
	if _customer_look:
		_customer_look.show_headgear(not wears_cap())
	var style := resolved_hat()
	_cap.mesh = _mushroom_mesh if style == HatStyle.MUSHROOM else CharacterLook.hat_mesh(style)
	for spot: Node in _cap.get_children():
		if spot.name.begins_with("Spot"):
			spot.visible = style == HatStyle.MUSHROOM


## Puts a customer's look on, once, at the start.
func _dress_customer() -> void:
	_customer_look = CustomerLook.dress(_visual, resolved_look())
	_fist_rest = _customer_look.hand_at_rest()
	_fist_left_rest = _fist_rest * Vector3(-1, 1, 1)
	# Low enough on the head to stay put.
	_cap.position.y = _customer_look.crown() - 0.25


## Resizes a bystander's body for its Build, keeping the feet where they are, and moves
## the face, fists, cap and head_top() to match. Once, at the start, and in
## game only.
func _apply_build() -> void:
	if Engine.is_editor_hint():
		return
	var size: Array = BUILD_SIZES[resolved_build()]
	var radius: float = size[0]
	var height: float = size[1]
	var body := _visual.get_node("Body") as MeshInstance3D
	var capsule := body.mesh as CapsuleMesh
	if capsule == null or (is_equal_approx(capsule.radius, radius) and is_equal_approx(capsule.height, height)):
		return
	var bottom := body.position.y - capsule.height * 0.5
	var top_shift := height - capsule.height
	var widen := radius - capsule.radius
	capsule = capsule.duplicate() as CapsuleMesh
	capsule.radius = radius
	capsule.height = height
	body.mesh = capsule
	body.position.y = bottom + height * 0.5
	for part: String in ["EyeL", "EyeR", "Grin", "Cap", "Fist", "FistL"]:
		var node := _visual.get_node_or_null(part) as Node3D
		if node == null:
			continue
		node.position.y += top_shift
		if part != "Cap":
			# Face on the surface, fists just outside it.
			node.position.z -= widen if part != "Fist" and part != "FistL" else 0.0
			if part == "Fist" or part == "FistL":
				node.position.x += widen * signf(node.position.x)
	_fist_rest = _fist.position
	_fist_left_rest = _fist_left.position
	_head_top_shift = top_shift


## Puts the fists down once it stops waiting for a package.
func _update_wanted() -> void:
	if not is_node_ready():
		return
	if not wants_package():
		_rest_fists()


## True while this customer waits and shows a bubble overhead saying what it
## wants (the CustomerIcons overlay): its wanted_item's picture, or a
## package's when it has none and show_wanted_icon is on. Not until it has landed
## when it's coming out (come_out).
func shows_wanted_icon() -> bool:
	return wants_package() and not is_coming_out() and (show_wanted_icon or wanted_item != null)


## The top of the head, with what's on it, in world space: where the bubble
## overhead is anchored. It goes along with the visual when it jumps or shuffles.
func head_top() -> Vector3:
	var top := _customer_look.top() if _customer_look else head_top_height + _head_top_shift
	return to_global(_visual.position + Vector3.UP * top)


## Walks at [param move] (horizontal velocity), with gravity, and animates.
func _move(delta: float, move: Vector3) -> void:
	velocity.x = move.x
	velocity.z = move.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= ThrowArc.default_gravity() * delta
	move_and_slide()
	_animate(delta, move)


## Velocity towards the current end of the beat; turns around at the end.
func _walk_step(delta: float) -> Vector3:
	var target := beat_end if _heading_to_end else beat_start
	var to_target := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var distance := to_target.length()
	if distance < walk_speed * delta + 0.05:
		_heading_to_end = not _heading_to_end
		_pause_left = pause_time
		return Vector3.ZERO
	var direction := to_target / distance
	_face(direction, delta)
	return direction * walk_speed


func _face(direction: Vector3, delta: float) -> void:
	var target_yaw := atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


func _animate(delta: float, move: Vector3) -> void:
	var walking := move.length_squared() > 0.01
	if walking:
		_bob_phase = fmod(_bob_phase + TAU * bob_rate * delta, TAU)
	else:
		_bob_phase = move_toward(_bob_phase, 0.0 if _bob_phase < PI else TAU, TAU * bob_rate * delta)
	var hop := absf(sin(_bob_phase)) * bob_height
	var sway := sin(_bob_phase) * deg_to_rad(6.0) if walking else 0.0
	_visual.transform = Transform3D(Basis(Vector3.FORWARD, sway), Vector3.UP * hop)

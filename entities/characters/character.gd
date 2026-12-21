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
## A customer (is_customer) waves both fists over its head with a package
## icon bobbing above it until it gets its package (the wanted_item's model
## instead, when it ordered one; the post office's order board lists it too).
## The icon has a white outline (wanted_outline_color) so it reads clearly.
## Customers wear no cap (customer_wears_cap off), so the icon stands out.
## Hitting a waiting
## customer delivers it: unlike anyone else they aren't knocked back. They
## stand their ground, catch the package with a squash, turn to the thrower
## and shout about their new job as a Hollow Post balloon (Balloon) pops
## straight out of the box. From then on packages pass through
## them. After a short strain on tiptoe the balloon shoots them off, legs
## dangling (as a ragdoll), towards the Old Clock. Their cap falls off and
## stays behind; the rest is removed once they're high up.
##
## While an elf holds to hand it a package, a waiting customer greets
## (greet, called each frame of the hold): it stops, turns to the elf and
## bobs happily, until stop_greeting.
##
## A package landing close to a waiting customer is claimed (claim): they
## walk over, grumble and pick it up, and then the balloon takes them too.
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
## Things a customer shouts after catching its package.
## Things a customer grumbles picking its package up off the ground.
const GRUMBLES: Array[String] = ["On the ground?!", "Hmph. Thanks.", "Bit rough.", "Could've handed it to me..."]
## Things a customer shouts as its balloon carries it off.
const REASSIGNED: Array[String] = ["I've been reassigned!", "A new job!", "Promoted!", "Off to work!"]
## Things a customer shouts when the shift ends without its package.
const MISSED: Array[String] = ["Where's my parcel?!", "Unbelievable!", "I'm complaining!", "Typical.", "Still waiting..."]
const ANGRY_COLOR := Color(1.0, 0.97, 0.9)
const GRUMBLE_COLOR := Color(0.75, 0.88, 1.0)
const REASSIGNED_COLOR := Color(0.72, 1.0, 0.62)
## Where a carried package sits, in the Visual's space (hugged to the chest).
const CARRY_OFFSET := Vector3(0.0, 1.05, -0.47)

const CHARACTER_LAYER := 1 << 4  # physics layer 5, named "characters"
## How far below the icon's rest point (the Wanted node) the top of the head
## is, in m: the icon is placed from there (_animate_wanted).
const HEAD_BELOW_ICON := 0.75
## The wanted icon's outline: an inverted hull (see wanted_outline.gdshader).
const OUTLINE_SHADER := preload("res://entities/characters/wanted_outline.gdshader")

@export_group("Customer")
## Waiting for a package: waves for it and shows a package icon overhead.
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
## Spin of the package icon, in turns per second.
@export_range(0.0, 3.0, 0.05) var wanted_spin := 0.0
## Shows the package icon over a waiting customer who wants any package (no
## wanted_item). The CustomerSpawner turns it off; a customer with a
## wanted_item shows that item's icon either way.
@export var show_wanted_icon := true:
	set(value):
		show_wanted_icon = value
		_update_wanted()
## How much larger than the item itself the wanted icon shows its model.
@export_range(0.5, 10.0, 0.05) var wanted_item_scale := 3.0
## How far below the icon's middle the wanted item stands, in m. Item models
## stand on their origin, so this lowers the model into the icon's spot (about
## where the package box is centred).
@export_range(0.0, 2.0, 0.05) var wanted_item_drop := 0.45
## How far the icon's middle stands from the top of the head, in m, straight
## up on screen (see _animate_wanted), so it shows above the head instead of
## over it.
@export_range(0.0, 3.0, 0.05) var wanted_screen_lift := 1.1
## Size of the whole icon (the box or the item's model, and its outline).
@export_range(0.1, 3.0, 0.05) var wanted_icon_scale := 0.8
## The icon blinks: once every this many seconds it hides for
## wanted_blink_off seconds. 0: it never blinks.
@export_range(0.0, 10.0, 0.05) var wanted_blink_period := 1.2
## How long the icon stays hidden in each blink, in seconds.
@export_range(0.0, 5.0, 0.05) var wanted_blink_off := 0.3
## Colour of the outline round the icon (the box or the item's model).
@export var wanted_outline_color := Color(1.0, 1.0, 1.0):
	set(value):
		wanted_outline_color = value
		_outline_material = null
		_update_wanted_outline()
## Width of the icon's outline, in m in each mesh's own space (before the
## icon's scale: the box is shown 1.7x and an item wanted_item_scale times).
@export_range(0.0, 0.5, 0.005) var wanted_outline_width := 0.02:
	set(value):
		wanted_outline_width = value
		_outline_material = null
		_update_wanted_outline()

## The item this customer ordered (set by the CustomerSpawner), or null for
## one who takes any package. With one, the icon overhead is a copy of the
## item's model instead of the package, and it shows while they wait even
## with show_wanted_icon off. The post office's order board lists it too.
var wanted_item: DeliveryItem:
	set(value):
		wanted_item = value
		_update_wanted()

## A waiting customer catches a package thrown at them. Off (the greybox
## board), it drops at their feet instead and they pick it up (Package and
## Deliveries handle that); only a hand-over puts it in their arms.
@export var catches_throws := true
## Keeps the cap on when the balloon lifts them away, instead of popping it
## off to stay behind on the ground.
@export var balloon_keeps_hat := false
## How much a greeting customer bobs (squash-and-stretch, share of height)
## while an elf holds to hand them a package.
@export_range(0.0, 0.5, 0.01) var greet_bob := 0.08
## Greeting bobs per second.
@export_range(0.0, 10.0, 0.1) var greet_rate := 3.0

@export_group("Look")
## Hat shape. AUTO gives customers the mushroom cap and each bystander one of
## the others, picked by node name (the same every run). Shown in game only.
@export var hat_style := HatStyle.AUTO
## Body shape. AUTO keeps customers normal and picks one for each bystander by
## node name. Shown in game only.
@export var build := Build.AUTO
## Cap colour for customers. The CustomerSpawner sets it to their home's
## roof colour (Home.address_color(), their ticket's colour on the order
## board) as it puts them out; the classic red is the default.
@export var customer_cap_color := Color(0.85, 0.25, 0.25):
	set(value):
		customer_cap_color = value
		_update_cap()
## Whether customers wear a cap. Off: their cap is hidden, so the item
## icon over them stands out (bystanders always wear theirs).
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
## True once this customer has stopped waiting (the shift ended first).
var gave_up := false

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
## True once it has shouted about its new job.
var _announced := false
## A package that landed nearby, to be picked up.
var _claimed: Package
## The tall zone packages hit (see bonk_zone_height). Follows the body's
## collision layer, so it's off whenever the body is (down, served...).
var _bonk_zone: Area3D
## True while greeting an elf (see greet), and where that elf stands.
var _greeting := false
var _greet_toward := Vector3.ZERO
var _greet_phase := 0.0

@onready var _visual: Node3D = $Visual
@onready var _fist: Node3D = $Visual/Fist
@onready var _fist_rest: Vector3 = _fist.position
@onready var _fist_left: Node3D = $Visual/FistL
@onready var _fist_left_rest: Vector3 = _fist_left.position
@onready var _cap: MeshInstance3D = $Visual/Cap
## The cap's own mushroom mesh, kept for switching back to it.
var _mushroom_mesh: Mesh
@onready var _wanted: Node3D = $Wanted
@onready var _wanted_rest: Vector3 = _wanted.position
## The icon's spin round the view's up (wanted_spin), in radians.
var _wanted_turn := 0.0
## This character's icon outline material (wanted_outline_material()).
var _outline_material: ShaderMaterial
## Outline materials by colour and width, shared between characters.
static var _outline_materials := {}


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
	_update_wanted()
	_apply_build()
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


## An elf is holding to hand this customer a package: while waiting, it
## stops, turns to face [param toward] (world position) and bobs happily.
## Call each frame of the hold; stop_greeting ends it. Nothing in the editor.
func greet(toward: Vector3) -> void:
	if Engine.is_editor_hint():
		return
	_greeting = true
	_greet_toward = toward


## Ends a greeting: the bob stops and the visual settles back next frame.
func stop_greeting() -> void:
	_greeting = false
	_greet_phase = 0.0


## True while greeting an elf (see greet).
func is_greeting() -> bool:
	return _greeting


## Sets the beat from a starting transform and the direction it walks (world
## space), and puts the character there.
func set_beat(start: Transform3D, direction: Vector3) -> void:
	beat_start = start.origin
	var step := direction.normalized() * walk_range if routine != Routine.STAND else Vector3.ZERO
	beat_end = beat_start + step
	global_transform = start
	_heading_to_end = true


## Called by a package that hit this character or one of its ragdoll bodies.
## Returns true if it knocked them down, false if they were already down.
func bonk(package: Package, point: Vector3, hit_velocity: Vector3, collider: Object = null) -> bool:
	var flat := Vector3(hit_velocity.x, 0.0, hit_velocity.z)
	_hit_direction = flat.normalized() if flat.length_squared() > 0.0001 else -global_basis.z
	var velocity_change := _hit_direction * knock_speed + Vector3.UP * knock_lift
	var knocked_down := state != State.DOWN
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
	_announced = true
	_shout(REASSIGNED.pick_random(), REASSIGNED_COLOR)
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
	_announced = true
	_shout(REASSIGNED.pick_random(), REASSIGNED_COLOR)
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
	_state_time += delta
	if state == State.COLLECTING:
		_update_collecting(delta)
		_animate_wanted(delta)
		return
	_animate_wanted(delta)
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
	_fist.position = _fist_rest + Vector3(0.0, shake * 0.12, 0.0)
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
	# Shout about the new job as the balloon starts, if not already said.
	if not _announced:
		_announced = true
		_shout(REASSIGNED.pick_random(), REASSIGNED_COLOR)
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
	_carried = package
	_carried_parent = package.get_parent()
	package.carry()
	package.reparent(_visual, false)
	package.transform = Transform3D(Basis.IDENTITY, CARRY_OFFSET)
	_rest_fists()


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


## Walks over to the claimed package and picks it up grumbling.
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
		_shout(GRUMBLES.pick_random(), GRUMBLE_COLOR)
		# Served all the same: straight off on the balloon, the grumble is
		# all they say.
		collision_layer = 0
		velocity = Vector3.ZERO
		_announced = true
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


## Shouts [param text] angrily (a random bonk shout when empty), without
## changing what it's doing: a waiting customer keeps waiting.
func shout_angrily(text: String = "") -> void:
	_shout(text if not text.is_empty() else SHOUTS.pick_random())


## Floats a rising line of text over the character's head.
func _shout(text: String, color: Color = ANGRY_COLOR) -> void:
	FloatingText.spawn(self, text, global_position + Vector3.UP * 2.2, color, shout_font_size)


func _update_walking(delta: float) -> void:
	var move := Vector3.ZERO
	var greeting := _greeting and wants_package()
	if greeting:
		# Stands still for the hand-over, turned to the elf.
		var to_elf := Vector3(_greet_toward.x - global_position.x, 0.0, _greet_toward.z - global_position.z)
		if to_elf.length_squared() > 0.0001:
			_face(to_elf.normalized(), delta)
	elif _pause_left > 0.0:
		_pause_left -= delta
	elif routine != Routine.STAND:
		move = _walk_step(delta)
	_move(delta, move)
	if wants_package():
		_wave(delta)
	if greeting:
		_bob_greeting(delta)


## Squashes and stretches the visual on top of what _animate just set.
func _bob_greeting(delta: float) -> void:
	_greet_phase = fmod(_greet_phase + TAU * greet_rate * delta, TAU)
	var stretch := 1.0 + greet_bob * sin(_greet_phase)
	var squash := 1.0 / sqrt(stretch)
	_visual.basis = _visual.basis * Basis.from_scale(Vector3(squash, stretch, squash))


## Both fists up over the head, swinging side to side.
func _wave(delta: float) -> void:
	_wave_phase = fmod(_wave_phase + TAU * wave_rate * delta, TAU)
	var swing := sin(_wave_phase) * wave_swing
	var pump := absf(cos(_wave_phase)) * 0.08
	_fist.visible = true
	_fist_left.visible = true
	# Out past the cap's brim, up above it.
	_fist.position = Vector3(0.66 + swing, 1.95 + pump, -0.05)
	_fist_left.position = Vector3(-0.66 + swing, 1.95 + pump, -0.05)


## Hides both fists and puts them back at the character's sides, or wraps
## them round the package it's carrying.
func _rest_fists() -> void:
	if carried_package():
		_fist.visible = true
		_fist_left.visible = true
		_fist.position = CARRY_OFFSET + Vector3(0.25, 0.02, 0.06)
		_fist_left.position = CARRY_OFFSET + Vector3(-0.25, 0.02, 0.06)
		return
	_fist.visible = false
	_fist.position = _fist_rest
	_fist_left.visible = false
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
	var style := resolved_hat()
	_cap.mesh = _mushroom_mesh if style == HatStyle.MUSHROOM else CharacterLook.hat_mesh(style)
	for spot: Node in _cap.get_children():
		if spot.name.begins_with("Spot"):
			spot.visible = style == HatStyle.MUSHROOM


## Resizes the body for its Build, keeping the feet where they are, and moves
## the face, fists, cap and package icon to match. Once, at the start, and in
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
	_wanted.position.y += top_shift
	_wanted_rest = _wanted.position


## Shows the package icon only while waiting for a package.
func _update_wanted() -> void:
	if not is_node_ready():
		return
	_wanted.visible = wants_package() and (show_wanted_icon or wanted_item != null)
	_update_wanted_model()
	if not wants_package():
		_rest_fists()


## The icon shows the package box, or one copy of the wanted item's model in
## its place (scaled by wanted_item_scale, standing wanted_item_drop below
## the icon's middle). Every mesh in it gets the outline (_update_wanted_outline).
func _update_wanted_model() -> void:
	var box := _wanted.get_node_or_null("Box") as Node3D
	if box:
		box.visible = wanted_item == null
	var model := wanted_item.model if wanted_item else null
	var kept := false
	for child in _wanted.get_children():
		if child == box:
			continue
		if model and not kept and child.scene_file_path == model.resource_path:
			kept = true
			continue
		_wanted.remove_child(child)
		child.queue_free()
	if model and not kept:
		var copy := model.instantiate() as Node3D
		copy.name = "Item"
		copy.scale = Vector3.ONE * wanted_item_scale
		# Models stand on their origin: lower it into the icon's spot.
		copy.position = Vector3.DOWN * wanted_item_drop
		_wanted.add_child(copy)
	_update_wanted_outline()


## Puts the outline (a shared OUTLINE_SHADER material for wanted_outline_color
## and wanted_outline_width) on every mesh under the icon as its
## material_overlay: the box and its strings, and each mesh of the item copy
## (over any overlay the model had: it's only the icon's copy).
func _update_wanted_outline() -> void:
	# Not in the editor, so the scene isn't saved with the overlay in it.
	if not is_node_ready() or Engine.is_editor_hint():
		return
	var outline := wanted_outline_material()
	for node in _wanted.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = outline


## The outline material for this character's wanted_outline_color and
## wanted_outline_width, shared by every character with the same two.
func wanted_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var key := "%s/%f" % [wanted_outline_color.to_html(), wanted_outline_width]
		_outline_material = _outline_materials.get(key) as ShaderMaterial
		if _outline_material == null:
			_outline_material = ShaderMaterial.new()
			_outline_material.shader = OUTLINE_SHADER
			_outline_material.set_shader_parameter(&"outline_color", wanted_outline_color)
			_outline_material.set_shader_parameter(&"width", wanted_outline_width)
			_outline_materials[key] = _outline_material
	return _outline_material


## Places, turns, bobs and blinks the icon. It faces the camera (turned to the
## active Camera3D's basis, at wanted_icon_scale, spinning wanted_spin turns
## a second round the view's up), and stands wanted_screen_lift straight up
## on screen from the top of the head (HEAD_BELOW_ICON under its rest
## point), so it's centred above the head whatever the perspective: going up
## in the world instead would lean it outward towards the screen's sides. It bobs along the screen's up too. With no
## camera it stands at its rest point, upright. Blinking hides its meshes
## (their render layers, so their visible flag stays as it is) for
## wanted_blink_off each wanted_blink_period.
func _animate_wanted(delta: float) -> void:
	if not _wanted.visible:
		return
	_wanted_turn = fmod(_wanted_turn + TAU * wanted_spin * delta, TAU)
	var bob := sin(_state_time * 3.0 + _wave_phase) * 0.08
	var anchor := to_global(_wanted_rest + Vector3.DOWN * HEAD_BELOW_ICON)
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_wanted.position = _wanted_rest + Vector3.UP * bob
		_wanted.basis = Basis(Vector3.UP, _wanted_turn).scaled(Vector3.ONE * wanted_icon_scale)
	else:
		var view := camera.global_basis.orthonormalized()
		var up := screen_up_at(camera, anchor)
		_wanted.global_transform = Transform3D(
				(view * Basis(Vector3.UP, _wanted_turn)).scaled(Vector3.ONE * wanted_icon_scale),
				anchor + up * (wanted_screen_lift + bob))
	_blink_wanted()


## The world direction that points straight up on screen at [param point]
## for [param camera] (its up, bent by the perspective), unit length.
static func screen_up_at(camera: Camera3D, point: Vector3) -> Vector3:
	var view := camera.global_basis.orthonormalized()
	if camera.projection != Camera3D.PROJECTION_PERSPECTIVE or not camera.is_inside_tree():
		return view.y
	var depth := -(camera.global_transform.affine_inverse() * point).z
	if depth <= 0.01:
		return view.y
	var screen := camera.unproject_position(point)
	var above := camera.project_position(screen + Vector2.UP * 10.0, depth)
	var up := above - camera.project_position(screen, depth)
	return up.normalized() if up.length_squared() > 0.0 else view.y


## Whether the icon is in the shown part of its blink.
func wanted_blink_shown() -> bool:
	if wanted_blink_period <= 0.0 or wanted_blink_off <= 0.0:
		return true
	return fmod(_state_time + _wave_phase, wanted_blink_period) < wanted_blink_period - wanted_blink_off


func _blink_wanted() -> void:
	var layers := 1 if wanted_blink_shown() else 0
	for node in _wanted.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = layers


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

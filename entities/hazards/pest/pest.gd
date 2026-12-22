class_name Pest
extends Hazard
## A pest: a dark beetle that patrols the streets of the greybox board and goes
## after the elves it sees (see docs/project/specs/combat.md). It leaves
## everything on the ground alone, unless eats_boxes is on.
##
## start() pops it out of the trees at the edge nearest its route's first
## point; it walks to its route's nearest point and patrols the route at
## patrol_speed, point to point in order and round again (two points: back and
## forth). start() with on_route skips the entrance: it's already standing on
## a point of its route, patrolling (the pests out when the day starts). At
## each point it stands still for patrol_pause, facing the way it walked in (or
## pause_facing), then walks on to the next.
##
## It only sees in front: within spot_range (flat) and inside sight_cone_degrees
## (full width) round the way it faces (a target right under it counts). There
## it picks a target: any elf that isn't knocked out, carrying or not (one that
## can't be hurt just now still counts), or, with eats_boxes, a loose package
## (see loose_packages()), which scores bait_bonus closer than it really is. The
## lowest score wins; a target inside a safe zone (SafeZones) never counts. On
## spotting one (ALERTED) it stands still and turns to face it for alert_time,
## then chases at chase_speed, still picking the best target in its cone each
## frame (a better one takes over without a new alert). It loses track when the
## target goes beyond lose_range, into a safe zone, or stops being a target (the
## elf knocked out, the box picked up), alerted, chasing or winding up; the cone
## doesn't matter for that. With a leash_range, an elf further than that from its
## post (the middle of its route, or where it started without one) is never a
## target either, so one that crosses it is let go in the same way. Then it walks
## back to the nearest point of its route, pauses there, and patrols on from
## there. Whenever it "picks a target again" below, it goes back to looking as it
## patrols, so a new target is alerted on too.
##
## Its cues: a "!" (Alert) shows over its head only while ALERTED, and a faint
## flat wedge (SightWedge, built in code from spot_range and sight_cone_degrees,
## rebuilt when they change) shows its cone on the ground only while it's
## looking (ENTERING, PATROLLING).
##
## It never steps into a safe zone grown by safe_margin: if its next step would,
## it stays put that frame, and if it was chasing it loses track.
##
## Within lunge_range of the elf it's chasing, it stops and winds up for
## windup_time (WINDING_UP: it shakes side to side and its eyes flash), turning
## with the elf until the last aim_lock_time, when it stops turning. Then it
## lunges straight the way it faces, wherever the elf is by now, lunge_distance
## at lunge_speed (LUNGING), stopping at a safe zone's edge.
##
## Only the lunge hurts; touching it at any other time is harmless. It hits the
## first elf it comes within hit_range (flat) of, its target or not, for
## lunge_damage hearts along the lunge (ElfHearts.hit), and ends there. It
## passes an elf that can't be hurt right now, and never hits one inside a safe
## zone. Hit or miss, it rests for lunge_recover_time (RECOVERING), then picks a
## target again.
##
## With eats_boxes, within eat_range of a loose box it's chasing, it stops on
## the spot and eats it (EATING): it faces the box and bobs its head at chew_rate while the box
## drains over eat_time (Package.start_eating, Package.eat), its health bar
## showing. A box being eaten is no other pest's target (loose_packages()).
## When the box is all eaten it's gone (ate), and the pest stays and picks a
## target again. If the box is moved off it (more than eat_slip past eat_range)
## or stops being loose, it stops; a knock-over or leave() stops it too.
## Stopping always makes the box whole again (Package.stop_eating).
##
## take_hit() (an elf's whack, see Elf.knock, or a thrown package on its
## BonkZone) takes 1 of its health (max_health when it comes out) and squashes it
## for a moment. The hit that takes the last beats it (knock_down, below). For
## hurt_immunity after a hit, whoever made it, further hits do nothing but pop up
## shrug_text (shrugged_off). Losing track of an elf doesn't give health back.
##
## With staggers, a hit that doesn't beat it stops whatever it was doing, wind-up,
## lunge and meal included: it's shoved stagger_distance along the hit, stopping
## at a safe zone's edge, and stands dazed for stagger_time in all (STAGGERED),
## when another hit starts that again. A throw also turns it, while dazed, to face
## back along the throw. Then it reacts (_react): it's alerted to the elf that
## whacked it, in its cone or not, if that's still a target within lose_range.
## After a throw it stands looking that way for patrol_pause before it goes back
## to its route. Without staggers it carries on with what it was doing, but if it
## was only looking (ENTERING, PATROLLING) it reacts at once.
##
## knock_down() beats it, whatever its health: it tips over in fall_time, ending
## any wind-up, lunge or meal; it lies there (DOWN, its BonkZone off) for
## down_time, then gets up with full health and picks a target again, or goes
## back to its route.
##
## With a drop_item, a knock-over instead drops one unpacked item of it. From an
## elf's whack it hops into a box near that elf, if there is one (Gathered), and
## there it lasts. Otherwise, and always from a throw, it lands loose about
## DROP_DISTANCE away (along the knock, so away from the elf) and lies there for
## drop_lifetime.
## After fall_time plus FLEE_DELAY on its back it gets up and flees: leave()
## at flee_speed. Leaving, it can't be knocked over, bonked or lunge.
##
## leave() sends it to its nearest edge at patrol_speed (flee_speed when
## fleeing), where it's freed (gone).
##
## It moves like Thief, through what they share in Hazard: by setting
## global_position, flat, with no physics body, steering sideways round
## Characters and hopping fences ahead. Its safe zones are Hazard's blocked
## points (_is_blocked), which it slides round (_slide). Elves walk through it;
## packages hit its BonkZone (layer 16), a column far taller than any throw
## goes, so a throw can't arc over it. add_push() moves it along on top of its
## own walking (a Creek's push), never into a safe zone.

## Emitted when it has eaten [param package] (at the box). (knocked_down,
## for the whack or throw that beats it, and gone, are Hazard's.)
signal ate(position: Vector3, package: Package)
## Emitted when a hit takes health, with what's [param left]: 0 for the one that
## beats it, just before knocked_down.
signal hurt(left: int)
## Emitted when a hit does nothing because of hurt_immunity.
signal shrugged_off

## Speed it patrols its route at (and walks back to it, and leaves at day's
## end), in m/s.
@export_range(0.0, 20.0, 0.1) var patrol_speed := 1.8
## Seconds it stands still at each point of its route, facing the way it
## walked in (or pause_facing), before it walks on to the next.
@export_range(0.0, 30.0, 0.1) var patrol_pause := 2.5
## The way (world, flat) it turns to face while it stands at a point of its
## route. Zero: it keeps facing the way it walked in.
@export var pause_facing := Vector3.ZERO
## Speed it chases a target at, in m/s.
@export_range(0.0, 20.0, 0.1) var chase_speed := 2.4
## What it drops when knocked over (and then it flees the board). Null: it
## drops nothing and gets up again after down_time.
@export var drop_item: DeliveryItem
## Lifetime (Package.lifetime) of the item it drops: seconds it lies loose
## before it shrinks away, unless someone picks it up.
@export_range(0.0, 120.0, 0.5) var drop_lifetime := 20.0
## Speed it flees to its nearest edge at after dropping its item, in m/s.
@export_range(0.0, 20.0, 0.1) var flee_speed := 3.5

@export_group("Health")
## Hits it takes to beat it. Setting it refills its health.
@export_range(1, 20) var max_health := 2:
	set(value):
		max_health = value
		_health = value
## Whether a hit that doesn't beat it stops what it's doing, shoves it and dazes
## it. Off, it loses the health but carries on.
@export var staggers := true
## How far a hit shoves it, in m.
@export_range(0.0, 5.0, 0.05) var stagger_distance := 0.8
## Seconds it stands dazed after a hit, the shove included.
@export_range(0.0, 5.0, 0.05) var stagger_time := 0.6
## Seconds after a hit during which nothing more hurts it.
@export_range(0.0, 5.0, 0.05) var hurt_immunity := 0.0

@export_group("Spotting")
## How far (flat, in m) it looks for a target.
@export_range(0.0, 30.0, 0.1) var spot_range := 5.0:
	set(value):
		spot_range = value
		_build_wedge()
## How wide (full width, in degrees, flat) its cone of sight is, round the way
## it faces: it only spots targets inside it.
@export_range(0.0, 360.0, 1.0) var sight_cone_degrees := 100.0:
	set(value):
		sight_cone_degrees = value
		_build_wedge()
## Seconds it stands still, turning to face a target it has just spotted,
## before it chases.
@export_range(0.0, 5.0, 0.05) var alert_time := 0.5
## How far (flat, in m) a target may get before it loses track.
@export_range(0.0, 30.0, 0.1) var lose_range := 8.0
## How far (flat, in m) from its post, the middle of its route, an elf may be and
## still be a target. 0: any distance.
@export_range(0.0, 30.0, 0.1) var leash_range := 0.0
## How much closer (in m) a loose package scores than it really is, so bait
## wins over an elf at about the same range.
@export_range(0.0, 10.0, 0.1) var bait_bonus := 2.0
## How far (in m) safe zones are grown for its steps: it never steps closer.
@export_range(0.0, 3.0, 0.05) var safe_margin := 0.3
## Seconds it keeps sliding the same way along a safe zone's edge after its
## last blocked step, so it follows the edge round a corner.
@export_range(0.0, 3.0, 0.05) var slide_memory := 0.75
## How close (flat, in m) it comes to an elf before it stops and winds up.
@export_range(0.0, 10.0, 0.05) var lunge_range := 2.0
## How close (flat, in m) it comes to a loose box before it stops and eats it.
@export_range(0.0, 5.0, 0.05) var eat_range := 0.6

@export_group("Eating")
## Whether it goes after loose packages and eats them. Off, it never notices
## anything on the ground, only elves.
@export var eats_boxes := false
## Seconds it takes to eat a whole box.
@export_range(0.1, 60.0, 0.1) var eat_time := 6.0
## How far (flat, in m) past eat_range its box may be moved before it stops
## eating it.
@export_range(0.0, 3.0, 0.05) var eat_slip := 0.4
## Head bobs a second while eating.
@export_range(0.0, 20.0, 0.1) var chew_rate := 5.0
## How far its front dips at the bottom of each bob, in degrees.
@export_range(0.0, 45.0, 0.5) var chew_dip_degrees := 12.0

@export_group("Lunge")
## Seconds it stands winding up before it lunges.
@export_range(0.0, 5.0, 0.05) var windup_time := 0.6
## Seconds at the end of windup_time during which it no longer turns: it lunges
## the way it faces then, so an elf that keeps moving aside isn't hit.
@export_range(0.0, 5.0, 0.05) var aim_lock_time := 0.2
## How far it lunges, in m.
@export_range(0.0, 10.0, 0.05) var lunge_distance := 2.53
## How fast it lunges, in m/s.
@export_range(0.1, 30.0, 0.1) var lunge_speed := 5.95
## How close (flat, in m) a lunge must come to an elf to hit it.
@export_range(0.0, 5.0, 0.05) var hit_range := 0.8
## Hearts a lunge takes from the elf it hits.
@export_range(0, 10) var lunge_damage := 1
## Seconds it rests after a lunge, hit or miss.
@export_range(0.0, 5.0, 0.05) var lunge_recover_time := 0.8

@export_group("Getting round things")
## Height of the hop over a fence, in m.
@export_range(0.0, 3.0, 0.05) var hop_height := 0.5
## Seconds the hop takes.
@export_range(0.05, 3.0, 0.05) var hop_time := 0.45

@export_group("Look")
## How far the Visual starts sunk into the ground as it pops out, in m.
@export_range(0.0, 3.0, 0.05) var hide_depth := 0.9
## How fast it rises as it pops out, in m/s.
@export_range(0.1, 20.0, 0.1) var pop_speed := 3.0
## How far its body bobs up and down as it walks, in m.
@export_range(0.0, 0.5, 0.005) var walk_bob := 0.03
## Bobs per second while walking.
@export_range(0.0, 20.0, 0.1) var walk_bob_rate := 6.0
## How far it shakes side to side while winding up, in m.
@export_range(0.0, 0.5, 0.005) var windup_shake := 0.05
## Shakes per second while winding up.
@export_range(0.0, 40.0, 0.5) var windup_shake_rate := 9.0
## The colour its eyes flash while winding up.
@export var windup_eye_color := Color(1.0, 0.12, 0.08)
## Eye flashes per second while winding up.
@export_range(0.0, 20.0, 0.1) var windup_flash_rate := 5.0
## How opaque the sight wedge on the ground in front of it is (0 to 1).
@export_range(0.0, 1.0, 0.01) var sight_wedge_alpha := 0.12:
	set(value):
		sight_wedge_alpha = value
		if _wedge_material:
			_wedge_material.albedo_color.a = value
## How far it's lifted while it lies knocked over, in m, so it isn't half in the
## ground.
@export_range(0.0, 1.0, 0.01) var down_lift := 0.3
## How much flatter a hit squashes it at first, as a share of its height.
@export_range(0.0, 0.9, 0.01) var hit_squash := 0.35
## Seconds it takes to spring back from that.
@export_range(0.01, 2.0, 0.01) var hit_squash_time := 0.2
## What pops up over it when it shrugs a hit off, how high (m) that starts, and
## its font size.
@export var shrug_text := "Clunk!"
@export_range(0.0, 4.0, 0.05) var shrug_text_height := 1.5
@export_range(1, 200) var shrug_font_size := 36
@export_group("")

## The sight wedge's colour (its alpha is sight_wedge_alpha).
const SIGHT_WEDGE_COLOR := Color(0.3, 0.08, 0.42)
## Arc segments in the sight wedge.
const SIGHT_WEDGE_SEGMENTS := 16
## How far (flat, in m) from it its dropped item lands, on flat ground.
const DROP_DISTANCE := 1.0
## Height (m) its dropped item comes out at.
const DROP_HEIGHT := 0.4
## Seconds it lies on its back after fall_time before it flees.
const FLEE_DELAY := 0.5
## Share of stagger_time the shove (stagger_distance) takes, at its start.
const SHOVE_SHARE := 0.25
## The colour of shrug_text.
const SHRUG_COLOR := Color(0.72, 0.72, 0.74)

enum State {
	ENTERING,     ## Out of the trees, walking to its route.
	PATROLLING,   ## Walking its route (or back to it after losing track), or paused at a point.
	ALERTED,      ## Just spotted a target: standing still, turning to face it.
	CHASING,      ## Going after its target.
	WINDING_UP,   ## Stopped near an elf, shaking, eyes flashing.
	LUNGING,      ## Lunging the way it faced as it wound up.
	RECOVERING,   ## Resting after a lunge.
	DOWN,         ## Knocked over, lying there.
	EATING,       ## Settled on a box, eating it.
	LEAVING,      ## The day is over: walking off to its nearest edge.
	STAGGERED,    ## Hit but not beaten: shoved back, then standing dazed.
}

var _state := State.ENTERING
## True from start() on; before it, it's hidden and does nothing.
var _started := false
## Its patrol loop (world), and the index of the point it's walking to.
var _route := PackedVector3Array()
var _route_index := 0
## The middle of its route (world), or where it started without one: what
## leash_range is measured from.
var _post := Vector3.ZERO
## Seconds left standing at the route point it last reached (0 when walking).
var _pause_left := 0.0
## The board's pest edges (world): where it came from and may leave by.
var _edges := PackedVector3Array()
## Where it's leaving to (the nearest edge, once leave() is called).
var _exit := Vector3.ZERO
## What it's after: an Elf, or with eats_boxes a loose Package (may have
## been freed: check with _is_target).
var _target: Node3D
## Seconds it's been walking, for the walking bob (0 while standing).
var _walked := 0.0
## True if it moved this frame.
var _moved := false
## The way it last slid along a safe zone's edge (see _slide()), and the
## seconds left that it keeps to it.
var _slide_dir := Vector3.ZERO
var _slide_left := 0.0
## Its own copy of the eye material, so its eyes can flash alone, and the
## eyes' resting colour.
var _eye_material: StandardMaterial3D
var _eye_color := Color.WHITE
## Seconds in the current alert, wind-up, lunge, rest, meal, daze or time down.
var _state_time := 0.0
## Health left, and seconds left of hurt_immunity.
var _health := max_health
var _immune_left := 0.0
## The elf whose whack it's reacting to (may have been freed: check with
## _is_target), or null for a throw.
var _hit_by: Elf
## The way (flat, unit) to face while dazed and then while standing, back along
## the throw that hit it; or while standing at a route point, pause_facing. Zero
## for none.
var _look_way := Vector3.ZERO
## Seconds left of springing back from a hit's squash.
var _squash_left := 0.0
## The way (flat, unit) it's lunging, or being shoved, and the m left to go.
var _dash_dir := Vector3.ZERO
var _dash_left := 0.0
## The axis (in its own frame) it tips over about while down.
var _fall_axis := Vector3.RIGHT
## True from a knock-over that dropped its item until it flees: it won't get
## up again, it flees.
var _flees := false
## Speed it walks off at while LEAVING (patrol_speed, or flee_speed).
var _leave_speed := 0.0
## Seconds left of getting up off its back as it starts to flee.
var _rising := 0.0

## The sight wedge's material (built in _ready).
var _wedge_material: StandardMaterial3D

@onready var _visual: Node3D = $Visual
@onready var _bonk_zone: Area3D = $BonkZone
## The "!" over its head while ALERTED.
@onready var _alert: Label3D = $Alert
## The faint flat wedge on the ground showing its cone of sight, while it's
## looking (ENTERING, PATROLLING). On the root, not the Visual, so it stays
## flat when it tips over.
@onready var _wedge: MeshInstance3D = $SightWedge
## The BonkZone's layer, put back when it gets up.
@onready var _bonk_layer := _bonk_zone.collision_layer


## The pest a collider belongs to (itself or its BonkZone), or null for
## anything else (a thief too).
static func from_collider(collider: Object) -> Pest:
	return Hazard.from_collider(collider) as Pest


## Every loose package a pest may go for: in group "packages" and lying on the
## ground (Package.loose_time() not negative, so not flying, held, spent, or
## claimed by a customer), not in an elf's arms, sealed (not an item or an
## open box), not being eaten (one eater per box), and not being freed. Counter
## boxes are out of "packages", so never seen. Safe zones aren't checked
## here.
static func loose_packages(tree: SceneTree) -> Array[Package]:
	var result: Array[Package] = []
	# A package in an elf's arms keeps the loose_time it had when picked up.
	var in_arms: Array[Package] = []
	for node in tree.get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and elf.is_carrying():
			in_arms.append(elf.carried_package())
	for node in tree.get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.is_queued_for_deletion() or package.loose_time() < 0.0 \
				or in_arms.has(package) or not package.is_sealed() or package.is_being_eaten():
			continue
		result.append(package)
	return result


func _ready() -> void:
	add_to_group(&"pests")
	visible = _started
	var eye := $Visual/EyeLeft as MeshInstance3D
	_eye_material = (eye.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	eye.material_override = _eye_material
	_eye_color = _eye_material.albedo_color
	($Visual/EyeRight as MeshInstance3D).material_override = _eye_material
	_wedge_material = StandardMaterial3D.new()
	_wedge_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wedge_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wedge_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wedge_material.albedo_color = Color(SIGHT_WEDGE_COLOR, sight_wedge_alpha)
	_wedge.material_override = _wedge_material
	_wedge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_wedge()
	_update_cues()


func _exit_tree() -> void:
	# Freed (or taken out) mid-meal: the box is whole again.
	_stop_eating()


## Sends it out: it appears at the edge in [param edges] (world) nearest the
## first point of [param route] (world, a loop), or at that point with no
## edges, pops out of the ground and walks to the route's nearest point to
## patrol from there. Call once, after adding it to the tree.
##
## With [param on_route] it's already out instead (the day's first pests):
## it stands on point [param point] of the route (wrapped round its size),
## fully up, facing the next point, and patrols on from there (PATROLLING).
## [param edges] are still where it leaves by.
func start(route: PackedVector3Array, edges: PackedVector3Array, on_route := false, point := 0) -> void:
	_route = route
	_edges = edges
	_started = true
	_state = State.ENTERING
	_target = null
	_pause_left = 0.0
	visible = true
	_post = _middle(route)
	if on_route and not route.is_empty():
		_start_on_route(posmod(point, route.size()))
		return
	var from := route[0] if not route.is_empty() else global_position
	if not edges.is_empty():
		from = _nearest(edges, from)
	global_position = from
	if route.is_empty():
		_post = from
	_route_index = _nearest_index(route, from)
	if not route.is_empty():
		var inward := _flat(route[_route_index] - from)
		if not inward.is_zero_approx():
			global_rotation = Vector3(0.0, atan2(-inward.x, -inward.z), 0.0)
	_sunk = hide_depth
	_update_visual(0.0)


## Stands it on route point [param index], fully up and patrolling, facing the
## next point (start() with on_route).
func _start_on_route(index: int) -> void:
	_state = State.PATROLLING
	global_position = _route[index]
	_route_index = (index + 1) % _route.size()
	var ahead := _flat(_route[_route_index] - _route[index])
	if not ahead.is_zero_approx():
		global_rotation = Vector3(0.0, atan2(-ahead.x, -ahead.z), 0.0)
	_sunk = 0.0
	_update_visual(0.0)


## The state it's in.
func state() -> State:
	return _state


## True while it's out and can be knocked over: from start() until it's down
## or leaving.
func is_active() -> bool:
	return _started and _state != State.DOWN and _state != State.LEAVING


## What it's after (an Elf or a loose Package), or null.
func target() -> Node3D:
	return _target if is_instance_valid(_target) else null


## Hits left before it's beaten (0 once it is, until it gets up).
func health() -> int:
	return _health


## The box it's eating, or null.
func eating() -> Package:
	if _state != State.EATING or not is_instance_valid(_target):
		return null
	return _target as Package


## A hit along [param direction] (world; flattened) takes 1 health, and the last
## one beats it (knock_down, which [param by_throw] and [param by], the elf that
## whacked it, are for too). Otherwise it's staggered, or carries on without
## staggers (see the class doc). False if it isn't active, or shrugs it off
## (hurt_immunity).
func take_hit(direction: Vector3, by_throw := false, by: Elf = null) -> bool:
	if not is_active():
		return false
	if _immune_left > 0.0:
		FloatingText.spawn(self, shrug_text, global_position + Vector3.UP * shrug_text_height,
				SHRUG_COLOR, shrug_font_size)
		shrugged_off.emit()
		return false
	_immune_left = hurt_immunity
	_squash_left = hit_squash_time
	_health -= 1
	hurt.emit(_health)
	if _health <= 0:
		return knock_down(direction, by_throw, by)
	var looking := _state == State.ENTERING or _state == State.PATROLLING
	if staggers or looking:
		_hit_by = by
		_look_way = -_flat(direction).normalized() if by_throw else Vector3.ZERO
	if staggers:
		_stagger(direction)
	elif looking:
		_react()
	return true


## Stops whatever it was doing (a box it was eating is whole again), to be shoved
## along [param direction] and stand dazed (_update_staggered).
func _stagger(direction: Vector3) -> void:
	_stop_eating()
	_calm()
	_target = null
	_pause_left = 0.0
	_dash_dir = _flat(direction).normalized()
	_dash_left = stagger_distance if _dash_dir != Vector3.ZERO else 0.0
	_state = State.STAGGERED
	_state_time = 0.0
	_update_cues()


## Knocks it over, whatever its health, tipping towards [param direction]
## (world; flattened): it stops whatever it was doing (a box it was eating is whole again), lies there
## for down_time with its BonkZone off, then gets up and picks a target again.
## With a drop_item it drops one along [param direction] instead, and flees
## after fall_time + FLEE_DELAY. [param by_throw] is true when a thrown
## package hit it (passed on by knocked_down), and [param by] is the elf that
## whacked it, whose drop it is. False, and nothing happens, if
## it isn't active.
func knock_down(direction: Vector3, by_throw := false, by: Elf = null) -> bool:
	if not is_active():
		return false
	_stop_eating()
	_calm()
	_target = null
	_health = 0
	_state = State.DOWN
	_state_time = 0.0
	_dash_left = 0.0
	# Deferred: this may be called while the physics server is busy.
	_bonk_zone.set_deferred(&"collision_layer", 0)
	var away := _flat(global_basis.inverse() * _flat(direction))
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	_fall_axis = Vector3.UP.cross(away).normalized()
	_update_cues()
	_flees = drop_item != null
	if _flees:
		var toss := _flat(direction)
		if toss.length_squared() < 0.0001:
			toss = _flat(-global_basis.z)
		_drop(toss.normalized(), by)
	knocked_down.emit(global_position, by_throw)
	return true


## Drops its drop_item: to [param by], the elf that whacked it (Gathered.give:
## a box nearby, else the ground), or on the ground with none. On the ground it
## lies loose for drop_lifetime, DROP_DISTANCE from it along [param away]
## (flat, unit) or at the nearest free spot. Beside the pest, not under it, so
## it stays when the pest is freed.
func _drop(away: Vector3, by: Elf) -> void:
	var from := global_position + Vector3.UP * DROP_HEIGHT
	var land := global_position + away * DROP_DISTANCE
	if by:
		Gathered.give(by, drop_item, from, drop_lifetime, land)
	else:
		Gathered.drop(get_parent(), drop_item, from, land, drop_lifetime)


## The day's over: it drops what it's doing and walks off at patrol_speed to
## its nearest edge, where it's freed (gone). With no edges it's freed at once.
## (A pest that dropped its item calls it too, then walks at flee_speed.)
func leave() -> void:
	if not _started or _state == State.LEAVING:
		return
	_stop_eating()
	_target = null
	_flees = false
	_leave_speed = patrol_speed
	_state = State.LEAVING
	_state_time = 0.0
	_calm()
	# Deferred: this may be called while the physics server is busy.
	_bonk_zone.set_deferred(&"collision_layer", 0)
	_update_cues()
	if _edges.is_empty():
		_go()
		return
	_exit = _nearest(_edges, global_position)


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_moved = false
	_immune_left = maxf(_immune_left - delta, 0.0)
	match _state:
		State.ENTERING, State.PATROLLING:
			_update_patrolling(delta)
		State.ALERTED:
			_update_alerted(delta)
		State.CHASING:
			_update_chasing(delta)
		State.WINDING_UP:
			_update_winding_up(delta)
		State.LUNGING:
			_update_lunging(delta)
		State.RECOVERING:
			_state_time += delta
			if _state_time >= lunge_recover_time:
				_lose_track()
		State.DOWN:
			_update_down(delta)
		State.EATING:
			_update_eating(delta)
		State.STAGGERED:
			_update_staggered(delta)
		State.LEAVING:
			if _move_to(_exit, _leave_speed, delta):
				_go()
				return
	# Never pushed into a safe zone (_is_blocked), except while leaving.
	_apply_push(delta)
	_update_visual(delta)


## Walks its route (or to it, entering or after losing track), standing
## patrol_pause at each point it reaches (without turning, unless it has a
## pause_facing or a throw has just hit it: _look_way), looking out for a target
## all the while.
func _update_patrolling(delta: float) -> void:
	if _spot():
		return
	if _pause_left > 0.0:
		_face(_look_way, delta)
		_pause_left = maxf(_pause_left - delta, 0.0)
		return
	_look_way = Vector3.ZERO
	if _route.is_empty():
		return
	if _move_to(_route[_route_index], patrol_speed, delta):
		_state = State.PATROLLING
		_route_index = (_route_index + 1) % _route.size()
		_pause_left = patrol_pause
		_look_way = _flat(pause_facing).normalized()


## Picks the best target in its cone and spot_range and is alerted to it
## (ALERTED). True if there was one.
func _spot() -> bool:
	var best := _best_target()
	if best == null:
		return false
	_alert_to(best)
	return true


## Makes [param node] its target and stops to turn to it (ALERTED).
func _alert_to(node: Node3D) -> void:
	_target = node
	_pause_left = 0.0
	_look_way = Vector3.ZERO
	_state = State.ALERTED
	_state_time = 0.0


## Stands still, turning to face the target it has just spotted, for
## alert_time; then chases it. If it stops being a target within lose_range
## meanwhile, it loses track.
func _update_alerted(delta: float) -> void:
	if not _is_target(_target, lose_range):
		_lose_track()
		return
	_face(_flat(_target.global_position - global_position), delta)
	_state_time += delta
	if _state_time >= alert_time:
		_state = State.CHASING
		_state_time = 0.0


func _update_chasing(delta: float) -> void:
	if not _is_target(_target, lose_range):
		_lose_track()
		return
	# A better target in its cone and spot_range (bait, say) takes over.
	var best := _best_target()
	if best and best != _target and _score(best) < _score(_target):
		_target = best
	var offset := _flat(_target.global_position - global_position)
	var stop := lunge_range if _target is Elf else eat_range
	# A hair of slack: it walks to exactly stop short, give or take rounding.
	if offset.length() <= stop + 0.01:
		_face(offset, delta)
		if _target is Elf:
			_state = State.WINDING_UP
			_state_time = 0.0
		elif (_target as Package).start_eating(self):
			_state = State.EATING
			_state_time = 0.0
		return
	var goal := _target.global_position - offset.normalized() * stop
	if not _move_to(goal, chase_speed, delta) and not _moved:
		# Its step would have gone into a safe zone.
		_lose_track()


## Stands shaking with its eyes flashing (see _update_visual) for windup_time,
## turning to face its elf until the last aim_lock_time; then lunges the way it
## faces. If the elf stops being a target meanwhile, it loses track.
func _update_winding_up(delta: float) -> void:
	if not _is_target(_target, lose_range) or not _target is Elf:
		_lose_track()
		return
	if _state_time < windup_time - aim_lock_time:
		_face(_flat(_target.global_position - global_position), delta)
	_state_time += delta
	if _state_time < windup_time:
		return
	_calm()
	_dash_dir = _flat(-global_basis.z).normalized()
	_dash_left = lunge_distance
	_state = State.LUNGING
	_state_time = 0.0


## Lunges straight along its lunge way at lunge_speed, stopping at a safe
## zone's edge or at the first elf it hurts (_hit_someone). Either way it then
## rests (RECOVERING).
func _update_lunging(delta: float) -> void:
	var moved := _dash(lunge_speed * delta)
	if _hit_someone() or not moved or _dash_left <= 0.0:
		_recover()


## Hits the nearest elf within hit_range (flat) and outside safe zones, its
## target or not, for lunge_damage along the lunge. One that can't be hurt now
## is passed over for the next nearest. True if one was hurt.
func _hit_someone() -> bool:
	var close: Array[Elf] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and _flat(elf.global_position - global_position).length() <= hit_range \
				and not SafeZones.contains(get_tree(), elf.global_position):
			close.append(elf)
	close.sort_custom(func(a: Elf, b: Elf) -> bool:
		return _flat(a.global_position - global_position).length_squared() \
				< _flat(b.global_position - global_position).length_squared())
	for elf in close:
		if elf.hearts().hit(lunge_damage, _dash_dir):
			return true
	return false


## Is shoved over the first SHOVE_SHARE of stagger_time, stopping at a safe
## zone's edge (_dash), and stands dazed for the rest, turning back along a throw;
## then reacts.
func _update_staggered(delta: float) -> void:
	_dash(stagger_distance / maxf(stagger_time * SHOVE_SHARE, delta) * delta)
	# Shoved, not walking.
	_moved = false
	_face(_look_way, delta)
	_state_time += delta
	if _state_time >= stagger_time:
		_react()


## What it does about the last hit once it's free to: goes for the elf that
## whacked it, if that's a target within lose_range. Otherwise it goes back to
## its route, first standing patrol_pause looking back along a throw.
func _react() -> void:
	if _is_target(_hit_by, lose_range):
		_alert_to(_hit_by)
		return
	var way := _look_way
	_lose_track()
	if way != Vector3.ZERO:
		_look_way = way
		_pause_left = patrol_pause


## Eats its box, facing it: once it's all eaten (gone), ate fires and it picks
## a target again. If the box is moved more than eat_slip past eat_range, or
## stops being loose, it stops eating (the box is whole again) and picks a
## target again.
func _update_eating(delta: float) -> void:
	var box := eating()
	if box == null or box.is_queued_for_deletion() or not box.is_in_group(&"packages") \
			or box.loose_time() < 0.0 \
			or _flat(box.global_position - global_position).length() > eat_range + eat_slip:
		_stop_eating()
		_lose_track()
		return
	_face(_flat(box.global_position - global_position), delta)
	_state_time += delta
	if box.eat(delta, eat_time):
		var at := box.global_position
		_target = null
		_lose_track()
		ate.emit(at, box)


## Lets go of the box it's eating, if any: whole again, its bar hidden.
func _stop_eating() -> void:
	if _state != State.EATING:
		return
	var box := eating()
	if box and box.is_being_eaten():
		box.stop_eating()


## Lies knocked over for down_time, then gets up (its BonkZone back on, its
## health full) and picks a target again, or goes back to its route. Having dropped its item,
## it flees instead after fall_time + FLEE_DELAY.
func _update_down(delta: float) -> void:
	_state_time += delta
	if _flees:
		if _state_time >= fall_time + FLEE_DELAY:
			_flee()
		return
	if _state_time < down_time:
		return
	_bonk_zone.set_deferred(&"collision_layer", _bonk_layer)
	_health = max_health
	_immune_left = 0.0
	_lose_track()


## Gets up off its back and leaves at flee_speed.
func _flee() -> void:
	var was_down := _state == State.DOWN
	leave()
	_leave_speed = flee_speed
	_rising = fall_time if was_down else 0.0


## Rests after a lunge, then picks a target again.
func _recover() -> void:
	_state = State.RECOVERING
	_state_time = 0.0


## Moves [param step] m (flat) along _dash_dir, at most _dash_left, hopping a
## fence ahead, but never into a safe zone grown by safe_margin (it stays put
## and the dash ends). False if it couldn't move.
func _dash(step: float) -> bool:
	step = minf(step, _dash_left)
	if step <= 0.0:
		return false
	var next := global_position + _dash_dir * step
	if _is_blocked(next):
		_dash_left = 0.0
		return false
	_hop_if_fenced(_dash_dir)
	global_position = next
	_dash_left -= step
	_moved = true
	return true


## Stops the wind-up's shake and eye flash.
func _calm() -> void:
	if _visual:
		_visual.position.x = 0.0
	if _eye_material:
		_color_eyes(_eye_color)


## Gives up on its target and walks back to the nearest point of its route
## (where it pauses, as at any point).
func _lose_track() -> void:
	_calm()
	_target = null
	_pause_left = 0.0
	_look_way = Vector3.ZERO
	_state = State.PATROLLING
	_route_index = _nearest_index(_route, global_position)


## The target in spot_range and its cone of sight with the lowest score, or
## null.
func _best_target() -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and _is_target(elf, spot_range) and _in_sight(elf):
			var score := _score(elf)
			if score < best_score:
				best = elf
				best_score = score
	if not eats_boxes:
		return best
	for package in loose_packages(get_tree()):
		if _is_target(package, spot_range) and _in_sight(package):
			var score := _score(package)
			if score < best_score:
				best = package
				best_score = score
	return best


## True if [param node] is inside its cone of sight: within half of
## sight_cone_degrees (flat) of the way it faces, or right under it.
func _in_sight(node: Node3D) -> bool:
	var offset := _flat(node.global_position - global_position)
	if offset.length_squared() < 0.0025:
		return true
	var forward := _flat(-global_basis.z).normalized()
	return forward.dot(offset.normalized()) >= cos(deg_to_rad(sight_cone_degrees * 0.5))


## Its flat distance to [param node], less bait_bonus for a package.
func _score(node: Node3D) -> float:
	var distance := _flat(node.global_position - global_position).length()
	return distance - bait_bonus if node is Package else distance


## True while [param node] (untyped: it may have been freed) is a target
## within [param reach] (flat, m): an elf that isn't knocked out or past its
## leash (leash_range) or, with eats_boxes, a loose package (loose_packages()),
## and not in a safe zone.
func _is_target(node: Variant, reach: float) -> bool:
	if not is_instance_valid(node):
		return false
	var spot := node as Node3D
	if spot == null or spot.is_queued_for_deletion():
		return false
	if spot is Elf:
		if (spot as Elf).hearts().is_knocked_out():
			return false
		if leash_range > 0.0 and _flat(spot.global_position - _post).length() > leash_range:
			return false
	elif spot is Package:
		if not eats_boxes or not loose_packages(get_tree()).has(spot):
			return false
	else:
		return false
	if _flat(spot.global_position - global_position).length() > reach:
		return false
	return not SafeZones.contains(get_tree(), spot.global_position)


## At its edge: gone for good.
func _go() -> void:
	visible = false
	gone.emit()
	queue_free()


## Its steps (Hazard._move_to) count as moving this frame (_moved).
func _stepped() -> void:
	_moved = true


## A step nothing blocked counts down how long it keeps to its last slide.
func _unblocked_step(delta: float) -> void:
	_slide_left = maxf(_slide_left - delta, 0.0)


## With a step along [param direction] blocked by a safe zone, the way to slide
## along its edge instead (a flat unit vector along world x or z), or zero if
## every way is blocked. It keeps the way it last slid while that's still open
## and not backwards (for slide_memory seconds after its last blocked step), so
## it follows an edge round a corner instead of dithering at it; otherwise it
## takes the open axis way that goes most towards [param direction].
func _slide(direction: Vector3) -> Vector3:
	var probe := 0.25
	if _slide_left > 0.0 and _slide_dir != Vector3.ZERO and _slide_dir.dot(direction) > -0.5 \
			and not _is_blocked(global_position + _slide_dir * probe):
		_slide_left = slide_memory
		return _slide_dir
	var best := Vector3.ZERO
	var best_dot := -INF
	for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var dot: float = way.dot(direction)
		if dot > best_dot and dot > -0.5 and not _is_blocked(global_position + way * probe):
			best = way
			best_dot = dot
	_slide_dir = best
	_slide_left = slide_memory if best != Vector3.ZERO else 0.0
	return best


## True if [param point] (world) is in a safe zone grown by safe_margin. Never
## while leaving, so it can't get stuck on its way off the board.
func _is_blocked(point: Vector3) -> bool:
	return _state != State.LEAVING and SafeZones.contains(get_tree(), point, safe_margin)


## Its hop over a fence takes hop_time (see Hazard._hop_if_fenced).
func _hop_duration() -> float:
	return hop_time


## Rises out of the ground, hops, bobs as it walks, dips its head as it eats,
## and tips over while down. A hit squashes it flat and wide on top of any of
## those, springing back over hit_squash_time.
func _update_visual(delta: float) -> void:
	var tipped := 0.0
	if _state == State.DOWN:
		tipped = _tipped(_state_time)
		_visual.basis = Basis(_fall_axis, PI * 0.5 * tipped)
	elif _rising > 0.0:
		# Getting up off its back as it starts to flee, over fall_time.
		_rising = maxf(_rising - delta, 0.0)
		var t := _rising / maxf(fall_time, 0.001)
		tipped = 1.0 - (1.0 - t) * (1.0 - t)
		_visual.basis = Basis(_fall_axis, PI * 0.5 * tipped)
	elif _state == State.EATING:
		var dip := 0.5 - 0.5 * cos(TAU * chew_rate * _state_time)
		_visual.basis = Basis(Vector3.RIGHT, -deg_to_rad(chew_dip_degrees) * dip)
	else:
		_visual.basis = Basis.IDENTITY
	if _squash_left > 0.0:
		_squash_left = maxf(_squash_left - delta, 0.0)
		var share := _squash_left / maxf(hit_squash_time, 0.001)
		var squash := hit_squash * share * share
		# In its own frame, so it goes with whatever tilt it has.
		_visual.basis *= Basis.from_scale(Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5))
	var rise := _rise_and_hop(delta, pop_speed, hop_height)
	_walked = _walked + delta if _moved else 0.0
	var bob := walk_bob * absf(sin(TAU * walk_bob_rate * 0.5 * _walked))
	_visual.position.y = rise + bob + down_lift * tipped
	if _state == State.WINDING_UP:
		# The telegraph: a side-to-side shake (in its own frame) and flashing eyes.
		_visual.position.x = windup_shake * sin(TAU * windup_shake_rate * _state_time)
		var flash := 0.5 - 0.5 * cos(TAU * windup_flash_rate * _state_time)
		_color_eyes(_eye_color.lerp(windup_eye_color, flash))
	_update_cues()


func _color_eyes(color: Color) -> void:
	_eye_material.albedo_color = color
	_eye_material.emission = color


## Shows the "!" only while ALERTED, and the sight wedge only while it's
## looking (ENTERING, PATROLLING) once started.
func _update_cues() -> void:
	if _alert:
		_alert.visible = _started and _state == State.ALERTED
	if _wedge:
		_wedge.visible = _started and (_state == State.ENTERING or _state == State.PATROLLING)


## (Re)builds the sight wedge's mesh: a flat fan of SIGHT_WEDGE_SEGMENTS
## triangles, radius spot_range, sight_cone_degrees wide round its forward
## (-z), in the SightWedge's own plane. Empty with no range or width.
func _build_wedge() -> void:
	if _wedge == null:
		return
	var mesh := ArrayMesh.new()
	var width := deg_to_rad(clampf(sight_cone_degrees, 0.0, 360.0))
	if spot_range > 0.0 and width > 0.0:
		var vertices := PackedVector3Array()
		for i in SIGHT_WEDGE_SEGMENTS:
			var a := width * (float(i) / SIGHT_WEDGE_SEGMENTS - 0.5)
			var b := width * (float(i + 1) / SIGHT_WEDGE_SEGMENTS - 0.5)
			vertices.append(Vector3.ZERO)
			vertices.append(Vector3(-sin(a), 0.0, -cos(a)) * spot_range)
			vertices.append(Vector3(-sin(b), 0.0, -cos(b)) * spot_range)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_wedge.mesh = mesh


## The average of [param points] (zero when empty).
static func _middle(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for point in points:
		sum += point
	return sum / maxi(points.size(), 1)


## The point in [param points] nearest [param to], flat.
static func _nearest(points: PackedVector3Array, to: Vector3) -> Vector3:
	return points[_nearest_index(points, to)] if not points.is_empty() else to


## The index of the point in [param points] nearest [param to], flat (0 when
## empty).
static func _nearest_index(points: PackedVector3Array, to: Vector3) -> int:
	var best := 0
	var best_distance := INF
	for i in points.size():
		var distance := _flat(points[i] - to).length()
		if distance < best_distance:
			best = i
			best_distance = distance
	return best

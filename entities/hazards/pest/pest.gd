class_name Pest
extends Node3D
## A pest: a dark beetle that patrols the streets of the greybox board and goes
## after packages, never elves (see docs/project/specs/pests.md).
##
## start() pops it out of the trees at the edge nearest its route's first
## point; it walks to its route's nearest point and patrols the route at
## patrol_speed, point to point in order and round again (two points: back and
## forth). At each point it stands still for patrol_pause, facing the way it
## walked in, then walks on to the next.
##
## It only sees in front: within spot_range (flat) and inside sight_cone_degrees
## (full width) round the way it faces (a target right under it counts). There
## it picks a target: an elf carrying a package, or a loose package (see
## loose_packages()), which scores bait_bonus closer than it really is. The
## lowest score wins; a target inside a safe zone (SafeZones) never counts, and
## an empty-handed elf is never one. On spotting one (ALERTED) it stands still
## and turns to face it for alert_time, then chases at chase_speed, still
## picking the best target in its cone each frame (a better one takes over
## without a new alert). It loses track when the target goes beyond
## lose_range, into a safe zone, or stops being a target (the box delivered,
## the elf's hands empty), alerted or chasing; the cone doesn't matter for
## that. Then it walks back to the nearest point of its route, pauses there,
## and patrols on from there. Whenever it "picks a target again" below, it
## goes back to looking as it patrols, so a new target is alerted on too.
##
## Its cues: a "!" (Alert) shows over its head only while ALERTED, and a faint
## flat wedge (SightWedge, built in code from spot_range and sight_cone_degrees,
## rebuilt when they change) shows its cone on the ground only while it's
## looking (ENTERING, PATROLLING).
##
## It never steps into a safe zone grown by safe_margin: if its next step would,
## it stays put that frame, and if it was chasing it loses track.
##
## Within lunge_range of the carrier it's chasing, it stops and winds up for
## windup_time (WINDING_UP: it shakes side to side and its eyes flash), then
## lunges straight at where the carrier is then, lunge_distance at lunge_speed
## (LUNGING), stopping at a safe zone's edge. A lunge that comes within
## hit_range (flat) of the carrier hits once: if the elf faces the pest with
## its bump ready (Elf.faces, Elf.bump_ready), the elf bumps it back (Elf.bump);
## otherwise the box is knocked loose, landing knock_loose_distance from the
## elf along the lunge (Elf.knock_carried_loose). Hit or miss, it rests for
## lunge_recover_time (RECOVERING), then picks a target again (the loose box,
## usually). If the carrier stops being a target during the wind-up, it loses
## track instead.
##
## bump_back() (an elf's bump) slides it bump_back_distance away from the elf
## over bump_back_time (BUMPED), stopping at a safe zone's edge, ending any
## wind-up or lunge; then it picks a target again.
##
## Within eat_range of a loose box it's chasing, it stops on the spot and eats
## it (EATING): it faces the box and bobs its head at chew_rate while the box
## drains over eat_time (Package.start_eating, Package.eat), its health bar
## showing. A box being eaten is no other pest's target (loose_packages()).
## When the box is all eaten it's gone (ate), and the pest stays and picks a
## target again. If the box is moved off it (more than eat_slip past eat_range)
## or stops being loose, it stops; a bump, a knock-over or leave() stops it too.
## Stopping always makes the box whole again (Package.stop_eating).
##
## knock_down() (an elf's shove, or a thrown package on its BonkZone) tips it
## over in fall_time; it lies there (DOWN, its BonkZone off) for down_time,
## then gets up and picks a target again, or goes back to its route.
##
## leave() sends it to its nearest edge at patrol_speed, where it's freed
## (gone).
##
## It moves like BoardThief, whose steering, fence hops and pop-out are copied
## here rather than shared: by setting global_position, flat, with no physics
## body, steering sideways round Characters and hopping fences ahead. Elves
## walk through it; packages hit its BonkZone (layer 16). add_push() moves it
## along on top of its own walking (a Creek's push).

## Emitted when it's knocked over (at its feet). [param by_throw] is true if a
## thrown package did it, false for a shove.
signal knocked_down(position: Vector3, by_throw: bool)
## Emitted when it has eaten [param package] (at the box).
signal ate(position: Vector3, package: Package)
## Emitted just before it's freed at an edge.
signal gone

## Speed it patrols its route at (and walks back to it, and leaves), in m/s.
@export_range(0.0, 20.0, 0.1) var patrol_speed := 1.8
## Seconds it stands still at each point of its route, facing the way it
## walked in, before it walks on to the next.
@export_range(0.0, 30.0, 0.1) var patrol_pause := 2.5
## Speed it chases a target at, in m/s.
@export_range(0.0, 20.0, 0.1) var chase_speed := 2.4
## How quickly it turns to face where it's going (higher is snappier).
@export_range(0.1, 40.0, 0.1) var turn_rate := 12.0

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
## How much closer (in m) a loose package scores than it really is, so bait
## wins over a carrier at about the same range.
@export_range(0.0, 10.0, 0.1) var bait_bonus := 2.0
## How far (in m) safe zones are grown for its steps: it never steps closer.
@export_range(0.0, 3.0, 0.05) var safe_margin := 0.3
## Seconds it keeps sliding the same way along a safe zone's edge after its
## last blocked step, so it follows the edge round a corner.
@export_range(0.0, 3.0, 0.05) var slide_memory := 0.75
## How close (flat, in m) it comes to a carrier before it stops (and, from the
## lunge step on, winds up).
@export_range(0.0, 10.0, 0.05) var lunge_range := 2.0
## How close (flat, in m) it comes to a loose box before it stops and eats it.
@export_range(0.0, 5.0, 0.05) var eat_range := 0.6

@export_group("Eating")
## Seconds it takes to eat a whole box.
@export_range(0.1, 60.0, 0.1) var eat_time := 6.0
## How far (flat, in m) past eat_range its box may be moved before it stops
## eating it.
@export_range(0.0, 3.0, 0.05) var eat_slip := 0.4
## Head bobs a second while eating.
@export_range(0.0, 20.0, 0.1) var chew_rate := 5.0
## How far its front dips at the bottom of each bob, in degrees.
@export_range(0.0, 45.0, 0.5) var chew_dip_degrees := 12.0

@export_group("Knocked over")
## Seconds it takes to tip over, and to get back up at the end of down_time.
@export_range(0.01, 2.0, 0.01) var fall_time := 0.2
## Seconds it lies knocked over.
@export_range(0.0, 10.0, 0.05) var down_time := 1.5

@export_group("Lunge")
## Seconds it stands winding up before it lunges.
@export_range(0.0, 5.0, 0.05) var windup_time := 0.6
## How far it lunges, in m.
@export_range(0.0, 10.0, 0.05) var lunge_distance := 2.2
## How fast it lunges, in m/s.
@export_range(0.1, 30.0, 0.1) var lunge_speed := 7.0
## How close (flat, in m) a lunge must come to the carrier to hit.
@export_range(0.0, 5.0, 0.05) var hit_range := 0.8
## How far (flat, in m) a knocked-loose box lands from the carrier, along the
## lunge.
@export_range(0.0, 10.0, 0.05) var knock_loose_distance := 1.5
## Seconds it rests after a lunge, hit or miss.
@export_range(0.0, 5.0, 0.05) var lunge_recover_time := 0.8
## How far (flat, in m) an elf's bump slides it back.
@export_range(0.0, 10.0, 0.05) var bump_back_distance := 2.5
## Seconds the bump's slide takes.
@export_range(0.05, 3.0, 0.05) var bump_back_time := 0.3

@export_group("Getting round things")
## Distance (flat, in m) within which it steers round a Character ahead.
@export_range(0.0, 5.0, 0.05) var avoid_range := 1.0
## How hard it steers sideways, as a share of its forward speed.
@export_range(0.0, 10.0, 0.1) var avoid_strength := 2.0
## How far ahead it looks for a fence to hop, in m.
@export_range(0.0, 3.0, 0.05) var hop_look_ahead := 0.6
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
## How many times brighter its eyes flash at the peak of each wind-up flash.
@export_range(1.0, 20.0, 0.1) var windup_eye_flash := 4.0
## Eye flashes per second while winding up.
@export_range(0.0, 20.0, 0.1) var windup_flash_rate := 5.0
## How opaque the sight wedge on the ground in front of it is (0 to 1).
@export_range(0.0, 1.0, 0.01) var sight_wedge_alpha := 0.12:
	set(value):
		sight_wedge_alpha = value
		if _wedge_material:
			_wedge_material.albedo_color.a = value
@export_group("")

## The sight wedge's colour (its alpha is sight_wedge_alpha).
const SIGHT_WEDGE_COLOR := Color(0.3, 0.08, 0.42)
## Arc segments in the sight wedge.
const SIGHT_WEDGE_SEGMENTS := 16

enum State {
	ENTERING,     ## Out of the trees, walking to its route.
	PATROLLING,   ## Walking its route (or back to it after losing track), or paused at a point.
	ALERTED,      ## Just spotted a target: standing still, turning to face it.
	CHASING,      ## Going after its target.
	WINDING_UP,   ## Stopped by a carrier, shaking, eyes flashing.
	LUNGING,      ## Lunging at where the carrier was.
	RECOVERING,   ## Resting after a lunge.
	BUMPED,       ## Sliding back from an elf's bump.
	DOWN,         ## Knocked over, lying there.
	EATING,       ## Settled on a box, eating it.
	LEAVING,      ## The day is over: walking off to its nearest edge.
}

## Physics layer 8, named "fences".
const FENCES_LAYER := 1 << 7
## Height the fence ray is cast at, in m: below a yard fence's top.
const FENCE_RAY_HEIGHT := 0.25

var _state := State.ENTERING
## True from start() on; before it, it's hidden and does nothing.
var _started := false
## Its patrol loop (world), and the index of the point it's walking to.
var _route := PackedVector3Array()
var _route_index := 0
## Seconds left standing at the route point it last reached (0 when walking).
var _pause_left := 0.0
## The board's pest edges (world): where it came from and may leave by.
var _edges := PackedVector3Array()
## Where it's leaving to (the nearest edge, once leave() is called).
var _exit := Vector3.ZERO
## What it's after: an Elf carrying a package, or a loose Package (may have
## been freed: check with _is_target).
var _target: Node3D
## How far the Visual is still sunk into the ground, in m.
var _sunk := 0.0
## Seconds left of the current hop over a fence (0 when not hopping).
var _hop_left := 0.0
## Seconds it's been walking, for the walking bob (0 while standing).
var _walked := 0.0
## True if it moved this frame.
var _moved := false
## The way it last slid along a safe zone's edge (see _slide()), and the
## seconds left that it keeps to it.
var _slide_dir := Vector3.ZERO
var _slide_left := 0.0
## The strongest push (add_push) for this physics frame, cleared once used.
var _push := Vector3.ZERO
## Its own copy of the eye material, so its eyes can flash alone, and the
## eyes' resting emission energy.
var _eye_material: StandardMaterial3D
var _eye_energy := 1.0
## Seconds in the current wind-up, lunge, rest or bump slide.
var _state_time := 0.0
## The way (flat, unit) it's lunging or sliding back, and the m left to go.
var _dash_dir := Vector3.ZERO
var _dash_left := 0.0
## The axis (in its own frame) it tips over about while down.
var _fall_axis := Vector3.RIGHT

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
## anything else.
static func from_collider(collider: Object) -> Pest:
	if collider is Pest:
		return collider
	if collider is Area3D:
		return (collider as Area3D).get_parent() as Pest
	return null


## Every loose package a pest may go for: in group "packages" and lying on the
## ground (Package.loose_time() not negative, so not flying, held, spent, or
## claimed by a customer), not in an elf's arms, not an unpacked item, not
## being eaten (one eater per box), and not being freed. Counter, shelf and
## cart boxes are out of "packages", so never seen. Safe zones aren't checked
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
				or in_arms.has(package) or BoardThief.is_unpacked(package) or package.is_being_eaten():
			continue
		result.append(package)
	return result


func _ready() -> void:
	add_to_group(&"pests")
	visible = _started
	var eye := $Visual/EyeLeft as MeshInstance3D
	_eye_material = (eye.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
	eye.material_override = _eye_material
	_eye_energy = _eye_material.emission_energy_multiplier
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
func start(route: PackedVector3Array, edges: PackedVector3Array) -> void:
	_route = route
	_edges = edges
	_started = true
	_state = State.ENTERING
	_target = null
	_pause_left = 0.0
	visible = true
	var from := route[0] if not route.is_empty() else global_position
	if not edges.is_empty():
		from = _nearest(edges, from)
	global_position = from
	_route_index = _nearest_index(route, from)
	if not route.is_empty():
		var inward := _flat(route[_route_index] - from)
		if not inward.is_zero_approx():
			global_rotation = Vector3(0.0, atan2(-inward.x, -inward.z), 0.0)
	_sunk = hide_depth
	_update_visual(0.0)


## The state it's in.
func state() -> State:
	return _state


## True while it's out and can be knocked over or bumped: from start() until
## it's down or leaving.
func is_active() -> bool:
	return _started and _state != State.DOWN and _state != State.LEAVING


## What it's after (a carrying Elf or a loose Package), or null.
func target() -> Node3D:
	return _target if is_instance_valid(_target) else null


## The box it's eating, or null.
func eating() -> Package:
	if _state != State.EATING or not is_instance_valid(_target):
		return null
	return _target as Package


## Slides it bump_back_distance away from [param from] (world, flat) over
## bump_back_time (BUMPED), stopping any wind-up, lunge or eating (the box is
## whole again); it doesn't go over. True if it was bumped; false, and nothing
## happens, while it's not active or already sliding back.
func bump_back(from: Vector3) -> bool:
	if not is_active() or _state == State.BUMPED:
		return false
	_stop_eating()
	var away := _flat(global_position - from)
	if away.length_squared() < 0.0001:
		away = _flat(global_basis.z)
	_dash_dir = away.normalized()
	_dash_left = bump_back_distance
	_state = State.BUMPED
	_state_time = 0.0
	_calm()
	return true


## Knocks it over, tipping towards [param direction] (world; flattened): it
## stops whatever it was doing (a box it was eating is whole again), lies there
## for down_time with its BonkZone off, then gets up and picks a target again.
## [param by_throw] is true when a thrown package hit it (passed on by
## knocked_down). False, and nothing happens, if it isn't active.
func knock_down(direction: Vector3, by_throw := false) -> bool:
	if not is_active():
		return false
	_stop_eating()
	_calm()
	_target = null
	_state = State.DOWN
	_state_time = 0.0
	_dash_left = 0.0
	# Deferred: this may be called while the physics server is busy.
	_bonk_zone.set_deferred(&"collision_layer", 0)
	var away := _flat(global_basis.inverse() * _flat(direction))
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.BACK
	_fall_axis = Vector3.UP.cross(away).normalized()
	_update_cues()
	knocked_down.emit(global_position, by_throw)
	return true


## The day's over: it drops what it's doing and walks off at patrol_speed to
## its nearest edge, where it's freed (gone). With no edges it's freed at once.
func leave() -> void:
	if not _started or _state == State.LEAVING:
		return
	_stop_eating()
	_target = null
	_state = State.LEAVING
	_calm()
	# Deferred: this may be called while the physics server is busy.
	_bonk_zone.set_deferred(&"collision_layer", 0)
	_update_cues()
	if _edges.is_empty():
		_go()
		return
	_exit = _nearest(_edges, global_position)


## Pushes it by [param push] (world, flat, m/s) on top of its own moving, for
## this physics frame only (a Creek calls it each frame it's wading). Of
## several pushes in one frame only the strongest counts.
func add_push(push: Vector3) -> void:
	push.y = 0.0
	if push.length_squared() > _push.length_squared():
		_push = push


func _physics_process(delta: float) -> void:
	if not _started:
		return
	_moved = false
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
		State.BUMPED:
			_update_bumped(delta)
		State.DOWN:
			_update_down(delta)
		State.EATING:
			_update_eating(delta)
		State.LEAVING:
			if _move_to(_exit, patrol_speed, delta):
				_go()
				return
	if _push != Vector3.ZERO:
		var pushed := global_position + _push * delta
		if _state == State.LEAVING or not _is_unsafe(pushed):
			global_position = pushed
	_push = Vector3.ZERO
	_update_visual(delta)


## Walks its route (or to it, entering or after losing track), standing
## patrol_pause at each point it reaches (without turning), looking out for a
## target all the while.
func _update_patrolling(delta: float) -> void:
	if _spot():
		return
	if _route.is_empty():
		return
	if _pause_left > 0.0:
		_pause_left = maxf(_pause_left - delta, 0.0)
		return
	if _move_to(_route[_route_index], patrol_speed, delta):
		_state = State.PATROLLING
		_route_index = (_route_index + 1) % _route.size()
		_pause_left = patrol_pause


## Picks the best target in its cone and spot_range and is alerted to it
## (ALERTED). True if there was one.
func _spot() -> bool:
	var best := _best_target()
	if best == null:
		return false
	_target = best
	_pause_left = 0.0
	_state = State.ALERTED
	_state_time = 0.0
	return true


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


## Stands facing its carrier, shaking with its eyes flashing (see
## _update_visual), for windup_time; then lunges at where the carrier is now.
## If the carrier stops being a target meanwhile, it loses track.
func _update_winding_up(delta: float) -> void:
	if not _is_target(_target, lose_range) or not _target is Elf:
		_lose_track()
		return
	var offset := _flat(_target.global_position - global_position)
	_face(offset, delta)
	_state_time += delta
	if _state_time < windup_time:
		return
	_calm()
	_dash_dir = _flat(-global_basis.z).normalized()
	if offset.length_squared() > 0.0001:
		_dash_dir = offset.normalized()
	_dash_left = lunge_distance
	_state = State.LUNGING
	_state_time = 0.0
	global_rotation.y = atan2(-_dash_dir.x, -_dash_dir.z)


## Lunges straight along its lunge way at lunge_speed, stopping at a safe
## zone's edge; within hit_range of its carrier, it hits (_hit). Either way it
## then rests (RECOVERING).
func _update_lunging(delta: float) -> void:
	var moved := _dash(lunge_speed * delta)
	var elf: Elf = _target as Elf if is_instance_valid(_target) else null
	if elf and elf.is_carrying() and _flat(elf.global_position - global_position).length() <= hit_range \
			and not SafeZones.contains(get_tree(), elf.global_position):
		_hit(elf)
		return
	if not moved or _dash_left <= 0.0:
		_recover()


## The lunge reaches [param elf]: facing it with its bump ready, the elf
## bumps it back; otherwise the box is knocked loose along the lunge and it
## rests.
func _hit(elf: Elf) -> void:
	if elf.faces(global_position) and elf.bump_ready() and elf.bump(self):
		return
	elf.knock_carried_loose(_dash_dir, knock_loose_distance)
	# The box is flying now: once it lands, _spot() after the rest finds it.
	_recover()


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


## Lies knocked over for down_time, then gets up (its BonkZone back on) and
## picks a target again, or goes back to its route.
func _update_down(delta: float) -> void:
	_state_time += delta
	if _state_time < down_time:
		return
	_bonk_zone.set_deferred(&"collision_layer", _bonk_layer)
	_lose_track()


## Rests after a lunge, then picks a target again.
func _recover() -> void:
	_state = State.RECOVERING
	_state_time = 0.0


## Slides back from a bump (bump_back), easing out over bump_back_time and
## stopping at a safe zone's edge; then picks a target again.
func _update_bumped(delta: float) -> void:
	_state_time += delta
	var t := clampf(_state_time / bump_back_time, 0.0, 1.0)
	# Ease out: the distance it should have slid by now, less what it has.
	var should := bump_back_distance * (1.0 - (1.0 - t) * (1.0 - t))
	var step := should - (bump_back_distance - _dash_left)
	if step > 0.0:
		_dash(step)
	if t >= 1.0:
		_lose_track()


## Moves [param step] m (flat) along _dash_dir, at most _dash_left, hopping a
## fence ahead, but never into a safe zone grown by safe_margin (it stays put
## and the dash ends). False if it couldn't move.
func _dash(step: float) -> bool:
	step = minf(step, _dash_left)
	if step <= 0.0:
		return false
	var next := global_position + _dash_dir * step
	if _is_unsafe(next):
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
		_eye_material.emission_energy_multiplier = _eye_energy


## Gives up on its target and walks back to the nearest point of its route
## (where it pauses, as at any point).
func _lose_track() -> void:
	_calm()
	_target = null
	_pause_left = 0.0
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
## within [param reach] (flat, m): an elf carrying a package, or a loose
## package (loose_packages()), and not in a safe zone.
func _is_target(node: Variant, reach: float) -> bool:
	if not is_instance_valid(node):
		return false
	var spot := node as Node3D
	if spot == null or spot.is_queued_for_deletion():
		return false
	if spot is Elf:
		if not (spot as Elf).is_carrying():
			return false
	elif spot is Package:
		if not loose_packages(get_tree()).has(spot):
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


## Steps towards [param goal] (flat) at [param speed], steering round
## Characters and hopping fences, but never into a safe zone grown by
## safe_margin (it stays put that frame instead). True once it's there.
func _move_to(goal: Vector3, speed: float, delta: float) -> bool:
	var offset := _flat(goal - global_position)
	var step := speed * delta
	if offset.length() <= step:
		if _is_unsafe(global_position + offset):
			return false
		global_position += offset
		_moved = true
		return true
	var direction := offset.normalized()
	direction = (direction + _steer(direction) * avoid_strength).normalized()
	var next := global_position + direction * step
	if _is_unsafe(next):
		direction = _slide(direction)
		if direction == Vector3.ZERO:
			return false
		next = global_position + direction * step
	else:
		_slide_left = maxf(_slide_left - delta, 0.0)
	_hop_if_fenced(direction)
	global_position = next
	_moved = true
	_face(direction, delta)
	return false


## With a step along [param direction] blocked by a safe zone, the way to slide
## along its edge instead (a flat unit vector along world x or z), or zero if
## every way is blocked. It keeps the way it last slid while that's still open
## and not backwards (for slide_memory seconds after its last blocked step), so
## it follows an edge round a corner instead of dithering at it; otherwise it
## takes the open axis way that goes most towards [param direction].
func _slide(direction: Vector3) -> Vector3:
	var probe := 0.25
	if _slide_left > 0.0 and _slide_dir != Vector3.ZERO and _slide_dir.dot(direction) > -0.5 \
			and not _is_unsafe(global_position + _slide_dir * probe):
		_slide_left = slide_memory
		return _slide_dir
	var best := Vector3.ZERO
	var best_dot := -INF
	for way in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var dot: float = way.dot(direction)
		if dot > best_dot and dot > -0.5 and not _is_unsafe(global_position + way * probe):
			best = way
			best_dot = dot
	_slide_dir = best
	_slide_left = slide_memory if best != Vector3.ZERO else 0.0
	return best


## True if [param point] (world) is in a safe zone grown by safe_margin. Never
## while leaving, so it can't get stuck on its way off the board.
func _is_unsafe(point: Vector3) -> bool:
	return _state != State.LEAVING and SafeZones.contains(get_tree(), point, safe_margin)


## Which way to sidestep (a flat unit vector, or zero) for the Characters
## within avoid_range ahead. It's always square to [param direction], so
## steering never stops it getting closer to where it's going.
func _steer(direction: Vector3) -> Vector3:
	var right := direction.cross(Vector3.UP)
	var push := 0.0
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		# No collision layer: served and floating off, or down.
		if character == null or character.collision_layer == 0:
			continue
		var offset := _flat(character.global_position - global_position)
		if offset.length() >= avoid_range or offset.dot(direction) <= 0.0:
			continue
		push += -1.0 if offset.dot(right) > 0.0 else 1.0
	return right * signf(push)


## Starts a hop if a fence is just ahead, unless past it is a safe zone (a
## yard), where it won't go anyway.
func _hop_if_fenced(direction: Vector3) -> void:
	if _hop_left > 0.0:
		return
	var from := global_position + Vector3.UP * FENCE_RAY_HEIGHT
	var to := from + direction * hop_look_ahead
	if _is_unsafe(to):
		return
	var query := PhysicsRayQueryParameters3D.create(from, to, FENCES_LAYER)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		_hop_left = hop_time


## Rises out of the ground, hops, bobs as it walks, dips its head as it eats,
## and tips over while down.
func _update_visual(delta: float) -> void:
	if _state == State.DOWN:
		_visual.basis = Basis(_fall_axis, PI * 0.5 * _tipped())
	elif _state == State.EATING:
		var dip := 0.5 - 0.5 * cos(TAU * chew_rate * _state_time)
		_visual.basis = Basis(Vector3.RIGHT, -deg_to_rad(chew_dip_degrees) * dip)
	else:
		_visual.basis = Basis.IDENTITY
	_sunk = move_toward(_sunk, 0.0, pop_speed * delta)
	_hop_left = maxf(_hop_left - delta, 0.0)
	_walked = _walked + delta if _moved else 0.0
	var bob := walk_bob * absf(sin(TAU * walk_bob_rate * 0.5 * _walked))
	_visual.position.y = hop_height * sin(PI * _hop_left / hop_time) - _sunk + bob
	if _state == State.WINDING_UP:
		# The telegraph: a side-to-side shake (in its own frame) and flashing eyes.
		_visual.position.x = windup_shake * sin(TAU * windup_shake_rate * _state_time)
		var flash := 0.5 - 0.5 * cos(TAU * windup_flash_rate * _state_time)
		_eye_material.emission_energy_multiplier = _eye_energy * lerpf(1.0, windup_eye_flash, flash)
	_update_cues()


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


## How far over it is while down, 0 (upright) to 1 (on its side): tips over in
## fall_time, and is back up as down_time ends.
func _tipped() -> float:
	var t := clampf(minf(_state_time, down_time - _state_time) / maxf(fall_time, 0.001), 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)


## Turns (about the vertical) to face [param direction].
func _face(direction: Vector3, delta: float) -> void:
	if _flat(direction).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	global_rotation.y = lerp_angle(global_rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))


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


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

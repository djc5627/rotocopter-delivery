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
## each point it stands still for patrol_pause, facing the way it walked in, then
## walks on to the next.
##
## It sees all round it, whichever way it faces: anything within spot_range (flat).
## There it picks a target: any elf that isn't knocked out, carrying or not (one that
## can't be hurt just now still counts), or, with eats_boxes, a loose package
## (see loose_packages()), which scores bait_bonus closer than it really is. The
## lowest score wins; a target inside a safe zone (SafeZones) never counts. On
## spotting one (ALERTED) it stands still and turns to face it for alert_time,
## then chases at chase_speed, still picking the best target it sees each
## frame (a better one takes over without a new alert). It loses track when the
## target goes beyond lose_range, into a safe zone, or stops being a target (the
## elf knocked out, the box picked up), alerted or chasing. With a leash_range, an
## elf further than that from its post (the middle of its route, or where it
## started without one) is never a target either, so one that crosses it is let
## go in the same way, unless keeps_after is on. Winding up it's committed: only a safe zone or a knock-out
## makes it lose track then, however far the elf gets. Then it walks
## back to the nearest point of its route, pauses there, and patrols on from
## there. Whenever it "picks a target again" below, it goes back to looking as it
## patrols, so a new target is alerted on too.
##
## Its cues: a "!" (Alert) shows over its head only while ALERTED. For debugging,
## with show_sight_circle on, a faint flat circle with a stronger edge (SightWedge, built in code from spot_range,
## rebuilt when it changes) shows how far it sees, on the ground, only while
## it's looking (ENTERING, PATROLLING). A red strip on the ground (LungeStrip, built in
## code) shows where its lunge will hit, while it winds up and lunges: it turns with
## it and fills up until the aim locks, then is solid, and stays put as it lunges
## along it. It ends where the lunge would stop, and at a safe zone's or HazardCover's edge.
##
## It never steps into a safe zone grown by safe_margin: if its next step would,
## it stays put that frame, and if it was chasing it loses track.
##
## It goes round any HazardCover (a spore rock), cover_margin clear of it, and never steps into
## one. It doesn't wind up at an elf with one in the way (_is_screened()), but walks on round it.
## A lunge into one (the elf ducked behind it) stops there with a thud, and it's dazed for
## cover_daze_time before its rest. An elf with one between them isn't hit, and the red strip
## ends at it.
##
## Within lunge_range of the elf it's chasing, it stops and winds up for
## windup_time (WINDING_UP: it rears up on its back legs, jaws wide, shaking and
## pulsing red, and its eyes flash), turning
## with the elf until the last aim_lock_time, when it stops turning. Then it
## lunges straight the way it faces, wherever the elf is by now, lunge_distance
## at lunge_speed (LUNGING), stopping at a safe zone's edge. It slams down flat, its
## jaws snapping shut, as the lunge starts.
##
## Only the lunge hurts; touching it at any other time is harmless. It hits the
## first elf it comes within hit_range (flat) of, its target or not, for
## lunge_damage hearts along the lunge (ElfHearts.hit), and ends there. It
## passes an elf that can't be hurt right now, and never hits one inside a safe
## zone. Hit or miss, it rests for lunge_recover_time (RECOVERING), turning to keep
## facing its elf while that's a target within spot_range. If it still is at the end,
## it goes straight back to chasing it (and rears up at once within lunge_range), with
## no alert. Otherwise it has lost it, and picks a target again.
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
## BonkZone) takes 1 of its health (max_health when it comes out). Every hit
## turns its whole body white for hit_flash_time, over any red, squashes it for
## hit_hold_time before it springs back, and knocks up some dust (HitPuff). The hit
## that takes the last beats it (knock_down, below). Losing track of an elf doesn't
## give health back.
##
## Winding up or lunging, a hit that doesn't beat it takes the health and nothing
## more: the lunge comes anyway. At any other time, with staggers, such a hit stops
## whatever it was doing, a meal included: it holds still for hit_hold_time, then it's
## shoved stagger_distance along the hit, stopping at a safe zone's edge, and stands
## dazed, for stagger_time in all
## (STAGGERED), when another hit starts that again. Then it chases, with no alert,
## the elf that whacked it, or after a throw the nearest elf, if that's a target
## within lose_range, however short its sight. Otherwise it goes back to its
## route. stagger_time has to stay well under an elf's recharge
## (ElfWhack.recharge_time), so it's winding up again before that elf can hit
## it again. Without staggers it carries on with what it was doing, but if it was
## only looking (ENTERING, PATROLLING) it's alerted to that elf at once.
##
## knock_down() beats it, whatever its health: it holds still for hit_hold_time and
## tips over, in fall_time in all, ending any wind-up, lunge or meal, and lies there
## (DOWN, its BonkZone off). BURST_DELAY after fall_time it goes up in a burst of smoke
## (SmokeBurst) and is freed there (gone). It drops nothing. With gets_up it gets up
## after down_time instead, with full health, and picks a target again or goes back to
## its route.
##
## Frozen (Hazard.freeze_left) it stops in the middle of whatever it was doing, a lunge or a meal
## too, and can't hurt anyone. A hit then counts as always: a beaten one falls and bursts. One
## that's staggered is shoved, but only comes round from its daze after the freeze.
##
## leave() sends it to its nearest edge at patrol_speed, where it's freed (gone).
## Leaving, it can't be knocked over, bonked or lunge. One about to burst just does.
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

## Speed it patrols its route at (and walks back to it, and leaves at day's
## end), in m/s.
@export_range(0.0, 20.0, 0.1) var patrol_speed := 1.8
## Seconds it stands still at each point of its route, facing the way it
## walked in, before it walks on to the next.
@export_range(0.0, 30.0, 0.1) var patrol_pause := 2.5
## Speed it chases a target at, in m/s.
@export_range(0.0, 20.0, 0.1) var chase_speed := 2.4
## Beaten, it gets up again after down_time instead of bursting into smoke. The game's
## own never do.
@export var gets_up := false

@export_group("Health")
## Hits it takes to beat it. Setting it refills its health.
@export_range(1, 20) var max_health := 3:
	set(value):
		max_health = value
		_health = value
## Whether a hit that doesn't beat it stops what it's doing, shoves it and dazes
## it, unless it's winding up or lunging. Off, it loses the health but carries on.
@export var staggers := true
## How far a hit shoves it, in m.
@export_range(0.0, 5.0, 0.05) var stagger_distance := 2.0
## Seconds it stands dazed after a hit, hit_hold_time and the shove included.
@export_range(0.0, 5.0, 0.05) var stagger_time := 0.6

@export_group("Spotting")
## How far (flat, in m) it sees a target, whichever way it faces.
@export_range(0.0, 30.0, 0.1) var spot_range := 3.5:
	set(value):
		spot_range = value
		_build_sight_circle()
## Seconds it stands still, turning to face a target it has just spotted,
## before it chases.
@export_range(0.0, 5.0, 0.05) var alert_time := 0.5
## How far (flat, in m) a target may get before it loses track.
@export_range(0.0, 30.0, 0.1) var lose_range := 8.0
## How far (flat, in m) from its post, the middle of its route, an elf may be and
## still be noticed. 0: any distance.
@export_range(0.0, 30.0, 0.1) var leash_range := 0.0
## Once it's after an elf, or one has hit it, only lose_range (or a safe zone) ends it:
## leash_range doesn't count, nor spot_range after a lunge.
@export var keeps_after := false
## How much closer (in m) a loose package scores than it really is, so bait
## wins over an elf at about the same range.
@export_range(0.0, 10.0, 0.1) var bait_bonus := 2.0
## How far (in m) safe zones are grown for its steps: it never steps closer.
@export_range(0.0, 3.0, 0.05) var safe_margin := 0.3
## Seconds it keeps sliding the same way along a safe zone's edge after its
## last blocked step, so it follows the edge round a corner.
@export_range(0.0, 3.0, 0.05) var slide_memory := 0.75
## How close (flat, in m) it comes to an elf before it stops and winds up. Past an
## elf's reach (Elf.whack_range), so one it comes at can't hit it first.
@export_range(0.0, 10.0, 0.05) var lunge_range := 2.4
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
@export_range(0.0, 5.0, 0.05) var windup_time := 0.8
## Seconds at the end of windup_time during which it no longer turns: it lunges
## the way it faces then, so an elf that keeps moving aside isn't hit.
@export_range(0.0, 5.0, 0.05) var aim_lock_time := 0.2
## How far it lunges, in m.
@export_range(0.0, 10.0, 0.05) var lunge_distance := 2.53
## How fast it lunges, in m/s.
@export_range(0.1, 30.0, 0.1) var lunge_speed := 9.0
## How close (flat, in m) a lunge must come to an elf to hit it.
@export_range(0.0, 5.0, 0.05) var hit_range := 0.8
## Hearts a lunge takes from the elf it hits.
@export_range(0, 10) var lunge_damage := 1
## Seconds it rests after a lunge, hit or miss. With windup_time it has to stay over
## ElfHearts.invulnerable_time, or its next lunge passes through the elf it just hit.
@export_range(0.0, 5.0, 0.05) var lunge_recover_time := 0.65

## How long (s) it's dazed after lunging into a HazardCover, before lunge_recover_time.
@export_range(0.0, 5.0, 0.05) var cover_daze_time := 0.9

@export_group("Getting round things")
## How far (flat, in m) from a HazardCover's edge its middle stays.
@export_range(0.0, 3.0, 0.05) var cover_margin := 0.55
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
## Seconds it takes to slam down from rearing up. How far up it goes, and how fast,
## is its model's (BeetleModel, GuardModel, MothModel).
@export_range(0.0, 1.0, 0.01) var slam_time := 0.1
## The colour its whole body glows while winding up.
@export var windup_glow_color := Color(1.0, 0.1, 0.06)
## How strong that glow is (0 to 1) at its weakest and at its strongest.
@export_range(0.0, 1.0, 0.01) var windup_glow_low := 0.4
@export_range(0.0, 1.0, 0.01) var windup_glow_high := 0.65
## Glow pulses per second while winding up.
@export_range(0.0, 20.0, 0.1) var windup_glow_rate := 3.0
## How opaque the strip showing where it will lunge is (0 to 1), in windup_glow_color:
## before it's filled, along its edge, where it's filled, and once the aim is locked.
@export_range(0.0, 1.0, 0.01) var strip_faint_alpha := 0.15
@export_range(0.0, 1.0, 0.01) var strip_edge_alpha := 0.75
@export_range(0.0, 1.0, 0.01) var strip_fill_alpha := 0.55
@export_range(0.0, 1.0, 0.01) var strip_solid_alpha := 0.8
## How far above the ground it lies, in m: over the sight circles, the elves' rings
## and a bridge's planks.
@export_range(0.0, 0.5, 0.005) var strip_height := 0.1
## Shows how far it sees as a circle on the ground. For debugging: players don't
## need it.
@export var show_sight_circle := false:
	set(value):
		show_sight_circle = value
		if is_node_ready():
			_update_cues()
## How opaque the sight circle on the ground round it is (0 to 1).
@export_range(0.0, 1.0, 0.01) var sight_circle_alpha := 0.12:
	set(value):
		sight_circle_alpha = value
		_build_sight_circle()
## How opaque the sight circle's edge is (0 to 1).
@export_range(0.0, 1.0, 0.01) var sight_edge_alpha := 0.6:
	set(value):
		sight_edge_alpha = value
		_build_sight_circle()
## How wide the sight circle's edge is, in m, inwards from spot_range.
@export_range(0.0, 0.5, 0.005) var sight_edge_width := 0.08:
	set(value):
		sight_edge_width = value
		_build_sight_circle()
## How far it's lifted while it lies knocked over, in m, so it isn't half in the
## ground.
@export_range(0.0, 1.0, 0.01) var down_lift := 0.3
## The colour a hit turns its whole body, how strongly (0 to 1), and for how many
## seconds.
@export var hit_flash_color := Color.WHITE
@export_range(0.0, 1.0, 0.01) var hit_flash_strength := 0.95
@export_range(0.0, 1.0, 0.01) var hit_flash_time := 0.12
## Seconds a hit holds it still, squashed, before it's shoved or tips over. Part of
## stagger_time and fall_time, not added to them. Winding up or lunging, or without
## staggers, it's squashed as long but isn't held.
@export_range(0.0, 0.5, 0.01) var hit_hold_time := 0.07
## How much flatter a hit squashes it, as a share of its height.
@export_range(0.0, 0.9, 0.01) var hit_squash := 0.35
## Seconds it takes to spring back from that, after hit_hold_time.
@export_range(0.01, 2.0, 0.01) var hit_squash_time := 0.2
## The colour of the dust a hit knocks up, the radius its puffs swell to (as a share
## of its BonkZone's), and the seconds until it's gone.
@export var puff_color := Color(0.93, 0.87, 0.75)
@export_range(0.0, 2.0, 0.01) var puff_size := 0.36
@export_range(0.05, 2.0, 0.01) var puff_time := 0.5
## The colour of the smoke it goes up in when it's beaten, its size (as a share of its
## BonkZone's), and the seconds until it's gone.
@export var smoke_color := Color(0.95, 0.92, 0.97)
@export_range(0.1, 3.0, 0.05) var smoke_size := 1.2
@export_range(0.05, 3.0, 0.01) var smoke_time := 0.65
@export_group("")

## The sight circle's colour (its alphas are sight_circle_alpha and
## sight_edge_alpha).
const SIGHT_COLOR := Color(0.3, 0.08, 0.42)
## Segments round the sight circle.
const SIGHT_SEGMENTS := 64
## Seconds it lies on its back after fall_time before it bursts into smoke.
const BURST_DELAY := 0.15
## Share of stagger_time the shove (stagger_distance) takes, after hit_hold_time.
const SHOVE_SHARE := 0.25

enum State {
	ENTERING,     ## Out of the trees, walking to its route.
	PATROLLING,   ## Walking its route (or back to it after losing track), or paused at a point.
	ALERTED,      ## Just spotted a target: standing still, turning to face it.
	CHASING,      ## Going after its target.
	WINDING_UP,   ## Stopped near an elf, reared up, shaking and glowing red.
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
## Seconds left of its daze after lunging into a HazardCover.
var _dazed_left := 0.0
## Its own copy of the eye material, so its eyes can flash alone, and the
## eyes' resting colour.
var _eye_material: StandardMaterial3D
var _eye_color := Color.WHITE
## Seconds in the current alert, wind-up, lunge, rest, meal, daze or time down.
var _state_time := 0.0
## Health left.
var _health := max_health
## The elf whose whack it's reacting to (may have been freed: check with
## _is_target), or null for a throw.
var _hit_by: Elf
## Whether the hit it's reacting to was a throw.
var _hit_by_throw := false
## Seconds left of a hit's squash, held and then springing back, and of its flash.
var _squash_left := 0.0
var _flash_left := 0.0
## The way (flat, unit) it's lunging, or being shoved, and the m left to go.
var _dash_dir := Vector3.ZERO
var _dash_left := 0.0
## Whether the hit that staggers it came while it was frozen, so it's shoved all the same.
var _shoved_in_ice := false
## The axis (in its own frame) it tips over about while down.
var _fall_axis := Vector3.RIGHT
## True from a knock-over that dropped its item: it won't get up again, it bursts.
var _bursts := false
## How far it's reared up to lunge, from 0 (flat) to 1.
var _reared := 0.0
## Its own see-through colour, laid over its body (_tint_body), and the meshes it goes on.
var _tint := StandardMaterial3D.new()
var _body_meshes: Array[MeshInstance3D] = []
## Where its lunge will hit, shown on the ground (_lay_strip).
var _strip: LungeStrip

@onready var _visual: Node3D = $Visual
## A BeetleModel, a GuardModel or a MothModel.
@onready var _model := $Visual/Model
@onready var _bonk_zone: Area3D = $BonkZone
## The "!" over its head while ALERTED.
@onready var _alert: Label3D = $Alert
## The faint flat circle on the ground showing how far it sees, while it's
## looking (ENTERING, PATROLLING). On the root, not the Visual, so it stays
## flat when it tips over.
@onready var _sight_circle: MeshInstance3D = $SightWedge
## The BonkZone's layer, put back when it gets up.
@onready var _bonk_layer := _bonk_zone.collision_layer


## The pest a collider belongs to (itself or its BonkZone), or null for
## anything else (a thief too).
static func from_collider(collider: Object) -> Pest:
	return Hazard.from_collider(collider) as Pest


## Every loose package a pest may go for: in group "packages" and lying on the
## ground (Package.loose_time() not negative, so not flying, held, spent, or
## claimed by a customer), not in an elf's arms, sealed (not an
## item), not being eaten (one eater per box), and not being freed. Counter
## boxes are out of "packages", so never seen. Safe zones aren't checked
## here.
static func loose_packages(tree: SceneTree) -> Array[Package]:
	var result: Array[Package] = []
	for node in tree.get_nodes_in_group(&"packages"):
		var package := node as Package
		if package == null or package.is_queued_for_deletion() or package.loose_time() < 0.0 \
				or package.in_arms or not package.is_sealed() or package.is_being_eaten():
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
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for node in _visual.find_children("*", "MeshInstance3D", true, false):
		# The parts of a joined model are left with no mesh.
		if (node as MeshInstance3D).mesh:
			_body_meshes.append(node)
	var sight_material := StandardMaterial3D.new()
	sight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sight_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	sight_material.albedo_color = SIGHT_COLOR
	# The mesh's vertices are white: only their alphas differ.
	sight_material.vertex_color_use_as_albedo = true
	_sight_circle.material_override = sight_material
	_sight_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_sight_circle()
	_strip = LungeStrip.new()
	_strip.name = "LungeStrip"
	add_child(_strip)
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
## whacked it, are for too). Otherwise it's staggered, or carries on if it's
## winding up or lunging or hasn't staggers (see the class doc). False if it isn't
## active.
func take_hit(direction: Vector3, by_throw := false, by: Elf = null) -> bool:
	if not is_active():
		return false
	Sfx.play(&"whack")
	_squash_left = hit_hold_time + hit_squash_time
	_flash_left = hit_flash_time
	_puff(direction)
	_health -= 1
	hurt.emit(_health)
	if _health <= 0:
		return knock_down(direction, by_throw)
	if _state == State.WINDING_UP or _state == State.LUNGING:
		return true
	_hit_by = by
	_hit_by_throw = by_throw
	if staggers:
		_stagger(direction)
	elif _state == State.ENTERING or _state == State.PATROLLING:
		var elf := _hitter()
		if elf:
			_alert_to(elf)
	return true


## Knocks up dust round where it stands, for a hit along [param direction]. Beside the
## pest, not under it, so it stays when the pest is shoved off or freed.
func _puff(direction: Vector3) -> void:
	var body := ($BonkZone/Shape as CollisionShape3D).shape as CylinderShape3D
	HitPuff.spawn(get_parent(), global_position, _flat(direction), body.radius, body.radius * puff_size,
			puff_time, puff_color)


## Stops whatever it was doing (a box it was eating is whole again), to be shoved
## along [param direction] and stand dazed (_update_staggered).
func _stagger(direction: Vector3) -> void:
	_stop_eating()
	_calm()
	_target = null
	_pause_left = 0.0
	_dash_dir = _flat(direction).normalized()
	_dash_left = stagger_distance if _dash_dir != Vector3.ZERO else 0.0
	_shoved_in_ice = is_frozen()
	_state = State.STAGGERED
	_state_time = 0.0
	_update_cues()


## Knocks it over, whatever its health, tipping towards [param direction]
## (world; flattened): it stops whatever it was doing (a box it was eating is whole again), lies there
## with its BonkZone off, and bursts into smoke after fall_time + BURST_DELAY (or, with
## gets_up, gets up after down_time). [param by_throw] is true when a thrown
## package hit it (passed on by knocked_down). False, and nothing happens, if
## it isn't active.
func knock_down(direction: Vector3, by_throw := false) -> bool:
	if not is_active():
		return false
	Sfx.play(&"beetle_dies")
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
	_bursts = not gets_up
	knocked_down.emit(global_position, by_throw)
	return true


## The day's over: it drops what it's doing and walks off at patrol_speed to
## its nearest edge, where it's freed (gone). With no edges it's freed at once.
## One that's beaten and about to burst into smoke does that instead.
func leave() -> void:
	if not _started or _state == State.LEAVING or _bursts:
		return
	_stop_eating()
	_target = null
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
	if is_frozen():
		_update_frozen(delta)
		return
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
			_update_recovering(delta)
		State.DOWN:
			_update_down(delta)
			if is_queued_for_deletion():
				return
		State.EATING:
			_update_eating(delta)
		State.STAGGERED:
			_update_staggered(delta)
		State.LEAVING:
			if _move_to(_exit, patrol_speed, delta):
				_go()
				return
	# Never pushed into a safe zone (_is_blocked), except while leaving.
	_apply_push(delta)
	_update_visual(delta)


## Its model may move by itself too: a moth's wings do.
func _freeze_changed() -> void:
	(_model as Node).set_process(not is_frozen())


## A frame of being frozen: only what a hit does to it goes on.
func _update_frozen(delta: float) -> void:
	if _state == State.DOWN:
		_update_down(delta)
		if is_queued_for_deletion():
			return
	elif _state == State.STAGGERED and _shoved_in_ice and _dash_left > 0.0:
		_update_staggered(delta)
	_push = Vector3.ZERO
	_update_visual(delta)


## Walks its route (or to it, entering or after losing track), standing
## patrol_pause at each point it reaches (without turning), looking out for a
## target all the while.
func _update_patrolling(delta: float) -> void:
	if _spot():
		return
	if _pause_left > 0.0:
		_pause_left = maxf(_pause_left - delta, 0.0)
		return
	if _route.is_empty():
		return
	if _move_to(_route[_route_index], patrol_speed, delta):
		_state = State.PATROLLING
		_route_index = (_route_index + 1) % _route.size()
		_pause_left = patrol_pause


## Picks the best target in spot_range and is alerted to it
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
	_state = State.ALERTED
	_state_time = 0.0
	Sfx.play(&"beetle_alert")


## Stands still, turning to face the target it has just spotted, for
## alert_time; then chases it. If it stops being a target within lose_range
## meanwhile, it loses track.
func _update_alerted(delta: float) -> void:
	if not _is_target(_target, lose_range, _chase_leash()):
		_lose_track()
		return
	_face(_flat(_target.global_position - global_position), delta)
	_state_time += delta
	if _state_time >= alert_time:
		_state = State.CHASING
		_state_time = 0.0


func _update_chasing(delta: float) -> void:
	if not _is_target(_target, lose_range, _chase_leash()):
		_lose_track()
		return
	# A better target in spot_range (bait, say) takes over.
	var best := _best_target()
	if best and best != _target and _score(best) < _score(_target):
		_target = best
	var offset := _flat(_target.global_position - global_position)
	var stop := lunge_range if _target is Elf else eat_range
	var goal := _target.global_position - offset.normalized() * stop
	# A hair of slack: it walks to exactly stop short, give or take rounding.
	var near := offset.length() <= stop + 0.01
	var screened := near and _target is Elf and _is_screened(offset)
	if screened or HazardCover.in_the_way(get_tree(), global_position, goal, cover_margin):
		# It can't lunge from here, or can't stand just there: on towards the target
		# itself, round the cover.
		goal = _target.global_position
	if near and not screened:
		_face(offset, delta)
		if _target is Elf:
			_state = State.WINDING_UP
			_state_time = 0.0
			Sfx.play(&"beetle_windup")
		elif (_target as Package).start_eating(self):
			_state = State.EATING
			_state_time = 0.0
		return
	if not _move_to(goal, chase_speed, delta) and not _moved:
		# Its step would have gone into a safe zone.
		_lose_track()


## True if a HazardCover is in the way of a lunge at an elf [param offset] (flat, world) from
## it: the lunge, in the same steps as _dash, would stop at the cover before the elf is within
## hit_range, or the cover would shelter the elf from there.
func _is_screened(offset: Vector3) -> bool:
	var length := lunge_speed * get_physics_process_delta_time()
	var step := offset.normalized() * length
	var elf_at := global_position + offset
	var at := global_position
	for i in ceili(offset.length() / maxf(length, 0.01)):
		if _flat(elf_at - at).length() <= hit_range:
			break
		if HazardCover.in_the_way(get_tree(), at, at + step, cover_margin):
			return true
		at += step
	return HazardCover.between(get_tree(), at, elf_at)


## Stands reared up, shaking and glowing (see _update_visual), for windup_time,
## turning to face its elf until the last aim_lock_time; then lunges the way it
## faces. It's committed: the elf getting past lose_range or its leash doesn't
## stop it, only being knocked out or in a safe zone does (it loses track).
func _update_winding_up(delta: float) -> void:
	if not _is_target(_target, INF, 0.0) or not _target is Elf:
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
	# Where it stays for the whole lunge.
	_lay_strip()
	_state = State.LUNGING
	_state_time = 0.0


## Lunges straight along its lunge way at lunge_speed, stopping at a safe
## zone's edge, at a HazardCover or at the first elf it hurts (_hit_someone). It then
## rests (RECOVERING), dazed first by a HazardCover.
func _update_lunging(delta: float) -> void:
	var next := global_position + _dash_dir * minf(lunge_speed * delta, _dash_left)
	var into_cover := HazardCover.in_the_way(get_tree(), global_position, next, cover_margin) != null
	var moved := _dash(lunge_speed * delta)
	if _hit_someone():
		_recover()
	elif into_cover:
		_recover()
		_dazed_left = cover_daze_time
		_puff(_dash_dir)
		Sfx.play(&"whack")
	elif not moved or _dash_left <= 0.0:
		_recover()


## Rests for lunge_recover_time, turning to face its elf while it sees it (within
## spot_range, or lose_range with keeps_after), then goes after it again with no alert. It loses track of one it
## doesn't see by then.
func _update_recovering(delta: float) -> void:
	if _dazed_left > 0.0:
		_dazed_left -= delta
		return
	var sees := _is_target(_target, lose_range if keeps_after else spot_range, _chase_leash())
	if sees:
		_face(_flat(_target.global_position - global_position), delta)
	_state_time += delta
	if _state_time < lunge_recover_time:
		return
	if not sees:
		_lose_track()
		return
	_state = State.CHASING
	_state_time = 0.0


## Hits the nearest elf within hit_range (flat), outside safe zones and with no HazardCover
## between them, its
## target or not, for lunge_damage along the lunge. One that can't be hurt now
## is passed over for the next nearest. True if one was hurt.
func _hit_someone() -> bool:
	var close: Array[Elf] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and _flat(elf.global_position - global_position).length() <= hit_range \
				and not SafeZones.contains(get_tree(), elf.global_position) \
				and not HazardCover.between(get_tree(), global_position, elf.global_position):
			close.append(elf)
	close.sort_custom(func(a: Elf, b: Elf) -> bool:
		return _flat(a.global_position - global_position).length_squared() \
				< _flat(b.global_position - global_position).length_squared())
	for elf in close:
		if elf.hearts().hit(lunge_damage, _dash_dir):
			return true
	return false


## Holds still for hit_hold_time, is shoved over the next SHOVE_SHARE of stagger_time,
## stopping at a safe zone's edge (_dash), and stands dazed for the rest; then chases the elf behind
## the hit at once (_hitter), or goes back to its route.
func _update_staggered(delta: float) -> void:
	# Never held so long that the shove wouldn't fit in.
	var hold := minf(hit_hold_time, stagger_time * (1.0 - SHOVE_SHARE))
	# How much of this frame comes after the hold.
	var shoved := clampf(_state_time + delta - hold, 0.0, delta)
	_dash(stagger_distance / maxf(stagger_time * SHOVE_SHARE, delta) * shoved)
	# Shoved, not walking.
	_moved = false
	_state_time += delta
	if _state_time < stagger_time:
		return
	var elf := _hitter()
	if elf == null:
		_lose_track()
		return
	_target = elf
	_state = State.CHASING
	_state_time = 0.0


## Who it goes for after the last hit: the elf that whacked it, or after a throw
## the nearest one, if that's a target within lose_range. Otherwise null.
func _hitter() -> Elf:
	if _hit_by_throw:
		return _nearest_elf(lose_range, _chase_leash())
	return _hit_by if _is_target(_hit_by, lose_range, _chase_leash()) else null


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


## Lies knocked over, then bursts into smoke after fall_time + BURST_DELAY. With gets_up
## it gets up after down_time instead (its BonkZone back on, its health full) and picks a
## target again, or goes back to its route.
func _update_down(delta: float) -> void:
	_state_time += delta
	if _bursts:
		if _state_time >= fall_time + BURST_DELAY:
			_burst()
		return
	if _state_time < down_time:
		return
	_bonk_zone.set_deferred(&"collision_layer", _bonk_layer)
	_health = max_health
	_lose_track()


## Goes up in smoke, for good. The smoke is beside it in the tree, so it stays when
## the pest is freed.
func _burst() -> void:
	var body := ($BonkZone/Shape as CollisionShape3D).shape as CylinderShape3D
	SmokeBurst.spawn(get_parent(), global_position, body.radius * smoke_size, smoke_time, smoke_color)
	_go()


## Starts its rest after a lunge (_update_recovering).
func _recover() -> void:
	_state = State.RECOVERING
	_state_time = 0.0
	_dazed_left = 0.0


## Moves [param step] m (flat) along _dash_dir, at most _dash_left, hopping a
## fence ahead, but never into a safe zone grown by safe_margin or a HazardCover (it stays put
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


## Lays the strip where a lunge the way it faces now would hit: filling until the aim
## locks, then solid.
func _lay_strip() -> void:
	var way := _flat(-global_basis.z).normalized()
	var travel := _lunge_travel(way)
	var turning := windup_time - aim_lock_time
	var fill := clampf(_state_time / turning, 0.0, 1.0) if turning > 0.0 else 1.0
	_strip.set_look(windup_glow_color, strip_faint_alpha, strip_edge_alpha,
			strip_solid_alpha if fill >= 1.0 else strip_fill_alpha)
	_strip.lay(global_position + Vector3.UP * strip_height, way, travel,
			_safe_edge(way, travel + hit_range), hit_range, fill)


## How far (m) a lunge along [param way] (flat, unit) would go from here, in the same
## steps as _dash, so it stops at a safe zone just where the lunge will.
func _lunge_travel(way: Vector3) -> float:
	var step := lunge_speed * get_physics_process_delta_time()
	var travel := 0.0
	while step > 0.0 and travel < lunge_distance:
		var next := minf(travel + step, lunge_distance)
		if _is_blocked(global_position + way * next):
			break
		travel = next
	return travel


## How far (m) along [param way] (flat, unit) the first safe zone or HazardCover starts, at
## most [param reach]. Nobody in or behind one is hit.
func _safe_edge(way: Vector3, reach: float) -> float:
	var probe := 0.1
	var open := 0.0
	while open < reach:
		var next := minf(open + probe, reach)
		if _is_sheltered(way * next):
			# Between the two: halve it down to a few mm.
			for i in 5:
				var middle := (open + next) * 0.5
				if _is_sheltered(way * middle):
					next = middle
				else:
					open = middle
			return open
		open = next
	return reach


## True if nobody [param offset] (world) from it could be hit.
func _is_sheltered(offset: Vector3) -> bool:
	var point := global_position + offset
	return SafeZones.contains(get_tree(), point) or HazardCover.between(get_tree(), global_position, point)


## Stops the wind-up's eye flash. (_update_visual brings the body down.)
func _calm() -> void:
	if _eye_material:
		_color_eyes(_eye_color)


## Gives up on its target and walks back to the nearest point of its route
## (where it pauses, as at any point).
func _lose_track() -> void:
	_calm()
	_target = null
	_pause_left = 0.0
	_state = State.PATROLLING
	_route_index = _nearest_index(_route, global_position)


## The nearest elf that's a target within [param reach] (flat, m), or null.
func _nearest_elf(reach: float, leash := leash_range) -> Elf:
	var best: Elf = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Elf
		if elf and _is_target(elf, reach, leash):
			var score := _score(elf)
			if score < best_score:
				best = elf
				best_score = score
	return best


## The target in spot_range with the lowest score, or null.
func _best_target() -> Node3D:
	var best: Node3D = _nearest_elf(spot_range)
	if not eats_boxes:
		return best
	var best_score := _score(best) if best else INF
	for package in loose_packages(get_tree()):
		if _is_target(package, spot_range):
			var score := _score(package)
			if score < best_score:
				best = package
				best_score = score
	return best


## Its flat distance to [param node], less bait_bonus for a package.
func _score(node: Node3D) -> float:
	var distance := _flat(node.global_position - global_position).length()
	return distance - bait_bonus if node is Package else distance


## True while [param node] (untyped: it may have been freed) is a target
## within [param reach] (flat, m): an elf that isn't knocked out or past its
## leash ([param leash] m from its post, 0 for none) or, with eats_boxes, a loose
## package (loose_packages()), and not in a safe zone.
func _is_target(node: Variant, reach: float, leash := leash_range) -> bool:
	if not is_instance_valid(node):
		return false
	var spot := node as Node3D
	if spot == null or spot.is_queued_for_deletion():
		return false
	if spot is Elf:
		if (spot as Elf).hearts().is_knocked_out():
			return false
		if leash > 0.0 and _flat(spot.global_position - _post).length() > leash:
			return false
	elif spot is Package:
		if not eats_boxes or not loose_packages(get_tree()).has(spot):
			return false
	else:
		return false
	if _flat(spot.global_position - global_position).length() > reach:
		return false
	return not SafeZones.contains(get_tree(), spot.global_position)


## How far from its post an elf it's after, or that hit it, may be. 0: any distance.
func _chase_leash() -> float:
	return 0.0 if keeps_after else leash_range


## Gone for good: at its edge, or burst into smoke.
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
## takes the open axis way that goes most towards [param direction]. Round a HazardCover it
## goes along the circle instead, on the side that's nearer its way.
func _slide(direction: Vector3) -> Vector3:
	var probe := 0.25
	var cover := HazardCover.in_the_way(get_tree(), global_position, global_position + direction * probe, cover_margin)
	if cover:
		var out := _flat(global_position - cover.global_position).normalized()
		var along := out.cross(Vector3.UP)
		# Going round it, it keeps to the way it started.
		if along.dot(_slide_dir if _slide_left > 0.0 else direction) < 0.0:
			along = -along
		if along != Vector3.ZERO and not _is_blocked(global_position + along * probe):
			_slide_dir = along
			_slide_left = slide_memory
			return along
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


## True if [param point] (world) is in a safe zone grown by safe_margin (never
## while leaving, so it can't get stuck on its way off the board), or in a HazardCover grown
## by cover_margin.
func _is_blocked(point: Vector3) -> bool:
	return (_state != State.LEAVING and SafeZones.contains(get_tree(), point, safe_margin)) \
			or HazardCover.in_the_way(get_tree(), global_position, point, cover_margin) != null


## Its hop over a fence takes hop_time (see Hazard._hop_if_fenced).
func _hop_duration() -> float:
	return hop_time


## Rises out of the ground, hops, bobs as it walks, dips its head as it eats,
## rears up as it winds up, and tips over while down. A hit squashes it flat and wide
## on top of any of those for hit_hold_time, springing back over hit_squash_time, and
## turns it white for hit_flash_time. Frozen it keeps the pose it had, but for what a hit does.
func _update_visual(delta: float) -> void:
	var still := is_frozen() and _state != State.DOWN and not (_state == State.STAGGERED and _shoved_in_ice)
	# For all that isn't the hit's.
	var own := 0.0 if still else delta
	var tipped := 0.0
	var tilt := Basis.IDENTITY
	if _state == State.DOWN:
		tipped = _tipped(_fall_elapsed())
		tilt = Basis(_fall_axis, PI * 0.5 * tipped)
	elif _state == State.EATING:
		var dip := 0.5 - 0.5 * cos(TAU * chew_rate * _state_time)
		tilt = Basis(Vector3.RIGHT, -deg_to_rad(chew_dip_degrees) * dip)
	_flash_left = maxf(_flash_left - delta, 0.0)
	var shake := _update_rearing(own)
	if _state != State.DOWN:
		shake += _thaw_offset()
	var rear: Transform3D = _model.rear_pose(_reared)
	_visual.basis = tilt * rear.basis
	if _squash_left > 0.0:
		_squash_left = maxf(_squash_left - delta, 0.0)
		var share := minf(_squash_left / maxf(hit_squash_time, 0.001), 1.0)
		var squash := hit_squash * share * share
		# In its own frame, so it goes with whatever tilt it has.
		_visual.basis *= Basis.from_scale(Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5))
	var rise := _rise_and_hop(own, pop_speed, hop_height)
	if not still:
		_walked = _walked + delta if _moved else 0.0
	var bob := walk_bob * absf(sin(TAU * walk_bob_rate * 0.5 * _walked))
	_visual.position = tilt * rear.origin + Vector3(shake, rise + bob + down_lift * tipped, 0.0)
	if _state == State.WINDING_UP:
		_lay_strip()
	_update_cues()


## Seconds since it was knocked over, for how far it has tipped (_tipped): none while
## the hit holds it still, then catching up by fall_time, so it's flat, and up again,
## when it would be anyway.
func _fall_elapsed() -> float:
	if _state_time >= fall_time:
		return _state_time
	var hold := minf(hit_hold_time, fall_time * 0.5)
	return fall_time * maxf(_state_time - hold, 0.0) / (fall_time - hold)


## The warning before a lunge: rears up over its model's rear_seconds() while winding up,
## jaws opening, with a pulsing red glow and flashing eyes. In any other state it
## comes back down in slam_time. Returns how far to the side (m) it's shaken.
func _update_rearing(delta: float) -> float:
	var winding := _state == State.WINDING_UP
	if winding:
		var left := 1.0 - clampf(_state_time / maxf(minf(_model.rear_seconds(), windup_time), 0.001), 0.0, 1.0)
		_reared = 1.0 - left * left
	elif _reared > 0.0:
		_reared = move_toward(_reared, 0.0, delta / maxf(slam_time, 0.001))
	_model.open_jaws(_reared)
	if not winding:
		# Still red on the way down, but no longer pulsing.
		_tint_body(windup_glow_color, windup_glow_low * _reared)
		return 0.0
	var pulse := 0.5 - 0.5 * cos(TAU * windup_glow_rate * _state_time)
	_tint_body(windup_glow_color, lerpf(windup_glow_low, windup_glow_high, pulse) * _reared)
	_color_eyes(_eye_color.lerp(windup_eye_color, 0.5 - 0.5 * cos(TAU * windup_flash_rate * _state_time)))
	return windup_shake * sin(TAU * windup_shake_rate * _state_time)


## Lays [param color] over its whole body, [param strength] opaque (0 to 1). At 0
## there's nothing over it, so it costs nothing to draw. While it's white from a hit,
## it's that instead, and else while it's frozen it's ice blue.
func _tint_body(color: Color, strength: float) -> void:
	if _flash_left > 0.0:
		color = hit_flash_color
		strength = hit_flash_strength
	elif is_frozen():
		color = ice_color
		strength = ice_strength
	_tint.albedo_color = Color(color, strength)
	var overlay: Material = _tint if strength > 0.0 else null
	for mesh in _body_meshes:
		if mesh.material_overlay != overlay:
			mesh.material_overlay = overlay


func _color_eyes(color: Color) -> void:
	_eye_material.albedo_color = color
	_eye_material.emission = color


## Shows the "!" only while ALERTED, the sight circle only while it's
## looking (ENTERING, PATROLLING) once started, and the strip only while it winds up
## and lunges.
func _update_cues() -> void:
	if _alert:
		_alert.visible = _started and _state == State.ALERTED
	if _sight_circle:
		_sight_circle.visible = show_sight_circle and _started and (_state == State.ENTERING or _state == State.PATROLLING)
	if _strip:
		_strip.visible = _started and (_state == State.WINDING_UP or _state == State.LUNGING)


## (Re)builds the sight circle's mesh in the SightWedge's own plane: a flat disc
## with a ring round it, sight_edge_width wide, whose outside is at spot_range.
## They don't overlap, and only their vertices' alphas differ. Empty with no
## range.
func _build_sight_circle() -> void:
	if _sight_circle == null:
		return
	var mesh := ArrayMesh.new()
	if spot_range > 0.0:
		var inner := maxf(spot_range - sight_edge_width, 0.0)
		var fill := Color(1.0, 1.0, 1.0, sight_circle_alpha)
		var edge := Color(1.0, 1.0, 1.0, sight_edge_alpha)
		var vertices := PackedVector3Array()
		var colors := PackedColorArray()
		for i in SIGHT_SEGMENTS:
			var a := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / SIGHT_SEGMENTS)
			var b := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 1) / SIGHT_SEGMENTS)
			vertices.append_array([Vector3.ZERO, a * inner, b * inner])
			colors.append_array([fill, fill, fill])
			vertices.append_array([a * inner, a * spot_range, b * spot_range,
					a * inner, b * spot_range, b * inner])
			colors.append_array([edge, edge, edge, edge, edge, edge])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_sight_circle.mesh = mesh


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

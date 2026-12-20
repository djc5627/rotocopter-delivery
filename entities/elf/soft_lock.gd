class_name SoftLock
extends Node3D
## The elf's soft lock: picks what a throw would go at, works out the chance
## it lands, and draws a ring under the target while the elf carries a package.
##
## A child of the Elf. Candidates are waiting customers (DOORSTEP), the
## mailbox of a home whose customer is waiting, if it has one (MAILBOX), and bystanders:
## characters that aren't customers and are standing up (BYSTANDER). Served
## customers, characters lying down and other elves are never targets.
##
## A candidate counts within lock_range (flat) and inside lock_angle either
## side of the elf's facing (its -Z). The best has the smallest
## distance × (1 + angle / lock_angle), so facing matters more than being
## slightly closer. While the elf carries a big box, only candidates within
## big_throw_range count, and mailboxes never do.
##
## Odds: base(kind, distance) × (1 − moving_penalty × speed / walk_speed),
## where base falls linearly from near_odds at near_distance or closer to
## far_odds at lock_range. A doorstep throw never reaches 1.
##
## The ring is top_level, so it sits under the target (round a mailbox's
## post), coloured green at odds_green or above, yellow at odds_yellow or
## above, red below. Only while the elf carries; hidden with no target.
##
## SoftLock.enabled switches it off for every elf (the aim_assist action, on
## the board camera): then there's never a target or a ring, and the elf's
## button throws straight ahead.

enum Kind { DOORSTEP, MAILBOX, BYSTANDER }

## Whether any soft lock picks targets. Off (the default, after the
## December 2026 playtest): target() is always {}.
static var enabled := false

## Spec defaults, used by odds_for() when no SoftLock is given.
const DEFAULT_LOCK_RANGE := 8.0
const DEFAULT_MOVING_PENALTY := 0.3
const DEFAULT_TABLE := {
	Kind.DOORSTEP: [0.9, 2.0, 0.25],   # near_odds, near_distance, far_odds
	Kind.MAILBOX: [0.98, 3.0, 0.6],
	Kind.BYSTANDER: [0.9, 2.0, 0.4],
}
## A doorstep throw can always break a window, even from right next to it.
const DOORSTEP_MAX_ODDS := 0.99
## Chest height above a character's feet, where a hit should land.
const CHEST_HEIGHT := 1.0
## Fallback home lookup: a customer within this (flat) of a home's doorstep.
const DOORSTEP_REACH := 1.5
const RING_LIFT := 0.03

## How far (flat, in m) a target can be.
@export_range(0.5, 30.0, 0.1) var lock_range := DEFAULT_LOCK_RANGE
## Cone either side of the elf's facing, in degrees.
@export_range(1.0, 180.0, 1.0) var lock_angle := 50.0
## While the elf carries a big box (Package.is_big), targets further than this
## (flat, in m) are ignored, and mailboxes never count.
@export_range(0.5, 30.0, 0.1) var big_throw_range := 4.0
## A mailbox's score is multiplied by this, so walking up to a customer
## locks onto them, not the nearer mailbox by the gate: face the mailbox to
## pick it.
@export_range(0.5, 5.0, 0.05) var mailbox_weight := 1.6
## Odds at or above this show a green ring.
@export_range(0.0, 1.0, 0.01) var odds_green := 0.75
## Odds at or above this (below green) show a yellow ring; below, red.
@export_range(0.0, 1.0, 0.01) var odds_yellow := 0.45
## Share of the odds lost throwing at full walking speed.
@export_range(0.0, 1.0, 0.01) var moving_penalty := DEFAULT_MOVING_PENALTY

@export_group("Doorstep")
@export_range(0.0, 1.0, 0.01) var doorstep_near_odds := 0.9
@export_range(0.0, 30.0, 0.1) var doorstep_near_distance := 2.0
@export_range(0.0, 1.0, 0.01) var doorstep_far_odds := 0.25

@export_group("Mailbox")
@export_range(0.0, 1.0, 0.01) var mailbox_near_odds := 0.98
@export_range(0.0, 30.0, 0.1) var mailbox_near_distance := 3.0
@export_range(0.0, 1.0, 0.01) var mailbox_far_odds := 0.6

@export_group("Bystander")
@export_range(0.0, 1.0, 0.01) var bystander_near_odds := 0.9
@export_range(0.0, 30.0, 0.1) var bystander_near_distance := 2.0
@export_range(0.0, 1.0, 0.01) var bystander_far_odds := 0.4

@export_group("Ring")
@export var green_color := Color(0.3, 0.9, 0.35)
@export var yellow_color := Color(1.0, 0.85, 0.2)
@export var red_color := Color(0.95, 0.25, 0.2)
## Ring radius under a customer or bystander, in m.
@export_range(0.1, 3.0, 0.05) var character_ring_radius := 0.6
## Ring radius round a mailbox post, in m.
@export_range(0.1, 3.0, 0.05) var mailbox_ring_radius := 0.4
@export_group("")

var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D


## The chance (0 to 1) a throw of [param kind] lands from [param distance]
## (flat, m) while moving at [param speed] (flat, m/s). Uses the numbers on
## [param tuning], or the spec defaults when it's null.
static func odds_for(kind: Kind, distance: float, speed: float, walk_speed: float,
		tuning: SoftLock = null) -> float:
	var row: Array = DEFAULT_TABLE[kind] if tuning == null else tuning._row(kind)
	var lock_range_m := DEFAULT_LOCK_RANGE if tuning == null else tuning.lock_range
	var penalty := DEFAULT_MOVING_PENALTY if tuning == null else tuning.moving_penalty
	var near_odds: float = row[0]
	var near_distance: float = row[1]
	var far_odds: float = row[2]
	var t := 0.0
	if lock_range_m > near_distance:
		t = clampf((distance - near_distance) / (lock_range_m - near_distance), 0.0, 1.0)
	elif distance > near_distance:
		t = 1.0
	var base := lerpf(near_odds, far_odds, t)
	var moving := clampf(speed / walk_speed, 0.0, 1.0) if walk_speed > 0.0 else 0.0
	var odds := clampf(base * (1.0 - penalty * moving), 0.0, 1.0)
	if kind == Kind.DOORSTEP:
		odds = minf(odds, DOORSTEP_MAX_ODDS)
	return odds


## The Home a customer waits at: the one whose customer slot holds it,
## or else the nearest home whose customer spot (Home.customer_spot, the
## doorstep's middle on a default home) is within DOORSTEP_REACH (flat).
## Null if neither.
static func home_of(character: Character) -> Home:
	if character == null or not character.is_inside_tree():
		return null
	var homes := character.get_tree().root.find_children("*", "Home", true, false)
	for node in homes:
		var home := node as Home
		if home and home.customer == character:
			return home
	var best: Home = null
	var best_distance := DOORSTEP_REACH
	for node in homes:
		var home := node as Home
		if home == null or not home.is_inside_tree():
			continue
		var distance := _flat(home.customer_spot().origin - character.global_position).length()
		if distance <= best_distance:
			best = home
			best_distance = distance
	return best


## True for a character on its feet: not lying down, getting up, or being
## carried off by its balloon.
static func is_standing(character: Character) -> bool:
	return character.state != Character.State.DOWN and character.state != Character.State.GETTING_UP \
			and character.state != Character.State.INFLATING and character.state != Character.State.LIFTING


func _ready() -> void:
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.82
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6
	_ring.mesh = torus
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.albedo_color = green_color
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


func _physics_process(_delta: float) -> void:
	_update_ring()


## The best target now: {kind, node, point, odds}, or {} if there's none.
## node is the Character (DOORSTEP, BYSTANDER) or the Home (MAILBOX);
## point is where a hit should land (chest, or the mailbox zone).
func target() -> Dictionary:
	var elf := _elf()
	if not enabled or elf == null or not is_inside_tree():
		return {}
	var origin := elf.global_position
	var forward := _flat(-elf.global_basis.z).normalized()
	if forward == Vector3.ZERO:
		return {}
	var best := {}
	var best_score := INF
	var best_distance := 0.0
	var big := elf.is_carrying_big()
	var reach := minf(lock_range, big_throw_range) if big else lock_range
	for candidate in _candidates():
		if big and candidate.kind == Kind.MAILBOX:
			continue
		var offset := _flat(candidate.ground - origin)
		var distance := offset.length()
		if distance > reach:
			continue
		var angle := 0.0
		if distance > 0.001:
			angle = rad_to_deg(forward.angle_to(offset / distance))
		if angle > lock_angle:
			continue
		var score := distance * (1.0 + angle / lock_angle)
		if candidate.kind == Kind.MAILBOX:
			score *= mailbox_weight
		if score < best_score:
			best_score = score
			best_distance = distance
			best = candidate
	if best.is_empty():
		return {}
	var speed := Vector2(elf.velocity.x, elf.velocity.z).length()
	return {
		kind = best.kind,
		node = best.node,
		point = best.point,
		odds = odds_for(best.kind, best_distance, speed, elf.walk_speed, self),
	}


## The highlight ring (top_level, hidden when there's nothing to show).
func get_ring() -> MeshInstance3D:
	return _ring


## The ring colour for [param odds].
func color_for(odds: float) -> Color:
	if odds >= odds_green:
		return green_color
	if odds >= odds_yellow:
		return yellow_color
	return red_color


func _update_ring() -> void:
	var elf := _elf()
	var current := target() if elf and elf.is_carrying() else {}
	if current.is_empty():
		_ring.visible = false
		return
	var at: Vector3
	var radius := character_ring_radius
	if current.kind == Kind.MAILBOX:
		var mailbox := (current.node as Home).get_mailbox()
		at = mailbox.global_position if mailbox else current.point
		radius = mailbox_ring_radius
	else:
		at = (current.node as Node3D).global_position
	# Player 2's ring a little wider, so two elves on one target show two rings.
	radius *= 1.0 + 0.15 * (elf.player_index - 1)
	_ring.global_transform = Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)),
			Vector3(at.x, at.y + RING_LIFT, at.z))
	_ring_material.albedo_color = color_for(current.odds)
	_ring.visible = true


## Every candidate: {kind, node, point, ground}, ground being where distance
## and angle are measured from.
func _candidates() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group(&"characters"):
		var character := node as Character
		if character == null or not character.is_inside_tree() or not is_standing(character):
			continue
		var chest := character.global_position + Vector3.UP * CHEST_HEIGHT
		if character.wants_package():
			list.append({kind = Kind.DOORSTEP, node = character, point = chest,
					ground = character.global_position})
			var home := home_of(character)
			var zone := home.get_mailbox_zone() if home else null
			if zone:
				list.append({kind = Kind.MAILBOX, node = home, point = zone.global_position,
						ground = zone.global_position})
		elif not character.is_customer:
			list.append({kind = Kind.BYSTANDER, node = character, point = chest,
					ground = character.global_position})
	return list


## near_odds, near_distance, far_odds for [param kind], from the exports.
func _row(kind: Kind) -> Array:
	match kind:
		Kind.DOORSTEP:
			return [doorstep_near_odds, doorstep_near_distance, doorstep_far_odds]
		Kind.MAILBOX:
			return [mailbox_near_odds, mailbox_near_distance, mailbox_far_odds]
		_:
			return [bystander_near_odds, bystander_near_distance, bystander_far_odds]


func _elf() -> Elf:
	return get_parent() as Elf


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

class_name Copter
extends Node3D
## The half-built copter: a rough wooden frame on trestles, with a place for each
## CopterPart. A part the run has stands in its place, as its scrap model, its fine one or
## that of the version won (PartVersion); a
## missing one is a flat, pale cut-out of its shape (show_parts()).
##
## Each place is a Marker3D under Spots with the part's id for a name ("Wheels" for
## &"wheels"), and its cut-out under it (CutOut). The part's model is put in at the
## cut-out's own turn, its origin on the marker.
##
## The one on the board (follows_run) starts with the run's parts (RunState.parts) and
## hears PartOffers: a fine part just won hops out of the served customer after fly_delay,
## flies here in an arc, and fits itself with a squash as its name and what it does pop
## up over the copter once. A scrap one stays in the place until the fine one lands on it.
## A part earned as scrap is only there from the next morning.
##
## For the part won in a crate, whoever runs the show calls: rattle() for each box that goes
## in, knock_off() to be rid of the junk one, and slam_on() when the new one lands.
##
## Elves walk round it (its Body is a wall to them). In group "copters" when it follows
## the run.

const GROUP := &"copters"
## Draw order of the titles of a part that slams on: over the gold ring and glow (PartShow).
const TITLE_PRIORITY := 10

## Whether it shows the run's parts and new ones fly in. Off for a picture of one, which
## shows what show_parts() is given.
@export var follows_run := true
## How many times as big it is: its frame, the parts on it and its Body. Its own scale stays 1,
## as a scaled body collides wrongly.
@export_range(0.1, 5.0, 0.05) var size := 1.0
## How far a junk umbrella is tipped towards the camera (+Z) on the board's, in degrees, so
## more of it shows from above.
@export_range(0.0, 45.0, 0.5) var umbrella_tip := 14.0

@export_group("A part flying in")
## Seconds after its customer is served that a part sets off: about when their balloon
## does.
@export_range(0.0, 5.0, 0.05) var fly_delay := 1.1
## Seconds it's in the air, and how high its arc goes above a straight line (m).
@export_range(0.1, 5.0, 0.05) var fly_time := 1.1
@export_range(0.0, 10.0, 0.1) var fly_height := 3.0
## Whole turns it makes on the way.
@export_range(0, 5, 1) var fly_turns := 1
## How much it squashes as it lands (share of its height), and for how long (s).
@export_range(0.0, 0.8, 0.01) var land_squash := 0.35
@export_range(0.05, 2.0, 0.01) var land_time := 0.4
## The popup's font size, how high over the copter it starts (m), and how many seconds
## longer than other popups it stays.
@export_range(8, 512, 1) var popup_font_size := 64
@export_range(0.0, 6.0, 0.05) var popup_height := 2.2
@export_range(0.0, 10.0, 0.1) var popup_hold := 1.6

@export_group("A part slamming on")
## How high a part hops (m) and how far it shakes (degrees) with its crate's first box, and
## with the last one. For how long (s).
@export var rattle_hop := Vector2(0.04, 0.12)
@export var rattle_shake := Vector2(4.0, 13.0)
@export_range(0.05, 2.0, 0.01) var rattle_time := 0.45
## How much the whole copter squashes as the part slams on (share of its height), and how
## long it takes to be still again (s).
@export_range(0.0, 0.8, 0.01) var slam_squash := 0.18
@export_range(0.05, 2.0, 0.01) var slam_time := 0.5
## How high the copter hops then (m), when it leaves the ground and for how long (s).
@export_range(0.0, 3.0, 0.05) var slam_hop := 0.6
@export_range(0.0, 2.0, 0.01) var slam_hop_delay := 0.05
@export_range(0.01, 2.0, 0.01) var slam_hop_time := 0.35
## Whole turns a propeller spins on as it slows down, and for how long (s).
@export_range(0, 10, 1) var slam_spins := 3
@export_range(0.05, 5.0, 0.05) var slam_spin_time := 1.5
## The dust it knocks up: how far round it (m), how big the puffs are (m), how long they stay
## (s), and their colour.
@export_range(0.0, 5.0, 0.05) var slam_dust_radius := 1.3
@export_range(0.0, 2.0, 0.01) var slam_dust_size := 0.52
@export_range(0.05, 3.0, 0.05) var slam_dust_time := 0.5
@export var slam_dust_color := Color(0.93, 0.89, 0.76)
## The title's font size, and how high over the ground it starts (m).
@export_range(8, 512, 1) var title_font_size := 84
@export_range(0.0, 10.0, 0.05) var title_height := 5.5
@export_group("")

## The parts it shows, each part's id to the model in its place, to how good that one is and
## to which version of the part it is, if any.
var _shown: Dictionary[StringName, Node3D] = {}
var _levels: Dictionary[StringName, int] = {}
var _versions: Dictionary[StringName, StringName] = {}
## How each part's model sits in its place when it's still, and what's shaking it, if anything.
var _rests: Dictionary[StringName, Transform3D] = {}
var _rattles: Dictionary[StringName, Tween] = {}
var _slamming: Tween


func _ready() -> void:
	_grow()
	if not follows_run:
		return
	add_to_group(GROUP)
	show_parts(RunState.parts, RunState.versions)
	# The board's own nodes may come into the tree after its layout, and its Run may start
	# a new run.
	show_parts.call_deferred(RunState.parts, RunState.versions)
	_listen.call_deferred()


## Shows each part in [param levels] (RunState.parts: an id to how good it is) in its
## place, and the cut-out of every other. [param versions] (RunState.versions) says which
## version a good one is.
func show_parts(levels: Dictionary[StringName, int], versions: Dictionary[StringName, StringName] = {}) -> void:
	for part in CopterBook.book().parts:
		_show_part(part, levels.get(part.id, RunState.PART_NONE), versions.get(part.id, &""))


## Whether the part [param id] is in its place, scrap or fine, not its cut-out.
func has_part(id: StringName) -> bool:
	return shown_level(id) != RunState.PART_NONE


## How good the part in the place of [param id] is (as RunState.part_level()). One the run
## has just won is only here once it lands.
func shown_level(id: StringName) -> int:
	return _levels.get(id, RunState.PART_NONE)


## Which version the part in the place of [param id] is (a PartVersion's id), or "".
func shown_version(id: StringName) -> StringName:
	return _versions.get(id, &"")


## Where the part [param id] goes, or null if there's no place for it.
func spot(id: StringName) -> Marker3D:
	return get_node_or_null("Spots/" + String(id).capitalize()) as Marker3D


## The model in the place of the part [param id], or null while it's missing.
func part_model(id: StringName) -> Node3D:
	return _shown.get(id)


## Where a good model of the part [param id] sits (world), its size and turn included. The
## copter's own place if there's no place for it.
func fit_at(id: StringName) -> Transform3D:
	var place := spot(id)
	if place == null:
		return global_transform
	return place.global_transform * Transform3D(Basis.from_euler((place.get_node("CutOut") as Node3D).rotation), Vector3.ZERO)


## Rattles the part in the place of [param id] after [param delay] s, [param hard] being 0 to
## 1. Nothing if it's missing.
func rattle(id: StringName, hard: float, delay := 0.0) -> void:
	if part_model(id) == null:
		return
	_calm(id)
	var tween := create_tween()
	_rattles[id] = tween
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(_shake.bind(id, hard), 0.0, 1.0, rattle_time)


## Takes the part [param id] out of its place and gives it to [param to], still where it was.
## Returns it, or null if it was missing. The place stays empty, without its cut-out, until
## the next one is on.
func knock_off(id: StringName, to: Node) -> Node3D:
	var model := part_model(id)
	if model == null:
		return null
	_calm(id)
	_forget(id)
	model.reparent(to)
	return model


## [param version] of [param part] lands in its place, for good: dust, a squash, a hop of
## everything but its Body, and the title popping up in gold.
func slam_on(part: CopterPart, version: PartVersion) -> void:
	_show_part(part, RunState.PART_FINE, version.id)
	Sfx.play(&"copter_bounce")
	for turn in 3:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 3.0)
		HitPuff.spawn(get_parent(), global_position, way, slam_dust_radius * size, slam_dust_size,
				slam_dust_time, slam_dust_color)
	var title := FloatingText.spawn(self, version.title + "!", global_position + Vector3.UP * title_height, CopterBook.GOLD,
			title_font_size, FloatingText.OUTLINE_COLOR, -1, popup_hold)
	title.render_priority = TITLE_PRIORITY
	title.outline_render_priority = TITLE_PRIORITY - 1
	if _slamming:
		_slamming.kill()
	_slamming = create_tween().set_parallel()
	_slamming.tween_method(_squash.bind(part.id), 0.0, 1.0, land_time)
	_slamming.tween_method(_jolt, 0.0, 1.0, maxf(slam_time, slam_hop_delay + slam_hop_time))
	if part.id == &"propeller":
		_slamming.tween_method(_spin.bind(part.id), 0.0, 1.0, slam_spin_time)
	_jolt(0.0)
	_squash(0.0, part.id)


## The fine version of [param part], just won at [param from] (world position), flies to
## its place. Nothing if it's there already.
func fly_in(part: CopterPart, from: Vector3) -> void:
	var place := spot(part.id)
	if place == null or shown_level(part.id) == RunState.PART_FINE:
		return
	var flying := part.model_at(RunState.PART_FINE).instantiate() as Node3D
	flying.visible = false
	# The copter's child, so it goes with the board.
	add_child(flying)
	var turn := (place.get_node("CutOut") as Node3D).global_basis
	var start := from + Vector3.UP
	var tween := create_tween()
	tween.tween_interval(fly_delay)
	tween.tween_callback(flying.show)
	tween.tween_method(func(share: float) -> void:
		var at := start.lerp(place.global_position, share)
		at.y += sin(share * PI) * fly_height
		flying.global_transform = Transform3D(turn.rotated(Vector3.UP, share * TAU * fly_turns), at),
			0.0, 1.0, fly_time)
	tween.tween_callback(func() -> void:
		flying.queue_free()
		_show_part(part, RunState.PART_FINE)
		_popup(part))
	tween.tween_method(_squash.bind(part.id), 0.0, 1.0, land_time)


## Makes the frame, the parts' places and the Body as big as [member size] says.
func _grow() -> void:
	for node: Node3D in [$Frame, $Spots]:
		node.scale = Vector3.ONE * size
	var shape := get_node_or_null(^"Body/Shape") as CollisionShape3D
	if shape and size != 1.0:
		var box := shape.shape.duplicate() as BoxShape3D
		box.size *= size
		shape.shape = box
		shape.position *= size


func _listen() -> void:
	for node in get_tree().get_nodes_in_group(&"part_offers"):
		var offers := node as PartOffers
		if offers and not offers.part_won.is_connected(fly_in):
			offers.part_won.connect(fly_in)


## Squashes the part [param id] in its place and lets it spring back, [param share] of
## the way through (0 to 1).
func _squash(share: float, id: StringName) -> void:
	var model := part_model(id)
	if model == null:
		return
	var tall := 1.0 - land_squash * cos(share * PI * 2.5) * (1.0 - share)
	var wide := 1.0 / sqrt(tall)
	model.scale = Vector3(wide, tall, wide)


## Squashes the whole copter and hops it, all but its Body, [param share] of the way through
## (0 to 1).
func _jolt(share: float) -> void:
	var time := share * maxf(slam_time, slam_hop_delay + slam_hop_time)
	var squashed := minf(time / slam_time, 1.0)
	var tall := 1.0 - slam_squash * cos(squashed * PI * 2.5) * (1.0 - squashed)
	var wide := 1.0 / sqrt(tall)
	var hop := clampf((time - slam_hop_delay) / slam_hop_time, 0.0, 1.0)
	for node: Node3D in [$Frame, $Spots]:
		node.scale = Vector3(wide, tall, wide) * size
		node.position.y = 4.0 * slam_hop * hop * (1.0 - hop)


## Spins a part that has just slammed on, slower and slower, back to how it sits.
func _spin(share: float, id: StringName) -> void:
	# It may have been changed for another since.
	if shown_level(id) != RunState.PART_FINE:
		return
	var left := (1.0 - share) * (1.0 - share)
	part_model(id).rotation = (spot(id).get_node("CutOut") as Node3D).rotation + Vector3.UP * TAU * slam_spins * left


## Hops and shakes a part in its place, as PartCrate does itself.
func _shake(share: float, id: StringName, hard: float) -> void:
	var model := part_model(id)
	if model == null:
		return
	var calm := 1.0 - share
	var far := deg_to_rad(lerpf(rattle_shake.x, rattle_shake.y, hard)) * calm
	var turn := Basis.from_euler(Vector3(far * 0.5 * sin(share * TAU * 2.0), 0.0, far * sin(share * TAU * 3.0)))
	var up := lerpf(rattle_hop.x, rattle_hop.y, hard) * absf(sin(share * TAU)) * calm
	var rest := _rests[id]
	model.transform = Transform3D(turn * rest.basis, rest.origin + Vector3.UP * up)


## Stops the part [param id] rattling, as it sits when it's still.
func _calm(id: StringName) -> void:
	if not _rattles.has(id):
		return
	_rattles[id].kill()
	_rattles.erase(id)
	if part_model(id):
		part_model(id).transform = _rests[id]


## The part [param id] isn't in its place any more.
func _forget(id: StringName) -> void:
	_shown.erase(id)
	_rests.erase(id)
	_levels[id] = RunState.PART_NONE
	_versions[id] = &""


## "Wheels! You walk faster."
func _popup(part: CopterPart) -> void:
	FloatingText.spawn(self, "%s! %s" % [part.display_name, part.effect_text],
			global_position + Vector3.UP * popup_height, CopterBook.GOLD, popup_font_size,
			FloatingText.OUTLINE_COLOR, -1, popup_hold)


func _show_part(part: CopterPart, level: int, version: StringName = &"") -> void:
	var place := spot(part.id)
	if place == null:
		return
	var cut_out := place.get_node("CutOut") as Node3D
	cut_out.visible = level == RunState.PART_NONE
	if level != RunState.PART_FINE:
		version = &""
	if level == shown_level(part.id) and version == shown_version(part.id):
		return
	if _shown.has(part.id):
		_calm(part.id)
		place.remove_child(_shown[part.id])
		_shown[part.id].queue_free()
		_forget(part.id)
	_levels[part.id] = level
	_versions[part.id] = version
	if level == RunState.PART_NONE:
		return
	var model := part.model_at(level, version).instantiate() as Node3D
	model.rotation = cut_out.rotation
	if follows_run and part.id == &"propeller" and level == RunState.PART_SCRAP:
		# The world's X, in the copter's own turn.
		model.basis = Basis(Vector3.RIGHT.rotated(Vector3.UP, -rotation.y), deg_to_rad(umbrella_tip)) * model.basis
	place.add_child(model)
	_rests[part.id] = model.transform
	_shown[part.id] = model

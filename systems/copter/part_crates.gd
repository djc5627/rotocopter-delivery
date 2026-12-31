class_name PartCrates
extends Node
## Brings the day's two PartCrates, says what they want, and wins the part of the one that's
## filled.
##
## Once the first wave of customers is over (CustomerSpawner.first_wave_over()), a crate
## comes down on each side of the copter, once a day. They hold the two versions of today's
## part (RunState.todays_offer()), and each wants boxes of a different one of the day's open
## items. With nothing left to offer, or the day over before that, none come.
##
## The first to be full wins its version for the run at once (RunState.win_part()), and the
## boxes in the other pop out again. Then comes the show, show_time long, on one clock
## (show_elapsed()): the full crate bursts once its last box has hopped in, the part flies over
## (PartShow), at slam_time it's on the copter and part_won is emitted, and the other crate
## floats off at float_time. It goes on if the day ends meanwhile, and nothing waits for it.
## Before that, each box that goes in rattles the old part on the copter too. Once the day is over, filling a crate wins nothing.
##
## In group "crate_droppers". Must never refer to Elf (see DayBell).

## The part the team just won goes on: slam_time after its crate was filled. RunState has
## had it since then.
signal part_won(part: CopterPart, version: PartVersion)

const GROUP := &"crate_droppers"
## The share of a box's hop after which its crate rattles (PartCrate.take()).
const RATTLE_DELAY := 0.8

@export var crate_scene: PackedScene = preload("res://entities/copter/part_crate.tscn")
## Whose first wave they wait for. Empty: the one in group "customer_spawners".
@export var spawner: CustomerSpawner
## The copter they land beside. Empty: the one in group "copters".
@export var copter: Copter
## How many boxes each crate wants.
@export_range(1, 10) var boxes := 3
## Where the crates land, from the copter (m), in the world's axes however it's turned: that of
## the part's first version, and that of its second.
@export var first_offset := Vector3(-2.55, 0.0, 0.95)
@export var second_offset := Vector3(2.6, 0.0, 0.95)

@export_group("The show")
## Seconds from the last box going in until the part is on the copter, until the other crate
## floats off, and until it's all over.
@export_range(0.0, 10.0, 0.05) var slam_time := 1.35
@export_range(0.0, 10.0, 0.05) var float_time := 1.85
@export_range(0.0, 10.0, 0.05) var show_time := 3.0
@export_group("")

## Whether today's offer and orders have been worked out, and what they are: each crate's item,
## in the order of the part's versions.
var _asked := false
var _offer: CopterPart
var _items: Array[DeliveryItem] = []
## Whether the crates have come today.
var _came := false
var _first: PartCrate
var _second: PartCrate
## What was won, the crate it came in and the other one. A crate is freed when it's done.
var _won_part: CopterPart
var _won_version: PartVersion
var _full: PartCrate
var _other: PartCrate
## Everything to see that isn't the crates or the copter themselves. It frees itself.
var _show: PartShow
## Seconds since a crate was filled, and which moments of the show have come.
var _elapsed := 0.0
var _has_burst := false
var _has_slammed := false
var _has_floated := false


func _enter_tree() -> void:
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	if not _asked:
		_ask()
	if _won_version:
		_play_show(delta)
	elif not _came and _is_time():
		_bring()


## The part today's crates offer, whether or not they have come. Null for none, and before the
## first physics frame.
func offer() -> CopterPart:
	return _offer


## Both crates, in the order of the part's versions. Empty before they come, and as soon as
## either is gone.
func crates() -> Array[PartCrate]:
	var both: Array[PartCrate] = []
	if is_instance_valid(_first) and is_instance_valid(_second):
		both.assign([_first, _second])
	return both


## What the team won today, from the moment its crate was filled. Null until then.
func won_part() -> CopterPart:
	return _won_part


func won_version() -> PartVersion:
	return _won_version


## The crate that was filled, until it's gone. It bursts once its last box has hopped in: take
## PartCrate.part_model() out before that to keep it.
func full_crate() -> PartCrate:
	return _full if is_instance_valid(_full) else null


## Whether the show is on: from a crate being filled, for show_time.
func is_showing() -> bool:
	return _won_version != null and _elapsed < show_time


## Seconds since a crate was filled, or 0 before that.
func show_elapsed() -> float:
	return _elapsed


## Works out today's offer and orders. Once, on the first physics frame: by then Run has
## started the day, and the offer changes when a part is won.
func _ask() -> void:
	_asked = true
	_offer = RunState.todays_offer()
	var open := DayDemand.open_items(RunState.day_index)
	if _offer == null or _offer.versions.size() < 2 or open.is_empty():
		_offer = null
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([RunState.day_seed(), "crates"])
	_items.append(open.pop_at(rng.randi_range(0, open.size() - 1)))
	# With a single item open, both want that.
	_items.append(_items[0] if open.is_empty() else open[rng.randi_range(0, open.size() - 1)])


func _is_time() -> bool:
	if _offer == null:
		return false
	# Both join their groups in their own _ready.
	if not is_instance_valid(spawner):
		spawner = get_tree().get_first_node_in_group(&"customer_spawners") as CustomerSpawner
	if not is_instance_valid(copter):
		copter = get_tree().get_first_node_in_group(Copter.GROUP) as Copter
	return spawner != null and copter != null and not spawner.is_stopped() and spawner.first_wave_over()


func _bring() -> void:
	_came = true
	_first = _set_out(0, first_offset)
	_second = _set_out(1, second_offset)


## Has the crate with the part's version [param index] come down [param offset] from the copter.
func _set_out(index: int, offset: Vector3) -> PartCrate:
	var crate := crate_scene.instantiate() as PartCrate
	crate.setup(_offer.versions[index], _items[index], boxes)
	crate.box_in.connect(_on_box_in)
	crate.filled.connect(_on_filled)
	copter.get_parent().add_child(crate)
	crate.global_transform = Transform3D(Basis.IDENTITY, copter.global_position + offset)
	return crate


## Rattles the part it would replace, as the crate itself rattles.
func _on_box_in(crate: PartCrate) -> void:
	if is_instance_valid(copter):
		copter.rattle(_offer.id, float(crate.count_in()) / crate.count, crate.box_hop_time * RATTLE_DELAY)


func _on_filled(crate: PartCrate) -> void:
	# A box can still land in one after the day.
	if _won_version or (is_instance_valid(spawner) and spawner.is_stopped()):
		return
	_won_part = _offer
	_won_version = crate.version
	_full = crate
	RunState.win_part(_won_part.id, _won_version.id)
	# Not typed: it may be gone already.
	var left: Variant = _second if crate == _first else _first
	if is_instance_valid(left):
		_other = left
		# Now, or it could be filled too on this same frame.
		_other.spill()
	if is_instance_valid(copter):
		_show = PartShow.new()
		_show.name = "PartShow"
		_show.setup(copter, _won_part.id, _won_version, slam_time)
		add_child(_show)


## Everything that happens after a crate is filled, each once, at its own time.
func _play_show(delta: float) -> void:
	_elapsed += delta
	if not _has_burst and (not is_instance_valid(_full) or _elapsed >= _full.box_hop_time):
		_has_burst = true
		if is_instance_valid(_full):
			if is_instance_valid(_show):
				_show.take(_full.part_model(), _elapsed)
			_full.burst()
	if is_instance_valid(_show):
		_show.play(_elapsed)
	if not _has_slammed and _elapsed >= slam_time:
		_has_slammed = true
		if is_instance_valid(copter):
			copter.slam_on(_won_part, _won_version)
		part_won.emit(_won_part, _won_version)
	if not _has_floated and _elapsed >= float_time:
		_has_floated = true
		if is_instance_valid(_other):
			_other.float_off()

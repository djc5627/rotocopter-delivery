class_name ThiefSpawner
extends Node3D
## Sends board thieves (BoardThief) onto the board, one at a time, each after
## a short warning where it will come out.
##
## The first is due first_delay seconds after it's ready, then each next one
## interval seconds after the last is gone (sent gone, or freed some other
## way). When one is due but there's nothing to steal in steal_area
## (BoardThief.stealable(), with the thief scene's loose_delay), it waits until
## there is. Each comes in by one of the ways in: edges[i] in the trees and
## gates[i] inside, paired by index.
##
## When one is due, the spawner picks its way in, away from the elves (group
## "players"): the way whose gate is farthest (x/z) from its nearest elf, ties
## (and any way, with no elves) broken at random by its own
## RandomNumberGenerator, seeded from spawn_seed (0 = random). The layouts put
## the ways in on the post office's side of the board. Then a
## big bobbing "!" shows above that gate for warn_time seconds, and only then
## is the thief sent from its edge (so it comes warn_time after it was due).
## The warning counts as the thief being on its way: no other is due during it.
##
## The thief and the warning are added as children of the spawner, so what
## the thief drops and the words it shouts end up under the spawner too.
##
## edges, gates and steal_area are local to the spawner. Edges and gates
## follow its whole transform; steal_area (x by z) only moves with its
## position, so don't rotate or scale the spawner.
##
## With enabled off, no thief is due and the countdown stays where it is; a
## warning already showing carries on and its thief is still sent, and a
## thief already out carries on.

## Emitted when a thief comes in (after the warning), after start().
signal thief_came(thief: BoardThief)

const WARNING_COLOR := Color(1.0, 0.42, 0.12)

## Off: no thieves come (the countdown pauses).
@export var enabled := true
## The thief sent in each time.
@export var thief_scene: PackedScene = preload("res://entities/hazards/board_thief/board_thief.tscn")
## Seconds after it's ready before the first thief is due (its warning shows).
@export_range(0.0, 600.0, 0.1) var first_delay := 20.0
## Seconds after a thief is gone before the next one is due (its warning shows).
@export_range(0.0, 600.0, 0.1) var interval := 20.0
## Seed for picking ways in; 0 picks a random one.
@export var spawn_seed := 0
## Thieves it sends also take packages lying loose (BoardThief.takes_loose).
## Off: the raider only raids the counter.
@export var steals_loose := false
## Seconds the warning shows at the gate before the thief is sent.
@export_range(0.0, 10.0, 0.05) var warn_time := 1.2
## How high above the gate the warning floats (m).
@export_range(0.0, 10.0, 0.1) var warning_height := 2.2
## The warning's font size.
@export_range(8, 512, 1) var warning_font_size := 160
## How far the warning bobs up and down (m), and how fast (bobs per second).
@export_range(0.0, 2.0, 0.01) var warning_bob := 0.25
@export_range(0.0, 10.0, 0.1) var warning_bob_speed := 3.0
## Where each way in starts, in the trees (local). Paired with gates by index.
@export var edges := PackedVector3Array([
	Vector3(-12, 0, 0), Vector3(12, 0, 0), Vector3(-5.5, 0, 9), Vector3(5.5, 0, 9),
])
## Where each way in reaches the open board (local), in a clear line from its edge.
@export var gates := PackedVector3Array([
	Vector3(-9, 0, 0), Vector3(9, 0, 0), Vector3(-5.5, 0, 6.2), Vector3(5.5, 0, 6.2),
])
## Where thieves may steal from (local; x by z).
@export var steal_area := Rect2(-9, -5, 18, 11.2)

var _rng := RandomNumberGenerator.new()
## The thief out now (may have been freed: use current_thief()).
var _thief: BoardThief
## True from sending a thief until it's gone or freed (a freed _thief may
## not read as null, so this says whether one is out).
var _out := false
## Seconds left before the next thief is due.
var _wait := 0.0
## Whether a thief has come (or been warned of) yet.
var _any_came := false
## The thief scene's loose_delay, read once (negative until then).
var _loose_delay := -1.0
## The warning showing now, or null.
var _warning: Label3D
## The way in the warned thief will take (-1 with no warning).
var _warning_way := -1
## Seconds the warning has shown.
var _warning_time := 0.0


func _ready() -> void:
	set_seed(spawn_seed)
	_wait = first_delay


## Sets first_delay and interval (a day's numbers, after _ready). While no
## thief has come yet, the countdown starts again from [param first].
func set_delays(first: float, next_interval: float) -> void:
	first_delay = first
	interval = next_interval
	if not _any_came:
		_wait = first


## Sets spawn_seed and seeds the way-picking RNG from it now (0 = random), for
## a seed set after _ready.
func set_seed(new_seed: int) -> void:
	spawn_seed = new_seed
	if spawn_seed != 0:
		_rng.seed = spawn_seed
	else:
		_rng.randomize()


## Seconds left before the next thief is due (0 while one is due, warned of
## or out).
func time_until_due() -> float:
	return _wait


## The thief out now, or null.
func current_thief() -> BoardThief:
	if _thief_out():
		return _thief
	return null


## The warning showing now (the "!" above the gate), or null.
func current_warning() -> Label3D:
	if _warning_way >= 0 and is_instance_valid(_warning):
		return _warning
	return null


## The way in (index into edges and gates) the warned thief will take, or -1.
func warning_way() -> int:
	return _warning_way


## steal_area in world space (moved by the spawner's position only).
func world_steal_area() -> Rect2:
	return Rect2(steal_area.position + Vector2(global_position.x, global_position.z), steal_area.size)


## The way in a thief due now would take: the one whose gate is farthest from
## its nearest elf, ties at random; -1 with no ways in. Uses the spawner's RNG.
func pick_way() -> int:
	var ways := mini(edges.size(), gates.size())
	if ways == 0:
		return -1
	var elves: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(&"players"):
		var elf := node as Node3D
		if elf and elf.is_inside_tree() and not elf.is_queued_for_deletion():
			elves.append(Vector2(elf.global_position.x, elf.global_position.z))
	var best: Array[int] = []
	var best_distance := -1.0
	for i in ways:
		var gate := to_global(gates[i])
		var nearest := INF
		for elf in elves:
			nearest = minf(nearest, elf.distance_to(Vector2(gate.x, gate.z)))
		if is_equal_approx(nearest, best_distance) or (is_inf(nearest) and is_inf(best_distance)):
			best.append(i)
		elif nearest > best_distance:
			best_distance = nearest
			best = [i]
	return best[_rng.randi_range(0, best.size() - 1)]


func _physics_process(delta: float) -> void:
	if _warning_way >= 0:
		_warning_time += delta
		if _warning_time < warn_time:
			_bob_warning()
			return
		var way := _warning_way
		_clear_warning()
		_send_thief(way)
		return
	if _out and not _thief_out():
		_on_thief_gone()
	if _out or not enabled:
		return
	_wait = maxf(_wait - delta, 0.0)
	if _wait > 0.0:
		return
	var min_loose := _thief_loose_delay() if steals_loose else -1.0
	if BoardThief.stealable(get_tree(), world_steal_area(), min_loose).is_empty():
		return
	if thief_scene == null:
		return
	var way := pick_way()
	if way < 0:
		return
	_start_warning(way)


func _thief_out() -> bool:
	return _out and is_instance_valid(_thief) and not _thief.is_queued_for_deletion()


## Shows the "!" above gates[way]; the thief is sent warn_time later.
func _start_warning(way: int) -> void:
	_any_came = true
	_warning_way = way
	_warning_time = 0.0
	var label := Label3D.new()
	label.name = "ThiefWarning"
	label.text = "!"
	label.font_size = warning_font_size
	label.outline_size = 48
	label.modulate = WARNING_COLOR
	label.outline_modulate = Color(0.15, 0.08, 0.05)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.01
	add_child(label)
	_warning = label
	_bob_warning()


func _bob_warning() -> void:
	if not is_instance_valid(_warning):
		return
	var bob := sin(_warning_time * warning_bob_speed * TAU) * warning_bob
	_warning.position = gates[_warning_way] + Vector3.UP * (warning_height + bob)


func _clear_warning() -> void:
	if is_instance_valid(_warning):
		_warning.free()
	_warning = null
	_warning_way = -1
	_warning_time = 0.0


func _send_thief(way: int) -> void:
	if way < 0 or way >= mini(edges.size(), gates.size()) or thief_scene == null:
		return
	var node := thief_scene.instantiate()
	var thief := node as BoardThief
	if thief == null:
		node.free()
		return
	_thief = thief
	_out = true
	thief.takes_loose = steals_loose
	add_child(thief)
	thief.gone.connect(_on_thief_gone)
	thief.start(to_global(edges[way]), to_global(gates[way]), world_steal_area())
	thief_came.emit(thief)


## The thief is gone (or freed): the next is due interval from now.
func _on_thief_gone() -> void:
	if not _out:
		return
	_out = false
	_thief = null
	_wait = interval


## How long a package must lie loose before the thief scene's thieves take it.
func _thief_loose_delay() -> float:
	if _loose_delay < 0.0:
		_loose_delay = 0.0
		if thief_scene:
			var node := thief_scene.instantiate()
			if node is BoardThief:
				_loose_delay = (node as BoardThief).loose_delay
			node.free()
	return _loose_delay
